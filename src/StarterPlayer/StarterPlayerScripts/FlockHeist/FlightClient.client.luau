--!nonstrict
-- Flock Heist: flight controller, the action buttons, stamina ring and grab/drop.
-- (Score, Upgrades, Lock, toasts and the feed are HudClient's.) Buttons from UIStyle.
--
-- Two schemes, Config.Flight.Scheme (Studio: Config.FlyLook.SwapKey swaps them mid-session):
-- Look (fly where you look)
--   Space / Flap button   ground: tap hops, hold (or tap again mid-hop) takes off; air: one flap per tap
--   W / move stick        fly where the camera faces: look up to climb, down to dive
--   mouse                 aims (cursor locked to centre, walking too, unless a menu is open; Left Alt frees it)
--   Left Shift / L2 / Boost button   Boost mode (Config.Flight.StaminaMode): hold to fly faster, spending the tank
-- Classic
--   Space / Flap button   flap (hold to keep flapping). On the ground as Look: tap hops, hold takes off.
--   Move stick / WASD     steer, relative to the camera
--   Left Ctrl / C / Dive  dive (hold)
-- Both
--   E / Grab-Drop button  grab what is in reach, or drop what you carry (hold for a rival's trophy)
--   Q / Squawk            squawk (distracts humans)
--   R / Peck              peck
--
-- Model: once airborne the bird always glides (slow fall). Flaps add height; diving trades height for speed.
-- Climb mode: flaps and climbs cost stamina. Boost mode: they are free (climbs slower), stamina is the boost tank.
-- The server only sees the resulting motion, because the client owns its own character.

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local remotes = sharedFolder:WaitForChild("Remotes")
local F = Config.Flight
local LK = Config.FlyLook
local BO = Config.Boost
local lookMode = F.Scheme == "Look"
-- Stamina is a boost tank (Config.Boost) instead of paying for climbs; Look scheme only, so check lookMode too.
local boostMode = F.StaminaMode == "Boost"

local player = Players.LocalPlayer

local bird = {
	Character = nil :: Model?,
	Humanoid = nil :: Humanoid?,
	Root = nil :: BasePart?,
	Mover = nil :: LinearVelocity?,
	Aligner = nil :: AlignOrientation?,
	Flying = false,
	Diving = false,
	Velocity = Vector3.zero,
	Facing = Vector3.new(0, 0, -1),
	Stamina = F.StaminaMax,
	LastFlap = 0,
	SpinUntil = 0, -- after a swat: tumbling, the aligner lets go until this time
	Wind = nil :: ParticleEmitter?,
	FovBoosted = false,
	JumpWas = false, -- Look: Space's state last frame, so a flap needs a fresh press
	Roll = 0, -- Look: current bank (radians)
	Tired = false, -- Look: stamina ran out and has not recovered to FlyLook.TiredRecoverShare yet
	CamPos = nil :: Vector3?, -- Look: the camera spring's point and speed
	CamVel = Vector3.zero,
	MouseLocked = false,
	CursorFree = false, -- Look, PC: the player unlocked the camera with FlyLook.CursorKey
	StunUntil = 0, -- flew into a wall: stunned and falling until this os.clock()
	SplatUntil = 0, -- hit the ground while stunned: lying flat until this os.clock() (Config.Flight.SplatSeconds)
	Feathers = nil :: ParticleEmitter?, -- the splat's feather puff
	Stars = nil :: ParticleEmitter?, -- the splat's dizzy stars
	-- Boost mode (Config.Boost): the tank is Stamina.
	BoostHeld = false, -- Shift, L2 or the Boost button is down
	Boosting = false, -- boost is actually being spent this frame
	BoostLocked = false, -- ran dry: no boost until the tank is back to Boost.RecoverShare
	BoostSpentAt = -math.huge, -- os.clock() of the last boost; the tank refills Boost.RegenDelay after it
}

local baseFov = Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView or 70

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
-- Walls for Config.Impact: the same filter, but only solid parts (no trigger zones or prompt holders).
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true

local function refreshRayFilter()
	local ignore: { Instance } = {}
	if bird.Character then
		table.insert(ignore, bird.Character)
	end
	-- Cargo hangs right under the bird, so it must never count as ground.
	local world = Workspace:FindFirstChild("FlockHeist")
	local loot = world and world:FindFirstChild("Loot")
	if loot then
		table.insert(ignore, loot)
	end
	rayParams.FilterDescendantsInstances = ignore
	wallParams.FilterDescendantsInstances = ignore
end

local function isDizzy(): boolean
	-- The server's swat dizziness, or this client's own stun from flying into a wall (Config.Impact) and its splat.
	return (player:GetAttribute("DizzyUntil") or 0) > Workspace:GetServerTimeNow() or os.clock() < math.max(bird.StunUntil, bird.SplatUntil)
end

local function carrySpeed(): number
	return player:GetAttribute("CarrySpeed") or 1
end

-- The bird's size (Config.Admin.BirdScales, set on the character by AdminService).
local function birdScale(): number
	return if bird.Character then bird.Character:GetScale() else 1
end

-- Stat ladder levels, set by the server's StatService.
local function statLevel(stat: string): number
	return player:GetAttribute(stat .. "Level") or 1
end

local function staminaMax(): number
	return F.StaminaMax + (statLevel("Stamina") - 1) * Config.Stats.Stamina.PerLevel + (Config.skill(player, "Explorer1") or 0)
end

-- Espresso (WildPigeons growth mode): the server sets EspressoUntil when a cup is grabbed.
local function onEspresso(): boolean
	return (player:GetAttribute("EspressoUntil") or 0) > Workspace:GetServerTimeNow()
end

-- In leaves (LeafService sets InLeaves on the server): flight is slowed to Config.Flight.LeafSpeed.
local function inLeaves(): boolean
	return player:GetAttribute("InLeaves") == true
end

-- The snack power running now (its Config.Powers.ByFood entry), or an empty table: the server sets Power/PowerEndsAt.
local NO_POWER = {}
local function power()
	if (player:GetAttribute("PowerEndsAt") or 0) <= Workspace:GetServerTimeNow() then
		return NO_POWER
	end
	return Config.powerDef(player:GetAttribute("Power")) or NO_POWER
end

local function speedBonus(): number
	local espresso = if onEspresso() then Config.Growth.EspressoSpeed else 1
	local leaves = if inLeaves() then Config.skill(player, "Explorer2") or F.LeafSpeed else 1
	return (1 + (statLevel("Speed") - 1) * Config.Stats.Speed.PerLevel) * espresso * leaves * (power().SpeedScale or 1)
end

-- Espresso jitter: a small fast wobble on the body while it lasts.
local function jitter(): CFrame
	if not onEspresso() then
		return CFrame.identity
	end
	local t = os.clock() * Config.Growth.JitterRate
	local amount = math.rad(Config.Growth.JitterDegrees)
	return CFrame.Angles(0, math.sin(t * 1.7) * amount * 0.5, math.sin(t) * amount)
end

-- HUD: action buttons, stamina ring, grab and drop -------------------------
-- The information layer (score, Upgrades, Lock, toasts, feed, timer) is HudClient's.

local C = UIStyle.Colors
local H = Config.Hud
local L = Config.Labels
local S_CHIP = UIStyle.Size.ChipOpacity
local touch = UIStyle.isTouch()
-- A laptop with a touch screen (or the Studio device emulator) can switch: the buttons follow every frame.
pcall(function()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		touch = UIStyle.isTouch()
	end)
end)

-- The HUD root and its one UIScale belong to HudClient; the buttons live in it too.
local gui = player:WaitForChild("PlayerGui"):WaitForChild("FlockHeistHud")

-- No edge pointers: the compass (MatchClient) shows everything. FlightClient publishes two targets for it as
-- local attributes on the LocalPlayer, nil when there is none:
--   HintTarget   (Vector3) the nearest food you can lift, in the guide's first step
--   NoseTarget   (Vector3) Explorer "Treasure nose": the nearest Shiny-or-better item nobody holds

-- Stamina arc beside the bird (Config.Hud.StaminaArc*, offset to its side): short segments along an arc on the
-- bird's right that read as one thin line, filling from the bottom. Always shown; red when low (and, in Boost mode,
-- while boost is locked).
local ARC_SEGMENTS = H.StaminaArcSegments
local staminaArc = Instance.new("BillboardGui")
staminaArc.Name = "StaminaArc"
staminaArc.Size = UDim2.fromOffset(H.StaminaArc, H.StaminaArc)
staminaArc.StudsOffset = H.StaminaOffset
staminaArc.AlwaysOnTop = false -- nothing shows through walls but the threat icon and the own-nest pointer
staminaArc.Enabled = false
staminaArc.ResetOnSpawn = false -- built once: a respawn (menu to match) would delete it, and nothing rebuilds it
local arcSegments = {}
do
	local radius = (H.StaminaArc - H.StaminaArcThickness) / 2
	local span = H.StaminaArcDegrees
	local length = 2 * math.pi * radius * span / 360 / ARC_SEGMENTS * 0.8 -- a small gap between segments
	for index = 1, ARC_SEGMENTS do
		-- Degrees clockwise from the top: 90 is the bird's side; segment 1 is the bottom end.
		local angle = 90 + span / 2 - (index - 0.5) * span / ARC_SEGMENTS
		local a = math.rad(angle)
		local segment = Instance.new("Frame")
		segment.Size = UDim2.fromOffset(H.StaminaArcThickness, length)
		segment.AnchorPoint = Vector2.new(0.5, 0.5)
		segment.Position = UDim2.new(0.5, math.sin(a) * radius, 0.5, -math.cos(a) * radius)
		segment.Rotation = angle - 90 -- along the arc
		segment.BorderSizePixel = 0
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = segment
		segment.Parent = staminaArc
		arcSegments[index] = segment
	end
end
staminaArc.Parent = player:WaitForChild("PlayerGui")

-- Flight -------------------------------------------------------------------

local function startFlying()
	local root, humanoid = bird.Root, bird.Humanoid
	if not root or not humanoid or not bird.Mover or not bird.Aligner then
		return
	end
	bird.Flying = true
	bird.SplatUntil = 0 -- a swat can throw a splatted bird back into the air
	if bird.Stars then
		bird.Stars.Enabled = false
	end
	local current = root.AssemblyLinearVelocity
	bird.Velocity = Vector3.new(current.X, 0, current.Z)
	humanoid.PlatformStand = true
	-- Physics state: the Humanoid stops applying its own forces, so only our movers fly the bird.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- Space only flaps while airborne
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	bird.Mover.VectorVelocity = bird.Velocity
	bird.Mover.Enabled = true
	bird.Aligner.Enabled = true
	refreshRayFilter()
end

local function stopFlying()
	bird.Flying = false
	bird.Velocity = Vector3.zero
	if bird.Mover then
		bird.Mover.Enabled = false
	end
	if bird.Aligner then
		bird.Aligner.Enabled = false
	end
	local humanoid = bird.Humanoid
	if humanoid and humanoid.Health > 0 then
		humanoid.PlatformStand = false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

