-- DiggingSystem.server.lua — GALATAMA: LELE
-- Nyangkul cacing gratis di kebun belakang (ARCHITECTURE.md S3 & S6.6).
-- Server-authoritative: validasi jarak + cooldown + batas tas di server,
-- titik galian langsung pindah acak supaya tidak bisa AFK di satu titik.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("Shared", 10):WaitForChild("Config", 10))
local DigWorm = ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("DigWorm", 10)
local SocialNotify = ReplicatedStorage:WaitForChild("Remotes", 10):WaitForChild("SocialNotify", 10)
local SoundFX = require(script.Parent.Parent:WaitForChild("Core"):WaitForChild("SoundFX"))

-- Tunggu DataManager siap (urutan start script tidak dijamin).
while not _G.DataManager do
	task.wait(0.1)
end
local DataManager = _G.DataManager

local COOLDOWN = 2 -- detik per player
local lastDigAt: { [Player]: number } = {}
local digging: { [Player]: boolean } = {}

-- Tujuh slot di satu jalur tanah utara, hanya empat terisi. Setiap galian
-- pindah ke slot kosong, tidak bisa menimpa spot lain atau keluar dari kebun.
local function relocateSpot(spot: BasePart)
	local decor = Workspace:FindFirstChild("EmpangDecor")
	local garden = decor and decor:FindFirstChild("KebunCacing")
	if not garden then return end
	local choices = {}
	for i = -3, 3 do
		local x = garden.Position.X + i * garden.Size.X / 8
		local dest = Vector3.new(x, spot.Position.Y, garden.Position.Z + math.random(-3, 3))
		local free = true
		for _, other in ipairs(spot.Parent:GetChildren()) do
			local gap = other == spot and 12 or 7
			if (dest - other.Position).Magnitude < gap then
				free = false
				break
			end
		end
		if free then table.insert(choices, dest) end
	end
	if #choices > 0 then spot.CFrame = CFrame.new(choices[math.random(#choices)]) end
end

DigWorm.OnServerEvent:Connect(function(player: Player, spotName: string)
	if type(spotName) ~= "string" then
		return
	end
	if digging[player] then
		return -- ritual 5 detik berjalan: tolak spam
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
	if (root.Position - spot.Position).Magnitude > Config.Digging.Range then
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
	digging[player] = true
	local origin = spot.Position
	local sound = SoundFX.play(root, Config.Sounds.DiggingSoundId, 0.55, 50)

	task.wait(Config.Digging.HoldDuration)

	local currentCharacter = player.Character
	local currentRoot = currentCharacter and currentCharacter:FindFirstChild("HumanoidRootPart")
	local stillHere = currentRoot and currentRoot:IsA("BasePart")
			and (currentRoot.Position - origin).Magnitude <= Config.Digging.Range
	if sound then
		SoundFX.stop(sound)
	end
	digging[player] = nil
	if not stillHere or data.Baits.cacing >= maxBag then
		return
	end

	local gained = math.random(Config.Digging.MinPerDig, Config.Digging.MaxPerDig)
	data.Baits.cacing = math.min(maxBag, data.Baits.cacing + gained)
	DataManager.SyncClientData(player)
	SocialNotify:FireClient(player, { kind = "toast", message = "Dapat " .. gained .. " cacing" })
	pcall(relocateSpot, spot)
end)
Players.PlayerRemoving:Connect(function(player)
	lastDigAt[player] = nil
	digging[player] = nil
end)