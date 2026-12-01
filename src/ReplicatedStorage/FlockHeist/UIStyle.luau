--!nonstrict
-- UIStyle: the Flock Heist look, from docs/01 Design/UI Design Spec.md section 2. Every HUD piece is
-- built from these tokens and builders: frames from code, plus the icons in UIStyle.Icons.
--
--   Button  lipped: a face over a darker lip, 3 px charcoal outline, 12 px corners. Only things you
--           can press get the lip.
--   Chip    flat charcoal at 74% opacity, 12 px corners, no outline, no lip: information only.
--   Panel   cream, 3 px outline, 16 px corners.
--   Toast   flat, 2 px outline: cream hint, green reward, red danger.
--
-- Sizes are phone points. UIStyle.attachScale grows a whole ScreenGui on bigger screens, so PC uses
-- the same layout scaled up.

local Workspace = game:GetService("Workspace")

local ConfigIcons = require(script.Parent:WaitForChild("Config")).Icons

local UIStyle = {}

local hex = Color3.fromHex

UIStyle.Colors = {
	Charcoal = hex("1E1E24"), -- outlines, text, HUD plates
	Cream = hex("FFF4E0"), -- panels, secondary buttons, hint toasts
	Yellow = hex("F5B323"), -- primary buttons, "you", progress
	Amber = hex("D98312"), -- lip under yellow
	Red = hex("D03A2F"), -- danger only
	RedLip = hex("96231B"),
	Green = hex("4FAE8E"), -- income, success, protected
	GreenLip = hex("316874"),
	Blue = hex("6FB3FF"), -- stamina
	Grey = hex("B9B4A8"), -- disabled, cooling down
	GreyLip = hex("8F8A7F"),
	CreamLip = hex("D9C7A5"), -- not in the spec: a darker cream so cream buttons get a lip too
	RewardToast = hex("DDF1E7"), -- the mockups' pale green reward toast
	White = Color3.new(1, 1, 1),
}

-- Face, lip and text colour for each button colour.
local BUTTON = {
	Yellow = { Face = UIStyle.Colors.Yellow, Lip = UIStyle.Colors.Amber, Text = UIStyle.Colors.Charcoal },
	Cream = { Face = UIStyle.Colors.Cream, Lip = UIStyle.Colors.CreamLip, Text = UIStyle.Colors.Charcoal },
	Red = { Face = UIStyle.Colors.Red, Lip = UIStyle.Colors.RedLip, Text = UIStyle.Colors.White },
	Green = { Face = UIStyle.Colors.Green, Lip = UIStyle.Colors.GreenLip, Text = UIStyle.Colors.White },
	Grey = { Face = UIStyle.Colors.Grey, Lip = UIStyle.Colors.GreyLip, Text = UIStyle.Colors.Charcoal },
}

local TOAST = {
	Hint = { Fill = UIStyle.Colors.Cream, Text = UIStyle.Colors.Charcoal },
	Reward = { Fill = UIStyle.Colors.RewardToast, Text = UIStyle.Colors.Charcoal },
	Danger = { Fill = UIStyle.Colors.Red, Text = UIStyle.Colors.White },
}

UIStyle.Font = Enum.Font.FredokaOne

-- Icons from the packs in art/ (Pavel chose to use all four on 1 December 2026; only v3.1 Basic has a
-- licence file, see the session log). Uploaded to Pavel's account unless marked "UI Pack", whose images
-- already had ids inside "Ui Pack Version 6 By Zxgly.rbxm".
local function asset(id: number): string
	return "rbxassetid://" .. id
end
-- An image from Config.Icons (where the HUD icons live), or the fallback while that entry is a glyph.
local function configImage(name: string, fallback: string): string
	local value = ConfigIcons[name]
	return if value and string.sub(value, 1, 6) ~= "glyph:" then value else fallback
