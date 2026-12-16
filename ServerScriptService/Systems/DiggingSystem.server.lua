-- DiggingSystem.server.lua — GALATAMA: LELE
-- Nyangkul cacing gratis di kebun belakang (ARCHITECTURE.md S3 & S6.6).
-- Server-authoritative: validasi jarak + cooldown + batas tas di server,
-- titik galian langsung pindah acak supaya tidak bisa AFK di satu titik.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local DigWorm = ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("DigWorm", 10)

-- Tunggu DataManager siap (urutan start script tidak dijamin).
while not _G.DataManager do
	task.wait(0.1)
end
local DataManager = _G.DataManager

local MAX_DISTANCE = 18 -- studs, anti-exploit gali jarak jauh
local COOLDOWN = 2 -- detik per player

local lastDigAt: { [Player]: number } = {}

-- Pindahkan spot ke titik acak baru di kebun belakang (sisi Selatan,
-- di belakang deret Lapak_9..15, di luar PondZone dan Lapaks).
local function relocateSpot(spot: BasePart)
	local pond = Workspace:FindFirstChild("PondZone")
	local centerX, halfLength, gardenMinZ, gardenMaxZ = 0, 55, 36, 52
	if pond and pond:IsA("BasePart") then
		centerX = pond.Position.X
		-- x dibatasi 70: spot tidak boleh pindah masuk bangunan warung (x>=77)
		halfLength = math.min(70, math.max(10, pond.Size.X / 2 - 5))
		gardenMinZ = pond.Position.Z + pond.Size.Z / 2 + 24 -- z>=50, di kebun belakang
		gardenMaxZ = pond.Position.Z + pond.Size.Z / 2 + 34
	end

	-- Jauhkan dari posisi lama supaya pemain benar-benar harus jalan lagi.
	local newPosition = spot.Position
	for _ = 1, 10 do
		local candidate = Vector3.new(
			centerX + math.random(-math.floor(halfLength), math.floor(halfLength)),
			spot.Position.Y,
			math.random(math.ceil(gardenMinZ), math.floor(gardenMaxZ))
		)
		newPosition = candidate
		if (candidate - spot.Position).Magnitude >= 12 then
			break
		end
	end
	spot.CFrame = CFrame.new(newPosition)
end

DigWorm.OnServerEvent:Connect(function(player: Player, spotName: string)
	if type(spotName) ~= "string" then
		return
	end

	local digSpots = Workspace:FindFirstChild("DigSpots")
	local spot = digSpots and digSpots:FindFirstChild(spotName)
	if not spot or not spot:IsA("BasePart") then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	if (root.Position - spot.Position).Magnitude > MAX_DISTANCE then
		return
	end

	local now = os.clock()
	if lastDigAt[player] and now - lastDigAt[player] < COOLDOWN then
		return
	end

	local data = DataManager.GetData(player)
	if not data then
		return
	end
	local maxBag = Config.Digging.MaxBag
	if data.Baits.cacing >= maxBag then
		return
	end

	lastDigAt[player] = now
	local gained = math.random(Config.Digging.MinPerDig, Config.Digging.MaxPerDig)
	data.Baits.cacing = math.min(maxBag, data.Baits.cacing + gained)
	DataManager.SyncClientData(player)

	relocateSpot(spot)
end)

Players.PlayerRemoving:Connect(function(player)
	lastDigAt[player] = nil
end)
