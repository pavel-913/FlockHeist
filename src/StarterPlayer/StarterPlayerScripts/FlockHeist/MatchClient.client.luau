--!nonstrict
-- MatchClient (match experiment): the match HUD, built with UIStyle.
--
--   Centre        at match end: a podium for the top three (medals), then a results list for everyone with
--                 score, XP and awards. A cream panel that fits a 280-point-tall phone screen.
--   Top right     a round minimap (in the HUD root) that turns with the camera: faint outlines of the landmarks (tree,
--                 bandstand, cafe, cart, the path loop), free nest spots, you, your nest, other nests in owner colours,
--                 the crown, rare spawns, and a trophy you track (its local TrackUntil attribute, after the "stolen" banner).
--
-- Everything here only reads: match state comes from attributes on ReplicatedStorage.FlockHeist,
-- scores from leaderstats.Score, and world things from CollectionService tags the server sets.

local CollectionService = game:GetService("CollectionService")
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

local tuning = Config.Match
local C = UIStyle.Colors
local S = UIStyle.Size
local T = UIStyle.TextSize
local I = UIStyle.Icons

-- Roblox's player list sits top right on PC, over the minimap; our leaderboard replaces it.
game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistMatch"
gui.ResetOnSpawn = false
gui.DisplayOrder = 4 -- the results panel covers the HUD (2); banners (5) stay above it
gui.Parent = player:WaitForChild("PlayerGui")
UIStyle.attachScale(gui)

local function corner(parent: Instance, radius: UDim)
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
end

local function outline(parent: Instance)
	local s = Instance.new("UIStroke")
	s.Color = C.Charcoal
	s.Thickness = S.Outline
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
end

local function commas(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- Podium and results -------------------------------------------------------

local MEDALS = { I.MedalGold, I.MedalSilver, I.MedalBronze }
local PODIUM_COLORS = { C.Yellow, C.Grey, Color3.fromRGB(205, 130, 70) }
local PODIUM_SLOTS = { 2, 1, 3 } -- left to right: 2nd, 1st, 3rd
local PODIUM_HEIGHTS = { 1, 0.72, 0.52 } -- by place, as a share of the tallest block
local AWARD_ICONS = { ["Top Pecker"] = I.MedalGold, ["Biggest Heist"] = I.Trophy, ["Master Thief"] = I.Star, ["Biggest Flock"] = I.Flock }

local results = UIStyle.panel({ Name = "Results", Size = UDim2.fromOffset(520, 330), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui, Visible = false })
results.ZIndex = 20
UIStyle.icon({ Image = I.Trophy, Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(12, 8), Parent = results })
local resultsTitle = UIStyle.label({ Name = "Title", Text = "MATCH OVER", TextSize = T.Heading, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -64, 0, 40), Position = UDim2.fromOffset(52, 4), Parent = results })

local content = Instance.new("Frame")
content.Name = "Content"
content.BackgroundTransparency = 1
content.Size = UDim2.new(1, -20, 1, -54)
content.Position = UDim2.fromOffset(10, 46)
content.Parent = results

-- The panel fits the screen: up to 520 x 330 layout points, less on a small phone.
local function fitPanel()
	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(844, 390)
	local scale = UIStyle.scaleFor(viewport)
	local area = (viewport - Vector2.new(0, GuiService:GetGuiInset().Y)) / scale
	results.Size = UDim2.fromOffset(math.min(520, area.X - 2 * S.Margin), math.min(330, area.Y - 2 * S.Margin))
end

