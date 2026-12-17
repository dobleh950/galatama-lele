-- RedeemCode.server.lua — validasi 100% server, 1 klaim/kode/pemain (DataStore)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local RedeemCode = Remotes:WaitForChild("RedeemCode", 10)
local SocialNotify = Remotes:WaitForChild("SocialNotify", 10)

while not _G.DataManager do
	task.wait(0.1)
end
local DataManager = _G.DataManager

local CLAIM_STORE = "RedeemClaims_v1"
local claimsStore
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(CLAIM_STORE)
	end)
	if ok then
		claimsStore = result
	else
		warn("[Redeem] DataStore tidak tersedia:", result)
	end
end

local function notify(player, message)
	SocialNotify:FireClient(player, { kind = "toast", message = message })
end

local function normalizeCode(value)
	if type(value) ~= "string" then
		return nil
	end
	local code = string.upper(value)
	code = string.gsub(code, "^%s+", "")
	code = string.gsub(code, "%s+$", "")
	if code == "" then
		return nil
	end
	return code
end

RedeemCode.OnServerEvent:Connect(function(player, rawCode)
	local code = normalizeCode(rawCode)
	local reward = code and Config.RedeemCodes[code]
	if not reward then
		notify(player, "Kode tidak valid.")
		return
	end
	if not claimsStore then
		notify(player, "Redeem sementara tidak tersedia. Coba lagi nanti.")
		return
	end

	-- Kunci klaim atomik: dua request cepat/rejoin tidak bisa double-claim.
	local key = "p" .. player.UserId .. "_" .. code
	local claimed = false
	local ok, result = pcall(function()
		claimsStore:UpdateAsync(key, function(old)
			if old then
				return nil
			end
			claimed = true
			return { code = code, claimedAt = os.time() }
		end)
	end)
	if not ok then
		notify(player, "Gagal validasi klaim. Coba lagi.")
		return
	end
	if not claimed then
		notify(player, "Kode ini sudah pernah diklaim.")
		return
	end

	if not DataManager.AddCoins(player, reward) then
		pcall(function()
			claimsStore:RemoveAsync(key)
		end)
		notify(player, "Gagal menambah Perak. Coba lagi.")
		return
	end

	notify(player, "Kode " .. code .. " diklaim: +" .. Config.FormatPerak(reward))
end)