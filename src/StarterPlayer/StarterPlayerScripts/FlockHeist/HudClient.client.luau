--!nonstrict
-- HudClient: the in-match HUD, a quiet layer (Config.Hud): outlined white text, no plates, no lips.
-- It owns the HUD root, the ScreenGui "FlockHeistHud" with the one UIScale (UIStyle.attachHudScale);
-- FlightClient (touch buttons, pointers) and MatchClient (minimap) put their pieces in it too.
--
--   Top left     rank and score (18), income per second under it (13). Tap it for the top 5.
--                Upgrades: a round icon button, yellow with one pulse only when something is affordable,
--                spendable Crumbs beside it. Lock: a round icon button, no text (ready, protected with a
--                draining ring, recharging with a filling ring, red and pulsing while you are raided).
--                Under those the event feed: outlined lines, 2 on a touch screen, 4 otherwise.
--   Top centre   one toast at a time, one line of outlined text, danger > reward > hint. Danger is red
--                with an icon and stays while a human is still chasing you. The red "<item> stolen! Tap to
--                track" toast can be tapped (spec 4.5). The guide's hint shows when the slot is free.
--   Top right    the minimap (MatchClient), the timer under it, Order Up (food icon and "x3") under that.
--
-- The Upgrades panel is a menu: it keeps the chunky look and lives in its own ScreenGui, FlockHeistMenu.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

local touch = UIStyle.isTouch()
-- Follows the device (a touch laptop, or Studio's emulator), so the layout switches with it.
pcall(function()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		touch = UIStyle.isTouch()
	end)
end)

-- On PC Roblox's chat window stays top left; the left column (score, Upgrades, Lock, feed) sits to its right,
-- so chat never covers it (update() places it). Phones have no chat window there.
local chatWindow = game:GetService("TextChatService"):FindFirstChildOfClass("ChatWindowConfiguration")

-- The HUD is designed for landscape only; phones may not turn to portrait.
player:WaitForChild("PlayerGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- everything stays below Roblox's top bar (menu button)
gui.DisplayOrder = 2 -- above Roblox's invisible move-stick touch area, so taps land
gui.Parent = player:WaitForChild("PlayerGui")
local hudScale = UIStyle.attachHudScale(gui)

-- The left column: score, top 5, Upgrades, Lock and the feed move together.
local left = Instance.new("Frame")
left.Name = "LeftColumn"
left.BackgroundTransparency = 1
left.Size = UDim2.fromScale(0, 0) -- zero size: it never blocks taps (and must stay Interactable, or its buttons stop working)
left.Parent = gui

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

local scoreTap = Instance.new("TextButton")
scoreTap.Name = "ScoreTap"
scoreTap.Text = ""
scoreTap.BackgroundTransparency = 1
scoreTap.Size = UDim2.fromOffset(120, H.HitArea)
scoreTap.Position = UDim2.fromOffset(H.Margin, H.Margin)
scoreTap.Parent = left
-- Rank in yellow ("you"), a clear gap, the Crumb icon, then the score: "#1 0" never reads as "#10".
local scoreRow = Instance.new("Frame")
scoreRow.Name = "ScoreRow"
scoreRow.BackgroundTransparency = 1
scoreRow.Size = UDim2.new(1, 0, 0, H.ScoreText + 4)
scoreRow.Interactable = false
scoreRow.Parent = scoreTap
local scoreLayout = Instance.new("UIListLayout")
scoreLayout.FillDirection = Enum.FillDirection.Horizontal
scoreLayout.VerticalAlignment = Enum.VerticalAlignment.Center
scoreLayout.SortOrder = Enum.SortOrder.LayoutOrder
scoreLayout.Padding = UDim.new(0, 3)
scoreLayout.Parent = scoreRow
local rankLabel = text({ Name = "Rank", TextSize = H.ScoreText, Color = C.Yellow, Size = UDim2.fromOffset(0, H.ScoreText + 4), LayoutOrder = 1, Parent = scoreRow })
rankLabel.AutomaticSize = Enum.AutomaticSize.X
local rankGap = Instance.new("Frame")
rankGap.BackgroundTransparency = 1
rankGap.Size = UDim2.fromOffset(H.RankGap - 3, 1)
rankGap.LayoutOrder = 2
rankGap.Parent = scoreRow
UIStyle.icon({ Name = "Coin", Image = UIStyle.Icons.Coin, Size = UDim2.fromOffset(H.CoinIcon, H.CoinIcon), LayoutOrder = 3, Parent = scoreRow })
local scoreLabel = text({ Name = "Score", TextSize = H.ScoreText, Size = UDim2.fromOffset(0, H.ScoreText + 4), LayoutOrder = 4, Parent = scoreRow })
scoreLabel.AutomaticSize = Enum.AutomaticSize.X
local incomeLabel = text({ Name = "Income", TextSize = H.SmallText, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, 0, 0, H.SmallText + 4), Position = UDim2.fromOffset(0, H.ScoreText + 4), Parent = scoreTap })
scoreLabel.Interactable, incomeLabel.Interactable = false, false