-- Flight input in the air (flap, dive, boost): ControlAt for the guide's flap hint, and once per session the analytics
-- funnel's "took control in the air".
local controlSent = false
local function tookControl()
	if not bird.Flying then
		return
	end
	player:SetAttribute("ControlAt", os.clock()) -- local: GuideClient reads it
	if not controlSent then
		controlSent = true
		remotes:WaitForChild("Analytics"):FireServer("Control")
	end
end

-- A first-timer's mid-heist start (FirstMinute sets AirStart): put the bird there, gliding toward its nest.
local function applyAirStart()
	local cframe = player:GetAttribute("AirStart")
	local character = bird.Character
	if typeof(cframe) ~= "CFrame" or not character or bird.AirStarted == character or not bird.Mover then
		return
	end
	bird.AirStarted = character
	character:PivotTo(cframe)
	player:SetAttribute("AirStartAt", os.clock()) -- local: GuideClient's flap hint
	startFlying()
	bird.Velocity = cframe.LookVector * LK.GlideSpeed
	bird.Mover.VectorVelocity = bird.Velocity
end
player:GetAttributeChangedSignal("AirStart"):Connect(applyAirStart)

local function flap()
	local root, humanoid = bird.Root, bird.Humanoid
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	local cooldown = if lookMode then LK.FlapCooldown else F.FlapCooldown
	local free = boostMode and lookMode -- Boost mode: flaps and climbs cost nothing; the tank is for speed
	local cost = if free then 0 elseif lookMode then LK.FlapCost else F.FlapCost
	tookControl()
	if now - bird.LastFlap < cooldown then
		return
	end
	if isDizzy() or bird.Stamina < cost or (lookMode and not free and bird.Tired) then
		return
	end
	bird.LastFlap = now
	bird.Stamina -= cost
	Sfx.play("Flap", root)
	if not bird.Flying then
		startFlying()
	end
	if lookMode then
		-- One burst up and forward; momentum (stepLook) carries it off.
		local strength = LK.FlapHeavyShare + (1 - LK.FlapHeavyShare) * carrySpeed()
		bird.Velocity += (Vector3.yAxis * LK.FlapUp + bird.Facing * LK.FlapForward) * strength
		return
	end
	-- Heavy cargo makes every flap weaker, so a barely-lifted cake climbs slowly.
	local power = F.FlapImpulse * (0.55 + 0.45 * carrySpeed())
	bird.Velocity = Vector3.new(bird.Velocity.X, power, bird.Velocity.Z)
end

-- Flying into a wall (Config.Impact): a sphere the bird's size is swept one frame ahead along its velocity.
-- A hit fast enough, on a surface that is not a floor, stuns the bird: it bounces off and tumbles down.
local function checkImpact(root: BasePart, dt: number)
	local I = Config.Impact
	local velocity = bird.Velocity
	local speed = velocity.Magnitude
	if speed < I.MinSpeed or isDizzy() then
		return
	end
	local radius = I.Radius * birdScale()
	local hit = Workspace:Spherecast(root.Position, radius, velocity.Unit * (speed * dt + radius), wallParams)
	if not hit or hit.Normal.Y > I.MaxNormalY then
		return
	end
	local into = -velocity:Dot(hit.Normal)
	if into < I.MinSpeed then
		return -- a glancing scrape along the wall
	end
	bird.StunUntil = os.clock() + I.StunSeconds
	local along = velocity + hit.Normal * into -- what is left of the motion along the wall
	bird.Velocity = Vector3.new(along.X * I.KeepSpeed, math.min(along.Y, 0), along.Z * I.KeepSpeed) + hit.Normal * into * I.Bounce
	bird.LastFlap = os.clock() -- counts as airborne: no instant landing at the foot of the wall
	bird.SpinUntil = bird.StunUntil
	if bird.Aligner then
		bird.Aligner.Enabled = false
	end
	local axis = hit.Normal:Cross(Vector3.yAxis)
	root.AssemblyAngularVelocity = (if axis.Magnitude > 0.1 then axis.Unit else Vector3.xAxis) * I.SpinSpeed -- tumble backwards off the wall
	Sfx.play("Dizzy", root)
	if player:GetAttribute("Carrying") then
		remotes:WaitForChild("Drop"):FireServer("Crash") -- the bump knocks the loot loose (Grip does not apply, as for a peck)
	end
end

-- Crash landing: still stunned from a wall when the ground comes. The bird drops flat on its belly (the
-- aligner holds it there, PlatformStand keeps the Humanoid out of it) with a feather puff and dizzy stars;
-- step() hops it up after Config.Flight.SplatSeconds.
local function splat(root: BasePart)
	bird.Flying = false
	bird.Velocity = Vector3.zero
	bird.StunUntil = 0
	bird.SpinUntil = 0
	bird.SplatUntil = os.clock() + F.SplatSeconds
	if bird.Mover then
		bird.Mover.Enabled = false -- plain gravity puts it on the ground
	end
	if bird.Aligner then
		bird.Aligner.CFrame = CFrame.lookAt(Vector3.zero, bird.Facing) -- level: the pigeon lies on its belly (BirdClient poses the splat)
		bird.Aligner.Enabled = true
	end
	root.AssemblyAngularVelocity = Vector3.zero
	if bird.Feathers and bird.Stars then
		bird.Stars.Parent.Position = Vector3.new(0, F.SplatStarHeight * birdScale(), 0)
		bird.Feathers:Emit(F.SplatFeathers)
		bird.Stars.Enabled = true
	end
end

-- Land when sinking onto something solid.
local function tryLanding(root: BasePart, vertical: number)
	if vertical <= 0 and os.clock() - bird.LastFlap > 0.25 then
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -F.LandCheckDistance * birdScale(), 0), rayParams)
		if hit and os.clock() < bird.StunUntil then
			splat(root)
		elseif hit then
			stopFlying()
		end
	end
end

-- Boost mode: one frame of the tank (Config.Boost). Drains while boosting; refills at `regen` per second once
-- Boost.RegenDelay has passed since the last boost; running dry locks boost until Boost.RecoverShare.
local function stepTank(dt: number, boosting: boolean, regen: number)
	local now = os.clock()
	if boosting then
		bird.Stamina = math.max(0, bird.Stamina - BO.Drain * dt)
		bird.BoostSpentAt = now
		bird.BoostLocked = bird.Stamina <= 0
	elseif now - bird.BoostSpentAt >= BO.RegenDelay then
		bird.Stamina = math.min(staminaMax(), bird.Stamina + regen * dt)
	end
	if bird.BoostLocked and bird.Stamina >= staminaMax() * BO.RecoverShare then
		bird.BoostLocked = false
	end
	bird.Boosting = boosting
	bird.Tired = false -- Boost mode has no tired state: climbing is free
end

