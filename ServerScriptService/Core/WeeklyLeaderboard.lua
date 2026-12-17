-- WeeklyLeaderboard.lua — klasemen mingguan UTC (terberat & terbanyak) + hadiah otomatis.
-- Harian DAN Galatama ikut tercatat; leaderboard sesi (SessionManager) tetap Galatama saja.
local WeeklyLeaderboard = {}
local G = _G.game or game
local DataStoreService = G:GetService("DataStoreService")
local Players = G:GetService("Players")
local ReplicatedStorage = G:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local suffix = "_v" .. tostring((Config.Leaderboard and Config.Leaderboard.Version) or 2)
local HEAVY, COUNT, NAMES = "GalatamaWeeklyHeavy" .. suffix, "GalatamaWeeklyCount" .. suffix, "GalatamaWeeklyNames" .. suffix
local TOP_N, PARTICIPATION = 10, 30 -- unit x10: peringkat 4-10 dapat 3 Perak
local PRIZES = { [1] = 500, [2] = 300, [3] = 150 } -- 50 / 30 / 15 Perak

local weekCache, namesStore = {}, nil
local nameCache = {}

local function resolveName(userId)
	local key = tostring(userId)
	local cached = nameCache[key]
	if cached then return cached end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		local name = player.DisplayName
		if name == nil or name == "" then name = player.Name end
		nameCache[key] = name
		return name
	end
	local ok, name = pcall(function() return Players:GetNameFromUserIdAsync(userId) end)
	if ok and type(name) == "string" and name ~= "" then
		nameCache[key] = name
		return name
	end
	return nil -- fallback TIDAK pernah dicache/disimpan ke DataStore
end

local function displayName(userId)
	local name = resolveName(userId)
	return name or ("Player " .. tostring(userId))
end
local cache = { heavy = {}, count = {}, week = "", resetIn = "--:--" }
local started = false

local function weekStart(t)
	t = t or os.time()
	local d = os.date("!*t", t)
	return t - ((d.wday - 2) % 7) * 86400
end

local function weekInfo(t)
	t = t or os.time()
	local start = weekStart(t)
	local left = math.max(0, start + 7 * 86400 - t)
	local hh, mm = math.floor(left / 3600), math.floor(left % 3600 / 60)
	return os.date("!%Y_W%W", start), string.format("%02d:%02d", hh, mm)
end

-- Setiap minggu punya OrderedDataStore sendiri, jadi peringkat tidak tercampur minggu.
local function weekStores(key)
	local ws = weekCache[key]
	if ws then return ws end
	local okH, h = pcall(function() return DataStoreService:GetOrderedDataStore(HEAVY .. "_" .. key) end)
	local okC, c = pcall(function() return DataStoreService:GetOrderedDataStore(COUNT .. "_" .. key) end)
	if okH and okC then
		ws = { heavy = h, count = c }
		weekCache[key] = ws
	end
	return ws
end

local function namesData()
	if namesStore then return true end
	local ok, n = pcall(function() return DataStoreService:GetDataStore(NAMES) end)
	if ok then namesStore = n; return true end
	return false
end

local function notify(player, message)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local ev = remotes and remotes:FindFirstChild("SocialNotify")
	if ev then ev:FireClient(player, { kind = "toast", message = message }) end
end

local function rankOf(store, userId)
	local ok, pages = pcall(function() return store:GetSortedAsync(false, TOP_N) end)
	if not ok then return nil end
	for i, entry in ipairs(pages:GetCurrentPage()) do
		if entry.key == tostring(userId) then return i, entry.value end
	end
	return nil
end

local function claimCategory(player, data, store, flag, label)
	if data[flag] == weekInfo(os.time() - 7 * 86400) then return end
	local rank = rankOf(store, tostring(player.UserId))
	if not rank then return end
	local prize = PRIZES[rank] or (rank <= TOP_N and PARTICIPATION or 0)
	if prize > 0 and _G.DataManager and _G.DataManager.AddCoins then
		_G.DataManager.AddCoins(player, prize)
		notify(player, string.format("Leaderboard mingguan %s: peringkat %d • %s",
			label, rank, string.format("%.1f Perak", prize / 10)))
	end
	data[flag] = weekInfo(os.time() - 7 * 86400)
end

function WeeklyLeaderboard.record(player, weightKg)
	if not player or not weightKg or weightKg <= 0 then return end
	local key = weekInfo()
	local ws = weekStores(key)
	if not ws or not namesData() then return end
	local id = tostring(player.UserId)
	local grams = math.max(1, math.round(weightKg * 100))
	local ok = pcall(function()
		local prev = ws.heavy:GetAsync(id) or 0
		ws.heavy:SetAsync(id, math.max(prev, grams))
		ws.count:IncrementAsync(id, 1)
		local name = resolveName(player.UserId)
		if name then
			namesStore:SetAsync(NAMES .. "_" .. key .. "_" .. id, name)
		end
	end)
	if not ok then warn("[Weekly] Gagal merekam tangkapan", player.Name) end
end

local function fetch(store, key)
	local ok, pages = pcall(function() return store:GetSortedAsync(false, TOP_N) end)
	if not ok then return {} end
	local out = {}
	for i, entry in ipairs(pages:GetCurrentPage()) do
		local name = displayName(tonumber(entry.key) or 0)
		out[i] = { id = entry.key, name = name, value = entry.value }
	end
	return out
end

function WeeklyLeaderboard.refresh()
	local key, resetIn = weekInfo()
	local ws = weekStores(key)
	if not ws then return cache end
	cache.week, cache.resetIn = key, resetIn
	cache.heavy = fetch(ws.heavy, key)
	cache.count = fetch(ws.count, key)
	return cache
end

function WeeklyLeaderboard.top(kind, n)
	WeeklyLeaderboard.refresh()
	local list = kind == "count" and cache.count or cache.heavy
	local out = {}
	for i = 1, math.min(n or TOP_N, #list) do out[i] = list[i] end
	return out
end

function WeeklyLeaderboard.status()
	WeeklyLeaderboard.refresh()
	return cache.week .. " · reset " .. cache.resetIn
end

function WeeklyLeaderboard.init()
	if started then return end
	started = true
	Players.PlayerAdded:Connect(function(player)
		local function claim(prev)
			local ws = weekStores(prev)
			if not ws then return end
			local data = _G.DataManager and _G.DataManager.GetData and _G.DataManager.GetData(player)
			if not data then return end
			claimCategory(player, data, ws.heavy, "LastClaimedWeekHeavy", "TERBERAT")
			claimCategory(player, data, ws.count, "LastClaimedWeekCount", "TERBANYAK")
		end
		task.spawn(function()
			for _ = 1, 40 do
				local dm = _G.DataManager
				if dm and dm.GetData and dm.GetData(player) then break end
				if task and task.wait then task.wait(0.5) end
			end
			claim(weekInfo(os.time() - 7 * 86400))
		end)
	end)
end

WeeklyLeaderboard.init()
return WeeklyLeaderboard