-- Top 5: outlined rows right of the score, closing by itself. Your row is yellow.
local top5 = Instance.new("Frame")
top5.Name = "Top5"
top5.BackgroundTransparency = 1
top5.Size = UDim2.fromOffset(170, H.Top5Row * 5)
top5.Visible = false
top5.Parent = left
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

local rowY = H.Margin + H.HitArea + H.Gap
local upgrades = UIStyle.roundButton({ Name = "Upgrades", Size = H.RoundButton, Icon = UIStyle.Icons.Upgrade, Position = UDim2.fromOffset(H.Margin, rowY), Parent = left })
local upgradesPop = pulse(upgrades.Face)
local crumbsLabel = text({ Name = "Crumbs", TextSize = H.SmallText, XAlign = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(60, H.HitArea), Position = UDim2.fromOffset(H.Margin + H.HitArea, rowY), Parent = left })
local lock = UIStyle.roundButton({ Name = "Lock", Size = H.RoundButton, Icon = UIStyle.Icons.Lock, Position = UDim2.fromOffset(H.Margin + H.HitArea + 60, rowY), Parent = left })
local lockPop = pulse(lock.Face)
local setLockRing = UIStyle.dotRing(lock.Face, H.RingDots, H.RoundButton / 2 + 3, H.RingDot)
lock.Button.Activated:Connect(function()
	remotes:WaitForChild("LockNest"):FireServer()
end)

-- The Upgrades panel: a menu (chunky look) in its own ScreenGui with the menu scale. It slides in from the left,
-- Config.Menu.UpgradeWidthShare of the screen wide, so the match goes on and Flap, Dive and Squawk stay usable.
--   Header  the title, then the Crumb icon and spendable Crumbs; a cream close button in the corner (U and Esc close too)
--   Rows    one plain row per stat: icon, name, one line of effect, and the price on the right: yellow with a lip
--           when affordable, flat grey when not (rule 1: only what you can press has a lip)
local MENU = Config.Menu
local panel = UIStyle.panel({ Name = "UpgradePanel", Size = UDim2.fromOffset(340, 300), Position = UDim2.fromOffset(S.Margin, S.Margin), Parent = menu, Visible = false })
local header = Instance.new("Frame")
header.Name = "Header"
header.BackgroundTransparency = 1
header.Size = UDim2.new(1, -(S.MinTouch / 2 + 24), 0, MENU.Header)
header.Position = UDim2.fromOffset(14, 0)
header.Parent = panel
local headerLayout = Instance.new("UIListLayout")
headerLayout.FillDirection = Enum.FillDirection.Horizontal
headerLayout.VerticalAlignment = Enum.VerticalAlignment.Center
headerLayout.SortOrder = Enum.SortOrder.LayoutOrder
headerLayout.Padding = UDim.new(0, 6)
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
UIStyle.icon({ Image = UIStyle.Icons.Coin, Size = UDim2.fromOffset(22, 22), LayoutOrder = 4, Parent = header })
local walletLabel = UIStyle.label({ Name = "Crumbs", TextSize = T.Heading, Size = UDim2.fromOffset(0, MENU.Header), XAlign = Enum.TextXAlignment.Left, LayoutOrder = 5, Parent = header })
walletLabel.AutomaticSize = Enum.AutomaticSize.X
-- Close buttons are cream, never red (red is only for danger).
local close = UIStyle.button({ Name = "Close", Color = "Cream", Text = "X", TextSize = T.Heading, Size = UDim2.fromOffset(S.MinTouch, S.MinTouch), Position = UDim2.new(1, -4, 0, 4), AnchorPoint = Vector2.new(0.5, 0.5), Parent = panel }).Button -- straddles the corner, like the mockup

