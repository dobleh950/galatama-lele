-- UIController.client.lua — GALATAMA: LELE
-- Rombak v2 mengikuti docs/konsep-visual.jpg:
--   atas tengah  = pill sesi (fase + timer)
--   kiri bawah   = kartu status ringkas (Perak, umpan, essen, joran)
--   kanan        = tombol aksi sesi + WARUNG
--   tengah layar bebas buat kolam; papan juara hanya saat RESULTS.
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
local ReelResult = Remotes:WaitForChild("ReelResult", 10)
local RedeemCode = Remotes:WaitForChild("RedeemCode", 10)

local gui = UIComponents.CreateScreenGui("MainGui", player:WaitForChild("PlayerGui", 10))
local Theme = UIComponents.Theme

-- Toast notifikasi, kecil di bawah pill sesi
local toast = UIComponents.CreateTag(gui, "", UDim2.fromScale(0.5, 0.155))
toast.Size = UDim2.fromScale(0.34, 0.042)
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

-- Pill sesi atas tengah: kiri fase, kanan timer (gaya konsep "Ronde 02 | 03:45")
local sessionPill = UIComponents.CreatePanel(gui, UDim2.fromScale(0.30, 0.082), UDim2.fromScale(0.5, 0.062))
local phaseSmall = UIComponents.CreateLabel(sessionPill, "Sesi Lomba:", UDim2.fromScale(0.44, 0.34),
	UDim2.fromScale(0.26, 0.28), 15, Theme.TextMuted)
local phaseLabel = UIComponents.CreateLabel(sessionPill, "MENUNGGU", UDim2.fromScale(0.46, 0.52),
	UDim2.fromScale(0.26, 0.70), 24, Theme.Text)
local divider = Instance.new("Frame")
divider.Name = "Divider"
divider.Size = UDim2.fromScale(0.004, 0.68)
divider.Position = UDim2.fromScale(0.52, 0.5)
divider.AnchorPoint = Vector2.new(0.5, 0.5)
divider.BackgroundColor3 = Theme.Stroke
divider.BackgroundTransparency = 0.7
divider.BorderSizePixel = 0
divider.Parent = sessionPill
local timerLabel = UIComponents.CreateLabel(sessionPill, "05:00", UDim2.fromScale(0.40, 0.58),
	UDim2.fromScale(0.75, 0.40), 30, Theme.Text)
local timerSmall = UIComponents.CreateLabel(sessionPill, "Sisa Waktu", UDim2.fromScale(0.40, 0.30),
	UDim2.fromScale(0.75, 0.80), 14, Theme.TextMuted)
phaseSmall.Font = Enum.Font.Gotham
timerSmall.Font = Enum.Font.Gotham

-- Kartu status kiri bawah (gaya konsep: KOIN / UMPAN / LAPAK / TIKET)
local statusCard = UIComponents.CreatePanel(gui, UDim2.fromScale(0.205, 0.175), UDim2.fromScale(0.117, 0.895))
local function statusRow(rowIndex: number, caption: string): TextLabel
	local y = 0.14 + (rowIndex - 1) * 0.24
	local cap = UIComponents.CreateLabel(statusCard, caption, UDim2.fromScale(0.34, 0.20),
		UDim2.fromScale(0.20, y), 14, Theme.TextMuted, Enum.TextXAlignment.Left)
	cap.Font = Enum.Font.Gotham
	local value = UIComponents.CreateLabel(statusCard, "-", UDim2.fromScale(0.58, 0.20),
		UDim2.fromScale(0.68, y), 16, Theme.Text, Enum.TextXAlignment.Left)
	return value
end
local perakValue = statusRow(1, "PERAK:")
perakValue.TextColor3 = Theme.GoldSoft
local baitValue = statusRow(2, "UMPAN:")
local essenValue = statusRow(3, "ESSEN:")
local rodValue = statusRow(4, "JORAN:")

