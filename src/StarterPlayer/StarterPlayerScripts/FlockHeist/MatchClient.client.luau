--!nonstrict
-- MatchClient (match experiment): the match HUD, built with UIStyle.
--
--   Results       at match end (UI Kit v1): the top three birds on a 3D podium on the plaza with name plates, the place
--                 ribbon, your rewards (XP, Feathers, an award, your Bird Level or a level-up, chick mode's grown-up bird)
--                 and CONTINUE, which opens the menu (MenuClient). ALBUM opens the bird album over everything.
--   Album         chick mode's bird collection (AlbumService on the server): a grid of kind x rarity slots from the
--                 Progress remote's Birds; tap a found slot for its best bird's story.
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
local PigeonModel = require(sharedFolder:WaitForChild("PigeonModel"))
local remotes = sharedFolder:WaitForChild("Remotes")

local C = UIStyle.Colors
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

local function commas(n: number): string
	local s = tostring(math.floor(n))
	return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

-- Results ------------------------------------------------------------------
-- UI Kit v1 section 7 "Results". Left: the real birds (copies of their bodies) standing on a real podium on the plaza,
-- 2nd, 1st, 3rd, only as many places as players, first place wearing the crown; under each block a name plate (medal,
-- name, crumb and score; yours yellow). Right: the title ribbon ("2ND PLACE!"), your rewards on the navy panel (a
-- level-up row at its foot when you gained one) and CONTINUE with the next-match countdown. Numbers: UIStyle.Results.

local R = UIStyle.Results
local K = UIStyle.Kit
local KC = K.Colors
-- Left to right, by how many players there are: only as many places as players.
local PODIUM_SLOTS = { { 1 }, { 2, 1 }, { 2, 1, 3 } }
local MEDALS = { K.Images.MedalGold, K.Images.MedalSilver, K.Images.MedalBronze }
local AWARD_ICONS = { ["Top Pecker"] = I.MedalGold, ["Biggest Heist"] = I.Trophy, ["Master Thief"] = I.Star, ["Biggest Flock"] = I.Flock }
local ORDINALS = { "1st", "2nd", "3rd" }

-- Album -------------------------------------------------------------------------
local A = UIStyle.Album
local savedBirds = {} -- the album, from the Progress remote
remotes:WaitForChild("Progress").OnClientEvent:Connect(function(data)
	savedBirds = data.Birds or savedBirds
end)

local albumGui = Instance.new("ScreenGui")
albumGui.Name = "FlockHeistAlbum"
albumGui.ResetOnSpawn = false
albumGui.DisplayOrder = A.DisplayOrder
albumGui.Enabled = false
albumGui.Parent = player:WaitForChild("PlayerGui")
UIStyle.attachScale(albumGui)
local dim = Instance.new("TextButton") -- takes the taps behind the panel
dim.Text = ""
dim.AutoButtonColor = false
dim.BackgroundColor3 = Color3.new(0, 0, 0)
dim.BackgroundTransparency = A.Dim
dim.Size = UDim2.fromScale(1, 1)
dim.Parent = albumGui
local albumPanel = UIStyle.slice({ Name = "Album", Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(A.Width, A.Height), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = albumGui })
UIStyle.kitText({ Name = "Title", Text = "ALBUM", TextSize = K.Text.Title, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0.5, 0, 0, A.TitleHeight), Position = UDim2.fromOffset(A.Pad, A.Pad), Parent = albumPanel })
local albumCount = UIStyle.kitText({ Name = "Progress", TextSize = K.Text.Panel, Color = KC.Secondary, XAlign = Enum.TextXAlignment.Right, Size = UDim2.new(0.4, 0, 0, A.TitleHeight), Position = UDim2.new(1, -A.Pad - A.Close - A.Pad, 0, A.Pad), AnchorPoint = Vector2.new(1, 0), Parent = albumPanel })
local albumClose = Instance.new("ImageButton")
albumClose.Name = "Close"
albumClose.Image = I.Close
albumClose.BackgroundTransparency = 1
albumClose.Size = UDim2.fromOffset(A.Close, A.Close)
albumClose.Position = UDim2.new(1, -A.Pad, 0, A.Pad)
albumClose.AnchorPoint = Vector2.new(1, 0)
albumClose.Parent = albumPanel
albumClose.Activated:Connect(function()
	albumGui.Enabled = false
end)
local grid = Instance.new("ScrollingFrame")
grid.Name = "Grid"
grid.BackgroundTransparency = 1
grid.BorderSizePixel = 0
grid.ScrollBarThickness = 6
grid.AutomaticCanvasSize = Enum.AutomaticSize.Y
grid.CanvasSize = UDim2.new()
grid.Position = UDim2.fromOffset(A.Pad, A.Pad + A.TitleHeight + A.Pad)
grid.Size = UDim2.new(1, -2 * A.Pad, 1, -(3 * A.Pad + A.TitleHeight + A.StoryHeight + A.Pad))
grid.Parent = albumPanel
local layout = Instance.new("UIGridLayout")
layout.CellSize = UDim2.fromOffset(A.Cell.X, A.Cell.Y)
layout.CellPadding = UDim2.fromOffset(A.CellGap, A.CellGap)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = grid
local story = UIStyle.kitText({ Name = "Story", Text = "", TextSize = K.Text.Small, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -2 * A.Pad, 0, A.StoryHeight), Position = UDim2.new(0, A.Pad, 1, -A.Pad), AnchorPoint = Vector2.new(0, 1), Parent = albumPanel })
story.TextWrapped = true
story.TextYAlignment = Enum.TextYAlignment.Top

