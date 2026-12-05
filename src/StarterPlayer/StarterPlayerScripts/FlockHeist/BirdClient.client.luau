--!nonstrict
-- BirdClient: animates every bird's pigeon (PigeonModel; players and bots) by code, colours its collar in its owner's nest
-- colour (Config.Match.NestColors), draws its trail (Trail attribute, Config.Trails; a look only: no parts, no
-- physics), and sets this player's camera distance to the bird's size.
--
-- Each bird's pose comes from what this client can see of it, so remote birds animate the same way:
--   tumble    the body spins in the air (a wall crash, a swat): wings flail, legs up
--   splat     Physics state, on the ground, still (FlightClient's crash landing): belly down, wings flat out
--   flap      a Flap press (upward speed jumped), level flight or climbing: wing beats
--   dive      sinking fast: wings swept back
--   glide     sinking gently: wings spread
--   ground    wings folded; hops and head bob while walking, a peck at the ground now and then when idle
-- Transforms and trails are local to this client and set before physics every frame. Nothing here is replicated;
-- every client draws every bird's trail, so all players see it.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

-- A Trail on the root from two attachments above and below its centre, in the item's colours. nil: no trail.
local function makeTrail(root: BasePart, id: string?): Trail?
	local item = nil
	for _, entry in Config.Trails do
		if entry.Id == id then
			item = entry
		end
	end
	if not item or not item.Colors then
		return nil
	end
	local look = Config.TrailLook
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Name, bottom.Name = "TrailTop", "TrailBottom"
	top.Position, bottom.Position = Vector3.new(0, look.Offset, 0), Vector3.new(0, -look.Offset, 0)
	top.Parent, bottom.Parent = root, root
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.Color = ColorSequence.new(item.Colors[1], item.Colors[2])
	trail.Transparency = NumberSequence.new(look.Transparency, 1)
	trail.Lifetime = look.Lifetime
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.FaceCamera = true
	trail.Parent = root
	trail.Destroying:Once(function()
		top:Destroy()
		bottom:Destroy()
	end)
	return trail
end
local PigeonModel = require(sharedFolder:WaitForChild("PigeonModel"))

local B = Config.Bird
local JOINTS = { "Hop", "Neck", "WingL", "WingR", "Tail", "LegL", "LegR" }

local player = Players.LocalPlayer
local birds: { [Model]: any } = {} -- per character: Joints, VY, FlapAt, PeckAt, NextPeck
local cameraScale = nil

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local botsFolder = sharedFolder:WaitForChild("Bots")

-- Every bird on the map as { Who, Character, UserId }: each player, and each bot. A bot is its Folder in
-- ReplicatedStorage.FlockHeist.Bots (the server's Birds module): a player's attributes, its body in the
-- Character ObjectValue, its UserId as an attribute.
local function everyBird()
	local list = {}
	for _, p in Players:GetPlayers() do
		table.insert(list, { Who = p, Character = p.Character, UserId = p.UserId })
	end
	for _, bot in botsFolder:GetChildren() do
		local ref = bot:FindFirstChild("Character")
		table.insert(list, { Who = bot, Character = ref and ref.Value, UserId = bot:GetAttribute("UserId") })
	end
	return list
end

local function nestColor(userId: number): Color3
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		if nest:GetAttribute("OwnerId") == userId then
			return Config.Match.NestColors[nest:GetAttribute("NestIndex")] or B.Colors.Body
		end
	end
	return B.Colors.Body
end

-- Roblox's camera zooms to Config.Bird.CameraDistance times the bird's scale; the zoom limits stay StarterPlayer's.
local function setCameraDistance(scale: number)
	cameraScale = scale
	local distance = B.CameraDistance * scale
	player.CameraMinZoomDistance = distance
	player.CameraMaxZoomDistance = distance
	task.delay(0.1, function()
		player.CameraMinZoomDistance = StarterPlayer.CameraMinZoomDistance
		player.CameraMaxZoomDistance = StarterPlayer.CameraMaxZoomDistance
	end)
end

local function poseFor(humanoid: Humanoid, root: BasePart, b, t: number, scale: number)
	local v = root.AssemblyLinearVelocity
	-- A ball, not a thin ray: a ray slips through gaps between nest planks and past ledges, and the wings open mid-walk.
	local radius = B.GroundProbe * scale
	local reach = root.Size.Y / 2 + humanoid.HipHeight + 0.5 * scale - radius
	local grounded = Workspace:Spherecast(root.Position, radius, Vector3.new(0, -reach, 0), rayParams) ~= nil
	local physics = humanoid:GetState() == Enum.HumanoidStateType.Physics
	if v.Y - b.VY > B.FlapDetect then
		b.FlapAt = t
	end
	b.VY = v.Y

	-- Only in the air: a walking bird turning fast (a camera whip) spins as fast as a tumble.
	if (physics or not grounded) and root.AssemblyAngularVelocity.Magnitude > B.TumbleSpin then
		return { Raise = 0.8 * math.sin(t * 28), Sweep = 0.5 + 0.4 * math.sin(t * 17), Twist = 0.5 * math.sin(t * 23), Leg = -0.8, HeadDown = -0.4 }
	end
	if physics and grounded and v.Magnitude < 3 then
		return { Raise = -0.6, Sweep = 0.25, Leg = 1.5, HeadDown = 0.5, HeadForward = 0.2, TailUp = 0.3 }
	end
	if physics or not grounded then
		if t - b.FlapAt < B.FlapSeconds * B.FlapBeats then
			return PigeonModel.flapping(t - b.FlapAt)
		elseif v.Y < -B.DiveFold then
			return PigeonModel.diving()
		end
		-- Level flight and climbs beat the wings; a gentle descent glides. Two thresholds, so no flicker at the edge.
		b.Gliding = v.Y < -(if b.Gliding then B.GlideExit else B.GlideSink)
		if b.Gliding then
			return PigeonModel.gliding()
		end
		return PigeonModel.flapping(t)
	end

	if Vector3.new(v.X, 0, v.Z).Magnitude > B.WalkSpeed then
		local pose = PigeonModel.folded()
		local step = t * B.HopRate
		pose.Hop = B.HopHeight * math.abs(math.sin(step * math.pi))
		pose.HeadForward = 0.3 * ((step % 1) - 0.5) -- the head pumps forward once per hop
		return pose
	end
	if t >= b.NextPeck then
		b.PeckAt = t
		b.NextPeck = t + B.PeckEvery * (0.5 + math.random())
	end
	return PigeonModel.idle(t, t - b.PeckAt)
end

RunService.PreSimulation:Connect(function()
	local t = os.clock()
	local ignore: { Instance } = {}
	local pigeons = Workspace:FindFirstChild("Pigeons")
	local world = Workspace:FindFirstChild("FlockHeist")
	table.insert(ignore, pigeons)
	table.insert(ignore, world and world:FindFirstChild("Loot"))
	local all = everyBird()
	for _, bird in all do
		table.insert(ignore, bird.Character)
	end
	rayParams.FilterDescendantsInstances = ignore

	for character in birds do
		if not character.Parent then
			birds[character] = nil
		end
	end

	for _, bird in all do
		local p = bird.Who
		local character = bird.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not humanoid or not root or humanoid.Health <= 0 then
			continue
		end
		local b = birds[character]
		if not b then
			local joints = PigeonModel.joints(character)
			for _, name in JOINTS do
				if not joints[name] then
					joints = nil -- not replicated yet (or not a pigeon): try next frame
					break
				end
			end
			if not joints then
				continue
			end
			b = { Joints = joints, VY = 0, FlapAt = -math.huge, PeckAt = -math.huge, NextPeck = t + math.random() * B.PeckEvery }
			birds[character] = b
		end
		local scale = character:GetScale()
		PigeonModel.pose(b.Joints, poseFor(humanoid, root, b, t, scale), scale)

		local collar = character:FindFirstChild("Collar")
		local color = p:GetAttribute("Collar") or nestColor(bird.UserId) -- a bought collar colour (Config.Cosmetics), else the nest's
		if collar and collar.Color ~= color then
			collar.Color = color
		end
		local trailId = p:GetAttribute("Trail")
		if b.TrailId ~= trailId then
			b.TrailId = trailId
			if b.Trail then
				b.Trail:Destroy()
			end
			b.Trail = makeTrail(root, trailId)
		end
		if p == player and scale ~= cameraScale then
			setCameraDistance(scale)
		end
	end
end)

-- Hats (HatService): a slight wobble on every hat a bird wears, more the higher it sits. Local only: the server's
-- weld C0 is kept in the BaseC0 attribute and is where the wobble swings around.
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	local H = Config.Hats
	local perf = Config.Performance
	local camera = Workspace.CurrentCamera
	local reach = if perf.Enabled and camera then perf.HatWobbleDistance * (if Config.lowDetail() then perf.LowDetail.DistanceScale else 1) else math.huge
	for _, hat in CollectionService:GetTagged("FlockHeistHat") do
		local weld = hat:FindFirstChild("HatWeld")
		local base, level = hat:GetAttribute("BaseC0"), hat:GetAttribute("Stack")
		if weld and base and level and (reach == math.huge or (hat.Position - camera.CFrame.Position).Magnitude <= reach) then -- far hats keep still
			local swing = math.rad(H.WobbleDegrees * level)
			weld.C0 = base * CFrame.Angles(math.sin(t * H.WobbleRate + level) * swing, 0, math.cos(t * H.WobbleRate * 0.8 + level) * swing)
		end
	end
end)