-- Look scheme: one frame of flight (Config.FlyLook). The path eases toward where the camera aims; speed has
-- momentum (diving gains, climbing spends); with no input the bird settles into a slow sinking glide.
local function stepLook(dt: number, humanoid: Humanoid, root: BasePart, mover: LinearVelocity, aligner: AlignOrientation)
	local dizzy = isDizzy()
	local carry = carrySpeed()
	local cruise = LK.CruiseSpeed * carry * speedBonus()
	local camera = Workspace.CurrentCamera
	local vel = bird.Velocity
	local heading = if vel.Magnitude > 1 then vel.Unit else bird.Facing
	local wish = if dizzy then Vector3.zero else humanoid.MoveDirection
	local steering = wish.Magnitude > 0.05 and camera ~= nil
	-- Boost mode: held, steering, not stunned, dashing or in leaves, and the tank not dry or locked.
	local boost = boostMode
	local dashing = os.clock() < (bird.DashUntil or 0)
	local boosting = boost and bird.BoostHeld and steering and not dashing and not inLeaves() and not bird.BoostLocked and bird.Stamina > 0 and not power().NoBoost
	local fall = (power().FallScale or 1) * (sharedFolder:GetAttribute("DecreeFallScale") or 1) -- the bubble and the Low gravity decree sink slower

	if steering then
		-- MoveDirection is flat and camera-relative: split it into forward and sideways, then tilt forward to the camera's pitch.
		local cameraLook = camera.CFrame.LookVector
		local flatLook = Vector3.new(cameraLook.X, 0, cameraLook.Z)
		flatLook = if flatLook.Magnitude > 1e-3 then flatLook.Unit else bird.Facing
		-- The camera sits above the bird looking down at it, so aim a little above its centre line.
		local lookPitch = math.clamp(math.asin(math.clamp(cameraLook.Y, -1, 1)) + math.rad(LK.AimPitchOffsetDegrees), -math.pi / 2, math.pi / 2)
		local look = flatLook * math.cos(lookPitch) + Vector3.yAxis * math.sin(lookPitch)
		local right = flatLook:Cross(Vector3.yAxis)
		local aim = look * wish:Dot(flatLook) + right * wish:Dot(right)
		aim = if aim.Magnitude > 1e-3 then aim.Unit else heading
		-- Pitch limits: cargo lowers the climb, no stamina forbids it, the ground levels a dive into a skim.
		local maxClimb = if bird.Tired and not boost then -math.rad(LK.TiredGlideDegrees) else math.rad(LK.MaxClimbDegrees) * carry
		local minPitch = -math.rad(LK.MaxDiveDegrees)
		-- The skim zone grows with sink speed, so a fast dive starts levelling out in time.
		local skimRange = math.max(LK.SkimHeight, -vel.Y * LK.SkimSeconds)
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -skimRange, 0), rayParams)
		if hit then
			minPitch *= math.clamp((root.Position.Y - hit.Position.Y) / skimRange, LK.SkimMinShare, 1)
		end
		local pitch = math.clamp(math.asin(math.clamp(aim.Y, -1, 1)), minPitch, math.max(minPitch, maxClimb))
		local flat = Vector3.new(aim.X, 0, aim.Z)
		flat = if flat.Magnitude > 1e-3 then flat.Unit else bird.Facing
		aim = flat * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)
		heading = heading:Lerp(aim, 1 - math.exp(-LK.TurnRate * (power().TurnScale or 1) * dt))
		heading = if heading.Magnitude > 1e-3 then heading.Unit else aim
		-- Near the ground the path itself pulls up to the skim limit, faster than an ordinary turn.
		if heading.Y < math.sin(minPitch) then
			local level = Vector3.new(heading.X, 0, heading.Z)
			level = if level.Magnitude > 1e-3 then level.Unit else flat
			heading = heading:Lerp(level * math.cos(minPitch) + Vector3.yAxis * math.sin(minPitch), 1 - math.exp(-LK.SkimPullRate * dt)).Unit
		end

		-- Momentum: descending adds speed, climbing spends it; the wings push back toward cruise.
		-- Boost mode: climbs aim lower than cruise (Config.climbSpeedShare); boosting raises the aim (Config.boostTarget).
		local target = cruise
		local accel = LK.Acceleration
		if boost then
			target = cruise * Config.climbSpeedShare(math.asin(math.clamp(heading.Y, -1, 1)), maxClimb)
			if boosting then
				target = Config.boostTarget(target, carry)
				accel = BO.Acceleration
			end
		end
		local before = vel.Magnitude
		local speed = before - heading.Y * LK.SlopeGravity * dt
		speed = if speed < target then math.min(target, speed + accel * dt) else math.max(target, speed - LK.Drag * dt)
		-- Gains stop at MaxSpeed; a bird already faster (cargo just grabbed) bleeds down instead of snapping.
		speed = math.min(speed, math.max(LK.MaxSpeed * carry * speedBonus(), math.min(before, speed)))
		if inLeaves() then
			speed = math.min(speed, cruise) -- leaves brake at once: no diving or coasting through them
		end
		vel = heading * speed
		-- Climb mode: climbing on wing power costs stamina; climbing on spare dive speed is free.
		if not boost and vel.Y > 0 and speed <= cruise + 0.5 then
			bird.Stamina = math.max(0, bird.Stamina - vel.Y * LK.ClimbDrain * dt)
		end
	elseif dizzy then
		-- Swatted or stunned: fall like Classic (gravity, capped sink) while sideways speed dies away.
		local ease = math.exp(-LK.GlideEase * dt)
		vel = Vector3.new(vel.X * ease, math.max(vel.Y - F.Gravity * dt, -F.DizzySinkSpeed * fall), vel.Z * ease)
	else
		local flat = Vector3.new(heading.X, 0, heading.Z)
		flat = if flat.Magnitude > 1e-3 then flat.Unit else bird.Facing
		vel = vel:Lerp(flat * LK.GlideSpeed * carry - Vector3.yAxis * LK.GlideSinkSpeed * fall, 1 - math.exp(-LK.GlideEase * dt))
	end
	if boost then
		stepTank(dt, boosting, BO.RegenAir)
	else
		if not steering or vel.Y < -1 then
			bird.Stamina = math.min(staminaMax(), bird.Stamina + LK.StaminaRegenAir * dt)
		end
		-- Out of stamina: no climbing until it is back to TiredRecoverShare, so the bird cannot dribble upward on scraps.
		if bird.Stamina <= 0 then
			bird.Tired = true
		elseif bird.Stamina >= staminaMax() * LK.TiredRecoverShare then
			bird.Tired = false
		end
	end

	if os.clock() < (bird.DashUntil or 0) then
		vel = bird.DashDir * Config.Combat.DashSpeed + Vector3.new(0, vel.Y, 0) -- the peck dash
	end
	if root.Position.Y > F.MaxAltitude and vel.Y > 0 then
		vel = Vector3.new(vel.X, 0, vel.Z)
	end
	bird.Velocity = vel
	mover.VectorVelocity = vel

	-- Body: face the flat travel direction, bank into turns, pitch with the climb or dive.
	local flatVel = Vector3.new(vel.X, 0, vel.Z)
	local before = bird.Facing
	if flatVel.Magnitude > 2 then
		bird.Facing = flatVel.Unit
	end
	local turnRate = math.asin(math.clamp(before:Cross(bird.Facing).Y, -1, 1)) / math.max(dt, 1e-3) -- rad/s, + = left
	local roll = math.clamp(turnRate * LK.BankPerTurnRate, -1, 1) * math.rad(LK.BankMaxDegrees)
	bird.Roll += (roll - bird.Roll) * (1 - math.exp(-LK.BankEase * dt))
	local climb = if vel.Magnitude > 1 then math.asin(math.clamp(vel.Unit.Y, -1, 1)) else 0
	local lean = math.rad(LK.LeanDegrees) * math.clamp(flatVel.Magnitude / LK.CruiseSpeed, 0, 1)
	if os.clock() < (bird.WindupUntil or 0) then
		lean = -math.rad(Config.Combat.WindupLeanDegrees) -- the peck tell: lean back
	end
	aligner.CFrame = CFrame.lookAt(Vector3.zero, bird.Facing) * CFrame.Angles(climb * LK.BodyPitchShare - lean, 0, 0) * CFrame.Angles(0, 0, bird.Roll) * jitter()
	aligner.Enabled = os.clock() >= bird.SpinUntil -- free to tumble right after a swat

	tryLanding(root, vel.Y)
end

local function step(dt: number)
	local root, humanoid = bird.Root, bird.Humanoid
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	if bird.SplatUntil > 0 and not bird.Flying then
		if os.clock() < bird.SplatUntil then
			if humanoid:GetState() ~= Enum.HumanoidStateType.Physics then
				humanoid:ChangeState(Enum.HumanoidStateType.Physics) -- stays down: no walking off
			end
		else
			bird.SplatUntil = 0
			if bird.Stars then
				bird.Stars.Enabled = false
			end
			stopFlying() -- stands it up and hands control back
			root.AssemblyLinearVelocity = Vector3.new(0, F.SplatHopSpeed, 0)
		end
	end

	if not bird.Flying then
		if boostMode and lookMode then
			stepTank(dt, false, F.StaminaRegenGround) -- no boost on the ground; the tank refills after Boost.RegenDelay
		else
			bird.Stamina = math.min(staminaMax(), bird.Stamina + F.StaminaRegenGround * dt)
			if bird.Stamina >= staminaMax() * LK.TiredRecoverShare then
				bird.Tired = false -- rested on the ground; stepLook only clears it in the air, and flap() refuses while Tired
			end
		end
		-- Space / Flap on the ground: a tap hops; holding it, or pressing again mid-hop, takes off (flap()).
		local held = humanoid.Jump or bird.FlapHeld == true
		local now = os.clock()
		if bird.SplatUntil > 0 or isDizzy() then
			bird.PressAt = nil
		elseif held and not bird.JumpWas then
			if humanoid.FloorMaterial == Enum.Material.Air then
				flap() -- already in the air (mid-hop or falling): take off
			else
				bird.PressAt = now
				local v = root.AssemblyLinearVelocity
				root.AssemblyLinearVelocity = Vector3.new(v.X, math.sqrt(2 * Workspace.Gravity * F.HopHeight), v.Z)
			end
		elseif held and bird.PressAt and now - bird.PressAt >= F.HopHoldSeconds then
			bird.PressAt = nil
			flap()
		end
		if not held then
			bird.PressAt = nil
		end
		bird.JumpWas = held
		return
	end

	-- The default controller can knock us out of Physics; put it back every frame.
	if humanoid:GetState() ~= Enum.HumanoidStateType.Physics then
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end

	checkImpact(root, dt)

	local mover, aligner = bird.Mover, bird.Aligner
	if lookMode then
		-- One flap per press: Humanoid.Jump stays true while Space is held, so act on its rising edge.
		if humanoid.Jump and not bird.JumpWas then
			flap()
		end
		bird.JumpWas = humanoid.Jump
		if mover and aligner then
			stepLook(dt, humanoid, root, mover, aligner)
		end
		return
	end

	-- Hold to keep flapping: JumpRequest stops repeating in Physics, but Humanoid.Jump stays true while held.
	if humanoid.Jump or bird.FlapHeld then
		flap()
	end

	if not mover or not aligner then
		return
	end

	local dizzy = isDizzy()
	local diving = bird.Diving and not dizzy

	-- Steering: MoveDirection is stick/WASD already turned camera-relative by the default controls.
	-- (The new PlayerModule in StarterPlayer has no GetControls, so we do not require it.)
	local wish = if dizzy then Vector3.zero else humanoid.MoveDirection
	if wish.Magnitude > 1 then
		wish = wish.Unit
	end

	local topSpeed = (if diving then F.DiveSpeed else F.CruiseSpeed) * carrySpeed() * speedBonus()
	local horizontal = Vector3.new(bird.Velocity.X, 0, bird.Velocity.Z)
	horizontal = horizontal:Lerp(wish * topSpeed, 1 - math.exp(-F.Acceleration * dt))
	if os.clock() < (bird.DashUntil or 0) then
		horizontal = bird.DashDir * Config.Combat.DashSpeed -- the peck dash
	end

	local sink = (if dizzy then F.DizzySinkSpeed elseif diving then F.DiveSinkSpeed else F.GlideSinkSpeed) * (if diving then 1 else (power().FallScale or 1) * (sharedFolder:GetAttribute("DecreeFallScale") or 1)) -- a dive stays a dive
	local vertical = math.max(bird.Velocity.Y - F.Gravity * dt, -sink)
	if root.Position.Y > F.MaxAltitude then
		vertical = math.min(vertical, 0)
	end

	bird.Velocity = Vector3.new(horizontal.X, vertical, horizontal.Z)
	mover.VectorVelocity = bird.Velocity

	if horizontal.Magnitude > 2 then
		bird.Facing = horizontal.Unit
	end
	local lean = math.rad(F.LeanDegrees) * math.clamp(horizontal.Magnitude / F.CruiseSpeed, 0, 1)
	if os.clock() < (bird.WindupUntil or 0) then
		lean = -math.rad(Config.Combat.WindupLeanDegrees) -- the peck tell: lean back
	end
	aligner.CFrame = CFrame.lookAt(Vector3.zero, bird.Facing) * CFrame.Angles(-lean, 0, 0) * jitter()
	aligner.Enabled = os.clock() >= bird.SpinUntil -- free to tumble right after a swat

	bird.Stamina = math.min(staminaMax(), bird.Stamina + F.StaminaRegenGlide * dt)

	tryLanding(root, vertical)
end

-- Character lifecycle ------------------------------------------------------

