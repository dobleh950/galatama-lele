-- FishingSystem.server.lua — GALATAMA: LELE
-- Mekanik mancing server-authoritative (ARCHITECTURE.md S4 & S6):
-- CastRod -> validasi empang/sesi/gear/umpan -> timer gigitan -> RNG Config
-- -> HookFish -> ReelResult (anti instant-win) -> Perak + skor lomba.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local CastRod = Remotes:WaitForChild("CastRod", 10)
local HookFish = Remotes:WaitForChild("HookFish", 10)
local ReelResult = Remotes:WaitForChild("ReelResult", 10)
local CastRejected = Remotes:WaitForChild("CastRejected", 10)
local WeeklyLeaderboard = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("WeeklyLeaderboard"))
local KopiBuff = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("KopiBuff"))
local SoundFX = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("SoundFX"))
KopiBuff.startExpiryLoop()
local DrinkKopi = Remotes:WaitForChild("DrinkKopi", 10)
DrinkKopi.OnServerEvent:Connect(function(player)
	if (player:GetAttribute("KopiCooldown") or 0) > os.time() then return end
	player:SetAttribute("KopiCooldown", os.time() + 2)
	KopiBuff.apply(player)
end)

while not _G.DataManager or not _G.SessionManager do
	task.wait(0.1)
end
local DataManager = _G.DataManager
local SessionManager = _G.SessionManager

local PendingCatches: { [Player]: table } = {}
local activeCast: { [Player]: boolean } = {}

-- Mode berasal dari SessionManager, bukan nama kolam yang dikirim client.
local function castError(player: Player, mode: string, target: Vector3): string?
	local daily = mode == "HARIAN"
	local pond = Workspace:FindFirstChild(daily and "PondHarian" or "PondGalatama")
	if not pond or not pond:IsA("BasePart") then return "Empang belum siap" end
	local half = pond.Size / 2
	local hit = target - pond.Position
	if not (math.abs(hit.X) <= half.X and math.abs(hit.Z) <= half.Z and math.abs(hit.Y - half.Y) <= 0.5) then
		return daily and "Mancing Harian di empang selatan" or "Lempar ke Empang Galatama"
	end
	local pos = player.Character.HumanoidRootPart.Position
	if daily then
		local offset = pos - pond.Position
		local dx = math.max(0, math.abs(offset.X) - half.X)
		local dz = math.max(0, math.abs(offset.Z) - half.Z)
		if dx*dx + dz*dz > 49 or pos.Y < target.Y or (pos - target).Magnitude > 26 then
			return "Dekati tepi Empang Harian"
		end
		return nil
	end
	local id = player:GetAttribute("LapakId")
	local lapaks = Workspace:FindFirstChild("Lapaks")
	local lapak = id and lapaks and lapaks:FindFirstChild("Lapak_" .. id)
	if not lapak or not lapak:IsA("BasePart") then return "Tunggu undian lapak" end
	local offset = pos - lapak.Position
	if math.abs(offset.X) >= lapak.Size.X/2 or math.abs(offset.Z) > 4 or pos.Y < target.Y then
		return "Kembali ke L" .. id .. " untuk memancing"
	end
	-- Batasi ke lajur sendiri dan setengah kolam terdekat agar tali tidak silang.
	local side = math.sign(lapak.Position.Z - pond.Position.Z)
	if math.abs(target.X - lapak.Position.X) >= lapak.Size.X/2 or hit.Z * side < 1 then
		return "Lempar lurus di depan L" .. id
	end
	return nil
end

local function playerAtCorner(player: Player): boolean
	local lapakId = player:GetAttribute("LapakId")
	if not lapakId or lapakId == 0 then
		return false
	end
	local lapaks = Workspace:FindFirstChild("Lapaks")
	local lapak = lapaks and lapaks:FindFirstChild("Lapak_" .. lapakId)
	return lapak ~= nil and lapak:GetAttribute("IsCorner") == true
end