local function showPodium(list)
	content:ClearAllChildren()
	resultsTitle.Text = "MATCH OVER"
	for column, place in PODIUM_SLOTS do
		local entry = list[place]
		local x = (column - 1) / 3
		local height = 0.55 * PODIUM_HEIGHTS[place]
		local block = Instance.new("Frame")
		block.Name = "Place" .. place
		block.AnchorPoint = Vector2.new(0, 1)
		block.Size = UDim2.new(1 / 3, -12, height, 0)
		block.Position = UDim2.new(x, 6, 1, 0)
		block.BackgroundColor3 = PODIUM_COLORS[place]
		block.Parent = content
		corner(block, UDim.new(0, S.ButtonCorner))
		outline(block)
		UIStyle.label({ Name = "Number", Text = tostring(place), TextSize = T.Number, Color = C.White, Outlined = true, Size = UDim2.fromScale(1, 1), Parent = block })
		if entry then
			local top = 1 - height
			UIStyle.icon({ Name = "Medal" .. place, Image = MEDALS[place], Size = UDim2.fromOffset(36, 36), Position = UDim2.new(x + 1 / 6, 0, top, -4), AnchorPoint = Vector2.new(0.5, 1), Parent = content })
			local name = UIStyle.label({ Name = "Name" .. place, Text = if entry.UserId == player.UserId then "You" else entry.Name, TextSize = T.Label, Size = UDim2.new(1 / 3, -12, 0, 20), Position = UDim2.new(x, 6, top, -84), Parent = content })
			name.TextTruncate = Enum.TextTruncate.AtEnd
			local score = Instance.new("Frame")
			score.Name = "Score" .. place
			score.BackgroundTransparency = 1
			score.Size = UDim2.new(1 / 3, -12, 0, 20)
			score.Position = UDim2.new(x, 6, top, -62)
			score.Parent = content
			local layout = Instance.new("UIListLayout")
			layout.FillDirection = Enum.FillDirection.Horizontal
			layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			layout.VerticalAlignment = Enum.VerticalAlignment.Center
			layout.Padding = UDim.new(0, 4)
			layout.Parent = score
			UIStyle.icon({ Image = I.Coin, Size = UDim2.fromOffset(18, 18), LayoutOrder = 1, Parent = score })
			local amount = UIStyle.label({ Text = commas(entry.Score), TextSize = T.Body, LayoutOrder = 2, Size = UDim2.fromOffset(70, 20), Parent = score })
			amount.AutomaticSize = Enum.AutomaticSize.X
			amount.Size = UDim2.fromOffset(0, 20)
		end
	end
end