end
UIStyle.Icons = {
	Crown = configImage("Crown", asset(109230427508564)), -- v3.1 Basic, Item/Crown
	Trophy = asset(72077829398731), -- v3.1 Basic, Item/Trophy (golden)
	MedalGold = asset(131579458394548), -- v3.1 Basic, Item/Medal
	MedalSilver = asset(108804755346000),
	MedalBronze = asset(84490346401294),
	Star = asset(136540690756502), -- v3.1 Basic, Main/Star (golden): rare spawns
	Target = asset(131392812071886), -- v3.1 Basic, Item/Target: a tracked thief
	House = configImage("Nest", asset(101654747123463)), -- v3.1 Basic, Main/House (green): your nest
	Shield = configImage("Shield", asset(97055262032908)), -- v3.1 Basic, Item/Shield: protected
	Warning = configImage("Warning", asset(86494625555650)), -- v3.1 Basic, UI/Warning: danger
	Close = asset(80694655498682), -- v3.1 Basic, UI/Close Button
	Speed = asset(71802769894897), -- v3.1 Basic, Main/Lighting
	Grip = asset(98620051384185), -- v3.1 Basic, Item/Magnet
	Stamina = asset(115152587350421), -- v3.1 Basic, Item/Potion (blue)
	Pin = asset(123534997484079), -- v3.1 Basic, Item/Location Pin: food to steal
	Upgrade = configImage("Upgrades", asset(75947395652701)), -- Zxgly Icons v3, General/Upgrades
	Flock = asset(131216694553755), -- Zxgly Icons v3, General/Friends
	Lock = configImage("Lock", asset(112484290706454)), -- UI Pack
	Coin = configImage("Crumb", asset(124704156595059)), -- UI Pack: Crumbs
	Check = asset(79375303783769), -- UI Pack
	Clock = asset(107794977982643), -- UI Pack: stopwatch
	Bird = asset(88814515540431), -- UI Pack: the little white bird, for pigeons and Lift
}

-- Food icons by Config.Loot name: the images among Config.Icons.Foods (the rest are glyph placeholders).
UIStyle.FoodIcons = {}
for name, value in ConfigIcons.Foods do
	if not string.find(value, "^glyph:") then
		UIStyle.FoodIcons[name] = value
	end
end

-- A Config.Icons name (or a raw value) as (image, glyph): exactly one of the two is set, or neither.
function UIStyle.resolveIcon(value: string?): (string?, string?)
	local v = if value then ConfigIcons[value] or value else nil
	if type(v) ~= "string" or v == "" then
		return nil, nil
	end
	if string.sub(v, 1, 6) == "glyph:" then
		return nil, string.sub(v, 7)
	end
	return v, nil
end

-- A food's icon (image, glyph): its own entry in Config.Icons.Foods, else the generic Drop icon.
function UIStyle.foodIcon(name: string?): (string?, string?)
	return UIStyle.resolveIcon(name and ConfigIcons.Foods[name] or ConfigIcons.Drop)
end


-- The icon for each stat in the Upgrades panel.
UIStyle.StatIcons = { Lift = UIStyle.Icons.Bird, Speed = UIStyle.Icons.Speed, Stamina = UIStyle.Icons.Stamina, Grip = UIStyle.Icons.Grip }

UIStyle.TextSize = {
	Number = 24, -- outlined numbers, 20 to 28: score, rank, timer, podium only
	Heading = 22,
	Label = 15, -- labels and toasts
	Body = 13, -- nothing smaller on a phone
}

