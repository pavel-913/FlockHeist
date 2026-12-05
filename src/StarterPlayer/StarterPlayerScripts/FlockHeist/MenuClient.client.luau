--!nonstrict
-- MenuClient (match experiment): the between-matches menu. ProgressService is the server side and checks
-- every action.
--
--   Shows     while the server's InMenu player attribute is set (on joining the game, and after the results). The HUD and the touch controls hide meanwhile; the bird has no character, so the menu
--             puts a pigeon of your own on a perch in the park (idling: head bob, a peck now and then) and points
--             the camera at it.
--   Hub       the first screen, UI Kit v1 (UIStyle.Kit, UIStyle.Lobby): logo, profile, Shop/Bird/Skills,
--             Records/Invite, daily quests, the match panel and PLAY (Ready, Ready and waiting, Play).
--   Screens   Bird (also the profile), Shop, Skills, Quests (from the quests panel) and Records each fill the
--             screen under a shared header (UIStyle.Screens: Back, title, next-match chip, Feathers). Back returns
--             to the hub. They open whenever the bird is in the menu, a running match too (purchases apply when it
--             next spawns). The chip counts down to the next match and hides while one runs. Bird, Quests and Skills have their own layouts
--             (UI Kit v1 - Menu Screens): Bird select (species cards, the real bird unblurred, a detail panel with
--             collars and UNLOCK / SELECT), navy Daily and (Config.WeeklyQuests on) Weekly quest panels, the
--             skill tree (a row of nodes per branch, a detail panel with LEARN and Reset), and the Shop (jump tabs,
--             one scrolling page of Config.Shop sections). Records still draws its old list on the cream panel.
--   Data      the Progress remote sends the saved progress; every press goes out on the Menu remote and the
--             answer comes back as a new Progress. Lists and numbers: Config.Progress, Skills, Species,
--             Cosmetics, Quests, Shop.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local SocialService = game:GetService("SocialService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local PigeonModel = require(sharedFolder:WaitForChild("PigeonModel"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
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
local uiScale = UIStyle.attachScale(gui, UIStyle.menuScaleFor)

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
shade.BackgroundTransparency = S.ShadeTransparency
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
local viewed: string? = nil -- Bird select: the species in the panel; nil: the selected one (openTab resets it)
local shopY = 0 -- the Shop page's scroll, kept through a redraw; openTab starts it at the top (Featured)
local shopTab: string? = nil -- the Shop's highlighted section Id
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

-- Shown as owned: free, bought with Feathers, or its pass owned (the server decides; this only draws it).
local function owns(slot, item): boolean
	if item.Product then
		return state.Shop ~= nil and state.Shop.Owned[item.Product] == true
	end
	return item.Price == 0 or table.find(slot.Owned, item.Id) ~= nil
end

-- Tabs -----------------------------------------------------------------------

-- Records (the hub's Records button): level, XP and the records, on the cream panel until they get a screen of their own.
local function renderRecords()
	local top = row(28)
	UIStyle.label({ Text = string.format("Bird Level %d", state.Level), TextSize = T.Heading, XAlign = Enum.TextXAlignment.Left, Parent = top })
	UIStyle.label({ Text = string.format("%s Feathers", commas(state.Feathers)), TextSize = T.Label, XAlign = Enum.TextXAlignment.Right, Parent = top })
	local floor, ceiling = P.LevelXp[state.Level], P.LevelXp[state.Level + 1]
	local xpRow = row(20)
	bar(xpRow, if ceiling then (state.XP - floor) / (ceiling - floor) else 1, UDim2.new(0.7, 0, 0, P.XpBarHeight), UDim2.fromScale(0, 0.5))
	UIStyle.label({ Text = if ceiling then string.format("%s / %s XP", commas(state.XP), commas(ceiling)) else "Top level", TextSize = T.Body, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromScale(0.3, 1), Position = UDim2.fromScale(0.7, 0), Parent = xpRow })

	local records = state.Records
	local R = Config.RapSheet
	if not (R.Enabled and state.Stats) then
		header("Records")
		UIStyle.label({ Text = string.format("Matches %d     Wins %d     Best score %s", records.Matches, records.Wins, commas(records.BestScore)), TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), Parent = row(32, true) })
		return
	end
	-- The rap sheet: label left, value right, one boxed row per Config.RapSheet.Rows entry.
	local stats = state.Stats
	local weightOf, nameOf = {}, {}
	for _, loot in Config.Loot do
		weightOf[loot.Id], nameOf[loot.Id] = loot.Weight, loot.Name
	end
	local function valueOf(entry): string
		if entry.Kind == "Foods" then
			local foods = {}
			for food, count in stats.Banked or {} do
				table.insert(foods, { food, count })
			end
			table.sort(foods, function(a, b)
				return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1])
			end)
			local parts = {}
			for i = 1, math.min(R.TopFoods, #foods) do
				parts[i] = string.format(R.FoodText, nameOf[foods[i][1]] or foods[i][1], commas(foods[i][2]))
			end
			return if #parts > 0 then table.concat(parts, R.FoodSeparator) else R.NoneText
		elseif entry.Kind == "Heaviest" then
			local weight = stats.HeaviestBank or 0
			if weight <= 0 then
				return R.NoneText
			end
			for food in stats.Banked or {} do
				if weightOf[food] == weight then
					return nameOf[food]
				end
			end
			return string.format(R.WeightText, weight)
		end
		return commas(if entry.Key == "BestScore" then records.BestScore else (stats[entry.Key] or 0))
	end
	header(R.Title)
	for _, entry in R.Rows do
		local line = row(R.RowHeight, true)
		UIStyle.label({ Text = entry.Label, TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0.45, -8, 1, 0), Position = UDim2.fromOffset(8, 0), Parent = line })
		local value = UIStyle.label({ Text = valueOf(entry), TextSize = T.Body, XAlign = Enum.TextXAlignment.Right, Size = UDim2.new(0.55, -8, 1, 0), Position = UDim2.fromScale(0.45, 0), Parent = line })
		value.TextScaled = true -- a long food list shrinks rather than spill (as fitted() below; the screen redraws on open)
		local cap = Instance.new("UITextSizeConstraint")
		cap.MaxTextSize = math.floor(T.Body * uiScale.Scale)
		cap.Parent = value
	end
end

local RENDER = { Records = renderRecords } -- Quests, Bird, Skills and Shop: below, with their own layouts

-- The hub ----------------------------------------------------------------------
-- Built once; refreshHub() fills it from the Progress and the match attributes.

local hub = Instance.new("Frame")
hub.Name = "Hub"
hub.BackgroundTransparency = 1
hub.Size = UDim2.fromScale(1, 1)
hub.Parent = gui

local render: () -> () -- below; the hub buttons open screens through it

-- Opens a screen, or the hub (nil). Also while a match runs: a bird in the menu is not in the match.
local function openTab(name: string?)
	if name == "Shop" and tab ~= "Shop" then
		remotes:WaitForChild("Analytics"):FireServer("Shop") -- analytics: shop_open
	end
	tab = name
	viewed = nil
	shopY, shopTab = 0, nil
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

-- A small line of text that shrinks rather than spill (long quest names, narrow panels). Its cap is in pixels,
-- which the UIScale does not grow, so it follows the scale (caps: constraint -> size in points).
local caps: { [UITextSizeConstraint]: number } = {} -- not weak: Luau may drop the key of an instance still in use
uiScale:GetPropertyChangedSignal("Scale"):Connect(function()
	for cap, size in caps do
		cap.MaxTextSize = math.floor(size * uiScale.Scale)
	end
end)
local function fitted(label: TextLabel): TextLabel
	label.TextScaled = true
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = math.floor(label.TextSize * uiScale.Scale)
	cap.Parent = label
	caps[cap] = label.TextSize
	cap.Destroying:Connect(function()
		caps[cap] = nil
	end)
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

-- A shade over a button that cannot be pressed now (not enough Feathers, a skill not open yet).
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


