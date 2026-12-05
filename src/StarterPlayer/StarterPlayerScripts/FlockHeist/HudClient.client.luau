--!nonstrict
-- HudClient: the in-match HUD, a quiet layer (Config.Hud), Version D style: pills (charcoal 55%, thin light outline,
-- white text with a thin dark outline), thin white line icons, colour only for state (yellow = tap me / affordable /
-- reward, red = danger).
-- It owns the HUD root, the ScreenGui "FlockHeistHud" with the one UIScale (UIStyle.attachHudScale);
-- FlightClient (action buttons) puts its pieces in it too; MatchClient puts the compass on the top bar strip.
--
-- Layout v4 (UI Polish Spec v2):
--   Top left     the score pill (score and crumb, green income under them), Order Up (or your chick's craving) under
--                that; on a phone the group fades while chat is open. A bank's reward pop flies into the score.
--   Top right    the timer pill, the standings pill under it (top 3, crown on first, "You" in yellow as a 4th row when
--                you are lower; tap for the full list), the funny feed under them (outlined text), on the right margin.
--   Top centre   the compass (MatchClient); one toast pill under it (danger > reward > hint; danger has a red outline
--                and stays while a human is still chasing you; the raid banner can be tapped to track the trophy;
--                the guide's hint when the slot is free). Too wide for the gap between the top groups, it drops under them.
--   Phone, bottom left: Upgrades (no ring; Crumbs badge, yellow when something is affordable) and Lock (teal ring:
--                full when ready, draining while protected, filling while recharging; red and pulsing while you are
--                raided; faint, with a small house, while too far from your nest to lock), right of the move stick.
--   PC, bottom centre: U Upgrades and L Lock as round keycaps with labels at the end of the key row
--                (UIStyle.keyRowOffset); PC chat keeps the bottom left.
--
-- The Upgrades panel is a menu: it keeps the chunky look and lives in its own ScreenGui, FlockHeistMenu.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TextService = game:GetService("TextService")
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
local L = UIStyle.Layout

local touch = UIStyle.isTouch()

-- Spec 4 "Chat and the score": on PC Roblox's chat window goes to the bottom left (its default is top left, where the
-- score column hangs) and the key row is centred, so the bottom left is the chat's alone. On a phone the bottom left is
-- the move stick: chat keeps its default top left, opens only when tapped, and the score group fades meanwhile
-- (update()). Guarded: some places have no TextChatService chat.
local chatWindow = nil
local chatBaseWidth = 0 -- the chat window's width in pixels at WidthScale 1, learned from its AbsoluteSize
local function placeChat()
	if chatWindow then
		chatWindow.VerticalAlignment = if touch then Enum.VerticalAlignment.Top else Enum.VerticalAlignment.Bottom
		chatWindow.HorizontalAlignment = Enum.HorizontalAlignment.Left
	end
end
task.spawn(pcall, function()
	local found = game:GetService("TextChatService"):WaitForChild("ChatWindowConfiguration", 10) -- may replicate a moment after us
	if found and found:IsA("ChatWindowConfiguration") then
		chatWindow = found
		placeChat()
		local function measure()
			if found.WidthScale > 0 and found.AbsoluteSize.X > 0 then
				chatBaseWidth = found.AbsoluteSize.X / found.WidthScale
			end
		end
		found:GetPropertyChangedSignal("AbsoluteSize"):Connect(measure)
		measure()
	end
end)

-- Follows the device (a touch laptop, or Studio's emulator), so the layout switches with it.
pcall(function()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		touch = UIStyle.isTouch()
		placeChat()
	end)
end)

-- The HUD is designed for landscape only; phones may not turn to portrait.
player:WaitForChild("PlayerGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor
-- Roblox's health bar is off (birds are never hurt); MatchClient turns the player list off, FlightClient the jump
-- button (JumpHeight 0).
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
end)

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- everything stays below Roblox's top bar (menu button)
gui.DisplayOrder = 2 -- above Roblox's invisible move-stick touch area, so taps land
gui.Parent = player:WaitForChild("PlayerGui")
local hudScale = UIStyle.attachHudScale(gui)

-- Read at the top, press at the bottom. Nothing pressable sits in the top half except the standings.
--   Top bar strip  (FlockHeistTopbar: the strip between Roblox's own top-bar buttons) holds the two top columns, so
--                  the left one starts H.Margin right of Roblox's buttons at their real inset.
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

-- A column hanging from the strip: its first pill is centred on the strip, the rest stack under it H.Gap apart.
-- The left one is a CanvasGroup so it can fade as one while phone chat is open; its padding keeps the pills' outlines
-- and the score's pulse inside it (a CanvasGroup clips), and its position takes the padding back.
local FADE_PAD, FADE_PAD_RIGHT = L.ScoreFadePad, L.ScoreFadePadRight
local function column(name: string, firstHeight: number, right: boolean): GuiObject
	local f = Instance.new(if right then "Frame" else "CanvasGroup")
	f.Name = name
	f.BackgroundTransparency = 1
	f.AutomaticSize = Enum.AutomaticSize.XY
	f.AnchorPoint = Vector2.new(if right then 1 else 0, 0)
	f.Position = if right then UDim2.new(1, -H.Margin, 0.5, -firstHeight / 2) else UDim2.new(0, H.Margin - FADE_PAD, 0.5, -firstHeight / 2 - FADE_PAD)
	f.Parent = strip
	if not right then
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft, pad.PaddingTop, pad.PaddingBottom = UDim.new(0, FADE_PAD), UDim.new(0, FADE_PAD), UDim.new(0, FADE_PAD)
		pad.PaddingRight = UDim.new(0, FADE_PAD_RIGHT)
		pad.Parent = f
	end
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, H.Gap)
	layout.HorizontalAlignment = if right then Enum.HorizontalAlignment.Right else Enum.HorizontalAlignment.Left
	layout.Parent = f
	return f
end
local leftColumn = column("TopLeft", H.ScorePillHeight, false)
local rightColumn = column("TopRight", H.TimerHeight, true)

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

local function stat(p: Instance, name: string): number -- a Player or a bot's Folder (both hold leaderstats)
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

-- Every bird, bots too (UIStyle.birds), best score first.
local function ranked()
	local list = UIStyle.birds()
	table.sort(list, function(a, b)
		local sa, sb = stat(a.Instance, "Score"), stat(b.Instance, "Score")
		if sa ~= sb then
			return sa > sb
		end
		if a.Bot ~= b.Bot then
			return not a.Bot -- a tie: players before bots (MatchService orders the results the same way)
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

-- Top left, H.Margin right of Roblox's top-bar buttons (the strip starts at their real inset): one score pill, one
-- line (UI Kit v1): the crumb, the score, the green income, the heat dots. Reading only (the standings are the tap).
local scorePill = UIStyle.infoChip({ Name = "ScorePill", Size = UDim2.fromOffset(0, H.ScorePillHeight), LayoutOrder = 1, Parent = leftColumn })
chipRow(scorePill, 4)
UIStyle.icon({ Name = "Crumb", Image = UIStyle.Kit.Images.Crumb, Size = UDim2.fromOffset(H.ScoreIcon, H.ScoreIcon), LayoutOrder = 1, Parent = scorePill })
local scoreLabel = chipText({ Name = "Score", TextSize = H.ScoreText, LayoutOrder = 2, Parent = scorePill })
scoreLabel.Size = UDim2.fromOffset(0, H.ScorePillHeight)
-- Chick mode: a plate icon and the count of items waiting on your nest take the income's place (update()).
-- shortcut: the nest icon stands in for a plate until the kit has one.
local plateIcon = UIStyle.icon({ Name = "Plate", Image = UIStyle.Icons.House, Size = UDim2.fromOffset(H.PlateIcon, H.PlateIcon), LayoutOrder = 3, Parent = scorePill })
plateIcon.Visible = false
local incomeLabel = chipText({ Name = "Income", TextSize = H.ScoreIncomeText, LayoutOrder = 4, Parent = scorePill })
incomeLabel.Size = UDim2.fromOffset(0, H.ScorePillHeight)

-- Heat (spec 4 "Heat dots"): three small dots at the end of the score pill, filling from the left. None under
-- UIStyle.Layout.HeatShowFrom of the server's Heat; then one dot per place of its HeatLevel in Config.Heat.Levels:
-- 1 grey (Calm), 2 yellow (Wary), 3 red and pulsing (update()) at Wanted.
local heatColumn = Instance.new("Frame")
heatColumn.Name = "Heat"
heatColumn.BackgroundTransparency = 1
heatColumn.AutomaticSize = Enum.AutomaticSize.XY
heatColumn.LayoutOrder = 5
heatColumn.Interactable = false
heatColumn.Parent = scorePill
local heatLayout = Instance.new("UIListLayout")
heatLayout.FillDirection = Enum.FillDirection.Horizontal
heatLayout.SortOrder = Enum.SortOrder.LayoutOrder
heatLayout.Padding = UDim.new(0, L.HeatPipGap)
heatLayout.Parent = heatColumn
local heatPulse = pulse(heatColumn)
local heatPips = {}
for index = 1, L.HeatPips do
	local pip = Instance.new("Frame")
	pip.Name = "Pip" .. index
	pip.Size = UDim2.fromOffset(L.HeatPip, L.HeatPip)
	pip.BackgroundTransparency = 1
	pip.LayoutOrder = index -- pip 1 on the left
	pip.Parent = heatColumn
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = pip
	local rim = Instance.new("UIStroke")
	rim.Color = C.White
	rim.Transparency = H.PillOutlineTransparency
	rim.Thickness = H.PillOutline
	rim.Parent = pip
	heatPips[index] = pip
end
local function showHeat()
	local levels = Config.Heat.Levels
	local place = 1
	for index, def in levels do
		if def.Name == player:GetAttribute("HeatLevel") then
			place = index
		end
	end
	local lit = if (player:GetAttribute("Heat") or 0) < L.HeatShowFrom then 0 else math.min(place, L.HeatPips)
	local color = ({ C.Grey, C.Yellow, C.Red })[lit] or C.Red
	for index, pip in heatPips do
		pip.BackgroundColor3 = color
		pip.BackgroundTransparency = if index <= lit then 0 else 1
	end
end
player:GetAttributeChangedSignal("HeatLevel"):Connect(showHeat)
player:GetAttributeChangedSignal("Heat"):Connect(showHeat)
showHeat()

-- Standings, under the timer: the top 3 (crown on the match leader), and "You" in yellow as a 4th row when you are
-- lower. Tap or click it for the full list (UIStyle.Layout.StandingsMaxRows), which closes by itself.
local standings = UIStyle.infoChip({ ClassName = "TextButton", Name = "Standings", Size = UDim2.fromOffset(L.StandingsWidth, 0), LayoutOrder = 2, Parent = rightColumn })
standings:FindFirstChildOfClass("UICorner").CornerRadius = UDim.new(0, L.ListCorner) -- fwjelaa-ignore: findfirstchild-chain (infoChip always makes it)
local standingRows = {}
for index = 1, L.StandingsMaxRows + 1 do
	local row = Instance.new("Frame")
	row.Name = "Row" .. index
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, -2 * H.Top5Padding, 0, H.Top5Row)
	row.Position = UDim2.fromOffset(H.Top5Padding, H.Top5Padding + H.Top5Row * (index - 1))
	row.Interactable = false
	row.Parent = standings
	local nameX = L.StandingsRank + L.StandingsGap + L.StandingsCrown + L.StandingsGap
	local rank = text({ Name = "Rank", TextSize = L.StandingsText, Stroke = H.ChipTextStroke, XAlign = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(L.StandingsRank, H.Top5Row), Parent = row })
	local crown = UIStyle.icon({ Image = UIStyle.Icons.Crown, Size = UDim2.fromOffset(L.StandingsCrown, L.StandingsCrown), Position = UDim2.new(0, L.StandingsRank + L.StandingsGap, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row, Visible = false })
	local name = text({ Name = "Name", TextSize = L.StandingsText, Stroke = H.ChipTextStroke, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -(nameX + L.StandingsScore + L.StandingsGap), 1, 0), Position = UDim2.fromOffset(nameX, 0), Parent = row })
	local score = text({ Name = "Score", TextSize = L.StandingsText, Stroke = H.ChipTextStroke, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(L.StandingsScore, H.Top5Row), Position = UDim2.new(1, -L.StandingsScore, 0, 0), Parent = row })
	name.TextTruncate = Enum.TextTruncate.AtEnd
	standingRows[index] = { Frame = row, Rank = rank, Name = name, Score = score, Crown = crown }
end
local standingsFull = false
-- Settings (Config.Settings): a button at the foot of the full list, so the HUD gets no button of its own.
local standingsSettings = UIStyle.infoChip({ ClassName = "TextButton", Name = "Settings", Size = UDim2.new(1, -2 * H.Top5Padding, 0, L.StandingsSettingsHeight), Visible = false, Parent = standings })
text({ Name = "Label", Text = Config.Settings.ButtonLabel, TextSize = L.StandingsText, Stroke = H.ChipTextStroke, Parent = standingsSettings })
standingsSettings.Activated:Connect(function()
	standingsFull = false
	UIStyle.openSettings()
end)
local standingsToken = 0
standings.Activated:Connect(function()
	standingsFull = not standingsFull
	standingsToken += 1
	local token = standingsToken
	task.delay(H.Top5Seconds, function()
		if token == standingsToken then
			standingsFull = false
		end
	end)
end)

-- Upgrades and Lock ---------------------------------------------------------

-- Phone: two 44-point round buttons H.Gap apart, right of the move stick, faces on the bottom margin. PC: round
-- keycaps (U, L) at the end of the centred key row, labels under them. Spendable Crumbs are a badge on Upgrades'
-- top-right corner. Upgrades has no ring; Lock has a teal ring (drawn as dots while it drains or refills).
-- Phone, first match: a 12-point label under each. PC: always.
local upgrades = UIStyle.roundButton({ Name = "Upgrades", Size = H.RoundButton, Icon = UIStyle.Kit.Images.GlyphUpgrades, Rim = 0, Parent = bottomLeft })
local upgradesPop = pulse(upgrades.Face)
local crumbsBadge, crumbsLabel = UIStyle.pill("0", upgrades.Face, H.Badge)
local lock = UIStyle.roundButton({ Name = "Lock", Size = H.RoundButton, Icon = UIStyle.Kit.Images.GlyphLock, RimColor = H.LockRing, Parent = bottomLeft })
local lockPop = pulse(lock.Face)
local setLockRing = UIStyle.dotRing(lock.Face, H.LockRingDots, H.RoundButton / 2 + H.ActionOutline / 2, H.LockRingDot)
-- Too far from your nest: a small house on the face's bottom-right edge (spec 3).
local lockHouse = UIStyle.icon({ Name = "House", Image = UIStyle.Icons.House, Size = UDim2.fromOffset(L.LockHouse, L.LockHouse), Position = UDim2.fromScale(L.LockHouseAt, L.LockHouseAt), AnchorPoint = Vector2.new(0.5, 0.5), Parent = lock.Face, Visible = false })
lockHouse.ZIndex = 3
-- PC: the key on the face, in place of the icon.
local function keyLabel(face: GuiObject, key: string): TextLabel
	return UIStyle.chipText({ Name = "Key", Text = key, TextSize = if #key > 1 then L.KeyTextLong else L.KeyText, Size = UDim2.fromScale(1, 1), Parent = face, Visible = false })
end
local upgradesKey = keyLabel(upgrades.Face, UIStyle.KeyRow.Keys.Upgrades)
local lockKey = keyLabel(lock.Face, UIStyle.KeyRow.Keys.Lock)
local function caption(button: GuiObject, label: string): TextLabel
	local t = UIStyle.hudText({ Name = "Caption", Text = label, TextSize = H.LabelText, Size = UDim2.fromOffset(UIStyle.KeyRow.Size + UIStyle.KeyRow.Gap, H.ActionLabelLift), Position = UDim2.new(0.5, 0, 0.5, H.RoundButton / 2), AnchorPoint = Vector2.new(0.5, 0), Parent = button })
	t.Interactable = false
	return t
end
local upgradesCaption = caption(upgrades.Button, "Upgrades")
local lockCaption = caption(lock.Button, "Lock")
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

-- The funny feed (Config.Feed): top right under the timer and standings, outlined white text at the small HUD size,
-- no plate, right-aligned, truncated at H.FeedWidth. Each line is a CanvasGroup so text and outline fade as one.
local FEED_LINES = if touch then Config.Feed.LinesTouch else Config.Feed.LinesPC
local FEED_ROW = H.SmallText + 2 * L.FeedTextInset -- room for the text outline
local feed = Instance.new("Frame")
feed.Name = "Feed"
feed.BackgroundTransparency = 1
feed.Size = UDim2.fromOffset(H.FeedWidth, FEED_ROW * FEED_LINES)
feed.LayoutOrder = 3 -- top right, under the timer and the standings
feed.Interactable = false
feed.Parent = rightColumn
local feedLayout = Instance.new("UIListLayout")
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.Parent = feed

local feedCount = 0
remotes:WaitForChild("Feed").OnClientEvent:Connect(function(line: string)
	local combat = Config.Feed
	feedCount += 1
	local row = Instance.new("CanvasGroup") -- fades as one
	row.Name = "Line" .. feedCount
	row.LayoutOrder = feedCount
	row.Size = UDim2.new(1, 0, 0, FEED_ROW)
	row.BackgroundTransparency = 1
	local label = UIStyle.chipText({ Name = "Text", Text = line, TextSize = H.SmallText, Size = UDim2.new(1, -2 * L.FeedTextInset, 1, 0), Position = UDim2.fromOffset(L.FeedTextInset, 0), Parent = row })
	label.TextXAlignment = Enum.TextXAlignment.Right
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
	task.delay(combat.Seconds, function()
		if row.Parent then
			TweenService:Create(row, TweenInfo.new(combat.FadeSeconds), { GroupTransparency = 1 }):Play()
			task.wait(combat.FadeSeconds)
			row:Destroy()
		end
	end)
end)

-- Timer and Order Up --------------------------------------------------------

-- Top right: the timer pill (just the time, UI Kit v1), the standings under it. Top left, under the score: Order Up.
local timerChip = UIStyle.infoChip({ Name = "TimerChip", Size = UDim2.fromOffset(0, H.TimerHeight), LayoutOrder = 1, Parent = rightColumn })
chipRow(timerChip, 4)
local timerLabel = chipText({ Name = "Timer", TextSize = H.TimerText, LayoutOrder = 2, Parent = timerChip })
timerLabel.Size = UDim2.fromOffset(0, H.TimerHeight)
-- The match's decree (Config.Decrees, DecreeService's Decree attribute): its icon left of the time, all match.
local decreeIcon, setDecreeIcon = UIStyle.iconView({ Name = "Decree", Size = UDim2.fromOffset(L.DecreeIcon, L.DecreeIcon), LayoutOrder = 1, Parent = timerChip })
local function refreshDecree()
	local def = Config.Decrees.List[sharedFolder:GetAttribute("Decree") or ""]
	decreeIcon.Visible = def ~= nil
	setDecreeIcon(def and def.Icon)
end
sharedFolder:GetAttributeChangedSignal("Decree"):Connect(refreshDecree)
refreshDecree()
-- Order Up: the food's icon, "x3" in yellow and the seconds left.
local orderRow = UIStyle.infoChip({ Name = "Order", Size = UDim2.fromOffset(0, H.OrderHeight), LayoutOrder = 2, Parent = leftColumn, Visible = false })
chipRow(orderRow, 4)
local orderIcon = UIStyle.icon({ Size = UDim2.fromOffset(H.ChipIcon + 4, H.ChipIcon + 4), LayoutOrder = 1, Parent = orderRow })
local orderLabel = chipText({ Name = "Text", TextSize = H.OrderMultText, Color = C.Yellow, LayoutOrder = 2, Parent = orderRow })
orderLabel.Size = UDim2.fromOffset(0, H.OrderHeight)
local orderTime = chipText({ Name = "Time", TextSize = H.OrderTimeText, LayoutOrder = 3, Parent = orderRow })
orderTime.Size = UDim2.fromOffset(0, H.OrderHeight)

-- Toasts --------------------------------------------------------------------

local PRIORITY = { Danger = 3, Reward = 2, Craving = 2, Decree = 2, Hint = 1, Flock = 0 } -- Craving (a new chick craving) and Decree: a green outline
-- Flock (named pigeons): the lowest. It shows only on a free slot, at most one every Config.PigeonNames.ToastGapSeconds,
-- and is dropped otherwise: it never waits and never replaces anything.
local lastFlockAt = -math.huge
local TOAST_ICON = { Danger = UIStyle.Icons.Warning, Reward = UIStyle.Kit.Images.Crumb }

-- shortcut: the server sends plain text, so the kind is guessed from words in it. Give Notify a kind
-- argument at each call site if a toast ever lands in the wrong colour.
-- Red is only for danger: being raided. Everything else is white.
local DANGER_WORDS = { "raided you" }
-- The raid banner (spec v2 section 3), from RaidAlert while the raid is happening.
local RAID_TEXT = "%s is raiding your nest!"
local RAID_TEXT_NO_THIEF = "Your nest is being raided!" -- the Guardian alarm sends no thief
local TAP_TO_TRACK = "Tap to track" -- the raid banner's small second line, when it can track the trophy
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

-- The toast: an info pill at the top centre, screen-centred. Its outline is red for danger (red is only for danger),
-- yellow for rewards. Its width follows the rendered text, capped by a size constraint (the text truncates past it);
-- update() drops it under the top groups when it is wider than the gap between them.
-- A toast with an Action (a raid banner with a trophy to track) can be tapped: the chip is the button, pressable only then.
local TOAST_ICON_SIZE = H.ChipIcon + 4 -- a Danger toast (the banner) uses H.BannerIcon
local toastFrame = UIStyle.infoChip({ ClassName = "TextButton", Name = "Toast", Size = UDim2.fromOffset(0, H.ChipHeight), Position = UDim2.new(0.5, 0, 0, H.Margin), AnchorPoint = Vector2.new(0.5, 0), Parent = gui, Visible = false })
chipRow(toastFrame, 4)
local toastOutline = toastFrame:WaitForChild("Outline") :: UIStroke
local toastTap = toastFrame
local toastIcon = UIStyle.icon({ Name = "Icon", Size = UDim2.fromOffset(TOAST_ICON_SIZE, TOAST_ICON_SIZE), LayoutOrder = 1, Parent = toastFrame })
local toastText = chipText({ Name = "Headline", TextSize = H.ToastText, LayoutOrder = 2, Parent = toastFrame })
toastText.TextTruncate = Enum.TextTruncate.AtEnd
local toastLimit = Instance.new("UISizeConstraint")
toastLimit.Parent = toastText
local toastMaxWidth = H.ToastMinWidth -- update() sets it from the screen

local queue = {} -- waiting toasts, highest priority first
local showing = nil -- { Kind, Headline, Icon, Seconds, Action, Track, Sticky }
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
	local icon = if toastIcon.Visible then toastIcon.Size.X.Offset + 4 else 0
	toastLimit.MaxSize = Vector2.new(math.max(0, toastMaxWidth - 2 * H.ChipPadding - icon), math.huge)
end

local function display(item)
	showing = item
	item.ShownAt = os.clock() -- push() works out a cut-in toast's time left from it
	showToken += 1
	local token = showToken
	local image = item.Icon or TOAST_ICON[item.Kind]
	toastIcon.Image = image or ""
	toastIcon.Visible = toastIcon.Image ~= ""
	-- The danger banner (UI Kit v1 section 7): taller, a bigger warning, smaller text.
	local banner = item.Kind == "Danger"
	local iconSize = if banner then H.BannerIcon else TOAST_ICON_SIZE
	toastIcon.Size = UDim2.fromOffset(iconSize, iconSize)
	local textSize = if banner then H.BannerText else H.ToastText
	toastText:SetAttribute("BaseTextSize", textSize)
	toastText.TextSize = math.max(textSize, math.ceil(H.MinTextPx / UIStyle.hudScale())) -- as attachHudScale would
	-- A tappable raid banner gets a small second line saying so; the chip grows to fit it.
	local tappable = item.Action ~= nil
	local base = if banner then H.BannerHeight else H.ChipHeight
	local height = if tappable then base + H.LabelText + 2 else base
	toastText.RichText = tappable
	toastText.Text = if tappable
		then (string.gsub(item.Headline, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" })) .. "\n" .. string.format('<font size="%d">%s</font>', H.LabelText, TAP_TO_TRACK)
		else item.Headline
	toastFrame.Size = UDim2.fromOffset(0, height)
	toastText.Size = UDim2.fromOffset(0, height)
	-- Version D: always the dark pill; the outline says the kind (red danger, yellow reward, the light one for hints).
	local color = if item.Kind == "Danger" then C.Red elseif item.Kind == "Reward" then C.Yellow elseif item.Kind == "Craving" or item.Kind == "Decree" then C.Green else nil
	toastOutline.Color = color or C.White
	toastOutline.Transparency = if color then 0 else H.PillOutlineTransparency
	toastOutline.Thickness = if color then H.ToastOutline else H.PillOutline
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
	while item and item.Track and not item.Track.Parent do
		item = table.remove(queue, 1) -- a raid banner whose trophy is gone (banked or destroyed) while it waited
	end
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
	if item.Kind == "Flock" then
		if bannerUp() or (showing and not showing.Sticky) or #queue > 0 or os.clock() - lastFlockAt < Config.PigeonNames.ToastGapSeconds then
			return
		end
		lastFlockAt = os.clock()
	end
	if bannerUp() then
		enqueue(item)
	elseif not showing or showing.Sticky then
		display(item) -- the guide's hint gives way to anything; update() brings it back
	elseif PRIORITY[item.Kind] > PRIORITY[showing.Kind] then
		display(item) -- danger cuts in; what was showing is dropped
	elseif item.Action and not showing.Action and item.Kind == showing.Kind then
		-- A tappable toast (a raid banner you can track from, whose window is already running) cuts in over a plain one
		-- of the same kind ("<name> raided you!", the Guardian alarm); the plain one comes back after it for the time it
		-- had left. It has no Action, so it can never cut in again itself.
		local left = (showing.Seconds or H.ToastSeconds) - (os.clock() - (showing.ShownAt or os.clock()))
		if left > 0 then
			local back = table.clone(showing)
			back.Seconds = left
			enqueue(back)
		end
		display(item)
	else
		enqueue(item)
	end
end

-- Reward pop ------------------------------------------------------------------
-- Version D: when your loot banks ("+N Crumbs" from CargoService), a golden "+N" with sparkles rises from the nest,
-- then flies into the score along a short sparkle trail, and the score counts up when it arrives. It takes the place
-- of the "+N Crumbs" toast. Its own ScreenGui ignores the inset, so its points are viewport pixels / scale.
local popGui = Instance.new("ScreenGui")
popGui.Name = "FlockHeistPop"
popGui.ResetOnSpawn = false
popGui.IgnoreGuiInset = true
popGui.DisplayOrder = 4 -- over the top bar, where the score is
popGui.Parent = player.PlayerGui
local popScale = UIStyle.attachHudScale(popGui)
local scorePop = pulse(scorePill)

local inFlight = 0 -- Crumbs of pops still flying: the score holds them back until they land
local shownScore = 0
local tickRate = 0

-- The score as drawn: it counts up to the real one over Config.Hud.ScoreTickSeconds, minus what is still flying.
local function scoreShown(dt: number): number
	local target = math.max(0, stat(player, "Score") - inFlight)
	if target < shownScore then
		if inFlight == 0 then
			shownScore = target -- a new match reset it (while a pop flies, the score may just not have replicated yet)
		end
	elseif target > shownScore then
		tickRate = math.max(tickRate, (target - shownScore) / H.ScoreTickSeconds)
		shownScore = math.min(target, shownScore + tickRate * dt)
	else
		tickRate = 0
	end
	return math.floor(shownScore)
end

local function sparkle(at: Vector2, size: number, drift: Vector2)
	local s = Instance.new("Frame")
	s.Name = "Sparkle"
	s.AnchorPoint = Vector2.new(0.5, 0.5)
	s.Position = UDim2.fromOffset(at.X, at.Y)
	s.Size = UDim2.fromOffset(size, size)
	s.Rotation = 45 -- a diamond
	s.BackgroundColor3 = if math.random() < 0.6 then C.Yellow else C.Cream
	s.BorderSizePixel = 0
	s.Interactable = false
	s.Parent = popGui
	local goal = { Position = UDim2.fromOffset(at.X + drift.X, at.Y + drift.Y), Size = UDim2.fromOffset(size * 0.3, size * 0.3), BackgroundTransparency = 0.7 }
	TweenService:Create(s, TweenInfo.new(H.PopSparkleSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.In), goal):Play()
	task.delay(H.PopSparkleSeconds, s.Destroy, s)
end

local function burst(at: Vector2, count: number, reach: number)
	for index = 1, count do
		local angle = (index / count + math.random() * 0.1) * 2 * math.pi
		sparkle(at, H.PopSparkle * (0.7 + math.random() * 0.5), Vector2.new(math.cos(angle), math.sin(angle)) * reach * (0.6 + math.random() * 0.4))
	end
end

-- Where the pop starts, in world space: over the nearest nest within Config.Hud.PopNestDistance (the one you landed
-- on), else over your bird.
local function popOrigin(): Vector3?
	local character = player.Character
	local root = character and character.PrimaryPart
	if not root then
		return nil
	end
	local best, bestDistance = nil, H.PopNestDistance
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		local distance = (nest.Position - root.Position).Magnitude
		if nest:IsA("BasePart") and nest:GetAttribute("OwnerId") and distance <= bestDistance then
			best, bestDistance = nest, distance
		end
	end
	return if best then best.Position + Vector3.new(0, best.Size.Y / 2 + 1.5, 0) else root.Position + Vector3.new(0, 2, 0)
end

local function rewardPop(value: number)
	local camera = Workspace.CurrentCamera
	local s = math.max(popScale.Scale, 0.01)
	local start = camera.ViewportSize / s / 2
	local origin = popOrigin()
	if origin then
		local point, onScreen = camera:WorldToViewportPoint(origin)
		if onScreen then
			start = Vector2.new(point.X, point.Y) / s
		end
	end
	inFlight += value
	-- The server's floating "+N" over the nest (Celebration) stays for everyone else; on a carrier's screen the pop
	-- replaces it. It can replicate just before or just after this message: hide the one there and any in the next second.
	-- shortcut: every bank shares the one Celebration part, so a bank elsewhere in the same second loses its "+N" here too.
	local celebration = Workspace:FindFirstChild("NestCelebration", true)
	if celebration then
		local function hideBillboard(child: Instance)
			if child:IsA("BillboardGui") then
				child.Enabled = false
			end
		end
		for _, child in celebration:GetChildren() do
			hideBillboard(child)
		end
		local hide = celebration.ChildAdded:Connect(hideBillboard)
		task.delay(1, hide.Disconnect, hide)
	end
	local label = UIStyle.label({ Name = "Pop", Text = "+" .. commas(value), TextSize = T.Number, Color = C.Yellow, Size = UDim2.fromOffset(200, T.Number + 8), Position = UDim2.fromOffset(start.X, start.Y), AnchorPoint = Vector2.new(0.5, 0.5), Parent = popGui })
	label.Interactable = false
	local outline = Instance.new("UIStroke")
	outline.Color = C.Charcoal
	outline.Thickness = H.Stroke
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	outline.Parent = label
	local size = Instance.new("UIScale")
	size.Scale = 0.3
	size.Parent = label
	burst(start, H.PopSparkles, 28)
	local risen = start - Vector2.new(0, H.PopRise)
	local rise = TweenInfo.new(H.PopRiseSeconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(label, rise, { Position = UDim2.fromOffset(risen.X, risen.Y) }):Play()
	TweenService:Create(size, rise, { Scale = 1 }):Play()
	task.delay(H.PopRiseSeconds + H.PopHoldSeconds, function()
		-- Into the score: along an arc, speeding up and shrinking, sparkles dropping behind it.
		local s2 = math.max(popScale.Scale, 0.01)
		local target = (scoreLabel.AbsolutePosition + scoreLabel.AbsoluteSize / 2 - popGui.AbsolutePosition) / s2
		local control = Vector2.new((risen.X + target.X) / 2, math.min(risen.Y, target.Y) - 40)
		local began, lastSparkle = os.clock(), 0
		while true do
			local t = math.min((os.clock() - began) / H.PopFlySeconds, 1)
			local e = t * t
			local p = risen * (1 - e) ^ 2 + control * (2 * (1 - e) * e) + target * (e * e)
			label.Position = UDim2.fromOffset(p.X, p.Y)
			size.Scale = 1 + (H.PopArriveScale - 1) * e
			if os.clock() - lastSparkle >= H.PopTrailEvery then
				lastSparkle = os.clock()
				sparkle(p + Vector2.new(math.random(-6, 6), math.random(-6, 6)), H.PopSparkle * (0.5 + math.random() * 0.5), Vector2.new(0, 6))
			end
			if t >= 1 then
				break
			end
			RunService.RenderStepped:Wait()
		end
		label:Destroy()
		inFlight -= value
		burst(target, 6, 18)
		scorePop.Scale = 1.15
		TweenService:Create(scorePop, TweenInfo.new(H.PulseSeconds, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
end

-- One line only: a server message's second line (an old hint detail) is dropped. Match events send their kind
-- ("Danger", "Reward", "Hint") and an icon name; other messages have their kind guessed from the words.
remotes:WaitForChild("Notify").OnClientEvent:Connect(function(message: string, kind: string?, iconName: string?)
	local headline = string.match(message, "^(.-)\n") or message
	local banked = string.match(headline, "^%+(%d+) Crumbs")
	if banked then
		rewardPop(tonumber(banked) :: number)
		if not string.find(headline, "%(x%d+%)") then
			return -- the pop is the reward: no toast, unless an Order Up multiplied it ("(x3)"), which only the toast says
		end
	end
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

-- Spec v2 section 3: the danger banner, one per theft (red outline and warning icon, under the compass); MatchClient
-- flashes the compass's house at the same time. A trophy lifted off your nest sends its part: tapping the banner tracks
-- it (FlightClient's highlight and MatchClient's compass marker read the part's local TrackUntil). The Guardian alarm
-- sends only the nest's position, and so does a theft whose trophy is gone already: not tappable.
-- thief: a Player, or a bot as a table { UserId, Name, DisplayName, Bot, Character }; either has DisplayName.
remotes:WaitForChild("RaidAlert").OnClientEvent:Connect(function(_nestPosition: Vector3, thief: any?, part: BasePart?, seconds: number?, _itemName: string?)
	local takenAt = os.clock()
	push({
		Kind = "Danger",
		Headline = if thief then string.format(RAID_TEXT, thief.DisplayName) else RAID_TEXT_NO_THIEF,
		Seconds = Config.Raid.AlertSeconds,
		Track = if part and part.Parent and seconds then part else nil, -- showNext() drops it if the trophy goes first
		Action = if part and part.Parent and seconds
			then function()
				if part.Parent then -- gone since (banked or destroyed): nothing to track
					part:SetAttribute("TrackUntil", takenAt + seconds) -- a local attribute: only this client sees it
				end
			end
			else nil,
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

-- A HUD element's box in `gui` points (it may live in the top bar's ScreenGui, which shares the scale).
local function box(element: GuiObject, scale: number): Rect
	local at = (element.AbsolutePosition - gui.AbsolutePosition) / scale
	return Rect.new(at, at + element.AbsoluteSize / scale)
end

-- One standings row: rank, crown on the match leader, name ("You" in yellow), score. Bots and players look the same.
local function setStanding(row, index: number, bird, leaderId: number?)
	local you = bird.Player == player
	local color = if you then C.Yellow else C.White
	row.Frame.Visible = true
	row.Rank.Text = tostring(index)
	row.Crown.Visible = bird.UserId == leaderId
	row.Name.Text = if you then "You" else bird.DisplayName
	row.Score.Text = commas(stat(bird.Instance, "Score"))
	row.Rank.TextColor3, row.Name.TextColor3, row.Score.TextColor3 = color, color, color
end

local wasAffordable = false
local chatOpen, chatCheckedAt = false, 0

local function update(dt: number)
	local now = Workspace:GetServerTimeNow()
	local list = ranked()
	local scale = math.max(hudScale.Scale, 0.01)

	-- Score: green income (yellow in guide step 5.4).
	scoreLabel.Text = commas(scoreShown(dt))
	local levels = Config.Heat.Levels
	heatPulse.Scale = if player:GetAttribute("HeatLevel") == levels[#levels].Name then 1 + L.HeatPulse * math.abs(math.sin(os.clock() * math.pi / H.RaidPulseSeconds)) else 1
	local income = player:GetAttribute("Income") or 0
	local chick = sharedFolder:GetAttribute("ChickMode") == true
	plateIcon.Visible = chick
	incomeLabel.Text = if chick
		then tostring(player:GetAttribute("PlateCount") or 0) -- items waiting on your plate
		else string.format("+%s/s", if income < 10 then string.format("%.1f", income) else tostring(math.floor(income)))
	incomeLabel.TextColor3 = if player:GetAttribute("GuideStep") == 4 then C.Yellow elseif chick then C.White else C.Green
	if not topbarSafe then
		local inset = GuiService.TopbarInset
		strip.Position = UDim2.fromOffset(inset.Min.X / topScale.Scale, inset.Min.Y / topScale.Scale)
		strip.Size = UDim2.fromOffset(inset.Width / topScale.Scale, inset.Height / topScale.Scale)
	end
	local view = gui.AbsoluteSize / scale

	-- PC: Roblox's chat window (bottom left) ends H.Gap left of the key row's first keycap (Flap), so they never
	-- overlap on a narrow screen (spec 4 "PC bottom"). Phone: its default width. Every frame, so it follows resizes.
	if chatWindow and chatBaseWidth > 0 then
		local flap = UIStyle.keyRowOffset("Flap")
		local want = 1
		if not touch and flap then
			local rowLeft = (view.X / 2 + flap.X - UIStyle.KeyRow.Size / 2 - H.Gap) * scale + gui.AbsolutePosition.X -- pixels
			want = math.clamp((rowLeft - chatWindow.AbsolutePosition.X) / chatBaseWidth, L.ChatMinWidthScale, 1)
		end
		if math.abs(chatWindow.WidthScale - want) > L.ChatWidthStep then
			pcall(function()
				chatWindow.WidthScale = want
			end)
		end
	end

	-- Phone: the score group fades out while Roblox's chat is open over it, and back when it closes.
	if os.clock() - chatCheckedAt >= L.ChatCheckSeconds then
		chatCheckedAt = os.clock()
		local ok, active = pcall(StarterGui.GetCore, StarterGui, "ChatActive")
		local open = touch and ok and active == true
		if open ~= chatOpen then
			chatOpen = open
			TweenService:Create(leftColumn, TweenInfo.new(L.ScoreFadeSeconds), { GroupTransparency = if open then 1 else 0 }):Play()
		end
	end

	-- Standings: the top 3 and you; the full list while opened. Shut during the countdown (toast slot).
	local hype = player.PlayerGui:FindFirstChild("FlockHeistHype")
	local countdown = hype and hype:FindFirstChild("Countdown")
	if countdown and countdown.Visible then
		standingsFull = false
	end
	local shownTop = math.min(#list, if standingsFull then L.StandingsMaxRows else L.StandingsTop)
	local leaderId = sharedFolder:GetAttribute("MatchLeader")
	for index, row in standingRows do
		row.Frame.Visible = false
		if index <= shownTop then
			setStanding(row, index, list[index], leaderId)
		end
	end
	local rank = 1
	for index, bird in list do
		if bird.Player == player then
			rank = index
		end
	end
	local rows = shownTop
	if rank > shownTop and list[rank] then
		rows += 1
		setStanding(standingRows[rows], rank, list[rank], leaderId) -- "You", lower down
	end
	local settingsShown = standingsFull and Config.Settings.Enabled
	standingsSettings.Visible = settingsShown
	standingsSettings.Position = UDim2.fromOffset(H.Top5Padding, H.Top5Row * rows + 2 * H.Top5Padding)
	standings.Size = UDim2.fromOffset(L.StandingsWidth, H.Top5Row * rows + 2 * H.Top5Padding + (if settingsShown then L.StandingsSettingsHeight + H.Top5Padding else 0))

	-- Upgrades: white chevrons, no ring; the Crumbs badge turns yellow, with one pulse, only when something is affordable.
	local crumbs = stat(player, "Crumbs")
	local cheapest = cheapestCost()
	local affordable = cheapest ~= nil and crumbs >= cheapest
	crumbsLabel.Text = commas(crumbs)
	crumbsBadge.BackgroundColor3 = if affordable then C.Yellow else C.White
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
	-- Phone: Upgrades then Lock, H.Gap apart, faces on the bottom margin, just right of the move stick's visible ring
	-- (Config.Hud.StickGap between). PC: round keycaps in the centred key row (UIStyle.keyRowOffset), labels under
	-- them on the bottom margin; the icon gives way to the key. Chat keeps the bottom left.
	local faceInset = (H.HitArea - H.RoundButton) / 2 -- the hit area is at least as big as the face
	local labels = not touch or player:GetAttribute("Guide") == true -- phone: labels in the first match only, the buttons rise to fit them
	upgradesCaption.Visible, lockCaption.Visible = labels, labels
	upgradesKey.Visible, lockKey.Visible = not touch, not touch
	upgrades.Icon.Visible, lock.Icon.Visible = touch, touch
	if touch then
		local bottomY = view.Y - H.Margin - H.RoundButton - faceInset - (if labels then H.ActionLabelLift else 0)
		local startX = H.Margin - faceInset
		local ring = stickRing(scale)
		if ring then
			startX = ring.Max.X + H.StickGap - faceInset -- just right of the visible ring; they sit on the stick zone and take their own taps
		end
		upgrades.Button.Position = UDim2.fromOffset(startX, bottomY)
		lock.Button.Position = UDim2.fromOffset(if shop then startX + H.RoundButton + H.Gap else startX, bottomY) -- WildPigeons: Lock moves left
	else
		for _, item in { { upgrades, "Upgrades" }, { lock, "Lock" } } do
			local at = UIStyle.keyRowOffset(item[2])
			if at then
				local hit = math.max(H.RoundButton, H.HitArea)
				item[1].Button.Position = UDim2.fromOffset(view.X / 2 + at.X - hit / 2, view.Y - at.Y - hit / 2)
			end
		end
	end

	-- Lock: dark face, white padlock (PC: the key), no text. Ready: a full teal ring. Active (protected): teal padlock,
	-- the ring drains. Recharging: the teal ring fills (dots), the padlock dimmed. Raided: red ring, pulsing. Off (Golden
	-- Hour): grey. Too far from your nest (the server's LockState "TooFar"; the button would only say "Fly home"): no
	-- teal, a faint white ring, a dimmed padlock and a small house.
	local lockedFor = (player:GetAttribute("LockedUntil") or 0) - now
	local readyIn = (player:GetAttribute("LockReadyAt") or 0) - now
	local off = player:GetAttribute("LockOff")
	local function lockGlyph(color: Color3, transparency: number)
		lock.Icon.ImageColor3, lock.Icon.ImageTransparency = color, transparency -- the white glyph takes the tint
		lockKey.TextColor3, lockKey.TextTransparency = color, transparency
	end
	local face = lock.Face
	lockPop.Scale = 1
	face.BackgroundColor3, face.BackgroundTransparency = C.Charcoal, 1 - H.RoundOpacity
	lockGlyph(C.White, 0)
	lock.Rim.Enabled, lock.Rim.Transparency = true, 0
	lockHouse.Visible = false
	if os.clock() < raidUntil and lockedFor <= 0 and readyIn <= 0 and not off then
		lock.Rim.Color = C.Red
		lockPop.Scale = 1 + 0.15 * math.abs(math.sin(os.clock() * math.pi / H.RaidPulseSeconds))
		setLockRing(0, C.White)
	elseif off then
		lock.Rim.Color = C.Grey
		lockGlyph(C.White, 0.6)
		setLockRing(0, C.White)
	elseif lockedFor > 0 then
		lockGlyph(H.LockRing, 0)
		lock.Rim.Enabled = false
		setLockRing(lockedFor / Config.Lock.DurationSeconds, H.LockRing)
	elseif readyIn > 0 then
		lock.Rim.Enabled = false
		lockGlyph(C.White, 0.5)
		setLockRing(1 - readyIn / Config.Lock.RechargeSeconds, H.LockRing)
	elseif player:GetAttribute("LockState") == "TooFar" then
		lock.Rim.Color = C.White
		lock.Rim.Transparency = H.PillOutlineTransparency
		lockGlyph(C.White, 0.5)
		setLockRing(0, C.White)
		lockHouse.Visible = true
	else
		lock.Rim.Color = H.LockRing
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
	-- Chick mode cravings take the same slot (Order Up is off then): your chick's craved food and the seconds left.
	local orderName = sharedFolder:GetAttribute("OrderLoot")
	local endsAt = sharedFolder:GetAttribute("OrderEndsAt")
	local craving = not orderName and player:GetAttribute("CravingLoot")
	if craving then
		orderName, endsAt = craving, player:GetAttribute("CravingEndsAt")
	end
	if orderName and endsAt and now < endsAt and not panel.Visible then -- the Upgrades panel opens over it
		local foodIcon, glyph = UIStyle.foodIcon(orderName)
		orderIcon.Image = foodIcon or ""
		orderIcon.Visible = foodIcon ~= nil
		orderLabel.Text = if craving then glyph or "" else string.format("%sx%d", glyph or "", Config.Order.Multiplier)
		orderTime.Text = string.format("%ds", math.ceil(endsAt - now))
		orderRow.Visible = true
	else
		orderRow.Visible = false
	end

	-- The toast, screen-centred. High slot: H.Gap under the compass (MatchClient), between the left column (score, Order
	-- Up) and the standings. When its text needs more room than that, the low slot: H.Gap under both columns, from the
	-- Upgrades panel (when open) to the right margin. It narrows (the text truncates) to keep clear of them.
	local scoreBox, standingsBox = box(scorePill, scale), box(standings, scale)
	local compass = strip:FindFirstChild("Compass")
	local highY = if compass then box(compass, scale).Max.Y + H.Gap else H.Margin
	local leftBottom = if orderRow.Visible then box(orderRow, scale).Max.Y else scoreBox.Max.Y
	local leftEdge = if orderRow.Visible then math.max(scoreBox.Max.X, box(orderRow, scale).Max.X) else scoreBox.Max.X
	local lowLeft = H.Margin
	if panel.Visible then
		local panelRight = (panel.AbsolutePosition.X + panel.AbsoluteSize.X - gui.AbsolutePosition.X) / scale
		leftEdge, lowLeft = math.max(leftEdge, panelRight), panelRight
	end
	local function room(left: number, right: number): number
		return view.X - 2 * (math.max(left, right) + H.Gap)
	end
	local toastHigh = false -- the toast sits in the top-centre gap, clear of the feed
	if toastFrame.Visible then -- measured only while a toast shows
		local highRoom = room(leftEdge, view.X - standingsBox.Min.X)
		local iconRoom = if toastIcon.Visible then toastIcon.Size.X.Offset + 4 else 0
		local need = TextService:GetTextSize(toastText.Text, toastText.TextSize, toastText.Font, Vector2.new(math.huge, math.huge)).X + iconRoom + 2 * H.ChipPadding
		if need <= highRoom then
			toastFrame.Position = UDim2.new(0.5, 0, 0, highY)
			toastHigh = true
			toastMaxWidth = math.max(H.ToastMinWidth, highRoom)
		else
			toastFrame.Position = UDim2.new(0.5, 0, 0, math.max(leftBottom, standingsBox.Max.Y) + H.Gap)
			toastMaxWidth = math.max(H.ToastMinWidth, room(lowLeft, H.Margin))
		end
		layoutToast()
	end

	-- The feed is the least urgent thing: it steps aside while a toast or the countdown shows.
	-- The player's Feed setting off (SettingsClient sets the attribute on this client): never.
	-- Config.Feed.LowToastsKeepFeed: a hint or pigeon-name toast up in the top-centre gap leaves it.
	local lowToast = Config.Feed.LowToastsKeepFeed and toastHigh and showing ~= nil and PRIORITY[showing.Kind] <= PRIORITY.Hint
	feed.Visible = (not toastFrame.Visible or lowToast) and not bannerUp() and not panel.Visible and not player:GetAttribute(Config.Settings.FeedAttribute)
end

RunService.RenderStepped:Connect(update)