local function foodName(id: string): string
	for _, loot in Config.Loot do
		if loot.Id == id then
			return loot.Name
		end
	end
	return id
end

local function birdIcon(color: Color3, size: number, parent: Instance, position: UDim2, anchor: Vector2): ImageLabel
	local icon = UIStyle.icon({ Name = "Bird", Image = I.Bird, Size = UDim2.fromOffset(size, size), Position = position, AnchorPoint = anchor, Parent = parent })
	icon.ImageColor3 = color
	return icon
end

local function storyText(food: string, rarity: string, slot): string
	local best = slot.Best
	local s = best.Story
	local foods = {}
	for _, id in s.Top do
		table.insert(foods, foodName(id))
	end
	local lines = {
		string.format("%s, %s%s. Score %d, %s place, %s.", Config.birdName(food, rarity), best.Size, if best.Champion then ", Champion" else "", s.Score, ORDINALS[s.Rank] or (s.Rank .. "th"), os.date("%d %b %Y", s.Date)),
		"Ate most: " .. table.concat(foods, ", ") .. (if s.Victim then ". Raided most from " .. s.Victim .. "." else "."),
		string.format("Hatched %d time%s, first on %s.", slot.Count, if slot.Count == 1 then "" else "s", os.date("%d %b %Y", slot.First)),
	}
	return table.concat(lines, "\n")
end

local function openAlbum()
	for _, child in grid:GetChildren() do
		if child ~= layout then
			child:Destroy()
		end
	end
	story.Text = "Tap a bird to see its story."
	local found, total = 0, 0
	for kindIndex, kind in Config.Collection.Kinds do
		for tierIndex, tier in Config.Rarity.Tiers do
			total += 1
			local slot = savedBirds[kind.Food .. "_" .. tier.Id]
			local cell = UIStyle.slice({ Name = kind.Food .. "_" .. tier.Id, Piece = "Navy", Button = slot ~= nil, SliceScale = K.SliceScale.Button, Parent = grid })
			cell.LayoutOrder = kindIndex * 10 + tierIndex
			if slot then
				found += 1
				birdIcon(kind.Color, A.CellBird, cell, UDim2.new(0.5, 0, 0, A.CellInset), Vector2.new(0.5, 0))
				local name = UIStyle.kitText({ Text = Config.birdName(kind.Food, tier.Id), TextSize = K.Text.Small, Size = UDim2.new(1, -A.CellNameSide, 0, A.CellNameHeight), Position = UDim2.new(0.5, 0, 1, -A.CellInset), AnchorPoint = Vector2.new(0.5, 1), Parent = cell })
				name.TextWrapped = true
				name.TextScaled = true
				UIStyle.kitText({ Text = "x" .. slot.Count, TextSize = K.Text.Small, Color = C.Yellow, XAlign = Enum.TextXAlignment.Right, Size = UDim2.fromOffset(A.CountSize.X, A.CountSize.Y), Position = UDim2.new(1, -A.CountInset.X, 0, A.CountInset.Y), AnchorPoint = Vector2.new(1, 0), Parent = cell })
				cell.Activated:Connect(function()
					story.Text = storyText(kind.Food, tier.Id, slot)
				end)
			else
				cell.ImageColor3 = A.LockedTint
				cell.ImageTransparency = A.LockedFade
				UIStyle.kitText({ Text = "?", TextSize = K.Text.Title, Size = UDim2.fromScale(1, 1), Parent = cell })
			end
		end
	end
	albumCount.Text = string.format("%d / %d", found, total)
	albumGui.Enabled = true
	sharedFolder:WaitForChild("Remotes"):WaitForChild("Analytics"):FireServer("Album") -- analytics: first_album_open (the server keeps it once)
end

-- The menu's Album button opens the same panel (MenuClient fires this).
local openEvent = Instance.new("BindableEvent")
openEvent.Name = "Open"
openEvent.Event:Connect(openAlbum)
openEvent.Parent = albumGui

local function ordinal(n: number): string
	return ORDINALS[n] or (tostring(n) .. "th")
end