-- The Quests screen (Menu Screens section 7): navy panels in place of the cream one. Daily, and Weekly while
-- Config.WeeklyQuests is on. Rebuilt by render(); the countdowns tick every frame (RenderStepped).
local Q = S.Quests
local LEFT, RIGHT = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right
local questScreen = box(sheet, "QuestScreen", UDim2.new(1, 0, 1, -S.ContentTop), UDim2.fromOffset(0, S.ContentTop))
local timers: { [TextLabel]: (number) -> number } = {} -- countdown label -> when its quests renew, from a time

-- A thin Outline line across a navy panel.
local function divider(parent: Instance, x: number, y: number, width: number, transparency: number)
	local line = box(parent, "Divider", UDim2.fromOffset(width, 1), UDim2.fromOffset(x, y))
	line.BackgroundTransparency = transparency
	line.BackgroundColor3 = KC.Outline
	line.BorderSizePixel = 0
end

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
	divider(frame, Q.Pad, footerTop, inner, Q.DividerTransparency)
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
	questScreen.Position = UDim2.fromOffset(0, S.ContentTop + math.floor((view.Y - S.ContentTop - L.Margin - size.Y) / 2)) -- centred down a tall screen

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

-- Bird select (Menu Screens section 4): species cards on the left, the viewed species' portrait big in the middle on a
-- shadow with its name under it (the mockup's stand-in for the 3D bird), the detail panel on the right. Rebuilt by render().
local BS = S.Bird
local birdScreen = box(sheet, "BirdScreen", UDim2.new(1, 0, 1, -S.ContentTop), UDim2.fromOffset(0, S.ContentTop))
birdScreen.Interactable = true -- box() makes frames pass presses through; the cards and collars take them

local function find(list, id: string)
	for _, item in list do
		if item.Id == id then
			return item
		end
	end
	return nil
end

-- A row of [padlock] feather price, laid out left to right (or centred) in `parent`. LayoutOrder 2 is free for a word.
local function priceRow(parent: Instance, price: number, iconSize: number, textSize: number, lock: boolean, dark: boolean?)
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = parent
	if lock then
		UIStyle.icon({ Image = K.Images.GlyphLock, Size = UDim2.fromOffset(iconSize, iconSize), LayoutOrder = 1, Parent = parent })
	end
	UIStyle.icon({ Image = K.Images.Feather, Size = UDim2.fromOffset(iconSize, iconSize), LayoutOrder = 3, Parent = parent })
	local amount = UIStyle.kitText({ Name = "Price", Text = commas(price), TextSize = textSize, Dark = dark, Size = UDim2.fromOffset(0, iconSize + 4), LayoutOrder = 4, Parent = parent })
	amount.AutomaticSize = Enum.AutomaticSize.X
	return list
end

local function speciesCard(species, y: number, isViewed: boolean)
	local card = UIStyle.slice({ Name = species.Id, Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(BS.CardSize.X, BS.CardSize.Y), Position = UDim2.fromOffset(L.Margin, y), Parent = birdScreen })
	card.Activated:Connect(function()
		viewed = species.Id
		render()
	end)
	if isViewed then -- a frame round the card, not a UICorner on it: clipping the 9-slice left marks at its corners
		local ring = box(card, "Viewed", UDim2.new(1, 0, 1, 0), UDim2.new())
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, BS.CardCorner)
		corner.Parent = ring
		local outline = Instance.new("UIStroke")
		outline.Color = C.Yellow
		outline.Thickness = BS.ViewedStroke
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Parent = ring
	end
	UIStyle.icon({ Image = K.Images[species.Portrait or "Bird"], Size = UDim2.fromOffset(BS.Portrait, BS.Portrait), Position = UDim2.new(0, BS.CardPad, 0.5, -L.LipShift), AnchorPoint = Vector2.new(0, 0.5), Parent = card })
	local left = 2 * BS.CardPad + BS.Portrait
	UIStyle.kitText({ Name = "Name", Text = species.Name, TextSize = K.Text.Panel, XAlign = LEFT, Size = UDim2.new(1, -left, 0, 18), Position = UDim2.new(0, left, 0.5, -L.LipShift - 18), Parent = card })
	local status = box(card, "Status", UDim2.new(1, -left, 0, 16), UDim2.new(0, left, 0.5, -L.LipShift + 1))
	if state.Species.Selected == species.Id then
		UIStyle.kitText({ Name = "Selected", Text = "Selected", TextSize = K.Text.Small, Color = C.Yellow, XAlign = LEFT, Parent = status })
	elseif owns(state.Species, species) then
		UIStyle.kitText({ Name = "Owned", Text = "Owned", TextSize = K.Text.Small, Color = C.Green, XAlign = LEFT, Parent = status })
	else
		priceRow(status, species.Price, BS.StatusIcon, K.Text.Small, true)
	end
end

-- The main button at the bottom of the panel: UNLOCK (dimmed without the Feathers), SELECT or SELECTED.
local function speciesButton(panel: Instance, species, y: number, width: number)
	local owned = owns(state.Species, species)
	local selected = state.Species.Selected == species.Id
	local afford = state.Feathers >= species.Price
	local piece = if selected then "Green" elseif owned or afford then "Yellow" else "Navy"
	local pressable = not selected and (owned or afford)
	local main = UIStyle.slice({ Name = "Main", Piece = piece, Button = pressable, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(width, BS.ButtonHeight), Position = UDim2.fromOffset(BS.Pad, y), Parent = panel })
	local line = box(main, "Line", UDim2.fromScale(1, 1), UDim2.fromOffset(0, -L.LipShift))
	local dark = piece == "Yellow"
	if owned then
		UIStyle.kitText({ Name = "Label", Text = if selected then "SELECTED" else "SELECT", TextSize = K.Text.Button, Dark = dark, Parent = line })
	else
		local list = priceRow(line, species.Price, K.Text.Button, K.Text.Button, not afford, dark)
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.Padding = UDim.new(0, 6)
		local word = UIStyle.kitText({ Name = "Label", Text = "UNLOCK", TextSize = K.Text.Button, Dark = dark, Size = UDim2.fromOffset(0, 22), LayoutOrder = 2, Parent = line })
		word.AutomaticSize = Enum.AutomaticSize.X
	end
	if pressable then
		main.Activated:Connect(function()
			send(if owned then "SelectSpecies" else "BuySpecies", species.Id)
		end)
	elseif not selected then
		dimmer(main).Visible = true
	end
end

-- The three look slots: the Config list, the saved field in state.Cosmetics, the server action that equips one.
local LOOKS = {
	{ Label = "COLLAR", List = Config.Cosmetics, Field = "Selected", Action = "SelectCosmetic" },
	{ Label = "TRAIL", List = Config.Trails, Field = "Trail", Action = "SelectTrail" },
	{ Label = "SQUAWK", List = Config.Squawks, Field = "Squawk", Action = "SelectSquawk" },
}
local browsing = {} -- Label -> the item index each picker shows; starts at the worn one