local function onCharacter(character: Model)
	bird.Flying = false
	bird.Velocity = Vector3.zero
	bird.Stamina = staminaMax()
	bird.Tired = false
	bird.BoostLocked = false
	bird.BoostSpentAt = -math.huge
	bird.StunUntil = 0
	bird.Character = character

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	bird.Humanoid = humanoid
	bird.Root = root
	-- No jumping: flight starts with a flap. Jump height 0 also hides Roblox's own jump button on phones,
	-- whose spot the Flap button takes.
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 0
	staminaArc.Adornee = root

	local attachment = Instance.new("Attachment")
	attachment.Name = "FlightAttachment"
	attachment.Parent = root

	local mover = Instance.new("LinearVelocity")
	mover.Name = "FlightMover"
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	mover.MaxForce = 1e6
	mover.VectorVelocity = Vector3.zero
	mover.Enabled = false
	mover.Parent = root
	bird.Mover = mover

	local aligner = Instance.new("AlignOrientation")
	aligner.Name = "FlightAligner"
	aligner.Mode = Enum.OrientationAlignmentMode.OneAttachment
	aligner.Attachment0 = attachment
	aligner.MaxTorque = 1e6
	aligner.Responsiveness = F.TurnResponsiveness
	aligner.Enabled = false
	aligner.Parent = root
	bird.Aligner = aligner

	-- Faint wind streaks that trail behind at speed.
	local wind = Instance.new("ParticleEmitter")
	wind.Name = "Wind"
	wind.Rate = 30
	wind.Lifetime = NumberRange.new(0.25, 0.4)
	wind.Speed = NumberRange.new(0)
	wind.SpreadAngle = Vector2.new(180, 180)
	wind.Size = NumberSequence.new(0.12, 0)
	wind.Transparency = NumberSequence.new(0.6, 1)
	wind.LightEmission = 0.3
	wind.Enabled = false
	wind.Parent = attachment
	bird.Wind = wind
	bird.SpinUntil = 0
	bird.SplatUntil = 0

	-- Crash landing (splat): a puff of feathers, and dizzy stars over the head while it lies flat.
	local feathers = Instance.new("ParticleEmitter")
	feathers.Name = "SplatFeathers"
	feathers.Rate = 0 -- only the puff, via Emit
	feathers.Lifetime = NumberRange.new(0.6, 1.2)
	feathers.Speed = NumberRange.new(4, 9)
	feathers.SpreadAngle = Vector2.new(180, 180)
	feathers.Drag = 3
	feathers.Acceleration = Vector3.new(0, -4, 0) -- drift down slowly, like WildPigeons' feather burst
	feathers.RotSpeed = NumberRange.new(-200, 200)
	feathers.Size = NumberSequence.new(0.35, 0.2)
	feathers.Color = ColorSequence.new(Color3.fromRGB(235, 235, 240), Color3.fromRGB(140, 145, 155))
	feathers.Parent = attachment
	bird.Feathers = feathers
	local starPoint = Instance.new("Attachment")
	starPoint.Name = "SplatStars"
	starPoint.Position = Vector3.new(0, F.SplatStarHeight, 0)
	starPoint.Parent = root
	local stars = Instance.new("ParticleEmitter")
	stars.Texture = UIStyle.Icons.Star
	stars.Rate = F.SplatStarRate
	stars.Lifetime = NumberRange.new(0.5, 0.7)
	stars.Speed = NumberRange.new(1.5, 2.5)
	stars.SpreadAngle = Vector2.new(180, 20) -- out sideways in a ring round the head
	stars.RotSpeed = NumberRange.new(-180, 180)
	stars.Size = NumberSequence.new(0.5, 0.2)
	stars.LightEmission = 0.4
	stars.Enabled = false
	stars.Parent = starPoint
	bird.Stars = stars

	task.defer(applyAirStart) -- the server may have set AirStart before this character reached the client
	refreshRayFilter()

	humanoid.Died:Connect(function()
		bird.Flying = false
		mover.Enabled = false
		aligner.Enabled = false
	end)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end

-- Analytics: this device's type, once (the server keeps it for the match-end event). No other data is sent.
do
	local device = "PC"
	if game:GetService("GuiService"):IsTenFootInterface() then
		device = "Console"
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		local size = Workspace.CurrentCamera.ViewportSize
		device = if math.min(size.X, size.Y) >= Config.Analytics.TabletMinSide then "Tablet" else "Phone"
	end
	remotes:WaitForChild("Analytics"):FireServer("Device", device)
end

-- Input --------------------------------------------------------------------

-- JumpRequest covers Space and gamepad A; the Flap button sets FlapHeld while pressed.
-- On the ground step() reads them instead: a tap hops, a hold takes off.
UserInputService.JumpRequest:Connect(function()
	if bird.Flying then
		flap()
	end
end)

local function setDiving(on: boolean)
	bird.Diving = on and not lookMode -- Look has no dive key: diving is looking down
	if bird.Diving then
		tookControl()
	end
end

ContextActionService:BindAction("FlockDive", function(_name, inputState)
	setDiving(inputState == Enum.UserInputState.Begin)
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB)

-- Boost mode: hold Left Shift or L2 (the phone's Boost button below). stepLook decides whether it is spent.
if boostMode then
	ContextActionService:BindAction("FlockBoost", function(_name, inputState)
		bird.BoostHeld = inputState == Enum.UserInputState.Begin
		if bird.BoostHeld then
			tookControl()
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL2)
end

local lastSquawk = 0
local function squawk()
	lastSquawk = os.clock()
	remotes:WaitForChild("Squawk"):FireServer()
end

ContextActionService:BindAction("FlockSquawk", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		squawk()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)

-- Peck: the server judges the hit; this client only leans the bird back for the wind-up, then dashes it.
local function peck()
	local Combat = Config.Combat
	local root = bird.Root
	if not root or isDizzy() or (player:GetAttribute("PeckReadyAt") or 0) > Workspace:GetServerTimeNow() then
		return
	end
	remotes:WaitForChild("Peck"):FireServer()
	bird.WindupUntil = os.clock() + Combat.WindupSeconds
	task.delay(Combat.WindupSeconds, function()
		if not bird.Root or isDizzy() then
			return
		end
		if not bird.Flying then
			startFlying()
		end
		local look = bird.Root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		bird.DashDir = if flat.Magnitude > 0.01 then flat.Unit else bird.Facing
		bird.DashUntil = os.clock() + Combat.DashSeconds
		bird.LastFlap = os.clock() -- counts as airborne: no instant landing mid-dash
	end)
end

ContextActionService:BindAction("FlockPeck", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		peck()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.R, Enum.KeyCode.ButtonR1)

-- Grab and drop ------------------------------------------------------------
-- The server's ProximityPrompts still decide what is in reach. Their own UI and keys are switched off
-- here (Custom style, no key code); the Grab button and E press whichever prompt is showing.
-- Hold times are the server's: food by Weight (Config.Cargo.GrabSecondsPerWeight, fries instant), someone
-- else's trophy TrophyHoldSeconds, your own trophy instant. Leaving reach, or another target taking over, ends a hold.

local ProximityPromptService = game:GetService("ProximityPromptService")
local shownPrompt: ProximityPrompt? = nil
local holdStart: number? = nil
local holdInput: InputObject? = nil -- the touch or click holding the Grab button; its end ends the hold even off the button
local revengeUntil: { [number]: number } = {} -- [raider UserId] = os.clock() the mark runs out

local function adoptPrompt(prompt: ProximityPrompt)
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ClickablePrompt = false
	-- Keys nobody presses, so only the Grab button and E grab. Not Unknown: that is KeyCode.None, which a
	-- tap or click also has, so every tap on the screen would start a grab.
	prompt.KeyboardKeyCode = Enum.KeyCode.F15
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
end
for _, descendant in Workspace:GetDescendants() do
	if descendant:IsA("ProximityPrompt") then
		adoptPrompt(descendant)
	end
end
Workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("ProximityPrompt") then
		adoptPrompt(descendant)
	end
end)
ProximityPromptService.PromptShown:Connect(function(prompt)
	if holdStart and shownPrompt and shownPrompt ~= prompt then
		shownPrompt:InputHoldEnd()
		holdStart = nil
	end
	shownPrompt = prompt
	-- This bird's own hold time for it (the server's is everyone's base): its own trophy is instant, and the
	-- Thief nodes shorten food ("Quick claws") and other birds' trophies ("Light touch").
	local part = prompt.Parent
	local weight = part and part:GetAttribute("Weight")
	if weight then
		local owner = part:GetAttribute("TrophyOwner")
		local hold = Config.grabSeconds(weight, owner ~= nil)
		prompt.HoldDuration = if owner == player.UserId then 0
			elseif owner then math.max(0, hold - (Config.skill(player, "Thief4") or 0))
			else hold * (Config.skill(player, "Thief1") or 1)
	end
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	if prompt == shownPrompt then
		if holdStart then
			prompt:InputHoldEnd() -- out of reach: the hold is cancelled
		end
		shownPrompt = nil
		holdStart = nil
	end
end)
ProximityPromptService.PromptTriggered:Connect(function()
	holdStart = nil
end)

