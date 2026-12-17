-- SocialManager.server.lua — GALATAMA: LELE
-- Fitur sosial lapak: kasih/minta cacing & pinjam joran.
-- Server-authoritative, state pinjaman SESSION-ONLY di memori server:
-- OwnedRods di DataStore TIDAK PERNAH diubah untuk pinjaman.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local SocialAction = Remotes:WaitForChild("SocialAction", 10)
local SocialNotify = Remotes:WaitForChild("SocialNotify", 10)
local Social = Config.Social

while not _G.DataManager do
	task.wait(0.1)
end
local DataManager = _G.DataManager

-- State session-only.
local pendingRequests: { [number]: table } = {} -- [targetUserId]
local activeLoans: { [number]: table } = {} -- [borrowerUserId] = {ownerUserId, rodId, expiresAt}
local lentOut: { [number]: table } = {} -- [ownerUserId] = {borrowerUserId, rodId, expiresAt}
local cooldowns: { [number]: { [string]: number } } = {} -- [userId][kind] = os.clock siap lagi
local nextRequestId = 0

local function notify(player: Player?, payload: table)
	if player and player:IsDescendantOf(Players) then
		SocialNotify:FireClient(player, payload)
	end
end

local function toast(player: Player?, message: string)
	notify(player, { kind = "toast", message = message })
end

local function rodName(rodId: string): string
	local rod = Config.Rods[rodId]
	return rod and rod.Name or rodId
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root:IsA("BasePart") and root or nil
end

local function distanceOk(a: Player, b: Player): boolean
	local rootA, rootB = rootOf(a), rootOf(b)
	if not rootA or not rootB then
		return false
	end
	return (rootA.Position - rootB.Position).Magnitude <= Social.MaxInteractionDistance
end

local function cooldownLeft(player: Player, kind: string): number
	local entry = cooldowns[player.UserId]
	if not entry or not entry[kind] then
		return 0
	end
	return math.max(0, entry[kind] - os.clock())
end

local function setCooldown(player: Player, kind: string, seconds: number)
	cooldowns[player.UserId] = cooldowns[player.UserId] or {}
	cooldowns[player.UserId][kind] = os.clock() + seconds
end

local function ownsRod(data: table, rodId: string): boolean
	for _, ownedId in ipairs(data.OwnedRods or {}) do
		if ownedId == rodId then
			return true
		end
	end
	return false
end

local function isNonLoanable(rodId: string): boolean
	for key, value in pairs(Social.NonLoanableRods or {}) do
		if value == rodId or (key == rodId and value == true) then
			return true
		end
	end
	return false
end

-- Joran yang akan dipinjamkan pemilik: yang sedang dipakai bila dimiliki,
-- kalau tidak joran permanen terkuat yang dimiliki & boleh dipinjamkan.
local function pickLoanableRod(owner: Player): string?
	local data = DataManager.GetData(owner)
	if not data then
		return nil
	end
	if ownsRod(data, data.EquippedRod) and not isNonLoanable(data.EquippedRod) then
		return data.EquippedRod
	end
	local best, bestPower = nil, -1
	for _, rodId in ipairs(data.OwnedRods or {}) do
		local rod = Config.Rods[rodId]
		if rod and not isNonLoanable(rodId) and rod.Power > bestPower then
			best, bestPower = rodId, rod.Power
		end
	end
	return best
end

local SocialManager = {}

-- Untuk FishingSystem: pinjaman aktif peminjam / joran pemilik yang sedang keluar.
function SocialManager.GetBorrowedRodId(player: Player): string?
	local loan = activeLoans[player.UserId]
	return loan and loan.rodId or nil
end

function SocialManager.GetLentRodId(player: Player): string?
	local lent = lentOut[player.UserId]
	return lent and lent.rodId or nil
end

_G.SocialManager = SocialManager

local function sendBadge(player: Player)
	local loan = activeLoans[player.UserId]
	if loan then
		local owner = Players:GetPlayerByUserId(loan.ownerUserId)
		notify(player, {
			kind = "badge",
			mode = "borrowed",
			otherName = owner and owner.Name or "?",
			rodName = rodName(loan.rodId),
			expiresAt = loan.expiresAt,
		})
		return
	end
	local lent = lentOut[player.UserId]
	if lent then
		local borrower = Players:GetPlayerByUserId(lent.borrowerUserId)
		notify(player, {
			kind = "badge",
			mode = "lent",
			otherName = borrower and borrower.Name or "?",
			rodName = rodName(lent.rodId),
			expiresAt = lent.expiresAt,
		})
		return
	end
	notify(player, { kind = "badge", mode = "none" })
end

local function endLoan(borrowerUserId: number, reason: string)
	local loan = activeLoans[borrowerUserId]
	if not loan then
		return
	end
	activeLoans[borrowerUserId] = nil
	if lentOut[loan.ownerUserId] and lentOut[loan.ownerUserId].borrowerUserId == borrowerUserId then
		lentOut[loan.ownerUserId] = nil
	end
	local borrower = Players:GetPlayerByUserId(borrowerUserId)
	local owner = Players:GetPlayerByUserId(loan.ownerUserId)
	toast(borrower, reason)
	toast(owner, reason)
	sendBadge(borrower)
	sendBadge(owner)