-- Tombol ganti umpan/essen menempel di barisnya (area sentuh baris penuh)
local function rowButton(rowIndex: number): TextButton
	local y = 0.14 + (rowIndex - 1) * 0.24
	local button = UIComponents.CreateButton(statusCard, "", UDim2.fromScale(0.96, 0.22),
		UDim2.fromScale(0.5, y))
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	for _, child in ipairs(button:GetChildren()) do
		if child:IsA("UIStroke") or child:IsA("UICorner") then
			child:Destroy()
		end
	end
	return button
end
local baitButton = rowButton(2)
local essenButton = rowButton(3)
local rodButton = rowButton(4)

-- Di luar refreshHud: kalau di dalam, tiap refresh nambah koneksi baru
-- dan toast-nya tampil berkali-kali.
player:GetAttributeChangedSignal("CornerFullNotice"):Connect(function()
	if player:GetAttribute("CornerFullNotice") then
		showToast("Slot pojokan penuh di sesi ini — kamu dapat lapak reguler")
	end
end)

local function refreshHud()
	local coins = player:GetAttribute("Coins") or 0
	perakValue.Text = string.format("%.1f", coins / 10)
	local rod = player:GetAttribute("EquippedRod") or "none"
	local left = player:GetAttribute("FreeRodSessionsLeft") or 0
	local rodNames = { none = "OFF", pinjaman = "Pinjaman", fiber = "Fiber", karbon = "Karbon", keramat = "Keramat" }
	rodValue.Text = (rod == "patis" and string.format("Patis · %d sesi", left) or (rodNames[rod] or rod)) .. " ›"
	local bait = player:GetAttribute("SelectedBait") or "cacing"
	local stock = bait == "cacing" and (player:GetAttribute("BaitCacing") or 0)
		or (player:GetAttribute("BaitPelet") or 0)
	baitValue.Text = string.format("%s (%d) ›", bait == "cacing" and "Cacing" or "Pelet", stock)
	essenValue.Text = string.format("%s (%d) ›",
		player:GetAttribute("SelectedEssen") and "ON" or "OFF",
		player:GetAttribute("EssenOplosan") or 0)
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
rodButton.MouseButton1Click:Connect(function()
	local owned = {}
	for id in string.gmatch(player:GetAttribute("OwnedRods") or "", "[^,]+") do
		table.insert(owned, id)
	end
	-- pinjaman ikut siklus: tanpa ini, OFF saat tidak punya joran/patis habis
	-- jadi jalan buntu (warung tidak menjual joran pinjaman).
	local options = { "none", "pinjaman" }
	if (player:GetAttribute("FreeRodSessionsLeft") or 0) > 0 then
		table.insert(options, "patis")
	end
	for _, id in ipairs({ "fiber", "karbon", "keramat" }) do
		if table.find(owned, id) then
			table.insert(options, id)
		end
	end
	local current = player:GetAttribute("EquippedRod") or "none"
	local idx = table.find(options, current) or 1
	local nextRod = options[idx % #options + 1]
	local ok, msg = ShopAction:InvokeServer("equip_rod", nextRod)
	showToast(msg)
end)
for _, attribute in ipairs({ "Coins", "EquippedRod", "FreeRodSessionsLeft", "BaitCacing", "BaitPelet", "EssenOplosan" }) do
	player:GetAttributeChangedSignal(attribute):Connect(refreshHud)
end
refreshHud()

-- Tombol aksi sesi di kanan, hanya fase WAITING
local registerButton = UIComponents.CreateButton(gui, "Daftar Galatama\n1.0 Perak · Tiket hangus jika keluar",
	UDim2.fromScale(0.145, 0.068), UDim2.fromScale(0.915, 0.20), "primary")
local harianButton = UIComponents.CreateButton(gui, "Mancing Harian\n0.5 Perak",
	UDim2.fromScale(0.145, 0.068), UDim2.fromScale(0.915, 0.285))
local rentButton = UIComponents.CreateButton(gui, "Sewa Pojokan\n15.0 Perak",
	UDim2.fromScale(0.145, 0.068), UDim2.fromScale(0.915, 0.37))
local digButton = UIComponents.CreateButton(gui, "Nyangkul Cacing",
	UDim2.fromScale(0.17, 0.058), UDim2.fromScale(0.5, 0.80), "primary")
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
				if spot:IsA("BasePart") and (spot.Position - root.Position).Magnitude <= Config.Digging.Range then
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
			detector.MaxActivationDistance = Config.Digging.Range
			detector.Parent = spot
			detector.MouseClick:Connect(function()
				DigWorm:FireServer(spot.Name)
			end)
		end
	end
end)

