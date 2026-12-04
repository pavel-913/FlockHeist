--!nonstrict
-- PigeonModel: the pigeon, built from the imported low-poly meshes in ReplicatedStorage.PigeonMesh
-- (art/models/pigeon, from flock_heist_pigeon.blend). One model for everything: BirdService makes it the players'
-- StarterCharacter; PigeonClient uses it, scaled down, for the flock.
--
--   build(character)   a Model at 1x. Root "HumanoidRootPart" is the only solid part, Config.Bird.BodySize.
--                      character = true adds the Humanoid; otherwise the root is anchored and nothing collides.
--                      The meshes are Config.Bird.ModelScale times their imported size, feet on the ground.
--   joints(model)      its Motor6Ds by name, for pose().
--   pose(joints, p, s) sets every joint's Transform from the pose table p (angles in radians, offsets in
--                      studs at 1x, s = the model's scale). Missing fields are 0. Call it every frame, before
--                      physics (RunService.PreSimulation), on the client: Transforms are local.
--
-- Joints: Hop (root -> Body: hops, splat drop), Neck (Body -> Head), WingL/WingR (spread wings, shoulders),
-- FoldL/FoldR (folded wings, never moved), Tail, LegL/LegR.
-- Pose fields: Folded (folded wings show, spread ones hide), Hop, Drop, HeadForward, HeadDown, Raise (wing up),
-- Sweep (wing back), Twist (wing on edge), Leg (both legs pitch, + = back), LegSwing (alternating), TailUp.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(shared:WaitForChild("Config"))
-- The meshes as imported (feet at y = 0, facing -Z, pivot at the origin). Saved in the place, not in src/: Rojo
-- can't sync MeshParts.
local MESH = ReplicatedStorage:WaitForChild("PigeonMesh")

local B = Config.Bird

-- Joint points in the template's frame (from the .blend's object origins; the shoulder from the spread wing's inner edge).
local NECK = Vector3.new(0, 1.5, -0.25)
local SHOULDER = Vector3.new(0.35, 1.45, 0.1) -- right; the left is mirrored
local HIP = Vector3.new(0.231, 0.519, 0.014) -- right; the left is mirrored
local TAIL = Vector3.new(0, 0.771, 0.911)
local BODY_Z = 0.15 -- the body's centre sits this far behind the template origin; it is centred over the root
local MIRROR = Vector3.new(-1, 1, 1)

local PigeonModel = {}

function PigeonModel.build(character: boolean?): Model
	local model = Instance.new("Model")
	model.Name = "Pigeon"

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = B.BodySize
	root.Transparency = 1
	root.CFrame = CFrame.identity
	root.CanCollide = character == true
	root.CanQuery = character == true
	root.CanTouch = character == true
	root.Anchored = not character
	root.Parent = model
	model.PrimaryPart = root

	-- Template point -> root space: scaled, feet on the ground under the root, body centred over it.
	local k = B.ModelScale
	local function place(p: Vector3): Vector3
		return (p - Vector3.new(0, 0, BODY_Z)) * k - Vector3.new(0, B.BodySize.Y / 2 + B.HipHeight, 0)
	end

	local parts: { [string]: BasePart } = {}
	for _, source in MESH:GetChildren() do
		if source:IsA("BasePart") then
			local p = source:Clone()
			p.Size *= k
			p.CFrame = CFrame.new(place(source.Position)) * source.CFrame.Rotation
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.Parent = model
			parts[p.Name] = p
		end
	end
	local body = parts.Body
	body.Name = "PigeonBody" -- BirdService checks for it
	parts.Collar.Color = B.Colors.Neck -- the collar mesh is white so it can take a nest or shop colour

	local function motor(name: string, part0: BasePart, part1: BasePart, at: Vector3)
		local m = Instance.new("Motor6D")
		m.Name = name
		m.Part0 = part0
		m.Part1 = part1
		m.C0 = part0.CFrame:ToObjectSpace(CFrame.new(at))
		m.C1 = part1.CFrame:ToObjectSpace(CFrame.new(at))
		m.Parent = part1
	end
	motor("Hop", root, body, Vector3.zero)
	motor("Neck", body, parts.Head, place(NECK))
	motor("WingR", body, parts.WingR, place(SHOULDER))
	motor("WingL", body, parts.WingL, place(SHOULDER * MIRROR))
	motor("FoldR", body, parts.WingFoldedR, place(SHOULDER))
	motor("FoldL", body, parts.WingFoldedL, place(SHOULDER * MIRROR))
	motor("Tail", body, parts.Tail, place(TAIL))
	motor("LegR", body, parts.LegR, place(HIP))
	motor("LegL", body, parts.LegL, place(HIP * MIRROR))
	for _, name in { "Collar", "Tag" } do
		local w = Instance.new("WeldConstraint")
		w.Part0 = body
		w.Part1 = parts[name]
		w.Parent = parts[name]
	end
	parts.WingL.Transparency = 1 -- a new bird stands with its wings folded
	parts.WingR.Transparency = 1

	if character then
		local humanoid = Instance.new("Humanoid")
		humanoid.RigType = Enum.HumanoidRigType.R15
		humanoid.HipHeight = B.HipHeight
		humanoid.AutomaticScalingEnabled = false
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None -- LabelClient draws the tags
		humanoid.Parent = model
	end
	return model
