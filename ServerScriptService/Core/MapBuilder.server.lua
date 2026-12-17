-- GALATAMA: LELE • Barat → Timur = +X, Utara → Selatan = +Z.
-- Semua permukaan air adalah Part horizontal yang juga menjadi target lempar.
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local V, CF, rgb = Vector3.new, CFrame.new, Color3.fromRGB
local M = Enum.Material
local grass, beton, tanah = rgb(118, 167, 76), rgb(191, 186, 167), rgb(104, 69, 44)
local kayu, jati, bambu = rgb(165, 107, 60), rgb(96, 61, 39), rgb(201, 168, 93)
local hijau, krem, emas = rgb(22, 78, 66), rgb(255, 247, 222), rgb(255, 187, 44)
local putih, seng, bata = rgb(247, 246, 232), rgb(94, 144, 140), rgb(186, 69, 42)
local GAL = { name = "PondGalatama", xSize = 64, zSize = 26, z = 0 }
local DAY = { name = "PondHarian", xSize = 48, zSize = 20, z = 51 }
local DECK, AIR = 0.55, 0.16
local WEST, EAST, NORTH, SOUTH = -46, 46, -39, 73
local rows = {
	{ first = 1, z = -17, xs = { -28, -20, -12, -4, 4, 12, 20, 28 }, name = "KanopiUtara" },
	-- L12 berakhir di X=0, L13 mulai di X=6. Ujung deret tepat di X=±28.
	{ first = 9, z = 17, xs = { -28, -20, -12, -4, 10, 19, 28 }, name = "KanopiSelatan" },
}

local function folder(parent, name)
	local f = Instance.new("Folder")
	f.Name, f.Parent = name, parent
	return f
end

local function part(parent, name, size, cf, color, material, solid)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame = name, size, cf
	p.Color, p.Material, p.Anchored = color, material, true
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.CanCollide = solid == true
	p.CanTouch, p.CanQuery = p.CanCollide, p.CanCollide
	p.Parent = parent
	return p
end

local function cyl(parent, name, height, diameter, cf, color, material, solid)
	local p = part(parent, name, V(height, diameter, diameter), cf * CFrame.Angles(0, 0, math.pi/2), color, material, solid)
	p.Shape = Enum.PartType.Cylinder
	return p
end

local function face(p, side, text, ink)
	local gui = Instance.new("SurfaceGui")
	gui.Face, gui.SizingMode = side, Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud, gui.LightInfluence, gui.MaxDistance = 48, 0.15, 90
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position, label.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.94, 0.89)
	label.BackgroundTransparency = 1
	label.Text, label.Font, label.TextColor3 = text, Enum.Font.GothamBold, ink
	label.TextScaled, label.TextWrapped = true, false
	label.Parent, gui.Parent = gui, p
	return label
end

local function sign(parent, name, w, h, cf, text, bg, ink, both)
	local board = part(parent, name, V(w, h, 0.22), cf, bg, M.Wood)
	face(board, Enum.NormalId.Front, text, ink)
	if both then face(board, Enum.NormalId.Back, text, ink) end
	return board
end

local function section(name, fn)
	local ok, err = pcall(fn)
	if not ok then warn("[MapBuilder] " .. name .. ": " .. tostring(err)) end
end

for _, name in ipairs({ "PondZone", GAL.name, DAY.name, "Lapaks", "DigSpots", "EmpangDecor", "KuliSerokSpot" }) do
	local old = Workspace:FindFirstChild(name)
	if old then old:Destroy() end
end
for _, inst in ipairs(Workspace:GetDescendants()) do
	if inst:IsA("SpawnLocation") then inst:Destroy() end
end
local decor = folder(Workspace, "EmpangDecor")
local lapaks = folder(Workspace, "Lapaks")
local spawnPoint = Instance.new("SpawnLocation")
spawnPoint.Name = "SpawnLocation"
spawnPoint.Size, spawnPoint.CFrame = V(6, 0.32, 6), CF(-40, 0.16, 24) * CFrame.Angles(0, -math.pi/2, 0)
spawnPoint.Color, spawnPoint.Material = beton, M.Concrete
spawnPoint.Anchored, spawnPoint.Neutral, spawnPoint.Enabled = true, true, true
spawnPoint.Parent = Workspace