local function rollCatch(mode: string, essenBonus: boolean): table
	local table_ = mode == "HARIAN" and Config.CatchTables.WAITING or Config.CatchTables.ACTIVE
	local roll = math.random() * 100
	-- Essen: geser roll ke hasil lebih berat (entri urut ringan -> berat di Config).
	if essenBonus then
		roll = math.min(99.99, roll + 8)
	end
	local cumulative = 0
	local chosen = table_.Entries[1]
	for _, entry in ipairs(table_.Entries) do
		cumulative += entry.Chance
		if roll < cumulative then
			chosen = entry
			break
		end
	end

	-- Kunci anti-farming Ikan Pita.
	if chosen.Id == "ikan_pita" and not SessionManager.IsIkanPitaAvailable() then
		for _, entry in ipairs(table_.Entries) do
			if entry.Id == "lele_sedang" then
				chosen = entry
				break
			end
		end
	end

	local weight = chosen.Weight or 0
	local sellValue = chosen.Sell or 0
	if chosen.Id == "lele_kecil" then
		weight = math.random(3, 10) / 10 -- 0.3-1.0 kg
	elseif chosen.Id == "lele_sedang" then
		weight = math.random(15, 40) / 10 -- 1.5-4.0 kg
	elseif chosen.Id == "lele_babon" then
		weight = math.random(81, 140) / 10 -- >8 kg
		sellValue = math.random(chosen.SellMin or 20, chosen.SellMax or 30)
	elseif chosen.Id == "ikan_pita" then
		weight = math.random(30, 60) / 10
	end

	return {
		Id = chosen.Id,
		Name = chosen.Name,
		Weight = weight,
		SellValue = sellValue,
		IsIkanPita = chosen.Id == "ikan_pita",
	}
end

-- Joran efektif: pinjaman aktif dipakai; joran sendiri yang sedang
-- dipinjamkan (LockOwnerRodWhileLent) fallback ke joran lain/dasar.
-- OwnedRods tidak pernah diubah untuk pinjaman (session-only SocialManager).
local function GetEffectiveRod(player: Player, data: table): string
	local social = _G.SocialManager
	if social then
		local borrowed = social.GetBorrowedRodId(player)
		if borrowed and Config.Rods[borrowed] then
			return borrowed
		end
		local lent = social.GetLentRodId(player)
		if lent and Config.Social.LockOwnerRodWhileLent and data.EquippedRod == lent then
			local best, bestPower = nil, -1
			for _, rodId in ipairs(data.OwnedRods or {}) do
				local rod = Config.Rods[rodId]
				if rod and rodId ~= lent and rod.Power > bestPower then
					best, bestPower = rodId, rod.Power
				end
			end
			if best then
				return best
			end
			if data.FreeRodSessionsLeft > 0 then
				return "patis"
			end
			return "pinjaman"
		end
	end
	return data.EquippedRod
end

local function difficultyFor(data: table, weight: number, rodId: string, lineId: string?): number
	local rod = Config.Rods[rodId]
	local line = Config.Lines[lineId or data.EquippedLine]
	local power = (rod and rod.Power or 0.8) * (line and line.Strength or 1)
	-- Babon 8kg+ di joran pinjaman (power 0.8) mendekati 1.0; gear tinggi menstabilkan.
	return math.clamp(0.1 + (weight / 12) / power, 0.1, 1.0)
end

-- Joran patah: Karbon ke bawah (patis/pinjaman/fiber/karbon) patah saat
-- tension 100% memakai ikan >= 10 kg; Keramat (di atas Karbon) aman.
local LOW_RODS = { patis = true, pinjaman = true, fiber = true, karbon = true }

local function isLowRod(rodId: string): boolean
	return LOW_RODS[rodId] == true
end

local function updateTension(player: Player, pending: table, dt: number): number
	local data = DataManager.GetData(player)
	if not data then return 0 end
	local rodId = pending.RodId or data.EquippedRod
	local lineId = pending.LineId or data.EquippedLine
	local difficulty = difficultyFor(data, pending.Weight, rodId, lineId)
	local previous = pending.Tension or 0.35
	local nextTension = math.clamp(previous + dt * (0.25 + difficulty * 0.75), 0, 1)
	if previous < 1 and nextTension >= 1 then
		data.LineHits = (data.LineHits or 0) + 1 -- transisi naik ke 100% (debounce edge)
	end
	pending.Tension = nextTension
	pending.TensionAt = os.clock()
	return difficulty
end

local function breakRod(player: Player, data: table, rodId: string)
	if rodId == "patis" then
		data.FreeRodSessionsLeft = 0
	end
	local idx = table.find(data.OwnedRods or {}, rodId)
	if idx then table.remove(data.OwnedRods, idx) end
	local fallback
	for _, id in ipairs(data.OwnedRods or {}) do
		local rod = Config.Rods[id]
		if rod and (not fallback or rod.Power > Config.Rods[fallback].Power) then fallback = id end
	end
	data.EquippedRod = fallback or "none"
	DataManager.SyncClientData(player)
	local msg = "Joran patah! Beban terlalu berat (>10 kg)."
	if fallback then
		msg = msg .. " Dipakai " .. Config.Rods[fallback].Name .. "."
	else
		msg = msg .. " Cek WARUNG untuk ganti/jualan."
	end
	ReelResult:FireClient(player, { cancel = true, message = msg })
