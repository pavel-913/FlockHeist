--!nonstrict
-- HudClient: the information layer of the HUD, laid out per docs/01 Design/UI Design Spec.md section 3.
-- Built only from UIStyle. Phone layout; on PC the same layout is drawn larger (UIStyle.attachScale).
--
--   Top left     score chip: rank, Crumbs earned this match, income per second. Tap it for the top 5.
--   Under it     Upgrades button (spendable Crumbs; yellow only when something is affordable) and the
--                Lock button (Ready, Protected, Recharging, Off, red during a raid). U and L on PC.
--                The Upgrades panel opens on the left half, so Flap and Dive stay usable.
--   Under those  the event feed: 2 lines on a touch screen, 4 otherwise.
--   Top centre   one toast at a time, danger > reward > hint. A hint's second line shows only the first
--                three times that hint appears. The red "<item> stolen! Tap to track <thief>" banner is a
--                toast you can tap (spec 4.5). The first-minute guide's hint (GuideClient) shows when
--                the slot is free.
--   Top right    the timer chip under the minimap (MatchClient draws the minimap), and the Order Up chip.
--
-- The action buttons, stamina ring and grab/drop live in FlightClient, which owns those inputs.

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

local TOAST_SECONDS = 2.6 -- how long a toast stays up
local HINT_SECOND_LINE_TIMES = 3 -- spec rule 3
local TOP5_SECONDS = 6 -- the top-5 list closes itself after this long

local touch = UIStyle.isTouch()

-- On PC Roblox's chat window opens top left, over the score chip and Upgrades. Bottom left is free on
-- PC (no move stick there), so the chat goes there. Phones keep Roblox's own chat placement.
if not touch then
	local chatWindow = game:GetService("TextChatService"):FindFirstChildOfClass("ChatWindowConfiguration")
	if chatWindow then
		chatWindow.VerticalAlignment = Enum.VerticalAlignment.Bottom
		chatWindow.HorizontalAlignment = Enum.HorizontalAlignment.Left
	end
end