local rowsFrame = Instance.new("Frame")
rowsFrame.Name = "Rows"
rowsFrame.BackgroundTransparency = 1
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
	rowCorner.CornerRadius = UDim.new(0, 10)
	rowCorner.Parent = row
	local rowPad = Instance.new("UIPadding")
	rowPad.PaddingLeft = UDim.new(0, 6)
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
	local buy = UIStyle.button({ Name = "Buy" .. statName, Size = UDim2.fromOffset(MENU.PriceWidth, S.MinTouch), Position = UDim2.new(1, 0, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Text = "", Icon = UIStyle.Icons.Coin, IconRight = true, Parent = row })
	buy.Button.Activated:Connect(function()
		remotes:WaitForChild("BuyStat"):FireServer(statName)
	end)
	upgradeRows[statName] = { Name = name, Effect = effect, Buy = buy, Def = def }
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
			row.Buy:setIcon(UIStyle.Icons.Coin)
			row.Buy:setText(commas(cost))
			row.Buy:setColor(if affordable then "Yellow" else "Grey")
			row.Buy:setLipped(affordable)
		end
	end
end

-- Width from the screen (menu scale), full height below the top bar.
local function sizePanel()
	local view = menu.AbsoluteSize / math.max(menuScale.Scale, 0.01)
	panel.Size = UDim2.fromOffset(math.floor(view.X * MENU.UpgradeWidthShare), math.floor(view.Y - 2 * S.Margin))
end

local panelOpen = false
local slideToken = 0
local function setUpgradesOpen(open: boolean)
	if open == panelOpen then
		return
	end
	panelOpen = open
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
local function toggleUpgrades()
	setUpgradesOpen(not panelOpen)
end
close.Activated:Connect(function()
	setUpgradesOpen(false)
end)
-- Esc closes the panel (Roblox may open its own menu on Esc as well).
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Escape and panelOpen then
		setUpgradesOpen(false)
	end
end)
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
feed.Position = UDim2.fromOffset(H.Margin, rowY + H.HitArea + H.Gap)
feed.Interactable = false
feed.Parent = left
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