end

local function lineLimit(data, pending)
	local line = Config.Lines[pending.LineId or data.EquippedLine]
	return (line and line.SnapAt or 5), (line and line.Name or "Senar")
end

local function snapLineIfBroken(player, data, pending)
	local limit, name = lineLimit(data, pending)
	local hits = data.LineHits or 0
	if pending.Tension < 1 or hits < limit then return false end
	PendingCatches[player] = nil
	data.LineHits = 0
	data.EquippedLine = "none" -- turunkan status senar; cast pakai fallback standar
	DataManager.SyncClientData(player)
	ReelResult:FireClient(player, { cancel = true, message = string.format("%s putus! (%d/%d mentok 100%%)", name, hits, limit) })
	return true
end

local function inMatingZone(player, mode)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	if mode == "HARIAN" then
		local pond = Workspace:FindFirstChild("PondHarian")
		if not pond or not pond:IsA("BasePart") then return false end
		local half = pond.Size / 2
		local offset = root.Position - pond.Position
		return math.abs(offset.X) <= half.X + 10 and math.abs(offset.Z) <= half.Z + 10 and root.Position.Y >= pond.Position.Y - 2
	end
	local lapakId = player:GetAttribute("LapakId")
	local lapaks = Workspace:FindFirstChild("Lapaks")
	local lapak = lapakId and lapaks and lapaks:FindFirstChild("Lapak_" .. lapakId)
	if not lapak or not lapak:IsA("BasePart") then return false end
	local offset = root.Position - lapak.Position
	return math.abs(offset.X) <= lapak.Size.X / 2 + 10 and math.abs(offset.Z) <= 12 and root.Position.Y >= lapak.Position.Y - 2
end

CastRod.OnServerEvent:Connect(function(player, targetPosition, baitId, essenId)
	if activeCast[player] or PendingCatches[player] then
		return
	end
	if not player.Character or not player.Character:FindFirstChild("HumanoidRootPart") then
		return
	end
	if typeof(targetPosition) ~= "Vector3" then
		return
	end

	local allowed, mode, reason = SessionManager.CanPlayerFish(player)
	if not allowed or not mode then
		CastRejected:FireClient(player, reason or "Belum bisa mancing")
		return
	end

	local problem = castError(player, mode, targetPosition)
	if problem then
		CastRejected:FireClient(player, problem)
		return
	end

	local data = DataManager.GetData(player)
	if not data then
		return
	end
	if data.EquippedRod == "patis" and data.FreeRodSessionsLeft <= 0 then
		data.EquippedRod = "pinjaman"
	end
	local effectiveRod = GetEffectiveRod(player, data)
	if effectiveRod == "none" then
		CastRejected:FireClient(player, "Joran belum kepasang, cek WARUNG")
		return
	end
	-- Senar Pinjaman Panitia: belum punya senar tetap bisa mancing (anti-softlock).
	local effectiveLine = data.EquippedLine
	if effectiveLine == "none" or not Config.Lines[effectiveLine] then
		effectiveLine = "standar"
	end
	if baitId ~= "cacing" and baitId ~= "pelet" then
		return
	end
	if (data.Baits[baitId] or 0) < 1 then
		CastRejected:FireClient(player, "Umpan habis, beli/nyangkul dulu")
		return
	end

	local useEssen = essenId ~= nil and essenId ~= "" and essenId ~= "none"
	if useEssen and (data.Essens[essenId] or 0) < 1 then
		CastRejected:FireClient(player, "Essen habis")
		return
	end

	-- Lemparan valid: potong umpan (+essen) di server.
	data.Baits[baitId] -= 1
	if useEssen then
		data.Essens[essenId] -= 1
	end
	DataManager.SyncClientData(player)
	activeCast[player] = true

	local catchTable = mode == "HARIAN" and Config.CatchTables.WAITING or Config.CatchTables.ACTIVE
	local delay = math.random(catchTable.BiteDelayMin * 10, catchTable.BiteDelayMax * 10) / 10
	if mode == "GALATAMA" then
		if baitId == "pelet" then
			delay *= 0.85
		end
		if useEssen then
			delay *= 0.8
		end
		if playerAtCorner(player) then
			delay *= 0.85
		end
	end
	delay *= KopiBuff.factor(player)

	task.delay(delay, function()
		activeCast[player] = nil
		if not player:IsDescendantOf(Players) then
			return
		end
		-- Sesi bisa berganti selama menunggu gigitan; cek ulang izin.
		local stillAllowed, stillMode = SessionManager.CanPlayerFish(player)
		if not stillAllowed or stillMode ~= mode then
			CastRejected:FireClient(player, "Sesi berubah, lempar lagi di empang yang sesuai")
			return
		end

		local catch = rollCatch(mode, useEssen)
		local difficulty = difficultyFor(data, catch.Weight, effectiveRod, effectiveLine)
		PendingCatches[player] = {
			Mode = mode,
			Id = catch.Id,
			Name = catch.Name,
			Weight = catch.Weight,
			SellValue = catch.SellValue,
			IsIkanPita = catch.IsIkanPita,
			RodId = effectiveRod,
			LineId = effectiveLine,
			Tension = 0.35,
			TensionAt = os.clock(),
			hookTime = os.clock(),
		}
		HookFish:FireClient(player, catch.Weight, difficulty, catch.IsIkanPita)

		-- Timeout 20 detik: client diam/disconnect tidak mengunci state.
		task.delay(20, function()
			local pending = PendingCatches[player]
			if pending and os.clock() - pending.hookTime >= 20 then
				PendingCatches[player] = nil
			end
		end)
	end)
end)