UIStyle.Size = {
	Outline = 3, -- buttons and panels
	ToastOutline = 2,
	ButtonCorner = 12,
	ChipCorner = 12,
	PanelCorner = 16,
	Lip = 5, -- how far the lip shows under a button face
	ChipOpacity = 0.74,
	MinTouch = 44, -- smallest touch target
	Margin = 8, -- from the screen edges (inside Roblox's top bar inset)
	Gap = 8, -- between neighbours
	Row = 48, -- score chip, Upgrades and Lock height
	Action = 60, -- Dive, Squawk, Peck, Grab, Drop
	Flap = 80, -- the largest button
	GrabHeight = 52, -- Grab/Drop, above Flap: short enough to stay under the timer on a 360-point phone
	Minimap = 80, -- the minimap is this many points square (the timer sits under it, Order Up beside the timer)
	Timer = 28, -- height of the timer chip
}

local function corner(parent: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = parent
end

local function stroke(parent: Instance, thickness: number)
	local s = Instance.new("UIStroke")
	s.Color = UIStyle.Colors.Charcoal
	s.Thickness = thickness
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

local function place(gui: GuiObject, props)
	gui.Name = props.Name or gui.Name
	gui.Size = props.Size or gui.Size
	gui.Position = props.Position or gui.Position
	gui.AnchorPoint = props.AnchorPoint or gui.AnchorPoint
	gui.LayoutOrder = props.LayoutOrder or 0
	gui.Visible = if props.Visible == nil then true else props.Visible
	gui.Parent = props.Parent
end

-- A text label in the house font. props: Text, TextSize, Color, Outlined (a charcoal text stroke for
-- outlined numbers), XAlign, plus the usual Name/Size/Position/AnchorPoint/Parent.
function UIStyle.label(props): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = UIStyle.Font
	label.TextSize = props.TextSize or UIStyle.TextSize.Label
	label.TextColor3 = props.Color or UIStyle.Colors.Charcoal
	label.Text = props.Text or ""
	label.TextXAlignment = props.XAlign or Enum.TextXAlignment.Center
	label.TextWrapped = props.Wrapped == true
	if props.Outlined then
		label.TextStrokeColor3 = UIStyle.Colors.Charcoal
		label.TextStrokeTransparency = 0
	end
	place(label, { Name = props.Name, Size = props.Size or UDim2.fromScale(1, 1), Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = props.Parent, LayoutOrder = props.LayoutOrder, Visible = props.Visible })
	return label
end

-- An icon image. props: Image, plus placement. Decoration only: it never takes a press.
function UIStyle.icon(props): ImageLabel
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Image = props.Image or ""
	image.ScaleType = Enum.ScaleType.Fit
	image.Interactable = false
	place(image, { Name = props.Name or "Icon", Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = props.Parent, LayoutOrder = props.LayoutOrder, Visible = props.Visible })
	return image
end

-- An icon that is either an image or a glyph (Config.Icons). props: Icon, Color (glyph colour), plus
-- placement. Returns the holder frame and set(icon) to change it.
function UIStyle.iconView(props): (Frame, (string?) -> ())
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Interactable = false
	place(holder, { Name = props.Name or "Icon", Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = props.Parent, LayoutOrder = props.LayoutOrder })
	local image = UIStyle.icon({ Name = "Image", Size = UDim2.fromScale(1, 1), Parent = holder })
	local glyph = UIStyle.label({ Name = "Glyph", Size = UDim2.fromScale(1, 1), Color = props.Color or UIStyle.Colors.White, Parent = holder })
	glyph.TextScaled = true
	glyph.Interactable = false
	local outline = Instance.new("UIStroke")
	outline.Color = UIStyle.Colors.Charcoal
	outline.Thickness = 1.5
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Parent = glyph
	local function set(icon: string?)
		local img, text = UIStyle.resolveIcon(icon)
		image.Image = img or ""
		image.Visible = img ~= nil
		glyph.Text = text or ""
		glyph.Visible = text ~= nil
	end
	set(props.Icon)
	return holder, set
end

-- A lipped button. props: Color ("Yellow", "Cream", "Red", "Green", "Grey"), Text, TextSize, Sub (a
-- smaller second line), Icon (an image on the left), plus placement. Returns an object:
--   .Button (the TextButton to connect to), .Face, .Label, .SubLabel, .Icon,
--   :setColor(name), :setText(text, sub), :setIcon(image or nil)
function UIStyle.button(props)
	local size = UIStyle.Size
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Selectable = false
	place(button, props)

	local lip = Instance.new("Frame")
	lip.Name = "Lip"
	lip.Size = UDim2.fromScale(1, 1)
	lip.BorderSizePixel = 0
	lip.Interactable = false -- the face, lip and labels are decoration: presses go to the TextButton under them
	lip.Parent = button
	corner(lip, size.ButtonCorner)
	stroke(lip, size.Outline)

	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.new(1, 0, 1, -size.Lip)
	face.BorderSizePixel = 0
	face.Interactable = false
	face.ClipsDescendants = false
	face.Parent = lip
	corner(face, size.ButtonCorner)

	local text = UIStyle.label({ Name = "Label", Text = props.Text, TextSize = props.TextSize or UIStyle.TextSize.Label, Parent = face })
	local sub = UIStyle.label({ Name = "Sub", Text = props.Sub or "", TextSize = UIStyle.TextSize.Body, Parent = face, Visible = props.Sub ~= nil })
	text.Interactable = false
	sub.Interactable = false

	-- The icon is a square on the left, two thirds of the face's height; the text centres in what is left.
	local faceHeight = (if props.Size then props.Size.Y.Offset else 48) - size.Lip
	local iconPx = math.floor(faceHeight * 0.66)
	-- props.IconRight puts it on the right instead (a price: the number, then the coin).
	local icon = UIStyle.icon({ Name = "Icon", Image = props.Icon, Size = UDim2.fromOffset(iconPx, iconPx), Position = if props.IconRight then UDim2.new(1, -6, 0.5, 0) else UDim2.new(0, 6, 0.5, 0), AnchorPoint = Vector2.new(if props.IconRight then 1 else 0, 0.5), Parent = face, Visible = props.Icon ~= nil })

	local object = { Button = button, Face = face, Lip = lip, Label = text, SubLabel = sub, Icon = icon, Color = nil }

	local function layout()
		local left = if icon.Visible then iconPx + 8 else 0
		if props.IconRight then
			text.Size = UDim2.new(1, -left, 1, 0)
			text.Position = UDim2.fromOffset(0, 0)
			return
		end
		-- With a second line, the main text sits higher and the small line under it.
		if sub.Visible then
			text.Size = UDim2.new(1, -left, 0.6, 0)
			text.Position = UDim2.new(0, left, 0.04, 0)
			sub.Size = UDim2.new(1, -left, 0.36, 0)
			sub.Position = UDim2.new(0, left, 0.6, 0)
		else
			text.Size = UDim2.new(1, -left, 1, 0)
			text.Position = UDim2.fromOffset(left, 0)
		end
	end

	function object:setText(main: string?, second: string?)
		text.Text = main or ""
		sub.Text = second or ""
		sub.Visible = second ~= nil and second ~= ""
		layout()
	end

	function object:setIcon(image: string?)
		icon.Image = image or ""
		icon.Visible = image ~= nil
		layout()
	end

	local lipped = true
	function object:setColor(name: string)
		if self.Color == name then
			return
		end
		self.Color = name
		local colors = BUTTON[name]
		face.BackgroundColor3 = colors.Face
		lip.BackgroundColor3 = if lipped then colors.Lip else colors.Face
		text.TextColor3 = colors.Text
		sub.TextColor3 = colors.Text
	end

	-- Rule 1: a lip means it can be pressed. A button that can't be (a price you can't afford) lies flat.
	function object:setLipped(on: boolean)
		if lipped == on then
			return
		end
		lipped = on
		face.Size = if on then UDim2.new(1, 0, 1, -size.Lip) else UDim2.fromScale(1, 1)
		face.Position = UDim2.new()
		local colors = BUTTON[self.Color]
		lip.BackgroundColor3 = if on then colors.Lip else colors.Face
	end

	-- Pressed: the face sinks onto the lip.
	button.MouseButton1Down:Connect(function()
		if lipped then
			face.Position = UDim2.fromOffset(0, size.Lip)
		end
	end)
	local function release()
		face.Position = UDim2.new()
	end
	button.MouseButton1Up:Connect(release)
	button.MouseLeave:Connect(release)

	object:setColor(props.Color or "Cream")
	object:setText(props.Text, props.Sub)
	return object
end

-- An information chip: flat charcoal at 74% opacity, rounded, no outline, no lip.
function UIStyle.chip(props): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = UIStyle.Colors.Charcoal
	frame.BackgroundTransparency = 1 - UIStyle.Size.ChipOpacity
	frame.BorderSizePixel = 0
	place(frame, props)
	corner(frame, UIStyle.Size.ChipCorner)
	return frame
end

-- A panel: cream, 3 px outline, 16 px corners.
function UIStyle.panel(props): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = UIStyle.Colors.Cream
	frame.BorderSizePixel = 0
	place(frame, props)
	corner(frame, UIStyle.Size.PanelCorner)
	stroke(frame, UIStyle.Size.Outline)
	return frame
end

-- A toast: flat, 2 px outline. kind: "Hint", "Reward" or "Danger". Returns the frame, its headline
-- label and its second-line label, and setKind(kind, image?): the colours, and an icon on the left
-- (a warning for danger, a coin for reward, none for a hint, unless `image` is given).
-- The caller places the labels; UIStyle.toastInset says how far the icon pushes them right.
UIStyle.toastInset = 34
function UIStyle.toast(props)
	local frame = Instance.new("Frame")
	frame.BorderSizePixel = 0
	place(frame, props)
	corner(frame, UIStyle.Size.ButtonCorner)
	stroke(frame, UIStyle.Size.ToastOutline)
	local headline = UIStyle.label({ Name = "Headline", TextSize = UIStyle.TextSize.Label, Parent = frame })
	local second = UIStyle.label({ Name = "Second", TextSize = UIStyle.TextSize.Body, Parent = frame, Visible = false })
	local image = UIStyle.icon({ Name = "Icon", Size = UDim2.fromOffset(28, 28), Position = UDim2.new(0, 6, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = frame, Visible = false })
	local DEFAULT_ICON = { Danger = UIStyle.Icons.Warning, Reward = UIStyle.Icons.Coin }
	local function setKind(kind: string, icon: string?)
		local colors = TOAST[kind] or TOAST.Hint
		frame.BackgroundColor3 = colors.Fill
		headline.TextColor3 = colors.Text
		second.TextColor3 = colors.Text
		image.Image = icon or DEFAULT_ICON[kind] or ""
		image.Visible = image.Image ~= ""
	end
	setKind(props.Kind or "Hint")
	return frame, headline, second, setKind, image
end

-- Is this a touch-first screen (phone or tablet)? Decides the feed length and whether key names show.
-- PreferredInput is Roblox's answer to that; older clients fall back to "touch and no keyboard".
function UIStyle.isTouch(): boolean
	local UserInputService = game:GetService("UserInputService")
	local ok, preferred = pcall(function()
		return UserInputService.PreferredInput
	end)
	if ok and preferred then
		return preferred == Enum.PreferredInput.Touch
	end
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- How big the layout is drawn: phone size on small screens, up to 1.6x on a big PC screen.
function UIStyle.scaleFor(viewport: Vector2): number
	return math.clamp(math.min(viewport.Y / 560, viewport.X / 1000), 1, 1.6)
end

-- Prepares a HUD ScreenGui: a UIScale that follows the camera's viewport size, and Sibling z-order so
-- a panel's contents always draw above the panel. Returns the UIScale.
function UIStyle.attachScale(gui: ScreenGui): UIScale
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function update()
		local camera = Workspace.CurrentCamera
		if camera then
			scale.Scale = UIStyle.scaleFor(camera.ViewportSize)
		end
	end
	update()
	local function watch()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
		update()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	watch()
	return scale
end

-- Width of the screen in layout points (after the UIScale), for code that places things from the right.
function UIStyle.viewport(): Vector2
	local camera = Workspace.CurrentCamera
	local size = if camera then camera.ViewportSize else Vector2.new(844, 390)
	return size / UIStyle.scaleFor(size)
end

-- Self-check: phones stay at 1x, a 1080p PC screen is scaled up.
assert(UIStyle.scaleFor(Vector2.new(844, 390)) == 1 and UIStyle.scaleFor(Vector2.new(1920, 1080)) > 1.5, "UIStyle scale self-check")

-- The quiet in-match HUD -----------------------------------------------------------------------------
-- One scaling rule for the whole HUD (Config.Hud): touch scales from a 375-point-high phone, mouse and
-- keyboard from a 720-high screen, each clamped. Menus keep scaleFor above.
local Hud = require(script.Parent:WaitForChild("Config")).Hud

function UIStyle.hudScaleFor(viewport: Vector2, touch: boolean): number
	if touch then
		return math.clamp(viewport.Y / Hud.TouchBaseHeight, Hud.TouchMinScale, Hud.TouchMaxScale)
	end
	return math.clamp(viewport.Y / Hud.MouseBaseHeight, Hud.MouseMinScale, Hud.MouseMaxScale)
end
assert(UIStyle.hudScaleFor(Vector2.new(812, 375), true) == 1 and UIStyle.hudScaleFor(Vector2.new(1920, 1080), false) == 1.4, "UIStyle hud scale self-check")

-- The HUD's current scale and its size in layout points, for code that converts screen pixels.
function UIStyle.hudScale(): number
	local camera = Workspace.CurrentCamera
	return UIStyle.hudScaleFor(if camera then camera.ViewportSize else Vector2.new(812, 375), UIStyle.isTouch())
end

-- Gives a ScreenGui the HUD's UIScale, kept in step with the viewport. Returns the UIScale.
function UIStyle.attachHudScale(gui: ScreenGui): UIScale
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	-- Text never renders under Config.Hud.MinTextPx: at a scale under 1 its size grows to make up for it.
	local function fitText(label: Instance)
		local base = label:GetAttribute("BaseTextSize")
		if base and label:IsA("TextLabel") then
			label.TextSize = math.max(base, math.ceil(Hud.MinTextPx / math.max(scale.Scale, 0.01)))
		end
	end
	local function update()
		scale.Scale = UIStyle.hudScale()
		for _, label in gui:GetDescendants() do
			fitText(label)
		end
	end
	gui.DescendantAdded:Connect(function(label)
		task.defer(fitText, label) -- after its creator has set BaseTextSize
	end)
	local function watch()
		local camera = Workspace.CurrentCamera
		if camera then
			camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
		end
		update()
	end
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(watch)
	watch()
	return scale
end

-- HUD text: white with a charcoal outline, no plate. props as UIStyle.label, plus Stroke (px).
function UIStyle.hudText(props): TextLabel
	local label = UIStyle.label(props)
	label:SetAttribute("BaseTextSize", label.TextSize) -- attachHudScale raises it so it never renders under Hud.MinTextPx
	label.TextColor3 = props.Color or UIStyle.Colors.White
	label.TextStrokeTransparency = 1
	local s = Instance.new("UIStroke")
	s.Color = UIStyle.Colors.Charcoal
	s.Thickness = props.Stroke or Hud.Stroke
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = label
	return label
end

-- A ring of dots around a parent's centre; returns set(fraction, color): the first `fraction` of the dots
-- (clockwise from the top) take `color`, the rest are hidden.
function UIStyle.dotRing(parent: GuiObject, count: number, radius: number, dot: number)
	local dots = {}
	for index = 1, count do
		local angle = (index - 1) / count * 2 * math.pi
		local d = Instance.new("Frame")
		d.Name = "RingDot" .. index
		d.Size = UDim2.fromOffset(dot, dot)
		d.AnchorPoint = Vector2.new(0.5, 0.5)
		d.Position = UDim2.new(0.5, math.sin(angle) * radius, 0.5, -math.cos(angle) * radius)
		d.BorderSizePixel = 0
		d.Interactable = false
		d.Visible = false
		corner(d, dot)
		d.Parent = parent
		dots[index] = d
	end
	return function(fraction: number, color: Color3)
		local lit = math.ceil(math.clamp(fraction, 0, 1) * count - 1e-6)
		for index, d in dots do
			d.Visible = index <= lit
			d.BackgroundColor3 = color
		end
	end
end

-- World labels (Config.Labels): full size up close, smaller with distance but never larger than full size,
-- and fading out over the last FadeShare of their range. `group` is the label's CanvasGroup, `scale` its UIScale.
-- With `textSize` (its text's full size) the label hides once that text would render under Hud.MinTextPx.
local Labels = require(script.Parent:WaitForChild("Config")).Labels
function UIStyle.worldFit(group: CanvasGroup, scale: UIScale, distance: number, range: number, textSize: number?)
	local shrink = math.min(Labels.FullSizeDistance / math.max(distance, 0.01), 1)
	scale.Scale = math.max(shrink, Labels.MinScale)
	local fadeStart = range * (1 - Labels.FadeShare)
	group.GroupTransparency = math.clamp((distance - fadeStart) / math.max(range - fadeStart, 0.01), 0, 1)
	if textSize and textSize * shrink < Hud.MinTextPx then
		group.GroupTransparency = 1 -- too small to read: hidden, not shrunk
	end
end

-- A world label: a BillboardGui (fixed pixel size: the most it will ever be) holding a CanvasGroup "Group"
-- with a UIScale, for UIStyle.worldFit. Returns gui, group, scale.
function UIStyle.worldLabel(name: string, size: Vector2, alwaysOnTop: boolean): (BillboardGui, CanvasGroup, UIScale)
	local gui = Instance.new("BillboardGui")
	gui.Name = name
	gui.Size = UDim2.fromOffset(size.X, size.Y)
	gui.AlwaysOnTop = alwaysOnTop
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Enabled = false
	local group = Instance.new("CanvasGroup")
	group.Name = "Group"
	group.Size = UDim2.fromScale(1, 1)
	group.AnchorPoint = Vector2.new(0.5, 1) -- shrinks toward its bottom centre, the point it labels
	group.Position = UDim2.fromScale(0.5, 1)
	group.BackgroundTransparency = 1
	group.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = group
	return gui, group, scale
end

-- A round HUD button: a circle (`Size` points, dark at Config.Hud.RoundOpacity, no lip, no outline) inside
-- a transparent hit area at least Config.Hud.HitArea square. props: Size, Icon, Name, Position,
-- AnchorPoint, Parent. Returns { Button (the hit area), Face (the circle), Icon }.
function UIStyle.roundButton(props)
	local hit = math.max(props.Size, Hud.HitArea)
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Selectable = false
	place(button, { Name = props.Name, Size = UDim2.fromOffset(hit, hit), Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = props.Parent })
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.Size = UDim2.fromOffset(props.Size, props.Size)
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.BackgroundColor3 = UIStyle.Colors.Charcoal
	face.BackgroundTransparency = 1 - Hud.RoundOpacity
	face.BorderSizePixel = 0
	face.Interactable = false
	face.Parent = button
	corner(face, props.Size)
	local icon = UIStyle.icon({ Name = "Icon", Image = props.Icon, Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = face })
	return { Button = button, Face = face, Icon = icon }
end

return UIStyle
