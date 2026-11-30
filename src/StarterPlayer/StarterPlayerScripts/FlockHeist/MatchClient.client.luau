--!nonstrict
-- MatchClient (match experiment): the match HUD.
--
--   Top left      match timer, live top-5 leaderboard and your own rank, then the event feed below it.
--   Centre        at match end: a podium for the top three, then a results list for everyone.
--   Top right     a round minimap that turns with the camera: your nest, other nests in owner colours,
--                 the leader's crown, rare spawns, and your stolen trophy while it is away from your nest.
--
-- Everything here only reads: match state comes from attributes on ReplicatedStorage.FlockHeist,
-- scores from leaderstats.Score, and world things from CollectionService tags the server sets.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local remotes = sharedFolder:WaitForChild("Remotes")

local tuning = Config.Match
local DARK = Color3.fromRGB(20, 24, 32)
local GOLD = Color3.fromRGB(255, 210, 60)

-- Roblox's player list sits top right on PC, over the minimap; our leaderboard replaces it.
game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistMatch"
gui.ResetOnSpawn = false
gui.Parent = player:WaitForChild("PlayerGui")

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: UDim2, position: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.Size = size
	l.Position = position
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.GothamBold
	l.TextScaled = true
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.5
	l.Text = text
	l.Parent = parent
	return l
end

local function scoreOf(p: Player): number
	local stats = p:FindFirstChild("leaderstats")
	local score = stats and stats:FindFirstChild("Score")
	return if score then score.Value else 0
end

local function clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- Timer and leaderboard ----------------------------------------------------

local board = Instance.new("Frame")
board.Name = "Leaderboard"
board.Size = UDim2.fromOffset(230, 34 + 26 * (tuning.LeaderboardSize + 1))
board.Position = UDim2.fromOffset(16, 8)
board.BackgroundColor3 = DARK
board.BackgroundTransparency = 0.35
board.Parent = gui
corner(board, UDim.new(0, 8))

local timerLabel = label(board, "", UDim2.new(1, -16, 0, 30), UDim2.fromOffset(8, 2))
timerLabel.TextColor3 = GOLD

local rows = {}
for index = 1, tuning.LeaderboardSize + 1 do -- the extra row is "you", when you are outside the top 5
	local row = label(board, "", UDim2.new(1, -16, 0, 24), UDim2.fromOffset(8, 34 + 26 * (index - 1)))
	row.TextXAlignment = Enum.TextXAlignment.Left
	rows[index] = row
end

local function ranked(): { Player }
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		local sa, sb = scoreOf(a), scoreOf(b)
		if sa ~= sb then
			return sa > sb
		end
		return a.UserId < b.UserId
	end)
	return list
end

local function updateBoard()
	local now = Workspace:GetServerTimeNow()
	local state = sharedFolder:GetAttribute("MatchState")
	if state == "Running" then
		timerLabel.Text = "MATCH " .. clock((sharedFolder:GetAttribute("MatchEndsAt") or now) - now)
	elseif state == "Intermission" then
		timerLabel.Text = "NEXT MATCH IN " .. clock((sharedFolder:GetAttribute("NextMatchAt") or now) - now)
	else
		timerLabel.Text = "Waiting for a match"
	end

	local list = ranked()
	local leaderId = sharedFolder:GetAttribute("MatchLeader")
	local myRank = table.find(list, player)
	for index = 1, tuning.LeaderboardSize do
		local p = list[index]
		local row = rows[index]
		if p then
			local crown = if p.UserId == leaderId then " 👑" else ""
			row.Text = string.format("%d. %s%s   %d", index, p.DisplayName, crown, scoreOf(p))
			row.TextColor3 = if p == player then GOLD else Color3.new(1, 1, 1)
		else
			row.Text = ""
		end
	end
	local youRow = rows[tuning.LeaderboardSize + 1]
	if myRank and myRank > tuning.LeaderboardSize then
		youRow.Text = string.format("You: #%d   %d", myRank, scoreOf(player))
		youRow.TextColor3 = GOLD
	else
		youRow.Text = ""
	end
end

-- Event feed ---------------------------------------------------------------

local feedFrame = Instance.new("Frame")
feedFrame.Name = "Feed"
feedFrame.BackgroundTransparency = 1
feedFrame.Size = UDim2.fromOffset(320, 26 * Config.Combat.FeedLines)
feedFrame.Position = UDim2.new(0, 16, 0, board.Position.Y.Offset + board.Size.Y.Offset + 6)
feedFrame.Parent = gui
local feedLayout = Instance.new("UIListLayout")
feedLayout.SortOrder = Enum.SortOrder.LayoutOrder
feedLayout.Padding = UDim.new(0, 2)
feedLayout.Parent = feedFrame

