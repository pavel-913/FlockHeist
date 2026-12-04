--!nonstrict
-- MenuClient (match experiment): the between-matches menu. ProgressService is the server side and checks
-- every action.
--
--   Shows     while the server's InMenu player attribute is set (on joining the game, and after the results). The HUD and the touch controls hide meanwhile; the bird has no character, so the menu
--             puts a pigeon of your own on a perch in the park (idling: head bob, a peck now and then) and points
--             the camera at it.
--   Hub       the first screen, UI Kit v1 (UIStyle.Kit, UIStyle.Lobby): logo, profile, Shop/Bird/Skills,
--             Records/Invite, daily quests, the match panel and PLAY (Ready, Ready and waiting, Play).
--   Screens   Bird (also the profile and Records), Shop, Skills and Quests (from the quests panel) each fill the
--             screen under a shared header (UIStyle.Screens: Back, title, next-match chip, Feathers). Back returns
--             to the hub. They never open while a match runs (their hub buttons dim); if the match starts while one
--             is open, a "The match is on" toast takes the player back. Inside, each still draws its old list on
--             the cream panel until its own layout is built (UI Kit v1 - Menu Screens). Quests has its own: navy
--             Daily and (Config.WeeklyQuests on) Weekly panels with their reset countdowns.
--   Data      the Progress remote sends the saved progress; every press goes out on the Menu remote and the
--             answer comes back as a new Progress. Lists and numbers: Config.Progress, Skills, Species,
--             Cosmetics, Quests, Shop.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local PigeonModel = require(sharedFolder:WaitForChild("PigeonModel"))
local remotes = sharedFolder:WaitForChild("Remotes")
local menuRemote = remotes:WaitForChild("Menu")