-- Siapkan gerbang sebelum menunggu aset. Tangani juga avatar yang telanjur spawn di air.
local function guardSpawn(player)
	local function guard(character)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not root then return end
		for _, spec in ipairs({ GAL, DAY }) do
			if math.abs(root.Position.X) <= spec.xSize/2 and math.abs(root.Position.Z - spec.z) <= spec.zSize/2 then
				root.CFrame = spawnPoint.CFrame + V(0, 3, 0)
			end
		end
	end
	player.CharacterAdded:Connect(guard)
	if player.Character then task.spawn(guard, player.Character) end
end
Players.PlayerAdded:Connect(guardSpawn)
for _, player in ipairs(Players:GetPlayers()) do guardSpawn(player) end

local function daylight()
	for _, name in ipairs({ "GalatamaAtmosphere", "GalatamaBloom", "GalatamaColor", "GalatamaSky" }) do
		local old = Lighting:FindFirstChild(name)
		if old then old:Destroy() end
	end
	Lighting.ClockTime, Lighting.Brightness = 13.75, 2.5
	Lighting.GeographicLatitude, Lighting.GlobalShadows = -6, true
	Lighting.ShadowSoftness = 0.23
	Lighting.Ambient, Lighting.OutdoorAmbient = rgb(121, 120, 113), rgb(149, 157, 169)
	Lighting.ColorShift_Top = rgb(28, 17, 3)
	Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0.45, 0.32
	local sky = Instance.new("Atmosphere")
	sky.Name, sky.Color, sky.Decay = "GalatamaAtmosphere", rgb(186, 216, 255), rgb(141, 183, 230)
	sky.Density, sky.Haze, sky.Glare = 0.24, 0.38, 0.04
	sky.Parent = Lighting
end

-- Pelat tanah berhenti di batas air; tidak ada lantai tembus pandang di atas empang.
local function ground(x1, z1, x2, z2)
	part(decor, "Rumput", V(x2-x1, 1, z2-z1), CF((x1+x2)/2, -0.5, (z1+z2)/2), grass, M.Grass, true)
end
local function pond(spec)
	local x, z, w, d = spec.xSize/2, spec.z, spec.xSize, spec.zSize
	ground(-140, z-d/2, -x, z+d/2)
	ground(x, z-d/2, 140, z+d/2)
	local bank = folder(decor, "Tanggul" .. spec.name)
	for _, s in ipairs({ -1, 1 }) do
		part(bank, "Bibir", V(w+2, 7+DECK, 1), CF(0, (DECK-7)/2, z+s*(d/2+0.5)), beton, M.Concrete, true)
		part(bank, "Bibir", V(1, 7+DECK, d), CF(s*(x+0.5), (DECK-7)/2, z), beton, M.Concrete, true)
		-- Pijakan terendam dekat ujung pendek supaya pemain bisa melompat keluar.
		part(bank, "Pijakan", V(2, 1, 4), CF(s*(x-1), -2.5, z), tanah, M.Slate, true)
	end
	part(bank, "Dasar", V(w, 1, d), CF(0, -7.5, z), tanah, M.Mud, true)
	local water = part(Workspace, spec.name, V(w, 7+AIR, d), CF(0, (AIR-7)/2, z), rgb(91, 112, 65), M.SmoothPlastic)
	water.CanQuery, water.CastShadow = true, false
	water.Transparency, water.Reflectance = 0.11, 0.055
	water:SetAttribute("IsPondZone", true)
end

ground(-140, -120, 140, GAL.z-GAL.zSize/2)
ground(-140, GAL.z+GAL.zSize/2, 140, DAY.z-DAY.zSize/2)
ground(-140, DAY.z+DAY.zSize/2, 140, 160)
pond(GAL)
pond(DAY)

local function seatAt(parent, cf, width, material, color)
	local seat = Instance.new("Seat")
	seat.Name, seat.Size, seat.CFrame = "Seat", V(width, 0.35, 1.9), cf
	seat.Material, seat.Color = material, color
	seat.Anchored, seat.CanCollide, seat.CanTouch = true, true, true
	seat.Parent = parent
	return seat
end