local function lookPicker(panel: Instance, look, x: number, y: number, width: number)
	local list = look.List
	local worn = list[1].Id -- the saved choice if usable now, else the default (as the server applies it)
	local wornIndex = 1
	for index, item in list do
		if item.Id == state.Cosmetics[look.Field] and owns(state.Cosmetics, item) then
			worn, wornIndex = item.Id, index
		end
	end
	local index = math.clamp(browsing[look.Label] or wornIndex, 1, #list)
	local item = list[index]
	local have, isWorn = owns(state.Cosmetics, item), item.Id == worn
	UIStyle.kitText({ Name = look.Label, Text = look.Label, TextSize = K.Text.Small, Color = KC.Secondary, Size = UDim2.fromOffset(width, 14), Position = UDim2.fromOffset(x, y), Parent = panel })
	local top = y + 14 + BS.LabelGap
	local swatch = Instance.new("ImageButton")
	swatch.Name = look.Label .. "Swatch"
	swatch.AutoButtonColor = false
	swatch.BackgroundColor3 = BS.SwatchFill
	swatch.ScaleType = Enum.ScaleType.Fit
	swatch.ImageTransparency = if have then 0 else BS.LockedTransparency
	swatch.Size = UDim2.fromOffset(BS.LookSwatch, BS.LookSwatch)
	swatch.Position = UDim2.fromOffset(x + width / 2, top)
	swatch.AnchorPoint = Vector2.new(0.5, 0)
	swatch.Parent = panel
	if look.List == Config.Cosmetics then
		swatch.Image = K.Images.Collar
		swatch.ImageColor3 = item.Color or Config.Bird.Colors.Neck
	elseif look.List == Config.Trails then
		if item.Colors then
			swatch.BackgroundColor3 = C.White
			local gradient = Instance.new("UIGradient")
			gradient.Color = ColorSequence.new(item.Colors[1], item.Colors[2])
			gradient.Parent = swatch
		else
			UIStyle.kitText({ Text = BS.LookTrail, TextSize = K.Text.Small, Size = UDim2.fromScale(1, 1), Parent = swatch })
		end
	else
		swatch.Image = K.Images[item.Icon] or ""
	end
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, BS.SwatchCorner)
	corner.Parent = swatch
	if isWorn then
		local outline = Instance.new("UIStroke")
		outline.Color = C.Yellow
		outline.Thickness = BS.SwatchStroke
		outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		outline.Parent = swatch
	end
	if not have then
		UIStyle.icon({ Image = K.Images.GlyphLock, Size = UDim2.fromOffset(BS.StatusIcon, BS.StatusIcon), Position = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.9, 0.9), Parent = swatch })
	end
	swatch.Activated:Connect(function()
		if look.List == Config.Squawks then
			Sfx.play(item.Sound, player:FindFirstChildOfClass("PlayerGui")) -- a preview, for this player only
		end
		if have and not isWorn then
			send(look.Action, item.Id)
		end
	end)
	for side, step in { ["<"] = -1, [">"] = 1 } do
		local arrow = Instance.new("TextButton")
		arrow.Name = if step < 0 then "Previous" else "Next"
		arrow.Text = ""
		arrow.BackgroundTransparency = 1
		arrow.Size = UDim2.fromOffset(BS.LookArrow, BS.LookSwatch)
		arrow.Position = UDim2.fromOffset(x + width / 2 + step * (BS.LookSwatch / 2 + BS.LookArrow / 2 + 2), top)
		arrow.AnchorPoint = Vector2.new(0.5, 0)
		arrow.Parent = panel
		UIStyle.kitText({ Text = side, TextSize = K.Text.Button, Size = UDim2.fromScale(1, 1), Parent = arrow })
		arrow.Activated:Connect(function()
			browsing[look.Label] = (index - 1 + step) % #list + 1
			render()
		end)
	end
	local status = if isWorn then "Worn"
		elseif have then "Tap to wear"
		elseif item.Product then Config.Products[item.Product].Name
		else string.format("%d Feathers", item.Price)
	fitted(UIStyle.kitText({ Name = look.Label .. "Status", Text = status, TextSize = K.Text.Small, Color = if have then C.Green else KC.Secondary, Size = UDim2.fromOffset(width, BS.LookStatus), Position = UDim2.fromOffset(x, top + BS.LookSwatch + 2), Parent = panel }))
end

local function detailPanel(species, height: number)
	local panel = UIStyle.slice({ Name = "Detail", Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(BS.PanelSize.X, height), Position = UDim2.new(1, -L.Margin, 0, 0), AnchorPoint = Vector2.new(1, 0), Parent = birdScreen })
	local inner = BS.PanelSize.X - 2 * BS.Pad
	local y = BS.Pad
	local function label(text: string)
		UIStyle.kitText({ Name = text, Text = text, TextSize = K.Text.Small, Color = KC.Secondary, XAlign = LEFT, Size = UDim2.fromOffset(inner, 14), Position = UDim2.fromOffset(BS.Pad, y), Parent = panel })
		y += 14 + BS.LabelGap
	end

	label("PLAYSTYLE")
	if species.Strength then
		for _, item in { { "Up", species.Strength, C.Green }, { "Down", species.Weakness, C.Grey } } do
			UIStyle.lineIcon(item[1], { Color = item[3], Size = UDim2.fromOffset(BS.LineIcon, BS.LineIcon), Position = UDim2.fromOffset(BS.Pad, y + 1), Parent = panel })
			fitted(UIStyle.kitText({ Text = item[2], TextSize = K.Text.Panel, XAlign = LEFT, Size = UDim2.fromOffset(inner - BS.LineIcon - 6, 18), Position = UDim2.fromOffset(BS.Pad + BS.LineIcon + 6, y), Parent = panel }))
			y += 24
		end
	else
		UIStyle.kitText({ Name = "NoAbility", Text = BS.NoAbility, TextSize = K.Text.Small, XAlign = LEFT, Wrapped = true, Size = UDim2.fromOffset(inner, 32), Position = UDim2.fromOffset(BS.Pad, y), Parent = panel })
		y += 36
	end
	divider(panel, BS.Pad, y + 4, inner, BS.DividerTransparency)
	y += 14

	-- Looks belong to the bird's owner, not the species: one picker per slot (< swatch >). Tap an owned one to wear it;
	-- a locked one says what unlocks it (a pass, or Feathers in the Shop).
	local column = math.floor(inner / #LOOKS)
	for index, look in LOOKS do
		lookPicker(panel, look, BS.Pad + (index - 1) * column, y, column)
	end
	y += 14 + BS.LabelGap + BS.LookSwatch + 2 + BS.LookStatus + 8

	if not owns(state.Species, species) then
		divider(panel, BS.Pad, y, inner, BS.DividerTransparency)
		y += 10
		UIStyle.kitText({ Name = "Unlock", Text = "Feathers to unlock", TextSize = K.Text.Panel, XAlign = LEFT, Size = UDim2.fromOffset(inner, 18), Position = UDim2.fromOffset(BS.Pad, y), Parent = panel })
		local have = box(panel, "Have", UDim2.fromOffset(inner / 2, 18), UDim2.fromOffset(BS.Pad + inner, y), Vector2.new(1, 0))
		local haveList = priceRow(have, species.Price, BS.StatusIcon, K.Text.Small, false)
		haveList.HorizontalAlignment = Enum.HorizontalAlignment.Right
		have.Price.Text = string.format("%s / %s", commas(math.min(state.Feathers, species.Price)), commas(species.Price))
		y += 24
		local fill = kitBar(panel, UDim2.fromOffset(inner, L.XpBar), UDim2.fromOffset(BS.Pad, y))
		fill.Size = UDim2.fromScale(math.clamp(state.Feathers / math.max(1, species.Price), 0, 1), 1)
		y += 10
		local short = species.Price - state.Feathers
		UIStyle.kitText({ Name = "Earn", Text = if short > 0 then string.format(BS.EarnText, short) else BS.EnoughText, TextSize = K.Text.Small, Color = KC.Secondary, XAlign = LEFT, Wrapped = true, Size = UDim2.fromOffset(inner, 30), Position = UDim2.fromOffset(BS.Pad, y), Parent = panel })
	end

	speciesButton(panel, species, height - BS.Pad - BS.ButtonHeight, inner)
end

local function renderBird()
	for _, child in birdScreen:GetChildren() do
		child:Destroy()
	end
	local species = find(Config.Species, viewed or state.Species.Selected) or Config.Species[1]
	for index, item in Config.Species do
		speciesCard(item, (index - 1) * (BS.CardSize.Y + BS.CardGap), item == species)
	end
	local view = gui.AbsoluteSize / uiScale.Scale
	detailPanel(species, math.floor(math.min(BS.PanelSize.Y, view.Y - S.ContentTop - L.Margin)))
	-- The portrait, its shadow and the name under it, as one block centred between the cards and the panel.
	local gapLeft = L.Margin + BS.CardSize.X
	local gapWidth = view.X - L.Margin - BS.PanelSize.X - gapLeft
	local height = view.Y - S.ContentTop - L.Margin
	local size = math.max(0, math.min(BS.Preview, height - BS.ShadowHeight - BS.NamesHeight, gapWidth - 2 * L.Gap))
	local preview = box(birdScreen, "Preview", UDim2.fromOffset(gapWidth, size + BS.ShadowHeight + BS.NamesHeight), UDim2.fromOffset(gapLeft, math.max(0, (height - size - BS.ShadowHeight - BS.NamesHeight) / 2)))
	local shadow = box(preview, "Shadow", UDim2.fromOffset(size * BS.ShadowWidth, BS.ShadowHeight), UDim2.new(0.5, 0, 0, size), Vector2.new(0.5, 0.5))
	shadow.BackgroundColor3 = BS.ShadowColor
	shadow.BackgroundTransparency = 0
	local oval = Instance.new("UICorner")
	oval.CornerRadius = UDim.new(0.5, 0)
	oval.Parent = shadow
	local fade = Instance.new("UIGradient") -- darkest in the middle, fading out at the ends
	fade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, BS.ShadowEdge), NumberSequenceKeypoint.new(0.5, BS.ShadowTransparency), NumberSequenceKeypoint.new(1, BS.ShadowEdge) })
	fade.Parent = shadow
	UIStyle.icon({ Name = "Portrait", Image = K.Images[species.Portrait or "Bird"], Size = UDim2.fromOffset(size, size), Position = UDim2.new(0.5, 0, 0, 0), AnchorPoint = Vector2.new(0.5, 0), Parent = preview }).ZIndex = 2
	local names = box(preview, "Names", UDim2.new(1, 0, 0, BS.NamesHeight), UDim2.new(0, 0, 1, 0), Vector2.new(0, 1))
	fitted(UIStyle.kitText({ Name = "Species", Text = string.upper(species.Name), TextSize = K.Text.Title, Size = UDim2.new(1, 0, 0, 28), Parent = names }))
	fitted(UIStyle.kitText({ Name = "Tagline", Text = species.Tagline or "", TextSize = K.Text.Panel, Color = C.Cream, Size = UDim2.new(1, 0, 0, 18), Position = UDim2.fromOffset(0, 30), Parent = names }))
