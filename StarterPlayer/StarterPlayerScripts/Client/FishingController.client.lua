-- FishingController.client.lua — GALATAMA: LELE
-- Lempar kail tap/tombol, pelampung starlight + tali, minigame tarikan jempol.
-- Client hanya visual/input; semua kalkulasi di server (ARCHITECTURE.md S1).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local UIComponents = require(Shared:WaitForChild("UIComponents", 10))
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local CastRod = Remotes:WaitForChild("CastRod", 10)
local HookFish = Remotes:WaitForChild("HookFish", 10)
local ReelResult = Remotes:WaitForChild("ReelResult", 10)
local CastRejected = Remotes:WaitForChild("CastRejected", 10)

if not player:GetAttribute("SelectedBait") then
	player:SetAttribute("SelectedBait", "cacing")
end

local gui = UIComponents.CreateScreenGui("FishingGui", player:WaitForChild("PlayerGui", 10))
local tensionBar = UIComponents.CreateTensionBar(gui)
local castButton = UIComponents.CreateButton(gui, "LEMPAR KAIL", UDim2.fromScale(0.145, 0.085), UDim2.fromScale(0.83, 0.615), "primary")
local pullButton = UIComponents.CreateButton(gui, "TARIK!", UDim2.fromScale(0.19, 0.085), UDim2.fromScale(0.5, 0.795), "danger")
pullButton.Visible = false
local toast = UIComponents.CreateLabel(gui, "", UDim2.fromScale(0.6, 0.05), UDim2.fromScale(0.5, 0.68), 20, Color3.fromRGB(255, 210, 120))
toast.Visible = false

local bobber: Part? = nil
local hookedFish: Model? = nil
local linePart: Part? = nil
local rodPart: Part? = nil
local castActive = false
local castSerial = 0
local reeling = false
local holding = false
local castOrigin: Vector3? = nil
local castCancelled = false
local serverCancelled = false
local toastToken = 0

local function showToast(message: string)
	toastToken += 1
	local token = toastToken
	toast.Text = message
	toast.Visible = true
	task.delay(2.5, function()
		if toastToken == token then
			toast.Visible = false
		end
	end)
end

local function hideToast()
	toastToken += 1
	toast.Visible = false
end

-- Sembunyikan prompt duduk/saat menarik ikan; selalu dipulikan ke true.
local function setPromptsEnabled(enabled: boolean)
	ProximityPromptService.Enabled = enabled
end

local function clearVisual()
	if hookedFish then
		hookedFish:Destroy()
		hookedFish = nil
	end
	if bobber then
		bobber:Destroy()
		bobber = nil
	end
	if linePart then
		linePart:Destroy()
		linePart = nil
	end
	-- Joran tetap di tangan walau tidak sedang lempar.
end

ReelResult.OnClientEvent:Connect(function(payload)
	local isTable = type(payload) == "table"
	local message = isTable and payload.message or payload
	if type(message) ~= "string" then
		return
	end
	reeling = false
	holding = false
	if isTable and payload.cancel then
		serverCancelled = true
		showToast(message)
	end
	setPromptsEnabled(true)
	clearVisual()
end)

local function inAnyMatingZone()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root then return false end
	for _, name in ipairs({ "PondHarian", "PondGalatama" }) do
		local pond = Workspace:FindFirstChild(name)
		if pond and pond:IsA("BasePart") then
			local half = pond.Size / 2
			local offset = root.Position - pond.Position
			if math.abs(offset.X) <= half.X + 12 and math.abs(offset.Z) <= half.Z + 12 and root.Position.Y >= pond.Position.Y - 2 then
				return true
			end
		end
	end
	local lapaks = Workspace:FindFirstChild("Lapaks")
	if lapaks then
		for _, lapak in ipairs(lapaks:GetChildren()) do
			if lapak:IsA("BasePart") then
				local offset = root.Position - lapak.Position
				if math.abs(offset.X) <= lapak.Size.X / 2 + 12 and math.abs(offset.Z) <= 16 and root.Position.Y >= lapak.Position.Y - 2 then
					return true
				end
			end
		end
	end
	return false