-- Warung Empang (modal tab), lebih ramping dari v1
local warungButton = UIComponents.CreateButton(gui, "WARUNG", UDim2.fromScale(0.11, 0.055), UDim2.fromScale(0.93, 0.06))
local warung = UIComponents.CreatePanel(gui, UDim2.fromScale(0.56, 0.64), UDim2.fromScale(0.5, 0.5), "WARUNG EMPANG")
warung.Visible = false
warungButton.MouseButton1Click:Connect(function()
	warung.Visible = not warung.Visible
end)
local closeButton = UIComponents.CreateButton(warung, "✕", UDim2.fromScale(0.07, 0.09),
	UDim2.fromScale(0.945, 0.075), "danger")
closeButton.MouseButton1Click:Connect(function()
	warung.Visible = false
end)

-- Tombol kecil KODE: kotak input + Klaim (validasi & klaim 1x di server)
local codeButton = UIComponents.CreateButton(gui, "KODE",
	UDim2.fromScale(0.11, 0.062), UDim2.fromScale(0.025, 0.72), "primary") -- kiri bawah, jauh dari TopBar
local redeemBox = UIComponents.CreatePanel(gui, UDim2.fromScale(0.34, 0.24), UDim2.fromScale(0.5, 0.17), "REDEEM KODE")
redeemBox.Visible = false
local codeBox = Instance.new("TextBox")
codeBox.Size = UDim2.fromScale(0.82, 0.24)
codeBox.Position = UDim2.fromScale(0.09, 0.24)
codeBox.BackgroundColor3 = Theme.PanelLight
codeBox.TextColor3 = Theme.Text
codeBox.PlaceholderText = "Masukkan kode"
codeBox.ClearTextOnFocus = false
codeBox.Font = Enum.Font.Gotham
codeBox.TextSize = 18
codeBox.Parent = redeemBox
local claimButton = UIComponents.CreateButton(redeemBox, "Klaim",
	UDim2.fromScale(0.44, 0.28), UDim2.fromScale(0.28, 0.62), "primary")
claimButton.MouseButton1Click:Connect(function()
	local code = codeBox.Text
	if code == "" then
		showToast("Masukkan kode dulu")
		return
	end
	local ok, message = RedeemCode:InvokeServer(code)
	showToast(message or (ok and "Berhasil" or "Gagal"))
	if ok then
		codeBox.Text = ""
	end
end)
local codeClose = UIComponents.CreateButton(redeemBox, "✕",
	UDim2.fromScale(0.09, 0.16), UDim2.fromScale(0.91, 0.08), "danger")
codeClose.MouseButton1Click:Connect(function()
	redeemBox.Visible = false
end)
codeButton.MouseButton1Click:Connect(function()
	redeemBox.Visible = not redeemBox.Visible
end)

