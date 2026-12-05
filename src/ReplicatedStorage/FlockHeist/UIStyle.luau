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

local Players = game:GetService("Players")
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
	Star = configImage("Star", asset(136540690756502)), -- UI Kit icon_star (Config.Icons): rare spawns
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

-- A Config.Icons name (or a raw value) as (image, glyph, line): at most one of the three is set. `line` names one
-- of UIStyle.LineIcons ("line:Up" in Config.Icons).
function UIStyle.resolveIcon(value: string?): (string?, string?, string?)
	local v = if value then ConfigIcons[value] or value else nil
	if type(v) ~= "string" or v == "" then
		return nil, nil, nil
	end
	if string.sub(v, 1, 6) == "glyph:" then
		return nil, string.sub(v, 7), nil
	end
	if string.sub(v, 1, 5) == "line:" then
		return nil, nil, string.sub(v, 6)
	end
	return v, nil, nil
end

-- A food's icon (image, glyph): its own entry in Config.Icons.Foods, else the generic Drop icon.
function UIStyle.foodIcon(name: string?): (string?, string?)
	return UIStyle.resolveIcon(name and ConfigIcons.Foods[name] or ConfigIcons.Drop)
end


-- The icon for each stat in the Upgrades panel.
UIStyle.StatIcons = { Lift = UIStyle.Icons.Bird, Speed = UIStyle.Icons.Speed, Stamina = UIStyle.Icons.Stamina, Grip = UIStyle.Icons.Grip }

-- Text comes in four sizes only: 12, 14, 18, 24.
UIStyle.TextSize = {
	Number = 24, -- podium numbers and the HUD reward pop ("+N" flying into the score)
	Heading = 24,
	Label = 18, -- labels and toasts
	Body = 14,
	Small = 12, -- badges, keycaps, levels
}

