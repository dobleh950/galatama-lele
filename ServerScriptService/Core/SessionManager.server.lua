-- SessionManager.server.lua — GALATAMA: LELE
-- Siklus WAITING/ACTIVE/RESULTS (ARCHITECTURE.md S6), SessionUpdate tiap 1 detik (S4),
-- API antar-script _G.SessionManager untuk ShopSystem & FishingSystem.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local SessionUpdate = ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("SessionUpdate", 10)

-- Tunggu DataManager siap (urutan start script tidak dijamin).
while not _G.DataManager do
	task.wait(0.1)
end
local DataManager = _G.DataManager

local state = "WAITING"
local timeLeft = Config.Session.WAITING
local ikanPitaAvailable = false

-- participants[player] = { LapakId, CornerRented, Heaviest, TotalWeight, CatchCount, IkanPita }
local participants: { [Player]: table } = {}
local lapakOwner: { [number]: Player } = {}
local harianTicket: { [Player]: boolean } = {}

local CORNER_IDS = { 1, 8, 9, 15 }

local function isCorner(id: number): boolean
	for _, cornerId in ipairs(CORNER_IDS) do
		if cornerId == id then
			return true
		end
	end
	return false
end

local function freeLapak(preferCorner: boolean): number?
	if preferCorner then
		for _, id in ipairs(CORNER_IDS) do
			if not lapakOwner[id] then
				return id
			end
		end
	end
	for id = 1, 15 do
		if not isCorner(id) and not lapakOwner[id] then
			return id
		end
	end
	-- Semua non-pojokan penuh: pojokan kosong boleh dipakai peserta biasa.
	for _, id in ipairs(CORNER_IDS) do
		if not lapakOwner[id] then
			return id
		end
	end
	return nil
end

local function participantCount(): number
	local count = 0
	for _ in pairs(participants) do
		count += 1
	end
	return count
end

local function leaderboardData(): table
	local rows = {}
	for player, entry in pairs(participants) do
		table.insert(rows, {
			PlayerName = player.Name,
			LapakId = entry.LapakId,
			Heaviest = entry.Heaviest,
			TotalWeight = entry.TotalWeight,
			CatchCount = entry.CatchCount,
			IkanPita = entry.IkanPita,
		})
	end
	table.sort(rows, function(a, b)
		return a.Heaviest > b.Heaviest
	end)
	return rows
end

local SessionManager = {}

function SessionManager.GetState(): string
	return state
end

function SessionManager.IsIkanPitaAvailable(): boolean
	return ikanPitaAvailable
end

function SessionManager.RegisterGalatama(player: Player): (boolean, string)
	if state ~= "WAITING" then
		return false, "Pendaftaran hanya saat fase WAITING"
	end
	if participants[player] then
		return false, "Sudah terdaftar di ronde ini"
	end
	local data = DataManager.GetData(player)
	if not data then
		return false, "Data belum selesai dimuat"
	end
	local lapakId = freeLapak(data.CornerSpotOwned == true)
	if not lapakId then
		return false, "Semua lapak penuh"
	end
	if not DataManager.DeductCoins(player, Config.Tickets.Galatama) then
		return false, "Perak tidak cukup untuk tiket Galatama"
	end
	participants[player] = {
		LapakId = lapakId,
		CornerRented = false,
		Heaviest = 0,
		TotalWeight = 0,
		CatchCount = 0,
		IkanPita = false,
	}
	lapakOwner[lapakId] = player
	player:SetAttribute("LapakId", lapakId)
	return true, "Terdaftar di Lapak_" .. lapakId
end

function SessionManager.RentCornerLapak(player: Player): (boolean, string)
	if state ~= "WAITING" then
		return false, "Sewa pojokan hanya saat fase WAITING"
	end
	local entry = participants[player]
	if not entry then
		return false, "Daftar Galatama dulu sebelum sewa pojokan"
	end
	if isCorner(entry.LapakId) then
		return false, "Sudah di lapak pojokan"
	end
	local cornerId = nil
	for _, id in ipairs(CORNER_IDS) do
		if not lapakOwner[id] then
			cornerId = id
			break
		end
	end
	if not cornerId then
		return false, "Lapak pojokan sudah penuh"
	end
	if not DataManager.DeductCoins(player, Config.Lapaks.CornerRentPerSession) then
		return false, "Perak tidak cukup untuk sewa pojokan"
	end
	lapakOwner[entry.LapakId] = nil
	entry.LapakId = cornerId
	entry.CornerRented = true
	lapakOwner[cornerId] = player
	player:SetAttribute("LapakId", cornerId)
	return true, "Pindah ke lapak pojokan Lapak_" .. cornerId
end