local tabPages: { [string]: Frame } = {}
local tabButtons: { [string]: TextButton } = {}
local function makeTab(name: string, index: number): Frame
	local page = Instance.new("Frame")
	page.Name = name
	page.Size = UDim2.fromScale(0.92, 0.72)
	page.Position = UDim2.fromScale(0.5, 0.60)
	page.AnchorPoint = Vector2.new(0.5, 0.5)
	page.BackgroundTransparency = 1
	page.Parent = warung
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromScale(0.485, 0.30)
	layout.CellPadding = UDim2.fromScale(0.03, 0.045)
	layout.Parent = page
	tabPages[name] = page

	local tabButton = UIComponents.CreateButton(warung, name, UDim2.fromScale(0.29, 0.085),
		UDim2.fromScale(0.185 + (index - 1) * 0.315, 0.185))
	tabButtons[name] = tabButton
	tabButton.MouseButton1Click:Connect(function()
		for otherName, other in pairs(tabPages) do
			other.Visible = otherName == name
			tabButtons[otherName].BackgroundColor3 = otherName == name and Theme.Gold or Theme.PanelLight
			tabButtons[otherName].TextColor3 = otherName == name and Color3.fromRGB(38, 26, 8) or Theme.Text
		end
	end)
	return page
end

local gearPage = makeTab("Joran & Senar", 1)
local baitPage = makeTab("Umpan & Essen", 2)
local topupPage = makeTab("Top-Up Perak", 3)
baitPage.Visible = false
topupPage.Visible = false
tabButtons["Joran & Senar"].BackgroundColor3 = Theme.Gold
tabButtons["Joran & Senar"].TextColor3 = Color3.fromRGB(38, 26, 8)

local function shopItem(page: Frame, name: string, price: string, action: string, itemId: string)
	local button = UIComponents.CreateButton(page, name .. "\n" .. price,
		UDim2.fromScale(0.485, 0.30), UDim2.fromScale(0.5, 0.5))
	button.MouseButton1Click:Connect(function()
		shopCall(action, itemId)
	end)
	return button
end

shopItem(gearPage, "Joran Patis", "5.0 Perak", "buy_rod", "patis")
shopItem(gearPage, "Joran Fiber", "35.0 Perak", "buy_rod", "fiber")
shopItem(gearPage, "Joran Karbon", "120.0 Perak", "buy_rod", "karbon")
shopItem(gearPage, "Joran Keramat", "350.0 Perak", "buy_rod", "keramat")
shopItem(gearPage, "Senar Standar", "2.0 Perak", "buy_line", "standar")
shopItem(gearPage, "Senar PE", "15.0 Perak", "buy_line", "pe")

shopItem(baitPage, "Cacing 5x", Config.FormatPerak(Config.Baits.cacing.Price), "buy_bait", "cacing_5")
shopItem(baitPage, "Pelet 10x", Config.FormatPerak(Config.Baits.pelet.Price), "buy_bait", "pelet_10")
shopItem(baitPage, "Essen Oplosan", Config.FormatPerak(Config.Essens.oplosan.Price), "buy_essen", "oplosan")
shopItem(baitPage, "Kopi Hitam", Config.FormatPerak(Config.Essens.kopi.Price), "buy_essen", "kopi")
local kasbonButton = shopItem(baitPage, "Kasbon Hutang 0/20 · Kredit 0", "Pinjam 5 Perak", "kasbon_withdraw", "")
local repayButton = shopItem(baitPage, "Lunasi Kasbon", "pakai Perak biasa", "kasbon_repay", "")
local lakbanButton = shopItem(gearPage, "Lakban Patis", "1.0 Perak (+5 sesi)", "repair_patis", "")
for _, button in ipairs({ kasbonButton, repayButton, lakbanButton }) do
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = 9
	constraint.MaxTextSize = 14
	constraint.Parent = button
end
local function refreshKasbon()
	local debt = (player:GetAttribute("KasbonDebt") or 0) / 10
	local credit = (player:GetAttribute("KasbonCredit") or 0) / 10
	kasbonButton.Text = string.format("Kasbon Hutang %.1f/20 · Kredit %.1f\nPinjam 5 Perak", debt, credit)
	lakbanButton.Visible = (player:GetAttribute("FreeRodSessionsLeft") or 0) <= 0
end
for _, attribute in ipairs({ "KasbonDebt", "KasbonCredit", "FreeRodSessionsLeft" }) do
	player:GetAttributeChangedSignal(attribute):Connect(refreshKasbon)
