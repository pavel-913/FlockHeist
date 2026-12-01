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
UIStyle.Icons = {
	Crown = asset(109230427508564), -- v3.1 Basic, Item/Crown
	Trophy = asset(72077829398731), -- v3.1 Basic, Item/Trophy (golden)
	MedalGold = asset(131579458394548), -- v3.1 Basic, Item/Medal
	MedalSilver = asset(108804755346000),
	MedalBronze = asset(84490346401294),
	Star = asset(136540690756502), -- v3.1 Basic, Main/Star (golden): rare spawns
	Target = asset(131392812071886), -- v3.1 Basic, Item/Target: a tracked thief
	House = asset(101654747123463), -- v3.1 Basic, Main/House (green): your nest
	Shield = asset(97055262032908), -- v3.1 Basic, Item/Shield: protected
	Warning = asset(86494625555650), -- v3.1 Basic, UI/Warning: danger
	Close = asset(80694655498682), -- v3.1 Basic, UI/Close Button
	Speed = asset(71802769894897), -- v3.1 Basic, Main/Lighting
	Grip = asset(98620051384185), -- v3.1 Basic, Item/Magnet
	Stamina = asset(115152587350421), -- v3.1 Basic, Item/Potion (blue)
	Pin = asset(123534997484079), -- v3.1 Basic, Item/Location Pin: food to steal
	Upgrade = asset(75947395652701), -- Zxgly Icons v3, General/Upgrades
	Flock = asset(131216694553755), -- Zxgly Icons v3, General/Friends
	Lock = asset(112484290706454), -- UI Pack
	Coin = asset(124704156595059), -- UI Pack: Crumbs
	Check = asset(79375303783769), -- UI Pack
	Clock = asset(107794977982643), -- UI Pack: stopwatch
	Bird = asset(88814515540431), -- UI Pack: the little white bird, for pigeons and Lift
}

-- Food icons by Config.Loot name. Loot with no icon in the packs shows its name only.
UIStyle.FoodIcons = {
	["Whole pizza"] = asset(138979703607323), -- v3.1 Basic, Food/Pizza
	["Bread piece"] = asset(118018489812526), -- 20Free_icons, Loaf
	["Soda six-pack"] = asset(99522293302450), -- 20Free_icons, BottleWater
}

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
	local icon = UIStyle.icon({ Name = "Icon", Image = props.Icon, Size = UDim2.fromOffset(iconPx, iconPx), Position = UDim2.new(0, 6, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = face, Visible = props.Icon ~= nil })

	local object = { Button = button, Face = face, Lip = lip, Label = text, SubLabel = sub, Icon = icon, Color = nil }

	local function layout()
		local left = if icon.Visible then iconPx + 8 else 0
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

	function object:setColor(name: string)
		if self.Color == name then
			return
		end
		self.Color = name
		local colors = BUTTON[name]
		face.BackgroundColor3 = colors.Face
		lip.BackgroundColor3 = colors.Lip
		text.TextColor3 = colors.Text
		sub.TextColor3 = colors.Text
	end

	-- Pressed: the face sinks onto the lip.
	button.MouseButton1Down:Connect(function()
		face.Position = UDim2.fromOffset(0, size.Lip)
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

return UIStyle
