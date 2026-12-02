--!nonstrict
-- MenuClient (match experiment): the between-matches menu, a functional skeleton in the plain menu style
-- (UIStyle: cream panel, lipped buttons). ProgressService is the server side and checks every action.
--
--   Shows     while the server's InMenu player attribute is set (after the results; never in a first-ever
--             match). The HUD and the touch controls hide meanwhile; the bird has no character.
--   Tabs      Play (countdown, Ready or Play, daily quests), Bird (level, XP, Feathers, species, collar,
--             records), Skills (the tree, free points, Reset), Shop (species and collars for Feathers, and
--             a disabled Robux placeholder).
--   Data      the Progress remote sends the saved progress; every press goes out on the Menu remote and the
--             answer comes back as a new Progress. Lists and numbers: Config.Progress, Skills, Species,
--             Cosmetics, Quests, Shop.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local remotes = sharedFolder:WaitForChild("Remotes")
local menuRemote = remotes:WaitForChild("Menu")

local P = Config.Progress
local C = UIStyle.Colors
local T = UIStyle.TextSize
local I = UIStyle.Icons
local ROW_COLOR = Config.Menu.RowColor
local GAP = UIStyle.Size.Gap
local TABS = { "Play", "Bird", "Skills", "Shop" }

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistLobby" -- "FlockHeistMenu" is HudClient's Upgrades panel
gui.ResetOnSpawn = false
gui.DisplayOrder = 6 -- over the results (4) and banners (5); the admin panel stays on top
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
UIStyle.attachScale(gui)

local shade = Instance.new("Frame")
shade.Name = "Shade"
shade.Size = UDim2.fromScale(3, 3) -- past every edge at any UIScale
shade.Position = UDim2.fromScale(0.5, 0.5)
shade.AnchorPoint = Vector2.new(0.5, 0.5)
shade.BackgroundColor3 = C.Charcoal
shade.BackgroundTransparency = 0.25
shade.Active = true -- presses stop here
shade.Parent = gui

local panel = UIStyle.panel({ Name = "Panel", Size = UDim2.fromOffset(P.MenuWidth, P.MenuHeight), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })

local tabBar = Instance.new("Frame")
tabBar.Name = "Tabs"
tabBar.BackgroundTransparency = 1
tabBar.Position = UDim2.fromOffset(P.MenuMargin, P.MenuMargin)
tabBar.Size = UDim2.new(1, -2 * P.MenuMargin, 0, P.TabHeight)
tabBar.Parent = panel

local content = Instance.new("ScrollingFrame")
content.Name = "Content"
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.Position = UDim2.fromOffset(P.MenuMargin, P.MenuMargin + P.TabHeight + GAP)
content.Size = UDim2.new(1, -2 * P.MenuMargin, 1, -(2 * P.MenuMargin + P.TabHeight + GAP))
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
local tab = "Play"
local contentWidth = P.MenuWidth - 2 * P.MenuMargin
local countdown: TextLabel? = nil -- the Play tab's clock, updated every frame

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

local function renderPlay()
	countdown = UIStyle.label({ Name = "Countdown", TextSize = T.Heading, Parent = row(32) })
	local ready = player:GetAttribute("Ready") == true
	local holder = row(52)
	local props = { Name = "Ready", Size = UDim2.fromOffset(240, 52), Position = UDim2.fromScale(0.5, 0), AnchorPoint = Vector2.new(0.5, 0), TextSize = T.Heading, Parent = holder }
	if running() then
		props.Color, props.Text = "Yellow", "Play"
		button(props, function()
			send("Play")
		end)
	else
		props.Color, props.Text = if ready then "Green" else "Yellow", if ready then "Ready!" else "Ready"
		button(props, function()
			send("Ready")
		end)
	end

	header("Daily quests")
	for _, quest in Config.Quests do
		local done = state.Quests.Progress[quest.Id] or 0
		local box = row(40, true)
		UIStyle.label({ Text = string.format(quest.Text, quest.Goal), TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0.34, -8, 1, 0), Position = UDim2.fromOffset(8, 0), Parent = box })
		bar(box, done / quest.Goal, UDim2.new(0.3, 0, 0, P.XpBarHeight), UDim2.fromScale(0.34, 0.5))
		UIStyle.label({ Text = string.format("%d/%d", done, quest.Goal), TextSize = T.Body, Size = UDim2.fromScale(0.12, 1), Position = UDim2.fromScale(0.64, 0), Parent = box })
		local paid = state.Quests.Paid[quest.Id]
		UIStyle.label({ Text = if paid then "Done" else string.format("+%d Feathers", quest.Feathers), TextSize = T.Body, Color = C.GreenLip, XAlign = Enum.TextXAlignment.Right, Size = UDim2.new(0.24, -8, 1, 0), Position = UDim2.fromScale(0.76, 0), Parent = box })
	end
end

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

local RENDER = { Play = renderPlay, Bird = renderBird, Skills = renderSkills, Shop = renderShop }

local function render()
	if not gui.Enabled then
		return
	end
	-- The panel fits the screen; the tab buttons share its width.
	local view = UIStyle.viewport()
	local scale = UIStyle.scaleFor(Workspace.CurrentCamera.ViewportSize)
	local width = math.min(P.MenuWidth, view.X - 2 * P.MenuMargin)
	local height = math.min(P.MenuHeight, view.Y - GuiService:GetGuiInset().Y / scale - 2 * P.MenuMargin)
	panel.Size = UDim2.fromOffset(width, height)
	contentWidth = width - 2 * P.MenuMargin

	tabBar:ClearAllChildren()
	local tabWidth = math.floor((contentWidth - (#TABS - 1) * GAP) / #TABS)
	for index, name in TABS do
		local item = UIStyle.button({ Name = name, Color = if name == tab then "Yellow" else "Cream", Text = name, Size = UDim2.fromOffset(tabWidth, P.TabHeight), Position = UDim2.fromOffset((index - 1) * (tabWidth + GAP), 0), Parent = tabBar })
		item.Button.Activated:Connect(function()
			tab = name
			content.CanvasPosition = Vector2.zero
			render()
		end)
	end

	local scrolled = content.CanvasPosition
	countdown = nil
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
		tab = "Play"
	end
	gui.Enabled = open
	-- The menu owns the screen, like the results (MatchClient uses the same rule).
	local match = player.PlayerGui:FindFirstChild("FlockHeistMatch")
	local results = match and match:FindFirstChild("Results")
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
player:GetAttributeChangedSignal("Ready"):Connect(render)
sharedFolder:GetAttributeChangedSignal("MatchState"):Connect(render)
remotes:WaitForChild("Progress").OnClientEvent:Connect(function(progress)
	state = progress
	render()
end)
send("State") -- in case the first Progress went out before this script ran
onMenuChanged()

RunService.RenderStepped:Connect(function()
	if gui.Enabled and countdown then
		local left = math.max(0, math.ceil((sharedFolder:GetAttribute("NextMatchAt") or 0) - Workspace:GetServerTimeNow()))
		countdown.Text = if running() then "The match is on" else string.format("Next match in %d:%02d", left // 60, left % 60)
	end
end)
