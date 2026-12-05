--!nonstrict
-- LabelClient: the world's labels on this screen (Config.Labels). At most one text tag shows at a time:
-- FlightClient's interact tag (the thing in reach) wins; otherwise the nearest other nest within
-- NestNameDistance (owner's name, a lock or shield icon while it can't be raided; a free spot shows its
-- multiplier); otherwise the nearest other bird within BirdNameDistance (its name). Everything else is an
-- icon, a colour or nothing:
--   nests    a dot in the owner's colour (grey for a free spot); none on your own nest, which FlightClient
--            points to from the screen edge instead
--   humans   no names. A red warning icon over a human winding up a swat, its ring filling with the
--            wind-up, and pulsing while that human chases you. The only label that shows through walls.
--            Speech bubbles: only the nearest one, within ShoutDistance.
--   birds    Roblox's own name tags are off; the leader wears a crown icon (drawn here, sized like a marker).
-- Every label shrinks with distance (never past its full size) and fades over the last 20% of its range.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))

local L = Config.Labels
local C = UIStyle.Colors
local playerGui = player:WaitForChild("PlayerGui")

-- The one tag (when the interact tag is not up) ---------------------------------

local tag, tagGroup, tagScale = UIStyle.worldLabel("WorldTag", Vector2.new(220, 22), false)
tag.Parent = playerGui
local tagLayout = Instance.new("UIListLayout")
tagLayout.FillDirection = Enum.FillDirection.Horizontal
tagLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tagLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tagLayout.SortOrder = Enum.SortOrder.LayoutOrder
tagLayout.Padding = UDim.new(0, 4)
tagLayout.Parent = tagGroup
local tagText = UIStyle.hudText({ Name = "Text", TextSize = L.TagText, Size = UDim2.fromOffset(0, 22), LayoutOrder = 1, Parent = tagGroup })
tagText.AutomaticSize = Enum.AutomaticSize.X
local tagIcon = UIStyle.icon({ Name = "Icon", Size = UDim2.fromOffset(L.TagIcon, L.TagIcon), LayoutOrder = 2, Parent = tagGroup })

-- The leader's crown: an icon just above their head (yours too), at most Config.Labels.Crown pixels,
-- shrinking with distance like the other markers.
local crown, crownGroup, crownScale = UIStyle.worldLabel("LeaderCrown", Vector2.new(L.Crown, L.Crown), false)
UIStyle.icon({ Image = UIStyle.Icons.Crown, Size = UDim2.fromScale(1, 1), Parent = crownGroup })
crown.StudsOffset = Vector3.new(0, L.CrownHeight, 0)
crown.Parent = playerGui

-- Per-thing markers, made on first sight and dropped when the thing goes ------

local nestMarkers: { [BasePart]: any } = {}
local threats: { [BasePart]: any } = {}

