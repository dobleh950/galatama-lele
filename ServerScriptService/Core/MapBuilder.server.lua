-- MapBuilder.server.lua — GALATAMA: LELE
-- Bangun empang saat server start (ARCHITECTURE.md S3): PondZone di tengah,
-- Lapak_1..15 dua deret berhadapan di sisi panjang di bawah kanopi, warung kopi,
-- banner pintu masuk, pagar keliling, DigSpots di kebun belakang, lighting
-- malam ClockTime=20 + lampu gantung, prop resmi dari Config.AssetIds.
-- Rombak map 17 Des 2026: area diperbesar, atap kanopi kedua deret, orientasi
-- kursi/seat dibetulkan menghadap kolam, bangunan warung + banner + dekor.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

local Config = nil
local shared = ReplicatedStorage:FindFirstChild("Shared")
local configModule = shared and shared:FindFirstChild("Config")
if configModule then
	local ok, result = pcall(require, configModule)
	if ok then
		Config = result
	end
end
local AssetIds = (Config and Config.AssetIds) or { Chair = 0, Bucket = 0, Catfish = 0 }

-- Dimensi empang (studs). Sisi panjang = sumbu X.
-- Kolam 170x52 (dulu 120x36), lapak spacing 20 (dulu 14), jalan belakang lapak.
local POND_LENGTH = 170
local POND_WIDTH = 52
local POND_DEPTH = 9 -- air dalam: permukaan y=1.2, dasar y=-6.5 (lebih dalam dari karakter)
local LAPAK_SPACING = 20
local ROW_Z = POND_WIDTH / 2 + 9 -- pusat deret lapak: |z| = 35
local PLATFORM_TOP = 1.5 -- permukaan platform lapak
local FENCE_X = 108
local FENCE_Z = 64

local COLORS = {
	grass = Color3.fromRGB(46, 66, 38),
	grassDark = Color3.fromRGB(34, 52, 30),
	concrete = Color3.fromRGB(128, 126, 118),
	concreteDark = Color3.fromRGB(96, 94, 88),
	wood = Color3.fromRGB(96, 66, 40),
	woodDark = Color3.fromRGB(70, 48, 30),
	woodLight = Color3.fromRGB(130, 94, 58),
	roof = Color3.fromRGB(110, 96, 84),
	roofRib = Color3.fromRGB(92, 80, 70),
	water = Color3.fromRGB(30, 62, 46),
	pondFloor = Color3.fromRGB(20, 34, 26),
	gravel = Color3.fromRGB(150, 138, 116),
	banner = Color3.fromRGB(238, 228, 200),
	bannerText = Color3.fromRGB(150, 40, 32),
	signBoard = Color3.fromRGB(52, 40, 28),
	cream = Color3.fromRGB(245, 240, 225),
	bucket = Color3.fromRGB(38, 92, 150),
	bucketWater = Color3.fromRGB(24, 48, 44),
	leaf = Color3.fromRGB(36, 74, 36),
	leafLight = Color3.fromRGB(52, 96, 44),
	trunk = Color3.fromRGB(74, 52, 34),
	bulb = Color3.fromRGB(255, 205, 120),
	warungWall = Color3.fromRGB(140, 104, 66),
	warungRoof = Color3.fromRGB(120, 62, 44),
}

