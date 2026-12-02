--!nonstrict
-- PigeonModel: the grey-box pigeon, built from simple parts (Config.Bird). One model for everything:
-- BirdService makes it the players' StarterCharacter; PigeonClient uses it, scaled down, for the flock.
--
--   build(character)   a Model at 1x. Root "HumanoidRootPart" is the only solid part, Config.Bird.BodySize.
--                      character = true adds the Humanoid; otherwise the root is anchored and nothing collides.
--   joints(model)      its Motor6Ds by name, for pose().
--   pose(joints, p, s) sets every joint's Transform from the pose table p (angles in radians, offsets in
--                      studs at 1x, s = the model's scale). Missing fields are 0. Call it every frame, before
--                      physics (RunService.PreSimulation), on the client: Transforms are local.
--
-- Joints: Hop (root -> Body: hops, splat drop), Neck (Body -> Head), WingL/WingR (shoulders), Tail, LegL/LegR.
-- Pose fields: Hop, Drop, HeadForward, HeadDown, Raise (wing up), Sweep (wing back), Twist (wing plate on edge),
-- Leg (both legs pitch, + = back), LegSwing (alternating), TailUp.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local B = Config.Bird
local C = B.Colors

local PigeonModel = {}

local function part(model: Model, name: string, size: Vector3, color: Color3, shape: string?): BasePart
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	if shape == "Ball" then
		p.Shape = Enum.PartType.Ball
	elseif shape == "Egg" then -- an ellipsoid the part's size
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = p
	end
	p.Parent = model
	return p
end

-- part1 hangs off part0: `at` is where the joint sits on part0, `offset` where part1's centre is from the joint.
local function motor(name: string, part0: BasePart, part1: BasePart, at: Vector3, offset: Vector3)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = part0
	m.Part1 = part1
	m.C0 = CFrame.new(at)
	m.C1 = CFrame.new(-offset)
	m.Parent = part1
	part1.CFrame = part0.CFrame * m.C0 * m.C1:Inverse()
end

local function weld(part0: BasePart, part1: BasePart, offset: Vector3)
	part1.CFrame = part0.CFrame * CFrame.new(offset)
	local w = Instance.new("WeldConstraint")
	w.Part0 = part0
	w.Part1 = part1
	w.Parent = part1
end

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

	local body = part(model, "PigeonBody", Vector3.new(1.9, 1.6, 2.8), C.Body, "Egg")
	motor("Hop", root, body, Vector3.zero, Vector3.zero)
	weld(body, part(model, "NeckFeathers", Vector3.new(1.2, 1.3, 1.2), C.Neck, "Egg"), Vector3.new(0, 0.55, -0.95))
	weld(body, part(model, "Collar", Vector3.new(1.35, 0.3, 1.35), C.Body, "Egg"), Vector3.new(0, 0.3, -0.95))

	local head = part(model, "Head", Vector3.one, C.Body, "Ball")
	motor("Neck", body, head, Vector3.new(0, 0.85, -1.1), Vector3.new(0, 0.3, -0.2))
	weld(head, part(model, "Beak", Vector3.new(0.28, 0.24, 0.55), C.Beak), Vector3.new(0, -0.08, -0.65))
	for _, side in { -1, 1 } do
		weld(head, part(model, "EyeRing", Vector3.one * 0.36, C.EyeRing, "Ball"), Vector3.new(side * 0.4, 0.12, -0.18))
		weld(head, part(model, "Eye", Vector3.one * 0.22, C.Eye, "Ball"), Vector3.new(side * 0.48, 0.12, -0.22))
	end

	-- Wings: plates hinged at the shoulder, reaching sideways (spread is the rest pose); two dark bars each.
	for _, side in { -1, 1 } do
		local wing = part(model, if side < 0 then "WingL" else "WingR", Vector3.new(2, 0.22, 1.5), C.Body, "Egg")
		motor(wing.Name, body, wing, Vector3.new(side * 0.8, 0.45, -0.4), Vector3.new(side * 1, 0, 0.35))
		for _, z in { 0.05, 0.4 } do
			weld(wing, part(model, "WingBar", Vector3.new(1.1, 0.26, 0.16), C.Bars), Vector3.new(-side * 0.35, 0, z))
		end
	end

	local tail = part(model, "Tail", Vector3.new(1, 0.18, 1.2), C.Body)
	motor("Tail", body, tail, Vector3.new(0, 0.15, 1.2), Vector3.new(0, 0, 0.6))
	weld(tail, part(model, "TailBand", Vector3.new(1.02, 0.2, 0.3), C.Bars), Vector3.new(0, 0, 0.45))

	local legLength = B.HipHeight + 0.2 -- the hip sits 0.2 inside the body's bottom
	for _, side in { -1, 1 } do
		local leg = part(model, if side < 0 then "LegL" else "LegR", Vector3.new(0.16, legLength, 0.16), C.Beak)
		motor(leg.Name, body, leg, Vector3.new(side * 0.4, -B.BodySize.Y / 2 + 0.2, 0.1), Vector3.new(0, -legLength / 2, 0))
		weld(leg, part(model, "Foot", Vector3.new(0.45, 0.1, 0.55), C.Beak), Vector3.new(0, -legLength / 2 + 0.05, -0.15))
	end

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

function PigeonModel.pose(j: { [string]: Motor6D }, p, s: number)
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
	return { Sweep = 1.45, Raise = -0.15, Twist = 1.3 }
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
