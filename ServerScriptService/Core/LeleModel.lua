-- Sumbu lokal: mulut di -Z, punggung di +Y. Semua bagian digerakkan dengan PivotTo.
local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local charcoal, slate, fin = rgb(38, 44, 50), rgb(53, 62, 69), rgb(89, 99, 105)
local sideways = CFrame.Angles(0, math.pi/2, 0)

local function createLeleModel()
	local fish = Instance.new("Model")
	fish.Name = "Lele"

	local function piece(name, size, cf, color, shape)
		local p = Instance.new("Part")
		p.Name, p.Size, p.CFrame = name, size, cf
		p.Shape = shape or Enum.PartType.Block
		p.Color, p.Material = color, Enum.Material.SmoothPlastic
		p.Anchored, p.CastShadow = true, false
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Parent = fish
		return p
	end

	local body = piece("Badan", V(1.65, 0.94, 1.04), sideways, charcoal, Enum.PartType.Cylinder)
	body.PivotOffset = sideways:Inverse()
	fish.PrimaryPart = body
	piece("Perut", V(1.48, 0.36, 0.78), CF(0, -0.32, -0.08)*sideways, fin, Enum.PartType.Cylinder)
	for i = 1, 3 do
		local d = 0.98 - i*0.2
		local bend = CF(0.055*i*i, 0, 0.5 + 0.47*i) * CFrame.Angles(0, i*0.19, 0)
		piece("PangkalEkor", V(0.74, d, d), bend*sideways, charcoal, Enum.PartType.Cylinder)
	end
	local tail = CF(0.65, 0, 2.14) * CFrame.Angles(0, 0.57, 0)
	piece("SiripPunggung", V(0.09, 0.38, 1.65), CF(0, 0.48, 0.35), fin, Enum.PartType.Wedge)
	piece("Kepala", V(1.16, 0.82, 1.04), CF(0, 0.03, -1.12), slate, Enum.PartType.Wedge)
	piece("Rahang", V(1.08, 0.34, 0.96), CF(0, -0.19, -1.22), slate)
	piece("Mulut", V(0.87, 0.055, 0.06), CF(0, -0.18, -1.7), rgb(15, 17, 20))
	for _, side in ipairs({ -1, 1 }) do
		piece("Ekor", V(0.12, 0.52, 0.72), tail * CF(0, side*0.18, 0.29) * CFrame.Angles(0, 0, side == 1 and 0 or math.pi), fin, Enum.PartType.Wedge)
		piece("SiripDada", V(0.76, 0.09, 0.63), CF(side*0.68, -0.13, -0.39) * CFrame.Angles(0, -side*0.58, -side*0.22), fin, Enum.PartType.Wedge)
		piece("Mata", V(0.2, 0.2, 0.2), CF(side*0.54, 0.03, -1.18), rgb(241, 238, 217), Enum.PartType.Ball)
		piece("Pupil", V(0.14, 0.14, 0.14), CF(side*0.6, 0.04, -1.23), rgb(9, 10, 12), Enum.PartType.Ball)

		-- Empat kumis per sisi, masing-masing tiga ruas mengikuti kurva kuadrat.
		for i = 1, 4 do
			local start = V(side*(0.08 + 0.1*i), -0.32 + 0.06*i, -1.67)
			local control = start + V(side*0.14*i, 0.1, -0.65)
			local tip = start + V(side*0.27*i, -0.56 + 0.17*i, -1.1 + 0.27*i)
			local prev = start
			for j = 1, 3 do
				local t = j/3
				local point = start:Lerp(control, t):Lerp(control:Lerp(tip, t), t)
				piece("Kumis", V(0.055, 0.055, (point-prev).Magnitude+0.02), CFrame.lookAt((prev+point)/2, point), slate)
				prev = point
			end
		end
	end
	return fish
end

return createLeleModel
