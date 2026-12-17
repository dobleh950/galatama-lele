-- UIComponents.lua — GALATAMA: LELE
-- Pabrik UI wajib (ARCHITECTURE.md S1): dilarang Frame/TextButton polosan.
-- Rombak v2 mengikuti docs/konsep-visual.jpg: panel navy tembus pandang,
-- aksen amber lampu gantung, teks putih bersih, semua ukuran Scale.
-- Prinsip: UI menempel di tepi layar, tengah layar bebas buat kolam.

local UIComponents = {}

UIComponents.Theme = {
	Panel = Color3.fromRGB(16, 26, 36), -- navy gelap konsep
	PanelLight = Color3.fromRGB(28, 42, 54),
	PanelSoft = Color3.fromRGB(22, 34, 44),
	Wood = Color3.fromRGB(120, 84, 48),
	WoodDark = Color3.fromRGB(58, 40, 26),
	Gold = Color3.fromRGB(245, 176, 65), -- amber lampu gantung
	GoldSoft = Color3.fromRGB(255, 205, 110),
	Text = Color3.fromRGB(248, 246, 240),
	TextMuted = Color3.fromRGB(178, 190, 198),
	Danger = Color3.fromRGB(224, 82, 60),
	Good = Color3.fromRGB(96, 199, 110),
	Stroke = Color3.fromRGB(255, 255, 255),
}