end
refreshKasbon()

shopItem(baitPage, "Hak Milik Pojokan — prioritas undian pojokan (4 kursi/server)", "250.0 Perak", "buy_corner_perm", "")

for _, product in ipairs(Config.DevProducts) do
	local perak = product.Coins / 10
	local button = UIComponents.CreateButton(topupPage,
		string.format("Top-Up %.0f Perak\nRobux", perak),
		UDim2.fromScale(0.485, 0.30), UDim2.fromScale(0.5, 0.5), "primary")
	button.MouseButton1Click:Connect(function()
		if product.ProductId ~= 0 then
			MarketplaceService:PromptProductPurchase(player, product.ProductId)
		else
			showToast("Top-Up belum dibuka, tunggu ya!")
		end
	end)
end

-- Papan juara: hanya muncul saat RESULTS, di tengah, teks rata kiri
local board = UIComponents.CreatePanel(gui, UDim2.fromScale(0.46, 0.50), UDim2.fromScale(0.5, 0.48), "PAPAN JUARA")
board.Visible = false
local boardText = Instance.new("TextLabel")
boardText.Name = "BoardText"
boardText.Size = UDim2.fromScale(0.90, 0.80)
boardText.Position = UDim2.fromScale(0.5, 0.57)
boardText.AnchorPoint = Vector2.new(0.5, 0.5)
boardText.BackgroundTransparency = 1
boardText.Font = Enum.Font.Gotham
boardText.TextScaled = true
boardText.TextColor3 = Theme.Text
boardText.TextXAlignment = Enum.TextXAlignment.Left
boardText.TextYAlignment = Enum.TextYAlignment.Top
boardText.Text = "Belum ada peserta"
boardText.Parent = board
local boardConstraint = Instance.new("UITextSizeConstraint")
boardConstraint.MaxTextSize = 18
boardConstraint.MinTextSize = 10
boardConstraint.Parent = boardText

local PHASE_LABEL = {
	WAITING = "MENUNGGU",
	ACTIVE = "LOMBA",
	RESULTS = "PENGUMUMAN",
}