ReelResult.OnServerEvent:Connect(function(player, success)
	local pending = PendingCatches[player]
	if not pending then
		return
	end
	-- Anti-exploit instant-win.
	if os.clock() - pending.hookTime < 0.8 then
		return
	end
	local data = DataManager.GetData(player)
	updateTension(player, pending, math.max(0, os.clock() - (pending.TensionAt or pending.hookTime)))
	if snapLineIfBroken(player, data, pending) then
		return
	end
	if pending.Tension >= 1 and pending.Weight >= 10 and isLowRod(pending.RodId) then
		PendingCatches[player] = nil
		if data then
			breakRod(player, data, pending.RodId)
		end
		return
	end
	PendingCatches[player] = nil

	if success ~= true then
		return -- ikan lepas / senar putus
	end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		SoundFX.play(root, Config.Sounds.SplashSoundId, 0.6, 60)
	end
	local reward = math.floor(pending.SellValue)
	if reward > 0 and DataManager.AddCoins(player, reward) then
		local name = pending.Name or (pending.IsIkanPita and "Ikan Pita" or (pending.Id == "sampah" and "Sampah" or "Lele"))
		ReelResult:FireClient(player, {
			kind = "catch",
			message = string.format("Dapat %s %.1f kg (+%s)",
				name, pending.Weight, Config.FormatPerak(reward)),
		})
	end
	if pending.Mode == "GALATAMA" and pending.Weight > 0 and pending.Id ~= "sampah" then
		SessionManager.RecordCatch(player, pending.Weight, pending.IsIkanPita)
	end
	if pending.Weight > 0 and pending.Id ~= "sampah" then
		WeeklyLeaderboard.record(player, pending.Weight)
	end
end)

-- Simulasi tension server-side: ketegangan naik tiap dt; 100% + ikan >= 10 kg
-- pada joran Karbon ke bawah langsung patah dan sesi tarikan dibatalkan.
task.spawn(function()
	while true do
		task.wait(0.1)
		for player, pending in pairs(PendingCatches) do
			local data = DataManager.GetData(player)
			if not data then
				PendingCatches[player] = nil
			else
				local effective = GetEffectiveRod(player, data)
				if data.EquippedRod == "none" or effective == "none" or not inMatingZone(player, pending.Mode) then
					PendingCatches[player] = nil
					ReelResult:FireClient(player, { cancel = true, message = "Mancing dibatalkan (joran dilepas / keluar area)." })
				else
					updateTension(player, pending, 0.1)
					if snapLineIfBroken(player, data, pending) then
						-- sesi sudah dibatalkan
					elseif pending.Tension >= 1 and pending.Weight >= 10 and isLowRod(pending.RodId) then
						PendingCatches[player] = nil
						breakRod(player, data, pending.RodId)
					end
				end
			end
		end
	end
end)

Players.PlayerRemoving:Connect(function(player)
	PendingCatches[player] = nil
	activeCast[player] = nil
end)