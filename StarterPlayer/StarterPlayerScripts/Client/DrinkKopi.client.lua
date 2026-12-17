-- DrinkKopi.client.lua — tween gelas ke mulut, lalu kirim permintaan minum ke server.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local DrinkKopi = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("DrinkKopi", 10)
local busy = false

local function drink(tool)
	if busy then return end
	local handle = tool:FindFirstChild("Handle")
	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if not handle or not head then return end
	busy = true
	local target = head.CFrame * CFrame.new(0, 1.1, -0.9) * CFrame.Angles(math.rad(140), 0, math.rad(-20))
	local tween = TweenService:Create(handle, TweenInfo.new(1.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = target })
	tween:Play()
	tween.Completed:Wait()
	DrinkKopi:FireServer()
	tool:Destroy()
	busy = false
end

local function bind(tool)
	if tool:GetAttribute("KopiBound") then return end
	tool:SetAttribute("KopiBound", true)
	tool.Activated:Connect(function() drink(tool) end)
end

local function watch(container)
	for _, item in ipairs(container:GetChildren()) do
		if item:IsA("Tool") and item.Name == "KopiHitam" then bind(item) end
	end
	container.ChildAdded:Connect(function(item)
		if item:IsA("Tool") and item.Name == "KopiHitam" then bind(item) end
	end)
end

watch(player:WaitForChild("Backpack"))
player.CharacterAdded:Connect(function(character)
	task.wait(1)
	watch(character)
end)
if player.Character then watch(player.Character) end
