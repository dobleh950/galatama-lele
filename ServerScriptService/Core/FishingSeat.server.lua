-- FishingSeat.server.lua — bangku mancing: matikan auto-duduk, duduk lewat ProximityPrompt.
local Workspace = game:GetService("Workspace")

local configured = 0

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
	seat.Disabled = true -- kosong: tidak otomatis duduk saat lewat/menyentuh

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

	configured += 1
end

local function scan()
	local pending = 0
	for _, obj in ipairs(Workspace:GetDescendants()) do
		if obj:IsA("Seat") and not obj:GetAttribute("BenchPrompt") then
			configure(obj)
			pending += 1
		end
	end
	return pending
end

task.spawn(function()
	while true do
		if scan() == 0 and configured > 0 then break end
		task.wait(2)
	end
end)

Workspace.ChildAdded:Connect(function(obj)
	if obj:IsA("Seat") then configure(obj) end
end)