-- The HUD is designed for landscape only (the spec's phone layout); phones may not turn to portrait.
player:WaitForChild("PlayerGui").ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false -- everything stays below Roblox's top bar (menu button)
gui.DisplayOrder = 2 -- above Roblox's invisible move-stick touch area, so taps on Upgrades and Lock land
gui.Parent = player:WaitForChild("PlayerGui")
UIStyle.attachScale(gui)

local function round(frame: GuiObject, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = frame
end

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

-- Score chip ---------------------------------------------------------------

local scoreChip = UIStyle.chip({ Name = "ScoreChip", Size = UDim2.fromOffset(200, S.Row), Position = UDim2.fromOffset(S.Margin, S.Margin), Parent = gui })
local rankLabel = UIStyle.label({ Name = "Rank", Size = UDim2.fromOffset(44, S.Row), Position = UDim2.fromOffset(8, 0), TextSize = T.Number, Color = C.White, Outlined = true, Parent = scoreChip })
local scoreLabel = UIStyle.label({ Name = "Score", Size = UDim2.fromOffset(80, S.Row), Position = UDim2.fromOffset(52, 0), TextSize = T.Number, Color = C.White, Outlined = true, XAlign = Enum.TextXAlignment.Left, Parent = scoreChip })
local incomePill = Instance.new("Frame")
incomePill.Name = "Income"
incomePill.Size = UDim2.fromOffset(60, 26)
incomePill.AnchorPoint = Vector2.new(1, 0.5)
incomePill.Position = UDim2.new(1, -8, 0.5, 0)
incomePill.BackgroundColor3 = C.Green
incomePill.Parent = scoreChip
round(incomePill, UDim.new(1, 0))
local incomeLabel = UIStyle.label({ Name = "Text", TextSize = T.Body, Color = C.Charcoal, Parent = incomePill })
local scoreTap = Instance.new("TextButton")
scoreTap.Name = "Tap"
scoreTap.Size = UDim2.fromScale(1, 1)
scoreTap.BackgroundTransparency = 1
scoreTap.Text = ""
scoreTap.Parent = scoreChip

-- Top 5, opening to the right of the score chip (update() keeps it there), so Upgrades and Lock stay
-- clear. Toasts move into the gap beside it while it is open; it stays shut during the final countdown.
local TOP5_WIDTH = 210
local top5 = UIStyle.chip({ Name = "Top5", Size = UDim2.fromOffset(TOP5_WIDTH, 8 + 30 * 5), Position = UDim2.fromOffset(S.Margin, S.Margin), Parent = gui, Visible = false })
top5.ZIndex = 5
top5.BackgroundTransparency = 0.05 -- near-solid like the mockup, so the world does not show through
local topRows = {}
for index = 1, 5 do
	local row = Instance.new("Frame")
	row.Name = "Row" .. index
	row.Size = UDim2.new(1, -8, 0, 28)
	row.Position = UDim2.fromOffset(4, 4 + 30 * (index - 1))
	row.BackgroundColor3 = C.Yellow
	row.BackgroundTransparency = 1
	row.ZIndex = 5
	row.Parent = top5
	round(row, UDim.new(0, 8))
	local name = UIStyle.label({ Name = "Name", Size = UDim2.new(1, -110, 1, 0), Position = UDim2.fromOffset(8, 0), TextSize = T.Label, Color = C.White, XAlign = Enum.TextXAlignment.Left, Parent = row })
	local score = UIStyle.label({ Name = "Score", Size = UDim2.fromOffset(70, 28), Position = UDim2.new(1, -78, 0, 0), TextSize = T.Label, Color = C.White, XAlign = Enum.TextXAlignment.Right, Parent = row })
	local crown = UIStyle.icon({ Image = UIStyle.Icons.Crown, Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -100, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row, Visible = false })
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.ZIndex, score.ZIndex, crown.ZIndex = 6, 6, 6
	topRows[index] = { Frame = row, Name = name, Score = score, Crown = crown }
end
local top5Token = 0
scoreTap.Activated:Connect(function()
	top5.Visible = not top5.Visible
	top5Token += 1
	local token = top5Token
	task.delay(TOP5_SECONDS, function()
		if token == top5Token then
			top5.Visible = false
		end
	end)
end)

-- Upgrades and Lock --------------------------------------------------------

local rowY = S.Margin + S.Row + S.Gap
local upgrades = UIStyle.button({ Name = "Upgrades", Size = UDim2.fromOffset(112, S.Row), Position = UDim2.fromOffset(S.Margin, rowY), Text = "0", Sub = if touch then "Upgrades" else "Upgrades [U]", Icon = UIStyle.Icons.Coin, Parent = gui })
local lock = UIStyle.button({ Name = "Lock", Size = UDim2.fromOffset(112, S.Row), Position = UDim2.fromOffset(S.Margin + 112 + S.Gap, rowY), Text = "Lock", Icon = UIStyle.Icons.Lock, Parent = gui })
lock.Button.Activated:Connect(function()
	remotes:WaitForChild("LockNest"):FireServer()
end)

-- The Upgrades panel: one row per stat (icon, name and level, effect, price). Price buttons are yellow
-- when affordable, grey when not. It opens on the left half of the screen, so Flap and Dive stay usable.
local PANEL_ROW = 52 -- keeps the panel inside a 280-point-tall phone screen
local PANEL_WIDTH = 340 -- under half of a 705-point-wide phone screen
local panel = UIStyle.panel({ Name = "UpgradePanel", Size = UDim2.fromOffset(PANEL_WIDTH, 56 + PANEL_ROW * #Config.Stats.Order), Position = UDim2.fromOffset(S.Margin, S.Margin), Parent = gui, Visible = false })
panel.ZIndex = 10
UIStyle.icon({ Image = UIStyle.Icons.Upgrade, Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(12, 10), Parent = panel })
UIStyle.label({ Name = "Title", Text = "Upgrades", TextSize = T.Heading, Size = UDim2.new(1, -110, 0, 40), Position = UDim2.fromOffset(52, 6), XAlign = Enum.TextXAlignment.Left, Parent = panel })
local close = Instance.new("ImageButton") -- the pack's round close button is its own lip and outline
close.Name = "Close"
close.Image = UIStyle.Icons.Close
close.ScaleType = Enum.ScaleType.Fit
close.BackgroundTransparency = 1
close.Size = UDim2.fromOffset(S.MinTouch, S.MinTouch)
close.Position = UDim2.new(1, -6, 0, 4)
close.AnchorPoint = Vector2.new(1, 0)
close.Parent = panel
close.Activated:Connect(function()
	panel.Visible = false
end)
local upgradeRows = {}
for index, statName in Config.Stats.Order do
	local def = Config.Stats[statName]
	local y = 50 + PANEL_ROW * (index - 1)
	UIStyle.icon({ Name = statName .. "Icon", Image = UIStyle.StatIcons[statName], Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(10, y + 7), Parent = panel })
	local name = UIStyle.label({ Name = statName, Size = UDim2.new(1, -184, 0, 22), Position = UDim2.fromOffset(52, y + 3), TextSize = T.Label, XAlign = Enum.TextXAlignment.Left, Parent = panel })
	local effect = UIStyle.label({ Name = statName .. "Effect", Size = UDim2.new(1, -184, 0, 22), Position = UDim2.fromOffset(52, y + 25), TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Parent = panel })
	effect.TextTruncate = Enum.TextTruncate.AtEnd
	effect.TextColor3 = C.GreyLip
	local buy = UIStyle.button({ Name = "Buy" .. statName, Size = UDim2.fromOffset(120, S.MinTouch + 4), Position = UDim2.new(1, -10, 0, y + 2), AnchorPoint = Vector2.new(1, 0), Text = "", Icon = UIStyle.Icons.Coin, Parent = panel })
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
	for statName, row in upgradeRows do
		local lv = level(statName)
		row.Name.Text = string.format("%s  Lv %d", row.Def.Label, lv)
		row.Effect.Text = row.Def.Effect
		if lv >= row.Def.MaxLevel then
			row.Buy:setIcon(UIStyle.Icons.Check)
			row.Buy:setText("MAX")
			row.Buy:setColor("Grey")
		else
			local cost = Config.statCost(statName, lv)
			row.Buy:setIcon(UIStyle.Icons.Coin)
			row.Buy:setText(commas(cost))
			row.Buy:setColor(if crumbs >= cost then "Yellow" else "Grey")
		end
	end
end

local function toggleUpgrades()
	panel.Visible = not panel.Visible
	if panel.Visible then
		refreshPanel()
	end
end
upgrades.Button.Activated:Connect(toggleUpgrades)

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

-- Feed ---------------------------------------------------------------------

local FEED_LINES = if touch then Config.Combat.FeedLinesTouch else Config.Combat.FeedLines
local feed = Instance.new("Frame")
feed.Name = "Feed"
feed.BackgroundTransparency = 1
feed.Size = UDim2.fromOffset(260, 24 * FEED_LINES)
feed.Position = UDim2.fromOffset(S.Margin, rowY + S.Row + S.Gap)
feed.Parent = gui
local feedLayout = Instance.new("UIListLayout")
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.Padding = UDim.new(0, 2)
feedLayout.Parent = feed

local feedCount = 0
remotes:WaitForChild("Feed").OnClientEvent:Connect(function(text: string)
	local combat = Config.Combat
	feedCount += 1
	-- Each line sits on an info chip (charcoal at 74%), as wide as its text, so it reads on any background.
	-- A CanvasGroup, so the chip and its text fade out together.
	local width = math.min(feed.Size.X.Offset, TextService:GetTextSize(text, T.Body, UIStyle.Font, Vector2.new(1000, 22)).X + 16)
	local line = Instance.new("CanvasGroup")
	line.Name = "Line" .. feedCount
	line.LayoutOrder = feedCount
	line.Size = UDim2.fromOffset(width, 22)
	line.BackgroundColor3 = C.Charcoal
	line.BackgroundTransparency = 1 - S.ChipOpacity
	line.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, 8)
	round.Parent = line
	local label = UIStyle.label({ Name = "Text", Text = text, TextSize = T.Body, Color = C.White, Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(8, 0), XAlign = Enum.TextXAlignment.Left, Parent = line })
	label.TextTruncate = Enum.TextTruncate.AtEnd
	line.Parent = feed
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
		if line.Parent then
			local fade = TweenInfo.new(combat.FeedFadeSeconds)
			TweenService:Create(line, fade, { GroupTransparency = 1 }):Play()
			task.wait(combat.FeedFadeSeconds)
			line:Destroy()
		end
	end)
end)

-- Top right: timer and Order Up --------------------------------------------

local rightTop = S.Margin + S.Minimap + 4
local timerChip = UIStyle.chip({ Name = "Timer", Size = UDim2.fromOffset(S.Minimap, S.Timer), Position = UDim2.new(1, -S.Margin, 0, rightTop), AnchorPoint = Vector2.new(1, 0), Parent = gui })
UIStyle.icon({ Image = UIStyle.Icons.Clock, Size = UDim2.fromOffset(20, 20), Position = UDim2.new(0, 4, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = timerChip })
local timerLabel = UIStyle.label({ Name = "Text", TextSize = T.Number, Color = C.White, Outlined = true, Size = UDim2.new(1, -24, 1, 0), Position = UDim2.fromOffset(24, 0), Parent = timerChip })
-- Order Up sits left of the timer on the same row, so the right column stays short enough for a
-- 360-point phone (the Grab/Drop button is under it).
local orderChip = UIStyle.chip({ Name = "Order", Size = UDim2.fromOffset(150, S.Timer), Position = UDim2.new(1, -(S.Margin + S.Minimap + 4), 0, rightTop), AnchorPoint = Vector2.new(1, 0), Parent = gui, Visible = false })
local orderIcon = UIStyle.icon({ Size = UDim2.fromOffset(22, 22), Position = UDim2.new(0, 4, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = orderChip })
local orderLabel = UIStyle.label({ Name = "Text", TextSize = T.Label, Color = C.Yellow, Parent = orderChip })

-- Toasts -------------------------------------------------------------------

local PRIORITY = { Danger = 3, Reward = 2, Hint = 1 }

-- shortcut: the server sends plain text, so the kind is guessed from words in it. Give Notify a kind
-- argument at each call site if a toast ever lands in the wrong colour.
local DANGER_WORDS = { "chasing", "swatted", "pecked you", "raided you", "being raided", "dropped", "lost your grip", "stolen", "stole", "too heavy", "locked their nest", "switched off your lock" }
local REWARD_WORDS = { "got it", "revenge!", "banked", "snatched", "shutdown", "bounty", "revenge on", "on a roll", "is now level", "catch-up", "%+%d" }

local function kindOf(text: string): string
	local lower = string.lower(text)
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

local toastFrame, toastHeadline, toastSecond, setToastKind, toastIcon = UIStyle.toast({ Name = "Toast", Size = UDim2.fromOffset(340, 44), Position = UDim2.new(0.5, 0, 0, S.Margin), AnchorPoint = Vector2.new(0.5, 0), Parent = gui, Visible = false })
toastHeadline.TextWrapped = true
-- A toast with an Action (the "stolen" banner) can be tapped.
local toastTap = Instance.new("TextButton")
toastTap.Name = "Tap"
toastTap.Text = ""
toastTap.BackgroundTransparency = 1
toastTap.Size = UDim2.fromScale(1, 1)
toastTap.Visible = false
toastTap.Parent = toastFrame
local TOAST_WIDTH = 340
local toastWidth = TOAST_WIDTH -- narrower while the Upgrades panel or the top 5 is open (update() places it)
local hintSeen: { [string]: number } = {} -- [headline with the numbers taken out] = times shown
local queue = {} -- waiting toasts, highest priority first
local showing = nil -- { Kind, Headline, Second, Icon, Seconds, Action, Sticky }
local showToken = 0

local showNext -- defined below

-- A banner or the final countdown (HypeClient) is the same top-centre message slot, so toasts wait for it.
local function bannerUp(): boolean
	local hype = player.PlayerGui:FindFirstChild("FlockHeistHype")
	local banner = hype and hype:FindFirstChild("Banner")
	local countdown = hype and hype:FindFirstChild("Countdown")
	return (banner ~= nil and banner.Visible) or (countdown ~= nil and countdown.Visible)
end

local function display(item)
	showing = item
	showToken += 1
	local token = showToken
	setToastKind(item.Kind, item.Icon)
	toastTap.Visible = item.Action ~= nil
	toastHeadline.Text = item.Headline
	local second = item.Kind == "Hint" and item.Second or nil
	if second then
		local key = string.gsub(item.Headline, "%d+", "#")
		hintSeen[key] = (hintSeen[key] or 0) + 1
		if hintSeen[key] > HINT_SECOND_LINE_TIMES then
			second = nil
		end
	end
	toastSecond.Text = second or ""
	toastSecond.Visible = second ~= nil
	local left = if toastIcon.Visible then UIStyle.toastInset else 8 -- text starts right of the icon
	toastFrame.Size = UDim2.fromOffset(toastWidth, if second then 62 else 44)
	toastHeadline.Size = if second then UDim2.new(1, -left - 8, 0, 30) else UDim2.new(1, -left - 8, 1, 0)
	toastHeadline.Position = UDim2.fromOffset(left, if second then 4 else 0)
	toastSecond.Size = UDim2.new(1, -left - 8, 0, 22)
	toastSecond.Position = UDim2.fromOffset(left, 34)
	toastFrame.Visible = true
	-- The 12-thing budget, at once rather than next frame: the toast takes the feed's and Order Up's place.
	feed.Visible = false
	orderChip.Visible = false
	if item.Sticky then
		return -- the guide's hint stays until its step is done or another toast takes the slot
	end
	task.delay(item.Seconds or TOAST_SECONDS, function()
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

local function toast(text: string)
	local headline, second = string.match(text, "^(.-)\n(.*)$")
	headline = headline or text
	push({ Kind = kindOf(headline), Headline = headline, Second = second })
end
remotes:WaitForChild("Notify").OnClientEvent:Connect(toast)

-- Spec 4.5: one of your trophies was lifted off your nest. A red banner; tapping it starts tracking
-- (FlightClient's pointer and highlight, MatchClient's minimap target read the part's TrackUntil).
remotes:WaitForChild("TrophyTaken").OnClientEvent:Connect(function(part: BasePart, seconds: number, thief: Player?, itemName: string?)
	local takenAt = os.clock()
	push({
		Kind = "Danger",
		Headline = string.format("%s stolen! %s to track %s", itemName or "Trophy", if touch then "Tap" else "Click", if thief then thief.DisplayName else "the thief"),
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

-- Update -------------------------------------------------------------------

local function update()
	local now = Workspace:GetServerTimeNow()
	local list = ranked()

	-- Score chip.
	local rank = table.find(list, player) or 1
	rankLabel.Text = "#" .. rank
	scoreLabel.Text = commas(stat(player, "Score"))
	scoreLabel.Size = UDim2.fromOffset(math.max(40, scoreLabel.TextBounds.X), S.Row)
	local income = player:GetAttribute("Income") or 0
	incomeLabel.Text = string.format("+%s/s", if income < 10 then string.format("%.1f", income) else tostring(math.floor(income)))
	incomePill.Size = UDim2.fromOffset(incomeLabel.TextBounds.X + 16, 26)
	incomePill.BackgroundColor3 = if player:GetAttribute("GuideStep") == 4 then C.Yellow else C.Green -- spec 5.4
	scoreChip.Size = UDim2.fromOffset(52 + scoreLabel.Size.X.Offset + 8 + incomePill.Size.X.Offset + 8, S.Row)

	top5.Position = UDim2.fromOffset(S.Margin + scoreChip.Size.X.Offset + S.Gap, S.Margin)
	local hype = player.PlayerGui:FindFirstChild("FlockHeistHype")
	local countdown = hype and hype:FindFirstChild("Countdown")
	if countdown and countdown.Visible then
		top5.Visible = false -- the countdown sits where the list would open
	end
	if top5.Visible then
		top5.Size = UDim2.fromOffset(TOP5_WIDTH, 8 + 30 * math.min(5, #list)) -- only as tall as the rows shown
		local leaderId = sharedFolder:GetAttribute("MatchLeader")
		for index, row in topRows do
			local p = list[index]
			row.Frame.Visible = p ~= nil
			if p then
				local you = p == player
				row.Name.Text = string.format("%d  %s", index, if you then "You" else p.DisplayName)
				row.Crown.Visible = p.UserId == leaderId
				row.Score.Text = commas(stat(p, "Score"))
				row.Frame.BackgroundTransparency = if you then 0 else 1
				row.Name.TextColor3 = if you then C.Charcoal else C.White
				row.Score.TextColor3 = row.Name.TextColor3
			end
		end
	end

	-- Upgrades: spendable Crumbs; yellow only when something is affordable.
	local crumbs = stat(player, "Crumbs")
	local cheapest = cheapestCost()
	upgrades:setText(commas(crumbs), if touch then "Upgrades" else "Upgrades [U]")
	upgrades:setColor(if cheapest and crumbs >= cheapest then "Yellow" else "Cream")
	if panel.Visible then
		refreshPanel()
	end

	-- Lock.
	local lockedFor = (player:GetAttribute("LockedUntil") or 0) - now
	local readyIn = (player:GetAttribute("LockReadyAt") or 0) - now
	local key = if touch then nil else "[L]"
	lock:setIcon(if lockedFor > 0 and not player:GetAttribute("LockOff") then UIStyle.Icons.Shield else UIStyle.Icons.Lock)
	if os.clock() < raidUntil and lockedFor <= 0 and readyIn <= 0 and not player:GetAttribute("LockOff") then
		lock:setColor("Red")
		lock:setText("Lock!", "Raid!")
	elseif player:GetAttribute("LockOff") then
		lock:setColor("Grey")
		lock:setText("Off", "No locks")
	elseif lockedFor > 0 then
		lock:setColor("Green")
		lock:setText(string.format("%ds", math.ceil(lockedFor)), "Protected")
	elseif readyIn > 0 then
		lock:setColor("Grey")
		lock:setText(string.format("%ds", math.ceil(readyIn)), "Recharging")
	else
		lock:setColor("Cream")
		lock:setText("Lock", key)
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

	-- While the Upgrades panel or the top 5 is open the toast moves into the gap between it and the minimap.
	if panel.Visible or top5.Visible then
		local left = if panel.Visible then S.Margin + PANEL_WIDTH + S.Gap else top5.Position.X.Offset + TOP5_WIDTH + S.Gap
		local right = UIStyle.viewport().X - S.Margin - S.Minimap - S.Gap
		toastWidth = math.min(TOAST_WIDTH, right - left)
		toastFrame.Position = UDim2.fromOffset((left + right) / 2, S.Margin)
	else
		toastWidth = TOAST_WIDTH
		toastFrame.Position = UDim2.new(0.5, 0, 0, S.Margin)
	end
	toastFrame.Size = UDim2.fromOffset(toastWidth, toastFrame.Size.Y.Offset)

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

	-- Order Up.
	local orderName = sharedFolder:GetAttribute("OrderLoot")
	local endsAt = sharedFolder:GetAttribute("OrderEndsAt")
	if orderName and endsAt and now < endsAt then
		local foodIcon = UIStyle.FoodIcons[orderName]
		orderIcon.Image = foodIcon or ""
		orderIcon.Visible = foodIcon ~= nil
		local left = if foodIcon then 28 else 10
		orderLabel.Text = string.format("%s pays x%d", if foodIcon then "" else orderName, Config.Order.Multiplier):gsub("^ ", "")
		orderLabel.Size = UDim2.new(1, -left - 8, 1, 0)
		orderLabel.Position = UDim2.fromOffset(left, 0)
		orderChip.Size = UDim2.fromOffset(left + orderLabel.TextBounds.X + 10, S.Timer)
		orderChip.Visible = not toastFrame.Visible and not bannerUp() -- the 12-thing budget: steps aside for messages
	else
		orderChip.Visible = false
	end

	-- The 12-thing budget (spec rule 6): the feed is the least urgent thing, so it steps aside while a
	-- toast, a pointer (drawn by FlightClient) or a banner is showing.
	local controls = player.PlayerGui:FindFirstChild("FlockHeistControls")
	local pointing = controls ~= nil and controls:GetAttribute("PointerShown") == true
	feed.Visible = not toastFrame.Visible and not pointing and not bannerUp() -- a banner would cover the line ends
end

RunService.RenderStepped:Connect(update)
-- A banner arrives through HypeClient's event: lay out at once, so a toast never shares a frame with it.
task.spawn(function()
	local banner = player.PlayerGui:WaitForChild("FlockHeistHype"):WaitForChild("Banner")
	banner:GetPropertyChangedSignal("Visible"):Connect(update)
end)