UIStyle.Size = {
	Outline = 3, -- buttons and panels
	ToastOutline = 2,
	ButtonCorner = 12,
	ChipCorner = 8, -- UI Polish Spec v2: 8 for chips, rows and plates
	PanelCorner = 16,
	Lip = 5, -- how far the lip shows under a button face
	ChipOpacity = 0.74,
	MinTouch = 44, -- smallest touch target
	Margin = 12, -- from the screen edges (inside Roblox's top bar inset)
	Gap = 8, -- between neighbours
	Row = 48, -- score chip, Upgrades and Lock height
	Action = 60, -- Dive, Squawk, Peck, Grab, Drop
	Flap = 80, -- the largest button
	GrabHeight = 52, -- Grab/Drop, above Flap: short enough to stay under the timer on a 360-point phone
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

-- An icon that is an image, a glyph or a line icon (Config.Icons). props: Icon, Color (glyph colour), plus
-- placement. Returns the holder frame, set(icon) to change it, setTransparency(t) to dim it and setColor(c) for a
-- line icon's colour.
function UIStyle.iconView(props): (Frame, (string?) -> (), (number) -> (), (Color3) -> ())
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
	outline.Thickness = 2
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Parent = glyph
	local line, lineName, transparency, lineColor = nil, nil, 0, UIStyle.Colors.White
	local function set(icon: string?)
		local img, text, drawn = UIStyle.resolveIcon(icon)
		image.Image = img or ""
		image.Visible = img ~= nil
		glyph.Text = text or ""
		glyph.Visible = text ~= nil
		if drawn ~= lineName then
			if line then
				line.Frame:Destroy()
				line = nil
			end
			lineName = drawn
			if drawn then
				line = UIStyle.lineIcon(drawn, { Size = UDim2.fromScale(1, 1), Parent = holder, Color = lineColor })
				line.setTransparency(transparency)
			end
		end
	end
	local function setTransparency(t: number)
		transparency = t
		image.ImageTransparency = t
		glyph.TextTransparency = t
		if line then
			line.setTransparency(t)
		end
	end
	local function setColor(color: Color3)
		lineColor = color
		if line then
			line.setColor(color)
		end
	end
	set(props.Icon)
	return holder, set, setTransparency, setColor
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
	-- Icon "Crumb" is the drawn golden crumb (UIStyle.crumb); anything else is an image.
	local iconPlace = { Size = UDim2.fromOffset(iconPx, iconPx), Position = if props.IconRight then UDim2.new(1, -8, 0.5, 0) else UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(if props.IconRight then 1 else 0, 0.5), Parent = face }
	local icon = UIStyle.icon({ Name = "Icon", Size = iconPlace.Size, Position = iconPlace.Position, AnchorPoint = iconPlace.AnchorPoint, Parent = face, Visible = false })
	local crumbIcon = UIStyle.crumb({ Name = "Crumb", Size = iconPlace.Size, Position = iconPlace.Position, AnchorPoint = iconPlace.AnchorPoint, Parent = face, Visible = false })

	local object = { Button = button, Face = face, Lip = lip, Label = text, SubLabel = sub, Icon = icon, Color = nil }

	local function layout()
		local left = if icon.Visible or crumbIcon.Visible then iconPx + 8 else 0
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
		local crumb = image == "Crumb"
		icon.Image = if crumb then "" else image or ""
		icon.Visible = image ~= nil and not crumb
		crumbIcon.Visible = crumb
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
	object:setIcon(props.Icon)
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
-- Once touch, always touch: PreferredInput follows the last input, so a key press (Space to fly in Studio's phone
-- emulator, a touch laptop's keyboard) would swap the phone buttons for the PC key row mid-game. Keys still work.
local touchSeen = false
function UIStyle.isTouch(): boolean
	if touchSeen then
		return true
	end
	local UserInputService = game:GetService("UserInputService")
	local ok, preferred = pcall(function()
		return UserInputService.PreferredInput
	end)
	if ok and preferred then
		touchSeen = preferred == Enum.PreferredInput.Touch
	else
		touchSeen = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	end
	return touchSeen
end

-- How big the layout is drawn: phone size on small screens, up to 1.6x on a big PC screen.
function UIStyle.scaleFor(viewport: Vector2): number
	return math.clamp(math.min(viewport.Y / 560, viewport.X / 1000), 1, 1.6)
end

-- The between-matches menu (MenuClient): its screens are laid out for an 844 x 390 phone, so a bigger screen
-- (a PC, a tablet) scales the whole layout up until it fills the width or the height, at most MenuMaxScale.
UIStyle.MenuDesign = Vector2.new(844, 390)
UIStyle.MenuMaxScale = 2
function UIStyle.menuScaleFor(viewport: Vector2): number
	local fit = math.min(viewport.X / UIStyle.MenuDesign.X, viewport.Y / UIStyle.MenuDesign.Y)
	return math.clamp(fit, 1, UIStyle.MenuMaxScale)
end

-- Prepares a HUD ScreenGui: a UIScale that follows the camera's viewport size, and Sibling z-order so
-- a panel's contents always draw above the panel. scaleFor: viewport -> scale (default UIStyle.scaleFor).
-- Returns the UIScale.
function UIStyle.attachScale(gui: ScreenGui, scaleFor: ((Vector2) -> number)?): UIScale
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function update()
		local camera = Workspace.CurrentCamera
		if camera then
			scale.Scale = (scaleFor or UIStyle.scaleFor)(camera.ViewportSize)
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

-- Self-checks warn, never error: a failed check after a Config tweak must not blank the HUD and menus.
local function selfCheck(ok: any, message: string)
	if not ok then
		warn(message)
	end
end

-- Self-check: phones stay at 1x, a 1080p PC screen is scaled up.
selfCheck(UIStyle.menuScaleFor(Vector2.new(844, 390)) == 1 and UIStyle.menuScaleFor(Vector2.new(1920, 1080)) == 2 and UIStyle.menuScaleFor(Vector2.new(1366, 768)) > 1.6, "UIStyle menu scale self-check")
selfCheck(UIStyle.scaleFor(Vector2.new(844, 390)) == 1 and UIStyle.scaleFor(Vector2.new(1920, 1080)) > 1.5, "UIStyle scale self-check")

-- The quiet in-match HUD -----------------------------------------------------------------------------
-- One scaling rule for the whole HUD (Config.Hud): touch scales from a 375-point-high phone, mouse and
-- keyboard from a 720-high screen, each clamped. Menus keep scaleFor above.
local Hud = require(script.Parent:WaitForChild("Config")).Hud
local Flight = require(script.Parent:WaitForChild("Config")).Flight

function UIStyle.hudScaleFor(viewport: Vector2, touch: boolean): number
	if touch then
		return math.clamp(viewport.Y / Hud.TouchBaseHeight, Hud.TouchMinScale, Hud.TouchMaxScale)
	end
	return math.clamp(viewport.Y / Hud.MouseBaseHeight, Hud.MouseMinScale, Hud.MouseMaxScale)
end
selfCheck(UIStyle.hudScaleFor(Vector2.new(812, 375), true) == 1 and UIStyle.hudScaleFor(Vector2.new(1920, 1080), false) == 1.4, "UIStyle hud scale self-check")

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

-- The guide's dashed ring, in `gui` (a ScreenGui above the HUD, in its coordinates). Returns ring(target): call it
-- every frame; it rings `target` with dashes on an ellipse just outside it, slowly turning. nil hides it.
function UIStyle.dashedRing(gui: ScreenGui): (GuiObject?) -> ()
	local DASHES = 18
	local dashes = {}
	for index = 1, DASHES do
		local dash = Instance.new("Frame")
		dash.Name = "Dash" .. index
		dash.Size = UDim2.fromOffset(10, 4)
		dash.AnchorPoint = Vector2.new(0.5, 0.5)
		dash.BackgroundColor3 = UIStyle.Colors.Yellow
		dash.BorderSizePixel = 0
		dash.Interactable = false -- taps go through to the button it circles
		dash.Visible = false
		local outline = Instance.new("UIStroke")
		outline.Color = UIStyle.Colors.Charcoal
		outline.Thickness = 1.5
		outline.Parent = dash
		dash.Parent = gui
		dashes[index] = dash
	end
	return function(target: GuiObject?)
		local shown = target ~= nil and target.Visible and target.AbsoluteSize.X > 0
		local centre = if shown then target.AbsolutePosition + target.AbsoluteSize / 2 else Vector2.zero
		local radius = if shown then target.AbsoluteSize / 2 + Vector2.new(8, 8) else Vector2.zero
		local turn = os.clock() * 0.6
		for index, dash in dashes do
			dash.Visible = shown
			if shown then
				local angle = turn + (index - 1) / DASHES * 2 * math.pi
				dash.Position = UDim2.fromOffset(centre.X + math.cos(angle) * radius.X, centre.Y + math.sin(angle) * radius.Y)
				dash.Rotation = math.deg(angle) + 90 -- along the ring
			end
		end
	end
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

-- Line icons ------------------------------------------------------------------------------------------
-- Thin white line icons drawn from Frames (no uploaded images), in 0..1 coordinates of a square holder, so
-- one drawing fits any size. Shapes: { "L", x1, y1, x2, y2, ... } a polyline with round caps;
-- { "C", cx, cy, r, clip? } a circle outline, clip = { x0, y0, x1, y1 } keeps only that box of it (arcs);
-- { "D", cx, cy } a dot. Every stroke is Config.Hud.IconStroke points.
local function rect(x0, y0, x1, y1)
	return { "L", x0, y0, x1, y0, x1, y1, x0, y1, x0, y0 }
end
UIStyle.LineIcons = {
	Up = { { "L", 0.5, 0.82, 0.5, 0.2 }, { "L", 0.24, 0.46, 0.5, 0.2, 0.76, 0.46 } },
	Down = { { "L", 0.5, 0.18, 0.5, 0.8 }, { "L", 0.24, 0.54, 0.5, 0.8, 0.76, 0.54 } },
	Chevrons = { { "L", 0.22, 0.5, 0.5, 0.24, 0.78, 0.5 }, { "L", 0.22, 0.78, 0.5, 0.52, 0.78, 0.78 } },
	Boost = { { "L", 0.36, 0.24, 0.6, 0.5, 0.36, 0.76 }, { "L", 0.58, 0.24, 0.82, 0.5, 0.58, 0.76 }, { "L", 0.12, 0.5, 0.3, 0.5 } }, -- forward chevrons and a speed line
	Lock = {
		rect(0.22, 0.46, 0.78, 0.84),
		{ "C", 0.5, 0.42, 0.18, { 0, 0, 1, 0.42 } },
		{ "L", 0.32, 0.42, 0.32, 0.46 },
		{ "L", 0.68, 0.42, 0.68, 0.46 },
		{ "D", 0.5, 0.64 },
	},
	Beak = {
		{ "L", 0.2, 0.3, 0.62, 0.36, 0.86, 0.56 },
		{ "L", 0.2, 0.74, 0.7, 0.64, 0.86, 0.56 },
		{ "L", 0.2, 0.3, 0.2, 0.74 },
		{ "L", 0.2, 0.54, 0.66, 0.55 },
		{ "D", 0.4, 0.42 },
	},
	Squawk = {
		rect(0.12, 0.38, 0.28, 0.62),
		{ "L", 0.28, 0.38, 0.48, 0.22, 0.48, 0.78, 0.28, 0.62 },
		{ "C", 0.48, 0.5, 0.16, { 0.56, 0, 1, 1 } },
		{ "C", 0.48, 0.5, 0.3, { 0.56, 0, 1, 1 } },
	},
	Clock = { { "C", 0.5, 0.5, 0.38 }, { "L", 0.5, 0.28, 0.5, 0.5, 0.66, 0.6 } },
	Gear = { { "C", 0.5, 0.5, 0.24 }, { "C", 0.5, 0.5, 0.08 } },
	Tick = { { "L", 0.24, 0.52, 0.42, 0.7, 0.78, 0.32 } },
	Grab = { { "L", 0.5, 0.14, 0.5, 0.56 }, { "L", 0.33, 0.4, 0.5, 0.56, 0.67, 0.4 }, { "L", 0.2, 0.62, 0.2, 0.82, 0.8, 0.82, 0.8, 0.62 } },
}
for tooth = 0, 7 do
	local a = tooth * math.pi / 4
	table.insert(UIStyle.LineIcons.Gear, { "L", 0.5 + math.cos(a) * 0.24, 0.5 + math.sin(a) * 0.24, 0.5 + math.cos(a) * 0.38, 0.5 + math.sin(a) * 0.38 })
end

-- Draws UIStyle.LineIcons[name] in a transparent square Frame. props: Color (white), plus placement.
-- Returns { Frame, setTransparency(t), setColor(color) }.
function UIStyle.lineIcon(name: string, props)
	local shapes = UIStyle.LineIcons[name]
	assert(shapes, "UIStyle.lineIcon: no line icon " .. tostring(name))
	local w = Hud.IconStroke
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Interactable = false
	place(holder, { Name = props.Name or "Line" .. name, Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = props.Parent, Visible = props.Visible, LayoutOrder = props.LayoutOrder })
	local fills, strokes = {}, {}
	local function bar(parent: Instance, x1, y1, x2, y2)
		local dx, dy = x2 - x1, y2 - y1
		local f = Instance.new("Frame")
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale((x1 + x2) / 2, (y1 + y2) / 2)
		f.Size = UDim2.new(math.sqrt(dx * dx + dy * dy), w, 0, w) -- the extra w makes the round caps meet at joins
		f.Rotation = math.deg(math.atan2(dy, dx))
		f.Interactable = false
		corner(f, w)
		f.Parent = parent
		table.insert(fills, f)
	end
	for _, shape in shapes do
		if shape[1] == "L" then
			for i = 2, #shape - 3, 2 do
				bar(holder, shape[i], shape[i + 1], shape[i + 2], shape[i + 3])
			end
		elseif shape[1] == "D" then
			local d = Instance.new("Frame")
			d.BorderSizePixel = 0
			d.AnchorPoint = Vector2.new(0.5, 0.5)
			d.Position = UDim2.fromScale(shape[2], shape[3])
			d.Size = UDim2.fromOffset(w * 1.6, w * 1.6)
			d.Interactable = false
			corner(d, w * 2)
			d.Parent = holder
			table.insert(fills, d)
		else -- "C": a circle whose stroke centre lies on radius r; inside a clip box when it is an arc
			local cx, cy, r, clip = shape[2], shape[3], shape[4], shape[5]
			local parent, bx, by, bw, bh = holder, 0, 0, 1, 1
			if clip then
				bx, by, bw, bh = clip[1], clip[2], clip[3] - clip[1], clip[4] - clip[2]
				parent = Instance.new("Frame")
				parent.Name = "Clip"
				parent.BackgroundTransparency = 1
				parent.ClipsDescendants = true
				parent.Interactable = false
				parent.Position = UDim2.fromScale(bx, by)
				parent.Size = UDim2.fromScale(bw, bh)
				parent.Parent = holder
			end
			local c = Instance.new("Frame")
			c.BackgroundTransparency = 1
			c.AnchorPoint = Vector2.new(0.5, 0.5)
			c.Position = UDim2.fromScale((cx - bx) / bw, (cy - by) / bh)
			c.Size = UDim2.new(2 * r / bw, -w, 2 * r / bh, -w) -- UIStroke draws outside the edge: shrink by w so it centres on r
			c.Interactable = false
			local round = Instance.new("UICorner")
			round.CornerRadius = UDim.new(0.5, 0)
			round.Parent = c
			local s = Instance.new("UIStroke")
			s.Thickness = w
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Parent = c
			c.Parent = parent
			table.insert(strokes, s)
		end
	end
	local object = { Frame = holder }
	function object.setTransparency(t: number)
		for _, f in fills do
			f.BackgroundTransparency = t
		end
		for _, s in strokes do
			s.Transparency = t
		end
	end
	function object.setColor(color: Color3)
		for _, f in fills do
			f.BackgroundColor3 = color
		end
		for _, s in strokes do
			s.Color = color
		end
	end
	object.setColor(props.Color or UIStyle.Colors.White)
	return object
end

-- The golden crumb (the Crumbs currency icon), drawn: a yellow chunk with an amber edge, a small second chunk and
-- a cream highlight. props: placement. Returns the square holder Frame.
function UIStyle.crumb(props): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Interactable = false
	place(holder, { Name = props.Name or "Crumb", Size = props.Size, Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = props.Parent, Visible = props.Visible, LayoutOrder = props.LayoutOrder })
	local function chunk(name, color, x, y, sx, sy, rotation, edge)
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(x, y)
		f.Size = UDim2.fromScale(sx, sy)
		f.Rotation = rotation
		f.Interactable = false
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0.35, 0)
		round.Parent = f
		if edge then
			local s = Instance.new("UIStroke")
			s.Color = UIStyle.Colors.Amber
			s.Thickness = 1.5
			s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			s.Parent = f
		end
		f.Parent = holder
	end
	chunk("Chunk", UIStyle.Colors.Yellow, 0.44, 0.46, 0.66, 0.52, 18, true)
	chunk("Bit", UIStyle.Colors.Yellow, 0.8, 0.78, 0.24, 0.2, -20, true)
	chunk("Shine", UIStyle.Colors.Cream, 0.36, 0.36, 0.2, 0.1, 18, false)
	return holder
end

-- An info pill (score, timer, Order Up, standings, toast): charcoal at Config.Hud.ChipOpacity, fully rounded, a thin
-- light outline (its UIStroke is the child "Outline"; toasts recolour it). props: ClassName ("Frame" or
-- "TextButton"), plus placement. Returns the chip.
function UIStyle.infoChip(props): GuiObject
	local chip = Instance.new(props.ClassName or "Frame")
	if chip:IsA("TextButton") then
		chip.Text = ""
		chip.AutoButtonColor = false
		chip.Selectable = false
	end
	chip.BackgroundColor3 = UIStyle.Colors.Charcoal
	chip.BackgroundTransparency = 1 - Hud.ChipOpacity
	chip.BorderSizePixel = 0
	place(chip, props)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = chip
	local outline = Instance.new("UIStroke")
	outline.Name = "Outline"
	outline.Color = UIStyle.Colors.White
	outline.Transparency = Hud.PillOutlineTransparency
	outline.Thickness = Hud.PillOutline
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Parent = chip
	return chip
end

-- White HUD text on a pill, with a thin charcoal outline (dark text, on a white keycap, gets none); size kept above
-- Hud.MinTextPx by attachHudScale.
function UIStyle.chipText(props): TextLabel
	local label = UIStyle.label(props)
	label.TextColor3 = props.Color or UIStyle.Colors.White
	label:SetAttribute("BaseTextSize", label.TextSize)
	label.Interactable = false
	if label.TextColor3 ~= UIStyle.Colors.Charcoal then
		local s = Instance.new("UIStroke")
		s.Color = UIStyle.Colors.Charcoal
		s.Thickness = Hud.ChipTextStroke
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Parent = label
	end
	return label
end

-- A small pill on a round button's face, centred on the face's edge at 45 degrees (top right): a badge.
-- Its width grows with its text. Returns the pill and its label.
local EDGE = 0.5 + 0.5 * math.sqrt(0.5) -- where a 45-degree line from the centre meets the circle
function UIStyle.pill(text: string, face: GuiObject, height: number): (Frame, TextLabel)
	local pill = Instance.new("Frame")
	pill.Name = "Badge"
	pill.BackgroundColor3 = UIStyle.Colors.White
	pill.BorderSizePixel = 0
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(EDGE, 1 - EDGE)
	pill.Size = UDim2.fromOffset(height, height) -- the minimum: AutomaticSize grows it to fit the text
	pill.AutomaticSize = Enum.AutomaticSize.X
	pill.Interactable = false
	pill.ZIndex = 3
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0) -- pills are fully round
	round.Parent = pill
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 4)
	pad.Parent = pill
	local label = UIStyle.chipText({ Name = "Text", Text = text, TextSize = UIStyle.TextSize.Small, Color = UIStyle.Colors.Charcoal, Size = UDim2.fromScale(0, 1), Parent = pill })
	label.AutomaticSize = Enum.AutomaticSize.X
	label.ZIndex = 3
	pill.Parent = face
	return pill, label