for _, row in ipairs(rows) do
	local yaw = row.z < 0 and math.pi or 0
	for i, x in ipairs(row.xs) do
		local id = row.first + i - 1
		local vip = table.find(Config.Lapaks.CornerIds, id) ~= nil
		local base = part(lapaks, "Lapak_" .. id, V(8, DECK, 6), CF(x, DECK/2, row.z), beton, M.Concrete, true)
		base:SetAttribute("LapakId", id)
		base:SetAttribute("IsCorner", vip)
		local origin = CF(x, DECK, row.z) * CFrame.Angles(0, yaw, 0)
		seatAt(base, origin * CF(0, 1.6, 0), 2.2, M.Plastic, putih)
		part(base, "Tikar", V(4.6, 0.05, 4), origin * CF(0, 0.03, 0), vip and bata or hijau, M.Fabric)
		local plate = origin * CF(0, 7.1, -2.8)
		sign(base, "Sign", 3, 1.65, plate, "L" .. id, vip and emas or hijau, vip and jati or putih, true)
		if vip then
			sign(base, "VIP", 3, 0.75, plate * CF(0, -1.19, 0), "POJOKAN", bata, putih, true)
		end
	end
end
-- Pergeseran titik cukup mengubah CFrame Spot_N; gundukan dan cangkul ikut lewat weld.
local function garden()
	local soil = part(decor, "KebunCacing", V(64, 0.24, 12), CF(0, 0.12, -28), tanah, M.Mud, true)
	local spots = folder(Workspace, "DigSpots")
	local function attach(spot, name, size, offset, color, material)
		local p = part(spot, name, size, spot.CFrame * offset, color, material)
		p.Anchored, p.Massless = false, true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1, weld.Parent = spot, p, p
		return p
	end
	for i = 1, 4 do
		local spot = part(spots, "Spot_" .. i, V(5, 0.28, 4), CF(-24+(i-1)*16, 0.38, -28), rgb(133, 87, 52), M.Ground, true)
		spot:SetAttribute("SpotId", i)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Nyangkul Cacing", "Tanah Gembur " .. i
		prompt.MaxActivationDistance, prompt.RequiresLineOfSight = Config.Digging.Range, false
		prompt.Parent = spot
		attach(spot, "Gundukan", V(3.4, 1.15, 2.6), CF(-0.4, 0.13, 0), rgb(83, 52, 34), M.Mud).Shape = Enum.PartType.Ball
		attach(spot, "Cangkul", V(0.16, 3.3, 0.16), CF(1.24, 1.62, 0) * CFrame.Angles(0, 0, -0.28), bambu, M.Wood)
		attach(spot, "MataCangkul", V(0.85, 0.14, 0.74), CF(0.8, 0.27, 0.26) * CFrame.Angles(0.3, 0, 0), beton, M.Metal)
	end
	sign(soil, "PapanKebun", 10, 1.45, CF(0, 1.3, -35), "KEBUN CACING", hijau, krem, true)
	part(soil, "Patok", V(0.28, 1, 0.28), CF(0, 0.5, -35), jati, M.Wood)
end

local function paths()
	part(decor, "Plaza", V(74, 0.24, 20), CF(0, 0.12, 30), rgb(210, 183, 139), M.Pavement, true)
	part(decor, "JalanMasuk", V(6, 0.36, 21), CF(3, 0.18, 24.5), krem, M.Concrete, true)
	for _, s in ipairs({ -1, 1 }) do
		part(decor, "Setapak", V(5, 0.21, 48), CF(s*36, 0.105, -3), beton, M.Ground, true)
		part(decor, "SetapakHarian", V(5, 0.21, 26), CF(s*28, 0.105, 53), beton, M.Ground, true)
	end
	part(decor, "JalurUtara", V(68, 0.2, 2), CF(0, 0.1, -21), beton, M.Ground, true)
	part(decor, "JalurSelatan", V(52, 0.2, 5), CF(0, 0.1, 64.5), beton, M.Ground, true)
	part(decor, "JalurBarat", V(10, 0.23, 7), CF(-42, 0.115, 24), beton, M.Ground, true)
end

local function roof(parent, name, width, depth, cf, color)
	-- Metal + rusuk nyata; Roblox tidak menyediakan Enum.Material.CorrugatedMetal.
	part(parent, name, V(width, 0.24, depth), cf, color, M.Metal)
	for x = -width/2+1, width/2-0.8, 2 do
		part(parent, "LipatanSeng", V(0.1, 0.1, depth), cf * CF(x, 0.15, 0), color, M.Metal)
	end
