-- MapBuilder.server.lua — GALATAMA: LELE
-- Bangun empang saat server start (ARCHITECTURE.md S3): PondZone di tengah,
-- Lapak_1..15 dua deret berhadapan di sisi panjang, DigSpots di kebun luar,
-- lighting malam ClockTime=20 + lampu gantung, prop dari Config.AssetIds.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local InsertService = game:GetService("InsertService")
local Workspace = game:GetService("Workspace")

-- Config ada di branch tiket-1; fallback aman sebelum merge ke main.
local Config = nil
local shared = ReplicatedStorage:FindFirstChild("Shared")
local configModule = shared and shared:FindFirstChild("Config")
if configModule then
	local ok, result = pcall(require, configModule)
	if ok then
		Config = result
	end
end
local AssetIds = (Config and Config.AssetIds) or { KursiPlastik = 0, Ember = 0, ModelLele = 0 }

-- Dimensi empang (studs). Sisi panjang = sumbu X.
local POND_LENGTH = 120
local POND_WIDTH = 36
local POND_DEPTH = 3
local LAPAK_SPACING = 14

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

-- Loader prop: pakai AssetId dari Config; AssetId == 0 -> fallback Part rapi.
local function spawnProp(assetId: number, fallbackName: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance)
	if assetId and assetId ~= 0 then
		local ok, model = pcall(function()
			return InsertService:LoadAsset(assetId)
		end)
		if ok and model then
			model.Name = fallbackName
			model.Parent = parent
			if model:IsA("Model") then
				model:PivotTo(cframe)
			elseif model:IsA("BasePart") then
				model.CFrame = cframe
			end
			return model
		end
	end
	return makePart(fallbackName, size, cframe, color, Enum.Material.SmoothPlastic, parent)
end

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

