--!nonstrict
-- MatchClient (match experiment): the match HUD, built with UIStyle.
--
--   Centre        at match end: the results screen: the top three birds on a podium, your rewards (XP, Feathers,
--                 a level-up, an award), and a Continue button that opens the menu (MenuClient).
--   Top centre    the compass (UI Polish Spec v2; it replaced the minimap), on HudClient's top bar strip: a line with
--                 ticks and N, E, S, W turning with the camera; markers for your nest (with distance; red flash while
--                 raided), rares, the leader, the world event, a trophy you track (with distance), a flock scatter, and the two
--                 markers FlightClient asks for: the first-match food hint and the Explorer Treasure nose.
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

local C = UIStyle.Colors
local S = UIStyle.Size
local T = UIStyle.TextSize
local I = UIStyle.Icons

-- Roblox's player list sits top right on PC, over the timer and standings; the standings replace it.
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

local nextButton = UIStyle.button({ Name = "NextMatch", Color = "Yellow", Text = "Continue", TextSize = T.Heading, Size = UDim2.fromOffset(MENU.NextButtonWidth, MENU.NextButtonHeight), Position = UDim2.fromScale(0.5, 1), AnchorPoint = Vector2.new(0.5, 1), Parent = results })
nextButton.Button.Activated:Connect(function()
	results.Visible = false
	remotes:WaitForChild("Menu"):FireServer("Open") -- the menu, until the next match (the server sets InMenu)
end)
-- The server opens the menu by itself after Config.Progress.ResultsSeconds.
player:GetAttributeChangedSignal("InMenu"):Connect(function()
	if player:GetAttribute("InMenu") then
		results.Visible = false
	end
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

-- A bird for the podium (a player's or a bot's, UIStyle.bird): a copy of its body, posed upright, facing the camera.
local function birdView(userId: number, parent: Instance, size: Vector2): GuiObject
	local bird = UIStyle.bird(userId)
	local character = bird and bird.Character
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
			local name = UIStyle.label({ Name = "Name", Text = if you then "You" else UIStyle.birdName(entry.Name, entry.Bot), TextSize = T.Body, Size = UDim2.new(1, -8, 0, 18), Position = UDim2.fromOffset(4, 2), Parent = plate })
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
		line("Rewards", string.format("%s of %d", ordinal(rank), #list), nil, true)
		line("XP", string.format("+%d", mine.Xp), I.Star)
		if mine.FirstToday then
			line(string.format("First match today: XP x%g", Config.Progress.FirstMatchXp), nil, I.Star)
		end
		line("Feathers", string.format("+%d", mine.Feathers or 0), I.Bird)
		if mine.LevelUp then
			line(string.format("Level up! Bird Level %d", mine.LevelUp), nil, I.MedalGold)
		end
		if mine.Award then
			line(mine.Award, nil, AWARD_ICONS[mine.Award] or I.Star)
		end
		if mine.Saved == false then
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
			hud.Enabled = not results.Visible and not player:GetAttribute("InMenu")
		end
	end
	GuiService.TouchControlsEnabled = not results.Visible and not player:GetAttribute("InMenu")
end)

remotes:WaitForChild("MatchResults").OnClientEvent:Connect(showResults)

-- The Next match button counts down to the next match; the screen closes when it starts.
RunService.RenderStepped:Connect(function()
	if results.Visible then
		local left = (sharedFolder:GetAttribute("NextMatchAt") or Workspace:GetServerTimeNow()) - Workspace:GetServerTimeNow()
		nextButton:setText("Continue  " .. clockText(left))
	end
end)
sharedFolder:GetAttributeChangedSignal("MatchState"):Connect(function()
	if sharedFolder:GetAttribute("MatchState") == "Running" then
		results.Visible = false
	end
end)

-- Compass ------------------------------------------------------------------
-- UI Polish Spec v2, section 4: it replaces the minimap. Top centre, screen-centred on the top bar strip (HudClient's
-- FlockHeistTopbar, so it shares the HUD scale and hides with the top bar), between the score pill and the timer
-- column. A thin line with ticks and N, E, S, W turning with the camera (UIStyle.Layout.CompassDegrees end to end).
-- Markers float on the line; markers out of range are pinned to its ends. HudClient puts the toast under it.

local H = Config.Hud
local L = UIStyle.Layout
local topbar = player.PlayerGui:WaitForChild("FlockHeistTopbar")
local strip = topbar:WaitForChild("Strip")
local topScale = topbar:WaitForChild("UIScale") :: UIScale
local hud = player.PlayerGui:WaitForChild("FlockHeistHud") -- the toast is centred on it; so is the compass

local compass = Instance.new("Frame")
compass.Name = "Compass"
compass.BackgroundTransparency = 1
compass.AnchorPoint = Vector2.new(0.5, 0)
compass.Size = UDim2.fromOffset(L.CompassWidth, L.CompassHeight)
compass.Interactable = false
compass.Parent = strip

-- A white bar with a thin charcoal outline: the line and its ticks.
local function bar(name: string, size: UDim2): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = size
	f.BackgroundColor3 = C.White
	f.BorderSizePixel = 0
	f.Interactable = false
	local s = Instance.new("UIStroke")
	s.Color = C.Charcoal
	s.Thickness = 1
	s.Transparency = L.CompassOutlineTransparency
	s.Parent = f
	f.Parent = compass
	return f
end
bar("Line", UDim2.new(1, 0, 0, L.CompassStroke)).Position = UDim2.new(0.5, 0, 0, L.CompassLine)

-- Ticks every CompassTickEvery degrees (bearing: 0 = north = -Z, 90 = east = +X); the four letters take the ticks'
-- place at 0, 90, 180 and 270.
local LETTERS = { [0] = "N", [90] = "E", [180] = "S", [270] = "W" }
local ticks: { { Angle: number, Frame: GuiObject } } = {}
for angle = 0, 359, L.CompassTickEvery do
	local mark
	if LETTERS[angle] then
		mark = UIStyle.chipText({ Name = LETTERS[angle], Text = LETTERS[angle], TextSize = L.CompassLetterText, Size = UDim2.fromOffset(L.CompassLetterBox, L.CompassLetterBox), AnchorPoint = Vector2.new(0.5, 0.5), Parent = compass })
		mark.ZIndex = 2
	else
		mark = bar("Tick" .. angle, UDim2.fromOffset(L.CompassStroke, if angle % 45 == 0 then L.CompassTickLong else L.CompassTick))
	end
	table.insert(ticks, { Angle = angle, Frame = mark })
end

local function bearing(v: Vector3): number
	return math.deg(math.atan2(v.X, -v.Z))
end

local function wrap(degrees: number): number
	return (degrees + 180) % 360 - 180
end

local markers: { [any]: { Frame: Frame, Icon: ImageLabel, Distance: TextLabel, Side: number? } } = {}

-- A marker: its icon on a (normally clear) disc that turns red for the raid flash, and a distance under it.
local function makeMarker(key: any, image: string?, z: number)
	local m = markers[key]
	if m then
		return m
	end
	local holder = Instance.new("Frame")
	holder.Name = "Marker"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Size = UDim2.fromOffset(L.CompassMarker, L.CompassMarker)
	holder.BackgroundColor3 = C.Red
	holder.BackgroundTransparency = 1
	holder.ZIndex = z
	holder.Interactable = false
	holder.Parent = compass
	corner(holder, UDim.new(1, 0))
	local icon = UIStyle.icon({ Image = image, Size = UDim2.fromScale(1, 1), Parent = holder })
	icon.ZIndex = z
	local distance = UIStyle.chipText({ Name = "Distance", TextSize = L.CompassDistanceText, Size = UDim2.fromOffset(L.CompassDistanceWidth, L.CompassDistanceText), Position = UDim2.new(0.5, 0, 1, L.CompassDistanceGap), AnchorPoint = Vector2.new(0.5, 0), Parent = holder, Visible = false })
	distance.ZIndex = z
	m = { Frame = holder, Icon = icon, Distance = distance }
	markers[key] = m
	return m
end

local raidUntil = 0
remotes:WaitForChild("RaidAlert").OnClientEvent:Connect(function()
	raidUntil = os.clock() + Config.Raid.AlertSeconds
end)

-- Width: at most CompassWidth, H.Gap clear of the score pill and the timer column. Centred on the screen when that
-- fits; on a narrow phone it slides toward the wider side instead of overlapping the score pill.
local function layoutCompass(): number
	local scale = math.max(topScale.Scale, 0.01)
	local centre = hud.AbsolutePosition.X + hud.AbsoluteSize.X / 2
	local width = L.CompassWidth
	local left = strip:FindFirstChild("TopLeft")
	local score = left and left:FindFirstChild("ScorePill", true)
	local right = strip:FindFirstChild("TopRight")
	if score and right then
		local from = score.AbsolutePosition.X + score.AbsoluteSize.X + H.Gap * scale
		local to = right.AbsolutePosition.X - H.Gap * scale
		width = math.clamp((to - from) / scale, L.CompassMinWidth, L.CompassWidth)
		local half = width * scale / 2
		centre = if from + half <= to - half then math.clamp(centre, from + half, to - half) else (from + to) / 2
	end
	compass.Size = UDim2.fromOffset(math.floor(width), L.CompassHeight)
	compass.Position = UDim2.new(0, (centre - strip.AbsolutePosition.X) / scale, 0.5, -L.CompassLine) -- the line level with the top pills' centres
	return width
end

local function updateCompass()
	local width = layoutCompass()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local half = width / 2
	local span = L.CompassDegrees / 2
	-- Looking nearly straight down (or up) the flat look vector is tiny and wobbles: the camera's up vector (down) or
	-- its reverse (up) points the way the screen's top faces instead.
	local look = camera.CFrame.LookVector
	if Vector3.new(look.X, 0, look.Z).Magnitude < L.CompassFlatMin then
		look = if look.Y < 0 then camera.CFrame.UpVector else -camera.CFrame.UpVector
	end
	local heading = bearing(look)
	for _, tick in ticks do
		local delta = wrap(tick.Angle - heading)
		tick.Frame.Visible = math.abs(delta) <= span
		tick.Frame.Position = UDim2.new(0.5, delta / span * half, 0, L.CompassLine)
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local seen = {}
	local function place(key: any, position: Vector3, image: string?, z: number, showDistance: boolean?)
		local m = makeMarker(key, image, z)
		local from = if root then root.Position else camera.CFrame.Position
		local offset = position - from
		local edge = half - L.CompassMarker / 2
		local delta = wrap(bearing(offset) - heading)
		-- Straight behind you the sign of delta flips with every small turn: keep the side it was pinned to.
		if m.Side and math.abs(delta) > 180 - L.CompassBehindHold then
			delta = m.Side * math.abs(delta)
		end
		if delta ~= 0 then
			m.Side = math.sign(delta)
		end
		local x = math.clamp(delta / span * half, -edge, edge) -- pinned to the ends
		m.Frame.Position = UDim2.new(0.5, x, 0, L.CompassLine)
		m.Distance.Visible = showDistance == true
		if showDistance then
			local metres = Vector3.new(offset.X, 0, offset.Z).Magnitude * L.MetresPerStud
			m.Distance.Text = string.format("%d m", math.round(metres / L.MetresStep) * L.MetresStep)
		end
		seen[key] = true
		return m
	end

	-- Your nest: the house with its distance; it flashes on a red disc while you are raided.
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		if nest:GetAttribute("OwnerId") == player.UserId then
			local m = place(nest, nest.Position, I.House, 3, true)
			local flash = os.clock() < raidUntil and math.sin(os.clock() * math.pi / H.RaidPulseSeconds) > 0
			local size = if flash then L.CompassRaidMarker else L.CompassMarker
			m.Frame.BackgroundTransparency = if flash then 0 else 1
			m.Frame.Size = UDim2.fromOffset(size, size)
		end
	end

	-- Loose rares (hidden ones are already taken).
	for _, part in CollectionService:GetTagged("FlockHeistRare") do
		if part.Transparency < 1 then
			place(part, part.Position, I.Star, 4)
		end
	end

	-- A big flock scatter (WildPigeons.onScattered): free pigeons hover there for a few seconds.
	for _, part in CollectionService:GetTagged("FlockHeistScatter") do
		place(part, part.Position, I.Bird, 4)
	end

	-- The active world event's actor (hawk, Bread Lady, exterminator): its MapIcon while it is out.
	for _, part in CollectionService:GetTagged("FlockHeistMapEvent") do
		local name = part:GetAttribute("MapIcon")
		place(part, part.Position, name and (I[name] or UIStyle.FoodIcons[name]), 5)
	end

	-- A stolen trophy you chose to track (its local TrackUntil attribute, after the "stolen" toast), with its distance.
	local now = os.clock()
	for _, part in CollectionService:GetTagged("FlockHeistTrophy") do
		if (part:GetAttribute("TrackUntil") or 0) > now then
			place(part, part.Position, I.Target, 6, true)
		end
	end

	-- The leader (not when it is you).
	local leaderId = sharedFolder:GetAttribute("MatchLeader")
	local leader = leaderId ~= player.UserId and UIStyle.bird(leaderId) -- a player or a bot
	local leaderRoot = leader and leader.Character and leader.Character:FindFirstChild("HumanoidRootPart")
	if leaderRoot then
		place(leader.Instance, leaderRoot.Position, I.Crown, 4)
	end

	-- FlightClient's local attributes on you: the nearest food in your first match (yellow pin) and the Explorer
	-- Treasure nose item (star). They replaced FlightClient's edge arrows.
	local hint = player:GetAttribute("HintTarget")
	if typeof(hint) == "Vector3" then
		place("HintTarget", hint, I.Pin, 6).Icon.ImageColor3 = C.Yellow
	end
	local nose = player:GetAttribute("NoseTarget")
	if typeof(nose) == "Vector3" then
		place("NoseTarget", nose, I.Star, 5)
	end

	for key, m in markers do
		if not seen[key] then
			m.Frame:Destroy()
			markers[key] = nil
		end
	end
end

RunService.RenderStepped:Connect(updateCompass)