end

function PigeonModel.joints(model: Model): { [string]: Motor6D }
	local found = {}
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") then
			found[m.Name] = m
		end
	end
	return found
end

local function show(part: BasePart, on: boolean)
	local t = if on then 0 else 1
	if part.Transparency ~= t then
		part.Transparency = t
	end
end

function PigeonModel.pose(j: { [string]: Motor6D }, p, s: number)
	if j.FoldL and j.FoldR then
		local folded = p.Folded == true
		show(j.FoldL.Part1, folded)
		show(j.FoldR.Part1, folded)
		show(j.WingL.Part1, not folded)
		show(j.WingR.Part1, not folded)
	end
	local raise, sweep, twist = p.Raise or 0, p.Sweep or 0, p.Twist or 0
	j.Hop.Transform = CFrame.new(0, ((p.Hop or 0) - (p.Drop or 0)) * s, 0)
	j.Neck.Transform = CFrame.new(0, 0, -(p.HeadForward or 0) * s) * CFrame.Angles(-(p.HeadDown or 0), 0, 0)
	-- Mirror images: the left wing turns the other way round Y and Z.
	j.WingR.Transform = CFrame.Angles(0, -sweep, 0) * CFrame.Angles(0, 0, raise) * CFrame.Angles(twist, 0, 0)
	j.WingL.Transform = CFrame.Angles(0, sweep, 0) * CFrame.Angles(0, 0, -raise) * CFrame.Angles(twist, 0, 0)
	j.Tail.Transform = CFrame.Angles(-(p.TailUp or 0), 0, 0)
	local leg, swing = p.Leg or 0, p.LegSwing or 0
	j.LegL.Transform = CFrame.Angles(-(leg + swing), 0, 0) -- a positive angle swings the foot back
	j.LegR.Transform = CFrame.Angles(-(leg - swing), 0, 0)
end

-- The named poses both clients use. t = os.clock(), seed staggers a flock.
function PigeonModel.folded(): any
	return { Folded = true }
end

-- Standing still (BirdClient on the ground, the menu's bird on its perch): wings folded, a slow head bob, and a peck
-- that began `sincePeck` seconds ago (the caller times them, about every Config.Bird.PeckEvery).
function PigeonModel.idle(t: number, sincePeck: number): any
	local peck = if sincePeck < B.PeckSeconds then math.sin(sincePeck / B.PeckSeconds * math.pi) else 0
	return { Folded = true, HeadDown = 1.1 * peck, HeadForward = 0.3 * peck + 0.04 * math.sin(t * 2) }
end

function PigeonModel.flapping(t: number, seed: number?): any
	local phase = (t / B.FlapSeconds + (seed or 0)) % 1 * 2 * math.pi
	return { Raise = 0.25 + 0.85 * math.cos(phase), Sweep = 0.15 * math.sin(phase), Twist = 0.2 * math.sin(phase), Leg = 1.2 }
end

function PigeonModel.gliding(): any
	return { Raise = 0.1, Leg = 1.2 }
end

function PigeonModel.diving(): any
	return { Sweep = 1.15, Raise = 0.3, Twist = 0.3, Leg = 1.3, HeadDown = 0.2 }
end

return PigeonModel
