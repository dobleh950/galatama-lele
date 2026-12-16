-- UIController.client.lua — GALATAMA: LELE
-- HUD atas, kontrol sesi, nyangkul cepat, Warung Empang (tab), papan juara, toast.
-- Semua UI lewat UIComponents (ARCHITECTURE.md S1), Scale ramah HP.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local Shared = ReplicatedStorage:WaitForChild("Shared", 10)
local Config = require(Shared:WaitForChild("Config", 10))
local UIComponents = require(Shared:WaitForChild("UIComponents", 10))
local Remotes = ReplicatedStorage:WaitForChild("Remotes", 10)
local SessionUpdate = Remotes:WaitForChild("SessionUpdate", 10)
local ShopAction = Remotes:WaitForChild("ShopAction", 10)
local DigWorm = Remotes:WaitForChild("DigWorm", 10)
local HookFish = Remotes:WaitForChild("HookFish", 10)

local gui = UIComponents.CreateScreenGui("MainGui", player:WaitForChild("PlayerGui", 10))

-- Toast notifikasi atas layar
local toast = UIComponents.CreateTag(gui, "", UDim2.fromScale(0.5, 0.16))
toast.Size = UDim2.fromScale(0.7, 0.06)
toast.Visible = false
local toastLabel = toast:WaitForChild("Text", 5)
local toastToken = 0
local function showToast(message: string)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = message
	toast.Visible = true
	task.delay(3.5, function()
		if toastToken == token then
			toast.Visible = false
		end
	end)
end

-- HUD atas
local hud = UIComponents.CreatePanel(gui, UDim2.fromScale(0.96, 0.13), UDim2.fromScale(0.5, 0.075))
local perakTag = UIComponents.CreateTag(hud, "0.0 Perak", UDim2.fromScale(0.13, 0.5))
local sessionTag = UIComponents.CreateTag(hud, "MENUNGGU 05:00", UDim2.fromScale(0.38, 0.5))
sessionTag.Size = UDim2.fromScale(0.3, 0.7)
local rodTag = UIComponents.CreateTag(hud, "Joran: -", UDim2.fromScale(0.63, 0.5))
local baitButton = UIComponents.CreateButton(hud, "Umpan: Cacing", UDim2.fromScale(0.17, 0.7), UDim2.fromScale(0.82, 0.3))
local essenButton = UIComponents.CreateButton(hud, "Essen: OFF", UDim2.fromScale(0.17, 0.7), UDim2.fromScale(0.82, 0.78))

local function refreshHud()
	local coins = player:GetAttribute("Coins") or 0
	perakTag.Text.Text = string.format("%.1f Perak", coins / 10)
	local rod = player:GetAttribute("EquippedRod") or "none"
	local left = player:GetAttribute("FreeRodSessionsLeft") or 0
	rodTag.Text.Text = rod == "patis" and string.format("Patis (%d sesi)", left) or ("Joran: " .. rod)
	local bait = player:GetAttribute("SelectedBait") or "cacing"
	local stock = bait == "cacing" and (player:GetAttribute("BaitCacing") or 0) or (player:GetAttribute("BaitPelet") or 0)
	baitButton.Text = string.format("Umpan: %s (%d)", bait == "cacing" and "Cacing" or "Pelet", stock)
	essenButton.Text = string.format("Essen: %s (%d)", player:GetAttribute("SelectedEssen") and "ON" or "OFF", player:GetAttribute("EssenOplosan") or 0)
end

baitButton.MouseButton1Click:Connect(function()
	local current = player:GetAttribute("SelectedBait") or "cacing"
	player:SetAttribute("SelectedBait", current == "cacing" and "pelet" or "cacing")
	refreshHud()
end)
essenButton.MouseButton1Click:Connect(function()
	if player:GetAttribute("SelectedEssen") then
		player:SetAttribute("SelectedEssen", nil)
	else
		player:SetAttribute("SelectedEssen", "oplosan")
	end
	refreshHud()
end)
for _, attribute in ipairs({ "Coins", "EquippedRod", "FreeRodSessionsLeft", "BaitCacing", "BaitPelet", "EssenOplosan" }) do
	player:GetAttributeChangedSignal(attribute):Connect(refreshHud)
end
refreshHud()

