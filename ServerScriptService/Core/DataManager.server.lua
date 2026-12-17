-- DataManager.server.lua — GALATAMA: LELE
-- DataStore GalatamaLele_v1 (ARCHITECTURE.md S5), leaderstats Perak (S6),
-- API antar-script _G.DataManager, ProcessReceipt top-up anti-duplikat.

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))

local DATASTORE_NAME = "GalatamaLele_v1"
local AUTOSAVE_INTERVAL = 120

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(DATASTORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataManager] DataStore tidak tersedia (Studio API?), pakai data sesi saja:", result)
	end
end

-- Skema persis ARCHITECTURE.md S5. Coins integer unit x10 (100 = 10.0 Perak).
local function defaultData()
	return {
		Coins = 100,
		EquippedRod = "none",
		OwnedRods = {},
		FreeRodSessionsLeft = 15,
		EquippedLine = "none",
	LineHits = 0, -- kena mentok 100% (5x standar / 20x PE) sebelum senar putus
		Baits = { cacing = 0, pelet = 0 },
		Essens = {},
		CornerSpotOwned = false,
		DailyWormReceived = 0, -- cacing diterima hari ini (anti tuyul)
		LastWormResetDate = "", -- os.date("!%Y-%m-%d") UTC
		ProcessedPurchases = {},
		KasbonDebt = 0,
		KasbonCredit = 0,
		OwnerGrant200 = false, -- PurchaseId -> true, anti-duplikat ProcessReceipt
	}
end

local function mergeDefaults(data: table): table
	local defaults = defaultData()
	for key, value in pairs(defaults) do
		if data[key] == nil then
			data[key] = value
		end
	end
	if type(data.Baits) ~= "table" then
		data.Baits = { cacing = 0, pelet = 0 }
	end
	data.Baits.cacing = data.Baits.cacing or 0
	data.Baits.pelet = data.Baits.pelet or 0
	if type(data.DailyWormReceived) ~= "number" then
		data.DailyWormReceived = 0
	end
	if type(data.LastWormResetDate) ~= "string" then
		data.LastWormResetDate = ""
	end
	if type(data.KasbonDebt) ~= "number" then
		data.KasbonDebt = 0
	end
	if type(data.KasbonCredit) ~= "number" then
		data.KasbonCredit = 0
	end
	return data
end

local playerData: { [Player]: table } = {}

local function keyFor(player: Player): string
	return "player_" .. player.UserId
end

local function updateLeaderstats(player: Player)
	local data = playerData[player]
	local leaderstats = player:FindFirstChild("leaderstats")
	local perak = leaderstats and leaderstats:FindFirstChild("Perak")
	if data and perak then
		perak.Value = string.format("%.1f", data.Coins / 10)
	end
end

local DataManager = {}

function DataManager.GetData(player: Player): table?
	return playerData[player]
end

-- Reset kuota cacing harian kalau tanggal UTC berganti. Return data (atau nil).
function DataManager.RefreshDailyWormQuota(player: Player): table?
	local data = playerData[player]
	if not data then
		return nil
	end
	local today = os.date("!%Y-%m-%d")
	if data.LastWormResetDate ~= today then
		data.LastWormResetDate = today
		data.DailyWormReceived = 0
	end
	return data
end

function DataManager.SyncClientData(player: Player)
	local data = playerData[player]
	if not data then
		return
	end
	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("EquippedRod", data.EquippedRod)
	player:SetAttribute("FreeRodSessionsLeft", data.FreeRodSessionsLeft)
	player:SetAttribute("EquippedLine", data.EquippedLine)
	player:SetAttribute("BaitCacing", data.Baits.cacing)
	player:SetAttribute("BaitPelet", data.Baits.pelet)
	player:SetAttribute("CornerSpotOwned", data.CornerSpotOwned)
	player:SetAttribute("OwnedRods", table.concat(data.OwnedRods, ","))
	player:SetAttribute("EssenOplosan", data.Essens.oplosan or 0)
	player:SetAttribute("DailyWormReceived", data.DailyWormReceived or 0)
	player:SetAttribute("KasbonDebt", data.KasbonDebt or 0)
	player:SetAttribute("KasbonCredit", data.KasbonCredit or 0)
end