SessionUpdate.OnClientEvent:Connect(function(state, timeLeft, leaderboard)
	local minutes = math.floor(timeLeft / 60)
	local seconds = timeLeft % 60
	phaseLabel.Text = PHASE_LABEL[state] or state
	timerLabel.Text = string.format("%02d:%02d", minutes, seconds)
	timerLabel.TextColor3 = (state == "ACTIVE" and timeLeft <= 30) and Theme.Danger or Theme.Text

	local waiting = state == "WAITING"
	registerButton.Visible = waiting
	harianButton.Visible = waiting
	rentButton.Visible = waiting
	board.Visible = state == "RESULTS"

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

ReelResult.OnClientEvent:Connect(function(payload)
	if type(payload) == "table" and payload.kind == "catch" and type(payload.message) == "string" then
		showToast(payload.message)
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

-- ===== Fitur sosial lapak: kasih/minta cacing & pinjam joran =====
-- Tanpa tombol permanen: semua elemen default Visible=false.
local ProximityPromptService = game:GetService("ProximityPromptService")
local SocialAction = Remotes:WaitForChild("SocialAction", 10)
local SocialNotify = Remotes:WaitForChild("SocialNotify", 10)

local function clampSocialText(instance: Instance)
	for _, descendant in ipairs(instance:GetDescendants()) do
		if descendant:IsA("TextLabel") or descendant:IsA("TextButton") then
			local constraint = descendant:FindFirstChildOfClass("UITextSizeConstraint")
			if not constraint then
				constraint = Instance.new("UITextSizeConstraint")
				constraint.Parent = descendant
			end
			constraint.MinTextSize = 9
			constraint.MaxTextSize = 14
		end
	end
end

-- Menu aksi cepat tengah bawah
local socialMenu = UIComponents.CreatePanel(gui, UDim2.fromScale(0.34, 0.16), UDim2.fromScale(0.5, 0.78))
socialMenu.Visible = false
local socialTarget: Player? = nil
local socialTitle = UIComponents.CreateLabel(socialMenu, "Lapak", UDim2.fromScale(0.8, 0.2),
	UDim2.fromScale(0.45, 0.14), 14, Theme.GoldSoft)
local giveButton = UIComponents.CreateButton(socialMenu, "Kasih 2 Cacing",
	UDim2.fromScale(0.31, 0.34), UDim2.fromScale(0.175, 0.62))
local askButton = UIComponents.CreateButton(socialMenu, "Minta 2 Cacing",
	UDim2.fromScale(0.31, 0.34), UDim2.fromScale(0.5, 0.62))
local rodButton = UIComponents.CreateButton(socialMenu, "Pinjam Joran",
	UDim2.fromScale(0.31, 0.34), UDim2.fromScale(0.825, 0.62), "primary")
local socialClose = UIComponents.CreateButton(socialMenu, "X",
	UDim2.fromScale(0.09, 0.24), UDim2.fromScale(0.945, 0.16), "danger")

local function closeSocialMenu()
	socialMenu.Visible = false
	socialTarget = nil
end
socialClose.MouseButton1Click:Connect(closeSocialMenu)
giveButton.MouseButton1Click:Connect(function()
	if socialTarget then
		SocialAction:FireServer("GiveWorm", socialTarget.UserId, Config.Social.WormTransferDefaultAmount)
	end
	closeSocialMenu()
end)
askButton.MouseButton1Click:Connect(function()
	if socialTarget then
		SocialAction:FireServer("AskWorm", socialTarget.UserId, Config.Social.WormTransferDefaultAmount)
	end
	closeSocialMenu()
end)
rodButton.MouseButton1Click:Connect(function()
	if socialTarget then
		SocialAction:FireServer("RequestRod", socialTarget.UserId)
	end
	closeSocialMenu()
end)

-- Popup konfirmasi tengah-atas bawah HUD
local socialPopup = UIComponents.CreatePanel(gui, UDim2.fromScale(0.38, 0.11), UDim2.fromScale(0.5, 0.20))
socialPopup.Visible = false
local popupText = UIComponents.CreateLabel(socialPopup, "", UDim2.fromScale(0.94, 0.42),
	UDim2.fromScale(0.5, 0.28), 14, Theme.Text)
local acceptButton = UIComponents.CreateButton(socialPopup, "Terima",
	UDim2.fromScale(0.42, 0.38), UDim2.fromScale(0.26, 0.74), "primary")
local declineButton = UIComponents.CreateButton(socialPopup, "Tolak",
	UDim2.fromScale(0.42, 0.38), UDim2.fromScale(0.74, 0.74), "danger")
local popupRequestId: number? = nil
local popupToken = 0

acceptButton.MouseButton1Click:Connect(function()
	if popupRequestId then
		SocialAction:FireServer("Accept", popupRequestId)
	end
	socialPopup.Visible = false
	popupRequestId = nil
end)
declineButton.MouseButton1Click:Connect(function()
	if popupRequestId then
		SocialAction:FireServer("Decline", popupRequestId)
	end
	socialPopup.Visible = false
	popupRequestId = nil
end)

-- Badge pinjaman aktif (hanya tampil saat meminjam/meminjamkan)
local loanBadge = UIComponents.CreatePanel(gui, UDim2.fromScale(0.30, 0.055), UDim2.fromScale(0.5, 0.13))
loanBadge.Visible = false
local badgeText = UIComponents.CreateLabel(loanBadge, "", UDim2.fromScale(0.68, 0.8),
	UDim2.fromScale(0.36, 0.5), 14, Theme.Text)
local badgeButton = UIComponents.CreateButton(loanBadge, "Balikin",
	UDim2.fromScale(0.28, 0.72), UDim2.fromScale(0.85, 0.5), "primary")
local badgeMode: string? = nil
local badgeOtherName = ""
local badgeRodName = ""
local badgeExpiresAt = 0

badgeButton.MouseButton1Click:Connect(function()
	if badgeMode == "borrowed" then
		SocialAction:FireServer("ReturnRod")
	elseif badgeMode == "lent" then
		SocialAction:FireServer("RecallRod")
	end
end)

task.spawn(function()
	while true do
		task.wait(1)
		if badgeMode then
			local left = math.max(0, badgeExpiresAt - os.time())
			local clock = string.format("%02d:%02d", math.floor(left / 60), left % 60)
			if badgeMode == "borrowed" then
				badgeText.Text = string.format("Pinjam %s: %s", badgeRodName, clock)
				badgeButton.Text = "Balikin"
			else
				badgeText.Text = string.format("Dipinjam %s: %s", badgeOtherName, clock)
				badgeButton.Text = "Tarik"
			end
			loanBadge.Visible = left > 0
		else
			loanBadge.Visible = false
		end
	end
end)

-- Toast sosial 1 baris, 3 detik (terpisah dari toast utama)
local socialToast = UIComponents.CreateTag(gui, "", UDim2.fromScale(0.5, 0.27))
socialToast.Size = UDim2.fromScale(0.36, 0.04)
socialToast.Visible = false
local socialToastLabel = socialToast:WaitForChild("Text", 5)
local socialToastToken = 0
local function showSocialToast(message: string)
	socialToastToken += 1
	local token = socialToastToken
	socialToastLabel.Text = message
	socialToast.Visible = true
	task.delay(3, function()
		if socialToastToken == token then
			socialToast.Visible = false
		end
	end)
end

clampSocialText(socialMenu)
clampSocialText(socialPopup)
clampSocialText(loanBadge)
clampSocialText(socialToast)

SocialNotify.OnClientEvent:Connect(function(payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.kind == "popup" then
		popupRequestId = payload.requestId
		popupText.Text = payload.text or "Permintaan masuk"
		socialPopup.Visible = true
		popupToken += 1
		local token = popupToken
		task.delay(payload.timeoutSec or Config.Social.RequestTimeoutSec, function()
			if popupToken == token then
				socialPopup.Visible = false
				popupRequestId = nil
			end
		end)
	elseif payload.kind == "badge" then
		if payload.mode == "borrowed" or payload.mode == "lent" then
			badgeMode = payload.mode
			badgeOtherName = payload.otherName or "?"
			badgeRodName = payload.rodName or "Joran"
			badgeExpiresAt = payload.expiresAt or 0
			loanBadge.Visible = true
		else
			badgeMode = nil
			loanBadge.Visible = false
		end
	elseif payload.kind == "toast" then
		showSocialToast(payload.message or "")
	end
end)

-- Prompt pemain lain -> menu aksi; prompt sendiri disembunyikan.
local function hideOwnPrompt(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	local prompt = root and root:WaitForChild("SocialPrompt", 10)
	if prompt and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = false
	end
end
player.CharacterAdded:Connect(hideOwnPrompt)
if player.Character then
	task.spawn(hideOwnPrompt, player.Character)
end

ProximityPromptService.PromptTriggered:Connect(function(prompt, triggerPlayer)
	if triggerPlayer ~= player then
		return
	end
	if prompt.Name == "BukaWarung" then
		warung.Visible = true
		return
	end
	-- Prompt "Nyangkul Cacing" di DigSpots: sambungkan ke DiggingSystem.
	local spot = prompt.Parent
	if spot and spot:IsA("BasePart") and spot.Parent and spot.Parent.Name == "DigSpots" then
		DigWorm:FireServer(spot.Name)
		return
	end
	if prompt.Name ~= "SocialPrompt" then
		return
	end
	local character = prompt.Parent and prompt.Parent.Parent
	local target = character and Players:GetPlayerFromCharacter(character)
	if not target or target == player then
		return
	end
	socialTarget = target
	socialTitle.Text = "Lapak " .. target.Name
	socialMenu.Visible = true
end)