-- Tombol aksi sesi (WAITING) + nyangkul cepat
local registerButton = UIComponents.CreateButton(gui, "Daftar Galatama (1.0 Perak)", UDim2.fromScale(0.3, 0.08), UDim2.fromScale(0.18, 0.24))
local harianButton = UIComponents.CreateButton(gui, "Mancing Harian (0.5 Perak)", UDim2.fromScale(0.3, 0.08), UDim2.fromScale(0.18, 0.34))
local rentButton = UIComponents.CreateButton(gui, "Sewa Pojokan (15.0 Perak)", UDim2.fromScale(0.3, 0.08), UDim2.fromScale(0.18, 0.44))
local digButton = UIComponents.CreateButton(gui, "Nyangkul Cacing", UDim2.fromScale(0.34, 0.1), UDim2.fromScale(0.5, 0.68))
digButton.Visible = false

local function shopCall(action: string, itemId: string)
	task.spawn(function()
		local ok, message = ShopAction:InvokeServer(action, itemId)
		showToast(message or (ok and "Berhasil" or "Gagal"))
		refreshHud()
	end)
end

registerButton.MouseButton1Click:Connect(function()
	shopCall("register_galatama", "")
end)
harianButton.MouseButton1Click:Connect(function()
	shopCall("buy_harian", "")
end)
rentButton.MouseButton1Click:Connect(function()
	shopCall("rent_corner", "")
end)

local nearestSpot: BasePart? = nil
digButton.MouseButton1Click:Connect(function()
	if nearestSpot then
		DigWorm:FireServer(nearestSpot.Name)
	end
end)

task.spawn(function()
	while true do
		task.wait(0.4)
		nearestSpot = nil
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local digSpots = Workspace:FindFirstChild("DigSpots")
		if root and digSpots then
			for _, spot in ipairs(digSpots:GetChildren()) do
				if spot:IsA("BasePart") and (spot.Position - root.Position).Magnitude <= 16 then
					nearestSpot = spot
					break
				end
			end
		end
		digButton.Visible = nearestSpot ~= nil
	end
end)

-- Tap langsung pada DigSpot
task.spawn(function()
	local digSpots = Workspace:WaitForChild("DigSpots", 30)
	if not digSpots then
		return
	end
	for _, spot in ipairs(digSpots:GetChildren()) do
		if spot:IsA("BasePart") and not spot:FindFirstChildOfClass("ClickDetector") then
			local detector = Instance.new("ClickDetector")
			detector.MaxActivationDistance = 16
			detector.Parent = spot
			detector.MouseClick:Connect(function()
				DigWorm:FireServer(spot.Name)
			end)
		end
	end
end)

-- Warung Empang (modal tab)
local warungButton = UIComponents.CreateButton(gui, "WARUNG", UDim2.fromScale(0.18, 0.09), UDim2.fromScale(0.12, 0.82))
local warung = UIComponents.CreatePanel(gui, UDim2.fromScale(0.92, 0.78), UDim2.fromScale(0.5, 0.52), "WARUNG EMPANG")
warung.Visible = false
warungButton.MouseButton1Click:Connect(function()
	warung.Visible = not warung.Visible
end)
local closeButton = UIComponents.CreateButton(warung, "TUTUP", UDim2.fromScale(0.16, 0.09), UDim2.fromScale(0.9, 0.07))
closeButton.MouseButton1Click:Connect(function()
	warung.Visible = false
end)

local tabPages: { [string]: Frame } = {}
local function makeTab(name: string, index: number): Frame
	local page = Instance.new("Frame")
	page.Name = name
	page.Size = UDim2.fromScale(0.96, 0.72)
	page.Position = UDim2.fromScale(0.5, 0.6)
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.BackgroundTransparency = 1
	page.Parent = warung
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromScale(0.48, 0.16)
	layout.CellPadding = UDim2.fromScale(0.02, 0.03)
	layout.Parent = page
	tabPages[name] = page

	local tabButton = UIComponents.CreateButton(warung, name, UDim2.fromScale(0.3, 0.1), UDim2.fromScale(0.18 + (index - 1) * 0.32, 0.2))
	tabButton.MouseButton1Click:Connect(function()
		for _, other in pairs(tabPages) do
			other.Visible = false
		end
		page.Visible = true
	end)
	return page
end

local gearPage = makeTab("Joran & Senar", 1)
local baitPage = makeTab("Umpan & Essen", 2)
local topupPage = makeTab("Top-Up Perak", 3)
baitPage.Visible = false
topupPage.Visible = false

local function shopItem(page: Frame, label: string, action: string, itemId: string)
	local button = UIComponents.CreateButton(page, label, UDim2.fromScale(0.48, 0.16), UDim2.fromScale(0.5, 0.5))
	button.MouseButton1Click:Connect(function()
		shopCall(action, itemId)
	end)
	return button
end