end

local function ensureRod()
	if rodPart then
		return
	end
	rodPart = Instance.new("Part")
	rodPart.Name = "Joran"
	rodPart.Anchored = true
	rodPart.CanCollide = false
	rodPart.Color = Color3.fromRGB(90, 60, 35)
	rodPart.Material = Enum.Material.Wood
	rodPart.Size = Vector3.new(0.12, 0.12, 0.12)
		rodPart.Transparency = 1
		rodPart.Parent = Workspace
end

local function showBobber(targetPos: Vector3)
	clearVisual()
	bobber = Instance.new("Part")
	bobber.Name = "PelampungStarlight"
	bobber.Shape = Enum.PartType.Ball
	bobber.Size = Vector3.new(0.55, 0.55, 0.55)
	bobber.Position = targetPos + Vector3.new(0, 0.4, 0)
	bobber.Color = Color3.fromRGB(194, 81, 29)
	bobber.Material = Enum.Material.SmoothPlastic
	bobber.Anchored = true
	bobber.CanCollide = false
	bobber.Parent = Workspace

	linePart = Instance.new("Part")
	linePart.Name = "TaliPancing"
	linePart.Anchored = true
	linePart.CanCollide = false
	linePart.Color = Color3.fromRGB(235, 235, 235)
	linePart.Material = Enum.Material.SmoothPlastic
	linePart.Size = Vector3.new(0.05, 0.05, 0.05)
	linePart.Transparency = 1
	linePart.Parent = Workspace
	ensureRod()
end

RunService.RenderStepped:Connect(function()
	ensureRod()
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("HumanoidRootPart"))
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if hand and root and rodPart then
		-- Jalan jauh dari titik lempar: benang/kumbul dibatalkan, jangan melar
		-- melintasi map. castActive tetap true sampai server selesai agar
		-- tidak bisa lempar dobel; gigitan yang telanjur datang tetap bisa ditarik.
		if castActive and not castCancelled and bobber and castOrigin then
			local dx = root.Position.X - castOrigin.X
			local dz = root.Position.Z - castOrigin.Z
			if math.sqrt(dx * dx + dz * dz) > 18 then
				castCancelled = true
				clearVisual()
				showToast("Lemparan batal - kejauhan dari titik lempar")
			end
		end
		local handPos = hand.Position
		local tip = handPos + root.CFrame.LookVector * 6 + Vector3.new(0, 4.5, 0)
		local rodId = player:GetAttribute("EquippedRod") or "none"
		local styles = {
			patis = { Color3.fromRGB(150, 115, 70), Enum.Material.Wood, 0.1 },
			pinjaman = { Color3.fromRGB(120, 90, 55), Enum.Material.Wood, 0.1 },
			fiber = { Color3.fromRGB(45, 110, 190), Enum.Material.SmoothPlastic, 0.13 },
			karbon = { Color3.fromRGB(25, 25, 30), Enum.Material.Metal, 0.11 },
			keramat = { Color3.fromRGB(255, 190, 60), Enum.Material.Neon, 0.13 },
		}
		local style = styles[rodId]
		if style then
			rodPart.Color = style[1]
			rodPart.Material = style[2]
			rodPart.Size = Vector3.new(style[3], style[3], (tip - handPos).Magnitude)
			rodPart.CFrame = CFrame.lookAt((handPos + tip) / 2, tip)
			rodPart.Transparency = 0
		else
			rodPart.Transparency = 1
		end
		if bobber and linePart then
			local to = bobber.Position
			linePart.Size = Vector3.new(0.05, 0.05, (to - tip).Magnitude)
			linePart.CFrame = CFrame.lookAt((tip + to) / 2, to)
			linePart.Transparency = 0
		end
	end
end)

-- Server menolak lemparan: bersihkan visual + kasih tahu alasannya, jangan diam 30 detik.
CastRejected.OnClientEvent:Connect(function(reason)
	castActive = false
	castCancelled = false
	castOrigin = nil
	clearVisual()
	showToast(tostring(reason or "Belum bisa mancing"))
end)

