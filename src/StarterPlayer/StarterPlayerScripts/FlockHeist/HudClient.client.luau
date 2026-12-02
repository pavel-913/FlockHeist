--!nonstrict
-- HudClient: the in-match HUD, a quiet layer (Config.Hud): info chips (charcoal 40%, white text), thin white line
-- icons, colour only for state (yellow = tap me / affordable, red = danger).
-- It owns the HUD root, the ScreenGui "FlockHeistHud" with the one UIScale (UIStyle.attachHudScale);
-- FlightClient (action buttons, pointers) and MatchClient (minimap) put their pieces in it too.
--
--   Top left     the score chip: rank | crumb and score | income. Tap it for the top 5. Under it the event feed.
--   Top centre   the timer chip and the Order Up chip, centred as a pair on the screen; one toast chip under them
--                (danger > reward > hint; danger is red and stays while a human is still chasing you; the
--                "<item> stolen! Tap to track" toast can be tapped, spec 4.5; the guide's hint when the slot is free).
--   Top right    the minimap (MatchClient), the admin gear under it (AdminClient).
--   Bottom left  Upgrades (Crumbs badge, yellow when something is affordable) and Lock (ready; protected green with
--                a draining ring; recharging with a filling ring; red and pulsing while you are raided).
--
-- The Upgrades panel is a menu: it keeps the chunky look and lives in its own ScreenGui, FlockHeistMenu.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local remotes = sharedFolder:WaitForChild("Remotes")

local C = UIStyle.Colors
local S = UIStyle.Size
local T = UIStyle.TextSize
local H = Config.Hud

local touch = UIStyle.isTouch()
-- Follows the device (a touch laptop, or Studio's emulator), so the layout switches with it.
pcall(function()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		touch = UIStyle.isTouch()
	end)
end)

-- On PC nothing of ours overlaps Roblox's chat window: update() reads its real bounds.
local chatWindow = game:GetService("TextChatService"):FindFirstChildOfClass("ChatWindowConfiguration")

-- The HUD is designed for landscape only; phones may not turn to portrait.
player:WaitForChild("PlayerGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
-- Roblox's health bar is off (birds are never hurt); MatchClient turns the player list off, FlightClient the jump
-- button (JumpHeight 0).
pcall(function()
	game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- everything stays below Roblox's top bar (menu button)
gui.DisplayOrder = 2 -- above Roblox's invisible move-stick touch area, so taps land
gui.Parent = player:WaitForChild("PlayerGui")
local hudScale = UIStyle.attachHudScale(gui)

-- Layout v3: read at the top, press at the bottom. Nothing pressable sits in the top half except the score.
--   Top bar strip  (FlockHeistTopbar: the strip between Roblox's own top-bar buttons) rank, Crumb, score, income on
--                  the left; the timer in the centre; Order Up on the right. Income goes first when it is narrow.
--   Bottom left    Upgrades (with spendable Crumbs) and Lock. Phone: just right of the move stick's visible ring.
--                  PC: in the corner, with their keys, clear of the chat window.
local topbar = Instance.new("ScreenGui")
topbar.Name = "FlockHeistTopbar"
topbar.ResetOnSpawn = false
topbar.DisplayOrder = 2
local topbarSafe = pcall(function()
	topbar.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
end)
if not topbarSafe then
	topbar.IgnoreGuiInset = true -- fallback: update() places the strip from GuiService.TopbarInset
end
topbar.Parent = player.PlayerGui
local topScale = UIStyle.attachHudScale(topbar)
local strip = Instance.new("Frame")
strip.Name = "Strip"
strip.BackgroundTransparency = 1
strip.Size = UDim2.fromScale(1, 1)
strip.Parent = topbar

-- Bottom left: zero size, so it never blocks a tap (it must stay Interactable, or its buttons stop working).
local bottomLeft = Instance.new("Frame")
bottomLeft.Name = "BottomLeft"
bottomLeft.BackgroundTransparency = 1
bottomLeft.Size = UDim2.fromScale(0, 0)
bottomLeft.Parent = gui

local menu = Instance.new("ScreenGui")
menu.Name = "FlockHeistMenu"
menu.ResetOnSpawn = false
menu.IgnoreGuiInset = false
menu.DisplayOrder = 3 -- above the HUD
menu.Parent = player.PlayerGui
local menuScale = UIStyle.attachScale(menu)

local function stat(p: Player, name: string): number
	local stats = p:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value then value.Value else 0
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local function clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function ranked(): { Player }
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		local sa, sb = stat(a, "Score"), stat(b, "Score")
		if sa ~= sb then
			return sa > sb
		end
		return a.UserId < b.UserId
	end)
	return list
end

local function text(props)
	props.Parent = props.Parent or gui
	return UIStyle.hudText(props)
end

local function pulse(frame: GuiObject): UIScale
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	return scale
end

-- Score ---------------------------------------------------------------------

-- An info chip whose width follows its contents: a horizontal row, Config.Hud.ChipPadding inside each end.
local function chipRow(chip: GuiObject, gap: number): UIListLayout
	chip.AutomaticSize = Enum.AutomaticSize.X
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, H.ChipPadding)
	pad.PaddingRight = UDim.new(0, H.ChipPadding)
	pad.Parent = chip
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, gap)
	layout.Parent = chip
	return layout
end

local function chipText(props): TextLabel
	local label = UIStyle.chipText(props)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, H.ChipHeight)
	return label
end

local function divider(order: number, parent: Instance): Frame
	local line = Instance.new("Frame")
	line.Name = "Divider"
	line.BackgroundColor3 = C.White
	line.BackgroundTransparency = 0.5
	line.BorderSizePixel = 0
	line.Size = UDim2.fromOffset(1, H.DividerHeight)
	line.LayoutOrder = order
	line.Interactable = false
	line.Parent = parent
	return line
end