end

-- A round HUD button: a circle (`Size` points, charcoal at Config.Hud.RoundOpacity, a coloured ring) inside a
-- transparent hit area at least Config.Hud.HitArea square. props: Size, Line (a line icon name) or Icon (an
-- image), Rim (ring thickness, default Hud.ActionOutline; 0 = no ring), RimColor (default white), Name, Position,
-- AnchorPoint, Parent.
-- Returns { Button (the hit area), Face (the circle), Rim (its UIStroke), Line (line icon object) or Icon (ImageLabel) }.
function UIStyle.roundButton(props)
	local hit = math.max(props.Size, Hud.HitArea)
	local button = Instance.new("TextButton")
	button.Text = ""
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Selectable = false
	place(button, { Name = props.Name, Size = UDim2.fromOffset(hit, hit), Position = props.Position, AnchorPoint = props.AnchorPoint, Parent = props.Parent, LayoutOrder = props.LayoutOrder })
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
	local rim = Instance.new("UIStroke")
	rim.Color = props.RimColor or UIStyle.Colors.White
	rim.Thickness = props.Rim or Hud.ActionOutline
	rim.Enabled = rim.Thickness > 0
	rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rim.Parent = face
	local object = { Button = button, Face = face, Rim = rim }
	local share = Hud.ActionIconShare
	local iconPlace = { Name = "Icon", Size = UDim2.fromScale(share, share), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = face }
	if props.Line then
		object.Line = UIStyle.lineIcon(props.Line, iconPlace)
	elseif props.Icon then
		iconPlace.Image = props.Icon
		object.Icon = UIStyle.icon(iconPlace)
	end
	return object