end

-- Validasi transfer cacing. Return ok, pesan gagal.
-- GiveWorm: from = pengirim, to = penerima. AskWorm: from = pemberi (target), to = peminta.
local function validateWormTransfer(from: Player, to: Player, amount: number): (boolean, string)
	if not from:IsDescendantOf(Players) or not to:IsDescendantOf(Players) then
		return false, "Pemain sudah keluar"
	end
	if not distanceOk(from, to) then
		return false, "Terlalu jauh"
	end
	local fromData = DataManager.GetData(from)
	local toData = DataManager.RefreshDailyWormQuota(to)
	if not fromData or not toData then
		return false, "Data belum selesai dimuat"
	end
	if (fromData.KasbonDebt or 0) > 0 or (fromData.KasbonCredit or 0) > 0 then
		return false, "Lunasi kasbon dulu sebelum kasih cacing."
	end
	if (fromData.Baits.cacing or 0) < amount then
		return false, "Cacing pengirim tidak cukup"
	end
	if (toData.DailyWormReceived or 0) + amount > Social.MaxDailyWormReceived then
		return false, "Kuota cacing harian penuh"
	end
	return true, ""
end

local function executeWormTransfer(from: Player, to: Player, amount: number)
	-- Atomik: tanpa task.wait di antara pengurangan & penambahan.
	local fromData = DataManager.GetData(from)
	local toData = DataManager.GetData(to)
	fromData.Baits.cacing -= amount
	toData.Baits.cacing += amount
	toData.DailyWormReceived = (toData.DailyWormReceived or 0) + amount
	DataManager.SyncClientData(from)
	DataManager.SyncClientData(to)
	toast(from, string.format("Kasih %d cacing ke %s", amount, to.Name))
	toast(to, string.format("Dapat %d cacing dari %s", amount, from.Name))
end

local function validateRodLoan(owner: Player, borrower: Player, rodId: string): (boolean, string)
	if not owner:IsDescendantOf(Players) or not borrower:IsDescendantOf(Players) then
		return false, "Pemain sudah keluar"
	end
	if not distanceOk(owner, borrower) then
		return false, "Terlalu jauh"
	end
	local ownerData = DataManager.GetData(owner)
	if not ownerData then
		return false, "Data belum selesai dimuat"
	end
	if not ownsRod(ownerData, rodId) then
		return false, "Pemilik tidak punya joran itu"
	end
	if isNonLoanable(rodId) then
		return false, rodName(rodId) .. " tidak boleh dipinjamkan"
	end
	if lentOut[owner.UserId] then
		return false, "Joran pemilik sedang dipinjam orang lain"
	end
	if activeLoans[borrower.UserId] then
		return false, "Peminjam masih punya pinjaman aktif"
	end
	return true, ""
end

local function createRequest(from: Player, target: Player, requestType: string, amount: number?, rodId: string?)
	if pendingRequests[target.UserId] then
		toast(from, target.Name .. " sedang ada permintaan lain")
		return
	end
	nextRequestId += 1
	local request = {
		id = nextRequestId,
		type = requestType,
		fromUserId = from.UserId,
		amount = amount,
		rodId = rodId,
		expiresAt = os.time() + Social.RequestTimeoutSec,
	}
	pendingRequests[target.UserId] = request

	local text
	if requestType == "GiveWorm" then
		text = string.format("%s mau kasih %d cacing", from.Name, amount)
	elseif requestType == "AskWorm" then
		text = string.format("%s minta %d cacing", from.Name, amount)
	else
		text = string.format("%s mau pinjam %s", from.Name, rodName(rodId))
	end
	notify(target, {
		kind = "popup",
		requestId = request.id,
		text = text,
		timeoutSec = Social.RequestTimeoutSec,
	})
	toast(from, "Permintaan dikirim ke " .. target.Name)
end

local function handleAccept(target: Player, requestId: any)
	local request = pendingRequests[target.UserId]
	if not request or (requestId ~= nil and request.id ~= requestId) then
		return
	end
	pendingRequests[target.UserId] = nil
	if os.time() > request.expiresAt then
		toast(target, "Permintaan sudah kedaluwarsa")
		return
	end
	local from = Players:GetPlayerByUserId(request.fromUserId)
	if not from then
		toast(target, "Pemain sudah keluar")
		return
	end

	if request.type == "GiveWorm" or request.type == "AskWorm" then
		local giver = request.type == "GiveWorm" and from or target
		local receiver = request.type == "GiveWorm" and target or from
		local amount = math.clamp(math.floor(request.amount or Social.WormTransferDefaultAmount), 1, Social.WormTransferMaxAmount)
		local ok, reason = validateWormTransfer(giver, receiver, amount)
		if not ok then
			toast(giver, reason)
			toast(receiver, reason)
			return
		end
		executeWormTransfer(giver, receiver, amount)
	elseif request.type == "RequestRod" then
		-- from = peminjam, target = pemilik.
		local ok, reason = validateRodLoan(target, from, request.rodId)
		if not ok then
			toast(from, reason)
			toast(target, reason)
			return
		end
		local expiresAt = os.time() + Social.RodLoanDurationSec
		activeLoans[from.UserId] = { ownerUserId = target.UserId, rodId = request.rodId, expiresAt = expiresAt }
		lentOut[target.UserId] = { borrowerUserId = from.UserId, rodId = request.rodId, expiresAt = expiresAt }
		toast(from, "Pinjam " .. rodName(request.rodId) .. " dari " .. target.Name)
		toast(target, rodName(request.rodId) .. " dipinjam " .. from.Name)
		sendBadge(from)
		sendBadge(target)
	end