end

local function canopies()
	for _, row in ipairs(rows) do
		local canopy = folder(decor, row.name)
		local toward = row.z < 0 and 1 or -1
		roof(canopy, "AtapKanopi", 66, 6.8, CF(0, 9, row.z), seng)
		for _, s in ipairs({ -1, 1 }) do
			local z = row.z + s*2.8
			part(canopy, "Balok", V(65, 0.55, 0.35), CF(0, 8.62, z), jati, M.Wood)
			-- Tiang di sela lapak, bukan di depan kursi atau di jalur L12–L13.
			for _, x in ipairs({ -32, -16, -8, row.z < 0 and 8 or 14.5, 32 }) do
				part(canopy, "Tiang", V(0.31, 8.4, 0.31), CF(x, 4.2, z), kayu, M.Wood, true)
			end
		end
		for _, s in ipairs({ -1, 1 }) do
			local x = 31*s
			cyl(canopy, "TiangVIP", 2.7, 0.12, CF(x, 10.35, row.z), krem, M.Metal)
			part(canopy, "BenderaVIP", V(1.65, 1.04, 0.08), CF(x-0.83*s, 11.14, row.z+0.02*toward), emas, M.Fabric)
		end
	end
end

local function benches()
	local group = folder(decor, "BangkuHarian")
	for _, z in ipairs({ 38, 64 }) do
		for _, x in ipairs({ -17, -6, 10.5, 19.5 }) do
			local base = CF(x, 0, z) * CFrame.Angles(0, z < DAY.z and math.pi or 0, 0)
			-- Satu papan menerus, tiga dudukan tanpa nomor atau atribut undian.
			part(group, "Bangku", V(8.6, 0.38, 1.95), base * CF(0, 1.58, 0), kayu, M.WoodPlanks, true)
			for _, dx in ipairs({ -3.3, 3.3 }) do
				part(group, "Kaki", V(0.45, 1.45, 1.7), base * CF(dx, 0.73, 0), jati, M.Wood, true)
			end
			for _, dx in ipairs({ -2.8, 0, 2.8 }) do
				local seat = seatAt(group, base * CF(dx, 1.64, 0), 2.5, M.WoodPlanks, kayu)
				seat.Transparency = 1
			end
		end
	end
	sign(group, "PlangHarian", 16, 1.65, CF(-13, 1.8, 34.7), "EMPANG HARIAN — 0.5 PERAK", hijau, putih, true)
end

local function fences()
	local fence = folder(decor, "PagarBambu")
	local function run(x1, z1, x2, z2)
		local length = math.abs(x2-x1)+math.abs(z2-z1)
		local cf = CF((x1+x2)/2, 0, (z1+z2)/2) * CFrame.Angles(0, x1==x2 and math.pi/2 or 0, 0)
		for _, h in ipairs({ 0.94, 2.18 }) do
			local rail = part(fence, "Bambu", V(length, 0.2, 0.2), cf * CF(0, h, 0), bambu, M.Wood, true)
			rail.Shape = Enum.PartType.Cylinder
		end
		local count = math.ceil(length/6)
		for i = 0, count do
			cyl(fence, "Patok", 2.55, 0.29, cf * CF(length*(i/count-0.5), 1.275, 0), kayu, M.Wood, true)
		end
	end
	run(WEST, NORTH, EAST, NORTH)
	run(WEST, SOUTH, EAST, SOUTH)
	run(EAST, NORTH, EAST, SOUTH)
	run(WEST, NORTH, WEST, 19)
	run(WEST, 29, WEST, SOUTH)
	run(-24, 35, -0.2, 35)
	run(6.2, 35, 24, 35)
	for _, z in ipairs({ 19, 29 }) do
		part(fence, "TiangGerbang", V(0.65, 8.5, 0.65), CF(WEST, 4.25, z), jati, M.Wood, true)
	end
	sign(fence, "Gerbang", 11, 2.2, CF(WEST, 7.65, 24) * CFrame.Angles(0, math.pi/2, 0), "GALATAMA: LELE", bata, krem, true)
end

