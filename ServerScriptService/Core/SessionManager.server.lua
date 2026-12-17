-- SessionManager.server.lua — GALATAMA: LELE
-- Siklus WAITING/ACTIVE/RESULTS (ARCHITECTURE.md S6), SessionUpdate tiap 1 detik (S4),
-- API antar-script _G.SessionManager untuk ShopSystem & FishingSystem.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local SessionAccess = require(script.Parent:WaitForChild("SessionAccess"))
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

local CORNER_IDS = Config.Lapaks.CornerIds
local finalRows = {}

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

-- Satu snapshot untuk papan fisik di plaza dan panel hasil di layar.
local function updateStandings(rows)
	local decor = game:GetService("Workspace"):FindFirstChild("EmpangDecor")
	local board = decor and decor:FindFirstChild("PapanKlasemen")
	local score = board and board:FindFirstChild("Skor", true)
	if not score then return end
	local text
	if state == "WAITING" then
		text = string.format("Pendaftaran dibuka\n%d / %d peserta", #rows, Config.Lapaks.Total)
	elseif #rows == 0 then
		text = "Belum ada peserta"
	else
		local induk, prestasi = rows[1], rows[1]
		for _, row in ipairs(rows) do
			if row.TotalWeight > prestasi.TotalWeight then prestasi = row end
		end
		text = string.format("%s\nInduk  •  L%d  %s  %.1f kg\nPrestasi  •  L%d  %s  %.1f kg",
			state == "RESULTS" and "HASIL AKHIR" or "SEMENTARA",
			induk.LapakId, induk.PlayerName, induk.Heaviest,
			prestasi.LapakId, prestasi.PlayerName, prestasi.TotalWeight)
	end
	if score.Text ~= text then score.Text = text end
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
	if participantCount() >= 15 then
		return false, "Semua lapak penuh"
	end
	if not DataManager.Pay(player, Config.Tickets.Galatama, true) then
		return false, "Perak tidak cukup untuk tiket Galatama"
	end
	participants[player] = {
		LapakId = 0, -- diundi saat ACTIVE
		CornerRented = false,
		CornerOwned = data.CornerSpotOwned == true,
		Heaviest = 0,
		TotalWeight = 0,
		CatchCount = 0,
		IkanPita = false,
	}
	player:SetAttribute("LapakId", 0)
	return true, "Terdaftar di sesi Galatama — lapak diundi saat lomba mulai. Tiket hangus jika keluar"
end

function SessionManager.RentCornerLapak(player: Player): (boolean, string)
	if state ~= "WAITING" then
		return false, "Sewa pojokan hanya saat fase WAITING"
	end
	local entry = participants[player]
	if not entry then
		return false, "Daftar Galatama dulu sebelum sewa pojokan"
	end
	if entry.CornerRented or entry.CornerOwned then
		return false, "Sudah punya hak lapak pojokan"
	end
	local cornerRights = 0
	for _, other in pairs(participants) do
		if other.CornerRented or other.CornerOwned then
			cornerRights += 1
		end
	end
	if cornerRights >= #CORNER_IDS then
		return false, "Lapak pojokan sudah penuh"
	end
	if not DataManager.DeductCoins(player, Config.Lapaks.CornerRentPerSession) then
		return false, "Perak tidak cukup untuk sewa pojokan"
	end
	entry.CornerRented = true
	return true, "Hak pojokan sesi ini aktif — nomor lapak diundi saat lomba mulai"
end

function SessionManager.BuyHarianTicket(player: Player): (boolean, string)
	if state ~= "WAITING" then
		return false, "Tiket Mancing Harian hanya saat fase WAITING"
	end
	if harianTicket[player] then
		return false, "Tiket harian sudah aktif"
	end
	if not DataManager.Pay(player, Config.Tickets.MancingHarian, true) then
		return false, "Perak tidak cukup untuk tiket harian"
	end
	harianTicket[player] = true
	return true, "Tiket Mancing Harian aktif"
end

function SessionManager.CanPlayerFish(player: Player): (boolean, string?, string)
	local pond = Workspace:FindFirstChild("PondGalatama")
	local inGalatama = false
	if pond and pond:IsA("BasePart") then
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root then
			local half = pond.Size / 2
			local offset = root.Position - pond.Position
			inGalatama = math.abs(offset.X) <= half.X and math.abs(offset.Z) <= half.Z
		end
	end
	return SessionAccess.decide(state, inGalatama, participants[player] ~= nil, harianTicket[player] == true)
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

local function shuffle(list: table)
	for i = #list, 2, -1 do
		local j = math.random(i)
		list[i], list[j] = list[j], list[i]
	end
end

local function teleportToLapak(player: Player, lapakId: number)
	pcall(function()
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		local lapaks = game:GetService("Workspace"):FindFirstChild("Lapaks")
		local lapak = lapaks and lapaks:FindFirstChild("Lapak_" .. lapakId)
		if not hrp or not lapak or not lapak:IsA("BasePart") then
			return
		end
		local seat = lapak:FindFirstChild("Seat")
		local basePos = seat and seat:IsA("BasePart") and seat.Position or lapak.Position
		local facing = seat and seat.CFrame.LookVector or Vector3.new(0, 0, -math.sign(basePos.Z))
		-- Lepas dari kursi dulu: SeatWeld menahan HRP, teleport saat duduk
		-- akan ketarik balik ke kursi lama.
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Sit then
			local oldSeat = humanoid.SeatPart
			local weld = oldSeat and oldSeat:FindFirstChild("SeatWeld")
			if weld then weld:Destroy() end
			humanoid.Sit = false
		end
		local origin = basePos + Vector3.new(0, 3, 0)
		hrp.CFrame = CFrame.lookAt(origin, origin + facing)
	end)
end

local function drawLapaks()
	local cornerPool, regularPool = {}, {}
	for player, entry in pairs(participants) do
		player:SetAttribute("CornerFullNotice", false)
		if entry.CornerRented or entry.CornerOwned then
			table.insert(cornerPool, player)
		else
			table.insert(regularPool, player)
		end
	end
	shuffle(cornerPool)
	local cornerIds = table.clone(CORNER_IDS)
	shuffle(cornerIds)
	local regularIds = {}
	for id = 1, 15 do
		if not isCorner(id) then
			table.insert(regularIds, id)
		end
	end
	shuffle(regularIds)
	lapakOwner = {}
	for i, player in ipairs(cornerPool) do
		if i <= #cornerIds then
			local id = cornerIds[i]
			participants[player].LapakId = id
			lapakOwner[id] = player
			player:SetAttribute("LapakId", id)
		else
			table.insert(regularPool, player)
			SessionUpdate:FireClient(player, state, timeLeft, leaderboardData())
			player:SetAttribute("CornerFullNotice", true)
		end
	end
	-- Pojokan kosong (hak pojokan <4) masuk pool reguler agar 15 peserta muat.
	for i = #cornerPool + 1, #cornerIds do
		table.insert(regularIds, cornerIds[i])
	end
	shuffle(regularPool)
	shuffle(regularIds)
	for i, player in ipairs(regularPool) do
		local id = regularIds[i]
		if id then
			participants[player].LapakId = id
			lapakOwner[id] = player
			player:SetAttribute("LapakId", id)
		end
	end
	for player, entry in pairs(participants) do
		if entry.LapakId and entry.LapakId > 0 then
			teleportToLapak(player, entry.LapakId)
			local conn
			conn = player.CharacterAdded:Connect(function()
				if conn then conn:Disconnect() end
				if state == "ACTIVE" and participants[player] then
					task.wait(0.5)
					teleportToLapak(player, participants[player].LapakId)
				end
			end)
		end
	end
end

local function startActive()
	drawLapaks()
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
			DataManager.AddPrizeCoins(indukWinner, totalPrize)
		else
			local half = math.floor(totalPrize / 2)
			if indukWinner then
				DataManager.AddPrizeCoins(indukWinner, totalPrize - half)
			end
			if prestasiWinner then
				DataManager.AddPrizeCoins(prestasiWinner, half)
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
		local rows = state == "RESULTS" and finalRows or leaderboardData()
		SessionUpdate:FireAllClients(state, timeLeft, rows)
		updateStandings(rows)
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
				finalRows = leaderboardData()
				finishResults()
			else
				finalRows = {}
				state = "WAITING"
				timeLeft = Config.Session.WAITING
			end
		end
	end
end)