-- Top right: timer and Order Up (the minimap above them is MatchClient's) ---

local rightTop = H.Margin + H.Minimap + 2
local timerLabel = text({ Name = "Timer", TextSize = H.TimerText, Size = UDim2.fromOffset(H.Minimap, H.TimerText + 4), Position = UDim2.new(1, -H.Margin, 0, rightTop), AnchorPoint = Vector2.new(1, 0) })
local orderRow = Instance.new("Frame")
orderRow.Name = "Order"
orderRow.BackgroundTransparency = 1
-- Left of the minimap, level with its centre (the mockups put it there on phone and PC).
orderRow.Size = UDim2.fromOffset(H.Minimap, H.OrderIcon)
orderRow.Position = UDim2.new(1, -(H.Margin + H.Minimap + H.Gap), 0, H.Margin + H.Minimap / 2)
orderRow.AnchorPoint = Vector2.new(1, 0.5)
orderRow.Visible = false
orderRow.Parent = gui
local orderLayout = Instance.new("UIListLayout")
orderLayout.FillDirection = Enum.FillDirection.Horizontal
orderLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
orderLayout.VerticalAlignment = Enum.VerticalAlignment.Center
orderLayout.Padding = UDim.new(0, 3)
orderLayout.Parent = orderRow
local orderIcon = UIStyle.icon({ Size = UDim2.fromOffset(H.OrderIcon, H.OrderIcon), LayoutOrder = 1, Parent = orderRow })
local orderLabel = text({ Name = "Text", TextSize = H.ToastText, Color = C.Yellow, Size = UDim2.fromOffset(0, H.OrderIcon), LayoutOrder = 2, Parent = orderRow })
orderLabel.AutomaticSize = Enum.AutomaticSize.X

-- Toasts --------------------------------------------------------------------

local PRIORITY = { Danger = 3, Reward = 2, Hint = 1 }
local TOAST_COLOR = { Danger = C.Red, Reward = C.White, Hint = C.White }
local TOAST_ICON = { Danger = UIStyle.Icons.Warning, Reward = UIStyle.Icons.Coin }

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

local toastFrame = Instance.new("Frame")
toastFrame.Name = "Toast"
toastFrame.BackgroundTransparency = 1
toastFrame.Size = UDim2.fromOffset(360, H.HitArea)
toastFrame.Position = UDim2.new(0.5, 0, 0, H.Margin)
toastFrame.AnchorPoint = Vector2.new(0.5, 0)
toastFrame.Visible = false
toastFrame.Parent = gui
local toastIcon = UIStyle.icon({ Name = "Icon", Size = UDim2.fromOffset(H.ToastIcon, H.ToastIcon), AnchorPoint = Vector2.new(0, 0.5), Parent = toastFrame })
local toastText = text({ Name = "Headline", TextSize = H.ToastText, Size = UDim2.fromScale(1, 1), Parent = toastFrame })
toastText.TextTruncate = Enum.TextTruncate.AtEnd
-- A toast with an Action (the "stolen" toast) can be tapped: the whole slot is the hit area.
local toastTap = Instance.new("TextButton")
toastTap.Name = "Tap"
toastTap.Text = ""
toastTap.BackgroundTransparency = 1
toastTap.Size = UDim2.fromScale(1, 1)
toastTap.Visible = false
toastTap.Parent = toastFrame

local queue = {} -- waiting toasts, highest priority first
local showing = nil -- { Kind, Headline, Icon, Seconds, Action, Sticky }
local showToken = 0

local showNext -- defined below

-- A banner or the final countdown (HypeClient) is the same top-centre message slot, so toasts wait for it.
local function bannerUp(): boolean
	local hype = player.PlayerGui:FindFirstChild("FlockHeistHype")
	local banner = hype and hype:FindFirstChild("Banner")
	local countdown = hype and hype:FindFirstChild("Countdown")
	return (banner ~= nil and banner.Visible) or (countdown ~= nil and countdown.Visible)
end

-- Icon left of the text, the pair centred in the slot.
local function layoutToast()
	local width = toastFrame.AbsoluteSize.X / math.max(hudScale.Scale, 0.01)
	local icon = if toastIcon.Visible then H.ToastIcon + 4 else 0
	-- Measured from the text itself (TextBounds would report the truncated text once the label is narrow).
	local full = TextService:GetTextSize(toastText.Text, toastText.TextSize, toastText.Font, Vector2.new(10000, 100)).X
	local textWidth = math.min(full + 4, width - icon)
	local left = (width - icon - textWidth) / 2
	toastIcon.Position = UDim2.new(0, left, 0.5, 0)
	toastText.Size = UDim2.new(0, textWidth + 2, 1, 0)
	toastText.Position = UDim2.fromOffset(left + icon, 0)
end

local function display(item)
	showing = item
	showToken += 1
	local token = showToken
	local image = item.Icon or TOAST_ICON[item.Kind]
	toastIcon.Image = image or ""
	toastIcon.Visible = image ~= nil
	toastText.Size = UDim2.fromScale(1, 1)
	toastText.Text = item.Headline
	toastText.TextColor3 = TOAST_COLOR[item.Kind] or C.White
	toastTap.Visible = item.Action ~= nil
	toastFrame.Visible = true
	layoutToast()
	feed.Visible = false -- the toast takes the feed's and Order Up's place at once
	orderRow.Visible = false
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

-- One line only: a server message's second line (an old hint detail) is dropped.
remotes:WaitForChild("Notify").OnClientEvent:Connect(function(message: string)
	local headline = string.match(message, "^(.-)\n") or message
	for start, times in LIMITED_HINTS do
		if string.find(string.lower(headline), start, 1, true) == 1 then
			hintCount[start] = (hintCount[start] or 0) + 1
			if hintCount[start] > times then
				return
			end
		end
	end
	push({ Kind = kindOf(headline), Headline = headline })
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
	incomeLabel.TextColor3 = if player:GetAttribute("GuideStep") == 4 then C.Yellow else C.Green -- green is income; yellow in guide step 5.4
	scoreTap.Size = UDim2.fromOffset(math.max(H.HitArea, scoreLayout.AbsoluteContentSize.X / scale + 4), H.HitArea)

	-- Touch: Upgrades and Lock under the score. PC: one top row, score then Upgrades then Lock (beside chat).
	local oneRow = not touch
	local barX = if oneRow then H.Margin + scoreTap.Size.X.Offset + H.Gap * 2 else H.Margin
	local barY = if oneRow then H.Margin else rowY
	upgrades.Button.Position = UDim2.fromOffset(barX, barY)
	crumbsLabel.Position = UDim2.fromOffset(barX + H.HitArea, barY)
	feed.Position = UDim2.fromOffset(H.Margin, barY + H.HitArea + H.Gap)
	top5.Position = if oneRow then UDim2.fromOffset(H.Margin, barY + H.HitArea + H.Gap) else UDim2.fromOffset(H.Margin + scoreTap.Size.X.Offset + H.Gap * 2, H.Margin)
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

	-- Upgrades: yellow with one pulse only when something is affordable; spendable Crumbs beside it.
	local crumbs = stat(player, "Crumbs")
	local cheapest = cheapestCost()
	local affordable = cheapest ~= nil and crumbs >= cheapest
	crumbsLabel.Text = commas(crumbs)
	upgrades.Face.BackgroundColor3 = if affordable then C.Yellow else C.Charcoal
	upgrades.Face.BackgroundTransparency = if affordable then 0 else 1 - H.RoundOpacity
	if affordable and not wasAffordable then
		upgradesPop.Scale = H.PulseScale
		TweenService:Create(upgradesPop, TweenInfo.new(H.PulseSeconds, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	wasAffordable = affordable
	if panel.Visible then
		sizePanel()
		refreshPanel()
	end
	lock.Button.Position = UDim2.fromOffset(barX + H.HitArea + math.max(28, crumbsLabel.TextBounds.X / scale + H.Gap), barY)

	-- Lock: no text. Ready white icon; protected green with a draining ring; recharging grey with a
	-- filling ring; raided red and pulsing; switched off (Golden Hour) grey.
	local lockedFor = (player:GetAttribute("LockedUntil") or 0) - now
	local readyIn = (player:GetAttribute("LockReadyAt") or 0) - now
	local off = player:GetAttribute("LockOff")
	local face = lock.Face
	lock.Icon.Image = if lockedFor > 0 and not off then UIStyle.Icons.Shield else UIStyle.Icons.Lock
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
		timerLabel.Text = clock((sharedFolder:GetAttribute("MatchEndsAt") or now) - now)
	elseif state == "Intermission" then
		timerLabel.Text = clock((sharedFolder:GetAttribute("NextMatchAt") or now) - now)
	else
		timerLabel.Text = "--:--"
	end

	-- The toast slot sits between the left column and the minimap; while the Upgrades panel or the top 5 is
	-- open it moves into the gap beside it.
	local viewport = gui.AbsoluteSize / scale
	-- On PC the left column starts right of Roblox's chat window (top left), so chat never covers it.
	local columnX = 0
	if not touch and chatWindow and chatWindow.Enabled then
		local ok, at, size = pcall(function()
			return chatWindow.AbsolutePosition, chatWindow.AbsoluteSize
		end)
		if ok and size.X > 0 and at.X < viewport.X * scale / 2 then
			columnX = (at.X + size.X) / scale + H.Gap - H.Margin
		end
	end
	left.Position = UDim2.fromOffset(columnX, 0)
	local slotLeft = columnX + lock.Button.Position.X.Offset + H.HitArea + H.Gap
	if panel.Visible then
		slotLeft = (panel.AbsolutePosition.X + panel.AbsoluteSize.X) / scale + H.Gap
	elseif top5.Visible then
		slotLeft = columnX + top5.Position.X.Offset + top5.Size.X.Offset + H.Gap
	end
	local right = viewport.X - H.Margin - H.Minimap - H.Gap
	local centred = not panel.Visible and not top5.Visible and columnX == 0
	local width = if centred then viewport.X - 2 * (H.Margin + H.Minimap + H.Gap) else right - slotLeft
	toastFrame.Size = UDim2.fromOffset(math.max(120, width), H.HitArea)
	toastFrame.Position = if centred then UDim2.new(0.5, 0, 0, H.Margin) else UDim2.fromOffset((slotLeft + right) / 2, H.Margin)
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

	-- Order Up: the food's icon and "x3" (the name only for food without an icon).
	local orderName = sharedFolder:GetAttribute("OrderLoot")
	local endsAt = sharedFolder:GetAttribute("OrderEndsAt")
	if orderName and endsAt and now < endsAt then
		local foodIcon, glyph = UIStyle.foodIcon(orderName)
		orderIcon.Image = foodIcon or ""
		orderIcon.Visible = foodIcon ~= nil
		orderLabel.Text = (glyph or "") .. "x" .. Config.Order.Multiplier
		orderRow.Visible = not toastFrame.Visible and not bannerUp()
	else
		orderRow.Visible = false
	end

	-- The feed is the least urgent thing: it steps aside while a toast, a pointer or a banner shows.
	feed.Visible = not toastFrame.Visible and gui:GetAttribute("PointerShown") ~= true and not bannerUp()
end

RunService.RenderStepped:Connect(update)
-- A banner arrives through HypeClient's event: lay out at once, so a toast never shares a frame with it.
task.spawn(function()
	local banner = player.PlayerGui:WaitForChild("FlockHeistHype"):WaitForChild("Banner")
	banner:GetPropertyChangedSignal("Visible"):Connect(update)
end)
