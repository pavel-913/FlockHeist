--!nonstrict
-- LeafService: hiding in leaves. A bird whose root is inside a Canopy box (CollectionService tag "Canopy",
-- on the forest pack's trees and hedges, see Architecture "How map art works") is in leaves.
--
--   InLeaves   player attribute, set here (server-checked every Config.Leaves.CheckSeconds) so every
--              script can read it. FlightClient slows the bird to Config.Flight.LeafSpeed; Hawk and
--              SeagullService skip it as a target; LabelClient keeps the leader's crown visible.
--   Effects    entering or leaving: a Rustle sound and a burst of leaf particles at that spot, made on
--              the server so everyone sees it.
-- Hawk also asks LeafService.inLeaves for its dive sweep: Canopy boxes are cover, like a roof.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local LeafService = {}

-- True if `point` is inside the box `cf` x `size`, grown by `margin` on every side.
function LeafService.insideBox(cf: CFrame, size: Vector3, point: Vector3, margin: number): boolean
	local l = cf:PointToObjectSpace(point)
	return math.abs(l.X) <= size.X / 2 + margin and math.abs(l.Y) <= size.Y / 2 + margin and math.abs(l.Z) <= size.Z / 2 + margin
end

do -- self-check: inside, outside, margin, rotation
	local turned = CFrame.new(10, 0, 0) * CFrame.Angles(0, math.rad(90), 0)
	assert(LeafService.insideBox(CFrame.new(), Vector3.new(4, 4, 4), Vector3.new(1.9, 0, 0), 0), "leaves: inside")
	assert(not LeafService.insideBox(CFrame.new(), Vector3.new(4, 4, 4), Vector3.new(2.5, 0, 0), 0), "leaves: outside")
	assert(LeafService.insideBox(CFrame.new(), Vector3.new(4, 4, 4), Vector3.new(2.5, 0, 0), 1), "leaves: margin")
	assert(LeafService.insideBox(turned, Vector3.new(10, 2, 2), Vector3.new(10, 0, 4), 0), "leaves: rotated")
end

-- True if `point` is in any Canopy box in the Workspace (the pack's own copies in ServerStorage do not count).
function LeafService.inLeaves(point: Vector3, margin: number?): boolean
	for _, box in CollectionService:GetTagged("Canopy") do
		if box:IsA("BasePart") and box:IsDescendantOf(Workspace) and LeafService.insideBox(box.CFrame, box.Size, point, margin or 0) then
			return true
		end
	end
	return false
end

local lastEffect: { [Player]: number } = {}

local function burst(at: Vector3)
	local tuning = Config.Leaves
	local holder = Instance.new("Part")
	holder.Name = "LeafBurst"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.one
	holder.CFrame = CFrame.new(at)
	local leaves = Instance.new("ParticleEmitter")
	leaves.Enabled = false
	leaves.Color = ColorSequence.new(tuning.LeafColor)
	leaves.Size = NumberSequence.new(tuning.LeafSize)
	leaves.Lifetime = NumberRange.new(tuning.BurstLifetime * 0.6, tuning.BurstLifetime)
	leaves.Speed = NumberRange.new(tuning.BurstSpeed * 0.5, tuning.BurstSpeed)
	leaves.SpreadAngle = Vector2.new(180, 180)
	leaves.Acceleration = Vector3.new(0, -Workspace.Gravity * 0.05, 0) -- leaves drift down
	leaves.Drag = 3
	leaves.Rotation = NumberRange.new(0, 360)
	leaves.RotSpeed = NumberRange.new(-180, 180)
	leaves.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0), NumberSequenceKeypoint.new(1, 1) })
	leaves.LightInfluence = 1
	leaves.Parent = holder
	holder.Parent = Workspace
	leaves:Emit(tuning.BurstCount)
	Sfx.play("Rustle", holder)
	Debris:AddItem(holder, 3)
end

local function check()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local inside = root ~= nil and LeafService.inLeaves(root.Position)
		if inside ~= (player:GetAttribute("InLeaves") == true) then
			player:SetAttribute("InLeaves", inside)
			if root and now - (lastEffect[player] or 0) >= Config.Leaves.EffectCooldown then
				lastEffect[player] = now
				burst(root.Position)
			end
		end
	end
end

function LeafService.init()
	local waited = 0
	RunService.Heartbeat:Connect(function(dt)
		waited += dt
		if waited >= Config.Leaves.CheckSeconds then
			waited = 0
			check()
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastEffect[player] = nil
	end)
end

return LeafService