end

-- HUD layout v2 (UI Polish Spec v2, part 1) ---------------------------------------------------------------
-- Numbers the spec gives that Config.Hud does not have. Points, scaled by the HUD's UIScale.
UIStyle.Layout = {
	StandingsWidth = 184, -- the standings pill under the timer (UI Kit v1 section 7 says 156; wider so names like "Squabsworth" fit)
	StandingsText = 12, -- rank, name and score
	StandingsTop = 3, -- rows it always shows ("You" is a 4th when you are lower)
	StandingsMaxRows = 8, -- the full list (tap): a fixed cap of 8 rows (not Players.MaxPlayers), plus you when you are lower
	StandingsRank = 16, -- rank column
	StandingsScore = 44, -- score column
	StandingsCrown = 14, -- crown on first
	StandingsGap = 4, -- between the rank, crown, name and score columns
	ListCorner = 16, -- the standings is a list on a pill, too tall to be a capsule
	StandingsSettingsHeight = 44, -- the Settings button at the foot of the full standings (MinTouch)
	KeyText = 18, -- PC: the key on a round keycap
	KeyTextLong = 12, -- PC: "Space"
	-- The compass (spec section 4, top centre; MatchClient). The spec gives no sizes: these are first guesses.
	CompassWidth = 240, -- at most (UI Kit v1 section 7); it narrows to stay clear of the score pill and the timer column
	CompassMinWidth = 160, -- never narrower (on a very small screen it may then touch its neighbours)
	CompassDegrees = 160, -- how much of the horizon the compass spans, end to end
	CompassLine = 10, -- the line's height from the compass top (half a marker, so markers fit above it)
	CompassHeight = 36, -- line, markers and the distance under them
	CompassStroke = 2, -- line and tick thickness
	CompassTickEvery = 15, -- degrees between ticks; N, E, S, W replace the ticks at 0, 90, 180, 270
	CompassTick = 8, -- tick length, across the line
	CompassTickLong = 12, -- at NE, SE, SW, NW
	CompassOutlineTransparency = 0.4, -- the line's thin charcoal outline, so it reads on sky and on grass
	CompassLetterText = 14,
	CompassMarker = 20, -- marker icon size
	CompassRaidMarker = 24, -- your house marker while it flashes on its red disc
	CompassDistanceText = 12, -- under the nest and tracked-trophy markers
	CompassDistanceGap = 2, -- between a marker and its distance
	CompassDistanceWidth = 60, -- room for the distance text ("1235 m") under a marker
	MetresPerStud = 0.28, -- spec 4 "Distance": distances show in metres, converted from studs
	MetresStep = 5, -- and rounded to the nearest 5
	CompassBehindHold = 10, -- degrees: a marker this close to straight behind you stays on the end it was pinned to
	CompassFlatMin = 0.1, -- below this flat length of the camera's look, the heading comes from its up vector
	CompassLetterBox = 18, -- the box N, E, S and W sit in (CompassLetterText plus room for the outline)
	-- Heat (Difficulty doc section 2): three pips in the score pill, filling from the bottom.
	HeatPips = 3,
	HeatPip = 7, -- in a row after the income (UI Kit v1 section 7)
	HeatPipGap = 4,
	HeatPulse = 0.15, -- Wanted: the pips grow by this share at the top of each beat (Config.Hud.RaidPulseSeconds)
	HeatShowFrom = 20, -- spec 4 "Heat dots": no dot below this much heat, then one grey (Wary and Wanted come from Config.Heat.Levels)
	-- Lock too far from your nest (spec 3): a small house on the dimmed button's bottom-right edge.
	LockHouse = 16,
	LockHouseAt = 0.85, -- its centre, as a share of the face (on the circle's edge at 45 degrees)
	FeedTextInset = 2, -- the feed: text inset from each side, and twice this added to the row for the outline
	CravingIconShare = 0.75, -- the craving bubble: the food icon as a share of the round bubble
	-- PC: Roblox's chat window is narrowed to end Config.Hud.Gap left of the key row (spec 4 "PC bottom").
	ChatMinWidthScale = 0.5, -- never narrower than this share of its default width
	ChatWidthStep = 0.005, -- WidthScale is only rewritten when it is off by more than this
	-- Bots (Difficulty spec 4): a bot mark beside a bot's name in the standings.
	-- Phone: the score group fades while Roblox's chat is open (spec 4, "Chat and the score").
	ScoreFadePad = 4, -- room inside the fading group for the pills' outlines (it clips)
	ScoreFadePadRight = 24, -- and for the score pill's pulse, which grows to the right
	ScoreFadeSeconds = 0.2,
	ChatCheckSeconds = 0.25, -- how often the HUD asks Roblox whether chat is open
	-- Decrees: the icon beside the timer, and the winner's cards (MatchClient).
	DecreeIcon = 22,
	DecreeCard = Vector2.new(150, 170),
	DecreeCardGap = 12,
	DecreeCardIcon = 56,
	DecreeTitle = 22, -- text sizes: the title over the cards, a card's name, its line
	DecreeName = 20,
	DecreeText = 14,
	DecreeBar = 8, -- the time-left bar under the cards
	DecreeCardPad = 8, -- inside a card, around its icon and lines
}

-- PC: one centred row of round keycaps on the bottom margin, labels under them. Each script places its own
-- keycaps with UIStyle.keyRowOffset (FlightClient: Flap, Grab, Squawk, Peck; HudClient: Upgrades, Lock).
UIStyle.KeyRow = {
	Order = { "Flap", "Boost", "Grab", "Squawk", "Peck", "Upgrades", "Lock" },
	Keys = { Flap = "Space", Boost = "Shift", Grab = "E", Squawk = "Q", Peck = "R", Upgrades = "U", Lock = "L" },
	Size = 44, -- keycap face
	Gap = 24, -- between faces (room for an "Upgrades" label under each)
	Label = Hud.ActionLabelLift, -- label height under the face; the labels sit on the bottom margin
}

-- A keycap's face centre: (x from the screen centre, height above the screen bottom), in points. Upgrades
-- drops out of the row in WildPigeons growth (no shop), Boost outside Boost mode, and the row closes up. nil for a
-- name not in the row.
function UIStyle.keyRowOffset(name: string): Vector2?
	local row = UIStyle.KeyRow
	local boost = Flight.StaminaMode == "Boost" and Flight.Scheme == "Look"
	local names = {}
	for _, n in row.Order do
		local shown = if n == "Upgrades" then script.Parent:GetAttribute("GrowthMode") ~= "WildPigeons" elseif n == "Boost" then boost else true
		if shown then
			table.insert(names, n)
		end
	end
	local index = table.find(names, name)
	if not index then
		return nil
	end
	return Vector2.new((index - (#names + 1) / 2) * (row.Size + row.Gap), Hud.Margin + row.Label + row.Size / 2)
end

-- Phone: the thumb arc, bottom right. Flap in the corner; Peck, Squawk and Grab on an arc around it (left,
-- up-left, up), each Hud.Gap clear of Flap's ring. Peck's bottom and Grab's right edge sit on the margin lines.
-- Values are each face's centre as (right, bottom) points from the corner inside the margins: the convention of
-- FlightClient's actionButton(name, size, right, bottom, ...).
UIStyle.ThumbArc = (function()
	local flapR = Hud.Flap / 2
	local function reach(size: number): (number, number)
		local r = flapR + Hud.FlapOutline + Hud.Gap + size / 2 + Hud.ActionOutline
		local drop = flapR - size / 2 -- so the small button's edge meets the margin line
		return r, flapR + math.sqrt(r * r - drop * drop)
	end
	local _, peckAlong = reach(Hud.Peck)
	local _, grabAlong = reach(Hud.Grab)
	local diagonal = flapR + reach(Hud.Squawk) * math.sqrt(0.5)
	return {
		Flap = Vector2.new(flapR, flapR),
		Peck = Vector2.new(peckAlong, Hud.Peck / 2),
		Squawk = Vector2.new(diagonal, diagonal),
		Grab = Vector2.new(Hud.Grab / 2, grabAlong),
	}
end)()

-- Self-checks: the arc's rings stay at least Hud.Gap apart, and the PC row is centred.
do
	local arc = UIStyle.ThumbArc
	local radius = { Flap = Hud.Flap / 2 + Hud.FlapOutline, Peck = Hud.Peck / 2 + Hud.ActionOutline, Squawk = Hud.Squawk / 2 + Hud.ActionOutline, Grab = Hud.Grab / 2 + Hud.ActionOutline }
	for _, pair in { { "Flap", "Peck" }, { "Flap", "Squawk" }, { "Flap", "Grab" }, { "Peck", "Squawk" }, { "Squawk", "Grab" } } do
		local a, b = pair[1], pair[2]
		selfCheck((arc[a] - arc[b]).Magnitude - radius[a] - radius[b] >= Hud.Gap - 0.01, "UIStyle.ThumbArc: " .. a .. " and " .. b .. " too close")
	end
	local first, last = UIStyle.keyRowOffset("Flap"), UIStyle.keyRowOffset("Lock")
	selfCheck(first and last and math.abs(first.X + last.X) < 0.01, "UIStyle.keyRowOffset self-check")
end

-- Birds in the match (Difficulty spec 4): the players, then the server's bots in ReplicatedStorage.FlockHeist.Bots
-- (one Folder each: attributes UserId, DisplayName, Bot; children leaderstats and Character, an ObjectValue).
-- A bird: { UserId, DisplayName, Bot, Instance (the Player or the bot's Folder; both hold leaderstats), Player?, Character? }.
local function birdOf(source: Instance)
	if source:IsA("Player") then
		return { UserId = source.UserId, DisplayName = source.DisplayName, Bot = false, Instance = source, Player = source, Character = source.Character }
	end
	local body = source:FindFirstChild("Character")
	return {
		UserId = source:GetAttribute("UserId"),
		DisplayName = source:GetAttribute("DisplayName") or source.Name,
		Bot = true,
		Instance = source,
		Character = if body and body:IsA("ObjectValue") then body.Value else nil,
	}
end

local function botFolders(): { Instance }
	local bots = script.Parent:FindFirstChild("Bots")
	local list = {}
	for _, folder in if bots then bots:GetChildren() else {} do
		if folder:IsA("Folder") and folder:GetAttribute("UserId") then
			table.insert(list, folder)
		end
	end
	return list
end

-- Every bird in the server, players first.
function UIStyle.birds()
	local list = {}
	for _, p in Players:GetPlayers() do
		table.insert(list, birdOf(p))
	end
	for _, folder in botFolders() do
		table.insert(list, birdOf(folder))
	end
	return list
end

-- The bird with this UserId (a player's, or a bot's negative one), or nil.
function UIStyle.bird(userId: number?)
	local p = userId and Players:GetPlayerByUserId(userId)
	if p then
		return birdOf(p)
	end
	for _, folder in if userId then botFolders() else {} do
		if folder:GetAttribute("UserId") == userId then
			return birdOf(folder)
		end
	end
	return nil
end

-- UI Kit v1 (docs/01 Design/UI Kit v1 - Assets and Build Guide.md): ForgeGUI image pieces on Pavel's account.
-- Text is never in an image (except the logo, medal digits and the XP badge): labels go on top.
UIStyle.Kit = {
	Colors = { -- guide section 3
		Navy = hex("222849"), -- in the art
		Outline = hex("B7B3EE"), -- the thin lavender line on navy pieces
		NavyLip = hex("13172F"), -- under navy buttons; the text outline colour
		Secondary = hex("C5C8E8"), -- small labels on navy
		Track = hex("0E1126"), -- progress bar tracks
		OnButton = hex("1E1E24"), -- text on yellow and green
		Live = hex("4FAE8E"), -- the "match in progress" dot
	},
	TextStroke = 1.5, -- white text on navy and on the world: NavyLip outline this thick
	PressTint = Color3.fromRGB(215, 215, 215), -- an image button while held
	Text = { Display = 36, Title = 24, Button = 18, Panel = 14, Small = 12 }, -- the only five sizes
	Images = { -- section 4. Icons are 256 x 256, art centred
		Shop = asset(106621794769881),
		Bird = asset(75422316021645),
		Skills = asset(131070254739779),
		Records = asset(99111866523054),
		Invite = asset(87768478250087),
		Settings = asset(121702999123224),
		Quests = asset(82881037305117),
		Park = asset(123002942624634),
		Feather = asset(106857715284950),
		Logo = asset(133097054304290), -- 777 x 427
		-- The HUD pieces live in Config.Icons, which the HUD already reads; these name them for kit code.
		Crumb = ConfigIcons.Crumb,
		Fries = ConfigIcons.Foods["French fry"],
		HotDog = ConfigIcons.Foods["Hot dog"],
		Crown = ConfigIcons.Crown,
		Nest = ConfigIcons.Nest,
		Star = ConfigIcons.Star,
		Warning = ConfigIcons.Warning,
		GlyphFlap = ConfigIcons.Flap,
		GlyphPeck = ConfigIcons.Peck,
		GlyphSquawk = ConfigIcons.Squawk,
		GlyphUpgrades = ConfigIcons.Upgrades,
		GlyphBack = asset(75374749030777), -- 256 x 256, UI Kit v1 - Menu Screens section 8
		Chest = asset(99389505961362), -- the weekly chest; Menu Screens section 8
		SpeciesCrow = asset(82440771059965), -- Bird select portraits (section 8); the Pigeon's is Bird
		Collar = asset(112613373516919), -- white, tinted with the collar colour
		BranchThief = asset(122425185277413), -- Skills branch icons (Menu Screens section 8)
		BranchGuardian = asset(96754223745250),
		BranchHauler = asset(100141737661107),
		BranchExplorer = asset(93566835246458),
		BadgeOwned = asset(118128842865435), -- green tick beside "Owned" in the Shop (section 8)
		-- Shop pictures for items still to come (Menu Screens section 8); the features themselves are not built
		SkinGentleman = asset(112188637127686),
		SkinPirate = asset(101452995855789),
		SkinChef = asset(128477474236902),
		SkinAstronaut = asset(136075773898845),
		SquawkPack = asset(92848381142249),
		SquawkHorn = asset(76392837897563),
		SquawkDuck = asset(71605223988477),
		SquawkBlower = asset(115046643787098),
		SquawkOpera = asset(90872246726179),
		TrailSparkle = asset(137213073854217),
		TrailRainbow = asset(107051857118761),
		TrailBubbles = asset(78980635880485),
		TrailConfetti = asset(103706367780741),
		FlockHats = asset(123323503838772),
		FlockShades = asset(127315795554763),
		FlockCrowns = asset(75435605456488),
		NestPicnic = asset(139111795505710),
		NestDisco = asset(101701940849819),
		NestGold = asset(133513672796483),
		PoseDance = asset(97436077367698),
		PoseFlex = asset(99548217639760),
		PoseBow = asset(87410515524452),
		Feast = asset(118288831979646),
		Festival = asset(116768517312466),
		GlyphLock = asset(80646373082736), -- not in Config.Icons: its Lock is the coloured padlock on world tags
		GlyphGrab = ConfigIcons.Grab,
		Ribbon = asset(106480247321420), -- 773 x 227
		MedalGold = asset(124210539719178),
		MedalSilver = asset(124416752977061),
		MedalBronze = asset(104582102376905),
		Xp = asset(103525975968080),
		Burst = asset(80037110802441),
	},
	LogoAspect = 777 / 427,
	-- 9-slice pieces (section 5). Stored sizes checked in Studio on 4 December 2026 with EditableImage: all match
	-- the guide (765 x 222, 764 x 224, 760 x 209, 773 x 286), so SliceCenter is the guide's. UIScale scales the
	-- corners too (checked in Studio), so SliceScale needs no UIScale correction.
	Slices = {
		Yellow = { Image = asset(136526921120194), Center = Rect.new(60, 56, 705, 149) },
		Green = { Image = asset(70482758478055), Center = Rect.new(60, 56, 704, 151) },
		Navy = { Image = asset(110304532236764), Center = Rect.new(64, 59, 696, 134) },
		Panel = { Image = asset(132696068152123), Center = Rect.new(60, 60, 713, 226) },
		Tag = { Image = asset(88979091806645), Center = Rect.new(24, 30, 592, 187) }, -- tag_teal, 682 x 217; the notch on the right stays out of the stretch
	},
	SliceScale = {
		Button = 0.2, -- btn_navy at 48 high: border 12 top, 13 sides, 15 bottom
		Big = 0.36, -- PLAY and CONTINUE (about 80 high): 20, 22, 26
		Small = 0.13, -- Shop tabs and price buttons (30 to 32 high)
		Plate = 0.2, -- name plates (42 high)
		Panel = 0.2, -- panel_navy: 12 all round
	},
}

-- A stretchable kit piece. props: Piece (a Kit.Slices name), SliceScale, Button (an ImageButton that darkens
-- while held), plus placement. UIStyle.setPiece swaps the piece later (yellow PLAY turning green).
function UIStyle.setPiece(image: ImageLabel | ImageButton, pieceName: string)
	local piece = UIStyle.Kit.Slices[pieceName]
	image.Image = piece.Image
	image.SliceCenter = piece.Center
end

function UIStyle.slice(props): ImageLabel | ImageButton
	local image = Instance.new(if props.Button then "ImageButton" else "ImageLabel")
	image.BackgroundTransparency = 1
	image.ScaleType = Enum.ScaleType.Slice
	image.SliceScale = props.SliceScale or UIStyle.Kit.SliceScale.Button
	UIStyle.setPiece(image, props.Piece)
	if props.Button then
		image.AutoButtonColor = false
		image.Selectable = false
		image.MouseButton1Down:Connect(function()
			image.ImageColor3 = UIStyle.Kit.PressTint
		end)
		local function release()
			image.ImageColor3 = UIStyle.Colors.White
		end
		image.MouseButton1Up:Connect(release)
		image.MouseLeave:Connect(release)
	end
	place(image, props)
	return image
end

-- Kit text: white with a navy outline (on navy and on the world), or props.Dark for yellow and green buttons.
-- props as UIStyle.label. Never takes a press.
function UIStyle.kitText(props): TextLabel
	local label = UIStyle.label(props)
	label.Interactable = false
	if props.Dark then
		label.TextColor3 = UIStyle.Kit.Colors.OnButton
	else
		label.TextColor3 = props.Color or UIStyle.Colors.White
		local s = Instance.new("UIStroke")
		s.Color = UIStyle.Kit.Colors.NavyLip
		s.Thickness = UIStyle.Kit.TextStroke
		s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		s.Parent = label
	end
	return label
end

-- The between-matches menu's first screen (Kit guide section 7 "Main menu"). Menu points at 844 x 390, the
-- menu's UIScale (scaleFor) grows them on big screens. Insets: the ScreenGui uses the device safe area, so
-- "left 56" in the guide (44 notch + 12) is the 12 margin here.
UIStyle.Lobby = {
	Margin = 12,
	Gap = 8,
	LogoHeight = 104, -- centred, top 0
	ProfileTop = 52, -- at least; lower if Roblox's top bar reaches further down
	ProfileSize = Vector2.new(250, 54),
	Portrait = 38,
	LevelBadge = 20,
	FeatherIcon = 20,
	XpBar = 9,
	ProfileToButtons = 10, -- profile bottom to the Shop button
	ButtonSize = Vector2.new(156, 48), -- Shop, Bird, Skills; Records, Invite
	ButtonIcon = 34,
	ButtonPad = 10, -- inside a button: edge to icon, icon to label
	ButtonGap = 8,
	LipShift = 2, -- contents sit this much above a button's middle (its bottom border is the lip)
	Badge = 22, -- free skill points on Skills
	RightTop = 68, -- Records; Invite under it
	QuestsSize = Vector2.new(232, 76),
	QuestsIcon = 44,
	MatchSize = Vector2.new(284, 76), -- beside the quests when the screen is wide enough, else above PLAY at its width
	MatchIcon = 50,
	PanelGap = 12, -- quests to match panel
	Dot = 8, -- player dots in the match panel
	DotGap = 4,
	MaxDots = 8, -- at most this many dots (Studio servers report 60 players); the count text gives the real size
	PlaySize = Vector2.new(236, 82),
	PlayBottom = 10,
	PlayCheck = 30, -- the check after READY when you are ready
	MapName = "PIGEON PARK",
	-- The scene behind it: your own pigeon on a perch on the plaza, looking past the fountain (Workspace.Map).
	PerchTop = Vector3.new(6, 5, -32), -- the top of the perch bar, where the feet stand
	PerchPost = Vector3.new(0.5, 4, 0.5),
	PerchBar = Vector3.new(3, 0.4, 0.6),
	PerchColor = hex("8A5A34"),
	BirdTurn = 35, -- degrees from facing the camera, for a three-quarter view
	-- At the normal field of view: FlightClient eases the FOV back to its own every frame, so the menu leaves it.
	CameraAt = Vector3.new(8, 7.6, -39.8),
	CameraLookAt = Vector3.new(6, 7.1, -32), -- the head stays under the logo, the perch bar above the bottom panels
}

-- The menu's own screens (UI Kit v1 - Menu Screens, section 3): Bird, Shop, Skills, Quests, each full screen
-- under one shared header. Points at 844 x 390 inside the device safe area, like the Lobby.
UIStyle.Screens = {
	Titles = { Bird = "CHOOSE YOUR BIRD", Shop = "SHOP", Skills = "SKILLS", Quests = "QUESTS", Records = "RECORDS" },
	HeaderTop = 4,
	BackSize = Vector2.new(50, 46), -- right of Roblox's buttons
	BackGap = 12, -- from Roblox's buttons (the chat button) to Back
	BackGlyph = 24,
	TitleGap = 10, -- Back to the title
	FeathersSize = Vector2.new(104, 46), -- right 12; no "+"
	FeathersIcon = 22,
	ChipSize = Vector2.new(128, 34), -- "Next match 0:20", left of the Feathers
	ChipGap = 8,
	ContentTop = 60, -- content runs from here to the margin at the bottom
	Shade = hex("222849"), -- navy over the blurred scene
	ShadeTransparency = 0.5,
	Blur = 14, -- BlurEffect size on the scene while a screen is open
	-- Hub buttons that open a screen dim while a match runs: a NavyLip shade inside the piece's border.
	DimInset = Vector2.new(4, 6), -- total, across and down (the lip is at the bottom)
	DimCorner = 10,
	DimTransparency = 0.45,
	-- Quests (section 7): navy panels, Daily and Weekly side by side and centred; Daily alone while weekly quests are off.
	Quests = {
		PanelSize = Vector2.new(382, 318), -- at most: narrower and shorter to fit the screen
		PanelGap = 12,
		Pad = 14, -- panel edge to its contents
		Gap = 10, -- icon to text
		HeaderHeight = 48, -- from the panel's top: icon 22, title 18, "New quests in ..." 12
		HeaderIcon = 22,
		HeadingWidth = 90, -- "DAILY", "WEEKLY"; the countdown takes the rest
		RowIcon = 36,
		CountWidth = 64, -- "12 / 15" or "Done", over the bar's right end
		RewardWidth = 64, -- feather and "+100", or "Paid"
		RewardIcon = 16,
		FooterHeight = 62, -- under the divider: the daily note or the weekly chest
		ChestIcon = 50,
		DividerTransparency = 0.6, -- a 1-point Outline line
		DailyNote = "Rewards are paid the moment a quest is done. Nothing to claim, nothing to miss.",
	},
	-- Bird select (section 4): species cards on the left, the viewed species' portrait on a shadow in the middle with
	-- its name under it, the detail panel on the right.
	Bird = {
		CardSize = Vector2.new(190, 56),
		CardGap = 6,
		CardPad = 10, -- card edge to portrait, portrait to text
		Portrait = 40,
		CardCorner = 12, -- the yellow outline round the card being viewed
		ViewedStroke = 3,
		StatusIcon = 14, -- padlock and feather on a locked card
		PanelSize = Vector2.new(260, 318), -- at most; shorter to fit
		Pad = 14,
		LabelGap = 6, -- a section label (PLAYSTYLE, COLLAR) to what it names
		LineIcon = 16, -- the strength and weakness arrows
		Swatch = 44,
		SwatchGap = 10,
		SwatchCorner = 10,
		LookSwatch = 36, -- the collar, trail and squawk pickers: one column each, < swatch > and a status line
		LookArrow = 18,
		LookStatus = 14, -- status line height
		LookTrail = "None", -- the no-trail swatch's text
		SwatchStroke = 3, -- the yellow box round the equipped collar
		SwatchFill = hex("13172F"), -- behind each collar
		LockedTransparency = 0.55, -- a collar not owned yet
		DividerTransparency = 0.6,
		ButtonHeight = 46,
		Preview = 190, -- the portrait in the middle, at most; smaller to fit
		ShadowWidth = 1.1, -- the oval under it, times the portrait
		ShadowHeight = 22,
		ShadowColor = hex("0B0D1A"), -- navy was lost on the blurred park
		ShadowTransparency = 0.3, -- in the middle
		ShadowEdge = 0.7, -- at the ends
		NamesHeight = 48, -- the name (28) and tagline (18) under the shadow
		NoAbility = "No ability yet: every bird plays the same for now.",
		EarnText = "Earn %d more by playing matches and quests",
		EnoughText = "You have enough Feathers",
	},
	-- Skills (section 6): a row per branch (icon, name, "N of 5", then its nodes on a track), the detail panel on the
	-- right. On a narrow screen the panel narrows, then the nodes close up; on a wide one the whole tree is centred.
	Skills = {
		RowFirst = 38, -- the first row's centre, below the content top
		RowGap = 78, -- row centre to row centre
		BranchIcon = 44,
		LabelWidth = 120, -- branch icon, name and "N of 5"
		Node = 46,
		BigNode = 56, -- the fifth node, with the star
		NodeGap = 76, -- centre to centre, at most
		NodeGapMin = 58, -- the panel narrows before the nodes close up past this
		Ring = 3,
		Glow = 14, -- the viewed node's glow is this much wider than the node
		GlowTransparency = 0.65,
		Track = 6,
		LockIcon = 14,
		StarIcon = 30,
		TickIcon = 22,
		LockedRing = 0.6, -- transparency of the faint lavender ring on a locked node
		LockedStar = 0.55, -- the star on a fifth node that cannot be learned yet
		TreeGap = 12, -- the last node to the panel
		PanelSize = Vector2.new(250, 318), -- at most; narrower and shorter to fit
		PanelMin = 210,
		Pad = 14,
		NodeIcon = 36, -- the branch icon beside the viewed node's name
		ButtonHeight = 48,
		ResetHeight = 22, -- "Reset all skills (free)" under LEARN
		DividerTransparency = 0.6,
		Colors = { Thief = hex("9B6BFF"), Guardian = hex("22B8A5"), Hauler = hex("FF8A3D"), Explorer = hex("6FB3FF") },
		SpentText = "%d spent. You earn %d each level, up to level %d.",
		NextText = "Next: %s",
		LastText = "The last skill in this branch",
		NeedText = "Learn %s first",
		NoPointText = "Needs %d point%s: level up for more",
		LearnedText = "LEARNED",
		ResetText = "Reset all skills (free)",
	},
	-- Shop (section 5): jump tabs down the left, one scrolling page of sections (Config.Shop) on the right.
	Shop = {
		Fairness = "Cosmetics only. Nothing here makes you stronger.", -- in the header, after the title
		FairnessLeft = 78, -- from the title's left edge: clear of "SHOP"
		TabSize = Vector2.new(120, 44), -- MinTouch tall; the tab list scrolls on a short screen
		TabGap = 4,
		TabIcon = 18,
		PageGap = 10, -- tabs to the page
		ScrollBar = 5,
		HeaderHeight = 30, -- a section's icon 22, title 18 and line
		HeaderIcon = 22,
		HeaderGap = 6, -- header to its cards
		SectionGap = 14, -- the last cards to the next header
		CardSize = Vector2.new(152, 142), -- the narrowest; cards widen to fill the row
		CardGap = 8,
		Art = 58,
		CardPad = 10,
		PriceHeight = 44, -- MinTouch
		TagSize = Vector2.new(128, 24), -- "COMING LATER" on a card whose feature is not built
		TagText = "COMING LATER",
		SoonText = "Coming soon", -- a Robux product whose Id is still 0
		OwnedText = "Owned",
		FeastsText = "Feasts waiting: %d",
		ProductArt = 40, -- a Robux card: smaller art top left, the name and what it gives to its right
		PriceIcon = 16,
		OwnedIcon = 17,
		LineTransparency = 0.6, -- the thin line after a section title
		ScrollSeconds = 0.3, -- a tab tap scrolls to its section
		Robux = utf8.char(0xE002), -- Roblox's own Robux symbol in its fonts
	},
}

-- The results screen (Kit guide section 7 "Results"), in points at 844 x 390 inside the device safe area.
UIStyle.Results = {
	Margin = 12, -- from the safe area's edges
	Gap = 6, -- rewards to CONTINUE; the podium's space ends this far left of the column
	ColumnWidth = 232, -- ribbon, rewards and CONTINUE, on the right
	RibbonSize = Vector2.new(220, 66), -- the ribbon image (773 x 227), centred on the column
	RibbonTop = 4,
	RibbonOverlap = 2, -- the rewards panel starts this far up under the ribbon
	RibbonTextLift = 4, -- the title sits on the ribbon's band, above its middle
	ButtonHeight = 80, -- CONTINUE
	ButtonMinHeight = 64, -- on a short screen CONTINUE gives up height first, down to this
	ButtonBottom = 10,
	ButtonLabelLift = 2, -- "CONTINUE" ends this far above the middle; the countdown starts CountdownDrop below it
	CountdownDrop = 0,
	PanelPad = 10, -- inside the rewards panel
	HeaderHeight = 18, -- "REWARDS"
	RowHeight = 29,
	RowIcon = 24,
	RowIconGap = 8,
	ValueWidth = 56, -- the value column on the right of a row ("+296")
	AwardWidth = 110, -- wider for the award's name
	RuleGap = 4, -- above and below the line over the level-up row
	RuleTransparency = 0.6,
	LevelRowHeight = 56,
	Burst = 46,
	LevelBar = 9,
	PlateSize = Vector2.new(118, 42), -- one under each block
	PlateBottom = 10,
	PlateGap = 3, -- block feet to plate
	PlatePad = 6,
	Medal = 30,
	LipShift = 2, -- contents sit this much above a plate's middle (its bottom border is the lip)
	PlateNameTop = 5,
	PlateScoreTop = 20,
	PlateCrumb = 14,
	TopMargin = 10, -- the crown stays this far under the top
	PodiumFill = 0.85, -- the podium fills at most this share of the width left of the column
	-- The 3D podium, built on the client in front of the plaza fountain (Workspace.Map), facing the camera.
	PodiumAt = Vector3.new(6, 1.3, -32), -- its centre on the ground (the ground is found by a ray; this Y is the fallback)
	Facing = Vector3.new(0, 0, -1), -- from the podium toward the camera
	BlockWidth = 3.2,
	BlockDepth = 3,
	BlockGap = 0.15,
	BlockHeights = { 2.2, 1.6, 1.1 }, -- by place
	BlockColors = { hex("F5B323"), hex("C9CED8"), hex("D9894A") }, -- gold, silver, bronze
	NumberShade = 0.35, -- the place number: the block colour this much toward black
	NumberPixelsPerStud = 50,
	PodiumTop = 6.6, -- studs from the feet to the top of the crown (raised wings), for the framing
	WinnerPose = { Raise = 1.1, Sweep = 0.2, Twist = 0.3 }, -- PigeonModel pose: first place cheers, wings up
	BirdTurn = 20, -- degrees: second and third turn a little toward first
	CrownLift = 0.5, -- studs above the bird
	CrownSize = 1.4, -- studs
	-- Chick mode's bird reveal (one section of the rewards panel) and the ALBUM button under the rewards.
	RevealHeight = 60,
	RevealBird = 52, -- the placeholder bird, tinted with the kind's colour
	RevealCrown = 22, -- the Champion crown over the bird
	RevealNameTop = 2, -- the name, two lines at most...
	RevealNameHeight = 32,
	RevealSizeTop = 36, -- ...then the size and NEW!
	RevealSizeHeight = 16,
	AlbumButtonWidth = 96, -- ALBUM sits on the top row, left of Settings, as tall as it (50: over the 44 px touch target)
	ScrollBar = 4, -- the rewards scroll inside their panel on a short screen
}

-- The bird album (MatchClient): a panel over the results and the menu, a grid of kind x rarity slots, the story below.
UIStyle.Album = {
	DisplayOrder = 7, -- over the menu (6)
	Dim = 0.45, -- the screen behind
	Width = 460,
	Height = 300, -- fits the 316 px safe area of a 375 px phone
	Pad = 12,
	TitleHeight = 32,
	Close = 44, -- a 44 px touch target
	Cell = Vector2.new(100, 74), -- four across: one row per kind, Common to Rainbow
	CellGap = 6,
	CellBird = 34,
	CellInset = 6, -- bird from the top, name from the bottom
	CellNameHeight = 24,
	CellNameSide = 8, -- the name's width is the cell's less this
	CountSize = Vector2.new(30, 14), -- "x3", top right
	CountInset = Vector2.new(6, 4),
	StoryHeight = 64,
	LockedTint = Color3.fromRGB(110, 110, 120), -- an undiscovered slot...
	LockedFade = 0.5, -- ...faded, so it reads grey
}

-- The settings panel (SettingsClient), chunky menu style, in points at 667 x 375 (the smallest phone) and up.
-- One row per Config.Settings entry and Show tips again, in a list that scrolls when the screen is short.
UIStyle.SettingsPanel = {
	DisplayOrder = 8, -- over the menu (6), results (4) and album (7); the admin panel stays on top
	Dim = 0.45,
	DimScale = 3, -- the dim's size in screens, past every edge at any UIScale
	Width = 460,
	Height = 330,
	Pad = 12,
	TitleHeight = 28,
	Close = 44, -- the close button's touch target (UIStyle.Size.MinTouch)
	CloseGlyph = 28,
	RowHeight = 48,
	RowGap = 6,
	LabelWidth = 150,
	Button = 44, -- the - and + buttons, square
	Gap = 6, -- between the buttons and pips of one control
	PipHeight = 16,
	PipOn = hex("FFD23F"), -- a lit step
	PipOff = hex("0E1126"), -- an unlit step (Kit.Colors.Track)
	ToggleWidth = 96,
	ChoiceWidth = 84,
	ScrollBar = 6,
}

-- Opens the settings panel (SettingsClient), if it is built (Config.Settings.Enabled). Client only.
function UIStyle.openSettings()
	local gui = game:GetService("Players").LocalPlayer.PlayerGui:FindFirstChild("FlockHeistSettings")
	local open = gui and gui:FindFirstChild("Open")
	if open then
		open:Fire()
	end
end

-- The menu hub's Settings button (Kit guide section 7 "Main menu": right 12, top 8, 48 x 50, icon 30).
UIStyle.Lobby.SettingsSize = Vector2.new(48, 50)
UIStyle.Lobby.SettingsTop = 8
UIStyle.Lobby.SettingsIcon = 30

return UIStyle
