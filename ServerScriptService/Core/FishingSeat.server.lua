-- FishingSeat.server.lua — bangku mancing: matikan auto-duduk, duduk lewat ProximityPrompt.
local Workspace = game:GetService("Workspace")

local configured = setmetatable({}, { __mode = "k" })

local function objectText(seat)
	local node = seat.Parent
	while node and node ~= Workspace do
		local name = node.Name or ""
		if name == "BangkuHarian" then return "Kursi Harian" end
		local id = name:match("^Lapak_(%d+)$")
		if id then return "Lapak " .. id end
		node = node.Parent
	end
	return "Lapak"
end

local function configure(seat)
	if not seat:IsA("Seat") or configured[seat] then return end
	configured[seat] = true
	seat.CanTouch = false
	seat.Disabled = seat.Occupant == nil
	local existing = seat:FindFirstChildOfClass("ProximityPrompt")
	if seat:GetAttribute("BenchPrompt") and existing and existing:GetAttribute("BenchHooked") then
		-- Prompt lama: perbarui properti tanpa menggandakan handler.
		existing.ActionText = "Duduk"
		existing.ObjectText = objectText(seat)
		existing.MaxActivationDistance = 9
		existing.RequiresLineOfSight = false
		existing.HoldDuration = 0
		existing.Enabled = seat.Occupant == nil
		return
	end
	if seat:GetAttribute("BenchPrompt") and existing then
		existing:Destroy() -- prompt lama tanpa marker: ganti bersih
	end
	seat:SetAttribute("BenchPrompt", true)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PromptDuduk"
	prompt.ActionText = "Duduk"
	prompt.ObjectText = objectText(seat)
	prompt.MaxActivationDistance = 9 -- mobile: jarak nyaman
	prompt.RequiresLineOfSight = false
	prompt.HoldDuration = 0
	prompt.Enabled = seat.Occupant == nil
	prompt:SetAttribute("BenchHooked", true)
	prompt.Parent = seat

	prompt.Triggered:Connect(function(player)
		if seat.Occupant ~= nil then return end
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then return end
		seat.Disabled = true
		local ok = pcall(function() seat:Sit(humanoid) end)
		if not ok or seat.Occupant ~= humanoid then
			seat.Disabled = false -- sebagian seat menolak Sit saat disabled
			ok = pcall(function() seat:Sit(humanoid) end)
		end
		if ok and seat.Occupant == humanoid then
			prompt.Enabled = false
		else
			seat.Disabled = true
		end
	end)

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if seat.Occupant == nil then
			seat.Disabled = true
			prompt.Enabled = true
		else
			prompt.Enabled = false
		end
	end)
end

Workspace.DescendantAdded:Connect(configure)
for _, obj in ipairs(Workspace:GetDescendants()) do
	configure(obj)
end