shopItem(gearPage, "Joran Patis — 5.0 Perak", "buy_rod", "patis")
shopItem(gearPage, "Joran Fiber — 35.0 Perak", "buy_rod", "fiber")
shopItem(gearPage, "Joran Karbon — 120.0 Perak", "buy_rod", "karbon")
shopItem(gearPage, "Joran Keramat — 350.0 Perak", "buy_rod", "keramat")
shopItem(gearPage, "Senar Standar — 2.0 Perak", "buy_line", "standar")
shopItem(gearPage, "Senar PE — 15.0 Perak", "buy_line", "pe")

shopItem(baitPage, "Cacing 5x — 2.0 Perak", "buy_bait", "cacing")
shopItem(baitPage, "Pelet 10x — 2.0 Perak", "buy_bait", "pelet")
shopItem(baitPage, "Essen Oplosan — 5.0 Perak", "buy_essen", "oplosan")
shopItem(baitPage, "Hak Milik Pojokan — 250.0 Perak", "buy_corner_perm", "")

for _, product in ipairs(Config.DevProducts) do
	local perak = product.Coins / 10
	local button = UIComponents.CreateButton(topupPage,
		string.format("Top-Up %.0f Perak (Robux)", perak),
		UDim2.fromScale(0.48, 0.16), UDim2.fromScale(0.5, 0.5))
	button.MouseButton1Click:Connect(function()
		if product.ProductId ~= 0 then
			MarketplaceService:PromptProductPurchase(player, product.ProductId)
		else
			showToast("Top-Up belum dibuka, tunggu ya!")
		end
	end)
end

-- Papan juara
local board = UIComponents.CreatePanel(gui, UDim2.fromScale(0.44, 0.34), UDim2.fromScale(0.76, 0.36), "PAPAN JUARA")
local boardText = Instance.new("TextLabel")
boardText.Name = "BoardText"
boardText.Size = UDim2.fromScale(0.94, 0.78)
boardText.Position = UDim2.fromScale(0.5, 0.58)
boardText.AnchorPoint = Vector2.new(0.5, 0.5)
boardText.BackgroundTransparency = 1
boardText.Font = Enum.Font.GothamBold
boardText.TextScaled = true
boardText.TextColor3 = UIComponents.Theme.Text
boardText.TextYAlignment = Enum.TextYAlignment.Top
boardText.Text = "Belum ada peserta"
boardText.Parent = board

local PHASE_LABEL = {
	WAITING = "MENUNGGU",
	ACTIVE = "LOMBA GALATAMA",
	RESULTS = "PENGUMUMAN",
}

SessionUpdate.OnClientEvent:Connect(function(state, timeLeft, leaderboard)
	local minutes = math.floor(timeLeft / 60)
	local seconds = timeLeft % 60
	sessionTag.Text.Text = string.format("%s %02d:%02d", PHASE_LABEL[state] or state, minutes, seconds)

	local waiting = state == "WAITING"
	registerButton.Visible = waiting
	harianButton.Visible = waiting
	rentButton.Visible = waiting
	board.Visible = state ~= "WAITING" or #(leaderboard or {}) > 0
	if state == "RESULTS" then
		board.Size = UDim2.fromScale(0.8, 0.6)
		board.Position = UDim2.fromScale(0.5, 0.5)
	else
		board.Size = UDim2.fromScale(0.44, 0.34)
		board.Position = UDim2.fromScale(0.76, 0.36)
	end

	if leaderboard and #leaderboard > 0 then
		local induk, prestasi = leaderboard[1], leaderboard[1]
		for _, row in ipairs(leaderboard) do
			if row.TotalWeight > prestasi.TotalWeight then
				prestasi = row
			end
		end
		local lines = {
			string.format("Juara Induk: %s (%.1f kg)", induk.PlayerName, induk.Heaviest),
			string.format("Juara Prestasi: %s (%.1f kg total)", prestasi.PlayerName, prestasi.TotalWeight),
			"",
		}
		for _, row in ipairs(leaderboard) do
			table.insert(lines, string.format("Lapak %d %s — terberat %.1f kg, total %.1f kg (%d ekor)%s",
				row.LapakId, row.PlayerName, row.Heaviest, row.TotalWeight, row.CatchCount,
				row.IkanPita and " [PITA]" or ""))
		end
		boardText.Text = table.concat(lines, "\n")
	else
		boardText.Text = "Belum ada peserta"
	end
end)

HookFish.OnClientEvent:Connect(function(fishWeight, _difficulty, isIkanPita)
	if isIkanPita then
		showToast("IKAN PITA menyambar! Tarik!")
	elseif fishWeight > 8 then
		showToast(string.format("LELE BABON %.1f kg menyambar!", fishWeight))
	elseif fishWeight > 0 then
		showToast(string.format("Strike! Lele %.1f kg", fishWeight))
	else
		showToast("Nyangkut sampah...")
	end
end)