-- Top left, H.Margin right of Roblox's top-bar buttons (the strip starts at their real inset): one score chip,
-- rank (yellow, "you") | golden crumb and score | income. The chip is the score tap, the only pressable thing at
-- the top. It opens the top 5.
local scoreTap = UIStyle.infoChip({ ClassName = "TextButton", Name = "ScoreTap", Size = UDim2.fromOffset(0, H.ChipHeight), Position = UDim2.new(0, H.Margin, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = strip })
chipRow(scoreTap, H.Gap)
local rankLabel = chipText({ Name = "Rank", TextSize = H.ScoreText, Color = C.Yellow, LayoutOrder = 1, Parent = scoreTap })
divider(2, scoreTap)
UIStyle.crumb({ Name = "Crumb", Size = UDim2.fromOffset(H.ChipIcon, H.ChipIcon), LayoutOrder = 3, Parent = scoreTap })
local scoreLabel = chipText({ Name = "Score", TextSize = H.ScoreText, LayoutOrder = 4, Parent = scoreTap })
local incomeGap = divider(5, scoreTap)
local incomeLabel = chipText({ Name = "Income", TextSize = H.SmallText, LayoutOrder = 6, Parent = scoreTap })

-- Top 5: outlined rows under the strip at the top left (clear of chat on PC), closing by itself. Yours is yellow.
local top5 = Instance.new("Frame")
top5.Name = "Top5"
top5.BackgroundTransparency = 1
top5.Size = UDim2.fromOffset(170, H.Top5Row * 5)
top5.Visible = false
top5.Parent = gui
local topRows = {}
for index = 1, 5 do
	local row = Instance.new("Frame")
	row.Name = "Row" .. index
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, H.Top5Row)
	row.Position = UDim2.fromOffset(0, H.Top5Row * (index - 1))
	row.Parent = top5
	local name = text({ Name = "Name", TextSize = H.SmallText, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -78, 1, 0), Parent = row })
	local score = text({ Name = "Score", TextSize = H.SmallText, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(56, H.Top5Row), Position = UDim2.new(1, -56, 0, 0), Parent = row })
	local crown = UIStyle.icon({ Image = UIStyle.Icons.Crown, Size = UDim2.fromOffset(16, 16), Position = UDim2.new(1, -76, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row, Visible = false })
	name.TextTruncate = Enum.TextTruncate.AtEnd
	topRows[index] = { Frame = row, Name = name, Score = score, Crown = crown }
end
local top5Token = 0
scoreTap.Activated:Connect(function()
	top5.Visible = not top5.Visible
	top5Token += 1
	local token = top5Token
	task.delay(H.Top5Seconds, function()
		if token == top5Token then
			top5.Visible = false
		end
	end)
end)

-- Upgrades and Lock ---------------------------------------------------------

-- Two round buttons H.Gap apart, faces on the bottom margin. Spendable Crumbs are a badge on Upgrades' top-right
-- corner; on PC each has its key as a keycap on the bottom-right corner.
local upgrades = UIStyle.roundButton({ Name = "Upgrades", Size = H.RoundButton, Line = "Chevrons", Parent = bottomLeft })
local upgradesPop = pulse(upgrades.Face)
local crumbsBadge, crumbsLabel = UIStyle.pill("0", upgrades.Face, H.Badge)
local lock = UIStyle.roundButton({ Name = "Lock", Size = H.RoundButton, Line = "Lock", Parent = bottomLeft })
local lockPop = pulse(lock.Face)
local setLockRing = UIStyle.dotRing(lock.Face, H.RingDots, H.RoundButton / 2 + 3, H.RingDot)
local upgradesKey = UIStyle.pill("U", upgrades.Face, H.Keycap, true)
local lockKey = UIStyle.pill("L", lock.Face, H.Keycap, true)
lock.Button.Activated:Connect(function()
	remotes:WaitForChild("LockNest"):FireServer()
end)

-- The Upgrades panel: a menu (chunky look) in its own ScreenGui with the menu scale. It slides in from the left,
-- Config.Menu.UpgradeWidthShare of the screen wide, so the match goes on and Flap, Dive and Squawk stay usable.
--   Header  the title, then the Crumb icon and spendable Crumbs; a cream close button in the corner (U and the Upgrades button close it too)
--   Rows    one plain row per stat: icon, name, one line of effect, and the price on the right: yellow with a lip
--           when affordable, flat grey when not (rule 1: only what you can press has a lip)
local MENU = Config.Menu
local panel = UIStyle.panel({ Name = "UpgradePanel", Size = UDim2.fromOffset(340, 300), Position = UDim2.fromOffset(S.Margin, S.Margin), Parent = menu, Visible = false })
-- The header: title, crumb and spendable Crumbs, then the close button inside its right end.
local CLOSE = S.MinTouch
local header = Instance.new("Frame")
header.Name = "Header"
header.BackgroundTransparency = 1
header.Size = UDim2.new(1, -(12 + CLOSE + 8 + 8), 0, MENU.Header)
header.Position = UDim2.fromOffset(12, 0)
header.Parent = panel
local headerLayout = Instance.new("UIListLayout")
headerLayout.FillDirection = Enum.FillDirection.Horizontal
headerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
headerLayout.SortOrder = Enum.SortOrder.LayoutOrder
headerLayout.Padding = UDim.new(0, 4)
headerLayout.Parent = header
local title = UIStyle.label({ Name = "Title", Text = "Upgrades", TextSize = T.Heading, Size = UDim2.fromOffset(0, MENU.Header), XAlign = Enum.TextXAlignment.Left, LayoutOrder = 2, Parent = header })
title.AutomaticSize = Enum.AutomaticSize.X
-- The spendable Crumbs sit at the header's right end (a flexible gap pushes them there).
local headerGap = Instance.new("Frame")
headerGap.BackgroundTransparency = 1
headerGap.Size = UDim2.fromOffset(6, 1)
headerGap.LayoutOrder = 3
headerGap.Parent = header
local gapFlex = Instance.new("UIFlexItem")
gapFlex.FlexMode = Enum.UIFlexMode.Fill
gapFlex.Parent = headerGap
local walletCrumb = UIStyle.crumb({ Name = "Crumb", Size = UDim2.fromOffset(22, 22), LayoutOrder = 4, Parent = header })
local walletLabel = UIStyle.label({ Name = "Crumbs", TextSize = T.Heading, Size = UDim2.fromOffset(0, MENU.Header), XAlign = Enum.TextXAlignment.Left, LayoutOrder = 5, Parent = header })
walletLabel.AutomaticSize = Enum.AutomaticSize.X
-- Close buttons are cream, never red (red is only for danger). Inside the header's right end, never sticking out.
local closeButton = UIStyle.button({ Name = "Close", Color = "Cream", Text = "X", TextSize = T.Label, Size = UDim2.fromOffset(CLOSE, CLOSE), Position = UDim2.new(1, -8, 0, (MENU.Header - CLOSE) / 2), AnchorPoint = Vector2.new(1, 0), Parent = panel })
local close = closeButton.Button

-- Scrolls when the panel is short (on a phone it ends above the move stick).
local rowsFrame = Instance.new("ScrollingFrame")
rowsFrame.Name = "Rows"
rowsFrame.BackgroundTransparency = 1
rowsFrame.BorderSizePixel = 0
rowsFrame.CanvasSize = UDim2.new()
rowsFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
rowsFrame.ScrollBarThickness = 4
rowsFrame.ScrollBarImageColor3 = C.Charcoal
rowsFrame.Size = UDim2.new(1, -16, 1, -(MENU.Header + 8))
rowsFrame.Position = UDim2.fromOffset(8, MENU.Header)
rowsFrame.Parent = panel
local rowsLayout = Instance.new("UIListLayout")
rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
rowsLayout.Padding = UDim.new(0, MENU.RowGap)
rowsLayout.Parent = rowsFrame
local upgradeRows = {}
for index, statName in Config.Stats.Order do
	local def = Config.Stats[statName]
	local row = Instance.new("Frame")
	row.Name = statName .. "Row"
	-- Each row sits in its own soft box, a shade darker than the panel.
	row.BackgroundColor3 = MENU.RowColor
	row.Size = UDim2.new(1, 0, 0, MENU.Row)
	local rowCorner = Instance.new("UICorner")
	rowCorner.CornerRadius = UDim.new(0, MENU.RowCorner)
	rowCorner.Parent = row
	local rowPad = Instance.new("UIPadding")
	rowPad.PaddingLeft = UDim.new(0, 8)
	rowPad.PaddingRight = UDim.new(0, 4)
	rowPad.Parent = row
	row.LayoutOrder = index
	row.Parent = rowsFrame
	UIStyle.icon({ Name = "Icon", Image = UIStyle.StatIcons[statName], Size = UDim2.fromOffset(MENU.RowIcon, MENU.RowIcon), Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
	local textLeft = MENU.RowIcon + 8
	local textWidth = -(textLeft + MENU.PriceWidth + 8)
	local name = UIStyle.label({ Name = statName, Size = UDim2.new(1, textWidth, 0, 22), Position = UDim2.fromOffset(textLeft, MENU.Row / 2 - 22), TextSize = T.Label, XAlign = Enum.TextXAlignment.Left, Parent = row })
	local effect = UIStyle.label({ Name = "Effect", Size = UDim2.new(1, textWidth, 0, 20), Position = UDim2.fromOffset(textLeft, MENU.Row / 2), TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Parent = row })
	name.TextTruncate = Enum.TextTruncate.AtEnd
	effect.TextTruncate = Enum.TextTruncate.AtEnd
	effect.TextColor3 = C.GreyLip
	local buy = UIStyle.button({ Name = "Buy" .. statName, Size = UDim2.fromOffset(MENU.PriceWidth, S.MinTouch), Position = UDim2.new(1, 0, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Text = "", Icon = "Crumb", IconRight = true, Parent = row })
	buy.Button.Activated:Connect(function()
		remotes:WaitForChild("BuyStat"):FireServer(statName)
	end)
	upgradeRows[statName] = { Name = name, Effect = effect, Buy = buy, Def = def }
end

-- Touch screens: the rows become a grid of tiles (Config.Menu.TileColumns), all visible at once, no scrolling.
-- The whole tile is the button: yellow with a lip when affordable, flat grey when not. The level is a small number
-- on the icon.
local tilesFrame = Instance.new("Frame")
tilesFrame.Name = "Tiles"
tilesFrame.BackgroundTransparency = 1
tilesFrame.Visible = false
tilesFrame.Parent = panel
local tilesLayout = Instance.new("UIGridLayout")
tilesLayout.SortOrder = Enum.SortOrder.LayoutOrder
tilesLayout.CellPadding = UDim2.fromOffset(MENU.TileGap, MENU.TileGap)
tilesLayout.CellSize = UDim2.new(1 / MENU.TileColumns, -MENU.TileGap, 0, MENU.TileHeight)
tilesLayout.Parent = tilesFrame
local upgradeTiles = {}
for index, statName in Config.Stats.Order do
	local def = Config.Stats[statName]
	local tile = UIStyle.button({ Name = "Buy" .. statName, Text = "", Color = "Grey", LayoutOrder = index, Size = UDim2.fromOffset(150, MENU.TileHeight), Parent = tilesFrame })
	tile.Button.LayoutOrder = index
	local face = tile.Face
	UIStyle.icon({ Name = "StatIcon", Image = UIStyle.StatIcons[statName], Size = UDim2.fromOffset(MENU.TileIcon, MENU.TileIcon), Position = UDim2.new(0, 6, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = face })
	local badge = Instance.new("Frame")
	badge.Name = "Level"
	badge.Size = UDim2.fromOffset(MENU.LevelBadge, MENU.LevelBadge)
	badge.Position = UDim2.new(0, 6 + MENU.TileIcon - 4, 0.5, MENU.TileIcon / 2 - 4)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BackgroundColor3 = C.Charcoal
	badge.Interactable = false
	badge.Parent = face
	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(1, 0)
	badgeCorner.Parent = badge
	local levelLabel = UIStyle.label({ Name = "Number", TextSize = T.Small, Color = C.White, Parent = badge })
	local textLeft = 6 + MENU.TileIcon + 8
	local name = UIStyle.label({ Name = "Name", Text = def.Label, TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -textLeft - 4, 0, 17), Position = UDim2.fromOffset(textLeft, 3), Parent = face })
	local effect = UIStyle.label({ Name = "Effect", Text = def.Short, TextSize = T.Small, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -textLeft - 4, 0, 15), Position = UDim2.fromOffset(textLeft, 20), Parent = face })
	local priceRow = Instance.new("Frame")
	priceRow.Name = "Price"
	priceRow.BackgroundTransparency = 1
	priceRow.Size = UDim2.new(1, -textLeft - 4, 0, 16)
	priceRow.Position = UDim2.fromOffset(textLeft, 36)
	priceRow.Interactable = false
	priceRow.Parent = face
	local priceLayout = Instance.new("UIListLayout")
	priceLayout.FillDirection = Enum.FillDirection.Horizontal
	priceLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	priceLayout.SortOrder = Enum.SortOrder.LayoutOrder
	priceLayout.Padding = UDim.new(0, 3)
	priceLayout.Parent = priceRow
	local coin = UIStyle.crumb({ Name = "Coin", Size = UDim2.fromOffset(15, 15), LayoutOrder = 1, Parent = priceRow })
	local price = UIStyle.label({ Name = "Amount", TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(0, 16), LayoutOrder = 2, Parent = priceRow })
	price.AutomaticSize = Enum.AutomaticSize.X
	for _, label in { name, effect, price, levelLabel } do
		label.Interactable = false
		label.TextTruncate = Enum.TextTruncate.AtEnd
	end
	tile.Button.Activated:Connect(function()
		remotes:WaitForChild("BuyStat"):FireServer(statName)
	end)
	upgradeTiles[statName] = { Tile = tile, Level = levelLabel, Price = price, Coin = coin, Name = name, Effect = effect, Def = def }
end

local function level(statName: string): number
	return player:GetAttribute(statName .. "Level") or 1
end

-- The cheapest next level, or nil when everything is maxed.
local function cheapestCost(): number?
	local best = nil
	for _, statName in Config.Stats.Order do
		if level(statName) < Config.Stats[statName].MaxLevel then
			local cost = Config.statCost(statName, level(statName))
			best = if best then math.min(best, cost) else cost
		end
	end
	return best
end

local function refreshPanel()
	local crumbs = stat(player, "Crumbs")
	walletLabel.Text = commas(crumbs)
	for statName, tile in upgradeTiles do
		local lv = level(statName)
		tile.Level.Text = tostring(lv)
		if lv >= tile.Def.MaxLevel then
			tile.Price.Text = "MAX"
			tile.Coin.Visible = false
			tile.Tile:setColor("Grey")
			tile.Tile:setLipped(false)
		else
			local cost = Config.statCost(statName, lv)
			local affordable = crumbs >= cost
			tile.Price.Text = commas(cost)
			tile.Coin.Visible = true
			tile.Tile:setColor(if affordable then "Yellow" else "Grey")
			tile.Tile:setLipped(affordable)
		end
	end
	for statName, row in upgradeRows do
		local lv = level(statName)
		row.Name.Text = string.format("%s  Lv %d", row.Def.Label, lv)
		row.Effect.Text = row.Def.Effect
		if lv >= row.Def.MaxLevel then
			row.Buy:setIcon(UIStyle.Icons.Check)
			row.Buy:setText("MAX")
			row.Buy:setColor("Grey")
			row.Buy:setLipped(false)
		else
			local cost = Config.statCost(statName, lv)
			local affordable = crumbs >= cost
			row.Buy:setIcon("Crumb")
			row.Buy:setText(commas(cost))
			row.Buy:setColor(if affordable then "Yellow" else "Grey")
			row.Buy:setLipped(affordable)
		end
	end
end

-- The move stick's visible ring at rest (Roblox's TouchGui ThumbstickStart), in HUD points, or nil off touch screens.
-- Remembered per screen size: the ring follows the thumb while steering, and the buttons must not.
local ringRest: { [string]: Rect } = {}
local function stickRing(scale: number): Rect?
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
	if not touchGui or not touchGui.Enabled then
		return nil
	end
	local key = tostring(touchGui.AbsoluteSize) .. "@" .. scale
	if ringRest[key] then
		return ringRest[key]
	end
	local ring = touchGui:FindFirstChild("ThumbstickStart", true)
	if not ring or not ring:IsA("GuiObject") or not ring.Visible or ring.AbsoluteSize.X <= 0 then
		return nil
	end
	ringRest[key] = Rect.new(ring.AbsolutePosition / scale, (ring.AbsolutePosition + ring.AbsoluteSize) / scale)
	return ringRest[key]
end

-- Width: Config.Menu.UpgradeWidthMouse on PC, a share of the screen on touch. Height: as tall as its content, at most
-- UpgradeMaxHeightShare of the screen; on a phone it also ends above the move stick's ring so the stick stays usable
-- (Roblox's invisible stick zone reaches much higher; see the session log). Rows scroll if the cap cuts them.
local function sizePanel()
	local ms = math.max(menuScale.Scale, 0.01)
	local view = menu.AbsoluteSize / ms
	local maxHeight = math.min(view.Y * MENU.UpgradeMaxHeightShare, view.Y - 2 * S.Margin)
	local ring = if touch then stickRing(ms) else nil
	if ring then
		maxHeight = math.min(maxHeight, ring.Min.Y - MENU.StickClearance - S.Margin)
	end
	local tiles = touch
	rowsFrame.Visible, tilesFrame.Visible = not tiles, tiles
	local count = #Config.Stats.Order
	local headerHeight = MENU.Header
	local bodyHeight
	if tiles then
		-- The header shrinks to one slim line only if the tiles would not fit under the full one.
		local tileRows = math.ceil(count / MENU.TileColumns)
		bodyHeight = tileRows * MENU.TileHeight + (tileRows - 1) * MENU.TileGap
		if MENU.Header + bodyHeight + 8 > maxHeight then
			headerHeight = MENU.SlimHeader
		end
	else
		bodyHeight = count * MENU.Row + (count - 1) * MENU.RowGap
	end
	local width = if touch then view.X * MENU.UpgradeWidthShare else math.min(MENU.UpgradeWidthMouse, view.X - 2 * S.Margin)
	local height = math.min(headerHeight + bodyHeight + 8, math.max(maxHeight, MENU.Header + MENU.Row))
	panel.Size = UDim2.fromOffset(math.floor(width), math.floor(height))
	if tiles then
		tilesFrame.Position = UDim2.fromOffset(8, headerHeight)
		tilesFrame.Size = UDim2.new(1, -16 + MENU.TileGap, 0, bodyHeight)
		panel:SetAttribute("TilesFit", headerHeight + bodyHeight + 8 <= height) -- for playtest checks
	end
	local headerText = if headerHeight == MENU.Header then T.Heading else T.Label
	title.TextSize, walletLabel.TextSize = headerText, headerText
	title.Size, walletLabel.Size = UDim2.fromOffset(0, headerHeight), UDim2.fromOffset(0, headerHeight)
	header.Size = UDim2.new(1, -(12 + CLOSE + 16), 0, headerHeight)
	local closeSize = math.min(CLOSE, headerHeight - 4)
	closeButton.Button.Size = UDim2.fromOffset(closeSize, closeSize)
	closeButton.Button.Position = UDim2.new(1, -8, 0, (headerHeight - closeSize) / 2)
end

local panelOpen = false
local slideToken = 0
local function setUpgradesOpen(open: boolean)
	if open == panelOpen then
		return
	end
	panelOpen = open
	remotes.UpgradesPanel:FireServer(open) -- the server times it for the match report
	slideToken += 1
	local token = slideToken
	sizePanel()
	local hidden = UDim2.fromOffset(-panel.Size.X.Offset - 20, S.Margin)
	local shown = UDim2.fromOffset(S.Margin, S.Margin)
	if open then
		refreshPanel()
		panel.Position = hidden
		panel.Visible = true
	end
	local slide = TweenService:Create(panel, TweenInfo.new(MENU.SlideSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = if open then shown else hidden })
	slide:Play()
	if not open then
		slide.Completed:Once(function()
			if token == slideToken then
				panel.Visible = false
			end
		end)
	end
end
local function isShop(): boolean
	return sharedFolder:GetAttribute("GrowthMode") ~= "WildPigeons" -- WildPigeons growth has no shop (Config.Growth)
end
local function toggleUpgrades()
	setUpgradesOpen(not panelOpen and isShop())
end
close.Activated:Connect(function()
	setUpgradesOpen(false)
end)
-- U, the Upgrades button and the X close the panel. (Not Esc: Roblox opens its own menu on Esc.)
upgrades.Button.Activated:Connect(toggleUpgrades)
-- The results screen is a menu of its own: the Upgrades panel gets out of its way.
remotes:WaitForChild("MatchResults").OnClientEvent:Connect(function()
	setUpgradesOpen(false)
end)

ContextActionService:BindAction("FlockUpgrades", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		toggleUpgrades()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.U)
ContextActionService:BindAction("FlockLockNest", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		remotes:WaitForChild("LockNest"):FireServer()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.L)

-- Red for a while after your nest is raided: the Lock button is the answer.
local raidUntil = 0
remotes:WaitForChild("RaidAlert").OnClientEvent:Connect(function()
	raidUntil = os.clock() + Config.Raid.AlertSeconds
end)

-- Feed ----------------------------------------------------------------------

local FEED_LINES = if touch then Config.Combat.FeedLinesTouch else Config.Combat.FeedLines
local feed = Instance.new("Frame")
feed.Name = "Feed"
feed.BackgroundTransparency = 1
feed.Size = UDim2.fromOffset(H.FeedWidth, H.FeedRow * FEED_LINES)
feed.Position = UDim2.fromOffset(H.Margin, H.Margin) -- update() moves it below the chat window on PC
feed.Interactable = false
feed.Parent = gui
local feedLayout = Instance.new("UIListLayout")
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.Parent = feed

local feedCount = 0
remotes:WaitForChild("Feed").OnClientEvent:Connect(function(line: string)
	local combat = Config.Combat
	feedCount += 1
	local row = Instance.new("CanvasGroup") -- fades as one
	row.Name = "Line" .. feedCount
	row.LayoutOrder = feedCount
	row.Size = UDim2.new(1, 0, 0, H.FeedRow)
	row.BackgroundTransparency = 1
	local label = text({ Name = "Text", Text = line, TextSize = H.SmallText, XAlign = Enum.TextXAlignment.Left, Parent = row })
	label.TextTruncate = Enum.TextTruncate.AtEnd
	row.Parent = feed
	local lines = {}
	for _, child in feed:GetChildren() do
		if child:IsA("CanvasGroup") then
			table.insert(lines, child)
		end
	end
	table.sort(lines, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = 1, #lines - FEED_LINES do
		lines[index]:Destroy()
	end
	task.delay(combat.FeedSeconds, function()
		if row.Parent then
			TweenService:Create(row, TweenInfo.new(combat.FeedFadeSeconds), { GroupTransparency = 1 }):Play()
			task.wait(combat.FeedFadeSeconds)
			row:Destroy()
		end
	end)
end)

-- Top bar strip: the timer in the centre, Order Up on the right (the minimap under the strip is MatchClient's) --

-- Top centre: the timer chip (clock icon) and Order Up chip H.Gap to its right, centred as a pair on the SCREEN (not
-- the strip, which starts after Roblox's buttons); update() places the pair each frame.
local topCentre = Instance.new("Frame")
topCentre.Name = "TopCentre"
topCentre.BackgroundTransparency = 1
topCentre.AutomaticSize = Enum.AutomaticSize.X
topCentre.Size = UDim2.fromOffset(0, H.ChipHeight)
topCentre.AnchorPoint = Vector2.new(0.5, 0.5)
topCentre.Position = UDim2.fromScale(0.5, 0.5)
topCentre.Parent = strip
local pairLayout = Instance.new("UIListLayout")
pairLayout.FillDirection = Enum.FillDirection.Horizontal
pairLayout.VerticalAlignment = Enum.VerticalAlignment.Center
pairLayout.SortOrder = Enum.SortOrder.LayoutOrder
pairLayout.Padding = UDim.new(0, H.Gap)
pairLayout.Parent = topCentre
local timerChip = UIStyle.infoChip({ Name = "TimerChip", Size = UDim2.fromOffset(0, H.ChipHeight), LayoutOrder = 1, Parent = topCentre })
chipRow(timerChip, 4)
UIStyle.lineIcon("Clock", { Name = "Clock", Size = UDim2.fromOffset(H.ChipIcon, H.ChipIcon), LayoutOrder = 1, Parent = timerChip })
local timerLabel = chipText({ Name = "Timer", TextSize = H.TimerText, LayoutOrder = 2, Parent = timerChip })
-- Order Up: the food's icon, "x3" and the seconds left.
local orderRow = UIStyle.infoChip({ Name = "Order", Size = UDim2.fromOffset(0, H.ChipHeight), LayoutOrder = 2, Parent = topCentre, Visible = false })
chipRow(orderRow, 4)
local orderIcon = UIStyle.icon({ Size = UDim2.fromOffset(H.ChipIcon + 4, H.ChipIcon + 4), LayoutOrder = 1, Parent = orderRow })
local orderLabel = chipText({ Name = "Text", TextSize = H.TimerText, LayoutOrder = 2, Parent = orderRow })

-- Toasts --------------------------------------------------------------------

local PRIORITY = { Danger = 3, Reward = 2, Hint = 1 }
local TOAST_ICON = { Danger = UIStyle.Icons.Warning, Reward = "Crumb" } -- "Crumb": the drawn golden crumb

-- shortcut: the server sends plain text, so the kind is guessed from words in it. Give Notify a kind
-- argument at each call site if a toast ever lands in the wrong colour.
-- Red is only for danger: being raided (and a stolen trophy, sent as its own toast). Everything else is white.
local DANGER_WORDS = { "raided you" }
local REWARD_WORDS = { "got it", "revenge", "snatched", "shutdown", "bounty", "on a roll", "level %d", "catch%-up", "stole a", "raided a", "%+%d" }
-- Hints that show only their first few times (the tag on the item says it after that).
local LIMITED_HINTS = { ["too heavy"] = H.HeavyHintTimes }
local hintCount: { [string]: number } = {}

local function kindOf(line: string): string
	local lower = string.lower(line)
	for _, word in DANGER_WORDS do
		if string.find(lower, word, 1, true) then
			return "Danger"
		end
	end
	for _, word in REWARD_WORDS do
		if string.find(lower, word) then
			return "Reward"
		end
	end
	return "Hint"
end

-- Danger lasts while a human is chasing you (HumanService tags bodies and sets State and TargetId).
local function chased(): boolean
	for _, body in CollectionService:GetTagged("FlockHeistHuman") do
		if body:GetAttribute("State") == "Chase" and body:GetAttribute("TargetId") == player.UserId then
			return true
		end
	end
	return false
end

-- The toast: an info chip H.Gap under the timer, screen-centred. Danger turns the chip red (red is only for danger).
-- Its width follows the rendered text, capped by a size constraint (the text truncates past it).
-- A toast with an Action (the "stolen" toast) can be tapped: the chip is the button, pressable only then.
local TOAST_ICON_SIZE = H.ChipIcon + 4
local toastFrame = UIStyle.infoChip({ ClassName = "TextButton", Name = "Toast", Size = UDim2.fromOffset(0, H.ChipHeight), Position = UDim2.new(0.5, 0, 0, H.Margin), AnchorPoint = Vector2.new(0.5, 0), Parent = gui, Visible = false })
chipRow(toastFrame, 4)
local toastTap = toastFrame
local toastIcon = UIStyle.icon({ Name = "Icon", Size = UDim2.fromOffset(TOAST_ICON_SIZE, TOAST_ICON_SIZE), LayoutOrder = 1, Parent = toastFrame })
local toastCrumb = UIStyle.crumb({ Name = "Crumb", Size = UDim2.fromOffset(TOAST_ICON_SIZE, TOAST_ICON_SIZE), LayoutOrder = 1, Parent = toastFrame, Visible = false })
local toastText = chipText({ Name = "Headline", TextSize = H.ToastText, LayoutOrder = 2, Parent = toastFrame })
toastText.TextTruncate = Enum.TextTruncate.AtEnd
local toastLimit = Instance.new("UISizeConstraint")
toastLimit.Parent = toastText
local toastMaxWidth = H.ToastMinWidth -- update() sets it from the screen

local queue = {} -- waiting toasts, highest priority first
local showing = nil -- { Kind, Headline, Icon, Seconds, Action, Sticky }
local showToken = 0

local showNext -- defined below

-- The final countdown (HypeClient) is the same top-centre message slot, so toasts wait for it.
local function bannerUp(): boolean
	local hype = player.PlayerGui:FindFirstChild("FlockHeistHype")
	local countdown = hype and hype:FindFirstChild("Countdown")
	return countdown ~= nil and countdown.Visible
end

-- Padding, icon, text, padding: the whole chip at most toastMaxWidth.
local function layoutToast()
	local icon = if toastIcon.Visible or toastCrumb.Visible then TOAST_ICON_SIZE + 4 else 0
	toastLimit.MaxSize = Vector2.new(math.max(0, toastMaxWidth - 2 * H.ChipPadding - icon), math.huge)
end

local function display(item)
	showing = item
	showToken += 1
	local token = showToken
	local image = item.Icon or TOAST_ICON[item.Kind]
	toastCrumb.Visible = image == "Crumb"
	toastIcon.Image = if image and image ~= "Crumb" then image else ""
	toastIcon.Visible = toastIcon.Image ~= ""
	toastText.Text = item.Headline
	local danger = item.Kind == "Danger"
	toastFrame.BackgroundColor3 = if danger then C.Red else C.Charcoal
	toastFrame.BackgroundTransparency = 1 - (if danger then H.DangerOpacity else H.ChipOpacity)
	toastTap.Interactable = item.Action ~= nil -- otherwise taps go through to the world
	toastFrame.Visible = true
	layoutToast()
	feed.Visible = false -- the toast takes the feed's place at once
	if item.Sticky then
		return -- the guide's hint stays until its step is done or another toast takes the slot
	end
	task.delay(item.Seconds or H.ToastSeconds, function()
		while token == showToken and item.Kind == "Danger" and not item.Action and chased() do
			task.wait(0.2) -- danger stays while it lasts
		end
		if token == showToken then
			showing = nil
			toastFrame.Visible = false
			showNext()
		end
	end)
end

function showNext()
	if bannerUp() then
		return -- update() shows it once the banner is gone
	end
	local item = table.remove(queue, 1)
	if item then
		display(item)
	end
end

local function enqueue(item)
	table.insert(queue, item)
	table.sort(queue, function(a, b)
		return PRIORITY[a.Kind] > PRIORITY[b.Kind]
	end)
	while #queue > 3 do
		table.remove(queue) -- keep the queue short: the lowest priority goes
	end
end

local function push(item)
	if bannerUp() then
		enqueue(item)
	elseif not showing or showing.Sticky then
		display(item) -- the guide's hint gives way to anything; update() brings it back
	elseif PRIORITY[item.Kind] > PRIORITY[showing.Kind] then
		display(item) -- danger cuts in; what was showing is dropped
	else
		enqueue(item)
	end
end

-- One line only: a server message's second line (an old hint detail) is dropped. Match events send their kind
-- ("Danger", "Reward", "Hint") and an icon name; other messages have their kind guessed from the words.
remotes:WaitForChild("Notify").OnClientEvent:Connect(function(message: string, kind: string?, iconName: string?)
	local headline = string.match(message, "^(.-)\n") or message
	for start, times in LIMITED_HINTS do
		if string.find(string.lower(headline), start, 1, true) == 1 then
			hintCount[start] = (hintCount[start] or 0) + 1
			if hintCount[start] > times then
				return
			end
		end
	end
	local icon = iconName and (UIStyle.Icons[iconName] or UIStyle.FoodIcons[iconName])
	push({ Kind = if kind and PRIORITY[kind] then kind else kindOf(headline), Headline = headline, Icon = icon })
end)

-- Spec 4.5: one of your trophies was lifted off your nest. A red toast; tapping it starts tracking
-- (FlightClient's pointer and highlight, MatchClient's minimap target read the part's TrackUntil).
remotes:WaitForChild("TrophyTaken").OnClientEvent:Connect(function(part: BasePart, seconds: number, thief: Player?, itemName: string?)
	local takenAt = os.clock()
	push({
		Kind = "Danger",
		Headline = string.format("%s stolen! %s to track", itemName or "Trophy", if touch then "Tap" else "Click"),
		Icon = UIStyle.FoodIcons[itemName or ""] or UIStyle.Icons.Target,
		Seconds = Config.Raid.StolenBannerSeconds,
		Action = function()
			part:SetAttribute("TrackUntil", takenAt + seconds) -- a local attribute: only this client sees it
		end,
	})
end)

toastTap.Activated:Connect(function()
	local item = showing
	if item and item.Action then
		item.Action()
		showing = nil
		showToken += 1
		toastFrame.Visible = false
		showNext()
	end
end)

-- Update --------------------------------------------------------------------

-- Roblox's chat window (PC), in HUD points, or nil when it is closed or on a touch screen. Its real bounds, never
-- an assumed size, so nothing of ours overlaps it.
local function chatBounds(scale: number): Rect?
	if touch or not chatWindow or not chatWindow.Enabled then
		return nil
	end
	-- A closed chat window keeps its size: ask whether it is open.
	local okActive, active = pcall(function()
		return game:GetService("StarterGui"):GetCore("ChatActive")
	end)
	if okActive and active == false then
		return nil
	end
	local ok, at, size = pcall(function()
		return chatWindow.AbsolutePosition, chatWindow.AbsoluteSize
	end)
	if not ok or size.X <= 0 or size.Y <= 0 then
		return nil
	end
	return Rect.new(at / scale, (at + size) / scale)
end

local wasAffordable = false

local function update()
	local now = Workspace:GetServerTimeNow()
	local list = ranked()
	local scale = math.max(hudScale.Scale, 0.01)

	-- Score.
	local rank = table.find(list, player) or 1
	rankLabel.Text = "#" .. rank
	scoreLabel.Text = commas(stat(player, "Score"))
	local income = player:GetAttribute("Income") or 0
	incomeLabel.Text = string.format("+%s/s", if income < 10 then string.format("%.1f", income) else tostring(math.floor(income)))
	incomeLabel.TextColor3 = if player:GetAttribute("GuideStep") == 4 then C.Yellow else C.White -- yellow in guide step 5.4
	if not topbarSafe then
		local inset = GuiService.TopbarInset
		strip.Position = UDim2.fromOffset(inset.Min.X / topScale.Scale, inset.Min.Y / topScale.Scale)
		strip.Size = UDim2.fromOffset(inset.Width / topScale.Scale, inset.Height / topScale.Scale)
	end
	-- The timer pair, centred on the screen: the strip starts after Roblox's buttons, so shift by its left edge.
	local ts = math.max(topScale.Scale, 0.01)
	local screenWidth = Workspace.CurrentCamera.ViewportSize.X
	topCentre.Position = UDim2.new(0, (screenWidth / 2 - strip.AbsolutePosition.X) / ts, 0.5, 0)
	-- Income goes first when the score chip would come within H.Gap of the timer pair.
	local incomeWidth = (incomeLabel.TextBounds.X + incomeGap.AbsoluteSize.X) / ts + 2 * H.Gap
	local chipWidth = scoreTap.AbsoluteSize.X / ts - (if incomeLabel.Visible then incomeWidth else 0)
	local pairLeft = (topCentre.AbsolutePosition.X - strip.AbsolutePosition.X) / ts
	local fits = H.Margin + chipWidth + incomeWidth <= pairLeft - H.Gap
	incomeLabel.Visible, incomeGap.Visible = fits, fits

	-- Top left, under the strip (and under the chat window on PC): the top 5 and the feed. Reading only.
	local chat = chatBounds(scale)
	local topY = if chat and chat.Min.X < 240 then chat.Max.Y + H.Gap else H.Margin
	top5.Position = UDim2.fromOffset(H.Margin, topY)
	feed.Position = UDim2.fromOffset(H.Margin, topY)
	local hype = player.PlayerGui:FindFirstChild("FlockHeistHype")
	local countdown = hype and hype:FindFirstChild("Countdown")
	if countdown and countdown.Visible then
		top5.Visible = false -- the countdown sits where the list would open
	end
	if top5.Visible then
		local leaderId = sharedFolder:GetAttribute("MatchLeader")
		for index, row in topRows do
			local p = list[index]
			row.Frame.Visible = p ~= nil
			if p then
				local you = p == player
				row.Name.Text = string.format("%d  %s", index, if you then "You" else p.DisplayName)
				row.Crown.Visible = p.UserId == leaderId
				row.Score.Text = commas(stat(p, "Score"))
				row.Name.TextColor3 = if you then C.Yellow else C.White
				row.Score.TextColor3 = row.Name.TextColor3
			end
		end
	end

	-- Upgrades: icon, rim and Crumbs badge turn yellow, with one pulse, only when something is affordable.
	local crumbs = stat(player, "Crumbs")
	local cheapest = cheapestCost()
	local affordable = cheapest ~= nil and crumbs >= cheapest
	crumbsLabel.Text = commas(crumbs)
	local accent = if affordable then C.Yellow else C.White
	upgrades.Line.setColor(accent)
	upgrades.Rim.Color = accent
	crumbsBadge.BackgroundColor3 = accent
	if affordable and not wasAffordable then
		upgradesPop.Scale = H.PulseScale
		TweenService:Create(upgradesPop, TweenInfo.new(H.PulseSeconds, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	wasAffordable = affordable
	-- WildPigeons growth: no Upgrades button, no spendable Crumbs (Crumbs are only the score); Lock moves left.
	local shop = isShop()
	upgrades.Button.Visible = shop
	if not shop and panelOpen then
		setUpgradesOpen(false)
	end
	if panel.Visible then
		sizePanel()
		refreshPanel()
	end
	-- Bottom left: Upgrades then Lock, H.Gap apart, faces on the bottom margin. Phone: just right of the move stick's
	-- visible ring, with Config.Hud.StickGap between. PC: in the corner, clear of the chat window.
	local view = gui.AbsoluteSize / scale
	local faceInset = (H.HitArea - H.RoundButton) / 2 -- the hit area is at least as big as the face
	local bottomY = view.Y - H.Margin - H.RoundButton - faceInset
	local startX = H.Margin - faceInset
	local ring = if touch then stickRing(scale) else nil
	if ring then
		startX = ring.Max.X + H.StickGap - faceInset -- just right of the visible ring; they sit on the stick zone and take their own taps
	end
	if chat and chat.Max.Y > bottomY and chat.Min.Y < view.Y then
		startX = math.max(startX, chat.Max.X + H.Gap)
	end
	upgrades.Button.Position = UDim2.fromOffset(startX, bottomY)
	local x = if shop then startX + H.RoundButton + H.Gap else startX
	upgradesKey.Visible, lockKey.Visible = not touch, not touch
	lock.Button.Position = UDim2.fromOffset(x, bottomY)

	-- Lock: no text. Ready white icon; protected green with a draining ring; recharging grey with a
	-- filling ring; raided red and pulsing; switched off (Golden Hour) grey.
	local lockedFor = (player:GetAttribute("LockedUntil") or 0) - now
	local readyIn = (player:GetAttribute("LockReadyAt") or 0) - now
	local off = player:GetAttribute("LockOff")
	local face = lock.Face
	lockPop.Scale = 1
	if os.clock() < raidUntil and lockedFor <= 0 and readyIn <= 0 and not off then
		face.BackgroundColor3, face.BackgroundTransparency = C.Red, 0
		lockPop.Scale = 1 + 0.15 * math.abs(math.sin(os.clock() * math.pi / H.RaidPulseSeconds))
		setLockRing(0, C.White)
	elseif off then
		face.BackgroundColor3, face.BackgroundTransparency = C.Grey, 0.2
		setLockRing(0, C.White)
	elseif lockedFor > 0 then
		face.BackgroundColor3, face.BackgroundTransparency = C.Green, 0
		setLockRing(lockedFor / Config.Lock.DurationSeconds, C.Green)
	elseif readyIn > 0 then
		face.BackgroundColor3, face.BackgroundTransparency = C.Grey, 0.2
		setLockRing(1 - readyIn / Config.Lock.RechargeSeconds, C.White)
	else
		face.BackgroundColor3, face.BackgroundTransparency = C.Charcoal, 1 - H.RoundOpacity
		setLockRing(0, C.White)
	end

	-- Timer.
	local state = sharedFolder:GetAttribute("MatchState")
	timerLabel.TextColor3 = if state == "Intermission" then C.Yellow else C.White -- yellow: time to the next match
	if state == "Running" then
		timerLabel.Text = clock(sharedFolder:GetAttribute("MatchPausedLeft") or (sharedFolder:GetAttribute("MatchEndsAt") or now) - now) -- paused by an admin: frozen
	elseif state == "Intermission" then
		timerLabel.Text = clock((sharedFolder:GetAttribute("NextMatchAt") or now) - now)
	else
		timerLabel.Text = "--:--"
	end

	-- The toast: H.Gap under the timer chip, screen-centred. It stays centred and narrows (the text truncates) to keep
	-- clear of the minimap and of the Upgrades panel, the top 5 and (PC) the chat window on the left.
	local timerBottom = (timerChip.AbsolutePosition.Y + timerChip.AbsoluteSize.Y - gui.AbsolutePosition.Y) / scale
	toastFrame.Position = UDim2.new(0.5, 0, 0, math.max(0, timerBottom) + H.Gap)
	local leftEdge = H.Margin
	if panel.Visible then
		leftEdge = (panel.AbsolutePosition.X + panel.AbsoluteSize.X - gui.AbsolutePosition.X) / scale
	elseif top5.Visible then
		leftEdge = top5.Position.X.Offset + top5.Size.X.Offset
	elseif chat and chat.Min.Y < timerBottom + H.Gap + H.ChipHeight then
		leftEdge = chat.Max.X
	end
	local rightEdge = H.Margin + UIStyle.minimapSize()
	toastMaxWidth = math.max(H.ToastMinWidth, view.X - 2 * (math.max(leftEdge, rightEdge) + H.Gap))
	if toastFrame.Visible then
		layoutToast()
	end

	-- Toasts give way to a banner and come back after it. The guide's hint (GuideClient sets GuideText)
	-- shows whenever the slot is free, and goes when its step is done.
	local guideText = player:GetAttribute("GuideText")
	if showing and showing.Sticky and showing.Headline ~= guideText then
		showing = nil
		toastFrame.Visible = false
	end
	if bannerUp() then
		if showing then
			if not showing.Sticky then
				enqueue(showing)
			end
			showing = nil
			showToken += 1 -- its timer no longer applies
			toastFrame.Visible = false
		end
	elseif not showing and #queue > 0 then
		showNext()
	elseif not showing and guideText then
		display({ Kind = "Hint", Headline = guideText, Icon = UIStyle.Icons.Bird, Sticky = true })
	end

	-- Order Up: the food's icon, "x3" and the seconds left (the name only for food without an icon).
	local orderName = sharedFolder:GetAttribute("OrderLoot")
	local endsAt = sharedFolder:GetAttribute("OrderEndsAt")
	if orderName and endsAt and now < endsAt then
		local foodIcon, glyph = UIStyle.foodIcon(orderName)
		orderIcon.Image = foodIcon or ""
		orderIcon.Visible = foodIcon ~= nil
		orderLabel.Text = string.format("%sx%d  %ds", glyph or "", Config.Order.Multiplier, math.ceil(endsAt - now))
		orderRow.Visible = true
	else
		orderRow.Visible = false
	end

	-- The feed is the least urgent thing: it steps aside while a toast, a pointer or the countdown shows.
	feed.Visible = not toastFrame.Visible and not top5.Visible and gui:GetAttribute("PointerShown") ~= true and not bannerUp()
end

RunService.RenderStepped:Connect(update)
