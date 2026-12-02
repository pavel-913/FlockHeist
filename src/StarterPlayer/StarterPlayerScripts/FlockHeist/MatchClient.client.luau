--!nonstrict
-- MatchClient (match experiment): the match HUD, built with UIStyle.
--
--   Centre        at match end: the results screen: the top three birds on a podium, your rewards (XP lines and
--                 an award), and a Next match button counting down. A cream panel that fits a phone screen.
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

-- Results ------------------------------------------------------------------
-- One centred group (Config.Menu), Results margins from the screen edges. Left: the podium, one column per player
-- (at most three: 2nd, 1st, 3rd), each bird (a copy of their character in a ViewportFrame) standing on its numbered
-- block, first place wearing the crown, and a name plate under each block with the crumb and score (yours yellow).
-- Right: your rewards, their top level with the tallest block: one line per reward that exists in the build today
-- (XP, line by line, and an award). One yellow button, "Next match 0:20", centred ResultsGap below both.

local MENU = Config.Menu
-- Left to right, by how many players there are: only as many places as players.
local PODIUM_SLOTS = { { 1 }, { 2, 1 }, { 2, 1, 3 } }
local PODIUM_HEIGHTS = { 1, 0.72, 0.52 } -- by place, as a share of the tallest block
local AWARD_ICONS = { ["Top Pecker"] = I.MedalGold, ["Biggest Heist"] = I.Trophy, ["Master Thief"] = I.Star, ["Biggest Flock"] = I.Flock }
local ORDINALS = { "1st", "2nd", "3rd" }

local function ordinal(n: number): string
	return ORDINALS[n] or (tostring(n) .. "th")
end