local function clockText(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- The whole screen (inside the device safe area, so the right column clears the notch); no outer panel.
gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
local results = Instance.new("Frame")
results.Name = "Results"
results.BackgroundTransparency = 1
results.Size = UDim2.fromScale(1, 1)
results.Visible = false
results.ZIndex = 20
results.Parent = gui

local ribbon = UIStyle.icon({ Name = "Ribbon", Image = K.Images.Ribbon, Size = UDim2.fromOffset(R.RibbonSize.X, R.RibbonSize.Y), Parent = results })
local ribbonText = UIStyle.kitText({ Name = "Title", TextSize = K.Text.Title, Size = UDim2.new(0.7, 0, 0.6, 0), Position = UDim2.new(0.5, 0, 0.5, -R.RibbonTextLift), AnchorPoint = Vector2.new(0.5, 0.5), Parent = ribbon })

local rewards = UIStyle.slice({ Name = "Rewards", Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.fromOffset(R.ColumnWidth, 100), Parent = results })
-- The rewards' lines scroll inside the panel when a short screen cannot show them all (the bird reveal comes first).
local rewardList = Instance.new("ScrollingFrame")
rewardList.Name = "List"
rewardList.BackgroundTransparency = 1
rewardList.BorderSizePixel = 0
rewardList.Size = UDim2.fromScale(1, 1)
rewardList.ScrollingDirection = Enum.ScrollingDirection.Y
rewardList.ScrollBarThickness = R.ScrollBar
rewardList.ScrollBarImageColor3 = KC.Outline
rewardList.Parent = rewards

local nextButton = UIStyle.slice({ Name = "NextMatch", Piece = "Yellow", Button = true, SliceScale = K.SliceScale.Big, Size = UDim2.fromOffset(R.ColumnWidth, R.ButtonHeight), Parent = results })
UIStyle.kitText({ Name = "Label", Text = "CONTINUE", Dark = true, TextSize = K.Text.Title, Size = UDim2.new(1, 0, 0, K.Text.Title + 4), Position = UDim2.new(0.5, 0, 0.5, -R.ButtonLabelLift), AnchorPoint = Vector2.new(0.5, 1), Parent = nextButton })
local countdown = UIStyle.kitText({ Name = "Countdown", Dark = true, TextSize = K.Text.Small, Size = UDim2.new(1, 0, 0, K.Text.Small + 4), Position = UDim2.new(0.5, 0, 0.5, R.CountdownDrop), AnchorPoint = Vector2.new(0.5, 0), Parent = nextButton })
nextButton.Activated:Connect(function()
	results.Visible = false
	remotes:WaitForChild("Menu"):FireServer("Open") -- the menu, until the next match (the server sets InMenu)
end)
-- Settings: the hub's square navy button, left of the ribbon (placed by layoutColumn).
local settingsButton = UIStyle.slice({ Name = "Settings", Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(UIStyle.Lobby.SettingsSize.X, UIStyle.Lobby.SettingsSize.Y), Parent = results })
UIStyle.icon({ Image = K.Images.Settings, Size = UDim2.fromOffset(UIStyle.Lobby.SettingsIcon, UIStyle.Lobby.SettingsIcon), Position = UDim2.new(0.5, 0, 0.5, -UIStyle.Lobby.LipShift), AnchorPoint = Vector2.new(0.5, 0.5), Parent = settingsButton })
settingsButton.Visible = Config.Settings.Enabled
settingsButton.Activated:Connect(UIStyle.openSettings)
-- ALBUM: on the top row left of Settings, so a short screen never hides it (shown by showResults).
local albumButton = UIStyle.slice({ Name = "AlbumButton", Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(R.AlbumButtonWidth, UIStyle.Lobby.SettingsSize.Y), Parent = results })
UIStyle.kitText({ Text = "ALBUM", TextSize = K.Text.Button, Size = UDim2.new(1, 0, 1, -UIStyle.Lobby.LipShift), Parent = albumButton })
albumButton.Visible = false
albumButton.Activated:Connect(openAlbum)
-- The server opens the menu by itself after Config.Progress.ResultsSeconds.
player:GetAttributeChangedSignal("InMenu"):Connect(function()
	if player:GetAttribute("InMenu") then
		results.Visible = false
	end
end)

-- The screen in gui points (the gui's UIScale), and the scale itself.
local function screenPoints(): (Vector2, number)
	local scale = UIStyle.scaleFor(Workspace.CurrentCamera.ViewportSize)
	return gui.AbsoluteSize / scale, scale
end

-- The right column: ribbon on top, CONTINUE at the bottom, the rewards between (as tall as their lines; CONTINUE
-- gives up height first on a short screen). Returns the column's left edge, in points.
local function layoutColumn(contentHeight: number): number
	local size = screenPoints()
	local left = size.X - R.Margin - R.ColumnWidth
	ribbon.Position = UDim2.fromOffset(left + (R.ColumnWidth - R.RibbonSize.X) / 2, R.RibbonTop)
	settingsButton.Position = UDim2.fromOffset(left - R.Gap - UIStyle.Lobby.SettingsSize.X, R.RibbonTop)
	local albumRight = if settingsButton.Visible then settingsButton.Position.X.Offset else left
	albumButton.Position = UDim2.fromOffset(albumRight - R.Gap - R.AlbumButtonWidth, R.RibbonTop)
	rewardList.CanvasSize = UDim2.fromOffset(0, contentHeight)
	local panelTop = R.RibbonTop + R.RibbonSize.Y - R.RibbonOverlap
	local room = size.Y - R.ButtonBottom - R.Gap - panelTop
	local buttonHeight = math.clamp(room + R.ButtonHeight - contentHeight, R.ButtonMinHeight, R.ButtonHeight)
	nextButton.Size = UDim2.fromOffset(R.ColumnWidth, buttonHeight)
	nextButton.Position = UDim2.fromOffset(left, size.Y - R.ButtonBottom - buttonHeight)
	rewards.Position = UDim2.fromOffset(left, panelTop)
	rewards.Size = UDim2.fromOffset(R.ColumnWidth, math.min(contentHeight, size.Y - R.ButtonBottom - buttonHeight - R.Gap - panelTop))
	return left
end

-- A bird for the podium (a player's or a bot's, UIStyle.bird): an anchored copy of its body, wings folded (or `pose`,
-- a PigeonModel pose table), facing +Z. Nil when they left.
local function posedCopy(userId: number, pose): Model?
	local bird = UIStyle.bird(userId)
	local character = bird and bird.Character
	if not character then
		return nil
	end
	local wasArchivable = character.Archivable
	character.Archivable = true -- a local change, only to copy it
	local copy = character:Clone()
	character.Archivable = wasArchivable
	if not copy then
		return nil
	end
	for _, item in copy:GetDescendants() do
		if item:IsA("BaseScript") or item:IsA("Sound") or item:IsA("LayerCollector") or item:IsA("Constraint") or item:IsA("ParticleEmitter") or item:IsA("Highlight") then
			item:Destroy()
		elseif item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide, item.CanQuery, item.CanTouch = false, false, false
		end
	end
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
	copy:PivotTo(CFrame.Angles(0, math.pi, 0)) -- upright, facing +Z
	-- The pose goes into the motors' Transforms (a fresh copy has none), then the joints are walked out from the root
	-- and each part put at C0 * Transform * C1, so the bird never stands in the flap or glide it was caught in. Weld
	-- constraints keep the offset they hold now (accessories).
	local joints = PigeonModel.joints(copy)
	if joints.Hop and joints.Neck and joints.WingL and joints.WingR and joints.Tail and joints.LegL and joints.LegR then
		PigeonModel.pose(joints, pose or PigeonModel.folded(), 1)
	end
	local links: { [BasePart]: { { Part: BasePart, Offset: CFrame } } } = {}
	local function link(a: BasePart, b: BasePart, offset: CFrame)
		links[a] = links[a] or {}
		table.insert(links[a], { Part = b, Offset = offset })
		links[b] = links[b] or {}
		table.insert(links[b], { Part = a, Offset = offset:Inverse() })
	end
	for _, joint in copy:GetDescendants() do
		if joint:IsA("JointInstance") and joint.Part0 and joint.Part1 then
			link(joint.Part0, joint.Part1, joint.C0 * (if joint:IsA("Motor6D") then joint.Transform else CFrame.identity) * joint.C1:Inverse())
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
	return copy
end

-- The 3D podium on the plaza, built on this client only, and the camera on it --------------------------------

local scene: Folder? = nil
local sceneCamera: CFrame? = nil -- held every frame while the scene shows (Roblox's camera can overwrite one frame)
local blockFronts: { [number]: Vector3 } = {} -- by column: the bottom of each block's front face, for its plate

local function buildPodium(slots: { number }, list): Folder
	local folder = Instance.new("Folder")
	folder.Name = "FlockHeistResultsScene"
	local facing = R.Facing.Unit -- from the podium toward the camera
	local right = (-facing):Cross(Vector3.yAxis) -- screen right, seen from the camera
	local hit = Workspace:Raycast(R.PodiumAt + Vector3.new(0, 50, 0), Vector3.new(0, -100, 0))
	local ground = if hit then hit.Position.Y else R.PodiumAt.Y
	local centre = Vector3.new(R.PodiumAt.X, ground, R.PodiumAt.Z)
	local yaw = math.atan2(facing.X, facing.Z)
	table.clear(blockFronts)
	for column, place in slots do
		local offset = (column - (#slots + 1) / 2) * (R.BlockWidth + R.BlockGap)
		local height = R.BlockHeights[place]
		local foot = centre + right * offset
		local block = Instance.new("Part")
		block.Name = "Place" .. place
		block.Size = Vector3.new(R.BlockWidth, height, R.BlockDepth)
		block.CFrame = CFrame.lookAt(foot + Vector3.new(0, height / 2, 0), foot + Vector3.new(0, height / 2, 0) + facing)
		block.Color = R.BlockColors[place]
		block.Material = Enum.Material.SmoothPlastic
		block.Anchored, block.CanCollide, block.CanQuery, block.CanTouch = true, false, false, false
		block.Parent = folder
		blockFronts[column] = foot + facing * (R.BlockDepth / 2)
		-- The place number on the front face, a shade darker than the block.
		local face = Instance.new("SurfaceGui")
		face.Face = Enum.NormalId.Front
		face.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		face.PixelsPerStud = R.NumberPixelsPerStud
		face.LightInfluence = 1
		face.Parent = block
		local number = UIStyle.label({ Name = "Number", Text = tostring(place), TextSize = 1, Color = R.BlockColors[place]:Lerp(Color3.new(0, 0, 0), R.NumberShade), Size = UDim2.fromScale(1, 0.8), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = face })
		number.TextScaled = true
		local entry = list[place]
		local bird = entry and posedCopy(entry.UserId, if place == 1 then R.WinnerPose else nil)
		if bird then
			local frame, extent = bird:GetBoundingBox()
			local base = CFrame.new(frame.Position - Vector3.new(0, extent.Y / 2, 0)) -- the feet, at the origin pose
			local top = foot + Vector3.new(0, height, 0)
			local turn = if place == 1 then 0 else (if column == 1 then R.BirdTurn else -R.BirdTurn)
			bird:PivotTo(CFrame.new(top) * CFrame.Angles(0, yaw + math.rad(turn), 0) * base:Inverse() * bird:GetPivot())
			bird.Parent = folder
			if place == 1 then
				-- The crown, just above the head.
				local spot = Instance.new("Part")
				spot.Name = "Crown"
				spot.Transparency = 1
				spot.Size = Vector3.one * 0.2
				spot.Position = top + Vector3.new(0, extent.Y + R.CrownLift, 0)
				spot.Anchored, spot.CanCollide, spot.CanQuery, spot.CanTouch = true, false, false, false
				spot.Parent = folder
				local board = Instance.new("BillboardGui")
				board.Size = UDim2.fromScale(R.CrownSize, R.CrownSize)
				board.LightInfluence = 0
				board.Parent = spot
				UIStyle.icon({ Image = I.Crown, Size = UDim2.fromScale(1, 1), Parent = board })
			end
		end
	end
	folder.Parent = Workspace
	return folder
end

-- The camera, level, square on the podium: the blocks' feet just above the plates, the crown under the top margin,
-- and the podium centred in the space left of the right column (UI Kit: "left 70% of the screen").
local function frameCamera(columnLeft: number)
	local camera = Workspace.CurrentCamera
	local size, scale = screenPoints()
	local view = camera.ViewportSize
	local origin = gui.AbsolutePosition + GuiService:GetGuiInset() -- GUI coordinates start under Roblox's top bar; the viewport's at the top
	local t = math.tan(math.rad(camera.FieldOfView / 2))
	local th = t * view.X / view.Y
	local plateTop = size.Y - R.PlateBottom - R.PlateSize.Y
	local bottom = (origin.Y + (plateTop - R.PlateGap) * scale) / view.Y -- screen fractions
	local top = (origin.Y + R.TopMargin * scale) / view.Y
	local regionLeft, regionRight = origin.X + R.Margin * scale, origin.X + (columnLeft - R.Gap) * scale
	local centreX = (regionLeft + regionRight) / 2 / view.X
	local widthShare = (regionRight - regionLeft) / view.X * R.PodiumFill
	local podiumWidth = 3 * R.BlockWidth + 2 * R.BlockGap -- framed for three blocks, so one or two look the same size
	local distance = math.max(R.PodiumTop / (2 * t * (bottom - top)), podiumWidth / (2 * th * widthShare))
	local lift = (bottom - 0.5) * 2 * t * distance -- the camera's height over the blocks' feet
	local shift = (centreX - 0.5) * 2 * th * distance -- the podium's offset right of the screen centre
	local facing = R.Facing.Unit
	local right = (-facing):Cross(Vector3.yAxis)
	local hit = Workspace:Raycast(R.PodiumAt + Vector3.new(0, 50, 0), Vector3.new(0, -100, 0))
	local ground = if hit then hit.Position.Y else R.PodiumAt.Y
	local front = Vector3.new(R.PodiumAt.X, ground, R.PodiumAt.Z) + facing * (R.BlockDepth / 2)
	local at = front + facing * distance - right * shift + Vector3.new(0, lift, 0)
	sceneCamera = CFrame.lookAt(at, at - facing)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = sceneCamera
end

local function clearScene()
	sceneCamera = nil
	if scene then
		scene:Destroy()
		scene = nil
		if not player:GetAttribute("InMenu") then -- the menu takes the camera itself
			Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
		end
	end
end

-- A name plate (navy, yours yellow): medal or place, name, crumb and score. `x`, `y`: the top centre, in points.
local function plate(parent: Instance, place: number, entry, x: number, y: number)
	local you = entry.UserId == player.UserId
	local item = UIStyle.slice({ Name = "Plate" .. place, Piece = if you then "Yellow" else "Navy", SliceScale = K.SliceScale.Plate, Size = UDim2.fromOffset(R.PlateSize.X, R.PlateSize.Y), Position = UDim2.fromOffset(x, y), AnchorPoint = Vector2.new(0.5, 0), Parent = parent })
	local left = R.PlatePad
	if MEDALS[place] then
		UIStyle.icon({ Image = MEDALS[place], Size = UDim2.fromOffset(R.Medal, R.Medal), Position = UDim2.new(0, R.PlatePad, 0.5, -R.LipShift), AnchorPoint = Vector2.new(0, 0.5), Parent = item })
		left += R.Medal + R.PlatePad / 2
	end
	local textWidth = R.PlateSize.X - left - R.PlatePad
	local name = UIStyle.kitText({ Name = "Name", Text = if you then "You" else entry.Name, Dark = you, TextSize = K.Text.Small, XAlign = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(textWidth, K.Text.Small + 2), Position = UDim2.fromOffset(left, R.PlateNameTop), Parent = item })
	name.TextTruncate = Enum.TextTruncate.AtEnd
	UIStyle.icon({ Image = K.Images.Crumb, Size = UDim2.fromOffset(R.PlateCrumb, R.PlateCrumb), Position = UDim2.fromOffset(left, R.PlateScoreTop), Parent = item })
	UIStyle.kitText({ Name = "Score", Text = commas(entry.Score), Dark = you, TextSize = K.Text.Panel, XAlign = Enum.TextXAlignment.Left, Size = UDim2.fromOffset(textWidth - R.PlateCrumb - 4, R.PlateCrumb), Position = UDim2.fromOffset(left + R.PlateCrumb + 4, R.PlateScoreTop), Parent = item })
	return item
end

local plates = Instance.new("Folder")
plates.Name = "Plates"
plates.Parent = results

local function showResults(list)
	if player:GetAttribute("InMenu") then
		return -- sat the whole match out in the menu, which owns the screen (else the results draw under it)
	end
	clearScene()
	plates:ClearAllChildren()
	for _, child in rewardList:GetChildren() do
		child:Destroy()
	end
	local mine, rank = nil, nil
	for index, entry in list do
		if entry.UserId == player.UserId then
			mine, rank = entry, index
		end
	end
	ribbonText.Text = if rank then string.upper(ordinal(rank)) .. " PLACE!" else "RESULTS"

	-- Your rewards: a small "REWARDS" header, one row per reward that exists in the build, and the level-up row.
	local y = R.PanelPad
	UIStyle.kitText({ Name = "Header", Text = "REWARDS", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -2 * R.PanelPad, 0, R.HeaderHeight), Position = UDim2.fromOffset(R.PanelPad, y), Parent = rewardList })
	y += R.HeaderHeight
	local bird = mine and mine.Bird
	if bird then
		-- Chick mode: the grown-up bird, first so a short screen shows it without scrolling. The placeholder bird in
		-- the kind's colour, a crown for a Champion, its name ("Golden Pizza Pigeon"), its size and NEW! for the first
		-- in its album slot.
		local kind = Config.birdKind(bird.Kind)
		local reveal = Instance.new("Frame")
		reveal.Name = "Bird"
		reveal.BackgroundTransparency = 1
		reveal.Size = UDim2.new(1, -2 * R.PanelPad, 0, R.RevealHeight)
		reveal.Position = UDim2.fromOffset(R.PanelPad, y + R.RuleGap)
		reveal.Parent = rewardList
		local icon = birdIcon(if kind then kind.Color else C.White, R.RevealBird, reveal, UDim2.fromScale(0, 0.5), Vector2.new(0, 0.5))
		if bird.Champion then
			UIStyle.icon({ Image = I.Crown, Size = UDim2.fromOffset(R.RevealCrown, R.RevealCrown), Position = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(0.75, 0.1), Parent = icon })
		end
		local left = R.RevealBird + R.RowIconGap
		local name = UIStyle.kitText({ Text = Config.birdName(bird.Kind, bird.Rarity), TextSize = K.Text.Panel, Color = C.Yellow, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -left, 0, R.RevealNameHeight), Position = UDim2.fromOffset(left, R.RevealNameTop), Parent = reveal })
		name.TextWrapped = true
		UIStyle.kitText({ Text = bird.Size .. (if bird.New then "  NEW!" else ""), TextSize = K.Text.Small, Color = if bird.New then C.Yellow else KC.Secondary, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -left, 0, R.RevealSizeHeight), Position = UDim2.fromOffset(left, R.RevealSizeTop), Parent = reveal })
		y += R.RevealHeight + 2 * R.RuleGap
	end
	local function row(icon: string?, label: string, value: string?, valueColor: Color3?, valueSize: number?, valueWidth: number?)
		local line = Instance.new("Frame")
		line.BackgroundTransparency = 1
		line.Size = UDim2.new(1, -2 * R.PanelPad, 0, R.RowHeight)
		line.Position = UDim2.fromOffset(R.PanelPad, y)
		line.Parent = rewardList
		local left = 0
		if icon then
			UIStyle.icon({ Image = icon, Size = UDim2.fromOffset(R.RowIcon, R.RowIcon), Position = UDim2.new(0, 0, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = line })
			left = R.RowIcon + R.RowIconGap
		end
		local text = UIStyle.kitText({ Text = label, TextSize = K.Text.Panel, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -left, 1, 0), Position = UDim2.fromOffset(left, 0), Parent = line })
		text.TextTruncate = Enum.TextTruncate.AtEnd
		if value then
			local width = valueWidth or R.ValueWidth
			local valueLabel = UIStyle.kitText({ Text = value, TextSize = valueSize or K.Text.Button, Color = valueColor, XAlign = Enum.TextXAlignment.Right, Size = UDim2.new(0, width, 1, 0), Position = UDim2.fromScale(1, 0), AnchorPoint = Vector2.new(1, 0), Parent = line })
			valueLabel.TextTruncate = Enum.TextTruncate.AtEnd
			text.Size = UDim2.new(1, -left - width, 1, 0)
		end
		y += R.RowHeight
	end
	if not mine then
		row(nil, "Join a match to earn XP")
	else
		if rank > #PODIUM_SLOTS then -- off the podium: your score here instead of a plate
			row(K.Images.Crumb, "Crumbs", commas(mine.Score))
		end
		row(K.Images.Xp, "XP", string.format("+%d", mine.Xp))
		if mine.FirstToday then
			row(K.Images.Star, "First match today", string.format("x%g", Config.Progress.FirstMatchXp))
		end
		row(K.Images.Feather, "Feathers", string.format("+%d", mine.Feathers or 0))
		if mine.Feast then -- Feast for All: the bonus is already in the XP and Feathers above
			row(K.Images.Feast, string.format(Config.Feast.Thanks, mine.Feast.Host), string.format("+%d XP +%d", mine.Feast.Xp, mine.Feast.Feathers), C.Green, K.Text.Panel, R.AwardWidth)
		end
		if mine.Hats then -- HatService: hats worn at the whistle, already in the score
			row(K.Images.Crumb, string.format(Config.Hats.ResultsLine, mine.Hats.Count), string.format("+%d", mine.Hats.Crumbs), C.Green)
		end
		if mine.Award then
			row(AWARD_ICONS[mine.Award] or K.Images.Star, "Award", mine.Award, C.Yellow, K.Text.Panel, R.AwardWidth)
		end
		if mine.Saved == false then
			row(K.Images.Warning, "Not saved this time")
		end
		if not mine.LevelUp and mine.Level then
			row(K.Images.Star, "Bird Level", tostring(mine.Level))
		end
		if mine.LevelUp then
			-- A thin line, then the burst with the new level, LEVEL UP!, your XP in the new level and the skill point.
			local rule = Instance.new("Frame")
			rule.BorderSizePixel = 0
			rule.BackgroundColor3 = KC.Outline
			rule.BackgroundTransparency = R.RuleTransparency
			rule.Size = UDim2.new(1, -2 * R.PanelPad, 0, 1)
			rule.Position = UDim2.fromOffset(R.PanelPad, y + R.RuleGap)
			rule.Parent = rewardList
			y += 2 * R.RuleGap
			local level = Instance.new("Frame")
			level.Name = "LevelUp"
			level.BackgroundTransparency = 1
			level.Size = UDim2.new(1, -2 * R.PanelPad, 0, R.LevelRowHeight)
			level.Position = UDim2.fromOffset(R.PanelPad, y)
			level.Parent = rewardList
			local burst = UIStyle.icon({ Image = K.Images.Burst, Size = UDim2.fromOffset(R.Burst, R.Burst), Position = UDim2.fromScale(0, 0.5), AnchorPoint = Vector2.new(0, 0.5), Parent = level })
			UIStyle.kitText({ Text = tostring(mine.LevelUp), Dark = true, TextSize = K.Text.Title, Size = UDim2.fromScale(1, 1), Parent = burst })
			local left = R.Burst + R.RowIconGap
			UIStyle.kitText({ Text = "LEVEL UP!", TextSize = K.Text.Panel, Color = C.Yellow, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -left, 0, 16), Position = UDim2.fromOffset(left, 2), Parent = level })
			local xp = player:GetAttribute("XP") or 0
			local current = Config.levelFor(xp)
			local floor, ceiling = Config.Progress.LevelXp[current], Config.Progress.LevelXp[current + 1]
			UIStyle.kitText({ Text = if ceiling then string.format("%s / %s", commas(xp - floor), commas(ceiling - floor)) else "Top level", TextSize = K.Text.Small, Color = KC.Secondary, XAlign = Enum.TextXAlignment.Right, Size = UDim2.new(1, -left, 0, 16), Position = UDim2.fromOffset(left, 2), Parent = level })
			local track = Instance.new("Frame")
			track.BorderSizePixel = 0
			track.BackgroundColor3 = KC.Track
			track.Size = UDim2.new(1, -left, 0, R.LevelBar)
			track.Position = UDim2.fromOffset(left, 22)
			track.Parent = level
			local fill = Instance.new("Frame")
			fill.BorderSizePixel = 0
			fill.BackgroundColor3 = C.Yellow
			fill.Size = UDim2.fromScale(if ceiling then math.clamp((xp - floor) / (ceiling - floor), 0, 1) else 1, 1)
			fill.Parent = track
			for _, bar in { track, fill } do
				local round = Instance.new("UICorner")
				round.CornerRadius = UDim.new(0.5, 0)
				round.Parent = bar
			end
			if mine.LevelUp <= Config.Progress.PointLevels then
				UIStyle.kitText({ Text = string.format("+%d skill points", Config.Progress.PointsPerLevel), TextSize = K.Text.Small, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -left, 0, 14), Position = UDim2.fromOffset(left, 22 + R.LevelBar + 4), Parent = level })
			end
			y += R.LevelRowHeight
		end
	end
	-- ALBUM only when there is something to see: a bird this match, or birds saved before.
	albumButton.Visible = (mine ~= nil and mine.Bird ~= nil) or next(savedBirds) ~= nil
	local columnLeft = layoutColumn(y + R.PanelPad)

	-- The podium, the camera on it, and a plate under each block where the camera shows it.
	local slots = PODIUM_SLOTS[math.clamp(#list, 1, 3)]
	scene = buildPodium(slots, list)
	frameCamera(columnLeft)
	local camera = Workspace.CurrentCamera
	local size, scale = screenPoints()
	local plateTop = size.Y - R.PlateBottom - R.PlateSize.Y
	for column, place in slots do
		local entry = list[place]
		if entry then
			local point = camera:WorldToViewportPoint(blockFronts[column])
			plate(plates, place, entry, (point.X - GuiService:GetGuiInset().X - gui.AbsolutePosition.X) / scale, plateTop)
		end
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
	if not results.Visible then
		clearScene()
	end
end)

remotes:WaitForChild("MatchResults").OnClientEvent:Connect(showResults)

-- CONTINUE counts down to the next match; the screen closes when it starts.
RunService.RenderStepped:Connect(function()
	if results.Visible then
		local left = (sharedFolder:GetAttribute("NextMatchAt") or Workspace:GetServerTimeNow()) - Workspace:GetServerTimeNow()
		countdown.Text = "Next match in " .. clockText(left)
	end
	if sceneCamera then
		local camera = Workspace.CurrentCamera
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = sceneCamera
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

-- Decree cards ---------------------------------------------------------------
-- DecreeService: after the podium the winner gets Config.Decrees.Cards decree cards for ChoiceSeconds; a tap sends the
-- pick back. Over the menu (6); the admin panel stays on top. Numbers: UIStyle.Layout.Decree*.
do
	local D = Config.Decrees
	local L = UIStyle.Layout
	local decreeRemote = remotes:WaitForChild("Decree")
	local cardGui = Instance.new("ScreenGui")
	cardGui.Name = "FlockHeistDecree"
	cardGui.ResetOnSpawn = false
	cardGui.DisplayOrder = 7
	cardGui.Enabled = false
	cardGui.Parent = player:WaitForChild("PlayerGui")
	UIStyle.attachScale(cardGui)

	local card, gap, pad, icon = L.DecreeCard, L.DecreeCardGap, L.DecreeCardPad, L.DecreeCardIcon
	local titleHeight = L.DecreeTitle * 2
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromOffset(D.Cards * card.X + (D.Cards - 1) * gap, titleHeight + card.Y + gap + L.DecreeBar)
	holder.Parent = cardGui
	UIStyle.label({ Text = D.CardTitle, TextSize = L.DecreeTitle, Color = C.White, Outlined = true, Size = UDim2.new(1, 0, 0, titleHeight), Parent = holder })
	local bar = Instance.new("Frame")
	bar.BorderSizePixel = 0
	bar.BackgroundColor3 = C.Yellow
	bar.Position = UDim2.new(0, 0, 1, -L.DecreeBar)
	bar.Parent = holder
	corner(bar, UDim.new(0.5, 0))

	local cards = {}
	local token = 0
	local function close()
		token += 1
		cardGui.Enabled = false
		for _, item in cards do
			item:Destroy()
		end
		table.clear(cards)
	end

	decreeRemote.OnClientEvent:Connect(function(ids, seconds)
		close()
		local mine = token
		for index, id in ids do
			local def = D.List[id]
			if def then
				local b = UIStyle.button({ Name = id, Color = "Cream", Text = "", Size = UDim2.fromOffset(card.X, card.Y), Position = UDim2.fromOffset((index - 1) * (card.X + gap), titleHeight), Parent = holder })
				UIStyle.iconView({ Icon = def.Icon, Size = UDim2.fromOffset(icon, icon), Position = UDim2.new(0.5, 0, 0, pad), AnchorPoint = Vector2.new(0.5, 0), Parent = b.Face })
				local name = UIStyle.label({ Text = def.Name, TextSize = L.DecreeName, Size = UDim2.new(1, -2 * pad, 0, L.DecreeName + pad), Position = UDim2.fromOffset(pad, 2 * pad + icon), Parent = b.Face })
				local line = UIStyle.label({ Text = def.Text, TextSize = L.DecreeText, Wrapped = true, Size = UDim2.new(1, -2 * pad, 1, -(4 * pad + icon + L.DecreeName)), Position = UDim2.fromOffset(pad, 3 * pad + icon + L.DecreeName), Parent = b.Face })
				name.Interactable = false
				line.Interactable = false
				b.Button.Activated:Connect(function()
					if mine == token then
						decreeRemote:FireServer(id)
						close()
					end
				end)
				table.insert(cards, b.Button)
			end
		end
		cardGui.Enabled = #cards > 0
		local endsAt = os.clock() + seconds
		task.spawn(function()
			while mine == token and os.clock() < endsAt do
				bar.Size = UDim2.new((endsAt - os.clock()) / seconds, 0, 0, L.DecreeBar)
				task.wait()
			end
			if mine == token then
				close()
			end
		end)
	end)
end