local function showList(list)
	content:ClearAllChildren()
	resultsTitle.Text = "RESULTS"
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "List"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = C.Charcoal
	scroll.Parent = content
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	for rank, entry in list do
		local you = entry.UserId == player.UserId
		local row = Instance.new("Frame")
		row.Name = "Row" .. rank
		row.LayoutOrder = rank
		row.Size = UDim2.new(1, -8, 0, 30)
		row.BackgroundColor3 = if you then C.Yellow else C.CreamLip
		row.BorderSizePixel = 0
		row.Parent = scroll
		corner(row, UDim.new(0, 8))
		local medal = MEDALS[rank]
		if medal then
			UIStyle.icon({ Image = medal, Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0, 4, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
		else
			UIStyle.label({ Text = tostring(rank), TextSize = T.Label, Size = UDim2.fromOffset(28, 30), Parent = row })
		end
		local name = UIStyle.label({ Name = "Name", Text = if you then "You" else entry.Name, TextSize = T.Label, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0.34, -36, 1, 0), Position = UDim2.fromOffset(34, 0), Parent = row })
		name.TextTruncate = Enum.TextTruncate.AtEnd
		UIStyle.icon({ Image = I.Coin, Size = UDim2.fromOffset(18, 18), Position = UDim2.new(0.34, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
		UIStyle.label({ Name = "Score", Text = commas(entry.Score), TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0.16, -22, 1, 0), Position = UDim2.new(0.34, 22, 0, 0), Parent = row })
		UIStyle.label({ Name = "Xp", Text = string.format("+%d XP", entry.Xp), TextSize = T.Body, Color = C.GreenLip, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0.16, 0, 1, 0), Position = UDim2.fromScale(0.5, 0), Parent = row })
		if entry.Award then
			UIStyle.icon({ Image = AWARD_ICONS[entry.Award] or I.Star, Size = UDim2.fromOffset(22, 22), Position = UDim2.new(0.66, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
			local award = UIStyle.label({ Name = "Award", Text = entry.Award, TextSize = T.Body, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0.34, -28, 1, 0), Position = UDim2.new(0.66, 26, 0, 0), Parent = row })
			award.TextTruncate = Enum.TextTruncate.AtEnd
		end
	end
end

local shownResults = 0 -- bumps each match end, so an old podium timer cannot switch a newer screen
remotes:WaitForChild("MatchResults").OnClientEvent:Connect(function(list)
	shownResults += 1
	local mine = shownResults
	fitPanel()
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

-- Round, Config.Hud.Minimap points, in the HUD root (HudClient's ScreenGui and its one UIScale).
local H = Config.Hud
local map = Instance.new("CanvasGroup") -- a CanvasGroup clips its children to the round corner
map.Name = "Minimap"
map.Size = UDim2.fromOffset(H.Minimap, H.Minimap)
map.Position = UDim2.new(1, -H.Margin, 0, H.Margin) -- top right; HudClient puts the timer under it
map.AnchorPoint = Vector2.new(1, 0)
map.BackgroundColor3 = Color3.fromRGB(60, 110, 60)
map.BackgroundTransparency = 1 - H.MinimapOpacity
map.Interactable = false
map.Parent = player.PlayerGui:WaitForChild("FlockHeistHud")
corner(map, UDim.new(1, 0))
local rim = Instance.new("UIStroke")
rim.Thickness = H.MinimapOutline
rim.Color = C.White
rim.Parent = map

local me = UIStyle.label({ Name = "Me", Text = "\u{25B2}", TextSize = T.Label, Color = C.White, Outlined = true, Size = UDim2.fromOffset(18, 18), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = map })
me.ZIndex = 5

local blips: { [Instance]: GuiObject } = {}

-- A blip is an icon (image) or, for other birds' nests, a dot in the owner's colour.
local function makeBlip(key: Instance, image: string?, color: Color3, size: number, z: number): GuiObject
	local blip = blips[key]
	if blip then
		return blip
	end
	if image then
		blip = UIStyle.icon({ Image = image, Size = UDim2.fromOffset(size, size), Parent = map })
	else
		blip = Instance.new("Frame")
		blip.Size = UDim2.fromOffset(size, size)
		blip.BackgroundColor3 = color
		blip.Parent = map
		corner(blip, UDim.new(0.5, 0))
	end
	blip.ZIndex = z
	blip.AnchorPoint = Vector2.new(0.5, 0.5)
	blips[key] = blip
	return blip
end

-- Landmark outlines (parts Greybox tags FlockHeistMapShape): faint, under everything else, turned with the
-- camera like the rest of the map. Made once per part.
local MIN_SHAPE = 4 -- points: small landmarks stay visible
local shapes: { [BasePart]: Frame } = {}
local function shapeFor(part: BasePart): Frame
	local shape = shapes[part]
	if shape then
		return shape
	end
	shape = Instance.new("Frame")
	shape.Name = "Shape_" .. part.Name
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.BackgroundTransparency = 1
	shape.ZIndex = 1
	shape.Parent = map
	if part:GetAttribute("MapRound") then
		corner(shape, UDim.new(1, 0))
	end
	local line = Instance.new("UIStroke")
	line.Color = C.White
	line.Transparency = 0.55
	line.Thickness = 1
	line.Parent = shape
	shapes[part] = shape
	return shape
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
	local radius = H.Minimap / 2
	local scale = radius / tuning.MinimapRange
	local center = root.Position

	-- Your own heading, relative to the camera (the map is turned so "up" is where the camera looks).
	local facing = root.CFrame.LookVector
	me.Rotation = math.deg(math.atan2(facing:Dot(right), facing:Dot(forward)))

	for _, part in CollectionService:GetTagged("FlockHeistMapShape") do
		local shape = shapeFor(part)
		local offset = part.Position - center
		shape.Position = UDim2.new(0.5, offset:Dot(right) * scale, 0.5, -offset:Dot(forward) * scale)
		shape.Size = UDim2.fromOffset(math.max(MIN_SHAPE, part.Size.X * scale), math.max(MIN_SHAPE, part.Size.Z * scale))
		local axis = part.CFrame.RightVector -- the part's X axis, as the map shows it
		shape.Rotation = math.deg(math.atan2(-axis:Dot(forward), axis:Dot(right)))
	end

	local seen = {}
	local function place(key: Instance, position: Vector3, image: string?, color: Color3, size: number, z: number)
		local blip = makeBlip(key, image, color, size, z)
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

	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		local ownerId = nest:GetAttribute("OwnerId")
		if ownerId then
			if ownerId == player.UserId then
				place(nest, nest.Position, I.House, C.White, 22, 3)
			else
				place(nest, nest.Position, nil, tuning.NestColors[nest:GetAttribute("NestIndex")] or C.White, 10, 2)
			end
		else
			place(nest, nest.Position, nil, C.Grey, 6, 2) -- a free nest spot
		end
	end

	for _, part in CollectionService:GetTagged("FlockHeistRare") do
		if part.Transparency < 1 then
			place(part, part.Position, I.Star, C.Yellow, 18, 4)
		end
	end

	-- A trophy you chose to track (spec 4.6): the target marker.
	local now = os.clock()
	for _, part in CollectionService:GetTagged("FlockHeistTrophy") do
		if (part:GetAttribute("TrackUntil") or 0) > now then
			place(part, part.Position, I.Target, C.Red, 22, 6)
		end
	end

	local leaderId = sharedFolder:GetAttribute("MatchLeader")
	local leader = leaderId and Players:GetPlayerByUserId(leaderId)
	local leaderRoot = leader and leader.Character and leader.Character:FindFirstChild("HumanoidRootPart")
	if leaderRoot then
		place(leader, leaderRoot.Position, I.Crown, C.Yellow, 20, 4)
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