-- Kios tembus pandang: satu konter dan satu prompt dari arah utara maupun selatan.
local function warung()
	local shop = folder(decor, "WarungEmpang")
	local at = CF(-9, 0, 27.5)
	part(shop, "Teras", V(18, 0.36, 10), at * CF(0, 0.3, 0), kayu, M.WoodPlanks, true)
	for _, side in ipairs({ -1, 1 }) do
		for _, x in ipairs({ -8, 8 }) do
			cyl(shop, "Tiang", 8.35, 0.42, at * CF(x, 4.18, side*3.9), bambu, M.Wood, true)
		end
		local front = at * CF(0, 7.46, side*4.18) * CFrame.Angles(0, side==1 and math.pi or 0, 0)
		sign(shop, "Nama", 16.6, 1.62, front, "WARUNG EMPANG", bata, krem)
	end
	roof(shop, "AtapWarung", 19, 10, at * CF(0, 8.45, 0), bata)
	local counter = part(shop, "Meja", V(14, 2.1, 1.8), at * CF(0, 1.5, 0), jati, M.WoodPlanks, true)
	part(shop, "Rak", V(14.4, 0.22, 2), at * CF(0, 2.65, 0), bambu, M.Wood, true)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name, prompt.ActionText, prompt.ObjectText = "BukaWarung", "Belanja", "Warung Empang"
	prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 7, false
	prompt.Parent = counter
	sign(shop, "Harga", 9.8, 3.26, at * CF(-2, 4.38, 0),
		"KASBON MAX 20 PERAK\nLAKBAN HITAM 1 PERAK\nSEWA / BELI JORAN", hijau, krem, true)
	for i, color in ipairs({ emas, bata, putih }) do
		cyl(shop, "Umpan", 1, 0.7, at * CF(2.5+i*0.93, 3.25, 0), color, M.Plastic)
		cyl(shop, "Joran", 5.8, 0.11, at * CF(7.1+i*0.19, 3.37, 0) * CFrame.Angles(0, 0, (2-i)*0.14), color, M.Wood)
	end
end

local function standings()
	for _, x in ipairs({ 8.5, 18.5 }) do
		part(decor, "KakiKlasemen", V(0.36, 6.8, 0.36), CF(x, 3.4, 27.4), jati, M.Wood, true)
	end
	sign(decor, "JudulKlasemen", 12, 1.45, CF(13.5, 6.26, 27), "KLASEMEN GALATAMA", hijau, krem)
	local board = part(decor, "PapanKlasemen", V(12, 4, 0.3), CF(13.5, 3.52, 27), putih, M.Wood)
	face(board, Enum.NormalId.Front, "Pendaftaran dibuka", hijau).Name = "Skor"
end

local function serok()
	local pos = CF(27.5, 0, 38)
	local spot = part(Workspace, "KuliSerokSpot", V(4.8, 0.4, 4), pos * CF(0, 0.2, 0), kayu, M.WoodPlanks, true)
	local blue = rgb(46, 122, 173)
	cyl(spot, "Ember", 1.52, 1.65, pos * CF(1.35, 1.16, -0.5), blue, M.Plastic)
	cyl(spot, "BibirEmber", 0.13, 1.82, pos * CF(1.35, 1.96, -0.5), blue, M.Plastic)
	cyl(spot, "Isi", 0.05, 1.61, pos * CF(1.35, 2.04, -0.5), hijau, M.Plastic)
	local pole = pos * CF(-1.4, 0.42, 0.75) * CFrame.Angles(0, 0, -0.2)
	cyl(spot, "Serok", 4, 0.14, pole * CF(0, 2, 0), bambu, M.Wood)
	local net = pole * CF(0, 4.85, 0)
	for _, s in ipairs({ -1, 1 }) do
		part(spot, "Rangka", V(2, 0.1, 0.12), net * CF(0, s*0.85, 0), blue, M.Plastic)
		part(spot, "Rangka", V(0.1, 1.8, 0.12), net * CF(s, 0, 0), blue, M.Plastic)
	end
	part(spot, "Jaring", V(2, 1.7, 0.05), net, putih, M.Fabric).Transparency = 0.5
	for i = 1, 5 do
		part(spot, "Daun", V(0.7, 0.08, 0.34), CF(23.8-i*0.55, AIR+0.05, 42+(i%2)*0.75)
			* CFrame.Angles(0, i, 0), i%2==0 and emas or kayu, M.Grass).Shape = Enum.PartType.Ball
	end
	part(spot, "Patok", V(0.26, 3.5, 0.26), pos * CF(0, 1.75, -1.85), jati, M.Wood)
	sign(spot, "Nama", 5, 1.12, pos * CF(0, 3.5, -1.85), "KULI SEROK", hijau, putih, true)
