-- ShopSystem.server.lua — GALATAMA: LELE
-- Transaksi warung & pendaftaran sesi (ARCHITECTURE.md S4 & S6).
-- Server-authoritative: harga dari Config, pemotongan hanya lewat
-- _G.DataManager.DeductCoins, selalu diakhiri SyncClientData.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local ShopAction = ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("ShopAction", 10)

-- Tunggu DataManager & SessionManager siap (urutan start script tidak dijamin).
while not _G.DataManager or not _G.SessionManager do
	task.wait(0.1)
end
local DataManager = _G.DataManager
local SessionManager = _G.SessionManager

local function ownsRod(data: table, rodId: string): boolean
	for _, ownedId in ipairs(data.OwnedRods) do
		if ownedId == rodId then
			return true
		end
	end
	return false
end

-- Potong Perak lewat DataManager; false = saldo tidak cukup, data tidak diubah.
local function pay(player: Player, priceUnit: number): boolean
	return DataManager.DeductCoins(player, priceUnit)
end

local function notEnough(priceUnit: number): (boolean, string)
	return false, "Perak tidak cukup, butuh " .. Config.FormatPerak(priceUnit)
end

local handlers: { [string]: (Player, table, string) -> (boolean, string) } = {}

handlers.buy_rod = function(player, data, itemId)
	local rod = Config.Rods[itemId]
	if not rod then
		return false, "Joran tidak dikenal"
	end
	if itemId == "patis" then
		if not pay(player, rod.Price) then
			return notEnough(rod.Price)
		end
		data.FreeRodSessionsLeft = rod.SessionLimit
		data.EquippedRod = "patis"
		DataManager.SyncClientData(player)
		return true, rod.Name .. " dibeli, jatah " .. rod.SessionLimit .. " sesi"
	end
	if not rod.Permanent then
		return false, rod.Name .. " tidak dijual di warung"
	end
	if ownsRod(data, itemId) then
		return false, rod.Name .. " sudah dimiliki"
	end
	if not pay(player, rod.Price) then
		return notEnough(rod.Price)
	end
	table.insert(data.OwnedRods, itemId)
	data.EquippedRod = itemId
	DataManager.SyncClientData(player)
	return true, rod.Name .. " dibeli dan dipakai"
end

handlers.equip_rod = function(player, data, itemId)
	if itemId == "none" then
		data.EquippedRod = "none"
	elseif itemId == "pinjaman" then
		data.EquippedRod = "pinjaman"
	elseif itemId == "patis" then
		if data.FreeRodSessionsLeft <= 0 then
			return false, "Jatah Joran Patis sudah habis, beli lagi di warung"
		end
		data.EquippedRod = "patis"
	elseif ownsRod(data, itemId) then
		data.EquippedRod = itemId
	else
		return false, "Joran itu belum dimiliki"
	end
	DataManager.SyncClientData(player)
	if itemId == "none" then
		return true, "Joran dilepas (OFF)"
	end
	local rod = Config.Rods[itemId]
	return true, "Memakai " .. (rod and rod.Name or itemId)
end

handlers.buy_line = function(player, data, itemId)
	local line = Config.Lines[itemId]
	if not line then
		return false, "Senar tidak dikenal"
	end
	-- Senar PE belum ada harga di Config (0): fallback 150 unit.
	local price = line.Price
	if price <= 0 then
		price = 150
	end
	if not pay(player, price) then
		return notEnough(price)
	end
	data.EquippedLine = itemId
	DataManager.SyncClientData(player)
	return true, line.Name .. " dibeli dan dipakai"
end

handlers.buy_bait = function(player, data, itemId)
	local packs = {
		cacing_5 = "cacing",
		pelet_10 = "pelet",
	}
	local baitId = packs[itemId]
	local bait = baitId and Config.Baits[baitId]
	if not bait then
		return false, "Paket umpan tidak dikenal"
	end
	if not pay(player, bait.Price) then
		return notEnough(bait.Price)
	end
	data.Baits[baitId] += bait.PackSize
	DataManager.SyncClientData(player)
	return true, bait.Name .. " dibeli, stok sekarang " .. data.Baits[baitId]
end

handlers.buy_essen = function(player, data, itemId)
	local essen = Config.Essens[itemId]
	if not essen then
		return false, "Essen tidak dikenal"
	end
	if not pay(player, essen.Price) then
		return notEnough(essen.Price)
	end
	data.Essens[itemId] = (data.Essens[itemId] or 0) + 1
	DataManager.SyncClientData(player)
	return true, essen.Name .. " dibeli, stok sekarang " .. data.Essens[itemId]
end

handlers.buy_corner_perm = function(player, data, _itemId)
	if data.CornerSpotOwned then
		return false, "Hak milik lapak pojokan sudah dimiliki"
	end
	local price = Config.Lapaks.CornerOwnPermanent
	if not pay(player, price) then
		return notEnough(price)
	end
	data.CornerSpotOwned = true
	DataManager.SyncClientData(player)
	return true, "Hak milik pojokan dibeli. Beri prioritas undian Lapak Pojokan per sesi (slot terbatas 4 kursi/server)."
end

handlers.register_galatama = function(player, _data, _itemId)
	local ok, msg = SessionManager.RegisterGalatama(player)
	DataManager.SyncClientData(player)
	return ok, msg
end

handlers.rent_corner = function(player, _data, _itemId)
	local ok, msg = SessionManager.RentCornerLapak(player)
	DataManager.SyncClientData(player)
	return ok, msg
end

handlers.buy_harian = function(player, _data, _itemId)
	local ok, msg = SessionManager.BuyHarianTicket(player)
	DataManager.SyncClientData(player)
	return ok, msg
end

ShopAction.OnServerInvoke = function(player: Player, actionType: string, itemId: string): (boolean, string)
	if type(actionType) ~= "string" or type(itemId) ~= "string" then
		return false, "Permintaan tidak valid"
	end
	local handler = handlers[actionType]
	if not handler then
		return false, "Aksi warung tidak dikenal"
	end
	local data = DataManager.GetData(player)
	if not data then
		return false, "Data belum selesai dimuat"
	end
	return handler(player, data, itemId)
end