local function nestMarker(nest: BasePart)
	local marker = nestMarkers[nest]
	if marker then
		return marker
	end
	local gui, group, scale = UIStyle.worldLabel("NestMarker", Vector2.new(L.NestMarker, L.NestMarker), false)
	gui.Adornee = nest
	gui.StudsOffset = Vector3.new(0, nest.Size.Y / 2 + L.NestMarkerHeight, 0)
	-- A small flag on a pole (the mockup's nest flag), the flag in the owner's colour.
	local pole = Instance.new("Frame")
	pole.Name = "Pole"
	pole.Size = UDim2.new(0, 2, 1, 0)
	pole.Position = UDim2.fromScale(0.3, 0)
	pole.BackgroundColor3 = C.Charcoal
	pole.BorderSizePixel = 0
	pole.Parent = group
	local dot = Instance.new("Frame")
	dot.Name = "Flag"
	dot.Size = UDim2.fromScale(0.6, 0.45)
	dot.Position = UDim2.new(0.3, 2, 0, 0)
	dot.BorderSizePixel = 0
	dot.Parent = group
	local rim = Instance.new("UIStroke")
	rim.Color = C.Charcoal
	rim.Thickness = 1
	rim.Parent = dot
	gui.Parent = playerGui
	marker = { Gui = gui, Group = group, Scale = scale, Dot = dot }
	nestMarkers[nest] = marker
	return marker
end

local function threatIcon(body: BasePart)
	local threat = threats[body]
	if threat then
		return threat
	end
	local box = L.ThreatIcon + 14 -- room for the ring
	local gui, group, scale = UIStyle.worldLabel("Threat", Vector2.new(box, box), true)
	gui.Adornee = body
	gui.StudsOffset = Vector3.new(0, body.Size.Y / 2 + L.ThreatHeight, 0)
	-- A red disc with a white "!" (the mockup's swat warning); the ring around it fills with the wind-up.
	local disc = Instance.new("Frame")
	disc.Name = "Disc"
	disc.Size = UDim2.fromOffset(L.ThreatIcon, L.ThreatIcon)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.BackgroundColor3 = C.Red
	disc.Parent = group
	local discCorner = Instance.new("UICorner")
	discCorner.CornerRadius = UDim.new(1, 0)
	discCorner.Parent = disc
	local discRim = Instance.new("UIStroke")
	discRim.Color = C.White
	discRim.Thickness = 2
	discRim.Parent = disc
	UIStyle.label({ Name = "Mark", Text = "!", TextSize = math.floor(L.ThreatIcon * 0.8), Color = C.White, Parent = disc })
	local setRing = UIStyle.dotRing(group, Config.Hud.RingDots, L.ThreatIcon / 2 + 5, 4)
	gui.Parent = playerGui
	threat = { Gui = gui, Group = group, Scale = scale, SetRing = setRing }
	threats[body] = threat
	return threat
end

local function sweep(list: { [BasePart]: any }, seen: { [BasePart]: boolean })
	for key, entry in list do
		if not seen[key] then
			entry.Gui:Destroy()
			list[key] = nil
		end
	end
end

-- Update ----------------------------------------------------------------------

local function nestLocked(nest: BasePart, now: number): string?
	if (nest:GetAttribute("LockedUntil") or 0) > now then
		return UIStyle.Icons.Lock
	end
	if math.max(nest:GetAttribute("JoinShieldUntil") or 0, nest:GetAttribute("RaidShieldUntil") or 0) > now then
		return UIStyle.Icons.Shield
	end
	return nil
end

RunService.RenderStepped:Connect(function()
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local here = if root then root.Position else eye
	local now = Workspace:GetServerTimeNow()
	local interact = playerGui:FindFirstChild("InteractTag")
	local interactUp = interact ~= nil and interact.Enabled
	-- The results screen owns the screen: no world tag meanwhile (treated like an interact tag being up).
	local match = playerGui:FindFirstChild("FlockHeistMatch")
	local resultsUp = match ~= nil and match:FindFirstChild("Results") ~= nil and match.Results.Visible
	interactUp = interactUp or resultsUp

	-- Choose the one tag: the nearest other nest in range, else the nearest other bird in range.
	local tagNest, nestDistance = nil, L.NestNameDistance
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		local distance = (nest.Position - here).Magnitude
		if nest:GetAttribute("OwnerId") ~= player.UserId and distance < nestDistance then
			tagNest, nestDistance = nest, distance
		end
	end
	local tagBird, birdDistance = nil, L.BirdNameDistance
	for _, other in UIStyle.birds() do -- players and bots
		local head = other.Player ~= player and other.Character and other.Character:FindFirstChild("Head")
		local humanoid = other.Character and other.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.DisplayDistanceType ~= Enum.HumanoidDisplayDistanceType.None then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- a local change: our own tag replaces it
		end
		if head then
			local distance = (head.Position - here).Magnitude
			if distance < birdDistance then
				tagBird, birdDistance = other, distance
			end
		end
	end

	tag.Enabled = false
	if interactUp then
		tagNest, tagBird = nil, nil
	elseif tagNest then
		local ownerId = tagNest:GetAttribute("OwnerId")
		local owner = UIStyle.bird(ownerId) -- a player or a bot
		tagText.Text = if owner then owner.DisplayName elseif ownerId then "Someone" else string.format("Free spot x%.3g", tagNest:GetAttribute("Multiplier") or 1)
		local icon = if owner then nestLocked(tagNest, now) else nil
		tagIcon.Image = icon or ""
		tagIcon.Visible = icon ~= nil
		tag.Adornee = tagNest
		tag.StudsOffset = Vector3.new(0, tagNest.Size.Y / 2 + L.TagHeight, 0)
		UIStyle.worldFit(tagGroup, tagScale, nestDistance, L.NestNameDistance, L.TagText)
		tag.Enabled = true
		tagBird = nil
	elseif tagBird then
		tagText.Text = tagBird.DisplayName
		tagIcon.Visible = false
		tag.Adornee = tagBird.Character.Head
		tag.StudsOffset = Vector3.new(0, L.NameHeight, 0)
		UIStyle.worldFit(tagGroup, tagScale, birdDistance, L.BirdNameDistance, L.TagText)
		tag.Enabled = true
	end

	-- The crown (MatchService sets MatchLeader).
	local leader = UIStyle.bird(sharedFolder:GetAttribute("MatchLeader")) -- a player or a bot
	local leaderHead = leader and leader.Character and leader.Character:FindFirstChild("Head")
	crown.Adornee = leaderHead
	crown.Enabled = leaderHead ~= nil
	crown.AlwaysOnTop = leader ~= nil and leader.Instance:GetAttribute("InLeaves") == true -- leaves must not hide the leader
	if leaderHead then
		UIStyle.worldFit(crownGroup, crownScale, (leaderHead.Position - eye).Magnitude, L.NestMarkerDistance)
	end

	-- Nest markers: the owner's colour, none on your own nest or under the tag.
	local seen = {}
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		seen[nest] = true
		local marker = nestMarker(nest)
		local ownerId = nest:GetAttribute("OwnerId")
		local distance = (nest.Position - eye).Magnitude
		marker.Gui.Enabled = ownerId ~= player.UserId and nest ~= tagNest and distance < L.NestMarkerDistance
		if marker.Gui.Enabled then
			marker.Dot.BackgroundColor3 = if ownerId then Config.Match.NestColors[nest:GetAttribute("NestIndex")] or C.White else C.Grey
			UIStyle.worldFit(marker.Group, marker.Scale, distance, L.NestMarkerDistance)
			marker.Scale.Scale = 1 -- a dot is already small: it fades but does not shrink
		end
	end
	sweep(nestMarkers, seen)

	-- Humans: the threat icon, and one shout at a time.
	seen = {}
	local shout, shoutDistance = nil, L.ShoutDistance
	for _, body in CollectionService:GetTagged("FlockHeistHuman") do
		seen[body] = true
		local threat = threatIcon(body)
		local windupEnds = body:GetAttribute("WindupEndsAt")
		local winding = windupEnds ~= nil and windupEnds > now
		local chasingYou = body:GetAttribute("State") == "Chase" and body:GetAttribute("TargetId") == player.UserId
		local distance = (body.Position - eye).Magnitude
		threat.Gui.Enabled = (winding or chasingYou) and distance < L.ThreatDistance
		if threat.Gui.Enabled then
			threat.SetRing(if winding then 1 - (windupEnds - now) / Config.Human.SwatWindupSeconds else 0, C.Red)
			UIStyle.worldFit(threat.Group, threat.Scale, distance, L.ThreatDistance)
			if chasingYou then
				threat.Scale.Scale *= 1 + 0.15 * math.abs(math.sin(os.clock() * math.pi / L.ThreatPulseSeconds))
			end
		end
		local bubble = body:FindFirstChild("Bubble")
		local bubbleDistance = (body.Position - here).Magnitude
		if bubble and bubble.Enabled and bubbleDistance < shoutDistance then
			shout, shoutDistance = bubble, bubbleDistance
		end
	end
	sweep(threats, seen)
	for _, body in CollectionService:GetTagged("FlockHeistHuman") do
		local bubble = body:FindFirstChild("Bubble")
		local text = bubble and bubble:FindFirstChildOfClass("TextLabel")
		if text then
			text.Visible = bubble == shout -- the server shows the bubble; this client shows only the nearest
		end
	end
end)

-- Chick cravings (Config.Cravings): a thought bubble with the craved food's icon over the chick, within
-- BubbleDistance, for everyone. No text. The server sets the chick's Craving attribute (a food name).
local function watchChick(body: BasePart)
	local CR = Config.Cravings
	local bubble = Instance.new("BillboardGui")
	bubble.Name = "CravingBubble"
	bubble.Size = UDim2.fromOffset(CR.BubbleSize, CR.BubbleSize)
	bubble.ExtentsOffsetWorldSpace = Vector3.new(0, 1, 0) -- the chick's top, whatever its size
	bubble.StudsOffsetWorldSpace = Vector3.new(0, CR.BubbleUp, 0)
	bubble.MaxDistance = CR.BubbleDistance
	bubble.Adornee = body
	bubble.Enabled = false
	local round = Instance.new("Frame")
	round.Size = UDim2.fromScale(1, 1)
	round.BackgroundColor3 = C.White
	Instance.new("UICorner", round).CornerRadius = UDim.new(0.5, 0)
	round.Parent = bubble
	local share = UIStyle.Layout.CravingIconShare
	local icon = UIStyle.icon({ Size = UDim2.fromScale(share, share), Position = UDim2.fromScale((1 - share) / 2, (1 - share) / 2), Parent = round })
	bubble.Parent = playerGui
	local function refresh()
		local name = body:GetAttribute("Craving")
		local image = name and UIStyle.foodIcon(name)
		icon.Image = image or ""
		bubble.Enabled = image ~= nil
	end
	body:GetAttributeChangedSignal("Craving"):Connect(refresh)
	body.AncestryChanged:Connect(function()
		if not body:IsDescendantOf(Workspace) then
			bubble:Destroy()
		end
	end)
	refresh()
end
CollectionService:GetInstanceAddedSignal("FlockHeistChick"):Connect(watchChick)
for _, body in CollectionService:GetTagged("FlockHeistChick") do
	watchChick(body)
end
