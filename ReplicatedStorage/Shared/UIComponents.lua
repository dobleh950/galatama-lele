-- UIComponents.lua — GALATAMA: LELE
-- Pabrik UI wajib (ARCHITECTURE.md S1): dilarang Frame/TextButton polosan.
-- Semua ukuran Scale (ramah HP), UICorner + UIStroke tebal, tema empang malam.

local UIComponents = {}

UIComponents.Theme = {
	Panel = Color3.fromRGB(24, 38, 32), -- hijau gelap empang
	PanelLight = Color3.fromRGB(38, 58, 48),
	Wood = Color3.fromRGB(92, 64, 40),
	WoodDark = Color3.fromRGB(58, 40, 26),
	Gold = Color3.fromRGB(232, 184, 75), -- aksen emas lampu gantung
	Text = Color3.fromRGB(245, 240, 225),
	TextMuted = Color3.fromRGB(180, 190, 175),
	Danger = Color3.fromRGB(205, 70, 55),
	Good = Color3.fromRGB(95, 190, 105),
}

local function addCorner(parent: Instance, radius: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	if radius then
		corner.CornerRadius = UDim.new(radius, 0)
	end
	corner.Parent = parent
	return corner
end

local function addStroke(parent: Instance, color: Color3?, thickness: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or UIComponents.Theme.WoodDark
	stroke.Thickness = thickness or 3
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function styleText(label: TextLabel | TextButton, size: number?)
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = UIComponents.Theme.Text
	label.TextScaled = true
	label.BackgroundTransparency = 1
	if size then
		local constraint = Instance.new("UITextSizeConstraint")
		constraint.MaxTextSize = size
		constraint.Parent = label
	end
end

function UIComponents.CreateScreenGui(name: string, parent: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 1
	gui.Parent = parent
	return gui
end

-- Panel tengah layar. size/position dalam Scale (0-1).
function UIComponents.CreatePanel(parent: Instance, size: UDim2, position: UDim2, title: string?): Frame
	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.Size = size
	panel.Position = position
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundColor3 = UIComponents.Theme.Panel
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Parent = parent
	addCorner(panel, 0.04)
	addStroke(panel, UIComponents.Theme.Wood, 4)

	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0.04, 0)
	padding.PaddingBottom = UDim.new(0.04, 0)
	padding.PaddingLeft = UDim.new(0.04, 0)
	padding.PaddingRight = UDim.new(0.04, 0)
	padding.Parent = panel

	if title then
		local label = Instance.new("TextLabel")
		label.Name = "Title"
		label.Size = UDim2.fromScale(1, 0.14)
		label.Text = title
		label.TextColor3 = UIComponents.Theme.Gold
		styleText(label, 28)
		label.Parent = panel
	end

	return panel
end

function UIComponents.CreateButton(parent: Instance, text: string, size: UDim2, position: UDim2): TextButton
	local button = Instance.new("TextButton")
	button.Name = "Button"
	button.Size = size
	button.Position = position
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.BackgroundColor3 = UIComponents.Theme.Wood
	button.BorderSizePixel = 0
	button.AutoButtonColor = true
	button.Text = text
	styleText(button, 24)
	button.Parent = parent
	addCorner(button, 0.18)
	addStroke(button, UIComponents.Theme.Gold, 3)
	return button
end

-- Tag kecil (harga Perak, status lapak, dsb).
function UIComponents.CreateTag(parent: Instance, text: string, position: UDim2): Frame
	local tag = Instance.new("Frame")
	tag.Name = "Tag"
	tag.Size = UDim2.fromScale(0.22, 0.055)
	tag.Position = position
	tag.AnchorPoint = Vector2.new(0.5, 0.5)
	tag.BackgroundColor3 = UIComponents.Theme.PanelLight
	tag.BorderSizePixel = 0
	tag.Parent = parent
	addCorner(tag, 0.35)
	addStroke(tag, UIComponents.Theme.Gold, 2)

	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(1, 1)
	label.Text = text
	styleText(label, 18)
	label.Parent = tag

	return tag
end

-- Bar tegangan tarikan di bawah layar. Return tabel {Frame, SetValue(0-1), SetLabel}.
-- Zona hijau = aman, kuning = hati-hati, merah = senar mau putus.
function UIComponents.CreateTensionBar(parent: Instance)
	local frame = Instance.new("Frame")
	frame.Name = "TensionBar"
	frame.Size = UDim2.fromScale(0.62, 0.055)
	frame.Position = UDim2.fromScale(0.5, 0.9)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundColor3 = UIComponents.Theme.Panel
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = parent
	addCorner(frame, 0.5)
	addStroke(frame, UIComponents.Theme.WoodDark, 3)

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, UIComponents.Theme.Good),
		ColorSequenceKeypoint.new(0.65, Color3.fromRGB(240, 200, 70)),
		ColorSequenceKeypoint.new(1, UIComponents.Theme.Danger),
	})
	gradient.Parent = frame

	local needle = Instance.new("Frame")
	needle.Name = "Needle"
	needle.Size = UDim2.fromScale(0.012, 1.25)
	needle.Position = UDim2.fromScale(0, 0.5)
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	needle.BorderSizePixel = 0
	needle.Parent = frame
	addStroke(needle, UIComponents.Theme.WoodDark, 2)

	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 0.9)
	label.Position = UDim2.fromScale(0.5, -0.75)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Text = "TEKAN / TARIK!"
	styleText(label, 26)
	label.Parent = frame

	local bar = { Frame = frame }

	function bar.SetValue(value: number)
		local clamped = math.clamp(value, 0, 1)
		needle.Position = UDim2.fromScale(clamped, 0.5)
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