local P = Config.Progress
local C = UIStyle.Colors
local T = UIStyle.TextSize
local I = UIStyle.Icons
local K = UIStyle.Kit
local KC = K.Colors
local L = UIStyle.Lobby
local S = UIStyle.Screens
local ROW_COLOR = Config.Menu.RowColor
local GAP = UIStyle.Size.Gap

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistLobby" -- "FlockHeistMenu" is HudClient's Upgrades panel
gui.ResetOnSpawn = false
gui.DisplayOrder = 6 -- over the results (4) and banners (5); the admin panel stays on top
gui.Enabled = false
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets -- full height (the logo sits between Roblox's buttons), clear of the notch
gui.Parent = player:WaitForChild("PlayerGui")
local uiScale = UIStyle.attachScale(gui)

-- A screen (Bird, Shop, Skills, Quests) fills the screen over the blurred scene, under the shared header (built with
-- the hub pieces below). The hub hides while one is open.
local sheet = Instance.new("Frame")
sheet.Name = "Sheet"
sheet.BackgroundTransparency = 1
sheet.Size = UDim2.fromScale(1, 1)
sheet.Visible = false
sheet.Parent = gui

local shade = Instance.new("Frame")
shade.Name = "Shade"
shade.Size = UDim2.fromScale(3, 3) -- past every edge at any UIScale
shade.Position = UDim2.fromScale(0.5, 0.5)
shade.AnchorPoint = Vector2.new(0.5, 0.5)
shade.BackgroundColor3 = S.Shade
shade.BorderSizePixel = 0
shade.Active = true -- presses stop here
shade.Parent = sheet

local blur = Instance.new("BlurEffect")
blur.Name = "FlockHeistMenuBlur"
blur.Size = S.Blur
blur.Enabled = false

-- shortcut: each screen still draws its old list in the cream panel under the header; steps 2 to 5 of the Menu
-- Screens build replace it screen by screen.
local panel = UIStyle.panel({ Name = "Panel", Position = UDim2.fromOffset(L.Margin, S.ContentTop), Size = UDim2.new(1, -2 * L.Margin, 1, -S.ContentTop - L.Margin), Parent = sheet })

local content = Instance.new("ScrollingFrame")
content.Name = "Content"
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.Position = UDim2.fromOffset(P.MenuMargin, P.MenuMargin)
content.Size = UDim2.new(1, -2 * P.MenuMargin, 1, -2 * P.MenuMargin)
content.ScrollBarThickness = 4
content.ScrollBarImageColor3 = C.Charcoal
content.CanvasSize = UDim2.new()
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.Parent = panel
local contentLayout = Instance.new("UIListLayout")
contentLayout.SortOrder = Enum.SortOrder.LayoutOrder
contentLayout.Padding = UDim.new(0, GAP)
contentLayout.Parent = content
local contentEdge = Instance.new("UIPadding") -- or the list clips the outline of a button on its edge
contentEdge.PaddingLeft = UDim.new(0, P.MenuEdge)
contentEdge.PaddingTop = UDim.new(0, P.MenuEdge)
contentEdge.PaddingBottom = UDim.new(0, P.MenuEdge)
contentEdge.Parent = content

local state = nil -- the last Progress from the server
local tab: string? = nil -- the open screen, nil on the hub
local contentWidth = 0 -- set by render()

local function commas(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function running(): boolean
	return sharedFolder:GetAttribute("MatchState") == "Running"
end

local function send(action: string, id: string?)
	menuRemote:FireServer(action, id)
end

-- Building blocks ------------------------------------------------------------

local order = 0
local function nextOrder(): number
	order += 1
	return order
end

-- A full-width row in the content. `boxed`: its own shaded box, like the Upgrades rows.
local function row(height: number, boxed: boolean?): Frame
	local frame = Instance.new("Frame")
	frame.Size = UDim2.new(1, -8, 0, height) -- 8: clear of the scroll bar
	frame.BackgroundColor3 = ROW_COLOR
	frame.BackgroundTransparency = if boxed then 0 else 1
	frame.BorderSizePixel = 0
	frame.LayoutOrder = nextOrder()
	frame.Parent = content
	if boxed then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, Config.Menu.RowCorner)
		corner.Parent = frame
	end
	return frame
end

local function header(text: string)
	UIStyle.label({ Text = text, TextSize = T.Label, XAlign = Enum.TextXAlignment.Left, Parent = row(24) })
end

-- A progress bar: charcoal track, yellow fill.
local function bar(parent: Instance, fraction: number, size: UDim2, position: UDim2)
	local track = Instance.new("Frame")
	track.Name = "Bar"
	track.Size = size
	track.Position = position
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.BackgroundColor3 = C.Charcoal
	track.BorderSizePixel = 0
	track.Parent = parent
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	fill.BackgroundColor3 = C.Yellow
	fill.BorderSizePixel = 0
	fill.Parent = track
	for _, frame in { track, fill } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = frame
	end
end

-- A row of equal buttons, `columns` to a line; returns the holder and each button's width.
local function grid(columns: number, height: number, count: number): (Frame, number)
	local lines = math.ceil(count / columns)
	local holder = row(lines * height + (lines - 1) * GAP)
	local width = math.floor((contentWidth - 8 - P.MenuEdge - (columns - 1) * GAP) / columns)
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(width, height)
	layout.CellPadding = UDim2.fromOffset(GAP, GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder
	return holder, width
end

-- A lipped button that can be pressed (onPress) or lies flat and grey (no onPress).
local function button(props, onPress: (() -> ())?)
	props.LayoutOrder = nextOrder()
	local item = UIStyle.button(props)
	item.SubLabel.TextScaled = true -- one line, however long the effect text is
	item.SubLabel.Size -= UDim2.fromOffset(8, 0) -- keep it off the right border
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = T.Body
	cap.Parent = item.SubLabel
	if onPress then
		item.Button.Activated:Connect(onPress)
	else
		item:setLipped(false)
	end
	return item
end

local function owns(slot, item): boolean
	return item.Price == 0 or table.find(slot.Owned, item.Id) ~= nil
end

-- Tabs -----------------------------------------------------------------------

-- One picker (species or collar) on the Bird tab: owned ones select, the selected one is yellow, locked ones lie flat.
local function picker(title: string, list, slot, selectAction: string)
	header(title)
	local holder = grid(4, 48, #list)
	for _, item in list do
		local props = { Name = item.Id, Text = item.Name, TextSize = T.Body, Size = UDim2.fromOffset(0, 48), Parent = holder }
		if not owns(slot, item) then
			props.Color, props.Sub = "Grey", string.format("Shop: %d Feathers", item.Price)
			button(props)
		elseif slot.Selected == item.Id then
			props.Color, props.Sub = "Yellow", "Selected"
			button(props, function() end)
		else
			props.Color = "Cream"
			button(props, function()
				send(selectAction, item.Id)
			end)
		end
	end
end

local function renderBird()
	local top = row(28)
	UIStyle.label({ Text = string.format("Bird Level %d", state.Level), TextSize = T.Heading, XAlign = Enum.TextXAlignment.Left, Parent = top })
	UIStyle.label({ Text = string.format("%s Feathers", commas(state.Feathers)), TextSize = T.Label, XAlign = Enum.TextXAlignment.Right, Parent = top })
	local floor, ceiling = P.LevelXp[state.Level], P.LevelXp[state.Level + 1]
	local xpRow = row(20)
	bar(xpRow, if ceiling then (state.XP - floor) / (ceiling - floor) else 1, UDim2.new(0.7, 0, 0, P.XpBarHeight), UDim2.fromScale(0, 0.5))
	UIStyle.label({ Text = if ceiling then string.format("%s / %s XP", commas(state.XP), commas(ceiling)) else "Top level", TextSize = T.Body, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromScale(0.3, 1), Position = UDim2.fromScale(0.7, 0), Parent = xpRow })

	picker("Species", Config.Species, state.Species, "SelectSpecies")
	picker("Collar", Config.Cosmetics, state.Cosmetics, "SelectCosmetic")

	header("Records")
	local records = state.Records
	UIStyle.label({ Text = string.format("Matches %d     Wins %d     Best score %s", records.Matches, records.Wins, commas(records.BestScore)), TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), Parent = row(32, true) })
end

local function renderSkills()
	local free = Config.skillPoints(state.Level) - #state.Skills * P.NodeCost
	local top = row(40)
	UIStyle.label({ Name = "Points", Text = string.format("Skill points: %d", math.max(0, free)), TextSize = T.Label, XAlign = Enum.TextXAlignment.Left, Parent = top })
	button({ Name = "Reset", Color = "Cream", Text = "Reset (free)", TextSize = T.Body, Size = UDim2.fromOffset(140, 40), Position = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(1, 0), Parent = top }, function()
		send("ResetSkills")
	end)

	-- Four columns, a branch each; the grid fills row by row, so walk node 1 of every branch, then node 2...
	local depth = #Config.Skills[1].Nodes
	local names = grid(#Config.Skills, 24, #Config.Skills)
	for _, branch in Config.Skills do
		UIStyle.label({ Name = branch.Id, Text = branch.Name, TextSize = T.Label, LayoutOrder = nextOrder(), Parent = names })
	end
	local holder = grid(#Config.Skills, P.NodeHeight, #Config.Skills * depth)
	for index = 1, depth do
		for _, branch in Config.Skills do
			local node = branch.Nodes[index]
			local owned = table.find(state.Skills, node.Id) ~= nil
			local open = not owned and (node.Prev == nil or table.find(state.Skills, node.Prev) ~= nil)
			local props = { Name = node.Id, Text = node.Name, Sub = string.format(node.Text, node.Value), Icon = I[node.Icon], TextSize = T.Body, Size = UDim2.fromOffset(0, P.NodeHeight), Parent = holder }
			if owned then
				props.Color = "Green"
				button(props, function() end)
			elseif open and free >= P.NodeCost then
				props.Color = "Yellow"
				button(props, function()
					send("BuyNode", node.Id)
				end)
			else
				props.Color = "Grey" -- locked: needs the node above, or a point
				button(props)
			end
		end
	end
end

local function shopSection(title: string, list, slot, buyAction: string)
	header(title)
	for _, item in list do
		if item.Price > 0 then
			local box = row(48, true)
			UIStyle.label({ Text = item.Name, TextSize = T.Label, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0.6, -8, 1, 0), Position = UDim2.fromOffset(8, 0), Parent = box })
			local props = { Name = "Buy", TextSize = T.Body, Size = UDim2.fromOffset(170, 40), Position = UDim2.new(1, -4, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = box }
			if owns(slot, item) then
				props.Color, props.Text = "Green", "Owned"
				button(props)
			elseif state.Feathers >= item.Price then
				props.Color, props.Text = "Yellow", string.format("Buy: %d Feathers", item.Price)
				button(props, function()
					send(buyAction, item.Id)
				end)
			else
				props.Color, props.Text = "Grey", string.format("%d Feathers", item.Price)
				button(props)
			end
		end
	end
end

local function renderShop()
	UIStyle.label({ Text = string.format("%s Feathers", commas(state.Feathers)), TextSize = T.Label, XAlign = Enum.TextXAlignment.Right, Parent = row(24) })
	shopSection("Species", Config.Species, state.Species, "BuySpecies")
	shopSection("Collars", Config.Cosmetics, state.Cosmetics, "BuyCosmetic")
	header("Robux")
	local box = row(48, true)
	button({ Name = "Robux", Color = "Grey", Text = Config.Shop.RobuxPlaceholder, TextSize = T.Body, Size = UDim2.fromOffset(170, 40), Position = UDim2.new(1, -4, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = box })
end

local RENDER = { Bird = renderBird, Skills = renderSkills, Shop = renderShop } -- Quests: below, with its own layout

-- The hub ----------------------------------------------------------------------
-- Built once; refreshHub() fills it from the Progress and the match attributes.

local hub = Instance.new("Frame")
hub.Name = "Hub"
hub.BackgroundTransparency = 1
hub.Size = UDim2.fromScale(1, 1)
hub.Parent = gui

local render: () -> () -- below; the hub buttons open screens through it
local toast: ImageButton -- "The match is on", built with the header below

-- Opens a screen, or the hub (nil). The screens never open while a match runs.
local function openTab(name: string?)
	if name and running() then
		return
	end
	tab = name
	toast.Visible = false
	content.CanvasPosition = Vector2.zero
	render()
end

local function box(parent: Instance, name: string, size: UDim2, position: UDim2, anchor: Vector2?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BackgroundTransparency = 1
	frame.Size = size
	frame.Position = position
	frame.AnchorPoint = anchor or Vector2.zero
	frame.Interactable = false
	frame.Parent = parent
	return frame
end

local function circle(parent: Instance, name: string, diameter: number, color: Color3): Frame
	local frame = box(parent, name, UDim2.fromOffset(diameter, diameter), UDim2.new())
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	return frame
end

-- A yellow number badge with a navy rim.
local function badge(parent: Instance, name: string, diameter: number): (Frame, TextLabel)
	local frame = circle(parent, name, diameter, C.Yellow)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	local rim = Instance.new("UIStroke")
	rim.Color = KC.NavyLip
	rim.Thickness = K.TextStroke
	rim.Parent = frame
	return frame, UIStyle.kitText({ Name = "Count", TextSize = K.Text.Small, Dark = true, Parent = frame })
end

-- A bar: dark track, yellow fill. Returns the fill.
local function kitBar(parent: Instance, size: UDim2, position: UDim2): Frame
	local track = circle(parent, "Bar", 0, KC.Track)
	track.Size = size
	track.Position = position
	track.AnchorPoint = Vector2.new(0, 0.5)
	local fill = circle(track, "Fill", 0, C.Yellow)
	fill.Size = UDim2.fromScale(0, 1)
	return fill
end

-- A small line of text that shrinks rather than spill (long quest names, narrow panels).
local function fitted(label: TextLabel): TextLabel
	label.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = label.TextSize
	cap.Parent = label
	return label
end

-- A navy button with an icon and a label (Shop, Bird, Skills, Records, Invite).
local function menuButton(name: string, image: string, onPress: () -> ()): ImageButton
	local item = UIStyle.slice({ Name = name, Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(L.ButtonSize.X, L.ButtonSize.Y), Parent = hub })
	UIStyle.icon({ Image = image, Size = UDim2.fromOffset(L.ButtonIcon, L.ButtonIcon), Position = UDim2.new(0, L.ButtonPad, 0.5, -L.LipShift), AnchorPoint = Vector2.new(0, 0.5), Parent = item })
	local left = 2 * L.ButtonPad + L.ButtonIcon
	UIStyle.kitText({ Name = "Label", Text = name, TextSize = K.Text.Button, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -left, 1, -2 * L.LipShift), Position = UDim2.fromOffset(left, 0), Parent = item })
	item.Activated:Connect(onPress)
	return item
end

-- A shade over a hub button that opens a screen: shown while a match runs, when the screens stay shut.
local function dimmer(item: GuiObject): Frame
	local frame = box(item, "Dim", UDim2.new(1, -S.DimInset.X, 1, -S.DimInset.Y), UDim2.fromOffset(S.DimInset.X / 2, S.DimInset.X / 2))
	frame.BackgroundColor3 = KC.NavyLip
	frame.BackgroundTransparency = S.DimTransparency
	frame.BorderSizePixel = 0
	frame.ZIndex = 5 -- over the button's icon and text
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, S.DimCorner)
	corner.Parent = frame
	return frame
end

-- The screens' shared header: Back, title, next-match chip, Feathers. Placed by arrange().
local back = UIStyle.slice({ Name = "Back", Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(S.BackSize.X, S.BackSize.Y), Parent = sheet })
UIStyle.icon({ Image = K.Images.GlyphBack, Size = UDim2.fromOffset(S.BackGlyph, S.BackGlyph), Position = UDim2.new(0.5, 0, 0.5, -L.LipShift), AnchorPoint = Vector2.new(0.5, 0.5), Parent = back })
back.Activated:Connect(function()
	openTab(nil)
end)
local title = fitted(UIStyle.kitText({ Name = "Title", TextSize = K.Text.Title, XAlign = Enum.TextXAlignment.Left, Parent = sheet }))
local purse = UIStyle.slice({ Name = "Feathers", Piece = "Navy", SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(S.FeathersSize.X, S.FeathersSize.Y), Position = UDim2.new(1, -L.Margin, 0, S.HeaderTop), AnchorPoint = Vector2.new(1, 0), Parent = sheet })
local purseLine = box(purse, "Line", UDim2.fromScale(1, 1), UDim2.fromOffset(0, -L.LipShift))
local purseList = Instance.new("UIListLayout")
purseList.FillDirection = Enum.FillDirection.Horizontal
purseList.HorizontalAlignment = Enum.HorizontalAlignment.Center
purseList.VerticalAlignment = Enum.VerticalAlignment.Center
purseList.Padding = UDim.new(0, 6)
purseList.SortOrder = Enum.SortOrder.LayoutOrder
purseList.Parent = purseLine
UIStyle.icon({ Image = K.Images.Feather, Size = UDim2.fromOffset(S.FeathersIcon, S.FeathersIcon), LayoutOrder = 1, Parent = purseLine })
local purseText = UIStyle.kitText({ Name = "Count", TextSize = K.Text.Button, Size = UDim2.fromOffset(0, 22), LayoutOrder = 2, Parent = purseLine })
purseText.AutomaticSize = Enum.AutomaticSize.X
local chip = UIStyle.slice({ Name = "NextMatch", Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(S.ChipSize.X, S.ChipSize.Y), Position = UDim2.new(1, -(L.Margin + S.FeathersSize.X + S.ChipGap), 0, S.HeaderTop + (S.FeathersSize.Y - S.ChipSize.Y) / 2), AnchorPoint = Vector2.new(1, 0), Parent = sheet })
local chipText = fitted(UIStyle.kitText({ Name = "Text", TextSize = K.Text.Panel, Size = UDim2.new(1, -2 * GAP, 1, 0), Position = UDim2.fromOffset(GAP, 0), Parent = chip }))

-- "The match is on": shows once on an open screen when the match starts; a tap goes back to the hub (and PLAY).
toast = UIStyle.slice({ Name = "MatchOn", Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(S.ToastSize.X, S.ToastSize.Y), Position = UDim2.new(0.5, 0, 1, -S.ToastBottom), AnchorPoint = Vector2.new(0.5, 1), Visible = false, Parent = sheet })
toast.ZIndex = 10
toast.Activated:Connect(function()
	openTab(nil)
end)
local toastDot = circle(toast, "Live", L.Dot, KC.Live)
toastDot.Position = UDim2.new(0, L.ButtonPad + 4, 0.5, -L.LipShift)
toastDot.AnchorPoint = Vector2.new(0, 0.5)
local toastLeft = L.ButtonPad + 4 + L.Dot + L.ButtonPad
UIStyle.kitText({ Name = "Text", Text = "The match is on", TextSize = K.Text.Button, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -toastLeft, 0, 22), Position = UDim2.fromOffset(toastLeft, 6), Parent = toast })
UIStyle.kitText({ Name = "Sub", Text = "Tap to go back and play", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -toastLeft, 0, 14), Position = UDim2.fromOffset(toastLeft, 28), Parent = toast })

-- The Quests screen (Menu Screens section 7): navy panels in place of the cream one. Daily, and Weekly while
-- Config.WeeklyQuests is on. Rebuilt by render(); the countdowns tick every frame (RenderStepped).
local Q = S.Quests
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local questScreen = box(sheet, "QuestScreen", UDim2.new(1, 0, 1, -S.ContentTop), UDim2.fromOffset(0, S.ContentTop))
local timers: { [TextLabel]: (number) -> number } = {} -- countdown label -> when its quests renew, from a time

local function untilText(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	if seconds >= 86400 then
		return string.format("New quests in %d d %d h", seconds // 86400, seconds % 86400 // 3600)
	end
	return string.format("New quests in %d h %d m", seconds // 3600, seconds % 3600 // 60)
end

local function refreshTimers()
	local now = Workspace:GetServerTimeNow()
	for label, renews in timers do
		label.Text = untilText(renews(now) - now)
	end
end

-- One line: icon, text, count over the bar's right end, bar, then the Feathers (or "Paid" once done).
-- r: Image, IconSize, Text, Color, Count, Fraction, Done, Feathers.
local function questRow(parent: Instance, y: number, width: number, height: number, r)
	local line = box(parent, "Row", UDim2.fromOffset(width, height), UDim2.fromOffset(Q.Pad, y))
	UIStyle.icon({ Image = r.Image, Size = UDim2.fromOffset(r.IconSize, r.IconSize), Position = UDim2.fromScale(0, 0.5), AnchorPoint = Vector2.new(0, 0.5), Parent = line })
	local left = r.IconSize + Q.Gap
	local barWidth = width - left - Q.RewardWidth - Q.Gap
	fitted(UIStyle.kitText({ Name = "Text", Text = r.Text, TextSize = K.Text.Panel, Color = if r.Done then KC.Secondary else r.Color, XAlign = LEFT, Size = UDim2.fromOffset(barWidth - Q.CountWidth, 18), Position = UDim2.new(0, left, 0.5, -20), Parent = line }))
	UIStyle.kitText({ Name = "Count", Text = if r.Done then "Done" else r.Count, TextSize = K.Text.Small, Color = if r.Done then KC.Live else C.White, XAlign = RIGHT, Size = UDim2.fromOffset(Q.CountWidth, 18), Position = UDim2.new(0, left + barWidth, 0.5, -20), AnchorPoint = Vector2.new(1, 0), Parent = line })
	local fill = kitBar(line, UDim2.fromOffset(barWidth, L.XpBar), UDim2.new(0, left, 0.5, 9))
	fill.Size = UDim2.fromScale(if r.Done then 1 else math.clamp(r.Fraction, 0, 1), 1)
	if r.Done then
		fill.BackgroundColor3 = KC.Live
	end
	local reward = box(line, "Reward", UDim2.fromOffset(Q.RewardWidth, 24), UDim2.fromScale(1, 0.5), Vector2.new(1, 0.5))
	if r.Done then
		UIStyle.kitText({ Name = "Paid", Text = "Paid", TextSize = K.Text.Panel, Color = KC.Live, XAlign = RIGHT, Parent = reward })
		return
	end
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = reward
	UIStyle.icon({ Image = K.Images.Feather, Size = UDim2.fromOffset(Q.RewardIcon, Q.RewardIcon), LayoutOrder = 1, Parent = reward })
	local amount = UIStyle.kitText({ Name = "Feathers", Text = "+" .. r.Feathers, TextSize = K.Text.Panel, Size = UDim2.fromOffset(0, 24), LayoutOrder = 2, Parent = reward })
	amount.AutomaticSize = Enum.AutomaticSize.X
end

-- A panel: header with its countdown, one row per quest, a divider. Returns the panel and the footer's top.
local function questPanel(name: string, icon: string, heading: string, list, quests, x: number, size: Vector2, renews: (number) -> number): (ImageLabel, number)
	local frame = UIStyle.slice({ Name = name, Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(size.X, size.Y), Position = UDim2.fromOffset(x, 0), Parent = questScreen })
	UIStyle.icon({ Image = icon, Size = UDim2.fromOffset(Q.HeaderIcon, Q.HeaderIcon), Position = UDim2.fromOffset(Q.Pad, Q.Pad), Parent = frame })
	local headingLeft = Q.Pad + Q.HeaderIcon + Q.Gap
	UIStyle.kitText({ Name = "Heading", Text = heading, TextSize = K.Text.Button, XAlign = LEFT, Size = UDim2.fromOffset(Q.HeadingWidth, Q.HeaderIcon), Position = UDim2.fromOffset(headingLeft, Q.Pad), Parent = frame })
	local timer = fitted(UIStyle.kitText({ Name = "Renews", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = RIGHT, Size = UDim2.fromOffset(size.X - headingLeft - Q.HeadingWidth - Q.Pad, Q.HeaderIcon), Position = UDim2.new(1, -Q.Pad, 0, Q.Pad), AnchorPoint = Vector2.new(1, 0), Parent = frame }))
	timers[timer] = renews
	local inner = size.X - 2 * Q.Pad
	local footerTop = size.Y - Q.Pad - Q.FooterHeight
	local rowHeight = (footerTop - Q.HeaderHeight) / #list
	for index, quest in list do
		local done = quests.Progress[quest.Id] or 0
		questRow(frame, math.round(Q.HeaderHeight + (index - 1) * rowHeight), inner, math.floor(rowHeight), {
			Image = K.Images[quest.Icon],
			IconSize = Q.RowIcon,
			Text = string.format(quest.Text, quest.Goal),
			Color = C.White,
			Count = string.format("%d / %d", math.min(done, quest.Goal), quest.Goal),
			Fraction = done / quest.Goal,
			Done = quests.Paid[quest.Id] == true,
			Feathers = quest.Feathers,
		})
	end
	local divider = box(frame, "Divider", UDim2.fromOffset(inner, 1), UDim2.fromOffset(Q.Pad, footerTop))
	divider.BackgroundTransparency = Q.DividerTransparency
	divider.BackgroundColor3 = KC.Outline
	divider.BorderSizePixel = 0
	return frame, footerTop
end

local function renderQuests()
	for _, child in questScreen:GetChildren() do
		child:Destroy()
	end
	table.clear(timers)
	local W = Config.WeeklyQuests
	local weekly = if W.Enabled then state.Weekly else nil
	local count = if weekly then 2 else 1
	local view = gui.AbsoluteSize / uiScale.Scale
	local size = Vector2.new(
		math.floor(math.min(Q.PanelSize.X, (view.X - 2 * L.Margin - (count - 1) * Q.PanelGap) / count)),
		math.floor(math.min(Q.PanelSize.Y, view.Y - S.ContentTop - L.Margin))
	)
	local x = math.floor((view.X - count * size.X - (count - 1) * Q.PanelGap) / 2)

	local daily, footerTop = questPanel("Daily", K.Images.Quests, "DAILY", Config.Quests, state.Quests, x, size, function(now)
		return (now // 86400 + 1) * 86400 -- the next UTC midnight, when ProgressService starts the day again
	end)
	UIStyle.kitText({ Name = "Note", Text = Q.DailyNote, TextSize = K.Text.Small, Color = KC.Secondary, XAlign = LEFT, Wrapped = true, Size = UDim2.fromOffset(size.X - 2 * Q.Pad, Q.FooterHeight), Position = UDim2.fromOffset(Q.Pad, footerTop), Parent = daily })

	if weekly then
		local panel, chestTop = questPanel("Weekly", K.Images.Star, "WEEKLY", W.List, weekly, x + size.X + Q.PanelGap, size, function(now)
			return Config.weekStarts(Config.weekOf(now) + 1)
		end)
		local done = 0
		for _, quest in W.List do
			done += if weekly.Paid[quest.Id] then 1 else 0
		end
		questRow(panel, chestTop + 1, size.X - 2 * Q.Pad, Q.FooterHeight, {
			Image = K.Images.Chest,
			IconSize = Q.ChestIcon,
			Text = "Weekly chest",
			Color = C.Yellow,
			Count = string.format("%d / %d quests", done, #W.List),
			Fraction = done / #W.List,
			Done = weekly.ChestPaid == true,
			Feathers = W.ChestFeathers,
		})
	end
	refreshTimers()
end
RENDER.Quests = renderQuests

UIStyle.icon({ Name = "Logo", Image = K.Images.Logo, Size = UDim2.fromOffset(math.round(L.LogoHeight * K.LogoAspect), L.LogoHeight), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), Parent = hub })

-- Profile: portrait with the level, name, Feathers, XP. Opens the Bird tab.
local profile = UIStyle.slice({ Name = "Profile", Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(L.ProfileSize.X, L.ProfileSize.Y), Parent = hub })
profile.Activated:Connect(function()
	openTab("Bird")
end)
local portrait = circle(profile, "Portrait", L.Portrait, KC.Track)
portrait.Position = UDim2.new(0, L.ButtonPad, 0.5, -L.LipShift)
portrait.AnchorPoint = Vector2.new(0, 0.5)
local portraitRim = Instance.new("UIStroke")
portraitRim.Color = KC.Outline
portraitRim.Thickness = K.TextStroke
portraitRim.Parent = portrait
UIStyle.icon({ Image = K.Images.Bird, Size = UDim2.fromScale(0.85, 0.85), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = portrait })
local levelBadge, levelText = badge(portrait, "Level", L.LevelBadge)
levelBadge.Position = UDim2.fromScale(0.88, 0.88)
local textLeft = 2 * L.ButtonPad + L.Portrait
local nameText = UIStyle.kitText({ Name = "PlayerName", Text = player.DisplayName, TextSize = K.Text.Button, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -(textLeft + 70), 0, 22), Position = UDim2.fromOffset(textLeft, 6), Parent = profile })
nameText.TextTruncate = Enum.TextTruncate.AtEnd
local featherText = UIStyle.kitText({ Name = "Feathers", TextSize = K.Text.Button, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(44, 22), Position = UDim2.new(1, -L.ButtonPad - 2, 0, 6), AnchorPoint = Vector2.new(1, 0), Parent = profile })
local featherIcon = UIStyle.icon({ Image = K.Images.Feather, Size = UDim2.fromOffset(L.FeatherIcon, L.FeatherIcon), Position = UDim2.new(1, -L.ButtonPad - 2 - 44 - 2, 0, 7), AnchorPoint = Vector2.new(1, 0), Parent = profile })
local xpText = UIStyle.kitText({ Name = "Xp", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(90, 14), Position = UDim2.new(1, -L.ButtonPad - 2, 0, 30), AnchorPoint = Vector2.new(1, 0), Parent = profile })
local xpFill = kitBar(profile, UDim2.new(1, -(textLeft + L.ButtonPad + 96), 0, L.XpBar), UDim2.fromOffset(textLeft, 37))

local shopButton = menuButton("Shop", K.Images.Shop, function()
	openTab("Shop")
end)
local birdButton = menuButton("Bird", K.Images.Bird, function()
	openTab("Bird")
end)
local skillsButton = menuButton("Skills", K.Images.Skills, function()
	openTab("Skills")
end)
local skillsBadge, skillsCount = badge(skillsButton, "Points", L.Badge)
skillsBadge.Position = UDim2.new(1, -L.ButtonPad - L.Badge / 2, 0.5, -L.LipShift)
local recordsButton = menuButton("Records", K.Images.Records, function()
	openTab("Bird") -- the records live on the Bird tab until they get a screen of their own
end)
local inviteButton = menuButton("Invite", K.Images.Invite, function()
	task.spawn(function()
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		end
	end)
end)

-- Daily quests: done count, a bar, the next one. Opens the Quests tab.
local quests = UIStyle.slice({ Name = "Quests", Piece = "Panel", Button = true, SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(L.QuestsSize.X, L.QuestsSize.Y), AnchorPoint = Vector2.new(0, 1), Parent = hub })
quests.Activated:Connect(function()
	openTab("Quests")
end)
UIStyle.icon({ Image = K.Images.Quests, Size = UDim2.fromOffset(L.QuestsIcon, L.QuestsIcon), Position = UDim2.new(0, L.Margin, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = quests })
local questLeft = 2 * L.Margin + L.QuestsIcon
UIStyle.kitText({ Name = "Title", Text = "DAILY QUESTS", TextSize = K.Text.Panel, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -questLeft - 50, 0, 18), Position = UDim2.fromOffset(questLeft, 12), Parent = quests })
local questCount = UIStyle.kitText({ Name = "Count", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(50, 18), Position = UDim2.new(1, -L.Margin, 0, 12), AnchorPoint = Vector2.new(1, 0), Parent = quests })
local questFill = kitBar(quests, UDim2.new(1, -questLeft - L.Margin, 0, L.XpBar), UDim2.fromOffset(questLeft, 38))
local questNext = fitted(UIStyle.kitText({ Name = "Next", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -questLeft - L.Margin, 0, 14), Position = UDim2.fromOffset(questLeft, 47), Parent = quests }))

-- Match panel: map, status and countdown, who is here (or ready). Information only: flat.
local match = UIStyle.slice({ Name = "Match", Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(L.MatchSize.X, L.MatchSize.Y), AnchorPoint = Vector2.new(0, 1), Parent = hub })
UIStyle.icon({ Image = K.Images.Park, Size = UDim2.fromOffset(L.MatchIcon, L.MatchIcon), Position = UDim2.new(0, L.Margin, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = match })
local matchLeft = 2 * L.Margin + L.MatchIcon
UIStyle.kitText({ Name = "Map", Text = L.MapName, TextSize = K.Text.Button, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -matchLeft - L.Margin, 0, 22), Position = UDim2.fromOffset(matchLeft, 8), Parent = match })
local liveDot = circle(match, "Live", L.Dot, KC.Live)
liveDot.Position = UDim2.fromOffset(matchLeft, 38)
liveDot.AnchorPoint = Vector2.new(0, 0.5)
local matchStatus = fitted(UIStyle.kitText({ Name = "Status", TextSize = K.Text.Panel, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -matchLeft - L.Margin, 0, 16), Position = UDim2.fromOffset(matchLeft, 30), Parent = match }))
local dotRow = box(match, "Dots", UDim2.new(1, -matchLeft - L.Margin, 0, 14), UDim2.fromOffset(matchLeft, 49))
local dotList = Instance.new("UIListLayout")
dotList.FillDirection = Enum.FillDirection.Horizontal
dotList.VerticalAlignment = Enum.VerticalAlignment.Center
dotList.Padding = UDim.new(0, L.DotGap)
dotList.SortOrder = Enum.SortOrder.LayoutOrder
dotList.Parent = dotRow
local dots = {}
for index = 1, math.clamp(Players.MaxPlayers, 1, L.MaxDots) do
	local dot = circle(dotRow, "Dot", L.Dot, C.White)
	dot.LayoutOrder = index
	dots[index] = dot
end
local birdCount = UIStyle.kitText({ Name = "Birds", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(0, 14), Parent = dotRow })
birdCount.AutomaticSize = Enum.AutomaticSize.X
birdCount.LayoutOrder = #dots + 1
local birdPad = Instance.new("UIPadding")
birdPad.PaddingLeft = UDim.new(0, L.DotGap)
birdPad.Parent = birdCount

-- PLAY: Ready (yellow), ready and waiting (green, tap to cancel), Play while a match runs (yellow).
local play = UIStyle.slice({ Name = "Play", Piece = "Yellow", Button = true, SliceScale = K.SliceScale.Big, Size = UDim2.fromOffset(L.PlaySize.X, L.PlaySize.Y), AnchorPoint = Vector2.new(1, 1), Parent = hub })
play.Activated:Connect(function()
	send(if running() then "Play" else "Ready")
end)
local playLine = box(play, "Line", UDim2.new(1, 0, 0, 40), UDim2.new(0.5, 0, 0.5, -L.LipShift), Vector2.new(0.5, 0.5))
local playList = Instance.new("UIListLayout")
playList.FillDirection = Enum.FillDirection.Horizontal
playList.HorizontalAlignment = Enum.HorizontalAlignment.Center
playList.VerticalAlignment = Enum.VerticalAlignment.Center
playList.Padding = UDim.new(0, 6)
playList.SortOrder = Enum.SortOrder.LayoutOrder
playList.Parent = playLine
local playText = UIStyle.kitText({ Name = "Label", TextSize = K.Text.Display, Dark = true, Size = UDim2.fromOffset(0, 40), LayoutOrder = 1, Parent = playLine })
playText.AutomaticSize = Enum.AutomaticSize.X
local playCheck = UIStyle.icon({ Name = "Check", Image = I.Check, Size = UDim2.fromOffset(L.PlayCheck, L.PlayCheck), LayoutOrder = 2, Parent = playLine })
local playSub = UIStyle.kitText({ Name = "Sub", TextSize = K.Text.Small, Dark = true, Size = UDim2.new(1, 0, 0, 14), Position = UDim2.new(0.5, 0, 1, -24), AnchorPoint = Vector2.new(0.5, 1), Parent = play })

local dims = {}
for _, item in { shopButton, birdButton, skillsButton, recordsButton, quests } do
	table.insert(dims, dimmer(item))
end

-- Places everything for the screen's size: on a narrow screen the match panel moves above PLAY.
local function arrange()
	local view = gui.AbsoluteSize / uiScale.Scale
	-- The screens' header: Back just right of Roblox's buttons, the title after it, up to the chip.
	local backX = math.max(L.Margin, (GuiService.TopbarInset.Min.X - gui.AbsolutePosition.X) / uiScale.Scale)
	back.Position = UDim2.fromOffset(backX, S.HeaderTop)
	local titleX = backX + S.BackSize.X + S.TitleGap
	title.Position = UDim2.fromOffset(titleX, S.HeaderTop)
	title.Size = UDim2.fromOffset(math.max(0, view.X - L.Margin - S.FeathersSize.X - S.ChipGap - S.ChipSize.X - S.ChipGap - titleX), S.BackSize.Y - 2 * L.LipShift)

	local top = math.max(L.ProfileTop, GuiService.TopbarInset.Max.Y / uiScale.Scale + L.Gap)
	profile.Position = UDim2.fromOffset(L.Margin, top)
	-- Short screens: the gaps shrink so Skills still ends above the quests panel.
	local room = view.Y - L.Margin - L.QuestsSize.Y - L.Gap - (top + L.ProfileSize.Y) - 3 * L.ButtonSize.Y
	local squeeze = math.clamp(room / (L.ProfileToButtons + 2 * L.ButtonGap), 0, 1)
	local y = top + L.ProfileSize.Y + L.ProfileToButtons * squeeze
	for _, item in { shopButton, birdButton, skillsButton } do
		item.Position = UDim2.fromOffset(L.Margin, math.round(y))
		y += L.ButtonSize.Y + L.ButtonGap * squeeze
	end
	recordsButton.Position = UDim2.new(1, -L.Margin, 0, L.RightTop)
	recordsButton.AnchorPoint = Vector2.new(1, 0)
	inviteButton.Position = UDim2.new(1, -L.Margin, 0, L.RightTop + L.ButtonSize.Y + L.ButtonGap)
	inviteButton.AnchorPoint = Vector2.new(1, 0)
	quests.Position = UDim2.new(0, L.Margin, 1, -L.Margin)
	play.Position = UDim2.new(1, -L.Margin, 1, -L.PlayBottom)

	local matchX = L.Margin + L.QuestsSize.X + L.PanelGap
	local wide = view.X - L.Margin - L.PlaySize.X - L.PanelGap - matchX >= L.MatchSize.X
	if wide then
		match.Size = UDim2.fromOffset(L.MatchSize.X, L.MatchSize.Y)
		match.Position = UDim2.new(0, matchX, 1, -L.Margin)
		match.AnchorPoint = Vector2.new(0, 1)
	else
		match.Size = UDim2.fromOffset(L.PlaySize.X, L.MatchSize.Y)
		match.Position = UDim2.new(1, -L.Margin, 1, -(L.PlayBottom + L.PlaySize.Y + L.Gap))
		match.AnchorPoint = Vector2.new(1, 1)
	end
	for _, dot in dots do
		dot.Parent = if wide then dotRow else nil -- too narrow for the dots: the count says it
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	arrange()
	if tab then
		render() -- the open screen's lists are laid out for the old width
	end
end)
GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(arrange)
arrange()

-- Profile, skill points and quests, from the Progress.
local function refreshProgress()
	if not state then
		return
	end
	local floor, ceiling = P.LevelXp[state.Level], P.LevelXp[state.Level + 1]
	levelText.Text = tostring(state.Level)
	featherText.Text = commas(state.Feathers)
	purseText.Text = featherText.Text
	xpText.Text = if ceiling then string.format("%s / %s XP", commas(state.XP), commas(ceiling)) else "Top level"
	xpFill.Size = UDim2.fromScale(if ceiling then math.clamp((state.XP - floor) / (ceiling - floor), 0, 1) else 1, 1)

	local free = Config.skillPoints(state.Level) - #state.Skills * P.NodeCost
	skillsBadge.Visible = free > 0
	skillsCount.Text = tostring(free)

	local done, nextQuest = 0, nil
	for _, quest in Config.Quests do
		if state.Quests.Paid[quest.Id] then
			done += 1
		elseif not nextQuest then
			nextQuest = quest
		end
	end
	questCount.Text = string.format("%d of %d", done, #Config.Quests)
	questFill.Size = UDim2.fromScale(done / math.max(1, #Config.Quests), 1)
	questNext.Text = if nextQuest
		then string.format("Next: %s (%d of %d)", string.format(nextQuest.Text, nextQuest.Goal), math.min(state.Quests.Progress[nextQuest.Id] or 0, nextQuest.Goal), nextQuest.Goal)
		else "All done for today!"
end

-- PLAY and the match panel follow the match clock: every frame while the hub shows.
local function refreshMatch()
	local on = running()
	local ready = player:GetAttribute("Ready") == true
	for _, dim in dims do
		dim.Visible = on
	end
	UIStyle.setPiece(play, if ready and not on then "Green" else "Yellow")
	playText.Text = if on then "PLAY" else "READY"
	playCheck.Visible = ready and not on
	playSub.Text = if on then "The match is on" elseif ready then "Tap to cancel" else ""
	playLine.Position = UDim2.new(0.5, 0, 0.5, if playSub.Text == "" then -L.LipShift else -L.LipShift - 8)

	local clock = sharedFolder:GetAttribute(if on then "MatchEndsAt" else "NextMatchAt") or 0
	local left = math.max(0, math.ceil(clock - Workspace:GetServerTimeNow()))
	liveDot.Visible = on
	matchStatus.Position = UDim2.fromOffset(matchLeft + (if on then L.Dot + L.DotGap else 0), 30)
	matchStatus.Text = string.format(if on then "Match in progress · %d:%02d left" else "Next match in %d:%02d", left // 60, left % 60)
	local all = Players:GetPlayers()
	local count = #all
	if not on then
		count = 0
		for _, other in all do
			if other:GetAttribute("Ready") then
				count += 1
			end
		end
	end
	for index, dot in dots do
		dot.BackgroundTransparency = if index <= count then 0 else 0.7
	end
	birdCount.Text = string.format(if on then "%d of %d birds" else "%d of %d birds ready", count, Players.MaxPlayers)
end

-- The scene: your pigeon on a perch, the camera on it ----------------------------------

local scene: Folder? = nil
local sceneJoints = nil -- the menu bird's Motor6Ds, posed every frame with the ground idle (PigeonModel.idle)
local peckAt, nextPeck = -math.huge, 0

local function setScene(on: boolean)
	local camera = Workspace.CurrentCamera
	if on and not scene then
		local folder = Instance.new("Folder")
		folder.Name = "FlockHeistMenuScene"
		local function wood(name: string, size: Vector3, cframe: CFrame)
			local part = Instance.new("Part")
			part.Name = name
			part.Size = size
			part.CFrame = cframe
			part.Color = L.PerchColor
			part.Material = Enum.Material.Wood
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Parent = folder
		end
		local facing = CFrame.lookAt(L.PerchTop, Vector3.new(L.CameraAt.X, L.PerchTop.Y, L.CameraAt.Z))
		wood("Bar", L.PerchBar, facing * CFrame.new(0, -L.PerchBar.Y / 2, 0))
		wood("Post", L.PerchPost, facing * CFrame.new(0, -L.PerchBar.Y - L.PerchPost.Y / 2, 0))
		local bird = PigeonModel.build(false)
		bird:PivotTo(facing * CFrame.new(0, Config.Bird.BodySize.Y / 2 + Config.Bird.HipHeight, 0) * CFrame.Angles(0, math.rad(L.BirdTurn), 0))
		local collar = bird:FindFirstChild("Collar")
		if collar then
			collar.Color = player:GetAttribute("Collar") or Config.Bird.Colors.Neck
		end
		bird.Parent = folder
		sceneJoints = PigeonModel.joints(bird)
		folder.Parent = Workspace
		scene = folder
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(L.CameraAt, L.CameraLookAt)
	elseif not on and scene then
		scene:Destroy()
		scene = nil
		sceneJoints = nil
		camera.CameraType = Enum.CameraType.Custom
	end
end

-- Like BirdClient's: before physics, so the Transforms show this frame.
RunService.PreSimulation:Connect(function()
	if not sceneJoints then
		return
	end
	local t = os.clock()
	if t >= nextPeck then
		peckAt = t
		nextPeck = t + Config.Bird.PeckEvery * (0.5 + math.random())
	end
	PigeonModel.pose(sceneJoints, PigeonModel.idle(t, t - peckAt), 1)
end)

-- Render -----------------------------------------------------------------------

function render()
	if not gui.Enabled then
		return
	end
	refreshProgress()
	hub.Visible = tab == nil
	sheet.Visible = tab ~= nil
	blur.Parent = Workspace.CurrentCamera
	blur.Enabled = tab ~= nil
	if tab == nil then
		return
	end
	title.Text = S.Titles[tab]
	panel.Visible = tab ~= "Quests"
	questScreen.Visible = tab == "Quests"
	shade.BackgroundTransparency = if tab == "Bird" then S.ShadeTransparencyBird else S.ShadeTransparency
	contentWidth = gui.AbsoluteSize.X / uiScale.Scale - 2 * L.Margin - 2 * P.MenuMargin

	local scrolled = content.CanvasPosition
	for _, child in content:GetChildren() do
		if child ~= contentLayout and child ~= contentEdge then
			child:Destroy()
		end
	end
	if state then
		RENDER[tab]()
	else
		UIStyle.label({ Text = "Loading your bird...", Parent = row(40) })
	end
	task.defer(function()
		content.CanvasPosition = scrolled -- a press (buying a node) must not jump the list back to the top
	end)
end

-- Open and close -------------------------------------------------------------

local function onMenuChanged()
	local open = player:GetAttribute("InMenu") == true
	if open and not gui.Enabled then
		tab = nil
	end
	gui.Enabled = open
	blur.Enabled = open and tab ~= nil
	setScene(open)
	arrange()
	-- The menu owns the screen, like the results (MatchClient uses the same rule).
	local results = player.PlayerGui:FindFirstChild("FlockHeistMatch")
	results = results and results:FindFirstChild("Results")
	local hudOn = not open and not (results and results.Visible)
	for _, name in { "FlockHeistHud", "FlockHeistTopbar" } do
		local hud = player.PlayerGui:FindFirstChild(name)
		if hud then
			hud.Enabled = hudOn
		end
	end
	GuiService.TouchControlsEnabled = hudOn
	render()
end

player:GetAttributeChangedSignal("InMenu"):Connect(onMenuChanged)
-- The menu removes the bird, and Roblox's camera keeps the removed Humanoid as its subject (it stayed on the nest):
-- point it at each new bird.
player.CharacterAdded:Connect(function(character)
	Workspace.CurrentCamera.CameraSubject = character:WaitForChild("Humanoid")
end)
remotes:WaitForChild("Progress").OnClientEvent:Connect(function(progress)
	state = progress
	render()
end)
send("State") -- in case the first Progress went out before this script ran
onMenuChanged()

-- The kit images load now, so the menu never opens on empty boxes.
task.spawn(function()
	local images = {}
	for _, image in K.Images do
		table.insert(images, image)
	end
	for _, piece in K.Slices do
		table.insert(images, piece.Image)
	end
	ContentProvider:PreloadAsync(images)
end)

-- The match starts while a screen is open: one toast, and the chip says so.
sharedFolder:GetAttributeChangedSignal("MatchState"):Connect(function()
	toast.Visible = gui.Enabled and tab ~= nil and running()
end)

RunService.RenderStepped:Connect(function()
	if not gui.Enabled then
		return
	elseif tab == nil then
		refreshMatch()
	else
		local left = math.max(0, math.ceil((sharedFolder:GetAttribute("NextMatchAt") or 0) - Workspace:GetServerTimeNow()))
		chipText.Text = if running() then "The match is on" else string.format("Next match %d:%02d", left // 60, left % 60)
		if tab == "Quests" then
			refreshTimers()
		end
	end
end)