local function clockText(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- No outer panel (the mockup): the podium stands on the scene, the rewards panel and the button are the only plates.
local results = Instance.new("Frame")
results.Name = "Results"
results.BackgroundTransparency = 1
results.Size = UDim2.fromOffset(MENU.ColumnWidth, MENU.ResultsHeight)
results.Position = UDim2.fromScale(0.5, 0.5)
results.AnchorPoint = Vector2.new(0.5, 0.5)
results.Visible = false
results.ZIndex = 20
results.Parent = gui

local podium = Instance.new("Frame")
podium.Name = "Podium"
podium.BackgroundTransparency = 1
podium.Parent = results

local rewards = UIStyle.panel({ Name = "Rewards", Size = UDim2.fromOffset(200, 200), Parent = results })

local nextButton = UIStyle.button({ Name = "NextMatch", Color = "Yellow", Text = "Next match", TextSize = T.Heading, Size = UDim2.fromOffset(MENU.NextButtonWidth, MENU.NextButtonHeight), Position = UDim2.fromScale(0.5, 1), AnchorPoint = Vector2.new(0.5, 1), Parent = results })
nextButton.Button.Activated:Connect(function()
	results.Visible = false -- back to the park until the next match starts
end)

-- The group fits the screen inside the Results margins: `columns` podium columns of up to ColumnWidth, the rewards
-- up to RewardsWidth, at most ResultsHeight tall. Returns the bird height (the tallest block's top in the podium).
local function fitPanel(columns: number): number
	local camera = Workspace.CurrentCamera
	local viewport = if camera then camera.ViewportSize else Vector2.new(844, 390)
	local scale = UIStyle.scaleFor(viewport)
	local area = (viewport - Vector2.new(0, GuiService:GetGuiInset().Y)) / scale
	local margin = if UIStyle.isTouch() then MENU.ResultsMarginTouch else MENU.ResultsMarginMouse
	local availWidth, availHeight = area.X - 2 * margin, area.Y - 2 * margin
	local height = math.min(MENU.ResultsHeight, availHeight)
	local rewardsWidth = math.min(MENU.RewardsWidth, math.floor(availWidth * MENU.RewardsShare))
	local columnWidth = math.min(MENU.ColumnWidth, math.floor((availWidth - MENU.ResultsGap - rewardsWidth) / columns))
	local podiumWidth = columns * columnWidth
	local width = podiumWidth + MENU.ResultsGap + rewardsWidth
	results.Size = UDim2.fromOffset(width, height)
	local podiumHeight = height - MENU.ResultsGap - MENU.NextButtonHeight
	podium.Position = UDim2.fromOffset(0, 0)
	podium.Size = UDim2.fromOffset(podiumWidth, podiumHeight)
	local birdHeight = math.min(MENU.BirdHeight, math.floor(podiumHeight * 0.45))
	rewards.Position = UDim2.fromOffset(podiumWidth + MENU.ResultsGap, birdHeight) -- showResults sets its height
	rewards.Size = UDim2.fromOffset(rewardsWidth, podiumHeight - birdHeight)
	nextButton.Button.Size = UDim2.fromOffset(math.min(MENU.NextButtonWidth, width), MENU.NextButtonHeight)
	return birdHeight
end

-- A player's bird for the podium: a copy of their character, posed upright, facing the camera.
local function birdView(userId: number, parent: Instance, size: Vector2): GuiObject
	local player_ = Players:GetPlayerByUserId(userId)
	local character = player_ and player_.Character
	if not character then
		-- They left: the bird icon stands in.
		return UIStyle.icon({ Image = I.Bird, Size = UDim2.fromOffset(size.X, size.Y), Parent = parent })
	end
	local view = Instance.new("ViewportFrame")
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromOffset(size.X, size.Y)
	view.Ambient = Color3.fromRGB(170, 170, 170)
	view.LightColor = Color3.new(1, 1, 1)
	view.LightDirection = Vector3.new(-1, -1, -1)
	view.Parent = parent
	local world = Instance.new("WorldModel")
	world.Parent = view
	local wasArchivable = character.Archivable
	character.Archivable = true -- a local change, only to copy it
	local copy = character:Clone()
	character.Archivable = wasArchivable
	if not copy then
		return view
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BaseScript") or item:IsA("Sound") or item:IsA("LayerCollector") or item:IsA("Constraint") or item:IsA("ParticleEmitter") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	copy:PivotTo(CFrame.Angles(0, math.pi, 0)) -- upright, facing +Z (the camera)
	copy.Parent = world
	-- One fixed idle pose: walk the joints out from the root and put each part at its rest offset (C0 and C1, no
	-- animation), so the bird never stands in the flap or glide it was caught in. Nothing solves joints in a
	-- ViewportFrame, so the parts are placed here and stay anchored.
	-- Every joint links two parts both ways: motors and welds by their C0 and C1 (the rest offset; a motor's
	-- animated Transform is left out), weld constraints by the offset they hold now (accessories).
	local links: { [BasePart]: { { Part: BasePart, Offset: CFrame } } } = {}
	local function link(a: BasePart, b: BasePart, offset: CFrame)
		links[a] = links[a] or {}
		table.insert(links[a], { Part = b, Offset = offset })
		links[b] = links[b] or {}
		table.insert(links[b], { Part = a, Offset = offset:Inverse() })
	end
	for _, joint in copy:GetDescendants() do
		if joint:IsA("JointInstance") and joint.Part0 and joint.Part1 then
			link(joint.Part0, joint.Part1, joint.C0 * joint.C1:Inverse())
		elseif joint:IsA("WeldConstraint") and joint.Part0 and joint.Part1 then
			link(joint.Part0, joint.Part1, joint.Part0.CFrame:ToObjectSpace(joint.Part1.CFrame))
		end
	end
	local rootPart = copy:FindFirstChild("HumanoidRootPart")
	local placed = { [rootPart or false] = true }
	local queue = { rootPart }
	while rootPart and #queue > 0 do
		local part = table.remove(queue, 1)
		for _, edge in links[part] or {} do
			if not placed[edge.Part] then
				placed[edge.Part] = true
				edge.Part.CFrame = part.CFrame * edge.Offset
				table.insert(queue, edge.Part)
			end
		end
	end
	local frame, extent = copy:GetBoundingBox()
	local camera = Instance.new("Camera")
	camera.FieldOfView = MENU.BirdFieldOfView
	local distance = (extent.Y / 2) / math.tan(math.rad(MENU.BirdFieldOfView / 2)) * 1.15
	camera.CFrame = CFrame.lookAt(frame.Position + Vector3.new(0, 0, distance), frame.Position)
	camera.Parent = view
	view.CurrentCamera = camera
	return view
end

local function showResults(list)
	podium:ClearAllChildren()
	for _, child in rewards:GetChildren() do
		if not child:IsA("UICorner") and not child:IsA("UIStroke") then
			child:Destroy()
		end
	end
	local oldPlate = results:FindFirstChild("YourPlate")
	if oldPlate then
		oldPlate:Destroy()
	end
	local slots = PODIUM_SLOTS[math.clamp(#list, 1, 3)]
	local birdHeight = fitPanel(#slots)
	local area = podium.Size
	local columnWidth = area.X.Offset / #slots
	-- Each column: the bird, its block (to the plate), the name plate under the block.
	local blockFoot = area.Y.Offset - MENU.PlateHeight - MENU.PlateGap
	local blockMax = blockFoot - birdHeight
	for column, place in slots do
		local entry = list[place]
		local x = (column - 1) * columnWidth
		-- A cream block standing on the plate row, its number neutral (yellow is only for your plate).
		local blockHeight = math.max(T.Number + 8, math.floor(blockMax * PODIUM_HEIGHTS[place]))
		local blockTop = blockFoot - blockHeight
		local block = Instance.new("Frame")
		block.Name = "Place" .. place
		block.Size = UDim2.fromOffset(columnWidth - 8, blockHeight)
		block.Position = UDim2.fromOffset(x + 4, blockTop)
		block.BackgroundColor3 = C.Cream
		block.Parent = podium
		corner(block, UDim.new(0, S.ButtonCorner))
		outline(block)
		UIStyle.label({ Name = "Number", Text = tostring(place), TextSize = T.Number, Color = C.Charcoal, Parent = block })
		if entry then
			local you = entry.UserId == player.UserId
			-- The bird stands on its block; first place wears the crown.
			local birdSize = Vector2.new(math.min(columnWidth - 8, birdHeight), birdHeight)
			local bird = birdView(entry.UserId, podium, birdSize)
			bird.Name = "Bird" .. place
			bird.Position = UDim2.fromOffset(x + columnWidth / 2, blockTop)
			bird.AnchorPoint = Vector2.new(0.5, 1)
			if place == 1 then
				UIStyle.icon({ Name = "Crown", Image = I.Crown, Size = UDim2.fromOffset(MENU.CrownIcon, MENU.CrownIcon), Position = UDim2.fromOffset(x + columnWidth / 2, blockTop - birdHeight + 2), AnchorPoint = Vector2.new(0.5, 0.5), Parent = podium })
			end
			-- The name plate under the block: name, then the crumb and score. Yours is yellow.
			local plate = Instance.new("Frame")
			plate.Name = "Plate" .. place
			plate.Size = UDim2.fromOffset(columnWidth - 8, MENU.PlateHeight)
			plate.Position = UDim2.fromOffset(x + 4, area.Y.Offset - MENU.PlateHeight)
			plate.BackgroundColor3 = if you then C.Yellow else C.Cream
			plate.Parent = podium
			corner(plate, UDim.new(0, 8))
			local rim = Instance.new("UIStroke")
			rim.Color = C.Charcoal
			rim.Thickness = 2
			rim.Parent = plate
			local name = UIStyle.label({ Name = "Name", Text = if you then "You" else entry.Name, TextSize = T.Body, Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 2), Parent = plate })
			name.TextTruncate = Enum.TextTruncate.AtEnd
			local scoreRow = Instance.new("Frame")
			scoreRow.BackgroundTransparency = 1
			scoreRow.Size = UDim2.new(1, 0, 0, 18)
			scoreRow.Position = UDim2.fromOffset(0, 20)
			scoreRow.Parent = plate
			local layout = Instance.new("UIListLayout")
			layout.FillDirection = Enum.FillDirection.Horizontal
			layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
			layout.VerticalAlignment = Enum.VerticalAlignment.Center
			layout.Padding = UDim.new(0, 4)
			layout.SortOrder = Enum.SortOrder.LayoutOrder
			layout.Parent = scoreRow
			UIStyle.crumb({ Size = UDim2.fromOffset(16, 16), LayoutOrder = 1, Parent = scoreRow })
			local score = UIStyle.label({ Text = commas(entry.Score), TextSize = T.Label, Size = UDim2.fromOffset(0, 18), LayoutOrder = 2, Parent = scoreRow })
			score.AutomaticSize = Enum.AutomaticSize.X
		end
	end

	-- Your rewards: one fixed layout. The header is "Rewards" with the XP total; the first line is your place ("2nd of 3",
	-- with its XP when the place earned some); then the other XP lines and the award. The panel is only as tall as
	-- its lines.
	local mine, rank = nil, nil
	for index, entry in list do
		if entry.UserId == player.UserId then
			mine, rank = entry, index
		end
	end
	local rows = Instance.new("Frame")
	rows.Name = "Lines"
	rows.BackgroundTransparency = 1
	rows.Size = UDim2.new(1, -20, 1, -16)
	rows.Position = UDim2.fromOffset(10, 8)
	rows.Parent = rewards
	local rowsLayout = Instance.new("UIListLayout")
	rowsLayout.SortOrder = Enum.SortOrder.LayoutOrder
	rowsLayout.Padding = UDim.new(0, MENU.RewardGap)
	rowsLayout.Parent = rows
	local lineCount = 0
	local function line(left: string, right: string?, icon: string?, header: boolean?)
		lineCount += 1
		local row = Instance.new("Frame")
		row.Size = UDim2.new(1, 0, 0, MENU.RewardRow)
		row.LayoutOrder = lineCount
		row.Parent = rows
		-- Every line but the header sits in its own outlined box (the mockup).
		row.BackgroundColor3 = MENU.RowColor
		row.BackgroundTransparency = if header then 1 else 0
		if not header then
			corner(row, UDim.new(0, MENU.RowCorner))
			local rim = Instance.new("UIStroke")
			rim.Color = C.Charcoal
			rim.Thickness = 2
			rim.Parent = row
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 8)
			pad.PaddingRight = UDim.new(0, 8)
			pad.Parent = row
		end
		local leftX = 0
		if icon then
			UIStyle.icon({ Image = icon, Size = UDim2.fromOffset(20, 20), Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = row })
			leftX = 24
		end
		local textSize = if header then T.Label else T.Body
		local label = UIStyle.label({ Text = left, TextSize = textSize, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -leftX - 56, 1, 0), Position = UDim2.fromOffset(leftX, 0), Parent = row })
		label.TextTruncate = Enum.TextTruncate.AtEnd
		if right then
			UIStyle.label({ Text = right, TextSize = textSize, Color = C.GreenLip, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(56, MENU.RewardRow), Position = UDim2.new(1, -56, 0, 0), Parent = row })
		end
	end
	if not mine then
		line("Join a match to earn XP", nil, nil, true)
	else
		line("Rewards", string.format("+%d XP", mine.Xp), nil, true)
		local parts = mine.XpParts or {}
		local placeXp = nil
		for _, part in parts do
			if part.Kind == "Place" then
				placeXp = part.Xp
			end
		end
		line(string.format("%s of %d", ordinal(rank), #list), if placeXp then string.format("+%d", placeXp) else nil)
		for _, part in parts do
			if part.Kind ~= "Place" then
				local text = if part.Kind == "Finish" then "Finished"
					elseif part.Kind == "Banks" then string.format("%d %s", part.Count, if part.Count == 1 then "bank" else "banks")
					elseif part.Kind == "Raids" then string.format("%d %s", part.Count, if part.Count == 1 then "raid" else "raids")
					else part.Award or "Award"
				line(text, string.format("+%d", part.Xp), if part.Kind == "Award" then AWARD_ICONS[part.Award] or I.Star else nil)
			end
		end
		if #parts == 0 then
			line("No XP: nothing banked")
		elseif mine.Saved == false then
			line("Not saved this time")
		end
	end
	-- Only as tall as its lines, its top level with the tallest block (higher only if it would reach the button).
	local contentHeight = lineCount * MENU.RewardRow + (lineCount - 1) * MENU.RewardGap + 16
	rewards.Size = UDim2.fromOffset(rewards.Size.X.Offset, contentHeight)
	rewards.Position = UDim2.fromOffset(rewards.Position.X.Offset, math.max(0, math.min(birdHeight, podium.Size.Y.Offset - contentHeight)))

	-- Not in the top three: your own yellow plate beside the podium: rank, "You", Crumb, score. It sits in the bottom row
	-- right of the Next match button (the rewards column has no room for it on a phone).
	if mine and rank > 3 then
		local plate = Instance.new("Frame")
		plate.Name = "YourPlate"
		local buttonRight = (results.Size.X.Offset + nextButton.Button.Size.X.Offset) / 2
		plate.Size = UDim2.fromOffset(math.min(area.X.Offset / 3, results.Size.X.Offset - buttonRight - MENU.YourPlateGap), MENU.PlateHeight)
		plate.Position = UDim2.fromOffset(buttonRight + MENU.YourPlateGap, results.Size.Y.Offset - (MENU.NextButtonHeight + MENU.PlateHeight) / 2)
		plate.BackgroundColor3 = C.Yellow
		plate.Parent = results
		corner(plate, UDim.new(0, 8))
		local rim = Instance.new("UIStroke")
		rim.Color = C.Charcoal
		rim.Thickness = 2
		rim.Parent = plate
		UIStyle.label({ Name = "Name", Text = string.format("%s  You", ordinal(rank)), TextSize = T.Body, Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 2), Parent = plate })
		local scoreRow = Instance.new("Frame")
		scoreRow.BackgroundTransparency = 1
		scoreRow.Size = UDim2.new(1, 0, 0, 18)
		scoreRow.Position = UDim2.fromOffset(0, 20)
		scoreRow.Parent = plate
		local layout = Instance.new("UIListLayout")
		layout.FillDirection = Enum.FillDirection.Horizontal
		layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		layout.VerticalAlignment = Enum.VerticalAlignment.Center
		layout.Padding = UDim.new(0, 4)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = scoreRow
		UIStyle.crumb({ Size = UDim2.fromOffset(16, 16), LayoutOrder = 1, Parent = scoreRow })
		local score = UIStyle.label({ Text = commas(mine.Score), TextSize = T.Label, Size = UDim2.fromOffset(0, 18), LayoutOrder = 2, Parent = scoreRow })
		score.AutomaticSize = Enum.AutomaticSize.X
	end
	results.Visible = true
end

-- The results screen owns the screen: the HUD (and the top bar strip) and Roblox's touch controls hide while it shows.
results:GetPropertyChangedSignal("Visible"):Connect(function()
	for _, name in { "FlockHeistHud", "FlockHeistTopbar" } do
		local hud = player.PlayerGui:FindFirstChild(name)
		if hud then
			hud.Enabled = not results.Visible
		end
	end
	GuiService.TouchControlsEnabled = not results.Visible
end)

remotes:WaitForChild("MatchResults").OnClientEvent:Connect(showResults)

-- The Next match button counts down to the next match; the screen closes when it starts.
RunService.RenderStepped:Connect(function()
	if results.Visible then
		local left = (sharedFolder:GetAttribute("NextMatchAt") or Workspace:GetServerTimeNow()) - Workspace:GetServerTimeNow()
		nextButton:setText("Next match " .. clockText(left))
	end
end)
sharedFolder:GetAttributeChangedSignal("MatchState"):Connect(function()
	if sharedFolder:GetAttribute("MatchState") == "Running" then
		results.Visible = false
	end
end)

-- Minimap ------------------------------------------------------------------

-- Round, UIStyle.minimapSize() points, in the HUD root (HudClient's ScreenGui and its one UIScale).
local H = Config.Hud
local map = Instance.new("CanvasGroup") -- a CanvasGroup clips its children to the round corner
map.Name = "Minimap"
map.Size = UDim2.fromOffset(UIStyle.minimapSize(), UIStyle.minimapSize())
map.Position = UDim2.new(1, -H.Margin, 0, H.Margin) -- top right; AdminClient puts the admin gear under it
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

local raidUntil = 0
remotes:WaitForChild("RaidAlert").OnClientEvent:Connect(function()
	raidUntil = os.clock() + Config.Raid.AlertSeconds
end)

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
	local size = UIStyle.minimapSize() -- follows the device (touch or mouse)
	map.Size = UDim2.fromOffset(size, size)
	local radius = size / 2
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
				-- Version D: your house flashes red while you are raided (the red danger toast shows meanwhile).
				local flash = os.clock() < raidUntil and math.sin(os.clock() * math.pi / Config.Hud.RaidPulseSeconds) > 0
				local house = blips[nest] :: ImageLabel
				if not house:FindFirstChildOfClass("UICorner") then
					corner(house, UDim.new(0.5, 0))
					house.BackgroundColor3 = C.Red -- a red disc behind the (green) house icon
				end
				house.BackgroundTransparency = if flash then 0 else 1
				house.Size = UDim2.fromOffset(if flash then 26 else 22, if flash then 26 else 22)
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

	-- A big flock scatter (WildPigeons.onScattered): free pigeons hover there for a few seconds.
	for _, part in CollectionService:GetTagged("FlockHeistScatter") do
		place(part, part.Position, I.Bird, C.Yellow, 18, 4)
	end

	-- Match event actors (hawk, Bread Lady, exterminator): their MapIcon while they are out.
	for _, part in CollectionService:GetTagged("FlockHeistMapEvent") do
		local name = part:GetAttribute("MapIcon")
		place(part, part.Position, name and (I[name] or UIStyle.FoodIcons[name]), C.Red, 20, 5)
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
