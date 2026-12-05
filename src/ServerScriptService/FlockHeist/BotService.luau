--!nonstrict
-- BotService: rival birds for a lone player (docs/01 Design/Difficulty - Heat, Reach and Bots.md, section 4).
-- All numbers in Config.Bots.
--
--   Fill      at every match start (fill, from Main's ResetWorld) bots join or leave so players + bots =
--             FillTo; the newest bot leaves first. A player who joins mid-match with no free nest spot takes the
--             newest bot's at once.
--   Identity  each bot is a Birds bot (see Birds): every service runs the same code on it as on a player, so
--             it owns a nest, scores, heats up, is chased, swatted, pecked, caught and netted like one. It
--             earns no XP or Feathers and never counts for quests (Main skips it there).
--   Body      the same PigeonModel character a player gets, owned by the server and flown here the way
--             FlightClient flies a player: LinearVelocity and AlignOrientation in the Physics state, speeds,
--             climb limits, stamina and flaps from Config.FlyLook, carry speed, Speed level, espresso and leaves
--             as for a player, wall crashes (Config.Impact), land to bank. Turning reuses Hawk.turnToward.
--             It flies straight when BotRoutes.clear says so, else along BotRoutes' waypoints; stuck for
--             StuckSeconds it re-routes through the nearest waypoint. It never teleports. Arriving (food, trophy,
--             perch, nest) it slows within ArriveSlowRadius and sinks straight down within ArriveStopRadius; a carrier
--             standing in its bank zone does not take off until the bank completes.
--   Debug     Debug* attributes on its Folder (Banks, Raids, Pecks, Stuck, Target, TargetAt, Boost, Tank) feed the
--             admin debug view and the soak test.
--   Boost     in Config.Flight.StaminaMode "Boost" it spends its tank by the player's rules (Config.Boost) when
--             wantsBoost says so: fleeing, chasing a near raider, carrying home after a danger, racing to rare loot.
--   Grabbing  it lands within the grab prompt's reach, holds for Config.grabSeconds, then grabs through the
--             same CargoService path as the prompt. Loot too heavy for its Lift: it lets go.
--   Jobs      Gather (food, home, land, bank), Raid (a trophy off another nest, home), Defend (home when
--             raided, peck the raider), Flee (from a chasing human, the hawk or a hit; Cowards hide in leaves),
--             Perch (short rests). BotBrain picks the job by the personality's weights. Every change of job
--             waits ReactMin..ReactMax seconds; small mistakes: WrongFoodChance, DefendGiveUp*, late dodges.
--   Sees      only what a player sees: loot parts and their attributes, nest parts' attributes, human and
--             hawk State attributes, other birds' positions.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Guard = require(script.Parent:WaitForChild("Guard"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local PigeonModel = require(sharedFolder:WaitForChild("PigeonModel"))

local Birds = require(script.Parent:WaitForChild("Birds"))
local BotBrain = require(script.Parent:WaitForChild("BotBrain"))
local BotRoutes = require(script.Parent:WaitForChild("BotRoutes"))
local CargoService = require(script.Parent:WaitForChild("CargoService"))
local NestService = require(script.Parent:WaitForChild("NestService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local StatService = require(script.Parent:WaitForChild("StatService"))
local Hawk = require(script.Parent:WaitForChild("Hawk"))

local B = Config.Bots
local F = Config.Flight
local LK = Config.FlyLook
local BO = Config.Boost
-- Config.Flight.StaminaMode "Boost": the tank is a boost (Config.Boost), climbs and flaps are free, as for a player.
local boostMode = F.StaminaMode == "Boost"

local BotService = {}

local layout = nil
local botFolder: Folder? = nil
local brains = {} -- [bot] = its state, see newBrain
local nextUserId = B.FirstUserId
-- As FlightClient: crashes (Config.Impact) count solid parts only, landing rays anything; both ignore only the
-- bird itself and the loot (another bird is a wall or a perch, as for a player). Set per bot in stepFlight.
local impactParams = RaycastParams.new()
impactParams.FilterType = Enum.RaycastFilterType.Exclude
impactParams.RespectCanCollide = true
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude

local function newBrain(bot, personality: string)
	return {
		Bot = bot,
		Personality = personality,
		-- body and flight (as FlightClient's `bird`)
		Root = nil,
		Humanoid = nil,
		Mover = nil,
		Aligner = nil,
		Flying = false,
		Velocity = Vector3.zero,
		Facing = Vector3.new(0, 0, -1),
		Stamina = F.StaminaMax,
		Tired = false,
		LastFlap = -math.huge,
		WantBoost = false, -- set by think (wantsBoost); stepFlight boosts only when the rules allow
		Boosting = false,
		BoostLocked = false, -- ran dry: no boost until the tank is back to Boost.RecoverShare
		BoostSpentAt = -math.huge,
		DangerUntil = 0, -- a danger was seen: a carrier boosts home until then
		RaceSpent = false, -- a race to rare loot used its share of the tank: no race boost until full
		StunUntil = 0,
		SpinUntil = 0,
		WindupUntil = 0,
		DashUntil = 0,
		DashDir = Vector3.zero,
		WantFly = false,
		-- where to
		Goal = nil, -- the final point
		Path = {}, -- points still to fly through; the last is Goal
		Land = false, -- glide down onto Goal
		LastClear = 0,
		StuckPos = Vector3.zero,
		StuckAt = 0,
		-- the job
		Job = nil,
		JobData = nil,
		JobStarted = 0,
		JobEnds = nil,
		Target = nil, -- loot part
		HoldEnds = nil,
		Pending = nil, -- { Job, Data, At }: what it will do once it has "reacted"
		DangerQuietUntil = 0,
		HitFrom = nil, -- knocked back from here: a danger for the next think
		WasCarrying = false,
		Bad = {}, -- [part] = os.clock() until which it is ignored (too heavy)
		Finished = false, -- a job just ended: maybe perch first
	}
end

-- Helpers -------------------------------------------------------------------

local function serverNow(): number
	return Workspace:GetServerTimeNow()
end

local function running(): boolean
	return sharedFolder:GetAttribute("MatchState") == "Running"
end

local function staminaMax(bot): number
	return F.StaminaMax + ((bot:GetAttribute("StaminaLevel") or 1) - 1) * Config.Stats.Stamina.PerLevel
end

-- FlightClient's speedBonus: Speed level, espresso, leaves.
local function speedBonus(bot): number
	local espresso = if (bot:GetAttribute("EspressoUntil") or 0) > serverNow() then Config.Growth.EspressoSpeed else 1
	local leaves = if bot:GetAttribute("InLeaves") then F.LeafSpeed else 1
	return (1 + ((bot:GetAttribute("SpeedLevel") or 1) - 1) * Config.Stats.Speed.PerLevel) * espresso * leaves
end

local function isDizzy(b, now: number): boolean
	return (b.Bot:GetAttribute("DizzyUntil") or 0) > serverNow() or now < b.StunUntil
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(bird): BasePart?
	local character = bird.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function homeOf(bot): Vector3?
	local nest = NestService.nestOf(bot)
	return nest and nest.Top
end

-- The Low gravity decree: flight sinks slower for bots exactly as for players (FlightClient).
local function decreeFall(): number
	return sharedFolder:GetAttribute("DecreeFallScale") or 1
end

local function grounded(b): boolean
	return not b.Flying and b.Root ~= nil
end

-- Soak-test and debug-view counters on the bot's Folder: Debug<what> (Banks, Raids, Pecks, Stuck), per server.
local function count(b, what: string)
	b.Bot:SetAttribute("Debug" .. what, (b.Bot:GetAttribute("Debug" .. what) or 0) + 1)
end

-- Flight (the server's FlightClient for one bot) -------------------------------

local function startFlying(b)
	b.Flying = true
	b.Velocity = flat(b.Root.AssemblyLinearVelocity)
	b.Humanoid.PlatformStand = true
	b.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
	b.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	b.Mover.VectorVelocity = b.Velocity
	b.Mover.Enabled = true
	b.Aligner.Enabled = true
end

local function stopFlying(b)
	b.Flying = false
	b.Velocity = Vector3.zero
	b.Mover.Enabled = false
	b.Aligner.Enabled = false
	b.Humanoid.PlatformStand = false
	b.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
	b.Humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
end

-- One flap, by FlightClient's Look rules: cooldown, stamina, not tired or dizzy; weaker with heavy cargo.
local function flap(b, now: number): boolean
	if now - b.LastFlap < LK.FlapCooldown or isDizzy(b, now) or (not boostMode and (b.Stamina < LK.FlapCost or b.Tired)) then
		return false
	end
	b.LastFlap = now
	if not boostMode then
		b.Stamina -= LK.FlapCost
	end
	Sfx.play("Flap", b.Root)
	if not b.Flying then
		startFlying(b)
	end
	local carry = b.Bot:GetAttribute("CarrySpeed") or 1
	b.Velocity += (Vector3.yAxis * LK.FlapUp + b.Facing * LK.FlapForward) * (LK.FlapHeavyShare + (1 - LK.FlapHeavyShare) * carry)
	return true
end

-- Config.Impact, as FlightClient's checkImpact: fast into a wall stuns, bounces and drops the loot.
local function checkImpact(b, dt: number, now: number)
	local I = Config.Impact
	local speed = b.Velocity.Magnitude
	if speed < I.MinSpeed or isDizzy(b, now) then
		return
	end
	local hit = Workspace:Spherecast(b.Root.Position, I.Radius, b.Velocity.Unit * (speed * dt + I.Radius), impactParams)
	if not hit or hit.Normal.Y > I.MaxNormalY then
		return
	end
	local into = -b.Velocity:Dot(hit.Normal)
	if into < I.MinSpeed then
		return
	end
	b.StunUntil = now + I.StunSeconds
	local along = b.Velocity + hit.Normal * into
	b.Velocity = Vector3.new(along.X * I.KeepSpeed, math.min(along.Y, 0), along.Z * I.KeepSpeed) + hit.Normal * into * I.Bounce
	b.LastFlap = now
	b.SpinUntil = b.StunUntil
	b.Aligner.Enabled = false
	local axis = hit.Normal:Cross(Vector3.yAxis)
	b.Root.AssemblyAngularVelocity = (if axis.Magnitude > 0.1 then axis.Unit else Vector3.xAxis) * I.SpinSpeed
	Sfx.play("Dizzy", b.Root)
	CargoService.hit(b.Bot)
	CargoService.forceDrop(b.Bot) -- like the client's Drop on a crash: no Grip
end

local function groundBelow(b, distance: number): boolean
	return Workspace:Raycast(b.Root.Position, Vector3.new(0, -distance, 0), groundParams) ~= nil
end

-- Boost mode's tank, as FlightClient's stepTank: drains while boosting, refills Boost.RegenDelay after the last boost,
-- locks at empty until Boost.RecoverShare.
local function stepTank(b, dt: number, now: number, boosting: boolean, regen: number)
	local full = staminaMax(b.Bot)
	if boosting then
		b.Stamina = math.max(0, b.Stamina - BO.Drain * dt)
		b.BoostSpentAt = now
		b.BoostLocked = b.Stamina <= 0
	elseif now - b.BoostSpentAt >= BO.RegenDelay then
		b.Stamina = math.min(full, b.Stamina + regen * dt)
	end
	if b.BoostLocked and b.Stamina >= full * BO.RecoverShare then
		b.BoostLocked = false
	end
	b.Tired = false
	if b.Boosting ~= boosting then
		b.Boosting = boosting
		b.Bot:SetAttribute("DebugBoost", boosting) -- for playtests and the soak test
	end
end

-- Climb mode's air regen (gliding, sinking, arriving); Boost mode refills through stepTank instead.
local function regenAir(b, dt: number)
	if not boostMode then
		b.Stamina = math.min(staminaMax(b.Bot), b.Stamina + LK.StaminaRegenAir * dt)
	end
end

local function stepFlight(b, dt: number, now: number)
	local root = b.Root
	if not root or root.Anchored then
		return -- no body yet, or in a Pest Control cage
	end
	if not root.Parent then
		b.Bot:LoadCharacter() -- fell out of the world (Workspace.FallenPartsDestroyHeight): respawn, as a player would
		return
	end
	local bot = b.Bot
	local dizzy = isDizzy(b, now)
	local own = { root.Parent, layout.LootFolder }
	impactParams.FilterDescendantsInstances = own
	groundParams.FilterDescendantsInstances = own
	if not b.Flying then
		if boostMode then
			stepTank(b, dt, now, false, F.StaminaRegenGround)
		else
			b.Stamina = math.min(staminaMax(bot), b.Stamina + F.StaminaRegenGround * dt)
			if b.Stamina >= staminaMax(bot) * LK.TiredRecoverShare then
				b.Tired = false -- rested on the ground (the flap below refuses while Tired)
			end
		end
		-- It rests until it has the stamina for a real flight, rather than hopping up and sinking straight back
		-- (Boost mode: flying costs nothing, so it rests only while dizzy or banking).
		-- A carrier standing in its nest's bank zone stays down until the bank completes (Config.Bank.LandSeconds).
		local banking = bot:GetAttribute("Carrying") ~= nil and NestService.findBankNest(root.Position, { bot }) ~= nil
		b.Resting = b.WantFly and (dizzy or banking or (not boostMode and b.Stamina < staminaMax(bot) * B.TakeOffShare))
		if b.WantFly and not b.Resting then
			flap(b, now)
		end
		return
	end
	b.Resting = false
	if b.Humanoid:GetState() ~= Enum.HumanoidStateType.Physics then
		b.Humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end
	checkImpact(b, dt, now)

	local carry = bot:GetAttribute("CarrySpeed") or 1
	local cruise = LK.CruiseSpeed * carry * speedBonus(bot)
	local vel = b.Velocity
	local goal = b.Path[1]
	-- Arrival (Config.Bots.Arrive*): on the last leg to a landing spot and within ArriveSlowRadius of it (flat).
	local spot = b.LandSpot
	local toSpot = if spot then flat(spot - root.Position) else Vector3.zero
	-- Only from above the spot: from below (a nest on a tower), arriving climbed it straight up under the nest's lip;
	-- the powered flight's back-off climb brings it up first.
	local arriving = b.Land and #b.Path == 1 and spot ~= nil and toSpot.Magnitude <= B.ArriveSlowRadius and root.Position.Y > spot.Y
	local overSpot = arriving and toSpot.Magnitude <= B.ArriveStopRadius
	local boosting = false -- only in powered flight below, as a player only boosts while steering
	if dizzy then
		local ease = math.exp(-LK.GlideEase * dt)
		vel = Vector3.new(vel.X * ease, math.max(vel.Y - F.Gravity * dt, -F.DizzySinkSpeed * decreeFall()), vel.Z * ease)
	elseif arriving then
		-- Hover in at ArriveSpeed, holding the approach height; over the spot, centre on it and sink straight down.
		local horizontal, up
		if overSpot then
			horizontal = if toSpot.Magnitude > 0.1 then toSpot.Unit * math.min(B.ArriveSpeed, toSpot.Magnitude * 2) else Vector3.zero
			up = -math.max(B.DescendSpeed, (root.Position.Y - goal.Y) * B.DescendCatchUp) -- quicker while high above
		else
			horizontal = toSpot.Unit * B.ArriveSpeed
			up = math.clamp((goal.Y - root.Position.Y) * 2, -B.DescendSpeed, B.DescendSpeed)
		end
		vel = vel:Lerp(horizontal + Vector3.yAxis * up, 1 - math.exp(-B.ArriveEase * dt))
		regenAir(b, dt)
	elseif not goal or b.Tired then
		-- The no-input glide (Look scheme), turning toward the landing spot if there is one. A tired bird lets go
		-- of the input too (as a player would), so it sinks, gets stamina back in the air and lands to rest.
		local heading = if flat(vel).Magnitude > 1 then flat(vel).Unit else b.Facing
		if goal and flat(goal - root.Position).Magnitude > 0.5 then
			heading = Hawk.turnToward(heading, flat(goal - root.Position).Unit, math.rad(B.TurnRateDegrees) * dt)
		end
		vel = vel:Lerp(heading * LK.GlideSpeed * carry - Vector3.yAxis * LK.GlideSinkSpeed * decreeFall(), 1 - math.exp(-LK.GlideEase * dt))
		regenAir(b, dt)
	else
		local to = goal - root.Position
		local want = if to.Magnitude > 0.1 then to.Unit else b.Facing
		local maxClimb = if b.Tired then -math.rad(LK.TiredGlideDegrees) else math.rad(LK.MaxClimbDegrees) * carry
		local minPitch = if groundBelow(b, B.MinClearance) then 0 else -math.rad(LK.MaxDiveDegrees)
		local pitch = math.clamp(math.asin(math.clamp(want.Y, -1, 1)), minPitch, math.max(minPitch, maxClimb))
		local level = flat(want)
		level = if level.Magnitude > 1e-3 then level.Unit else b.Facing
		-- Too steep to climb straight to (a nest on a tower, slowed by cargo): back off, climbing, until there is
		-- room to reach it at the steepest climb allowed, then turn in. Flying at it would scrape the tower.
		local run = flat(to).Magnitude
		local need = if to.Y > 0 and maxClimb > 0.05 then to.Y / math.tan(maxClimb) else 0
		if b.BackingOff then
			b.BackingOff = run < need * B.ClimbRunShare
		else
			b.BackingOff = need > 0 and run < need * B.ClimbBackOffShare
		end
		if b.BackingOff then
			level = -level
		end
		local aim = level * math.cos(pitch) + Vector3.yAxis * math.sin(pitch)
		local heading = Hawk.turnToward(if vel.Magnitude > 1 then vel.Unit else b.Facing, aim, math.rad(B.TurnRateDegrees) * dt)
		-- Boost mode, as FlightClient: climbs aim lower than cruise; boosting raises the aim (Config.boostTarget).
		local target, accel = cruise, LK.Acceleration
		if boostMode then
			local dashing = now < b.DashUntil
			boosting = b.WantBoost and not dashing and not bot:GetAttribute("InLeaves") and not b.BoostLocked and b.Stamina > 0
			target = cruise * Config.climbSpeedShare(math.asin(math.clamp(heading.Y, -1, 1)), maxClimb)
			if boosting then
				target, accel = Config.boostTarget(target, carry), BO.Acceleration
			end
		end
		local speed = vel.Magnitude - heading.Y * LK.SlopeGravity * dt
		speed = if speed < target then math.min(target, speed + accel * dt) else math.max(target, speed - LK.Drag * dt)
		speed = math.min(speed, LK.MaxSpeed * carry * speedBonus(bot))
		if bot:GetAttribute("InLeaves") then
			speed = math.min(speed, cruise)
		end
		vel = heading * speed
		if not boostMode and vel.Y > 0 and speed <= cruise + 0.5 then
			b.Stamina = math.max(0, b.Stamina - vel.Y * LK.ClimbDrain * dt)
		elseif vel.Y < -1 then
			regenAir(b, dt)
		end
		b.Velocity = vel
		-- Flaps only while it has stamina to spare: flapping at every chance ran bots dry and grounded them.
		-- Boost mode: flaps are free.
		if to.Y > B.FlapBelowStuds and (boostMode or b.Stamina >= staminaMax(bot) * B.FlapReserveShare) and flap(b, now) then
			vel = b.Velocity
		end
	end
	if boostMode then
		stepTank(b, dt, now, boosting, BO.RegenAir)
	elseif b.Stamina <= 0 then
		b.Tired = true
	elseif b.Stamina >= staminaMax(bot) * LK.TiredRecoverShare then
		b.Tired = false
	end
	if now >= b.WindupUntil and now < b.DashUntil then
		vel = b.DashDir * Config.Combat.DashSpeed + Vector3.new(0, vel.Y, 0) -- the peck dash
	end
	if root.Position.Y > F.MaxAltitude and vel.Y > 0 then
		vel = flat(vel)
	end
	b.Velocity = vel
	b.Mover.VectorVelocity = vel

	if flat(vel).Magnitude > 2 then
		b.Facing = flat(vel).Unit
	end
	local lean = if now < b.WindupUntil then -math.rad(Config.Combat.WindupLeanDegrees) else math.rad(LK.LeanDegrees) * math.clamp(flat(vel).Magnitude / LK.CruiseSpeed, 0, 1)
	b.Aligner.CFrame = CFrame.lookAt(Vector3.zero, b.Facing) * CFrame.Angles(-lean, 0, 0)
	b.Aligner.Enabled = now >= b.SpinUntil

	-- Land when sinking onto something solid, as FlightClient's tryLanding; arriving, only over the spot. Sinking onto
	-- something the landing ray ignores (the food itself) also lands: it is pushing down but no longer moving down.
	local blocked = overSpot and vel.Y < -B.DescendSpeed / 2 and root.AssemblyLinearVelocity.Y > -1
	if vel.Y <= 0 and now - b.LastFlap > 0.25 and (not arriving or overSpot) and (blocked or groundBelow(b, F.LandCheckDistance)) then
		stopFlying(b)
		if overSpot then
			-- Landed on purpose: stay down until the job (landAt) says otherwise. Without this the ground step flapped it
			-- straight back up before think ran (Boost mode no longer rests it for stamina), so it hovered "stuck".
			b.WantFly = false
		end
	end
end

-- Body -----------------------------------------------------------------------

local function refreshIgnore()
	local ignore = { layout.LootFolder, layout.HumanFolder, botFolder }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local scattered = Workspace:FindFirstChild("ScatteredPigeons")
	if scattered then
		table.insert(ignore, scattered)
	end
	BotRoutes.setIgnore(ignore)
end

-- LoadCharacter for a bot: the player's pigeon character, on its nest.
local function spawnBody(bot)
	local b = brains[bot]
	if not b then
		return
	end
	local model = PigeonModel.build(true)
	model.Name = bot.Name
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	humanoid.DisplayName = bot.DisplayName
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 0
	local attachment = Instance.new("Attachment")
	attachment.Name = "FlightAttachment"
	attachment.Parent = root
	local mover = Instance.new("LinearVelocity")
	mover.Name = "FlightMover"
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	mover.MaxForce = 1e6
	mover.Enabled = false
	mover.Parent = root
	local aligner = Instance.new("AlignOrientation")
	aligner.Name = "FlightAligner"
	aligner.Mode = Enum.OrientationAlignmentMode.OneAttachment
	aligner.Attachment0 = attachment
	aligner.MaxTorque = 1e6
	aligner.Responsiveness = F.TurnResponsiveness
	aligner.Enabled = false
	aligner.Parent = root

	model:PivotTo(CFrame.new((homeOf(bot) or layout.NestPosition) + Vector3.new(0, 4, 0)))
	model.Parent = botFolder
	root:SetNetworkOwner(nil) -- the server flies it

	if b.Target and b.HoldEnds then
		CargoService.holdEnd(bot, b.Target) -- the old body's grab hold ends with it (as endHold, defined below)
	end
	local fresh = newBrain(bot, b.Personality)
	fresh.Root, fresh.Humanoid, fresh.Mover, fresh.Aligner = root, humanoid, mover, aligner
	fresh.Stamina = staminaMax(bot)
	fresh.Bad = b.Bad
	brains[bot] = fresh
	Birds.setCharacter(bot, model)
end

-- Where to go -------------------------------------------------------------------

local function setGoal(b, goal: Vector3?, land: boolean?)
	b.Land = land == true
	if not b.Land then
		b.LandSpot = nil
	end
	if not goal then
		b.Goal, b.Path = nil, {}
		return
	end
	if b.Goal and (b.Goal - goal).Magnitude < B.NodeMergeStuds and #b.Path > 0 then
		b.Goal = goal
		b.Path[#b.Path] = goal -- a moving target (a snacker, a raider): keep the route, move its end
		return
	end
	b.Goal = goal
	b.BackingOff = false
	b.Path = BotRoutes.route(b.Root.Position, goal)
	b.StuckPos, b.StuckAt = b.Root.Position, os.clock()
end

-- Playtest aid: the bot Folder's Step attribute says what it is doing now ("ToFood", "LandingNest", "Holding",
-- ...), with " tired" while out of stamina and " stuck" while the stuck check has fired on it.
local function setStep(b, step: string)
	local text = step .. (if b.Tired then " tired" else "") .. (if b.StuckFlag then " stuck" else "")
	if b.Bot:GetAttribute("Step") ~= text then
		b.Bot:SetAttribute("Step", text)
	end
end

-- Fly to `spot` and land on it (`what` names it for Step: "Food", "Nest", "Perch"). Returns true once standing
-- within `radius` of it.
local function landAt(b, spot: Vector3, radius: number, what: string): boolean
	local root = b.Root
	if grounded(b) and (root.Position - spot).Magnitude <= radius then
		b.WantFly = false
		setGoal(b, nil)
		setStep(b, "At" .. what)
		return true
	end
	b.WantFly = true
	-- Come in above the spot, or level with it when something is overhead (food under an awning, roof or canopy).
	local above = spot + Vector3.new(0, B.ApproachHeight, 0)
	if not BotRoutes.clear(spot + Vector3.new(0, B.UnderRoofHeight, 0), above) then
		above = spot + Vector3.new(0, B.UnderRoofHeight, 0)
	end
	-- stepFlight's arrival does the rest: slow within ArriveSlowRadius of the spot, then straight down onto it.
	b.LandSpot = spot
	setGoal(b, above, true)
	setStep(b, (if flat(spot - root.Position).Magnitude <= B.ArriveSlowRadius then "Landing" else "To") .. what)
	return false
end

local function stepRoute(b, now: number)
	local root = b.Root
	-- A grounded bot whose job wants it in the air counts too: if it cannot take off, the stuck check says so. Resting
	-- (for stamina, dizzy, or holding a bank) is waiting on purpose, not stuck.
	if not b.Goal or (not b.Flying and (not b.WantFly or b.Resting)) then
		b.StuckPos, b.StuckAt, b.StuckFlag = root.Position, now, false
		return
	end
	while #b.Path > 1 and (b.Path[1] - root.Position).Magnitude < B.NodeMergeStuds / 2 do
		table.remove(b.Path, 1)
	end
	if #b.Path > 1 and flat(b.Goal - root.Position).Magnitude < B.NodeMergeStuds then
		b.Path = { b.Goal } -- this close, the last waypoints only lead it round in circles (the landing needs #Path == 1)
	end
	if #b.Path > 1 and now - b.LastClear >= B.ClearCheckSeconds then
		b.LastClear = now
		if BotRoutes.clear(root.Position, b.Goal) then
			b.Path = { b.Goal }
		end
	end
	if (root.Position - b.StuckPos).Magnitude >= B.StuckStuds then
		b.StuckPos, b.StuckAt, b.StuckFlag = root.Position, now, false
	elseif now - b.StuckAt > B.StuckSeconds then
		b.StuckAt, b.StuckFlag = now, true
		count(b, "Stuck")
		if not b.Flying then
			-- On the ground and not taking off (tired, dizzy, caged): stand it up so the next flap starts clean.
			b.Humanoid.PlatformStand = false
			b.Humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		end
		local node = BotRoutes.nearest(root.Position)
		if node then
			b.Path = BotRoutes.route(node, b.Goal)
			table.insert(b.Path, 1, node)
		end
	end
end

-- What a player can see ---------------------------------------------------------

local function promptOf(part: BasePart): ProximityPrompt?
	return part:FindFirstChildOfClass("ProximityPrompt")
end

local function reachOf(part: BasePart): number
	return Config.Cargo.GrabDistance + math.max(part.Size.X, part.Size.Y, part.Size.Z) / 2 - B.GrabMargin
end

local function freeLoot(part: Instance): boolean
	local prompt = part:IsA("BasePart") and promptOf(part)
	return prompt ~= nil and prompt.Enabled and (part:GetAttribute("LiftNow") or 0) == 0
end

local function birdByUserId(userId: number)
	for _, bird in Birds.all() do
		if bird.UserId == userId then
			return bird
		end
	end
	return nil
end

local function nestTop(part: BasePart): Vector3
	return part.Position + Vector3.new(0, part.Size.Y / 2, 0)
end

-- Trophies resting on other nests that this bot may take now (no lock, shield or repeat-raid wait).
-- The Opportunist only looks at nests whose owner is far from home.
local function raidable(b): { any }
	local bot = b.Bot
	local now = serverNow()
	local list = {}
	local nests = layout.Root:FindFirstChild("Nests")
	for _, nest in if nests then nests:GetChildren() else {} do
		local ownerId = nest:GetAttribute("OwnerId")
		local owner = ownerId and ownerId ~= bot.UserId and birdByUserId(ownerId)
		if not owner then
			continue
		end
		local open = (nest:GetAttribute("LockedUntil") or 0) <= now
			and (nest:GetAttribute("JoinShieldUntil") or 0) <= now
			and (nest:GetAttribute("RaidShieldUntil") or 0) <= now
			and (bot:GetAttribute(Config.raidCooldownAttribute(ownerId)) or 0) <= now
			and (owner:GetAttribute("RaidFreeUntil") or 0) <= now -- a first-timer's first minutes (FirstMinute)
		local ownerRoot = rootOf(owner)
		local far = not ownerRoot or (ownerRoot.Position - nestTop(nest)).Magnitude >= B.OwnerFarStuds
		if open and (far or b.Personality ~= "Opportunist") then
			for _, part in layout.LootFolder:GetChildren() do
				if part:GetAttribute("TrophyOwner") == ownerId and freeLoot(part) and (part.Position - nestTop(nest)).Magnitude <= Config.Raid.NestRadius then
					table.insert(list, { Part = part, Position = part.Position, Weight = part:GetAttribute("Weight") or 0, Value = part:GetAttribute("Value") or 0 })
				end
			end
		end
	end
	return list
end

local function food(b): { any }
	local list = {}
	local now = os.clock()
	local craving = b.Bot:GetAttribute("CravingLoot") -- its chick's craving (CravingService), a food name
	for _, part in layout.LootFolder:GetChildren() do
		if not part:GetAttribute("TrophyOwner") and freeLoot(part) and (b.Bad[part] or 0) < now then
			local value = part:GetAttribute("Value") or 0
			if craving and Config.getLoot(part.Name).Name == craving then
				value *= B.CravingBias
			end
			table.insert(list, { Part = part, Position = part.Position, Weight = part:GetAttribute("Weight") or 0, Value = value })
		end
	end
	return list
end

-- A danger near this bot: a human chasing it, the hawk on the hunt nearby, or a hit just now. Returns where from.
local function danger(b): Vector3?
	local root = b.Root
	if b.HitFrom then
		local from = b.HitFrom
		b.HitFrom = nil
		return from
	end
	for _, body in CollectionService:GetTagged("FlockHeistHuman") do
		if body:GetAttribute("TargetId") == b.Bot.UserId and body:GetAttribute("State") == "Chase" and (body.Position - root.Position).Magnitude <= B.HumanDangerStuds then
			return body.Position
		end
	end
	for _, thing in CollectionService:GetTagged("FlockHeistMapEvent") do
		local state = thing:GetAttribute("State")
		if thing:IsA("BasePart") and (state == "Stalk" or state == "Warn" or state == "Dive") and flat(thing.Position - root.Position).Magnitude <= B.HawkDangerStuds then
			return thing.Position
		end
	end
	return nil
end

local function nearestLeaves(from: Vector3): BasePart?
	local best, bestDistance = nil, math.huge
	for _, box in CollectionService:GetTagged("Canopy") do
		if box:IsA("BasePart") and box:IsDescendantOf(Workspace) and (box.Position - from).Magnitude < bestDistance then
			best, bestDistance = box, (box.Position - from).Magnitude
		end
	end
	return best
end

local function perchSpot(b): Vector3?
	local spots = Workspace:FindFirstChild("GrowthSpots")
	local perches = spots and spots:FindFirstChild("Perches")
	if perches and sharedFolder:GetAttribute("GrowthMode") == "WildPigeons" and #perches:GetChildren() > 0 then
		local list = perches:GetChildren()
		local perch = list[math.random(#list)]
		return perch.Position + Vector3.new(0, perch.Size.Y / 2, 0)
	end
	return homeOf(b.Bot)
end

-- Jobs ------------------------------------------------------------------------------

local function schedule(b, job: string?, data)
	b.Pending = { Job = job, Data = data, At = os.clock() + B.ReactMin + math.random() * (B.ReactMax - B.ReactMin) }
end

local function endHold(b)
	if b.Target and b.HoldEnds then
		CargoService.holdEnd(b.Bot, b.Target)
	end
	b.HoldEnds = nil
end

local function startJob(b, job: string?, data)
	endHold(b)
	b.Job, b.JobData, b.JobStarted, b.Target, b.JobEnds = job, data, os.clock(), nil, nil
	b.Bot:SetAttribute("Job", job) -- for playtests: the bot's Folder in ReplicatedStorage.FlockHeist.Bots shows it
end

local function finishJob(b)
	startJob(b, nil, nil)
	b.Finished = true
end

-- After a bank: Cowards lock, others sometimes; in Shop growth it buys Lift when it can, like a player would.
local function afterBank(b)
	local p = B.Personalities[b.Personality]
	if math.random() < p.LockChance and b.Bot:GetAttribute("LockState") == "Ready" then
		NestService.lock(b.Bot)
	end
	if sharedFolder:GetAttribute("GrowthMode") ~= "WildPigeons" and math.random() < B.BuyChance then
		local stats = b.Bot:FindFirstChild("leaderstats")
		local crumbs = stats and stats:FindFirstChild("Crumbs")
		local level = b.Bot:GetAttribute("LiftLevel") or 1
		if crumbs and level < Config.Stats.Lift.MaxLevel and crumbs.Value >= Config.statCost("Lift", level) then
			StatService.buy(b.Bot, "Lift")
		end
	end
end

-- Grab `part`: land in reach, hold the grab for its hold time, then take it. Returns true while still trying.
local function goGrab(b, part: BasePart, now: number): boolean
	local root = b.Root
	local reach = reachOf(part)
	local trophy = part:GetAttribute("TrophyOwner")
	local inReach = (root.Position - part.Position).Magnitude <= reach
	if inReach and b.Flying and flat(part.Position - root.Position).Magnitude <= B.ArriveStopRadius then
		-- Over it and in reach: let go of the air and drop. Sinking onto the food itself bounced it back up (the food
		-- collides, and the landing ray ignores loot), so it never landed.
		stopFlying(b)
	end
	if not inReach or b.Flying then
		endHold(b)
		landAt(b, part.Position, reach, "Food")
		return true
	end
	b.WantFly = false
	if not b.HoldEnds then
		b.HoldEnds = now + (if trophy == b.Bot.UserId then 0 else Config.grabSeconds(part:GetAttribute("Weight") or 0, trophy ~= nil))
		CargoService.holdBegin(b.Bot, part)
	end
	setStep(b, "Holding")
	if now < b.HoldEnds then
		return true
	end
	b.HoldEnds = nil
	CargoService.grab(b.Bot, part)
	if b.Bot:GetAttribute("Carrying") and (part:GetAttribute("LiftNow") or 0) < (part:GetAttribute("Weight") or 0) then
		CargoService.forceDrop(b.Bot) -- too heavy for its Lift: it lets go, like a player would
		b.Bad[part] = os.clock() + B.BadLootSeconds
		return false
	end
	return b.Bot:GetAttribute("Carrying") == nil
end

local function goHome(b)
	local home = homeOf(b.Bot)
	if home then
		-- Aims for the centre of the bank zone (nest.Top); anywhere inside it counts, and stepFlight keeps a carrier
		-- there until the bank completes.
		landAt(b, home, Config.Raid.NestRadius, "Nest")
	end
end

local function peckAt(b, at: Vector3, now: number)
	local bot = b.Bot
	if (bot:GetAttribute("PeckReadyAt") or 0) > serverNow() or isDizzy(b, now) then
		return
	end
	local toward = flat(at - b.Root.Position)
	b.Facing = if toward.Magnitude > 0.1 then toward.Unit else b.Facing
	if not b.Flying then
		startFlying(b) -- the client's dash also takes off from the ground
	end
	CombatService.peck(bot)
	count(b, "Pecks")
	b.WindupUntil = now + Config.Combat.WindupSeconds
	b.DashUntil = b.WindupUntil + Config.Combat.DashSeconds
	b.DashDir = b.Facing
end

local function stepJob(b, now: number)
	local bot = b.Bot
	local job, data = b.Job, b.JobData
	local carrying = bot:GetAttribute("Carrying") ~= nil

	if job == "Flee" then
		if now >= b.JobEnds then
			finishJob(b)
		elseif data.Leaves then
			setGoal(b, data.Leaves.Position, false)
			b.WantFly = true
			setStep(b, "FleeLeaves")
		else
			local away = flat(b.Root.Position - data.From)
			away = if away.Magnitude > 0.1 then away.Unit else b.Facing
			local spot = b.Root.Position + away * B.FleeDistance
			setGoal(b, Vector3.new(spot.X, math.min(F.MaxAltitude - B.ApproachHeight, b.Root.Position.Y + B.ApproachHeight), spot.Z), false)
			b.WantFly = true
			setStep(b, "FleeAway")
		end
		return
	end

	-- Anything in its claws goes home first (fresh food, a raided trophy, its own trophy won back).
	if carrying then
		goHome(b)
		return
	end

	if job == "Gather" or job == "Raid" then
		local part = b.Target
		local valid = part and part.Parent and freeLoot(part) and (b.Bad[part] or 0) < now
		if valid and job == "Raid" then
			valid = false
			for _, loot in raidable(b) do
				valid = valid or loot.Part == part
			end
		end
		if not valid then
			endHold(b)
			local p = b.Personality
			local list = if job == "Raid" then raidable(b) else food(b)
			local lift = bot:GetAttribute("Lift") or Config.Lift.Base
			local pick = BotBrain.pickLoot(list, p, b.Root.Position, homeOf(bot), lift, math.random(), if job == "Raid" then 1 else math.random())
			if not pick then
				finishJob(b)
				return
			end
			b.Target = pick.Part
		end
		if not goGrab(b, b.Target, now) and not bot:GetAttribute("Carrying") then
			b.Target = nil -- too heavy or taken: look again next time
		end
	elseif job == "Defend" then
		local thief = data and data.Thief
		local thiefRoot = thief and thief.Parent and thief:GetAttribute("Carrying") and rootOf(thief)
		if thiefRoot and now < b.JobEnds then
			b.WantFly = true
			setGoal(b, thiefRoot.Position, false)
			setStep(b, "ChaseThief")
			local beak = b.Root.Position + b.Facing * Config.Combat.BeakOffset
			if (thiefRoot.Position - beak).Magnitude <= Config.Combat.HitRange then
				peckAt(b, thiefRoot.Position, now)
			end
			return
		end
		if data and data.Thief then
			-- Gave up (or the thief got away): guard home for the rest.
			b.JobData = nil
			b.JobEnds = now + B.GuardSeconds
		end
		goHome(b)
		if now >= b.JobEnds then
			finishJob(b)
		elseif grounded(b) then
			-- On guard: peck a bird landing on the nest, lock when the personality would.
			for _, other in Birds.all() do
				local root = other ~= bot and rootOf(other)
				if root and (root.Position - b.Root.Position).Magnitude <= Config.Combat.DefenderRange then
					peckAt(b, root.Position, now)
				end
			end
			if not b.LockTried then
				b.LockTried = true
				if math.random() < B.Personalities[b.Personality].LockChance and bot:GetAttribute("LockState") == "Ready" then
					NestService.lock(bot)
				end
			end
		end
	elseif job == "Perch" then
		if data.Spot then
			if landAt(b, data.Spot, Config.Growth.RecruitRadius / 2, "Perch") and not b.JobEnds then
				b.JobEnds = now + B.PerchMinSeconds + math.random() * (B.PerchMaxSeconds - B.PerchMinSeconds)
			end
		end
		if not data.Spot or (b.JobEnds and now >= b.JobEnds) then
			startJob(b, nil, nil) -- rested: no second rest in a row
		end
	elseif job == "Rest" then
		goHome(b)
	end
end

-- When a bot spends boost (Flight Boost Design): fleeing; chasing a raider within BoostChaseRadius; carrying home
-- after a danger; racing to a Shiny-or-better (Roll) or announced (Rare) loot while the tank is above BoostRaceShare.
-- stepFlight still refuses it while arriving, dizzy, dashing, in leaves or locked.
local function wantsBoost(b, now: number): boolean
	local bot = b.Bot
	if b.Job == "Flee" then
		return true
	end
	if bot:GetAttribute("Carrying") ~= nil then
		return now < b.DangerUntil
	end
	if b.Job == "Defend" then
		local thief = b.JobData and b.JobData.Thief
		local thiefRoot = thief and thief.Parent and rootOf(thief)
		return thiefRoot ~= nil and (thiefRoot.Position - b.Root.Position).Magnitude <= B.BoostChaseRadius
	end
	-- A race stops at BoostRaceShare and waits for a full tank before the next, not a 0.2 s blip each time it refills past it.
	local full = staminaMax(bot)
	if b.Stamina <= full * B.BoostRaceShare then
		b.RaceSpent = true
	elseif b.Stamina >= full then
		b.RaceSpent = false
	end
	local part = b.Target
	local special = part ~= nil and (part:GetAttribute("Roll") ~= nil or part:GetAttribute("Rare") ~= nil)
	return special and not b.RaceSpent
end

local function think(b, now: number)
	local bot = b.Bot
	if not b.Root or not b.Root.Parent then
		return
	end
	local carrying = bot:GetAttribute("Carrying") ~= nil
	-- Carrying stopped: banked at home (it stood on its nest) or lost on the way.
	if b.WasCarrying and not carrying then
		local home = homeOf(bot)
		if home and grounded(b) and (b.Root.Position - home).Magnitude <= Config.Raid.NestRadius + B.BankSlackStuds then
			afterBank(b)
			count(b, if b.CarriedTrophy then "Raids" else "Banks")
		end
		if b.Job ~= "Flee" then
			finishJob(b)
		end
	end
	if carrying and not b.WasCarrying then
		b.CarriedTrophy = b.Target ~= nil and b.Target:GetAttribute("TrophyOwner") ~= nil
	end
	b.WasCarrying = carrying

	if not running() then
		b.WantBoost = false
		if b.Job ~= "Rest" then
			b.Pending = nil
			startJob(b, "Rest", nil)
		end
		stepJob(b, now)
		return
	elseif b.Job == "Rest" then
		startJob(b, nil, nil)
	end

	-- A danger: flee (FleeChance), after the reaction delay, so a dodge can come late.
	local from = danger(b)
	if from then
		b.DangerUntil = now + B.FleeSeconds -- a carrier boosts home for as long as a flee would last
	end
	if from and b.Job ~= "Flee" and now >= b.DangerQuietUntil and not (b.Pending and b.Pending.Job == "Flee") then
		b.DangerQuietUntil = now + B.FleeSeconds
		local p = B.Personalities[b.Personality]
		if math.random() < p.FleeChance then
			-- Every bot prefers leaves within FleeDistance; a bird that hides in leaves goes to the nearest at any distance.
			local leaves = nearestLeaves(b.Root.Position)
			if leaves and not p.HidesInLeaves and (leaves.Position - b.Root.Position).Magnitude > B.FleeDistance then
				leaves = nil
			end
			schedule(b, "Flee", { From = from, Leaves = leaves })
		end
	end

	if b.Pending and now >= b.Pending.At then
		local pending = b.Pending
		b.Pending = nil
		startJob(b, pending.Job, pending.Data)
		if b.Job == "Flee" then
			b.JobEnds = now + (if pending.Data.Leaves then B.HideSeconds else B.FleeSeconds)
		elseif b.Job == "Defend" then
			b.LockTried = false
			b.JobEnds = now + (if pending.Data and pending.Data.Thief
				then B.DefendGiveUpMin + math.random() * (B.DefendGiveUpMax - B.DefendGiveUpMin)
				else B.GuardSeconds)
		elseif b.Job == "Perch" then
			b.JobData = { Spot = perchSpot(b) }
		end
	end

	if b.Job == nil and not b.Pending then
		if carrying then
			schedule(b, "Gather", nil) -- whatever it holds goes home
		elseif b.Finished and math.random() < B.PerchChance then
			schedule(b, "Perch", nil)
		else
			schedule(b, BotBrain.chooseJob(b.Personality, #raidable(b) > 0, math.random()), nil)
		end
		b.Finished = false
	end

	if b.Job and b.Job ~= "Flee" and now - b.JobStarted > B.JobGiveUpSeconds and not carrying then
		if b.Target then
			b.Bad[b.Target] = now + B.BadLootSeconds -- could not reach it in time: try other loot first
		end
		finishJob(b)
	end
	if b.Job then
		stepJob(b, now)
	else
		b.WantFly = false
		setStep(b, "Idle")
	end
	stepRoute(b, now)
	b.WantBoost = boostMode and wantsBoost(b, now)
	bot:SetAttribute("DebugTank", math.floor(b.Stamina))
	-- For the admin debug view (AdminClient): where it is headed and what that is.
	local thief = b.Job == "Defend" and b.JobData and b.JobData.Thief
	bot:SetAttribute("DebugTargetAt", b.LandSpot or b.Goal)
	bot:SetAttribute("DebugTarget", if b.Target then b.Target.Name elseif thief then thief.DisplayName elseif b.Goal then b.Job else nil)
end

-- Roster --------------------------------------------------------------------------------

local function removeBot(bot)
	if brains[bot] then
		endHold(brains[bot]) -- never left in a cargo's Holders
	end
	brains[bot] = nil
	Birds.removeBot(bot) -- every service's leave handling (drops its loot)
	NestService.release(bot) -- then its nest and trophies, as DataService does for a player
end

local function addBot(slot: number)
	local used = {}
	for _, bot in Birds.bots() do
		used[bot.Name] = true
	end
	local free = {}
	for _, name in B.Names do
		if not used[name] then
			table.insert(free, name)
		end
	end
	local name = if #free > 0 then free[math.random(#free)] else "Bot " .. slot
	local personality = B.Lineup[(slot - 1) % #B.Lineup + 1]
	local userId = nextUserId
	nextUserId -= 1
	local bot = Birds.newBot(name, userId, spawnBody)
	brains[bot] = newBrain(bot, personality)
	bot:SetAttribute("Personality", personality) -- for playtests (Explorer, admin)
	bot:SetAttribute("DataLoaded", true) -- it has no save to wait for (StatService.buy checks this)
	return bot
end

-- Public API -------------------------------------------------------------------------------

-- Match start (Main's ResetWorld, before the other resets): bots join or leave so players + bots = FillTo.
function BotService.fill()
	if not layout then
		return
	end
	local want = if B.Enabled then math.max(0, B.FillTo - #Players:GetPlayers()) else 0
	local list = Birds.bots()
	while #list > want do
		removeBot(table.remove(list)) -- the newest leaves first
	end
	while #list < want do
		table.insert(list, addBot(#list + 1))
	end
end

-- A swat, peck or hawk hit this bot from `from`: FlightClient's Swatted knockback, then it may flee.
function BotService.knockback(bot, from: Vector3, scale: number?)
	local b = brains[bot]
	if not b or not b.Root then
		return
	end
	if not b.Flying then
		startFlying(b)
	end
	local K = Config.Knockback
	local away = flat(b.Root.Position - from)
	away = if away.Magnitude > 0.1 then away.Unit else -b.Root.CFrame.LookVector
	b.Velocity = (away * K.Speed + Vector3.new(0, K.Up, 0)) * (scale or 1)
	b.LastFlap = os.clock()
	b.SpinUntil = os.clock() + K.SpinSeconds
	b.Aligner.Enabled = false
	b.Root.AssemblyAngularVelocity = Vector3.new(0, K.SpinSpeed, 0)
	b.HitFrom = from
end

-- Fizzing soda: the same sideways push a player's client gets (Jolt).
function BotService.push(bot, push: Vector3)
	local b = brains[bot]
	if b and b.Flying then
		b.Velocity += push
	end
end

-- Its nest is being raided (`thief` lifted a trophy). It may come home to peck the thief (AnswerRaid).
function BotService.onRaidAlert(bot, thief)
	local b = brains[bot]
	if not b or not thief or b.Job == "Defend" or bot:GetAttribute("Carrying") then
		return
	end
	if math.random() < B.Personalities[b.Personality].AnswerRaid then
		schedule(b, "Defend", { Thief = thief })
	end
end

function BotService.init(options)
	layout = options.Layout
	local folder = Instance.new("Folder")
	folder.Name = "Bots"
	folder.Parent = layout.Root
	botFolder = folder
	refreshIgnore()
	BotRoutes.build(layout)

	-- A player who joins mid-match and finds no free nest spot takes the newest bot's.
	Players.PlayerAdded:Connect(function(player)
		task.defer(function()
			local list = Birds.bots()
			if player.Parent and not NestService.nestOf(player) and #list > 0 then
				removeBot(list[#list])
				NestService.assign(player)
			end
		end)
	end)

	local sinceThink, sinceIgnore = 0, 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, b in brains do
			if b.Root then
				Guard.run("Bot flight", stepFlight, b, dt, now)
			end
		end
		sinceIgnore += dt
		if sinceIgnore >= B.IgnoreRefreshSeconds then
			sinceIgnore = 0
			refreshIgnore()
		end
		sinceThink += dt
		if sinceThink >= B.ThinkSeconds then
			sinceThink = 0
			for _, b in brains do
				Guard.run("Bot think", think, b, now)
			end
		end
	end)
end

return BotService