end

SocialAction.OnServerEvent:Connect(function(player, action, targetUserId, amount)
	if type(action) ~= "string" then
		return
	end

	if action == "Accept" then
		handleAccept(player, targetUserId) -- targetUserId = requestId
		return
	end
	if action == "Decline" then
		local request = pendingRequests[player.UserId]
		if request and (targetUserId == nil or request.id == targetUserId) then
			pendingRequests[player.UserId] = nil
			toast(Players:GetPlayerByUserId(request.fromUserId), player.Name .. " menolak permintaan")
		end
		return
	end
	if action == "ReturnRod" then
		if activeLoans[player.UserId] then
			endLoan(player.UserId, "Joran dikembalikan")
		end
		return
	end
	if action == "RecallRod" then
		local lent = lentOut[player.UserId]
		if lent then
			endLoan(lent.borrowerUserId, "Joran ditarik kembali")
		end
		return
	end

	if action ~= "GiveWorm" and action ~= "AskWorm" and action ~= "RequestRod" then
		return
	end
	if type(targetUserId) ~= "number" or targetUserId == player.UserId then
		return
	end
	local target = Players:GetPlayerByUserId(targetUserId)
	if not target then
		toast(player, "Pemain sudah keluar")
		return
	end
	if not distanceOk(player, target) then
		toast(player, "Terlalu jauh")
		return
	end

	if action == "GiveWorm" or action == "AskWorm" then
		if cooldownLeft(player, "worm") > 0 then
			toast(player, "Tunggu sebentar sebelum minta/kasih cacing lagi")
			return
		end
		local amt = math.clamp(
			math.floor(type(amount) == "number" and amount or Social.WormTransferDefaultAmount),
			1, Social.WormTransferMaxAmount)
		local giver = action == "GiveWorm" and player or target
		local receiver = action == "GiveWorm" and target or player
		local ok, reason = validateWormTransfer(giver, receiver, amt)
		if not ok then
			toast(player, reason)
			return
		end
		setCooldown(player, "worm", Social.WormCooldownSec)
		createRequest(player, target, action, amt, nil)
	else -- RequestRod: player = peminjam, target = pemilik
		if cooldownLeft(player, "rod") > 0 then
			toast(player, "Tunggu sebentar sebelum minta pinjam lagi")
			return
		end
		local rodId = pickLoanableRod(target)
		if not rodId then
			toast(player, target.Name .. " tidak punya joran yang bisa dipinjam")
			return
		end
		local ok, reason = validateRodLoan(target, player, rodId)
		if not ok then
			toast(player, reason)
			return
		end
		setCooldown(player, "rod", Social.RodLoanCooldownSec)
		createRequest(player, target, action, nil, rodId)
	end
end)

-- ProximityPrompt "Lapak" di tiap karakter (client menyembunyikan milik sendiri).
local function setupPrompt(player: Player, character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SocialPrompt"
	prompt.ActionText = "Lapak"
	prompt.ObjectText = player.Name
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 8
	prompt.Parent = root
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		setupPrompt(player, character)
	end)
	if player.Character then
		task.spawn(setupPrompt, player, player.Character)
	end
end
Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	onPlayerAdded(player)
end

Players.PlayerRemoving:Connect(function(player)
	pendingRequests[player.UserId] = nil
	for targetUserId, request in pairs(pendingRequests) do
		if request.fromUserId == player.UserId then
			pendingRequests[targetUserId] = nil
		end
	end
	-- Pinjaman anti-hilang: siapa pun yang keluar, entri langsung dibersihkan.
	if activeLoans[player.UserId] then
		endLoan(player.UserId, "Joran kembali (peminjam keluar)")
	end
	local lent = lentOut[player.UserId]
	if lent then
		endLoan(lent.borrowerUserId, "Joran kembali (pemilik keluar)")
	end
	cooldowns[player.UserId] = nil
end)

-- Loop ringan: kedaluwarsa permintaan & pinjaman.
task.spawn(function()
	while true do
		task.wait(1)
		local now = os.time()
		for targetUserId, request in pairs(pendingRequests) do
			if now > request.expiresAt then
				pendingRequests[targetUserId] = nil
			end
		end
		local expired = {}
		for borrowerUserId, loan in pairs(activeLoans) do
			if now >= loan.expiresAt then
				table.insert(expired, borrowerUserId)
			end
		end
		for _, borrowerUserId in ipairs(expired) do
			endLoan(borrowerUserId, "Waktu pinjam joran habis, joran kembali")
		end
	end
end)
