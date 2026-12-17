-- KopiTool.lua — Tool Kopi Hitam dari basic parts (gelas + cairan + gagang + uap).
local function createKopiTool()
	local Tool = Instance.new("Tool")
	Tool.Name = "KopiHitam"
	Tool.RequiresHandle = true
	Tool.CanBeDropped = false

	local function part(name, size, cf, color, material, transparency)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, cf
		p.Color, p.Material = color, material or Enum.Material.SmoothPlastic
		p.Transparency = transparency or 0
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = false, false, false, false
		p.Parent = Tool
		return p
	end

	local handle = part("Handle", Vector3.new(1.2, 2.0, 1.2), CFrame.new(), Color3.fromRGB(238, 232, 218))
	part("Cairan", Vector3.new(1.0, 0.55, 1.0), CFrame.new(0, -0.35, 0), Color3.fromRGB(48, 34, 30))
	part("Gagang", Vector3.new(0.3, 1.6, 0.3), CFrame.new(0.78, 0.1, 0) * CFrame.Angles(0, 0, math.pi/2), Color3.fromRGB(120, 82, 54))
	local steam = part("Uap", Vector3.new(0.6, 1.2, 0.6), CFrame.new(0, 1.3, 0), Color3.fromRGB(255, 255, 255), Enum.Material.Plastic, 1)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.psd"
	emitter.Rate, emitter.Lifetime, emitter.Speed, emitter.Size = 3, 1.2, 0.4, 0.35
	emitter.Transparency = NumberSequence.new(0.15, 1)
	emitter.LightEmission = 0.15
	emitter.Parent = steam

	for _, child in ipairs(Tool:GetChildren()) do
		if child:IsA("BasePart") and child ~= handle then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = handle, child
			weld.Parent = child
		end
	end
	Tool.PrimaryPart = handle
	return Tool
end

return createKopiTool