function DataManager.AddCoins(player: Player, amountUnit: number): boolean
	local data = playerData[player]
	if not data then
		return false
	end
	data.Coins += math.floor(amountUnit)
	updateLeaderstats(player)
	DataManager.SyncClientData(player)
	return true
end

function DataManager.DeductCoins(player: Player, amountUnit: number): boolean
	local data = playerData[player]
	local amount = math.floor(amountUnit)
	if not data or amount < 0 or data.Coins < amount then
		return false
	end
	data.Coins -= amount
	updateLeaderstats(player)
	DataManager.SyncClientData(player)
	return true
end

-- Bayar: KasbonCredit diprioritaskan HANYA jika allowKasbon (kebutuhan dasar).
function DataManager.Pay(player: Player, amountUnit: number, allowKasbon: boolean): boolean
	local data = playerData[player]
	local amount = math.floor(amountUnit)
	if not data or amount < 0 then
		return false
	end
	local credit = allowKasbon and math.min(data.KasbonCredit or 0, amount) or 0
	if data.Coins < amount - credit then
		return false
	end
	data.KasbonCredit = (data.KasbonCredit or 0) - credit
	data.Coins -= amount - credit
	updateLeaderstats(player)
	DataManager.SyncClientData(player)
	return true
end

-- Hadiah lomba: cicilan kasbon 50% dulu, sisanya ke Perak biasa.
function DataManager.AddPrizeCoins(player: Player, amountUnit: number): boolean
	local data = playerData[player]
	if not data then
		return false
	end
	local amount = math.floor(amountUnit)
	local repay = math.min(math.floor(amount * Config.Kasbon.RepaymentRate), data.KasbonDebt or 0)
	data.KasbonDebt = (data.KasbonDebt or 0) - repay
	data.Coins += amount - repay
	updateLeaderstats(player)
	DataManager.SyncClientData(player)
	return true
end

_G.DataManager = DataManager

local function loadData(player: Player)
	local data = defaultData()
	if store then
		local ok, saved = pcall(function()
			return store:GetAsync(keyFor(player))
		end)
		if ok and type(saved) == "table" then
			data = mergeDefaults(saved)
		elseif not ok then
			warn("[DataManager] Gagal load data", player.Name, saved)
		end
	end
	playerData[player] = data
	DataManager.RefreshDailyWormQuota(player)

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player
	local perak = Instance.new("StringValue")
	perak.Name = "Perak"
	perak.Value = string.format("%.1f", data.Coins / 10)
	perak.Parent = leaderstats

	if player.UserId == 12195897624 and not data.OwnerGrant200 then
		data.OwnerGrant200 = true
		data.Coins += 2000 -- 200.0 Perak khusus owner @4all212, sekali saja
	end
	DataManager.SyncClientData(player)
end

local function saveData(player: Player)
	local data = playerData[player]
	if not data or not store then
		return
	end
	local ok, err = pcall(function()
		store:SetAsync(keyFor(player), data)
	end)
	if not ok then
		warn("[DataManager] Gagal save data", player.Name, err)
	end
end

Players.PlayerAdded:Connect(loadData)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(loadData, player)
end

Players.PlayerRemoving:Connect(function(player)
	saveData(player)
	playerData[player] = nil
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for player in pairs(playerData) do
			saveData(player)
		end
	end
end)

game:BindToClose(function()
	for player in pairs(playerData) do
		saveData(player)
	end
end)

-- Top-Up Robux: 4 DevProduct dari Config (ProductId 0 = belum diisi, diabaikan).
local productCoins: { [number]: number } = {}
for _, product in ipairs(Config.DevProducts) do
	if product.ProductId ~= 0 then
		productCoins[product.ProductId] = product.Coins
	end
end

MarketplaceService.ProcessReceipt = function(receiptInfo)
	local coins = productCoins[receiptInfo.ProductId]
	if not coins then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local data = playerData[player]
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Anti-duplikat: PurchaseId yang sama tidak boleh memberi Coins dua kali.
	if data.ProcessedPurchases[receiptInfo.PurchaseId] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	data.ProcessedPurchases[receiptInfo.PurchaseId] = true

	DataManager.AddCoins(player, coins)
	saveData(player)
	return Enum.ProductPurchaseDecision.PurchaseGranted
end