local function castTo(targetPos: Vector3)
	if castActive or reeling then
		return
	end
	local bait = player:GetAttribute("SelectedBait") or "cacing"
	local essen = player:GetAttribute("SelectedEssen")
	castActive = true
	castSerial += 1
	local serial = castSerial
	castCancelled = false
	hideToast() -- alasan penolakan lama tidak boleh nempel di lemparan baru
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	castOrigin = root and root.Position or targetPos
	showBobber(targetPos)
	CastRod:FireServer(targetPos, bait, essen)
	-- Jika server menolak (umpan habis/sesi salah), visual dibersihkan setelah jeda.
	task.delay(30, function()
		if serial == castSerial and castActive and not reeling then
			castActive = false
			castCancelled = false
			castOrigin = nil
			clearVisual()
		end
	end)
end

local function castForward()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local lapakId = player:GetAttribute("LapakId") or 0
	local pond = Workspace:FindFirstChild(lapakId > 0 and "PondGalatama" or "PondHarian")
	if not root or not pond then return end
	local half = pond.Size / 2
	local localPos
	if lapakId > 0 then
		local lapaks = Workspace:FindFirstChild("Lapaks")
		local lapak = lapaks and lapaks:FindFirstChild("Lapak_" .. lapakId)
		if not lapak then return end
		-- Lurus dari pusat lapak, berhenti sebelum lajur pemain seberang.
		local from = pond.CFrame:PointToObjectSpace(lapak.Position)
		localPos = Vector3.new(from.X, half.Y, from.Z * 0.3)
	else
		local ahead = root.Position + root.CFrame.LookVector * 12
		local hit = pond.CFrame:PointToObjectSpace(ahead)
		localPos = Vector3.new(math.clamp(hit.X, 2-half.X, half.X-2), half.Y, math.clamp(hit.Z, 2-half.Z, half.Z-2))
	end
	castTo(pond.CFrame:PointToWorldSpace(localPos))
end

castButton.MouseButton1Click:Connect(castForward)

-- Tap langsung ke salah satu permukaan air. Server mengecek tiket dan lajur.
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed or reeling then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.Touch
		and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local ray = camera:ViewportPointToRay(input.Position.X, input.Position.Y)
	local params = RaycastParams.new()
	local ponds = {}
	for _, name in ipairs({ "PondGalatama", "PondHarian" }) do
		local pond = Workspace:FindFirstChild(name)
		if pond then table.insert(ponds, pond) end
	end
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = ponds
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 300, params)
	if result and result.Normal.Y > 0.9 then
		castTo(result.Position)
	end
end)