function SessionManager.BuyHarianTicket(player: Player): (boolean, string)
	if state ~= "WAITING" then
		return false, "Tiket Mancing Harian hanya saat fase WAITING"
	end
	if harianTicket[player] then
		return false, "Tiket harian sudah aktif"
	end
	if not DataManager.DeductCoins(player, Config.Tickets.MancingHarian) then
		return false, "Perak tidak cukup untuk tiket harian"
	end
	harianTicket[player] = true
	return true, "Tiket Mancing Harian aktif"
end

function SessionManager.CanPlayerFish(player: Player): (boolean, string?, string)
	if state == "ACTIVE" then
		if participants[player] then
			return true, "GALATAMA", "Peserta lomba"
		end
		return false, nil, "Bukan peserta ronde ini"
	elseif state == "WAITING" then
		if harianTicket[player] then
			return true, "HARIAN", "Tiket harian aktif"
		end
		return false, nil, "Beli tiket Mancing Harian dulu"
	end
	return false, nil, "Sesi sedang pengumuman hasil"
end

function SessionManager.RecordCatch(player: Player, fishWeight: number, isIkanPita: boolean)
	local entry = participants[player]
	if state ~= "ACTIVE" or not entry then
		return
	end
	entry.CatchCount += 1
	entry.TotalWeight += fishWeight
	if fishWeight > entry.Heaviest then
		entry.Heaviest = fishWeight
	end
	if isIkanPita then
		entry.IkanPita = true
	end
end

_G.SessionManager = SessionManager

local function prizeFor(count: number): number
	for _, scale in ipairs(Config.PrizeScale) do
		if count >= scale.MinParticipants and count <= scale.MaxParticipants then
			-- Hadiah naik mengikuti jumlah peserta di dalam rentang skala.
			local span = scale.MaxParticipants - scale.MinParticipants
			local ratio = span > 0 and (count - scale.MinParticipants) / span or 1
			return math.floor(scale.MinPrize + (scale.MaxPrize - scale.MinPrize) * ratio)
		end
	end
	return 0
end

local function startActive()
	ikanPitaAvailable = false
	for player in pairs(participants) do
		local data = DataManager.GetData(player)
		if data and data.EquippedRod == "patis" then
			data.FreeRodSessionsLeft = math.max(0, data.FreeRodSessionsLeft - 1)
			if data.FreeRodSessionsLeft <= 0 then
				local hasPermanent = false
				for _, rodId in ipairs(data.OwnedRods) do
					if rodId == "fiber" or rodId == "karbon" or rodId == "keramat" then
						hasPermanent = true
					end
				end
				if not hasPermanent then
					data.EquippedRod = "pinjaman"
				end
			end
			DataManager.SyncClientData(player)
		end
	end
end

local function finishResults()
	local count = participantCount()
	if count > 0 then
		local totalPrize = prizeFor(count)
		local indukWinner, prestasiWinner = nil, nil
		local bestHeaviest, bestTotal = -1, -1
		for player, entry in pairs(participants) do
			if entry.Heaviest > bestHeaviest then
				bestHeaviest = entry.Heaviest
				indukWinner = player
			end
			if entry.TotalWeight > bestTotal then
				bestTotal = entry.TotalWeight
				prestasiWinner = player
			end
		end
		-- Hadiah dibagi Juara Induk & Prestasi; satu pemenang yang sama dapat penuh.
		if indukWinner and indukWinner == prestasiWinner then
			DataManager.AddCoins(indukWinner, totalPrize)
		else
			local half = math.floor(totalPrize / 2)
			if indukWinner then
				DataManager.AddCoins(indukWinner, totalPrize - half)
			end
			if prestasiWinner then
				DataManager.AddCoins(prestasiWinner, half)
			end
		end
	end

	participants = {}
	lapakOwner = {}
	harianTicket = {}
	ikanPitaAvailable = false
	for _, player in ipairs(Players:GetPlayers()) do
		player:SetAttribute("LapakId", 0)
	end
end

Players.PlayerRemoving:Connect(function(player)
	local entry = participants[player]
	if entry then
		lapakOwner[entry.LapakId] = nil
		participants[player] = nil
	end
	harianTicket[player] = nil
end)

task.spawn(function()
	while true do
		SessionUpdate:FireAllClients(state, timeLeft, leaderboardData())
		task.wait(1)
		timeLeft -= 1

		if state == "ACTIVE" and not ikanPitaAvailable
			and timeLeft <= Config.Session.ACTIVE / 2
			and participantCount() >= Config.CatchTables.ACTIVE.IkanPitaMinParticipants then
			ikanPitaAvailable = true
		end

		if timeLeft <= 0 then
			if state == "WAITING" then
				state = "ACTIVE"
				timeLeft = Config.Session.ACTIVE
				startActive()
			elseif state == "ACTIVE" then
				state = "RESULTS"
				timeLeft = Config.Session.RESULTS
				finishResults()
			else
				state = "WAITING"
				timeLeft = Config.Session.WAITING
			end
		end
	end
end)