end

local function ambience()
	for _, spec in ipairs({ GAL, DAY }) do
		for i = 1, 3 do
			local foam = cyl(decor, "Riak", 0.04, i*1.22, CF(0, AIR+0.085-i*0.018, spec.z), krem, M.SmoothPlastic)
			foam.Transparency, foam.CastShadow = 0.64+i*0.075, false
		end
	end
	for _, s in ipairs({ -1, 1 }) do
		part(decor, "PelampungAerator", V(0.4, 0.36, 2), CF(s*0.8, AIR+0.1, 0), emas, M.Plastic)
	end
	part(decor, "Aerator", V(1.7, 0.38, 0.7), CF(0, AIR+0.39, 0), hijau, M.Metal)
	for _, p in ipairs({ {-51,-27,13}, {-52,6,10}, {-34,-44,11}, {19,-45,14}, {52,-17,15}, {51,25,12}, {49,64,14}, {-44,78,11} }) do
		local top = CF(p[1], p[3], p[2])
		cyl(decor, "Kelapa", p[3], 0.92, top * CF(0, -p[3]/2, 0), kayu, M.Wood)
		for j = 1, 7 do
			local frond = top * CFrame.Angles(0, j*math.pi*2/7, 0) * CFrame.Angles(j%2==0 and 0.24 or -0.32, 0, 0)
			part(decor, "Pelepah", V(2.6, 0.55, 7.2), frond * CF(0, 0, -2.7), j%2==0 and rgb(94, 146, 49) or rgb(62, 121, 59), M.Grass).Shape = Enum.PartType.Ball
		end
	end
end

section("Siang", daylight)
section("Jalan", paths)
section("Kebun", garden)
section("Kuli Serok", serok)
section("Warung", warung)
section("Klasemen", standings)
section("Kanopi", canopies)
section("Bangku", benches)
section("Bambu", fences)
section("Lingkungan", ambience)

-- Aset opsional dimuat sekali, setelah semua titik interaksi siap.
-- Seat bawaan tetap berfungsi jika InsertService tidak tersedia di Studio.
local function loadModel(id)
	if not id or id == 0 then return nil end
	local model = InsertService:LoadAsset(id)
	for _, obj in ipairs(model:GetDescendants()) do
		if obj:IsA("LuaSourceContainer") then
			obj:Destroy()
		elseif obj:IsA("BasePart") then
			obj.Anchored, obj.CanCollide, obj.CanTouch, obj.CanQuery = true, false, false, false
			if obj:IsA("Seat") or obj:IsA("VehicleSeat") then obj.Disabled = true end
		end
	end
	return model
end

task.spawn(function()
	section("Kursi", function()
		local template = loadModel(Config.AssetIds.Chair)
		if not template then return end
		local _, size = template:GetBoundingBox()
		template:ScaleTo(template:GetScale() * math.min(3.85/size.Y, 3.1/size.X, 3.1/size.Z))
		for _, p in ipairs(template:GetDescendants()) do
			if p:IsA("BasePart") then p.Color, p.Material = putih, M.Plastic end
		end
		for _, base in ipairs(lapaks:GetChildren()) do
			local seat = base.Seat
			local model = template:Clone()
			model.Name = "Kursi"
			model:PivotTo(seat.CFrame)
			local box, extent = model:GetBoundingBox()
			local center = base.Position + V(0, (DECK+extent.Y)/2, 0)
			model:PivotTo(model:GetPivot() + (center-box.Position))
			model.Parent = base
			seat.Transparency = 1
		end
		template:Destroy()
	end)
	section("Lele", function()
		local assets = ReplicatedStorage:FindFirstChild("Assets") or folder(ReplicatedStorage, "Assets")
		local fish = loadModel(Config.AssetIds.Catfish)
		if fish then fish.Name, fish.Parent = "CatfishModel", assets end
	end)
end)