-- Minigame tarikan: jarum didorong ikan ke merah (difficulty), tahan/ketuk TARIK
-- menaikkan progres; progres penuh = menang, jarum mentok merah kelamaan = putus.
HookFish.OnClientEvent:Connect(function(fishWeight, difficulty, isIkanPita)
	if reeling then
		return
	end
	hideToast()
	castCancelled = false
	castOrigin = nil
	-- Sampah (0 kg): langsung selesai, tanpa bar tegangan/minigame.
	if not isIkanPita and (fishWeight or 0) <= 0 then
		castActive = false
		clearVisual()
		showToast("Nyangkut sampah...")
		-- Lewati anti instant-win server (0,8 dtk) sebelum lapor hasil.
		task.delay(0.9, function()
			ReelResult:FireServer(true)
		end)
		return
	end
	serverCancelled = false
	reeling = true
	castActive = false
	setPromptsEnabled(false)
	tensionBar.SetVisible(true)
	tensionBar.SetLabel(isIkanPita and "IKAN PITA! TARIK!" or string.format("STRIKE! %.1f kg — TARIK!", fishWeight))
	pullButton.Visible = true
	castButton.Visible = false

	-- Pelampung berkedip merah + bergetar.
	task.spawn(function()
		while reeling and bobber do

			if not hookedFish then
				bobber.Position += Vector3.new(math.random(-3, 3) / 10, 0.15, math.random(-3, 3) / 10)
			end
			task.wait(0.12)
			task.wait(0.12)
		end
	end)

	local bitePos = bobber and bobber.Position
	if bitePos and not isIkanPita then
		local assets = ReplicatedStorage:FindFirstChild("Assets")
		local template = assets and assets:FindFirstChild("Lele")
		if template and template:IsA("Model") then
			hookedFish = template:Clone()
			hookedFish:PivotTo(CFrame.new(bitePos))
			hookedFish.Parent = Workspace
		end
	end
	local tension = 0.35
	-- Kirim durasi per perubahan input, bukan setiap frame atau nilai LineHits.
	local wasHolding, duration, base = holding, 0, tension
	local function flushInput()
		if duration > 0 then
			ReelResult:FireServer("pull", duration, wasHolding)
			duration, base = 0, tension
		end
	end
	local progress = 0
	local redTime = 0
	local started = os.clock()
	local success = false
	local cancelReason = nil

	while reeling do
		local rodId = player:GetAttribute("EquippedRod") or "none"
		if rodId == "none" then
			cancelReason = "joran dilepas"
			success = false
			break
		end
		if not inAnyMatingZone() then
			cancelReason = "keluar area"
			success = false
			break
	 end
		local dt = RunService.RenderStepped:Wait()
		if not reeling then break end
		if holding ~= wasHolding then
			flushInput()
			wasHolding = holding
		end
		duration += dt
		local previous = tension
		-- Ikan menarik ke merah; menahan TARIK melawan + menambah progres.
		local rate = 0.25 + difficulty * 0.75 - (holding and 0.85 or 0)
		tension = base + duration * rate
		if holding then
			progress += dt * (0.45 - difficulty * 0.2)
		else
			progress += dt * 0.05
		end
		tension = math.clamp(tension, 0, 1)
		if previous < 1 and tension >= 1 then flushInput() end
		if hookedFish and bobber and bitePos then
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root then
				local delta = (root.Position - bitePos) * Vector3.new(1, 0, 1)
				local direction = delta.Magnitude > 0.01 and delta.Unit or Vector3.new(0, 0, -1)
				local lift = math.max(0, progress - 0.75) * 6
				local hook = bitePos + direction * math.max(0, delta.Magnitude - 3) * progress + Vector3.new(0, lift, 0)
				bobber.Position = hook
				local wiggle = math.sin((os.clock() - started)*10) * 0.16
				hookedFish:PivotTo(CFrame.lookAt(hook, hook + direction) * CFrame.Angles(0, wiggle, 0) * CFrame.new(0, -0.12, 1.7))
			end
		end
		tensionBar.SetValue(tension)

		if tension >= 0.98 then
			redTime += dt
		else
			redTime = math.max(0, redTime - dt)
		end

		if progress >= 1 then
			success = true
			break
		end
		if redTime >= 1.2 or os.clock() - started >= 18 then
			success = false
			break
		end
	end

	reeling = false
	holding = false
	setPromptsEnabled(true)
	tensionBar.SetVisible(false)
	pullButton.Visible = false
	castButton.Visible = true
	clearVisual()
	if cancelReason then
		showToast("Mancing dibatalkan (" .. cancelReason .. ").")
	end
	if not serverCancelled then
		flushInput()
		ReelResult:FireServer(success)
	end
end)

pullButton.MouseButton1Down:Connect(function()
	holding = true
end)
pullButton.MouseButton1Up:Connect(function()
	holding = false
end)
UserInputService.InputBegan:Connect(function(input)
	if reeling and (input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
		or input.KeyCode == Enum.KeyCode.E) then
		holding = true
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.Touch
		or input.UserInputType == Enum.UserInputType.MouseButton1
		or input.KeyCode == Enum.KeyCode.E then
		holding = false
	end
end)

-- Respawn/karakter reset: pastikan prompt tidak nyangkut false dan tarikan berhenti.
local function resetReelingForRespawn()
	reeling = false
	holding = false
	setPromptsEnabled(true)
	clearVisual()
end
player.CharacterAdded:Connect(resetReelingForRespawn)
player.CharacterRemoving:Connect(resetReelingForRespawn)