local feedCount = 0
remotes:WaitForChild("Feed").OnClientEvent:Connect(function(text: string)
	local combat = Config.Combat
	feedCount += 1
	local line = label(feedFrame, text, UDim2.new(1, 0, 0, 24), UDim2.new())
	line.Name = "Line" .. feedCount
	line.LayoutOrder = feedCount
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.TextScaled = false
	line.TextSize = 18
	line.TextTruncate = Enum.TextTruncate.AtEnd
	local lines = {}
	for _, child in feedFrame:GetChildren() do
		if child:IsA("TextLabel") then
			table.insert(lines, child)
		end
	end
	table.sort(lines, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for index = 1, #lines - combat.FeedLines do
		lines[index]:Destroy()
	end
	task.delay(combat.FeedSeconds, function()
		if line.Parent then
			local fade = TweenInfo.new(combat.FeedFadeSeconds)
			TweenService:Create(line, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			task.wait(combat.FeedFadeSeconds)
			line:Destroy()
		end
	end)
end)

-- Podium and results -------------------------------------------------------

local results = Instance.new("Frame")
results.Name = "Results"
results.Size = UDim2.fromOffset(520, 380)
results.Position = UDim2.fromScale(0.5, 0.45)
results.AnchorPoint = Vector2.new(0.5, 0.5)
results.BackgroundColor3 = DARK
results.BackgroundTransparency = 0.15
results.Visible = false
results.Parent = gui
corner(results, UDim.new(0, 12))

local resultsTitle = label(results, "MATCH OVER", UDim2.new(1, -20, 0, 44), UDim2.fromOffset(10, 8))
resultsTitle.TextColor3 = GOLD

local content = Instance.new("Frame")
content.BackgroundTransparency = 1
content.Size = UDim2.new(1, -20, 1, -64)
content.Position = UDim2.fromOffset(10, 56)
content.Parent = results

local PODIUM_COLORS = { GOLD, Color3.fromRGB(200, 205, 215), Color3.fromRGB(205, 130, 70) }
local PODIUM_SLOTS = { 2, 1, 3 } -- left to right: 2nd, 1st, 3rd
local PODIUM_HEIGHTS = { 1, 0.7, 0.5 } -- by place, as a share of the tallest block

local function showPodium(list)
	content:ClearAllChildren()
	resultsTitle.Text = "MATCH OVER"
	for column, place in PODIUM_SLOTS do
		local entry = list[place]
		local x = (column - 1) / 3
		local block = Instance.new("Frame")
		block.Name = "Place" .. place
		block.AnchorPoint = Vector2.new(0, 1)
		block.Size = UDim2.new(1 / 3, -12, 0.62 * PODIUM_HEIGHTS[place], 0)
		block.Position = UDim2.new(x, 6, 1, 0)
		block.BackgroundColor3 = PODIUM_COLORS[place]
		block.Parent = content
		corner(block, UDim.new(0, 8))
		local placeText = label(block, tostring(place), UDim2.fromScale(1, 0.6), UDim2.fromScale(0, 0.2))
		placeText.TextColor3 = DARK
		placeText.TextStrokeTransparency = 1
		if entry then
			local top = 1 - 0.62 * PODIUM_HEIGHTS[place]
			local name = label(content, entry.Name, UDim2.new(1 / 3, -12, 0, 30), UDim2.new(x, 6, top, -66))
			name.Name = "Name" .. place
			label(content, string.format("%d Crumbs", entry.Score), UDim2.new(1 / 3, -12, 0, 24), UDim2.new(x, 6, top, -34))
		end
	end
end

local function showList(list)
	content:ClearAllChildren()
	resultsTitle.Text = "RESULTS"
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = content
	for rank, entry in list do
		local row = label(content, "", UDim2.new(1, 0, 0, 26), UDim2.new())
		row.Name = "Row" .. rank
		row.LayoutOrder = rank
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Text = string.format("%d. %s   %d Crumbs   +%d XP", rank, entry.Name, entry.Score, entry.Xp)
			.. (if entry.Award then "   ★ " .. entry.Award else "")
		row.TextColor3 = if entry.UserId == player.UserId then GOLD else Color3.new(1, 1, 1)
	end
end

local shownResults = 0 -- bumps each match end, so an old podium timer cannot switch a newer screen
remotes:WaitForChild("MatchResults").OnClientEvent:Connect(function(list)
	shownResults += 1
	local mine = shownResults
	results.Visible = true
	showPodium(list)
	task.delay(tuning.PodiumSeconds, function()
		if mine == shownResults and results.Visible then
			showList(list)
		end
	end)
end)

sharedFolder:GetAttributeChangedSignal("MatchState"):Connect(function()
	if sharedFolder:GetAttribute("MatchState") == "Running" then
		results.Visible = false
	end
end)

-- Minimap ------------------------------------------------------------------

local map = Instance.new("CanvasGroup") -- a CanvasGroup clips its children to the round corner
map.Name = "Minimap"
map.Size = UDim2.fromOffset(tuning.MinimapSize, tuning.MinimapSize)
map.Position = UDim2.new(1, -16, 0, 8) -- top right: clear of the phone thumbstick (bottom left) and jump button (bottom right)
map.AnchorPoint = Vector2.new(1, 0)
map.BackgroundColor3 = Color3.fromRGB(60, 110, 60)
map.BackgroundTransparency = 0.25
map.Parent = gui
corner(map, UDim.new(0.5, 0))
local rim = Instance.new("UIStroke")
rim.Thickness = 3
rim.Color = DARK
rim.Parent = map

local me = label(map, "▲", UDim2.fromOffset(18, 18), UDim2.fromScale(0.5, 0.5))
me.AnchorPoint = Vector2.new(0.5, 0.5)
me.ZIndex = 5

local blips: { [Instance]: GuiObject } = {}

local function makeBlip(key: Instance, text: string?, color: Color3, size: number): GuiObject
	local blip = blips[key]
	if blip then
		return blip
	end
	if text then
		blip = label(map, text, UDim2.fromOffset(size, size), UDim2.new())
		blip.TextColor3 = color
		blip.ZIndex = 4
	else
		blip = Instance.new("Frame")
		blip.Size = UDim2.fromOffset(size, size)
		blip.BackgroundColor3 = color
		blip.Parent = map
		corner(blip, UDim.new(0.5, 0))
		blip.ZIndex = 2
	end
	blip.AnchorPoint = Vector2.new(0.5, 0.5)
	blips[key] = blip
	return blip
end

local function myNest(): BasePart?
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		if nest:GetAttribute("OwnerId") == player.UserId then
			return nest
		end
	end
	return nil
end

local function updateMap()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not root or not camera then
		return
	end
	local look = camera.CFrame.LookVector
	local forward = Vector3.new(look.X, 0, look.Z)
	if forward.Magnitude < 0.01 then
		forward = Vector3.new(0, 0, -1)
	end
	forward = forward.Unit
	local right = Vector3.new(-forward.Z, 0, forward.X)
	local radius = tuning.MinimapSize / 2
	local scale = radius / tuning.MinimapRange
	local center = root.Position

	-- Your own heading, relative to the camera (the map is turned so "up" is where the camera looks).
	local facing = root.CFrame.LookVector
	me.Rotation = math.deg(math.atan2(facing:Dot(right), facing:Dot(forward)))

	local seen = {}
	local function place(key: Instance, position: Vector3, text: string?, color: Color3, size: number)
		local blip = makeBlip(key, text, color, size)
		local offset = position - center
		local x, y = offset:Dot(right) * scale, -offset:Dot(forward) * scale
		local length = math.sqrt(x * x + y * y)
		local edge = radius - size / 2 - 2
		if length > edge then -- pinned to the rim, so far things still show their direction
			x, y = x / length * edge, y / length * edge
		end
		blip.Position = UDim2.new(0.5, x, 0.5, y)
		seen[key] = true
	end

	local home = nil
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		local ownerId = nest:GetAttribute("OwnerId")
		if ownerId then
			local mine = ownerId == player.UserId
			local color = tuning.NestColors[nest:GetAttribute("NestIndex")] or Color3.new(1, 1, 1)
			if mine then
				home = nest
				place(nest, nest.Position, "⌂", color, 26)
			else
				place(nest, nest.Position, nil, color, 12)
			end
		end
	end

	for _, part in CollectionService:GetTagged("FlockHeistRare") do
		if part.Transparency < 1 then
			place(part, part.Position, "★", part.Color, 20)
		end
	end

	home = home or myNest()
	if home then
		for _, part in CollectionService:GetTagged("FlockHeistTrophy") do
			-- One of your trophies away from your nest: someone has it, or it was dropped on the way.
			local away = (part.Position - home.Position).Magnitude > Config.Raid.NestRadius + 2
			if part:GetAttribute("TrophyOwner") == player.UserId and away then
				place(part, part.Position, "!", Color3.fromRGB(255, 150, 40), 22)
			end
		end
	end

	local leaderId = sharedFolder:GetAttribute("MatchLeader")
	local leader = leaderId and Players:GetPlayerByUserId(leaderId)
	local leaderRoot = leader and leader.Character and leader.Character:FindFirstChild("HumanoidRootPart")
	if leaderRoot then
		place(leader, leaderRoot.Position, "👑", GOLD, 22)
	end

	for key, blip in blips do
		if not seen[key] then
			blip:Destroy()
			blips[key] = nil
		end
	end
end

RunService.RenderStepped:Connect(function()
	updateMap()
end)

task.spawn(function()
	while true do
		updateBoard()
		task.wait(0.25)
	end
end)