local function makePart(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makeSign(parent: Instance, name: string, size: Vector3, cframe: CFrame, text: string, bg: Color3, fg: Color3, face: Enum.NormalId?): Part
	local board = makePart(name, size, cframe, bg, Enum.Material.Wood, parent)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextWrapped = true
	label.TextColor3 = fg
	label.Text = text
	label.Parent = gui
	return board
end

-- Helper bentuk non-kotak: bola, silinder tegak, balok penghubung dua titik.
local function makeBall(name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = makePart(name, size, cframe, color, material, parent)
	part.Shape = Enum.PartType.Ball
	part.CanCollide = false
	return part
end

local function makeCyl(name: string, height: number, diameter: number, cframe: CFrame, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = makePart(name, Vector3.new(height, diameter, diameter),
		cframe * CFrame.Angles(0, 0, math.rad(90)), color, material, parent)
	part.Shape = Enum.PartType.Cylinder
	return part
end

local function beamBetween(name: string, from: Vector3, to: Vector3, thickness: number, color: Color3, material: Enum.Material, parent: Instance): Part
	local mid = (from + to) / 2
	local part = makePart(name, Vector3.new(thickness, thickness, (to - from).Magnitude),
		CFrame.lookAt(mid, to), color, material, parent)
	part.CanCollide = false
	return part
end

-- Loader model resmi (CreatorId 1) dari Config.AssetIds, cache sekali.
local assetCache: { [number]: Instance } = {}
local function loadAssetCached(assetId: number): Instance?
	if not assetId or assetId == 0 then
		return nil
	end
	if assetCache[assetId] then
		return assetCache[assetId]
	end
	local ok, model = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if ok and model then
		assetCache[assetId] = model
		return model
	end
	return nil
end

-- Clone model resmi, semua part Anchored. Jika groundY diberikan, dasar
-- bounding box model diletakkan tepat di groundY (kursi tidak melayang/tenggelam).
-- Mengembalikan clone + tinggi bounding box (untuk posisi Seat).
local function cloneAsset(assetId: number, name: string, cframe: CFrame, parent: Instance, groundY: number?): (Instance?, number)
	local template = loadAssetCached(assetId)
	if not template then
		return nil, 0
	end
	local clone = template:Clone()
	clone.Name = name
	clone.Parent = parent
	for _, descendant in ipairs(clone:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
		end
	end
	local height = 0
	if clone:IsA("Model") then
		clone:PivotTo(cframe)
		local boxCf, boxSize = clone:GetBoundingBox()
		height = boxSize.Y
		if groundY then
			local dy = groundY - (boxCf.Position.Y - boxSize.Y / 2)
			clone:PivotTo(clone:GetPivot() + Vector3.new(0, dy, 0))
		end
	elseif clone:IsA("BasePart") then
		clone.CFrame = cframe
		height = clone.Size.Y
	end
	return clone, height
end

-- Ember fallback silinder (sampai ada model resmi terverifikasi di Config).
local function makeBucketFallback(cframe: CFrame, parent: Instance)
	local bucket = makePart("Ember", Vector3.new(1.7, 2, 2),
		cframe * CFrame.Angles(0, 0, math.rad(90)), COLORS.bucket, Enum.Material.SmoothPlastic, parent)
	bucket.Shape = Enum.PartType.Cylinder
	local water = makePart("AirEmber", Vector3.new(0.15, 1.7, 1.7),
		cframe * CFrame.new(0, 0.72, 0) * CFrame.Angles(0, 0, math.rad(90)),
		COLORS.bucketWater, Enum.Material.Glass, parent)
	water.Shape = Enum.PartType.Cylinder
	water.CanCollide = false
	local rim = makePart("BibirEmber", Vector3.new(0.22, 2.1, 2.1),
		cframe * CFrame.new(0, 0.85, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(30, 74, 122), Enum.Material.SmoothPlastic, parent)
	rim.Shape = Enum.PartType.Cylinder
	rim.CanCollide = false
end

local function makeTree(x: number, z: number, scale: number, parent: Instance)
	-- Batang miring bersegmen + cabang, daun berlapis warna bervariasi.
	local lean = ((math.floor(x * 7 + z * 13) % 5) - 2) * 0.06
	local base = Vector3.new(x, 0, z)
	local mid = base + Vector3.new(lean * 14 * scale, 5.5 * scale, lean * 6 * scale)
	local top = mid + Vector3.new(lean * 16 * scale, 4.5 * scale, -lean * 8 * scale)
	beamBetween("BatangPohon", base, mid, 1.5 * scale, COLORS.trunk, Enum.Material.Wood, parent).CanCollide = true
	beamBetween("BatangPohon", mid, top, 1.0 * scale, COLORS.trunk, Enum.Material.Wood, parent)
	for _, dir in ipairs({ Vector3.new(-3.4, 2.2, 1), Vector3.new(3.2, 2.6, -1.2), Vector3.new(0.6, 3.2, 2.6) }) do
		beamBetween("CabangPohon", top, top + dir * scale, 0.55 * scale, COLORS.trunk, Enum.Material.Wood, parent)
	end
	local leafColors = { COLORS.leaf, COLORS.leafLight, Color3.fromRGB(28, 62, 34), Color3.fromRGB(64, 108, 48) }
	local offsets = {
		{ 0, 11.5, 0, 7.5 }, { -3.4, 9.6, 1.2, 5.2 }, { 3.4, 10, -1.2, 5.6 },
		{ 0.6, 13.2, 0.4, 5.4 }, { -1.8, 12.4, -2.4, 4.4 }, { 2.2, 12, 2.6, 4.2 },
	}
	for i, o in ipairs(offsets) do
		makeBall("DaunPohon", Vector3.new(o[4] * scale, o[4] * 0.72 * scale, o[4] * scale),
			CFrame.new(top.X + o[1] * scale, o[2] * scale, top.Z + o[3] * scale)
				* CFrame.Angles(0, i * 1.1, 0),
			leafColors[(i - 1) % #leafColors + 1], Enum.Material.Grass, parent)
	end
	-- Akar tonjolan di pangkal
	for i = 1, 4 do
		local a = i * math.pi / 2 + lean * 10
		makeBall("AkarPohon", Vector3.new(1.8 * scale, 0.7 * scale, 0.9 * scale),
			CFrame.new(x + math.cos(a) * 1.1 * scale, 0.25, z + math.sin(a) * 1.1 * scale)
				* CFrame.Angles(0, -a, 0),
			COLORS.trunk, Enum.Material.Wood, parent)
	end
end

-- Satu seksi dekor error TIDAK boleh membunuh seksi lain (spawn/pagar/DigSpots).
-- Kejadian 17 Des: Enum.Material.Clay (tidak valid) di pot warung membuat
-- build() berhenti sebelum spawn gerbang, pagar, dan DigSpots terpasang.
local function buildSection(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		warn("[MapBuilder] Seksi " .. name .. " gagal, lanjut seksi lain: " .. tostring(err))
	end
end

local function build()
	for _, name in ipairs({ "PondZone", "Lapaks", "DigSpots", "EmpangDecor", "SpawnLocation" }) do
		local old = Workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	-- SpawnLocation bawaan place bisa bersarang di mana saja: hapus semua dulu.
	for _, inst in ipairs(Workspace:GetDescendants()) do
		if inst:IsA("SpawnLocation") then
			inst:Destroy()
		end
	end

	-- ===== Spawn gerbang Barat: PALING AWAL, sebelum dekor apa pun =====
	-- Karakter bisa spawn sebelum MapBuilder selesai; spawn tengah bawaan
	-- harus sudah hilang dan guard harus sudah terpasang sejak detik pertama.
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLocation"
	spawn.Size = Vector3.new(10, 1, 10)
	spawn.CFrame = CFrame.new(-FENCE_X + 14, 0.9, 0) * CFrame.Angles(0, -math.pi / 2, 0)
	spawn.Color = COLORS.concreteDark
	spawn.Material = Enum.Material.Concrete
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Enabled = true
	spawn.Parent = Workspace
	local function teleportToGate(character: Model)
		task.spawn(function()
			local hrp = character:WaitForChild("HumanoidRootPart", 10)
			if hrp and hrp:IsA("BasePart")
				and math.abs(hrp.Position.X) < POND_LENGTH / 2 + 6
				and math.abs(hrp.Position.Z) < POND_WIDTH / 2 + 6 then
				hrp.CFrame = spawn.CFrame + Vector3.new(0, 3, 0)
			end
		end)
	end
	local function guardSpawn(player: Player)
		-- Karakter yang SUDAH ada saat script jalan (spawn tengah sebelum
		-- MapBuilder selesai) ikut dipindah, bukan cuma CharacterAdded berikut.
		if player.Character then
			teleportToGate(player.Character)
		end
		player.CharacterAdded:Connect(teleportToGate)
	end
	for _, player in ipairs(Players:GetPlayers()) do
		guardSpawn(player)
	end
	Players.PlayerAdded:Connect(guardSpawn)

	-- Lighting malam sinematik tapi ringan di HP: atmosphere + bloom tipis,
	-- color correction hangat, fog jauh, langit berbintang. ClockTime tetap 20.
	Lighting.ClockTime = 20
	Lighting.Brightness = 1.6
	Lighting.Ambient = Color3.fromRGB(38, 46, 68)
	Lighting.OutdoorAmbient = Color3.fromRGB(34, 42, 64)
	Lighting.EnvironmentDiffuseScale = 0.35
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.ShadowSoftness = 0.35
	Lighting.FogColor = Color3.fromRGB(24, 32, 48)
	Lighting.FogStart = 140
	Lighting.FogEnd = 420
	for _, name in ipairs({ "GalatamaAtmosphere", "GalatamaBloom", "GalatamaColor", "GalatamaSky" }) do
		local oldFx = Lighting:FindFirstChild(name)
		if oldFx then oldFx:Destroy() end
	end
	local atmosphere = Instance.new("Atmosphere")
	atmosphere.Name = "GalatamaAtmosphere"
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.25
	atmosphere.Color = Color3.fromRGB(120, 140, 180)
	atmosphere.Decay = Color3.fromRGB(40, 52, 84)
	atmosphere.Glare = 0.15
	atmosphere.Haze = 1.2
	atmosphere.Parent = Lighting
	local bloom = Instance.new("BloomEffect")
	bloom.Name = "GalatamaBloom"
	bloom.Intensity = 0.55
	bloom.Size = 24
	bloom.Threshold = 0.85
	bloom.Parent = Lighting
	local colorFx = Instance.new("ColorCorrectionEffect")
	colorFx.Name = "GalatamaColor"
	colorFx.Brightness = 0.02
	colorFx.Contrast = 0.08
	colorFx.Saturation = 0.12
	colorFx.TintColor = Color3.fromRGB(255, 240, 222)
	colorFx.Parent = Lighting
	local sky = Instance.new("Sky")
	sky.Name = "GalatamaSky"
	sky.StarCount = 2500
	sky.CelestialBodiesShown = true
	sky.Parent = Lighting

	local decor = Instance.new("Folder")
	decor.Name = "EmpangDecor"
	decor.Parent = Workspace

	-- Tanah luas + jalan setapak kerikil mengelilingi kolam.
	-- Tanah DIBELAH mengelilingi kolam: slab utuh lama menutup kolam di y=0
	-- sehingga pemain bisa jalan di atas air. Sekarang tengah kolam terbuka.
	local groundW, groundD = FENCE_X * 2 + 40, FENCE_Z * 2 + 40
	local sideD = (groundD - POND_WIDTH) / 2
	local sideW = (groundW - POND_LENGTH) / 2
	makePart("GroundUtara", Vector3.new(groundW, 1, sideD),
		CFrame.new(0, -0.5, -(POND_WIDTH / 2 + sideD / 2)), COLORS.grass, Enum.Material.Grass, decor)
	makePart("GroundSelatan", Vector3.new(groundW, 1, sideD),
		CFrame.new(0, -0.5, POND_WIDTH / 2 + sideD / 2), COLORS.grass, Enum.Material.Grass, decor)
	makePart("GroundBarat", Vector3.new(sideW, 1, POND_WIDTH),
		CFrame.new(-(POND_LENGTH / 2 + sideW / 2), -0.5, 0), COLORS.grass, Enum.Material.Grass, decor)
	makePart("GroundTimur", Vector3.new(sideW, 1, POND_WIDTH),
		CFrame.new(POND_LENGTH / 2 + sideW / 2, -0.5, 0), COLORS.grass, Enum.Material.Grass, decor)
	for _, s in ipairs({ -1, 1 }) do
		-- Jalan belakang lapak (di bawah kanopi belakang + jalur jalan)
		makePart("JalanBelakang", Vector3.new(POND_LENGTH + 36, 0.4, 13),
			CFrame.new(0, 0.2, s * (ROW_Z + 11)), COLORS.gravel, Enum.Material.Ground, decor)
		-- Strip beton depan lapak menyambung ke bibir kolam
		makePart("StripDepan", Vector3.new(POND_LENGTH + 10, 0.8, 4),
			CFrame.new(0, 0.4, s * (POND_WIDTH / 2 + 3.5)), COLORS.concreteDark, Enum.Material.Concrete, decor)
	end
	-- Jalan dari pintu masuk (Barat) ke area kolam + ke warung
	makePart("JalanMasuk", Vector3.new(34, 0.4, 10), CFrame.new(-FENCE_X + 17, 0.2, 0),
		COLORS.gravel, Enum.Material.Ground, decor)
	-- Jalan timur ke warung (di luar bibir kolam x=86.5, tidak menimpa air)
	makePart("JalanWarung", Vector3.new(8, 0.4, 26), CFrame.new(94, 0.2, 30),
		COLORS.gravel, Enum.Material.Ground, decor)
	-- Jalan barat penghubung spawn ke kedua deret lapak (mengelilingi ujung kolam)
	makePart("JalanBarat", Vector3.new(8, 0.4, 92), CFrame.new(-94, 0.2, 0),
		COLORS.gravel, Enum.Material.Ground, decor)

	-- Bibir kolam beton 4 sisi, tengah TERBUKA (air tidak bisa diinjak jalan)
	local rimH, rimW = 1.6, 3
	makePart("PondRimUtara", Vector3.new(POND_LENGTH + rimW * 2, rimH, rimW),
		CFrame.new(0, rimH / 2, -(POND_WIDTH / 2 + rimW / 2)), COLORS.concrete, Enum.Material.Concrete, decor)
	makePart("PondRimSelatan", Vector3.new(POND_LENGTH + rimW * 2, rimH, rimW),
		CFrame.new(0, rimH / 2, POND_WIDTH / 2 + rimW / 2), COLORS.concrete, Enum.Material.Concrete, decor)
	makePart("PondRimBarat", Vector3.new(rimW, rimH, POND_WIDTH),
		CFrame.new(-(POND_LENGTH / 2 + rimW / 2), rimH / 2, 0), COLORS.concrete, Enum.Material.Concrete, decor)
	makePart("PondRimTimur", Vector3.new(rimW, rimH, POND_WIDTH),
		CFrame.new(POND_LENGTH / 2 + rimW / 2, rimH / 2, 0), COLORS.concrete, Enum.Material.Concrete, decor)
	makePart("PondFloor", Vector3.new(POND_LENGTH, 1, POND_WIDTH), CFrame.new(0, -7, 0),
		COLORS.pondFloor, Enum.Material.Slate, decor)
	-- Dinding dalam kolam dari dasar (-6.5) sampai bibir (1.6): tidak bisa
	-- berenang/berdiri di bawah bibir atau tembus ke bawah lapak.
	for _, s in ipairs({ -1, 1 }) do
		makePart("PondWall", Vector3.new(POND_LENGTH, 8.2, 1),
			CFrame.new(0, -2.5, s * (POND_WIDTH / 2 - 0.5)), COLORS.pondFloor, Enum.Material.Slate, decor)
		makePart("PondWall", Vector3.new(1, 8.2, POND_WIDTH),
			CFrame.new(s * (POND_LENGTH / 2 - 0.5), -2.5, 0), COLORS.pondFloor, Enum.Material.Slate, decor)
	end

	-- PondZone: area air untuk validasi kail (CanCollide mati, permukaan di bawah bibir)
	local pond = makePart("PondZone", Vector3.new(POND_LENGTH, POND_DEPTH, POND_WIDTH),
		CFrame.new(0, -3.3, 0), COLORS.water, Enum.Material.Glass, Workspace)
	pond.Transparency = 0.22
	pond.Reflectance = 0.35
	pond.CanCollide = false
	pond:SetAttribute("IsPondZone", true)
	-- Permukaan air kedua: lapisan tipis lebih terang menangkap warna lampu.
	local surface = makePart("PermukaanAir", Vector3.new(POND_LENGTH - 1, 0.12, POND_WIDTH - 1),
		CFrame.new(0, 1.18, 0), Color3.fromRGB(52, 96, 72), Enum.Material.Glass, decor)
	surface.Transparency = 0.45
	surface.Reflectance = 0.5
	surface.CanCollide = false
	-- Tepian basah gelap di sisi dalam bibir kolam.
	for _, s in ipairs({ -1, 1 }) do
		local wet = makePart("TepiBasah", Vector3.new(POND_LENGTH, 0.9, 1.1),
			CFrame.new(0, 0.85, s * (POND_WIDTH / 2 - 0.55)),
			Color3.fromRGB(36, 48, 42), Enum.Material.Slate, decor)
		wet.CanCollide = false
		-- Garis pantulan lampu gantung di air sepanjang deret lapak.
		for x = -76, 76, 8 do
			local streak = makePart("PantulanLampu", Vector3.new(0.7, 0.06, 7),
				CFrame.new(x, 1.27, s * (POND_WIDTH / 2 - 5.5)),
				Color3.fromRGB(255, 196, 116), Enum.Material.Neon, decor)
			streak.Transparency = 0.78
			streak.CanCollide = false
		end
	end
	-- Riak lingkaran tipis acak deterministik di permukaan.
	local rippleRng = Random.new(77031)
	for _ = 1, 26 do
		local r = rippleRng:NextNumber(1.2, 3.2)
		local ripple = makeCyl("RiakAir", 0.05, r * 2,
			CFrame.new(rippleRng:NextNumber(-78, 78), 1.26, rippleRng:NextNumber(-21, 21)),
			Color3.fromRGB(170, 220, 190), Enum.Material.Glass, decor)
		ripple.Transparency = 0.82
		ripple.CanCollide = false
	end

	-- ===== Lapak + kanopi kedua deret =====
	local lapaks = Instance.new("Folder")
	lapaks.Name = "Lapaks"
	lapaks.Parent = Workspace

	local cornerIds = { [1] = true, [8] = true, [9] = true, [15] = true }
	-- facing = arah hadap ke kolam dalam sumbu Z: Utara (+1 ke Selatan), Selatan (-1 ke Utara).
	local rows = {
		{ first = 1, last = 8, z = -ROW_Z, facing = 1 },
		{ first = 9, last = 15, z = ROW_Z, facing = -1 },
	}

	for _, row in ipairs(rows) do
		-- Yaw BENAR: Seat/pemain menghadap LookVector seat. Deret Utara harus
		-- menghadap +Z (yaw pi), deret Selatan menghadap -Z (yaw 0).
		-- (Versi lama kebalik: pemain duduk membelakangi kolam.)
		local yaw = row.facing > 0 and math.pi or 0
		local count = row.last - row.first + 1
		local startX = -((count - 1) * LAPAK_SPACING) / 2

		-- Kanopi: tiang depan+belakang, balok, atap seng miring ke arah kolam,
		-- lampu gantung string di bawah atap depan.
		local canopy = Instance.new("Folder")
		canopy.Name = row.facing > 0 and "KanopiUtara" or "KanopiSelatan"
		canopy.Parent = decor
		-- Panjang atap sebatas deret lapak (+overhang): tidak menabrak warung di tenggara
		local roofLength = (count - 1) * LAPAK_SPACING + 15 + 12
		local frontZ = row.z + row.facing * 5.8 -- tepi atap di ujung platform (bukan di atas bibir kolam)
		local backZ = row.z - row.facing * 10.5 -- tepi atap sisi belakang
		local frontY, backY = 11, 13.5
		local roofCenterZ = (frontZ + backZ) / 2
		local roofDepth = math.abs(backZ - frontZ) + 2
		local slope = math.atan2(backY - frontY, math.abs(backZ - frontZ))
		-- Rotasi X: tepi belakang lebih tinggi. Untuk deret Utara (belakang = -Z)
		-- atap miring turun ke +Z; deret Selatan sebaliknya.
		local roofCf = CFrame.new(0, (frontY + backY) / 2, roofCenterZ)
			* CFrame.Angles(row.facing > 0 and slope or -slope, 0, 0)
		makePart("AtapKanopi", Vector3.new(roofLength, 0.35, roofDepth), roofCf,
			COLORS.roof, Enum.Material.Metal, canopy)
		-- Rusuk seng (garis-garis atap)
		for x = -roofLength / 2 + 2, roofLength / 2 - 2, 4 do
			makePart("RusukSeng", Vector3.new(0.35, 0.22, roofDepth),
				roofCf * CFrame.new(x, 0.28, 0), COLORS.roofRib, Enum.Material.Metal, canopy)
		end
		-- Balok memanjang depan & belakang
		makePart("BalokDepan", Vector3.new(roofLength, 0.8, 0.8),
			CFrame.new(0, frontY - 0.4, frontZ), COLORS.woodDark, Enum.Material.Wood, canopy)
		makePart("BalokBelakang", Vector3.new(roofLength, 0.8, 0.8),
			CFrame.new(0, backY - 0.4, backZ), COLORS.woodDark, Enum.Material.Wood, canopy)
		-- Tiang kayu DI ANTARA lapak (startX-10, +20, ...): deret Utara lapaknya
		-- di -70,-50,... jadi tiang harus di -80,-60,...; kalau mulai -90 tiang
		-- Utara persis di depan kursi tiap lapak dan menghalangi pandangan ke kolam.
		for i = 0, count do
			local x = startX - LAPAK_SPACING / 2 + i * LAPAK_SPACING
			makePart("TiangDepan", Vector3.new(0.9, frontY, 0.9),
				CFrame.new(x, frontY / 2, frontZ), COLORS.wood, Enum.Material.Wood, canopy)
			makePart("TiangBelakang", Vector3.new(0.9, backY, 0.9),
				CFrame.new(x, backY / 2, backZ), COLORS.wood, Enum.Material.Wood, canopy)
			-- Penyangga miring tiang depan ke balok
			local brace = makePart("Penyangga", Vector3.new(0.5, 5, 0.5),
				CFrame.new(x, frontY - 2.2, frontZ - row.facing * 1.6)
					* CFrame.Angles(row.facing > 0 and math.rad(38) or -math.rad(38), 0, 0),
				COLORS.woodDark, Enum.Material.Wood, canopy)
			brace.CanCollide = false
		end
		-- Kasau bawah atap + fascia depan (tepi atap tidak polos).
		for x = -roofLength / 2 + 5, roofLength / 2 - 5, 10 do
			makePart("KasauKanopi", Vector3.new(0.45, 0.45, roofDepth - 0.5),
				roofCf * CFrame.new(x, -0.42, 0), COLORS.woodDark, Enum.Material.Wood, canopy).CanCollide = false
		end
		makePart("FasciaKanopi", Vector3.new(roofLength, 1.1, 0.35),
			CFrame.new(0, frontY - 0.1, frontZ + row.facing * 0.9),
			COLORS.wood, Enum.Material.WoodPlanks, canopy).CanCollide = false
		-- Umbul-umbul segitiga warna-warni di bawah fascia.
		local flagColors = {
			Color3.fromRGB(220, 70, 55), Color3.fromRGB(245, 190, 60),
			Color3.fromRGB(70, 170, 90), Color3.fromRGB(70, 130, 220),
		}
		local flagIndex = 0
		for x = -roofLength / 2 + 4, roofLength / 2 - 4, 6 do
			flagIndex += 1
			local flag = Instance.new("WedgePart")
			flag.Name = "UmbulUmbul"
			flag.Size = Vector3.new(0.18, 1.7, 2.4)
			flag.CFrame = CFrame.new(x, frontY - 1.45, frontZ + row.facing * 1.05)
				* CFrame.Angles(0, 0, math.rad(90))
			flag.Color = flagColors[(flagIndex - 1) % #flagColors + 1]
			flag.Material = Enum.Material.Fabric
			flag.Anchored = true
			flag.CanCollide = false
			flag.Parent = canopy
		end
		-- String lampu gantung di bawah tepi depan atap
		-- Kabel string melengkung (sag) antar titik lampu.
		for x = -roofLength / 2 + 6, roofLength / 2 - 14, 8 do
			local a = Vector3.new(x, frontY - 0.55, frontZ + row.facing * 0.6)
			local b = Vector3.new(x + 8, frontY - 0.55, frontZ + row.facing * 0.6)
			local sagMid = (a + b) / 2 - Vector3.new(0, 0.85, 0)
			beamBetween("KabelString", a, sagMid, 0.09, Color3.fromRGB(25, 25, 25), Enum.Material.SmoothPlastic, canopy)
			beamBetween("KabelString", sagMid, b, 0.09, Color3.fromRGB(25, 25, 25), Enum.Material.SmoothPlastic, canopy)
		end
		local bulbIndex = 0
		for x = -roofLength / 2 + 6, roofLength / 2 - 6, 8 do
			bulbIndex += 1
			local sag = math.sin((x + 88) / 8 * math.pi) * 0.0 -- lurus, kabel di balok
			local bulbY = frontY - 1.6 - sag
			makePart("KabelLampu", Vector3.new(0.12, 0.9, 0.12),
				CFrame.new(x, frontY - 0.9, frontZ + row.facing * 0.6),
				Color3.fromRGB(30, 30, 30), Enum.Material.SmoothPlastic, canopy).CanCollide = false
			local bulb = makePart("LampuGantung", Vector3.new(0.65, 0.85, 0.65),
				CFrame.new(x, bulbY, frontZ + row.facing * 0.6), COLORS.bulb, Enum.Material.Neon, canopy)
			bulb.Shape = Enum.PartType.Ball
			bulb.CanCollide = false
			if bulbIndex % 2 == 1 then
				local light = Instance.new("PointLight")
				light.Color = Color3.fromRGB(255, 190, 110)
				light.Brightness = 1.5
				light.Range = 30
				light.Parent = bulb
			end
		end

		for i = 0, count - 1 do
			local id = row.first + i
			local x = startX + i * LAPAK_SPACING

			local lapak = makePart("Lapak_" .. id, Vector3.new(15, 1, 12),
				CFrame.new(x, PLATFORM_TOP - 0.5, row.z),
				cornerIds[id] and Color3.fromRGB(120, 108, 88) or COLORS.concrete,
				Enum.Material.Concrete, lapaks)
			lapak:SetAttribute("LapakId", id)
			lapak:SetAttribute("IsCorner", cornerIds[id] == true)
			-- Trim kayu tepi platform + tikar anyaman di bawah kursi: tidak kotak polos.
			makePart("TrimDepanLapak", Vector3.new(15.3, 0.35, 0.5),
				CFrame.new(x, PLATFORM_TOP - 0.15, row.z + row.facing * 6.1),
				COLORS.woodDark, Enum.Material.Wood, lapak).CanCollide = false
			for _, dx in ipairs({ -7.6, 7.6 }) do
				makePart("TrimSampingLapak", Vector3.new(0.5, 0.35, 12.3),
					CFrame.new(x + dx, PLATFORM_TOP - 0.15, row.z),
					COLORS.woodDark, Enum.Material.Wood, lapak).CanCollide = false
			end
			makePart("TikarLapak", Vector3.new(6.5, 0.12, 5),
				CFrame.new(x - 1.5, PLATFORM_TOP + 0.06, row.z - row.facing * 0.6),
				cornerIds[id] and Color3.fromRGB(150, 60, 48) or Color3.fromRGB(168, 132, 84),
				Enum.Material.Fabric, lapak).CanCollide = false

			-- Papan nomor di bibir kolam depan lapak, menghadap pemain/kolam
			-- Papan nomor di pojok platform, bukan di tengah garis pandang kursi->kolam
			local signCf = CFrame.new(x + 5.6, 2.6, row.z + row.facing * 6.2) * CFrame.Angles(0, yaw, 0)
			makeSign(lapak, "Sign", Vector3.new(3.4, 2, 0.3), signCf,
				"LAPAK " .. id, COLORS.signBoard, COLORS.cream)
			makePart("TiangPapan", Vector3.new(0.35, 2.2, 0.35),
				CFrame.new(x + 5.6, 1.1, row.z + row.facing * 6.2), COLORS.woodDark, Enum.Material.Wood, lapak)

			-- Kursi resmi Dining Chair menghadap kolam (yaw sama dengan seat)
			local kursiCf = CFrame.new(x - 1.5, PLATFORM_TOP + 2, row.z - row.facing * 1)
				* CFrame.Angles(0, yaw, 0)
			local kursi, kursiHeight = cloneAsset(AssetIds.Chair or AssetIds.KursiPlastik,
				"Kursi", kursiCf, lapak, PLATFORM_TOP)
			if not kursi then
				kursiHeight = 3
				makePart("Kursi", Vector3.new(2.2, 0.4, 2.2),
					CFrame.new(x - 1.5, PLATFORM_TOP + 1.6, row.z - row.facing * 1),
					Color3.fromRGB(180, 45, 40), Enum.Material.SmoothPlastic, lapak)
			end
			-- Seat aktif tepat di dudukan kursi, menghadap kolam; lompat = berdiri.
			local seatY = PLATFORM_TOP + math.max(1.4, kursiHeight * 0.45)
			local seat = Instance.new("Seat")
			seat.Name = "Seat"
			seat.Size = Vector3.new(2, 0.4, 2)
			seat.CFrame = CFrame.new(x - 1.5, seatY, row.z - row.facing * 1) * CFrame.Angles(0, yaw, 0)
			seat.Anchored = true
			seat.Transparency = 1
			seat.CanCollide = false
			seat.Disabled = false
			seat.Parent = lapak
			seat:GetPropertyChangedSignal("Occupant"):Connect(function()
				local humanoid = seat.Occupant
				if humanoid then
					humanoid.JumpPower = 50
					local conn
					conn = humanoid:GetPropertyChangedSignal("Jump"):Connect(function()
						if humanoid.Jump and seat.Occupant == humanoid then
							seat.Disabled = true
							humanoid.Sit = false
							task.delay(0.5, function()
								seat.Disabled = false
							end)
							if conn then conn:Disconnect() end
						end
					end)
				end
			end)

			-- Meja kecil samping kursi + termos & toples umpan
			local mejaX = x + 3.2
			makePart("MejaKecil", Vector3.new(3, 0.3, 2.2),
				CFrame.new(mejaX, PLATFORM_TOP + 1.7, row.z - row.facing * 1),
				COLORS.woodLight, Enum.Material.Wood, lapak)
			for _, dx in ipairs({ -1.25, 1.25 }) do
				for _, dz in ipairs({ -0.85, 0.85 }) do
					makePart("KakiMeja", Vector3.new(0.28, 1.7, 0.28),
						CFrame.new(mejaX + dx, PLATFORM_TOP + 0.85, row.z - row.facing * 1 + dz),
						COLORS.woodDark, Enum.Material.Wood, lapak)
				end
			end
			local termos = makePart("Termos", Vector3.new(1.1, 0.75, 0.75),
				CFrame.new(mejaX - 0.8, PLATFORM_TOP + 2.4, row.z - row.facing * 1)
					* CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(180, 184, 190), Enum.Material.Metal, lapak)
			termos.Shape = Enum.PartType.Cylinder
			local toples = makePart("ToplesUmpan", Vector3.new(0.7, 0.65, 0.65),
				CFrame.new(mejaX + 0.8, PLATFORM_TOP + 2.2, row.z - row.facing * 1)
					* CFrame.Angles(0, 0, math.rad(90)),
				Color3.fromRGB(200, 120, 60), Enum.Material.SmoothPlastic, lapak)
			toples.Shape = Enum.PartType.Cylinder

			-- Ember di sisi lain kursi
			local emberCf = CFrame.new(x - 4.6, PLATFORM_TOP + 0.85, row.z + row.facing * 1.5)
			if not cloneAsset(AssetIds.Bucket or AssetIds.Ember, "Ember", emberCf, lapak, PLATFORM_TOP) then
				makeBucketFallback(emberCf, lapak)
			end
		end
	end

	-- ===== Pagar kayu keliling (celah gerbang di Barat) =====
	local fence = Instance.new("Folder")
	fence.Name = "Pagar"
	fence.Parent = decor
	local function fenceRun(x1: number, z1: number, x2: number, z2: number)
		local length = math.sqrt((x2 - x1) ^ 2 + (z2 - z1) ^ 2)
		local yawF = math.atan2(-(z2 - z1), x2 - x1)
		local mid = CFrame.new((x1 + x2) / 2, 0, (z1 + z2) / 2) * CFrame.Angles(0, yawF, 0)
		makePart("PagarPanel", Vector3.new(length, 8, 0.5), mid * CFrame.new(0, 4, 0),
			COLORS.woodLight, Enum.Material.WoodPlanks, fence)
		makePart("PagarRelAtas", Vector3.new(length, 0.6, 0.8), mid * CFrame.new(0, 7.8, 0),
			COLORS.woodDark, Enum.Material.Wood, fence)
		-- Bilah vertikal tipis di muka panel: pagar tidak rata polos.
		local slats = math.floor(length / 7)
		for i = 0, slats do
			local lx = -length / 2 + 3 + i * 7
			if lx < length / 2 - 2 then
				makePart("BilahPagar", Vector3.new(0.55, 8.4, 0.72),
					mid * CFrame.new(lx, 4.2, 0),
					i % 2 == 0 and COLORS.woodLight or COLORS.wood,
					Enum.Material.Wood, fence).CanCollide = false
			end
		end
		local posts = math.max(2, math.floor(length / 14))
		for i = 0, posts do
			local t = i / posts
			makePart("TiangPagar", Vector3.new(0.9, 9, 0.9),
				CFrame.new(x1 + (x2 - x1) * t, 4.5, z1 + (z2 - z1) * t),
				COLORS.woodDark, Enum.Material.Wood, fence)
		end
	end
	fenceRun(-FENCE_X, -FENCE_Z, FENCE_X, -FENCE_Z) -- Utara
	fenceRun(-FENCE_X, FENCE_Z, FENCE_X, FENCE_Z) -- Selatan
	fenceRun(FENCE_X, -FENCE_Z, FENCE_X, FENCE_Z) -- Timur
	fenceRun(-FENCE_X, -FENCE_Z, -FENCE_X, -9) -- Barat atas gerbang
	fenceRun(-FENCE_X, 9, -FENCE_X, FENCE_Z) -- Barat bawah gerbang

	-- ===== DigSpots: kebun belakang Selatan (di luar kanopi, dalam pagar) =====
	-- Relokasi acak DiggingSystem: z = tepi kolam +18..+34 => 44..60, tetap di kebun ini.
	local digSpots = Instance.new("Folder")
	digSpots.Name = "DigSpots"
	digSpots.Parent = Workspace
	makePart("KebunBelakang", Vector3.new(POND_LENGTH + 20, 0.35, 18),
		CFrame.new(0, 0.18, FENCE_Z - 10), Color3.fromRGB(58, 74, 40), Enum.Material.Grass, decor)
	for i = 1, 4 do
		local x = -60 + (i - 1) * 40
		local spot = makePart("Spot_" .. i, Vector3.new(9, 0.7, 9),
			CFrame.new(x, 0.55, FENCE_Z - 11),
			Color3.fromRGB(74, 54, 36), Enum.Material.Ground, digSpots)
		spot:SetAttribute("SpotId", i)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Nyangkul Cacing"
		prompt.ObjectText = "Tanah Gembur"
		prompt.MaxActivationDistance = 16
		prompt.Parent = spot
		-- Gundukan tanah + semak kecil penanda
		local mound = makePart("Gundukan", Vector3.new(4, 1.4, 4),
			CFrame.new(x + 2.5, 0.9, FENCE_Z - 13.5), Color3.fromRGB(88, 64, 42),
			Enum.Material.Ground, decor)
		mound.Shape = Enum.PartType.Ball
		mound.CanCollide = false
	end
	makeSign(decor, "PapanKebun", Vector3.new(16, 2.6, 0.4),
		CFrame.new(0, 3.4, FENCE_Z - 19.5) * CFrame.Angles(0, math.pi, 0),
		"KEBUN CACING — NYANGKUL GRATIS", COLORS.signBoard, COLORS.cream)

	buildSection("WarungKopi", function()
	-- ===== Warung kopi (tenggara, menghadap Barat/Utara ke area kolam) =====
	local warung = Instance.new("Folder")
	warung.Name = "WarungKopi"
	warung.Parent = decor
	local wx, wz = 90, 46 -- pusat bangunan
	local wW, wD, wH = 26, 15, 10 -- lebar X, dalam Z, tinggi dinding
	makePart("LantaiWarung", Vector3.new(wW + 6, 0.6, wD + 8), CFrame.new(wx, 0.3, wz),
		COLORS.concrete, Enum.Material.Concrete, warung)
	-- Dinding belakang (Selatan) + samping (Timur), depan (Utara) terbuka sebagian
	makePart("DindingBelakang", Vector3.new(wW, wH, 0.6), CFrame.new(wx, wH / 2, wz + wD / 2),
		COLORS.warungWall, Enum.Material.WoodPlanks, warung)
	makePart("DindingTimur", Vector3.new(0.6, wH, wD), CFrame.new(wx + wW / 2, wH / 2, wz),
		COLORS.warungWall, Enum.Material.WoodPlanks, warung)
	makePart("DindingBarat", Vector3.new(0.6, wH, wD), CFrame.new(wx - wW / 2, wH / 2, wz),
		COLORS.warungWall, Enum.Material.WoodPlanks, warung)
	-- Dinding depan: dua segmen + jendela etalase di tengah
	makePart("DindingDepanKiri", Vector3.new(7, wH, 0.6), CFrame.new(wx - wW / 2 + 3.5, wH / 2, wz - wD / 2),
		COLORS.warungWall, Enum.Material.WoodPlanks, warung)
	makePart("DindingDepanKanan", Vector3.new(7, wH, 0.6), CFrame.new(wx + wW / 2 - 3.5, wH / 2, wz - wD / 2),
		COLORS.warungWall, Enum.Material.WoodPlanks, warung)
	makePart("DindingDepanAtas", Vector3.new(wW - 14, 3, 0.6), CFrame.new(wx, wH - 1.5, wz - wD / 2),
		COLORS.warungWall, Enum.Material.WoodPlanks, warung)
	-- Meja etalase + rak barang warna-warni
	makePart("MejaEtalase", Vector3.new(11, 3.2, 2), CFrame.new(wx, 1.9, wz - wD / 2 + 1.6),
		COLORS.wood, Enum.Material.Wood, warung)
	local snackColors = {
		Color3.fromRGB(220, 60, 50), Color3.fromRGB(240, 180, 40), Color3.fromRGB(60, 160, 80),
		Color3.fromRGB(50, 110, 200), Color3.fromRGB(230, 120, 40), Color3.fromRGB(180, 60, 160),
	}
	for shelf = 0, 1 do
		makePart("RakWarung", Vector3.new(11, 0.3, 1.4),
			CFrame.new(wx, 4.6 + shelf * 2, wz - wD / 2 + 1.2), COLORS.woodDark, Enum.Material.Wood, warung)
		for i = 0, 7 do
			makePart("BarangWarung", Vector3.new(1, 1.4, 0.8),
				CFrame.new(wx - 4.9 + i * 1.4, 5.45 + shelf * 2, wz - wD / 2 + 1.2),
				snackColors[(i + shelf * 3) % #snackColors + 1], Enum.Material.SmoothPlastic, warung)
		end
	end
	-- Atap warung miring + teras
	local warungRoofCf = CFrame.new(wx, wH + 1.6, wz - 1) * CFrame.Angles(math.rad(-10), 0, 0)
	makePart("AtapWarung", Vector3.new(wW + 5, 0.4, wD + 7), warungRoofCf,
		COLORS.warungRoof, Enum.Material.Metal, warung)
	for _, dx in ipairs({ -wW / 2 - 1, wW / 2 + 1 }) do
		makePart("TiangTeras", Vector3.new(0.8, wH + 0.4, 0.8),
			CFrame.new(wx + dx, (wH + 0.4) / 2, wz - wD / 2 - 3.4), COLORS.wood, Enum.Material.Wood, warung)
	end
	-- Papan nama warung menghadap Utara (ke kolam/jalan)
	makeSign(warung, "PapanWarung", Vector3.new(20, 3.4, 0.4),
		CFrame.new(wx, wH - 0.6, wz - wD / 2 - 0.6) * CFrame.Angles(0, math.pi, 0),
		"WARUNG KOPI KANG JALAL", COLORS.signBoard, Color3.fromRGB(255, 214, 130))
	-- Bangku panjang + meja di teras
	for _, dx in ipairs({ -8, 8 }) do
		makePart("BangkuTeras", Vector3.new(7, 0.4, 1.8), CFrame.new(wx + dx, 1.7, wz - wD / 2 - 3),
			COLORS.woodLight, Enum.Material.Wood, warung)
		makePart("MejaTeras", Vector3.new(6, 0.35, 2.6), CFrame.new(wx + dx, 2.6, wz - wD / 2 - 5.2),
			COLORS.wood, Enum.Material.Wood, warung)
	end
	-- Garis papan vertikal dinding depan + bingkai etalase.
	for i = 0, 10 do
		makePart("GarisPapanWarung", Vector3.new(0.28, wH - 0.4, 0.18),
			CFrame.new(wx - wW / 2 + 1.2 + i * 2.45, wH / 2, wz - wD / 2 - 0.38),
			COLORS.woodDark, Enum.Material.Wood, warung).CanCollide = false
	end
	makePart("BingkaiEtalaseAtas", Vector3.new(12.4, 0.5, 0.5),
		CFrame.new(wx, 7.1, wz - wD / 2 - 0.2), COLORS.woodDark, Enum.Material.Wood, warung).CanCollide = false
	-- Poster menu di dinding depan.
	makeSign(warung, "PosterMenu", Vector3.new(4.6, 3, 0.25),
		CFrame.new(wx - 9.5, 5.6, wz - wD / 2 - 0.55) * CFrame.Angles(0, math.pi, 0),
		"KOPI 3RB\nINDOMIE 8RB\nES TEH 4RB", COLORS.cream, COLORS.bannerText)
	makeSign(warung, "PosterLomba", Vector3.new(4.6, 3, 0.25),
		CFrame.new(wx + 9.5, 5.6, wz - wD / 2 - 0.55) * CFrame.Angles(0, math.pi, 0),
		"LOMBA GALATAMA\nTIAP MALAM!", Color3.fromRGB(255, 214, 130), COLORS.signBoard)
	-- Peti kayu, jeriken, pot tanaman di teras warung.
	for i, dx in ipairs({ -12.5, -11, 12 }) do
		makePart("PetiKayu", Vector3.new(2.2, 1.8, 2.2),
			CFrame.new(wx + dx, 1.5, wz - wD / 2 - 2.2) * CFrame.Angles(0, i * 0.35, 0),
			COLORS.woodLight, Enum.Material.WoodPlanks, warung)
	end
	for _, dx in ipairs({ 10.6, 11.8 }) do
		makeCyl("Jeriken", 2.1, 1.15, CFrame.new(wx + dx, 1.65, wz - wD / 2 - 4.6),
			Color3.fromRGB(52, 110, 180), Enum.Material.SmoothPlastic, warung).CanCollide = false
	end
	for _, dx in ipairs({ -13, 13 }) do
		makeCyl("PotTanaman", 1.3, 1.7, CFrame.new(wx + dx, 1.25, wz - wD / 2 - 5.4),
			Color3.fromRGB(160, 84, 52), Enum.Material.Brick, warung).CanCollide = false
		makeBall("TanamanPot", Vector3.new(2.1, 1.7, 2.1),
			CFrame.new(wx + dx, 2.6, wz - wD / 2 - 5.4), COLORS.leafLight, Enum.Material.Grass, warung)
	end
	local warungLight = makePart("LampuWarung", Vector3.new(0.7, 0.7, 0.7),
		CFrame.new(wx, wH - 1, wz - wD / 2 - 2.5), COLORS.bulb, Enum.Material.Neon, warung)
	warungLight.Shape = Enum.PartType.Ball
	warungLight.CanCollide = false
	local wl = Instance.new("PointLight")
	wl.Color = Color3.fromRGB(255, 190, 110)
	wl.Brightness = 1.8
	wl.Range = 34
	wl.Parent = warungLight

	end)

	buildSection("PintuMasuk", function()
	-- ===== Pintu masuk Barat: gerbang + banner + spawn =====
	local gate = Instance.new("Folder")
	gate.Name = "PintuMasuk"
	gate.Parent = decor
	for _, s in ipairs({ -1, 1 }) do
		makePart("TiangGerbang", Vector3.new(1.2, 15, 1.2),
			CFrame.new(-FENCE_X + 2, 7.5, s * 8), COLORS.woodDark, Enum.Material.Wood, gate)
	end
	makePart("PalangGerbang", Vector3.new(1, 1, 18), CFrame.new(-FENCE_X + 2, 14.6, 0),
		COLORS.woodDark, Enum.Material.Wood, gate)
	-- Banner dua sisi (menghadap luar Barat & dalam Timur)
	makeSign(gate, "BannerMasuk", Vector3.new(0.4, 5.5, 17),
		CFrame.new(-FENCE_X + 2, 11.4, 0) * CFrame.Angles(0, -math.pi / 2, 0),
		"KOLAM PANCING GALATAMA LELE BARKAH", COLORS.banner, COLORS.bannerText)
	makeSign(gate, "BannerMasukDalam", Vector3.new(0.4, 5.5, 17),
		CFrame.new(-FENCE_X + 2.45, 11.4, 0) * CFrame.Angles(0, math.pi / 2, 0),
		"KOLAM PANCING GALATAMA LELE BARKAH", COLORS.banner, COLORS.bannerText)
	-- Banner besar di pagar Utara menghadap kolam (seperti konsep)
	makeSign(decor, "BannerUtara", Vector3.new(44, 8, 0.4),
		CFrame.new(0, 7, -FENCE_Z + 1.2) * CFrame.Angles(0, math.pi, 0),
		"KOLAM PANCING\nGALATAMA LELE \"BARKAH\"", COLORS.banner, COLORS.bannerText)

	end)

	buildSection("DekorAkhir", function()
	-- ===== Dekor: pohon, semak, rumput =====
	local treeSpots = {
		{ -98, -52, 1.2 }, { -70, -56, 1 }, { 40, -56, 1.15 }, { 96, -50, 1.25 },
		{ 100, 8, 1.1 }, { -98, 50, 1.15 }, { -40, 57, 0.9 }, { 62, 57, 1 },
		{ -100, -24, 1 }, { 98, -24, 0.95 },
	}
	for _, t in ipairs(treeSpots) do
		makeTree(t[1], t[2], t[3], decor)
	end
	-- Semak & rumpun rumput deterministik (seed tetap, tidak berubah tiap restart)
	local rng = Random.new(20261217)
	for _ = 1, 90 do
		local x = rng:NextNumber(-FENCE_X + 4, FENCE_X - 4)
		local z = rng:NextNumber(-FENCE_Z + 4, FENCE_Z - 4)
		-- Jauhi kolam, lapak, jalan, warung, spawn
		local inPond = math.abs(x) < POND_LENGTH / 2 + 6 and math.abs(z) < ROW_Z + 14
		local inWarung = x > 72 and z > 30
		local inSpawn = x < -84 and math.abs(z) < 9
		if not inPond and not inWarung and not inSpawn then
			local s = rng:NextNumber(1.2, 2.6)
			local bush = makePart("Semak", Vector3.new(s, s * 0.7, s),
				CFrame.new(x, s * 0.3, z),
				rng:NextNumber() > 0.5 and COLORS.leaf or COLORS.grassDark,
				Enum.Material.Grass, decor)
			bush.Shape = Enum.PartType.Ball
			bush.CanCollide = false
			makeBall("SemakAtas", Vector3.new(s * 0.62, s * 0.5, s * 0.62),
				CFrame.new(x + s * 0.22, s * 0.62, z - s * 0.15),
				COLORS.leafLight, Enum.Material.Grass, decor)
		end
	end
	-- Bercak tanah/rumput bervariasi (cakram pipih) supaya tanah tidak rata.
	for _ = 1, 44 do
		local x = rng:NextNumber(-FENCE_X + 5, FENCE_X - 5)
		local z = rng:NextNumber(-FENCE_Z + 5, FENCE_Z - 5)
		local inPond = math.abs(x) < POND_LENGTH / 2 + 8 and math.abs(z) < ROW_Z + 15
		if not inPond then
			local d = rng:NextNumber(5, 11)
			local patch = makeCyl("BercakTanah", 0.14, d, CFrame.new(x, 0.1, z),
				rng:NextNumber() > 0.5 and COLORS.grassDark or Color3.fromRGB(96, 84, 58),
				Enum.Material.Ground, decor)
			patch.CanCollide = false
		end
	end
	-- Ban bekas bertumpuk dekat gerbang & warung (dekor empang).
	for _, spot in ipairs({ { -96, 14 }, { 74, 34 }, { -96, -14 } }) do
		for level = 0, 1 do
			local tire = makeCyl("BanBekas", 1.1, 3.1,
				CFrame.new(spot[1] + level * 0.3, 0.65 + level * 1.15, spot[2]),
				Color3.fromRGB(32, 32, 36), Enum.Material.Rubber, decor)
			tire.CanCollide = false
			local hole = makeCyl("LubangBan", 1.16, 1.7,
				CFrame.new(spot[1] + level * 0.3, 0.65 + level * 1.15, spot[2]),
				COLORS.grassDark, Enum.Material.Grass, decor)
			hole.CanCollide = false
		end
	end
	-- Tiang umbul-umbul tinggi di gerbang masuk.
	for _, s in ipairs({ -1, 1 }) do
		beamBetween("TiangUmbul", Vector3.new(-FENCE_X + 6, 0, s * 11),
			Vector3.new(-FENCE_X + 6, 21, s * 11), 0.35, COLORS.woodDark, Enum.Material.Wood, decor)
		local flag = Instance.new("WedgePart")
		flag.Name = "UmbulGerbang"
		flag.Size = Vector3.new(0.25, 9, 3.2)
		flag.CFrame = CFrame.new(-FENCE_X + 6, 16.5, s * 11 + 1.7) * CFrame.Angles(0, 0, math.rad(90))
		flag.Color = s > 0 and Color3.fromRGB(220, 70, 55) or Color3.fromRGB(245, 190, 60)
		flag.Material = Enum.Material.Fabric
		flag.Anchored = true
		flag.CanCollide = false
		flag.Parent = decor
	end
	-- Batu-batu tepi kolam sudut
	for _, c in ipairs({ { -88, -30 }, { 88, -30 }, { -88, 30 }, { 88, 30 } }) do
		local rock = makePart("Batu", Vector3.new(3.4, 2.2, 3),
			CFrame.new(c[1], 0.8, c[2]) * CFrame.Angles(0, rng:NextNumber(0, 3), 0),
			Color3.fromRGB(105, 105, 100), Enum.Material.Slate, decor)
		rock.Shape = Enum.PartType.Ball
	end
	end)
end

build()

-- Model ikan resmi ke ReplicatedStorage/Assets/CatfishModel (jika ID terverifikasi ada).
local assetsFolder = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assetsFolder.Name = "Assets"
assetsFolder.Parent = ReplicatedStorage
cloneAsset(AssetIds.Catfish or AssetIds.ModelLele, "CatfishModel", CFrame.new(0, -50, 0), assetsFolder)