local function cloneAsset(assetId: number, name: string, cframe: CFrame, parent: Instance): Instance?
	local template = loadAssetCached(assetId)
	if not template then
		return nil
	end
	local clone = template:Clone()
	clone.Name = name
	clone.Parent = parent
	for _, descendant in ipairs(clone:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
		end
	end
	if clone:IsA("Model") then
		clone:PivotTo(cframe)
	elseif clone:IsA("BasePart") then
		clone.CFrame = cframe
	end
	return clone
end

local function build()

-- Model ikan resmi ke ReplicatedStorage/Assets/CatfishModel (jika ID terverifikasi ada).
local assetsFolder = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assetsFolder.Name = "Assets"
assetsFolder.Parent = ReplicatedStorage
cloneAsset(AssetIds.Catfish or AssetIds.ModelLele, "CatfishModel", CFrame.new(0, -50, 0), assetsFolder)
	-- Bersihkan hasil build lama (server restart / re-run di Studio).
	for _, name in ipairs({ "PondZone", "Lapaks", "DigSpots", "EmpangDecor" }) do
		local old = Workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end

	-- Lighting malam
	Lighting.ClockTime = 20
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(40, 48, 70)
	Lighting.OutdoorAmbient = Color3.fromRGB(35, 42, 62)

	local decor = Instance.new("Folder")
	decor.Name = "EmpangDecor"
	decor.Parent = Workspace

	-- Tanah & bibir kolam beton
	makePart("Ground", Vector3.new(POND_LENGTH + 60, 1, POND_WIDTH + 60), CFrame.new(0, -0.5, 0),
		Color3.fromRGB(52, 64, 44), Enum.Material.Grass, decor)
	local rimColor = Color3.fromRGB(128, 126, 118)
	makePart("PondRimUtara", Vector3.new(POND_LENGTH + 6, 1.2, 3), CFrame.new(0, 0.1, -(POND_WIDTH / 2 + 1.5)), rimColor, Enum.Material.Concrete, decor)
	makePart("PondRimSelatan", Vector3.new(POND_LENGTH + 6, 1.2, 3), CFrame.new(0, 0.1, POND_WIDTH / 2 + 1.5), rimColor, Enum.Material.Concrete, decor)
	makePart("PondRimBarat", Vector3.new(3, 1.2, POND_WIDTH), CFrame.new(-(POND_LENGTH / 2 + 1.5), 0.1, 0), rimColor, Enum.Material.Concrete, decor)
	makePart("PondRimTimur", Vector3.new(3, 1.2, POND_WIDTH), CFrame.new(POND_LENGTH / 2 + 1.5, 0.1, 0), rimColor, Enum.Material.Concrete, decor)
	makePart("PondFloor", Vector3.new(POND_LENGTH, 1, POND_WIDTH), CFrame.new(0, -3.5, 0),
		Color3.fromRGB(24, 38, 30), Enum.Material.Slate, decor)

	-- PondZone: area air persegi panjang di antara dua deret (validasi kail).
	local pond = makePart("PondZone", Vector3.new(POND_LENGTH, POND_DEPTH, POND_WIDTH),
		CFrame.new(0, 0.4, 0), Color3.fromRGB(38, 74, 52), Enum.Material.Glass, Workspace)
	pond.Transparency = 0.25
	pond.CanCollide = false
	pond:SetAttribute("IsPondZone", true)

	-- Lapaks: Utara 1-8 (z negatif, menghadap Selatan/+Z), Selatan 9-15 (menghadap Utara/-Z).
	local lapaks = Instance.new("Folder")
	lapaks.Name = "Lapaks"
	lapaks.Parent = Workspace

	local cornerIds = { [1] = true, [8] = true, [9] = true, [15] = true }
	local rows = {
		{ first = 1, last = 8, z = -(POND_WIDTH / 2 + 5), facing = 1 }, -- Utara -> Selatan
		{ first = 9, last = 15, z = POND_WIDTH / 2 + 5, facing = -1 }, -- Selatan -> Utara
	}

	for _, row in ipairs(rows) do
		local count = row.last - row.first + 1
		local startX = -((count - 1) * LAPAK_SPACING) / 2
		for i = 0, count - 1 do
			local id = row.first + i
			local x = startX + i * LAPAK_SPACING
			local yaw = row.facing > 0 and 0 or math.pi
			local cf = CFrame.new(x, 1, row.z) * CFrame.Angles(0, yaw, 0)

			local lapak = makePart("Lapak_" .. id, Vector3.new(10, 1, 8), cf,
				Color3.fromRGB(105, 100, 92), Enum.Material.Concrete, lapaks)
			lapak:SetAttribute("LapakId", id)
			lapak:SetAttribute("IsCorner", cornerIds[id] == true)

			-- Papan nomor lapak menghadap kolam
			local sign = makePart("Sign", Vector3.new(3, 2, 0.3),
				CFrame.new(x, 2.2, row.z + row.facing * 3.8) * CFrame.Angles(0, yaw, 0),
				Color3.fromRGB(70, 50, 32), Enum.Material.Wood, lapak)
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.Parent = sign
			local text = Instance.new("TextLabel")
			text.Size = UDim2.fromScale(1, 1)
			text.BackgroundTransparency = 1
			text.Font = Enum.Font.FredokaOne
			text.TextScaled = true
			text.TextColor3 = Color3.fromRGB(245, 240, 225)
			text.Text = "LAPAK " .. id
			text.Parent = gui

			-- Kursi + ember tiap lapak (AssetId / fallback)
			local kursiCf = CFrame.new(x, 2.3, row.z - row.facing * 1.5) * CFrame.Angles(0, yaw, 0)
			if not cloneAsset(AssetIds.Chair or AssetIds.KursiPlastik, "Kursi", kursiCf, lapak) then
				spawnProp(0, "Kursi", Vector3.new(2.2, 2.6, 2.2), kursiCf, Color3.fromRGB(180, 45, 40), lapak)
			end
			local seat = Instance.new("Seat")
			seat.Name = "Seat"
			seat.Size = Vector3.new(2, 0.4, 2)
			seat.CFrame = kursiCf * CFrame.new(0, 0.6, 0)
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
			local emberCf = CFrame.new(x + 3, 1.9, row.z - row.facing * 1.5)
			if not cloneAsset(AssetIds.Bucket or AssetIds.Ember, "Ember", emberCf, lapak) then
				spawnProp(0, "Ember", Vector3.new(1.8, 1.8, 1.8), emberCf, Color3.fromRGB(45, 95, 160), lapak)
			end
		end
	end

	-- DigSpots: tanah gembur di kebun belakang luar kolam (sisi Selatan, di belakang deret 9-15)
	local digSpots = Instance.new("Folder")
	digSpots.Name = "DigSpots"
	digSpots.Parent = Workspace
	for i = 1, 4 do
		local x = -45 + (i - 1) * 30
		local spot = makePart("Spot_" .. i, Vector3.new(8, 0.6, 8),
			CFrame.new(x, 0.3, POND_WIDTH / 2 + 24),
			Color3.fromRGB(74, 54, 36), Enum.Material.Ground, digSpots)
		spot:SetAttribute("SpotId", i)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Nyangkul Cacing"
		prompt.ObjectText = "Tanah Gembur"
		prompt.MaxActivationDistance = 16
		prompt.Parent = spot
	end

	-- Lampu gantung kuning hangat di atas kedua deret lapak
	for _, row in ipairs(rows) do
		for i = 0, 7 do
			local x = -49 + i * 14
			local bulb = makePart("LampuGantung", Vector3.new(0.8, 0.8, 0.8),
				CFrame.new(x, 13, row.z), Color3.fromRGB(255, 205, 120), Enum.Material.Neon, decor)
			bulb.Shape = Enum.PartType.Ball
			bulb.CanCollide = false
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 190, 110)
			light.Brightness = 1.6
			light.Range = 26
			light.Parent = bulb
			-- Tiang + kabel sederhana
			makePart("TiangLampu", Vector3.new(0.5, 13, 0.5),
				CFrame.new(x, 6.5, row.z - row.facing * 4),
				Color3.fromRGB(70, 50, 32), Enum.Material.Wood, decor)
		end
	end
end

build()

-- Model ikan resmi ke ReplicatedStorage/Assets/CatfishModel (jika ID terverifikasi ada).
local assetsFolder = ReplicatedStorage:FindFirstChild("Assets") or Instance.new("Folder")
assetsFolder.Name = "Assets"
assetsFolder.Parent = ReplicatedStorage
cloneAsset(AssetIds.Catfish or AssetIds.ModelLele, "CatfishModel", CFrame.new(0, -50, 0), assetsFolder)