end
RENDER.Bird = renderBird

-- Skills (Menu Screens section 6): a row per branch, its nodes on a track, the detail panel on the right. Tap a node
-- to view it; LEARN buys the viewed node (the server checks the node before it and the free points). Rebuilt by render().
local SK = S.Skills
local skillScreen = box(sheet, "SkillScreen", UDim2.new(1, 0, 1, -S.ContentTop), UDim2.fromOffset(0, S.ContentTop))
skillScreen.Interactable = true -- the nodes, LEARN and Reset take presses

local function ring(parent: GuiObject, color: Color3, thickness: number, transparency: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border -- on a TextButton the default rings its (empty) text
	stroke.Parent = parent
end

-- Owned; Open (can learn now); Next (the node before it is owned, but too few points are free); Locked.
local function nodeStatus(node, free: number): string
	if table.find(state.Skills, node.Id) then
		return "Owned"
	elseif node.Prev and not table.find(state.Skills, node.Prev) then
		return "Locked"
	end
	return if free >= node.Cost then "Open" else "Next"
end

local function skillNode(branch, index: number, center: Vector2, status: string, isViewed: boolean)
	local node = branch.Nodes[index]
	local diameter = if index == #branch.Nodes then SK.BigNode else SK.Node
	local spot = UDim2.fromOffset(center.X, center.Y)
	local middle, anchor = UDim2.fromScale(0.5, 0.5), Vector2.new(0.5, 0.5)
	if isViewed then
		local glow = circle(skillScreen, "Glow", diameter + SK.Glow, C.Yellow)
		glow.BackgroundTransparency = SK.GlowTransparency
		glow.Position, glow.AnchorPoint, glow.ZIndex = spot, anchor, 2
	end
	local dot = Instance.new("TextButton")
	dot.Name = node.Id
	dot.Text = ""
	dot.AutoButtonColor = false
	dot.BorderSizePixel = 0
	dot.BackgroundColor3 = if status == "Owned" then SK.Colors[branch.Id] else KC.Navy
	dot.Size = UDim2.fromOffset(diameter, diameter)
	dot.Position, dot.AnchorPoint, dot.ZIndex = spot, anchor, 3
	dot.Parent = skillScreen
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = dot
	local lit = status == "Owned" or status == "Open"
	ring(dot, if status == "Owned" then C.White elseif lit then C.Yellow else KC.Outline, SK.Ring, if lit then 0 else SK.LockedRing)
	dot.Activated:Connect(function()
		viewed = node.Id
		render()
	end)
	if index == #branch.Nodes then
		local star = UIStyle.icon({ Image = K.Images.Star, Size = UDim2.fromOffset(SK.StarIcon, SK.StarIcon), Position = middle, AnchorPoint = anchor, Parent = dot })
		if not lit then
			star.ImageColor3 = C.Grey
			star.ImageTransparency = SK.LockedStar
		end
	elseif status == "Owned" then
		UIStyle.lineIcon("Tick", { Color = KC.NavyLip, Size = UDim2.fromOffset(SK.TickIcon, SK.TickIcon), Position = middle, AnchorPoint = anchor, Parent = dot })
	elseif status == "Locked" then
		UIStyle.icon({ Image = K.Images.GlyphLock, Size = UDim2.fromOffset(SK.LockIcon, SK.LockIcon), Position = middle, AnchorPoint = anchor, Parent = dot })
	else
		UIStyle.kitText({ Name = "Number", Text = tostring(index), TextSize = K.Text.Button, Color = if lit then C.Yellow else KC.Secondary, Parent = dot })
	end
end

-- A line of the track, from one node centre to the next (or the whole row), behind the nodes.
local function trackLine(from: Vector2, length: number, color: Color3)
	local line = circle(skillScreen, "Track", 0, color)
	line.Size = UDim2.fromOffset(length, SK.Track)
	line.Position = UDim2.fromOffset(from.X, from.Y)
	line.AnchorPoint = Vector2.new(0, 0.5)
	line.ZIndex = 1
end

-- The main button: LEARN for a node that can be learned now; otherwise LEARNED or why not, dimmed.
local function learnButton(panel: Instance, node, prev, status: string, y: number, width: number)
	local piece = if status == "Owned" then "Green" elseif status == "Open" then "Yellow" else "Navy"
	local main = UIStyle.slice({ Name = "Learn", Piece = piece, Button = status == "Open", SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(width, SK.ButtonHeight), Position = UDim2.fromOffset(SK.Pad, y), Parent = panel })
	local line = box(main, "Line", UDim2.fromScale(1, 1), UDim2.fromOffset(0, -L.LipShift))
	if status == "Open" then
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(0, 6)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = line
		for order, part in { { "LEARN", K.Text.Button }, { string.format("· %d point%s", node.Cost, if node.Cost == 1 then "" else "s"), K.Text.Small } } do
			local label = UIStyle.kitText({ Name = "Label", Text = part[1], TextSize = part[2], Dark = true, Size = UDim2.fromOffset(0, 22), LayoutOrder = order, Parent = line })
			label.AutomaticSize = Enum.AutomaticSize.X
		end
		main.Activated:Connect(function()
			send("BuyNode", node.Id)
		end)
		return
	end
	local text = if status == "Owned" then SK.LearnedText elseif status == "Next" then string.format(SK.NoPointText, node.Cost, if node.Cost == 1 then "" else "s") else string.format(SK.NeedText, prev.Name)
	fitted(UIStyle.kitText({ Name = "Label", Text = text, TextSize = if status == "Owned" then K.Text.Button else K.Text.Panel, Size = UDim2.new(1, -2 * SK.Pad, 1, 0), Position = UDim2.fromOffset(SK.Pad, 0), Parent = line }))
	if status ~= "Owned" then
		dimmer(main).Visible = true
	end
end

local function skillPanel(branch, index: number, status: string, free: number, x: number, size: Vector2)
	local node = branch.Nodes[index]
	local panel = UIStyle.slice({ Name = "Detail", Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(size.X, size.Y), Position = UDim2.fromOffset(x, 0), Parent = skillScreen })
	local inner = size.X - 2 * SK.Pad
	local y = SK.Pad
	UIStyle.kitText({ Name = "Heading", Text = "SKILL POINTS", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = LEFT, Size = UDim2.fromOffset(inner / 2, 22), Position = UDim2.fromOffset(SK.Pad, y), Parent = panel })
	local points = box(panel, "Points", UDim2.fromOffset(inner / 2, 22), UDim2.fromOffset(SK.Pad + inner, y), Vector2.new(1, 0))
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Right
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 4)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = points
	UIStyle.icon({ Image = K.Images.Skills, Size = UDim2.fromOffset(20, 20), LayoutOrder = 1, Parent = points })
	local count = UIStyle.kitText({ Name = "Free", Text = string.format("%d free", math.max(0, free)), TextSize = K.Text.Button, Size = UDim2.fromOffset(0, 22), LayoutOrder = 2, Parent = points })
	count.AutomaticSize = Enum.AutomaticSize.X
	y += 26
	fitted(UIStyle.kitText({ Name = "Spent", Text = string.format(SK.SpentText, Config.pointsSpent(state.Skills), P.PointsPerLevel, P.PointLevels), TextSize = K.Text.Small, XAlign = LEFT, Size = UDim2.fromOffset(inner, 14), Position = UDim2.fromOffset(SK.Pad, y), Parent = panel }))
	y += 24
	divider(panel, SK.Pad, y, inner, SK.DividerTransparency)
	y += 12

	UIStyle.icon({ Image = K.Images["Branch" .. branch.Id], Size = UDim2.fromOffset(SK.NodeIcon, SK.NodeIcon), Position = UDim2.fromOffset(SK.Pad, y), Parent = panel })
	local left = SK.Pad + SK.NodeIcon + 8
	fitted(UIStyle.kitText({ Name = "Name", Text = string.upper(node.Name), TextSize = K.Text.Button, XAlign = LEFT, Size = UDim2.fromOffset(inner - SK.NodeIcon - 8, 20), Position = UDim2.fromOffset(left, y), Parent = panel }))
	UIStyle.kitText({ Name = "Branch", Text = string.format("%s · %d of %d", branch.Name, index, #branch.Nodes), TextSize = K.Text.Panel, Color = SK.Colors[branch.Id], XAlign = LEFT, Size = UDim2.fromOffset(inner - SK.NodeIcon - 8, 16), Position = UDim2.fromOffset(left, y + 21), Parent = panel })
	y += SK.NodeIcon + 10
	local effect = UIStyle.kitText({ Name = "Effect", Text = string.format(node.Description, node.Value, node.Value), TextSize = K.Text.Panel, XAlign = LEFT, Wrapped = true, Size = UDim2.fromOffset(inner, 54), Position = UDim2.fromOffset(SK.Pad, y), Parent = panel })
	effect.TextYAlignment = Enum.TextYAlignment.Top
	y += 58
	local nextNode = branch.Nodes[index + 1]
	UIStyle.kitText({ Name = "Next", Text = if nextNode then string.format(SK.NextText, nextNode.Name) else SK.LastText, TextSize = K.Text.Small, Color = KC.Secondary, XAlign = LEFT, Size = UDim2.fromOffset(inner, 14), Position = UDim2.fromOffset(SK.Pad, y), Parent = panel })

	local bottom = size.Y - SK.Pad - SK.ResetHeight
	learnButton(panel, node, branch.Nodes[index - 1], status, bottom - 4 - SK.ButtonHeight, inner)
	local reset = Instance.new("TextButton")
	reset.Name = "Reset"
	reset.Text = ""
	reset.BackgroundTransparency = 1
	reset.Size = UDim2.fromOffset(inner, SK.ResetHeight)
	reset.Position = UDim2.fromOffset(SK.Pad, bottom)
	reset.Parent = panel
	local resetText = UIStyle.kitText({ Name = "Label", Text = "<u>" .. SK.ResetText .. "</u>", TextSize = K.Text.Small, Color = KC.Secondary, Parent = reset })
	resetText.RichText = true
	reset.Activated:Connect(function()
		send("ResetSkills")
	end)
end

local function renderSkills()
	for _, child in skillScreen:GetChildren() do
		child:Destroy()
	end
	local free = Config.skillPoints(state.Level) - Config.pointsSpent(state.Skills)
	local view = gui.AbsoluteSize / uiScale.Scale
	local count = #Config.Skills[1].Nodes -- every branch has the same number of nodes
	local ends = (SK.Node + SK.BigNode) / 2 -- the first node's left half and the star's right half
	local spare = view.X - 2 * L.Margin - SK.LabelWidth - ends - SK.TreeGap -- for the gaps between nodes and the panel
	local panelWidth = math.floor(math.clamp(spare - (count - 1) * SK.NodeGapMin, SK.PanelMin, SK.PanelSize.X))
	local gap = math.min(SK.NodeGap, (spare - panelWidth) / (count - 1))
	local treeWidth = SK.LabelWidth + ends + (count - 1) * gap
	local panelX = view.X - L.Margin - panelWidth
	local height = view.Y - S.ContentTop - L.Margin
	local panelHeight = math.floor(math.min(SK.PanelSize.Y, height))
	local block = math.max(panelHeight, 2 * SK.RowFirst + (#Config.Skills - 1) * SK.RowGap)
	skillScreen.Position = UDim2.fromOffset(0, S.ContentTop + math.max(0, math.floor((height - block) / 2))) -- centred down a tall screen
	local x0 = L.Margin + math.max(0, math.floor((panelX - SK.TreeGap - L.Margin - treeWidth) / 2)) -- centred left of the panel

	-- The viewed node: the one tapped, else the first one that can be learned next.
	local viewedNode = Config.SkillNodes[viewed or ""]
	if not viewedNode then
		for _, branch in ipairs(Config.Skills) do
			for _, node in branch.Nodes do
				if not viewedNode and nodeStatus(node, free) ~= "Owned" and nodeStatus(node, free) ~= "Locked" then
					viewedNode = node
				end
			end
		end
	end
	viewedNode = viewedNode or Config.Skills[1].Nodes[1]

	for row, branch in ipairs(Config.Skills) do
		local y = SK.RowFirst + (row - 1) * SK.RowGap
		local owned = 0
		for _, node in branch.Nodes do
			owned += if table.find(state.Skills, node.Id) then 1 else 0
		end
		UIStyle.icon({ Image = K.Images["Branch" .. branch.Id], Size = UDim2.fromOffset(SK.BranchIcon, SK.BranchIcon), Position = UDim2.fromOffset(x0, y), AnchorPoint = Vector2.new(0, 0.5), Parent = skillScreen })
		local textLeft = x0 + SK.BranchIcon + 8
		local textWidth = SK.LabelWidth - SK.BranchIcon - 12
		fitted(UIStyle.kitText({ Name = branch.Id, Text = branch.Name, TextSize = K.Text.Panel, XAlign = LEFT, Size = UDim2.fromOffset(textWidth, 18), Position = UDim2.fromOffset(textLeft, y - 18), Parent = skillScreen }))
		UIStyle.kitText({ Name = branch.Id .. "Count", Text = string.format("%d of %d", owned, #branch.Nodes), TextSize = K.Text.Small, Color = KC.Secondary, XAlign = LEFT, Size = UDim2.fromOffset(textWidth, 14), Position = UDim2.fromOffset(textLeft, y + 1), Parent = skillScreen })

		local first = x0 + SK.LabelWidth + SK.Node / 2
		trackLine(Vector2.new(first, y), (count - 1) * gap, KC.Track)
		for index, node in branch.Nodes do
			local status = nodeStatus(node, free)
			local center = Vector2.new(first + (index - 1) * gap, y)
			if status == "Owned" and index < count then
				trackLine(center, gap, SK.Colors[branch.Id]) -- lit from an owned node towards the next
			end
			skillNode(branch, index, center, status, node == viewedNode)
			if node == viewedNode then
				skillPanel(branch, index, status, free, panelX, Vector2.new(panelWidth, panelHeight))
			end
		end
	end
end
RENDER.Skills = renderSkills

-- Shop (Menu Screens section 5): jump tabs down the left, one scrolling page of sections from Config.Shop on the right.
-- A tab tap scrolls to its section; scrolling by hand moves the highlight. Feather items send BuySpecies or
-- BuyCosmetic; Robux items stay disabled until their products exist. Rebuilt by render(), keeping the scroll.
local SH = S.Shop
local shopScreen = box(sheet, "ShopScreen", UDim2.new(1, 0, 1, -S.ContentTop), UDim2.fromOffset(0, S.ContentTop))
shopScreen.Interactable = true -- the tabs and price buttons take presses
local fairness = fitted(UIStyle.kitText({ Name = "Fairness", Text = SH.Fairness, TextSize = K.Text.Small, Color = KC.Secondary, XAlign = LEFT, Wrapped = true, Parent = sheet })) -- placed by arrange()
fairness.Visible = false

-- What each Config list sells through: the progress slot that owns it, the buy action, the word for the one in use.
local SHOP_KINDS = {
	Species = { List = Config.Species, Slot = "Species", Buy = "BuySpecies", Using = "Selected" },
	Cosmetics = { List = Config.Cosmetics, Slot = "Cosmetics", Buy = "BuyCosmetic", Using = "Equipped" },
}

-- A section's items: { Kind, Item }, Kind nil for a Robux item.
local function shopEntries(section)
	local list = {}
	if section.Products then
		for _, key in Config.Products.Order do
			table.insert(list, { Kind = "Product", Key = key, Item = Config.Products[key] })
		end
	end
	if section.From then
		for _, item in SHOP_KINDS[section.From].List do
			table.insert(list, { Kind = section.From, Item = item })
		end
	end
	for _, entry in section.Items or {} do
		if type(entry) == "table" then
			table.insert(list, { Item = entry })
			continue
		end
		local kind, id = string.match(entry, "^(%w+)%.(%w+)$")
		local item = SHOP_KINDS[kind] and find(SHOP_KINDS[kind].List, id)
		if item then
			table.insert(list, { Kind = kind, Item = item })
		else
			warn("[FlockHeist] Config.Shop: no item " .. tostring(entry))
		end
	end
	return list
end

-- Robux prices, read from Roblox once per key (never typed in Config). nil while loading or when the read failed.
local prices = {}
local function priceOf(key: string): number?
	local product = Config.Products[key]
	if prices[key] == nil and product.Id ~= 0 then
		prices[key] = false -- asked
		task.spawn(function()
			local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, product.Id, if product.Kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product)
			if ok and info and info.PriceInRobux then
				prices[key] = info.PriceInRobux
				if tab == "Shop" then
					render()
				end
			else
				prices[key] = nil -- try again on the next draw
			end
		end)
	end
	return prices[key] or nil
end

-- A Robux card's lower half: what it gives, then Owned, Coming soon (Id 0) or the price button (the server prompts).
local function productCard(card: Instance, art: GuiObject, key: string, product, inner: number, priceY: number)
	local text = product.Text
	local left = SH.CardPad + SH.ProductArt + 4
	art.Size = UDim2.fromOffset(SH.ProductArt, SH.ProductArt)
	art.Position, art.AnchorPoint = UDim2.fromOffset(SH.CardPad, SH.CardPad), Vector2.zero
	local name = card:FindFirstChild("Name")
	name.Size = UDim2.fromOffset(inner - left + SH.CardPad, 18)
	name.Position = UDim2.fromOffset(left, SH.CardPad)
	name.TextXAlignment = LEFT
	if key == "FeastForAll" then
		text ..= "\n" .. string.format(SH.FeastsText, if state.Shop then state.Shop.Feasts else 0)
	end
	local aboutTop = SH.CardPad + 20
	local about = UIStyle.kitText({ Name = "About", Text = text, TextSize = K.Text.Small, Color = KC.Secondary, XAlign = LEFT, Size = UDim2.fromOffset(inner - left + SH.CardPad, priceY - aboutTop - 4), Position = UDim2.fromOffset(left, aboutTop), Parent = card })
	about.TextYAlignment = Enum.TextYAlignment.Top
	about.TextWrapped = true
	about.TextScaled = true
	local ownedPass = product.Kind == "Pass" and state.Shop ~= nil and state.Shop.Owned[key] == true
	local ready = product.Id ~= 0 and not ownedPass
	local price = UIStyle.slice({ Name = "Price", Piece = if ready then "Yellow" else "Navy", Button = ready, SliceScale = K.SliceScale.Small, Size = UDim2.fromOffset(inner, SH.PriceHeight), Position = UDim2.fromOffset(SH.CardPad, priceY), Parent = card })
	local robux = if ready then priceOf(key) else nil
	local label = if ownedPass then SH.OwnedText elseif product.Id == 0 then SH.SoonText elseif robux then SH.Robux .. " " .. commas(robux) else "..."
	UIStyle.kitText({ Name = "Label", Text = label, TextSize = K.Text.Panel, Dark = ready, Color = if ownedPass then C.Green else nil, Size = UDim2.new(1, 0, 1, -L.LipShift), Parent = price })
	if ready then
		price.Activated:Connect(function()
			send("BuyProduct", key)
		end)
	elseif product.Id == 0 then
		dimmer(price).Visible = true
	end
end

local function shopCard(page: Instance, entry, x: number, y: number, width: number)
	local item, kind = entry.Item, SHOP_KINDS[entry.Kind]
	local card = UIStyle.slice({ Name = entry.Key or item.Id, Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(width, SH.CardSize.Y), Position = UDim2.fromOffset(x, y), Parent = page })
	local image = if entry.Kind == "Species" then K.Images[item.Portrait or "Bird"] elseif entry.Kind == "Cosmetics" then K.Images.Collar else K.Images[item.Icon]
	local art = UIStyle.icon({ Image = image, Size = UDim2.fromOffset(SH.Art, SH.Art), Position = UDim2.new(0.5, 0, 0, SH.CardPad), AnchorPoint = Vector2.new(0.5, 0), Parent = card })
	if entry.Kind == "Cosmetics" then
		art.ImageColor3 = item.Color or Config.Bird.Colors.Neck -- the white collar, tinted
	end
	local inner = width - 2 * SH.CardPad
	fitted(UIStyle.kitText({ Name = "Name", Text = item.Name, TextSize = K.Text.Panel, Size = UDim2.fromOffset(inner, 18), Position = UDim2.fromOffset(SH.CardPad, SH.CardPad + SH.Art + 2), Parent = card }))
	local priceY = SH.CardSize.Y - SH.CardPad - SH.PriceHeight

	if entry.Kind == "Product" then
		productCard(card, art, entry.Key, item, inner, priceY)
		return
	end
	if item.Soon then -- a preview: its feature is not built, so no price and no button
		local tag = UIStyle.slice({ Name = "Soon", Piece = "Tag", SliceScale = K.SliceScale.Small, Size = UDim2.fromOffset(math.min(inner, SH.TagSize.X), SH.TagSize.Y), Position = UDim2.new(0.5, 0, 0, priceY + (SH.PriceHeight - SH.TagSize.Y) / 2), AnchorPoint = Vector2.new(0.5, 0), Parent = card })
		fitted(UIStyle.kitText({ Name = "Label", Text = SH.TagText, TextSize = K.Text.Small, Dark = true, Size = UDim2.new(0.8, -6, 1, 0), Position = UDim2.fromOffset(6, 0), Parent = tag })) -- clear of the notch on the right
		return
	end
	if kind and owns(state[kind.Slot], item) then
		local line = box(card, "Owned", UDim2.fromOffset(inner, SH.PriceHeight), UDim2.fromOffset(SH.CardPad, priceY))
		local list = Instance.new("UIListLayout")
		list.FillDirection = Enum.FillDirection.Horizontal
		list.HorizontalAlignment = Enum.HorizontalAlignment.Center
		list.VerticalAlignment = Enum.VerticalAlignment.Center
		list.Padding = UDim.new(0, 4)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = line
		UIStyle.icon({ Image = K.Images.BadgeOwned, Size = UDim2.fromOffset(SH.OwnedIcon, SH.OwnedIcon), LayoutOrder = 1, Parent = line })
		local word = UIStyle.kitText({ Name = "Label", Text = if state[kind.Slot].Selected == item.Id then kind.Using else "Owned", TextSize = K.Text.Panel, Color = C.Green, Size = UDim2.fromOffset(0, 18), LayoutOrder = 2, Parent = line })
		word.AutomaticSize = Enum.AutomaticSize.X
		return
	end
	if item.Product then -- a pass item not owned: says which pass, cannot be bought here
		local pass = UIStyle.slice({ Name = "Price", Piece = "Navy", SliceScale = K.SliceScale.Small, Size = UDim2.fromOffset(inner, SH.PriceHeight), Position = UDim2.fromOffset(SH.CardPad, priceY), Parent = card })
		fitted(UIStyle.kitText({ Name = "Pass", Text = Config.Products[item.Product].Name, TextSize = K.Text.Small, Size = UDim2.new(1, -8, 1, -L.LipShift), Position = UDim2.fromOffset(4, 0), Parent = pass }))
		return
	end
	local afford = kind ~= nil and state.Feathers >= item.Price
	local price = UIStyle.slice({ Name = "Price", Piece = if afford then "Yellow" else "Navy", Button = afford, SliceScale = K.SliceScale.Small, Size = UDim2.fromOffset(inner, SH.PriceHeight), Position = UDim2.fromOffset(SH.CardPad, priceY), Parent = card })
	local line = box(price, "Line", UDim2.fromScale(1, 1), UDim2.fromOffset(0, -L.LipShift / 2))
	if kind then
		priceRow(line, item.Price, SH.PriceIcon, K.Text.Panel, false, afford).HorizontalAlignment = Enum.HorizontalAlignment.Center
	else
		UIStyle.kitText({ Name = "Price", Text = SH.Robux .. " " .. commas(item.Robux), TextSize = K.Text.Panel, Parent = line })
	end
	if afford then
		price.Activated:Connect(function()
			send(kind.Buy, item.Id)
		end)
	else
		dimmer(price).Visible = true -- not enough Feathers, or a Robux item with no product yet
	end
end

-- Icon, title and a thin line to the right edge.
local function sectionHeader(page: Instance, section, y: number, width: number)
	local line = box(page, section.Id, UDim2.fromOffset(width, SH.HeaderHeight), UDim2.fromOffset(0, y))
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = line
	UIStyle.icon({ Image = K.Images[section.Icon], Size = UDim2.fromOffset(SH.HeaderIcon, SH.HeaderIcon), LayoutOrder = 1, Parent = line })
	local heading = UIStyle.kitText({ Name = "Title", Text = section.Title, TextSize = K.Text.Button, Size = UDim2.fromOffset(0, 22), LayoutOrder = 2, Parent = line })
	heading.AutomaticSize = Enum.AutomaticSize.X
	local rule = box(line, "Line", UDim2.fromOffset(0, 1), UDim2.new())
	rule.BackgroundColor3 = KC.Outline
	rule.BackgroundTransparency = SH.LineTransparency
	rule.BorderSizePixel = 0
	rule.LayoutOrder = 3
	local flex = Instance.new("UIFlexItem")
	flex.FlexMode = Enum.UIFlexMode.Fill
	flex.Parent = rule
end

local function renderShop()
	for _, child in shopScreen:GetChildren() do
		child:Destroy()
	end
	local view = gui.AbsoluteSize / uiScale.Scale
	local height = view.Y - S.ContentTop - L.Margin
	local sections, entries = {}, {}
	for _, section in Config.Shop.Sections do
		local list = shopEntries(section)
		if #list > 0 then -- an empty section is hidden, and so is its tab
			table.insert(sections, section)
			entries[section] = list
		end
	end

	local pageX = L.Margin + SH.TabSize.X + SH.PageGap
	local page = Instance.new("ScrollingFrame")
	page.Name = "Page"
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.Size = UDim2.fromOffset(view.X - pageX - L.Margin, height)
	page.Position = UDim2.fromOffset(pageX, 0)
	page.ScrollingDirection = Enum.ScrollingDirection.Y
	page.ScrollBarThickness = SH.ScrollBar
	page.ScrollBarImageColor3 = KC.Outline
	page.Parent = shopScreen
	local width = view.X - pageX - L.Margin - SH.ScrollBar - SH.CardGap
	local columns = math.max(1, math.floor((width + SH.CardGap) / (SH.CardSize.X + SH.CardGap)))
	local cardWidth = math.floor((width - (columns - 1) * SH.CardGap) / columns)
	local tops = {}
	local y = 0
	for _, section in sections do
		tops[section] = y
		sectionHeader(page, section, y, width)
		y += SH.HeaderHeight + SH.HeaderGap
		for index, entry in entries[section] do
			local column, line = (index - 1) % columns, (index - 1) // columns
			shopCard(page, entry, column * (cardWidth + SH.CardGap), y + line * (SH.CardSize.Y + SH.CardGap), cardWidth)
		end
		y += math.ceil(#entries[section] / columns) * (SH.CardSize.Y + SH.CardGap) - SH.CardGap + SH.SectionGap
	end
	local canvas = math.max(0, y - SH.SectionGap)
	page.CanvasSize = UDim2.fromOffset(0, canvas)
	local bottom = math.max(0, canvas - height) -- the furthest the page scrolls

	-- The highlighted tab: the section at the top of the view, or the last one once the page cannot scroll further.
	local function sectionAt(scroll: number)
		if bottom > 0 and scroll >= bottom - 1 then
			return sections[#sections]
		end
		local found = sections[1]
		for _, section in sections do
			if tops[section] <= scroll + SH.HeaderHeight then
				found = section
			end
		end
		return found
	end
	-- Tabs keep the full touch height; on a short screen the tab list scrolls.
	local tabHeight = SH.TabSize.Y
	local column = Instance.new("ScrollingFrame")
	column.Name = "Tabs"
	column.BackgroundTransparency = 1
	column.BorderSizePixel = 0
	column.Size = UDim2.fromOffset(SH.TabSize.X, height)
	column.Position = UDim2.fromOffset(L.Margin, 0)
	column.ScrollingDirection = Enum.ScrollingDirection.Y
	column.ScrollBarThickness = 0 -- the tabs fill the column's width; a drag scrolls it
	column.CanvasSize = UDim2.fromOffset(0, #sections * (tabHeight + SH.TabGap) - SH.TabGap)
	column.Parent = shopScreen
	local tweening = false
	local tabs = {}
	-- Relights the tabs in place: rebuilding them on every scroll step reloaded their images and flickered.
	local function lightTabs()
		for id, tab in tabs do
			local on = id == shopTab
			UIStyle.setPiece(tab, if on then "Yellow" else "Navy")
			local label = tab:FindFirstChild("Label") :: TextLabel
			label.TextColor3 = if on then KC.OnButton else UIStyle.Colors.White
			local lip = label:FindFirstChildOfClass("UIStroke") :: UIStroke
			lip.Enabled = not on
			if on then -- a short screen: scroll the tab list so the lit tab shows (CanvasPosition is in pixels)
				local top, scale = tab.Position.Y.Offset, uiScale.Scale
				local view = column.AbsoluteSize.Y / scale
				local scroll = column.CanvasPosition.Y / scale
				if top < scroll or top + tabHeight > scroll + view then
					column.CanvasPosition = Vector2.new(0, math.clamp(top + tabHeight - view, 0, top) * scale)
				end
			end
		end
	end
	local function jump(section)
		shopTab = section.Id
		lightTabs()
		tweening = true
		local tween = TweenService:Create(page, TweenInfo.new(SH.ScrollSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CanvasPosition = Vector2.new(0, math.min(tops[section], bottom) * uiScale.Scale) })
		tween.Completed:Connect(function()
			tweening = false
		end)
		tween:Play()
	end
	for index, section in sections do
		local item = UIStyle.slice({ Name = section.Id, Piece = "Navy", Button = true, SliceScale = K.SliceScale.Small, Size = UDim2.fromOffset(SH.TabSize.X, tabHeight), Position = UDim2.fromOffset(0, (index - 1) * (tabHeight + SH.TabGap)), Parent = column })
		UIStyle.icon({ Image = K.Images[section.Icon], Size = UDim2.fromOffset(SH.TabIcon, SH.TabIcon), Position = UDim2.new(0, 8, 0.5, -L.LipShift / 2), AnchorPoint = Vector2.new(0, 0.5), Parent = item })
		local left = 8 + SH.TabIcon + 6
		fitted(UIStyle.kitText({ Name = "Label", Text = section.Tab or section.Id, TextSize = K.Text.Small, XAlign = LEFT, Size = UDim2.new(1, -left - 6, 1, -L.LipShift), Position = UDim2.fromOffset(left, 0), Parent = item }))
		item.Activated:Connect(function()
			jump(section)
		end)
		tabs[section.Id] = item
	end

	-- CanvasPosition is in pixels, which the UIScale grows; tops, bottom and shopY are in points.
	page.CanvasPosition = Vector2.new(0, math.min(shopY, bottom) * uiScale.Scale) -- a purchase redraws the page where it was
	-- A tapped tab stays lit while the page is still where its tap left it (a purchase redraw); otherwise (opening,
	-- a resize) the section at the top is.
	local kept = shopTab and find(sections, shopTab)
	if not (kept and math.abs(math.min(tops[kept], bottom) - math.min(shopY, bottom)) < 1) then
		shopTab = sectionAt(math.min(shopY, bottom)).Id
	end
	lightTabs()
	page:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		shopY = page.CanvasPosition.Y / uiScale.Scale
		local here = sectionAt(shopY)
		if not tweening and here.Id ~= shopTab then -- by hand
			shopTab = here.Id
			lightTabs()
		end
	end)
end
RENDER.Shop = renderShop
local OWN_SCREENS = { Quests = questScreen, Bird = birdScreen, Skills = skillScreen, Shop = shopScreen } -- screens with their own layout, in place of the cream panel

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
skillsButton.Visible = Config.Skills.Enabled -- off: hidden; owned nodes and points are kept
local skillsBadge, skillsCount = badge(skillsButton, "Points", L.Badge)
skillsBadge.Position = UDim2.new(1, -L.ButtonPad - L.Badge / 2, 0.5, -L.LipShift)
local recordsButton = menuButton("Records", K.Images.Records, function()
	openTab("Records")
end)
local albumButton = menuButton("Album", K.Images.Ribbon, function()
	local album = player.PlayerGui:FindFirstChild("FlockHeistAlbum") -- MatchClient's album panel, over the menu
	local open = album and album:FindFirstChild("Open")
	if open then
		open:Fire() -- MatchClient sends first_album_open
	end
end)
local inviteButton = menuButton("Invite", K.Images.Invite, function()
	task.spawn(function()
		local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
		if ok and can then
			pcall(SocialService.PromptGameInvite, SocialService, player)
		end
	end)
end)
-- Settings (Kit guide section 7): a square navy button, top right, over SettingsClient's panel.
local settingsButton = UIStyle.slice({ Name = "Settings", Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(L.SettingsSize.X, L.SettingsSize.Y), Position = UDim2.new(1, -L.Margin, 0, L.SettingsTop), AnchorPoint = Vector2.new(1, 0), Parent = hub })
UIStyle.icon({ Image = K.Images.Settings, Size = UDim2.fromOffset(L.SettingsIcon, L.SettingsIcon), Position = UDim2.new(0.5, 0, 0.5, -L.LipShift), AnchorPoint = Vector2.new(0.5, 0.5), Parent = settingsButton })
settingsButton.Visible = Config.Settings.Enabled
settingsButton.Activated:Connect(UIStyle.openSettings)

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

-- Places everything for the screen's size: on a narrow screen the match panel moves above PLAY.
local function arrange()
	local view = gui.AbsoluteSize / uiScale.Scale
	-- The screens' header: Back just right of Roblox's buttons, the title after it, up to the chip.
	local backX = math.max(L.Margin, (GuiService.TopbarInset.Min.X - gui.AbsolutePosition.X) / uiScale.Scale + S.BackGap)
	back.Position = UDim2.fromOffset(backX, S.HeaderTop)
	local titleX = backX + S.BackSize.X + S.TitleGap
	title.Position = UDim2.fromOffset(titleX, S.HeaderTop)
	title.Size = UDim2.fromOffset(math.max(0, view.X - L.Margin - S.FeathersSize.X - S.ChipGap - S.ChipSize.X - S.ChipGap - titleX), S.BackSize.Y - 2 * L.LipShift)
	local fairnessX = titleX + S.Shop.FairnessLeft
	fairness.Position = UDim2.fromOffset(fairnessX, S.HeaderTop)
	fairness.Size = UDim2.fromOffset(math.max(0, titleX + title.Size.X.Offset - fairnessX), S.BackSize.Y - 2 * L.LipShift)

	local top = math.max(L.ProfileTop, GuiService.TopbarInset.Max.Y / uiScale.Scale + L.Gap)
	profile.Position = UDim2.fromOffset(L.Margin, top)
	-- Short screens: the gaps shrink so Skills still ends above the quests panel.
	local room = view.Y - L.Margin - L.QuestsSize.Y - L.Gap - (top + L.ProfileSize.Y) - 3 * L.ButtonSize.Y
	local squeeze = math.clamp(room / (L.ProfileToButtons + 2 * L.ButtonGap), 0, 1)
	local y = top + L.ProfileSize.Y + L.ProfileToButtons * squeeze
	for _, item in { shopButton, birdButton, skillsButton } do
		if not item.Visible then
			continue
		end
		item.Position = UDim2.fromOffset(L.Margin, math.round(y))
		y += L.ButtonSize.Y + L.ButtonGap * squeeze
	end
	recordsButton.Position = UDim2.new(1, -L.Margin, 0, L.RightTop)
	recordsButton.AnchorPoint = Vector2.new(1, 0)
	inviteButton.Position = UDim2.new(1, -L.Margin, 0, L.RightTop + L.ButtonSize.Y + L.ButtonGap)
	inviteButton.AnchorPoint = Vector2.new(1, 0)
	albumButton.Position = UDim2.new(1, -L.Margin, 0, L.RightTop + 2 * (L.ButtonSize.Y + L.ButtonGap))
	albumButton.AnchorPoint = Vector2.new(1, 0)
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
		-- The match panel now covers the column's third slot: Album goes left of Invite instead.
		albumButton.Position = UDim2.new(1, -(L.Margin + L.ButtonSize.X + L.ButtonGap), 0, L.RightTop + L.ButtonSize.Y + L.ButtonGap)
	end
	for _, dot in dots do
		dot.Parent = if wide then dotRow else nil -- too narrow for the dots: the count says it
	end
end
local function resized()
	arrange()
	if tab then
		render() -- the open screen is laid out for the old size
	end
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resized)
uiScale:GetPropertyChangedSignal("Scale"):Connect(resized) -- may change after the size, as the window resizes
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

	local free = Config.skillPoints(state.Level) - Config.pointsSpent(state.Skills)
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
	fairness.Visible = tab == "Shop"
	panel.Visible = OWN_SCREENS[tab] == nil
	for name, screen in OWN_SCREENS do
		screen.Visible = tab == name
	end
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


RunService.RenderStepped:Connect(function()
	if not gui.Enabled then
		return
	elseif tab == nil then
		refreshMatch()
	else
		local left = math.max(0, math.ceil((sharedFolder:GetAttribute("NextMatchAt") or 0) - Workspace:GetServerTimeNow()))
		chip.Visible = not running()
		chipText.Text = string.format("Next match %d:%02d", left // 60, left % 60)
		if tab == "Quests" then
			refreshTimers()
		end
	end
end)