local function addCorner(parent: Instance, radius: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(radius or 0.12, 0)
	corner.Parent = parent
	return corner
end

local function addStroke(parent: Instance, color: Color3?, thickness: number?, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or UIComponents.Theme.Stroke
	stroke.Thickness = thickness or 1.5
	stroke.Transparency = transparency or 0.72
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function styleText(label: TextLabel | TextButton, maxSize: number?, align: Enum.TextXAlignment?)
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = UIComponents.Theme.Text
	label.TextScaled = true
	label.BackgroundTransparency = 1
	label.TextXAlignment = align or Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	if maxSize then
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MaxTextSize = maxSize
		constraint.MinTextSize = 9
		constraint.Parent = label
	end
end
UIComponents.StyleText = styleText
UIComponents.AddCorner = addCorner
UIComponents.AddStroke = addStroke

function UIComponents.CreateScreenGui(name: string, parent: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1
	gui.Parent = parent
	return gui
end

-- Kartu/panel dasar gaya konsep: navy tembus pandang, garis putih tipis.
function UIComponents.CreatePanel(parent: Instance, size: UDim2, position: UDim2, title: string?): Frame
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = size
	panel.Position = position
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundColor3 = UIComponents.Theme.Panel
	panel.BackgroundTransparency = 0.18
	panel.BorderSizePixel = 0
	panel.Parent = parent
	addCorner(panel, 0.06)
	addStroke(panel)

	if title then
		local label = Instance.new("TextLabel")
		label.Name = "Title"
		label.Size = UDim2.fromScale(0.92, 0.12)
		label.Position = UDim2.fromScale(0.5, 0.08)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Text = title
		styleText(label, 24)
		label.TextColor3 = UIComponents.Theme.GoldSoft
		label.Parent = panel
	end

	return panel
end

-- Label teks bebas (judul kecil, keterangan) tanpa latar.
function UIComponents.CreateLabel(
	parent: Instance,
	text: string,
	size: UDim2,
	position: UDim2,
	maxSize: number?,
	color: Color3?,
	align: Enum.TextXAlignment?
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = size
	label.Position = position
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Text = text
	styleText(label, maxSize or 18, align)
	if color then
		label.TextColor3 = color
	end
	label.Parent = parent
	return label
end

-- Tombol. variant: "primary" (amber, teks gelap) | "ghost" (navy) | "danger".
function UIComponents.CreateButton(
	parent: Instance,
	text: string,
	size: UDim2,
	position: UDim2,
	variant: string?
): TextButton
	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Size = size
	button.Position = position
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Text = text
	styleText(button, 20)
	button.Parent = parent
	addCorner(button, 0.16)

	if variant == "primary" then
		button.BackgroundColor3 = UIComponents.Theme.Gold
		button.BackgroundTransparency = 0.05
		button.TextColor3 = Color3.fromRGB(38, 26, 8)
		addStroke(button, UIComponents.Theme.GoldSoft, 1.5, 0.35)
	elseif variant == "danger" then
		button.BackgroundColor3 = UIComponents.Theme.Danger
		button.BackgroundTransparency = 0.08
		addStroke(button, UIComponents.Theme.Danger, 1.5, 0.3)
	else
		button.BackgroundColor3 = UIComponents.Theme.PanelLight
		button.BackgroundTransparency = 0.15
		addStroke(button)
	end
	return button
end

-- Tag/pill kecil (toast, status).
function UIComponents.CreateTag(parent: Instance, text: string, position: UDim2): Frame
	local tag = Instance.new("Frame")
	tag.Name = "Tag"
	tag.Size = UDim2.fromScale(0.22, 0.05)
	tag.Position = position
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.BackgroundColor3 = UIComponents.Theme.Panel
	tag.BackgroundTransparency = 0.12
	tag.BorderSizePixel = 0
	tag.Parent = parent
	addCorner(tag, 0.5)
	addStroke(tag)

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(0.94, 0.86)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Text = text
	styleText(label, 17)
	label.Parent = tag

	return tag
end

-- Bar tegangan tarikan di bawah tengah layar, gaya konsep:
-- label perintah di atas, bar gradasi hijau->kuning->merah, persen di bawah.
-- Return {Frame, SetValue(0-1), SetLabel, SetVisible}.
function UIComponents.CreateTensionBar(parent: Instance)
	local frame = Instance.new("Frame")
	frame.Name = "TensionBar"
	frame.Size = UDim2.fromScale(0.44, 0.038)
	frame.Position = UDim2.fromScale(0.5, 0.905)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = UIComponents.Theme.Panel
	frame.BackgroundTransparency = 0.1
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = parent
	addCorner(frame, 0.5)
	addStroke(frame, UIComponents.Theme.Stroke, 2, 0.45)

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	fill.BorderSizePixel = 0
	fill.Parent = frame
	addCorner(fill, 0.5)

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(224, 82, 60)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(245, 176, 65)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(150, 210, 90)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(96, 199, 110)),
	})
	gradient.Parent = fill

	local needle = Instance.new("Frame")
	needle.Name = "Needle"
	needle.Size = UDim2.fromScale(0.008, 1.45)
	needle.Position = UDim2.fromScale(0, 0.5)
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	needle.BorderSizePixel = 0
	needle.ZIndex = 3
	needle.Parent = frame
	addStroke(needle, UIComponents.Theme.Panel, 1.5, 0.1)

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1.15, 1.15)
	label.Position = UDim2.fromScale(0.5, -3.8) -- di atas tombol TARIK!, bukan tertutup
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Text = "TEKAN [E] / TARIK!"
	styleText(label, 26)
	label.Parent = frame

	local percent = Instance.new("TextLabel")
	percent.Name = "Percent"
	percent.Size = UDim2.fromScale(1, 0.95)
	percent.Position = UDim2.fromScale(0.5, 1.45)
	percent.AnchorPoint = Vector2.new(0.5, 0.5)
	percent.Text = "TEGANGAN: 0%"
	styleText(percent, 17)
	percent.Parent = frame

	local bar = { Frame = frame }

	function bar.SetValue(value: number)
		local clamped = math.clamp(value, 0, 1)
		needle.Position = UDim2.fromScale(clamped, 0.5)
		local pct = math.floor(clamped * 100 + 0.5)
		percent.Text = string.format("TEGANGAN: %d%%%s", pct, clamped >= 0.8 and " (BERAT!)" or "")
		percent.TextColor3 = clamped >= 0.8 and UIComponents.Theme.Danger or UIComponents.Theme.Text
	end

	function bar.SetLabel(text: string)
		label.Text = text
	end

	function bar.SetVisible(visible: boolean)
		frame.Visible = visible
	end

	return bar
end

return UIComponents