-- Why this trophy can't be raided right now, if it can't (only a label: the server checks every grab).
local function blockedReason(prompt: ProximityPrompt): string?
	local ownerId = prompt.Parent and prompt.Parent:GetAttribute("TrophyOwner")
	if not ownerId or ownerId == player.UserId then
		return nil -- food, or your own trophy (the owner may be a bot: no Player lookup)
	end
	local left = math.ceil((player:GetAttribute(Config.raidCooldownAttribute(ownerId)) or 0) - Workspace:GetServerTimeNow())
	if left > 0 and (revengeUntil[ownerId] or 0) < os.clock() then
		return string.format("%d:%02d", left // 60, left % 60)
	end
	return nil
end

-- A rival's trophy resting on their nest, and that nest: nil for food, your own trophy, or a dropped one.
local function restingTrophy(prompt: ProximityPrompt?): (BasePart?, BasePart?)
	local part = prompt and prompt.Parent
	local ownerId = part and part:IsA("BasePart") and part:GetAttribute("TrophyOwner")
	if not ownerId or ownerId == player.UserId then
		return nil, nil
	end
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		if nest:GetAttribute("OwnerId") == ownerId and (part.Position - nest.Position).Magnitude <= Config.Raid.NestRadius + 2 then
			return part, nest
		end
	end
	return nil, nil
end

-- Spec 4.2: a locked or shielded nest keeps its resting trophies, so Grab does not appear. NestService
-- puts the end times on the nest part; a post-raid shield does not stop the bird taking revenge.
local function nestClosed(prompt: ProximityPrompt?): (string?, string?)
	local part, nest = restingTrophy(prompt)
	if not nest then
		return nil, nil
	end
	local now = Workspace:GetServerTimeNow()
	local locked = (nest:GetAttribute("LockedUntil") or 0) - now
	if locked > 0 then
		return string.format("%ds", math.ceil(locked)), UIStyle.Icons.Lock
	end
	local shield = (nest:GetAttribute("JoinShieldUntil") or 0) - now
	local ownerId = part:GetAttribute("TrophyOwner")
	if (revengeUntil[ownerId] or 0) < os.clock() then
		shield = math.max(shield, (nest:GetAttribute("RaidShieldUntil") or 0) - now)
	end
	if shield > 0 then
		return string.format("%ds", math.ceil(shield)), UIStyle.Icons.Shield
	end
	return nil, nil
end

-- The interact tag: the one text tag on screen (Config.Labels), on the thing in reach, drawn on your client
-- only. LabelClient shows no nest or bird tag while it is up.
--   a rival's trophy (spec 4.1 to 4.3)   its icon, name and income; the lock time or the "raided recently"
--                                         time instead when it can't be taken; on touch, a bar filling while you hold
--   food too heavy                        a Lift icon and the Lift still missing, in red
--   cargo you carry with a quirk          its state: "3/4 slices", "80%", "shaking...", "FIZZ!"
-- Separately, the one item E or Grab would pick gets a Highlight (grey outline when it can't be lifted or
-- taken), and on PC a small "E" key chip sits just above it; its ring fills while a hold runs.
local tag, tagGroup, tagScale = UIStyle.worldLabel("InteractTag", Vector2.new(220, 44), false)
tag.Parent = player:WaitForChild("PlayerGui")
local tagRow = Instance.new("Frame")
tagRow.Name = "Row"
-- The row sizes to its content and centres, so a "too heavy" tag can sit on a dark chip (the mockup's bubble).
tagRow.BackgroundColor3 = C.Charcoal
tagRow.BackgroundTransparency = 1
tagRow.AutomaticSize = Enum.AutomaticSize.X
tagRow.Size = UDim2.fromOffset(0, 26)
tagRow.Position = UDim2.fromScale(0.5, 0)
tagRow.AnchorPoint = Vector2.new(0.5, 0)
tagRow.Parent = tagGroup
local tagCorner = Instance.new("UICorner")
tagCorner.CornerRadius = UDim.new(0, 8)
tagCorner.Parent = tagRow
local tagPadding = Instance.new("UIPadding")
tagPadding.PaddingLeft = UDim.new(0, 6)
tagPadding.PaddingRight = UDim.new(0, 6)
tagPadding.Parent = tagRow
local tagLayout = Instance.new("UIListLayout")
tagLayout.FillDirection = Enum.FillDirection.Horizontal
tagLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tagLayout.VerticalAlignment = Enum.VerticalAlignment.Center
tagLayout.SortOrder = Enum.SortOrder.LayoutOrder
tagLayout.Padding = UDim.new(0, 4)
tagLayout.Parent = tagRow
local tagIcon = UIStyle.icon({ Name = "Icon", Size = UDim2.fromOffset(L.TagIcon, L.TagIcon), LayoutOrder = 2, Parent = tagRow })
local tagText = UIStyle.hudText({ Name = "Text", TextSize = L.TagText, Size = UDim2.fromOffset(0, 22), LayoutOrder = 3, Parent = tagRow })
tagText.AutomaticSize = Enum.AutomaticSize.X
tagText.RichText = true
local tagBar = Instance.new("Frame")
tagBar.Name = "Bar"
tagBar.Size = UDim2.new(0.5, 0, 0, 6)
tagBar.Position = UDim2.new(0.5, 0, 0, 30) -- just under the text
tagBar.AnchorPoint = Vector2.new(0.5, 0)
tagBar.BackgroundColor3 = C.Charcoal
tagBar.BackgroundTransparency = 0.4
tagBar.BorderSizePixel = 0
tagBar.Parent = tagGroup
local tagFill = Instance.new("Frame")
tagFill.Name = "Fill"
tagFill.Size = UDim2.fromScale(0, 1)
tagFill.BackgroundColor3 = C.Yellow
tagFill.BorderSizePixel = 0
tagFill.Parent = tagBar
for _, frame in { tagBar, tagFill } do
	local roundCorner = Instance.new("UICorner")
	roundCorner.CornerRadius = UDim.new(1, 0)
	roundCorner.Parent = frame
end

-- PC: the "E" key chip just above the grab target. Fixed pixel size, always on top; the dot ring around it
-- fills while a hold runs (the Grab button's ring does the same on touch).
local KEY = L.KeyChip
local keyGui = Instance.new("BillboardGui")
keyGui.Name = "GrabKey"
keyGui.Size = UDim2.fromOffset(KEY + 12, KEY + 12) -- room for the ring
keyGui.SizeOffset = Vector2.new(0, 0.5) -- its bottom, not its centre, sits on the point
keyGui.AlwaysOnTop = true
keyGui.LightInfluence = 0
keyGui.ResetOnSpawn = false
keyGui.Enabled = false
keyGui.Parent = player.PlayerGui
local keyChip = UIStyle.chip({ Name = "Chip", Size = UDim2.fromOffset(KEY, KEY), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = keyGui })
UIStyle.hudText({ Name = "Letter", Text = "E", TextSize = H.SmallText + 3, Size = UDim2.fromScale(1, 1), Parent = keyChip })
local setKeyRing = UIStyle.dotRing(keyChip, H.RingDots, KEY / 2 + 3, 4)
-- Chick mode: a ring round the trophy tag's icon shows the eat time left (EatEndsAt, EatSeconds on the item).
local setEatRing = UIStyle.dotRing(tagIcon, H.RingDots, L.TagIcon / 2 + H.EatRingGap, H.EatRingDot)

-- The grab target's highlight (local, so only you see it; a Highlight under the camera does not draw).
local reachGlow = Instance.new("Highlight")
reachGlow.Name = "ReachGlow"
reachGlow.FillColor = C.White
reachGlow.DepthMode = Enum.HighlightDepthMode.Occluded
reachGlow.Enabled = false
reachGlow.Parent = player.PlayerGui

-- Rarity outlines (LootLook makes them disabled and tagged). Roblox draws at most 31 Highlights per client, so
-- only the OutlineMax nearest within OutlineRadius show; on the grab target the reach glow wins. The rest keep
-- their sparkles. A local Enabled change stays on this client.
local function pickRarityOutlines()
	local LL = Config.LootLook
	local root = bird.Root
	local from = if root then root.Position else Workspace.CurrentCamera.CFrame.Position
	local near = {}
	for _, glow in CollectionService:GetTagged(LL.OutlineTag) do
		local adornee = glow.Adornee
		local shown = adornee and adornee:IsDescendantOf(Workspace) and not (reachGlow.Enabled and reachGlow.Adornee == adornee)
		local distance = if shown then (adornee:GetPivot().Position - from).Magnitude else math.huge
		if distance <= LL.OutlineRadius then
			table.insert(near, { Glow = glow, Distance = distance })
		else
			glow.Enabled = false
		end
	end
	table.sort(near, function(a, b)
		return a.Distance < b.Distance
	end)
	for index, entry in near do
		entry.Glow.Enabled = index <= LL.OutlineMax
	end
end
reachGlow:GetPropertyChangedSignal("Adornee"):Connect(pickRarityOutlines)
reachGlow:GetPropertyChangedSignal("Enabled"):Connect(pickRarityOutlines)
task.spawn(function()
	while true do
		pickRarityOutlines()
		task.wait(Config.LootLook.OutlineRefreshSeconds)
	end
end)

-- The cargo whose rope ends at your bird (CargoService ties a Beam from your root to the cargo).
local function carriedPart(): BasePart?
	local root = bird.Root
	local world = Workspace:FindFirstChild("FlockHeist")
	local loot = world and world:FindFirstChild("Loot")
	if not root or not loot or not player:GetAttribute("Carrying") then
		return nil
	end
	for _, part in loot:GetChildren() do
		for _, child in part:GetChildren() do
			if child:IsA("Beam") and child.Attachment0 and child.Attachment0.Parent == root then
				return part
			end
		end
	end
	return nil
end

local function updateInteractTag(closed: string?, closedIcon: string?)
	-- The results screen owns the screen: no world tag meanwhile.
	local match = player.PlayerGui:FindFirstChild("FlockHeistMatch")
	local results = match and match:FindFirstChild("Results")
	if results and results.Visible then
		tag.Enabled = false
		reachGlow.Enabled = false
		keyGui.Enabled = false
		return
	end
	local prompt = shownPrompt
	local part = prompt and prompt.Parent
	local carrying = player:GetAttribute("Carrying") ~= nil
	local lift = player:GetAttribute("Lift") or Config.Lift.Base
	local carried = carriedPart()
	local trophy = restingTrophy(prompt)
	local mode, target, missing = nil, nil, 0
	if carried and (carried:GetAttribute("LiftNow") or 0) < (carried:GetAttribute("Weight") or 0) then
		mode, target = "Heavy", carried -- holding it, waiting for friends
		missing = carried:GetAttribute("Weight") - (carried:GetAttribute("LiftNow") or 0)
	elseif carried and carried:GetAttribute("QuirkText") then
		mode, target = "Quirk", carried -- in the air: the pizza's slices, the cake's quality, the soda's fizz warning
	elseif not carrying and trophy then
		mode, target = "Trophy", trophy
	elseif not carrying and part and part:IsA("BasePart") then
		target = part
		local weight = part:GetAttribute("Weight")
		missing = if weight and not part:GetAttribute("TrophyOwner") then weight - (part:GetAttribute("LiftNow") or 0) - lift else 0
		mode = if missing > 0 then "Heavy" elseif weight and not part:GetAttribute("TrophyOwner") then "Food" else "Key"
	end

	-- The one thing E or Grab would act on (nothing while you carry: then E drops).
	local pick = if not carrying and part and part:IsA("BasePart") then part else nil
	local blocked = if pick then blockedReason(prompt) else nil
	local item = pick and pick:GetAttribute("Weight") ~= nil and pick or nil -- cargo, not a "Move nest here" spot
	local grey = mode == "Heavy" or closed ~= nil or blocked ~= nil
	reachGlow.Adornee = item and (item:FindFirstChild("Look") or item) -- modelled loot: its invisible box would not outline
	reachGlow.Enabled = item ~= nil
	reachGlow.OutlineColor = if grey then C.Grey else C.White
	reachGlow.OutlineTransparency = L.HighlightOutline
	reachGlow.FillTransparency = if grey then 1 else L.HighlightFill
	keyGui.Adornee = pick
	keyGui.Enabled = pick ~= nil and not touch and closed == nil and blocked == nil
	if pick then
		keyGui.StudsOffsetWorldSpace = Vector3.new(0, pick.Size.Y / 2 + L.KeyChipLift, 0)
		setKeyRing(if holdStart then (os.clock() - holdStart) / math.max(prompt.HoldDuration, 0.01) else 0, C.Yellow)
	end

	local camera = Workspace.CurrentCamera
	local show = mode == "Trophy" or mode == "Heavy" or mode == "Quirk"
	if not show or not target or not camera then
		tag.Enabled = false
		return
	end
	tag.Adornee = target
	tag.StudsOffset = Vector3.new(0, target.Size.Y / 2 + L.TagHeight, 0)
	tag.Enabled = true
	UIStyle.worldFit(tagGroup, tagScale, ((if bird.Root then bird.Root.Position else camera.CFrame.Position) - target.Position).Magnitude, L.InteractDistance, L.TagText)

	tagBar.Visible = false
	setEatRing(0, C.Yellow)
	tagRow.BackgroundTransparency = if mode == "Heavy" then 1 - S_CHIP else 1 -- too heavy: on a dark chip
	tagText.TextColor3 = C.White
	if mode == "Heavy" then
		tagIcon.Image = UIStyle.StatIcons.Lift
		tagText.Text = tostring(math.ceil(missing))
	elseif mode == "Quirk" then
		tagIcon.Image = UIStyle.FoodIcons[player:GetAttribute("Carrying")] or ""
		tagText.Text = target:GetAttribute("QuirkText")
	elseif mode == "Trophy" then
		if closed or blocked then
			tagIcon.Image = if closed then closedIcon or UIStyle.Icons.Lock else UIStyle.Icons.Clock
			tagText.Text = closed or blocked
		else
			local name = prompt.ObjectText
			tagIcon.Image = UIStyle.FoodIcons[name] or UIStyle.Icons.Trophy
			if sharedFolder:GetAttribute("ChickMode") then
				tagText.Text = name -- chick mode: no income; the ring shows how long until the chick eats it
				local eatEnds = target:GetAttribute("EatEndsAt")
				if eatEnds then
					setEatRing((eatEnds - Workspace:GetServerTimeNow()) / math.max(target:GetAttribute("EatSeconds") or 0, 0.01), C.Yellow)
				end
			else
				tagText.Text = string.format('%s  <font color="#4FAE8E">+%.1f/s</font>', name, target:GetAttribute("Income") or 0)
			end
			tagBar.Visible = touch -- PC: the key chip's ring shows the hold
			local fraction = if holdStart then math.clamp((os.clock() - holdStart) / math.max(prompt.HoldDuration, 0.01), 0, 1) else 0
			tagFill.Size = UDim2.fromScale(fraction, 1)
			tagFill.Visible = fraction > 0
		end
	else
		tagIcon.Image = ""
		tagText.Text = ""
	end
	tagIcon.Visible = tagIcon.Image ~= ""
	tagText.Visible = tagText.Text ~= ""
end

local function grabPress()
	if player:GetAttribute("Carrying") then
		remotes:WaitForChild("Drop"):FireServer()
		return
	end
	local prompt = shownPrompt
	if not prompt or blockedReason(prompt) or nestClosed(prompt) then
		return
	end
	prompt:InputHoldBegin()
	if prompt.HoldDuration <= 0 then
		prompt:InputHoldEnd()
	else
		holdStart = os.clock()
	end
end

local function grabRelease()
	if holdStart and shownPrompt then
		shownPrompt:InputHoldEnd()
	end
	holdStart = nil
	holdInput = nil
end

ContextActionService:BindAction("FlockGrab", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		grabPress()
	elseif inputState == Enum.UserInputState.End then
		grabRelease()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)

-- Action buttons -----------------------------------------------------------------
-- Phone: the thumb arc, bottom right (UIStyle.ThumbArc). Round, dark translucent (Config.Hud.ActionOpacity), white line
-- icon, a coloured ring: Flap blue (the largest, thickest ring, in the corner), Peck orange left of it, Squawk purple
-- up-left, Grab/Drop above (solid yellow, the only filled button); Dive (Classic only, plain white ring) left of Peck.
-- Pressed is more opaque. First match (the Guide attribute): a 12-point label under each button, the arc raised to
-- fit them (Squawk's label sits to its left, clear of Peck and Flap).
-- PC: no touch buttons. Display-only round keycaps in the centred key row (UIStyle.keyRowOffset), like HudClient's
-- Upgrades and Lock: Space Flap, E Grab, Q Squawk, R Peck, labels always under them. Dive has no keycap.

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

-- The phone cluster: zero size in the bottom-right corner (it must stay Interactable, or its buttons stop working).
local actions = Instance.new("Frame")
actions.Name = "Actions"
actions.BackgroundTransparency = 1
actions.Size = UDim2.fromScale(0, 0)
actions.AnchorPoint = Vector2.new(1, 1)
actions.Position = UDim2.new(1, -H.Margin, 1, -H.Margin)
actions.Parent = gui

-- `right` and `bottom` place the circle's centre, in points from the cluster's corner. `icon` is a Config.Icons name;
-- `share` its size as a share of the button (default Config.Hud.ActionIconShare).
local function actionButton(name: string, size: number, right: number, bottom: number, icon: string, label: string?, rim: number?, ring: Color3?, share: number?)
	local round = UIStyle.roundButton({ Name = name, Size = size, Rim = rim, RimColor = ring, Position = UDim2.fromOffset(-right, -bottom), AnchorPoint = Vector2.new(0.5, 0.5), Parent = actions })
	local button, face = round.Button, round.Face
	-- The solid yellow look (Grab/Drop) stands on an amber shadow, the face's size, just below it.
	local shadow = Instance.new("Frame")
	shadow.Name = "Shadow"
	shadow.Size = face.Size
	shadow.AnchorPoint = face.AnchorPoint
	shadow.Position = face.Position + UDim2.fromOffset(0, H.GrabShadow)
	shadow.BackgroundColor3 = C.Amber
	shadow.BorderSizePixel = 0
	shadow.ZIndex = 0
	shadow.Interactable = false
	shadow.Visible = false
	local shadowCorner = Instance.new("UICorner")
	shadowCorner.CornerRadius = UDim.new(0.5, 0)
	shadowCorner.Parent = shadow
	shadow.Parent = button
	local iconSize = math.floor(size * (share or H.ActionIconShare))
	local view, setIcon, setTransparency, setIconColor = UIStyle.iconView({ Icon = icon, Size = UDim2.fromOffset(iconSize, iconSize), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = face })
	local caption = nil
	if label then
		caption = UIStyle.hudText({ Name = "Caption", Text = label, TextSize = H.LabelText, Size = UDim2.fromOffset(size, H.ActionLabelLift), Position = UDim2.new(0.5, 0, 0.5, size / 2), AnchorPoint = Vector2.new(0.5, 0), Parent = button })
		caption.Interactable = false
	end
	local object = { Button = button, Face = face, View = view, SetIcon = setIcon, Rim = round.Rim, Caption = caption, Color = C.White, Opacity = H.ActionOpacity, Held = false }
	-- Dimmed icon and ring while cooling down.
	function object:setDim(dim: boolean)
		setTransparency(if dim then 0.6 else 0)
		round.Rim.Transparency = if dim then 0.6 else 0
	end
	-- State colour (White = normal: dark face, the button's own ring; Yellow = solid yellow; Grey = blocked) and
	-- resting opacity; pressed shows Config.Hud.ActionPressedOpacity.
	function object:setLook(color: Color3, opacity: number)
		self.Color, self.Opacity = color, opacity
		local normal = color == C.White
		face.BackgroundColor3 = if normal then C.Charcoal else color
		local yellow = color == C.Yellow
		round.Rim.Color = if normal then ring or C.White elseif yellow then C.Charcoal else color -- yellow: a dark outline
		round.Rim.Thickness = if yellow then H.GrabOutline else rim or H.ActionOutline
		shadow.Visible = yellow
		setIconColor(if color == C.Yellow then C.Charcoal else C.White)
		face.BackgroundTransparency = 1 - (if self.Held then math.max(opacity, H.ActionPressedOpacity) else opacity)
	end
	button.InputBegan:Connect(function(input)
		if isPress(input) then
			object.Held = true
			object:setLook(object.Color, object.Opacity)
		end
	end)
	button.InputEnded:Connect(function(input)
		if isPress(input) then
			object.Held = false
			object:setLook(object.Color, object.Opacity)
		end
	end)
	object:setLook(C.White, H.ActionOpacity)
	return object
end

local G = H.Gap
local FL, DV, SQ, PK, GR = H.Flap, H.Dive, H.Squawk, H.Peck, H.Grab
local ARC = UIStyle.ThumbArc
-- Dive (Classic only) is not on the arc: left of Peck on the bottom margin, a Gap clear of Peck's ring.
local DIVE_AT = Vector2.new(ARC.Peck.X + PK / 2 + H.ActionOutline + G + H.ActionOutline + DV / 2, DV / 2)
local flapButton = actionButton("Flap", FL, ARC.Flap.X, ARC.Flap.Y, "Flap", "Flap", H.FlapOutline, H.FlapRing)
local squawkButton = actionButton("Squawk", SQ, ARC.Squawk.X, ARC.Squawk.Y, "Squawk", "Squawk", nil, H.SquawkRing)
local peckButton = actionButton("Peck", PK, ARC.Peck.X, ARC.Peck.Y, "Peck", "Peck", nil, H.PeckRing, H.PeckIconShare)
local diveButton = actionButton("Dive", DV, DIVE_AT.X, DIVE_AT.Y, "Dive", "Dive") -- Classic only
-- Boost (Look scheme, Boost mode) takes Dive's slot: the two never show together.
local boostButton = actionButton("Boost", H.Boost, DIVE_AT.X, DIVE_AT.Y, "Boost", "Boost", nil, H.BoostRing)
local grabButton = actionButton("Grab", GR, ARC.Grab.X, ARC.Grab.Y, "Grab", "Grab", nil, nil, H.GrabIconShare)
grabButton.Button.Visible = false
grabButton:setLook(C.Yellow, H.GrabOpacity)
-- Squawk's first-match label goes left of it: under it, it would touch Peck's face and Flap's ring.
squawkButton.Caption.AnchorPoint = Vector2.new(1, 0.5)
squawkButton.Caption.Position = UDim2.new(0.5, -(SQ / 2 + H.ActionOutline + G), 0.5, 0)
squawkButton.Caption.TextXAlignment = Enum.TextXAlignment.Right

-- PC: display-only keycaps in the centred key row, built like HudClient's Upgrades and Lock (44-point face, the
-- button's ring colour, the key in place of the icon, a caption under it). The keys work as before.
local KEY_ROW = UIStyle.KeyRow
local function keycap(name: string, ring: Color3?)
	local round = UIStyle.roundButton({ Name = name .. "Key", Size = KEY_ROW.Size, Rim = if ring then nil else 0, RimColor = ring, AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
	round.Button.Interactable = false -- display only: clicks go to the world
	local key = KEY_ROW.Keys[name]
	local text = UIStyle.chipText({ Name = "Key", Text = key, TextSize = if #key > 1 then UIStyle.Layout.KeyTextLong else UIStyle.Layout.KeyText, Size = UDim2.fromScale(1, 1), Parent = round.Face })
	local caption = UIStyle.hudText({ Name = "Caption", Text = name, TextSize = H.LabelText, Size = UDim2.fromOffset(KEY_ROW.Size + KEY_ROW.Gap, H.ActionLabelLift), Position = UDim2.new(0.5, 0, 0.5, KEY_ROW.Size / 2), AnchorPoint = Vector2.new(0.5, 0), Parent = round.Button })
	caption.Interactable = false
	return { Name = name, Button = round.Button, Face = round.Face, Key = text, Caption = caption }
end
local keycaps = { keycap("Flap", H.FlapRing), keycap("Grab"), keycap("Squawk", H.SquawkRing), keycap("Peck", H.PeckRing), keycap("Boost", H.BoostRing) }
local grabKey = keycaps[2]
-- Hold progress for a trophy grab: a ring around the Grab button.
local setHoldRing = UIStyle.dotRing(grabButton.Face, H.RingDots, GR / 2 + 4, 5)

flapButton.Button.InputBegan:Connect(function(input)
	if isPress(input) then
		bird.FlapHeld = true
		if bird.Flying then
			flap()
		end
	end
end)
flapButton.Button.InputEnded:Connect(function(input)
	if isPress(input) then
		bird.FlapHeld = false
	end
end)
boostButton.Button.InputBegan:Connect(function(input)
	if isPress(input) then
		bird.BoostHeld = true
	end
end)
boostButton.Button.InputEnded:Connect(function(input)
	if isPress(input) then
		bird.BoostHeld = false
	end
end)
diveButton.Button.InputBegan:Connect(function(input)
	if isPress(input) then
		setDiving(true)
	end
end)
diveButton.Button.InputEnded:Connect(function(input)
	if isPress(input) then
		setDiving(false)
	end
end)
squawkButton.Button.Activated:Connect(squawk)
peckButton.Button.Activated:Connect(peck)
grabButton.Button.InputBegan:Connect(function(input)
	if isPress(input) then
		holdInput = input
		grabPress()
	end
end)
grabButton.Button.InputEnded:Connect(function(input)
	if isPress(input) then
		grabRelease()
	end
end)

-- Look, PC: the cursor key toggles the camera (walking and flying) between locked (mouse aims) and free. The choice
-- stays across landings. (FlockLookMouse applies it.)
UserInputService.InputBegan:Connect(function(input)
	if lookMode and input.KeyCode == LK.CursorKey and not UserInputService:GetFocusedTextBox() then
		bird.CursorFree = not bird.CursorFree
	end
end)


local function setGrabIcon(image: string?, glyph: string?)
	grabButton.SetIcon(image or (if glyph then "glyph:" .. glyph else nil))
end

local function updateControls()
	local now = Workspace:GetServerTimeNow()

	-- Grab or Drop: only when it can be used, always in the same spot.
	if holdInput and holdInput.UserInputState == Enum.UserInputState.End then
		grabRelease() -- the finger came up somewhere else
	end
	local carried = player:GetAttribute("Carrying")
	local prompt = shownPrompt
	local closed, closedIcon = nil, nil
	if not carried then
		closed, closedIcon = nestClosed(prompt)
	end
	updateInteractTag(closed, closedIcon)
	local grabShown = false
	setHoldRing(0, C.White)
	if carried then
		-- Drop shows the carried food's icon (a trophy for food the packs have no icon for).
		grabShown = true
		setGrabIcon(UIStyle.foodIcon(carried)) -- the food's icon, or its emoji, never text
		grabButton:setLook(C.Yellow, H.GrabOpacity)
	elseif closed then
		grabShown = false -- a locked or shielded nest: no Grab, the tag says why
	elseif prompt and prompt.Parent then
		grabShown = true
		local isCargo = prompt.Parent:GetAttribute("Weight") ~= nil
		if isCargo then
			grabButton.SetIcon("Grab")
		else
			setGrabIcon(UIStyle.Icons.House) -- "Move nest here"
		end
		if blockedReason(prompt) then
			grabButton:setLook(C.Grey, H.ActionOpacity) -- the tag shows the time left
			setGrabIcon(UIStyle.Icons.Clock)
		else
			grabButton:setLook(C.Yellow, H.GrabOpacity)
			if holdStart then
				setHoldRing((os.clock() - holdStart) / math.max(prompt.HoldDuration, 0.01), C.Yellow)
			end
		end
	end

	-- The podium and results own the screen: no action buttons meanwhile.
	local match = player.PlayerGui:FindFirstChild("FlockHeistMatch")
	local results = match and match:FindFirstChild("Results")
	local resultsUp = results ~= nil and results.Visible
	actions.Visible = touch and not resultsUp
	diveButton.Button.Visible = not lookMode
	boostButton.Button.Visible = lookMode and boostMode
	boostButton:setDim(bird.BoostLocked) -- ran dry: dimmed until the tank is back to Boost.RecoverShare
	grabButton.Button.Visible = grabShown
	-- First match: labels under the buttons, the arc raised to fit them.
	local labels = player:GetAttribute("Guide") == true
	for _, button in { flapButton, squawkButton, peckButton, diveButton, boostButton, grabButton } do
		if button.Caption then
			button.Caption.Visible = labels
		end
	end
	grabButton.Caption.Text = if carried then "Drop" else "Grab"
	-- Grab's label sits between it and Flap: Grab rises by a label's height while labels show.
	grabButton.Button.Position = UDim2.fromOffset(-ARC.Grab.X, -(ARC.Grab.Y + (if labels then H.ActionLabelLift else 0)))
	actions.Position = UDim2.new(1, -H.Margin, 1, -(H.Margin + (if labels then H.ActionLabelLift else 0)))

	-- PC keycaps: placed every frame (Upgrades leaves the row in WildPigeons). Grab is yellow when E would do
	-- something (carrying, or a prompt shown and not blocked), dark translucent otherwise.
	local grabbable = grabShown and grabButton.Color == C.Yellow
	for _, cap in keycaps do
		local at = UIStyle.keyRowOffset(cap.Name)
		cap.Button.Visible = not touch and not resultsUp and at ~= nil
		if at then
			cap.Button.Position = UDim2.new(0.5, at.X, 1, -at.Y)
		end
	end
	grabKey.Caption.Text = if carried then "Drop" else "Grab"
	grabKey.Face.BackgroundColor3 = if grabbable then C.Yellow else C.Charcoal
	grabKey.Face.BackgroundTransparency = 1 - (if grabbable then H.GrabOpacity else H.RoundOpacity)
	grabKey.Key.TextColor3 = if grabbable then C.Charcoal else C.White
	local keyStroke = grabKey.Key:FindFirstChildOfClass("UIStroke")
	if keyStroke then
		keyStroke.Enabled = not grabbable -- a charcoal outline on charcoal text blurs the letter
	end

	-- Peck and Squawk dim while cooling down.
	local peckReady = (player:GetAttribute("PeckReadyAt") or 0) <= now
	peckButton:setLook(C.White, if peckReady then H.ActionOpacity else H.ActionCooldownOpacity)
	peckButton:setDim(not peckReady)
	local squawkReady = lastSquawk + Config.Human.SquawkCooldown <= os.clock()
	squawkButton:setLook(C.White, if squawkReady then H.ActionOpacity else H.ActionCooldownOpacity)
	squawkButton:setDim(not squawkReady)

	-- Stamina arc: always shown; red when low, while boost is locked (Boost mode) or dizzy (Climb mode).
	local fraction = math.clamp(bird.Stamina / staminaMax(), 0, 1)
	staminaArc.Enabled = bird.Root ~= nil and not resultsUp
	local lit = math.ceil(fraction * ARC_SEGMENTS)
	local alarm = if boostMode and lookMode then bird.BoostLocked else isDizzy()
	local color = if fraction < BO.LowShare or alarm then C.Red else C.Blue
	for index, segment in arcSegments do
		local on = index <= lit
		segment.BackgroundColor3 = if on then color else C.Charcoal
		segment.BackgroundTransparency = if on then 0 else H.StaminaArcEmptyTransparency
	end
end

-- Swat knockback: thrown away from the human and upward, tumbling for a moment.
remotes:WaitForChild("Swatted").OnClientEvent:Connect(function(fromPosition: Vector3, scale: number?)
	local root = bird.Root
	if not root then
		return
	end
	if not bird.Flying then
		startFlying()
	end
	local K = Config.Knockback
	local away = Vector3.new(root.Position.X - fromPosition.X, 0, root.Position.Z - fromPosition.Z)
	away = if away.Magnitude > 0.1 then away.Unit else -root.CFrame.LookVector
	scale = scale or 1 -- a peck knocks back less than a human swat
	bird.Velocity = (away * K.Speed + Vector3.new(0, K.Up, 0)) * scale
	bird.LastFlap = os.clock() -- counts as airborne: no instant landing on the way up
	bird.SpinUntil = os.clock() + K.SpinSeconds
	if bird.Aligner then
		bird.Aligner.Enabled = false
	end
	root.AssemblyAngularVelocity = Vector3.new(0, K.SpinSpeed, 0)
end)

-- Recovery window: one of your trophies left your nest (RaidAlert with a part). HudClient's raid banner, when
-- tapped, sets a local TrackUntil attribute on the part (spec 4.5). From then on the part is highlighted;
-- MatchClient puts it on the compass.
local stolen: { [BasePart]: boolean } = {}
remotes:WaitForChild("RaidAlert").OnClientEvent:Connect(function(_nestPosition: Vector3, _thief: Player?, part: BasePart?, seconds: number?)
	if not part or not seconds then
		return -- the Guardian alarm: nothing to track
	end
	stolen[part] = true
	task.delay(seconds, function()
		stolen[part] = nil
	end)
end)

local function updateTracking()
	local now = os.clock()
	for part in stolen do
		local untilTime = part:GetAttribute("TrackUntil")
		local tracking = part.Parent ~= nil and untilTime ~= nil and untilTime > now
		local glow = part:FindFirstChild("TrackGlow")
		if tracking and not glow then
			glow = Instance.new("Highlight")
			glow.Name = "TrackGlow"
			glow.FillColor = Color3.fromRGB(255, 150, 40)
			glow.OutlineColor = Color3.fromRGB(255, 220, 120)
			glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- visible through buildings
			glow.Adornee = part:FindFirstChild("Look") or part
			glow.Parent = part
		elseif glow and not tracking then
			glow:Destroy()
		end
	end
end

-- Land to bank (Config.Bank.LandSeconds): a pulsing ring on your nest while you carry, where to set down.
local landRing = Instance.new("CylinderHandleAdornment")
landRing.Name = "FlockHeistLandRing"
landRing.Radius = Config.Bank.LandRingRadius
landRing.InnerRadius = Config.Bank.LandRingRadius - Config.Bank.LandRingWidth
landRing.Height = 0.2
landRing.Color3 = UIStyle.Colors.Yellow
landRing.Visible = false
landRing.Parent = player:WaitForChild("PlayerGui")

-- The land ring on your own nest, while you carry something.
local function updateLandRing()
	landRing.Visible = false
	if not player:GetAttribute("Carrying") then
		return
	end
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		if nest:GetAttribute("OwnerId") == player.UserId then
			landRing.Adornee = nest
			landRing.CFrame = CFrame.new(0, nest.Size.Y / 2 + 0.15, 0) * CFrame.Angles(math.rad(90), 0, 0) -- the axis is Z: lay it flat
			landRing.Transparency = 0.3 + 0.25 * math.sin(os.clock() * 5)
			landRing.Visible = true
		end
	end
end

-- The guide's first step: the nearest food this bird can lift on its own.
local function updateFoodPointer()
	local root = bird.Root
	local world = Workspace:FindFirstChild("FlockHeist")
	local loot = world and world:FindFirstChild("Loot")
	if not player:GetAttribute("GuidePin") or not root or not loot or player:GetAttribute("Carrying") then -- GuideClient: pin food now
		player:SetAttribute("HintTarget", nil)
		return
	end
	local lift = player:GetAttribute("Lift") or Config.Lift.Base
	local best, bestDistance = nil, math.huge
	for _, part in loot:GetChildren() do
		local weight = part:GetAttribute("Weight")
		local prompt = part:FindFirstChildOfClass("ProximityPrompt") -- disabled while banked and hidden (a modelled item's box is always invisible)
		if part:IsA("BasePart") and weight and weight <= lift and prompt and prompt.Enabled and not part:GetAttribute("TrophyOwner") then
			local distance = (part.Position - root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = part, distance
			end
		end
	end
	player:SetAttribute("HintTarget", best and best.Position) -- local: only this client's compass reads it
end

-- Explorer nodes, every Progress.ExplorerTickSeconds: "Keen eye" draws rolled loot's sparkles bigger on this
-- screen (as big from 1.5x as far), and "Treasure nose" points at the nearest Shiny-or-better item nobody holds.
local lastExplorer = 0
local function updateExplorer()
	local now = os.clock()
	if now - lastExplorer < Config.Progress.ExplorerTickSeconds then
		return
	end
	lastExplorer = now
	local root = bird.Root
	local world = Workspace:FindFirstChild("FlockHeist")
	local loot = world and world:FindFirstChild("Loot")
	if not root or not loot then
		player:SetAttribute("NoseTarget", nil)
		return
	end
	local size = Config.Rarity.SparkleSize * (Config.skill(player, "Explorer3") or 1)
	local nose = Config.skill(player, "Explorer5") ~= nil
	local best, bestDistance = nil, math.huge
	for _, part in loot:GetChildren() do
		if part:IsA("BasePart") and part:GetAttribute("Roll") then
			local sparkle = part:FindFirstChildWhichIsA("ParticleEmitter", true)
			if sparkle and sparkle:GetAttribute("DrawnSize") ~= size then
				sparkle:SetAttribute("DrawnSize", size)
				sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, size), NumberSequenceKeypoint.new(1, 0) })
			end
			local distance = (part.Position - root.Position).Magnitude
			if nose and distance < bestDistance and part.Transparency < 1 and not part:GetAttribute("TrophyOwner") and (part:GetAttribute("LiftNow") or 0) == 0 then
				best, bestDistance = part, distance
			end
		end
	end
	player:SetAttribute("NoseTarget", best and best.Position) -- local: only this client's compass reads it
end

-- Revenge mark: a red target icon over the bird who raided you (no text). Made on your own client, so only
-- you see it; like every world label it does not show through walls.
remotes:WaitForChild("RevengeMark").OnClientEvent:Connect(function(raider: Player, seconds: number)
	revengeUntil[raider.UserId] = os.clock() + seconds
	local head = raider.Character and raider.Character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = player.PlayerGui:FindFirstChild("Revenge_" .. raider.UserId)
	if old then
		old:Destroy()
	end
	local marker = Instance.new("BillboardGui")
	marker.Name = "Revenge_" .. raider.UserId
	marker.Adornee = head
	marker.Size = UDim2.fromOffset(L.ThreatIcon, L.ThreatIcon) -- fixed pixels: never grows up close
	marker.StudsOffset = Vector3.new(0, 4, 0)
	marker.AlwaysOnTop = false
	UIStyle.icon({ Image = UIStyle.Icons.Target, Size = UDim2.fromScale(1, 1), Parent = marker })
	marker.Parent = player.PlayerGui
	task.delay(seconds, function()
		marker:Destroy()
	end)
end)

-- Fizzing soda: a sideways shove while flying.
remotes:WaitForChild("Jolt").OnClientEvent:Connect(function(push: Vector3)
	if bird.Flying then
		bird.Velocity += push
	end
end)

-- Speed feel: a wider view while diving, and wind streaks when fast.
local function updateFeel(dt: number)
	local camera = Workspace.CurrentCamera
	local root = bird.Root
	if not camera or not root then
		return
	end
	local feel = Config.Feel
	if lookMode then
		-- Wider view with speed, more while diving (nose steeply down and fast), eased every frame.
		local velocity = bird.Velocity
		local speed = velocity.Magnitude
		local diving = bird.Flying and not isDizzy() and speed > LK.DiveFxSpeed and velocity.Y < -speed * math.sin(math.rad(LK.DivePitchDegrees))
		local fast = if bird.Flying then math.clamp((speed - LK.CruiseSpeed) / (LK.MaxSpeed - LK.CruiseSpeed), 0, 1) else 0
		local goal = baseFov + LK.FovSpeedBoost * fast + (if diving then LK.DiveFovBoost else 0) + (if bird.Flying then power().FovBoost or 0 else 0)
		camera.FieldOfView += (goal - camera.FieldOfView) * (1 - math.exp(-LK.FovEase * dt))
		bird.FovBoosted = true -- so a swap back to Classic tweens the view home
		if bird.Wind then
			bird.Wind.Enabled = bird.Flying and (diving or root.AssemblyLinearVelocity.Magnitude > feel.WindSpeed)
		end
		return
	end
	local boost = bird.Flying and bird.Diving and not isDizzy()
	if boost ~= bird.FovBoosted then
		bird.FovBoosted = boost
		local goal = baseFov + (if boost then feel.DiveFovBoost else 0)
		TweenService:Create(camera, TweenInfo.new(feel.FovTweenSeconds), { FieldOfView = goal }):Play()
	end
	if bird.Wind then
		bird.Wind.Enabled = bird.Flying and root.AssemblyLinearVelocity.Magnitude > feel.WindSpeed
	end
end

-- Look: is a menu up that needs the cursor? (Roblox's own menu, the Upgrades panel, the results screen)
local upgradePanel: GuiObject? = nil
local function menuOpen(): boolean
	if GuiService.MenuIsOpen or player:GetAttribute("InMenu") then -- Roblox's menu, or ours between matches
		return true
	end
	upgradePanel = upgradePanel or player.PlayerGui:FindFirstChild("UpgradePanel", true)
	local match = player.PlayerGui:FindFirstChild("FlockHeistMatch")
	local results = match and match:FindFirstChild("Results")
	local settings = player.PlayerGui:FindFirstChild("FlockHeistSettings") -- SettingsClient's panel, opened mid-match
	return (upgradePanel ~= nil and upgradePanel.Visible) or (results ~= nil and results.Visible) or (settings ~= nil and settings.Enabled)
end

-- Look, before the camera moves: a soft spring follow (Humanoid.CameraOffset trails the bird a little).
RunService:BindToRenderStep("FlockLookCameraSpring", Enum.RenderPriority.Camera.Value - 1, function(dt)
	local root, humanoid = bird.Root, bird.Humanoid
	if not root or not humanoid then
		return
	end
	if not (lookMode and bird.Flying) then
		bird.CamPos, bird.CamVel = nil, Vector3.zero
		humanoid.CameraOffset = Vector3.zero
		return
	end
	local target = root.Position
	local pos = bird.CamPos or target
	local w = LK.CameraSpring
	bird.CamVel += (w * w * (target - pos) - 2 * w * bird.CamVel) * dt -- critically damped
	pos += bird.CamVel * dt
	local lag = pos - target
	if lag.Magnitude > LK.CameraLagMax then
		lag = lag.Unit * LK.CameraLagMax
		pos = target + lag
	end
	bird.CamPos = pos
	humanoid.CameraOffset = root.CFrame:VectorToObjectSpace(lag)
end)

-- While the cursor is locked the mouse arrow is hidden and this small ring shows instead. Flying, it sits where
-- the bird is aiming (FlyLook.AimPitchOffsetDegrees above the screen centre); walking, at the centre.
local crosshairGui = Instance.new("ScreenGui")
crosshairGui.Name = "FlockCrosshair"
crosshairGui.IgnoreGuiInset = true -- viewport coordinates, so the centre is the locked mouse's centre
crosshairGui.ResetOnSpawn = false
crosshairGui.Enabled = false
crosshairGui.Parent = player:WaitForChild("PlayerGui")
local crosshair = Instance.new("Frame")
crosshair.Name = "Ring"
crosshair.Size = UDim2.fromOffset(LK.Crosshair, LK.Crosshair)
crosshair.AnchorPoint = Vector2.new(0.5, 0.5)
crosshair.BackgroundTransparency = 1
crosshair.Interactable = false
crosshair.Parent = crosshairGui
local crosshairRound = Instance.new("UICorner")
crosshairRound.CornerRadius = UDim.new(1, 0)
crosshairRound.Parent = crosshair
local crosshairRim = Instance.new("UIStroke")
crosshairRim.Color = C.White
crosshairRim.Thickness = 2
crosshairRim.Transparency = 1 - LK.CrosshairOpacity
crosshairRim.Parent = crosshair
local crosshairDot = Instance.new("Frame")
crosshairDot.Size = UDim2.fromOffset(3, 3)
crosshairDot.Position = UDim2.fromScale(0.5, 0.5)
crosshairDot.AnchorPoint = Vector2.new(0.5, 0.5)
crosshairDot.BackgroundColor3 = C.White
crosshairDot.BackgroundTransparency = 1 - LK.CrosshairOpacity
crosshairDot.BorderSizePixel = 0
local dotRound = Instance.new("UICorner")
dotRound.CornerRadius = UDim.new(1, 0)
dotRound.Parent = crosshairDot
crosshairDot.Parent = crosshair

-- Look, after the camera: on PC, walking or flying, the cursor locks to the centre so the mouse aims without right-click.
RunService:BindToRenderStep("FlockLookMouse", Enum.RenderPriority.Camera.Value + 2, function() -- after SettingsClient's look step (+1)
	local lock = lookMode and bird.Root ~= nil and not touch and not bird.CursorFree and not menuOpen()
	if lock then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
	elseif bird.MouseLocked then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end
	bird.MouseLocked = lock
	crosshairGui.Enabled = lock
	local camera = Workspace.CurrentCamera
	if lock and camera then
		local at = camera.ViewportSize / 2
		if bird.Flying then
			local look = camera.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			local pitch = math.clamp(math.asin(math.clamp(look.Y, -1, 1)) + math.rad(LK.AimPitchOffsetDegrees), -1.5, 1.5)
			if flat.Magnitude > 1e-3 then
				local aim = flat.Unit * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)
				local point = camera:WorldToViewportPoint(camera.CFrame.Position + aim * 100)
				at = Vector2.new(point.X, point.Y)
			end
		end
		crosshair.Position = UDim2.fromOffset(at.X, at.Y)
	end
end)

-- Studio only: swap Look and Classic mid-session to compare them.
if RunService:IsStudio() then
	-- InputBegan, not ContextActionService: a CAS binding on an F key never fired in Studio playtests.
	UserInputService.InputBegan:Connect(function(input)
		if input.KeyCode ~= LK.SwapKey or UserInputService:GetFocusedTextBox() then
			return
		end
		lookMode = not lookMode
		bird.Diving = false
		local name = if lookMode then "Look" else "Classic"
		print("[FlockHeist] flight scheme:", name)
		pcall(function()
			game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Flight", Text = name, Duration = 2 })
		end)
	end)
end

RunService.PreSimulation:Connect(step)
RunService.RenderStepped:Connect(function(dt)
	updateControls()
	updateFeel(dt)
	updateTracking()
	updateLandRing()
	updateFoodPointer()
	updateExplorer()
end)
