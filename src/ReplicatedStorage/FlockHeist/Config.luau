--!nonstrict
-- Flock Heist: every tuning number lives here.
-- Change a value, press Play, feel the difference. Nothing else needs editing to retune.

local Config = {}

Config.Flight = {
	FlapImpulse = 38, -- upward speed a flap gives you (studs/s)
	FlapCooldown = 0.18, -- seconds between flaps
	FlapCost = 4, -- stamina per flap
	Gravity = 70, -- pull while airborne (studs/s^2). Roblox default is 196, so birds feel floaty
	GlideSinkSpeed = 9, -- fastest you fall while gliding (the default airborne state)
	DiveSinkSpeed = 60, -- fastest you fall while holding Dive
	DizzySinkSpeed = 25, -- fall speed after being swatted
	CruiseSpeed = 46, -- level flight speed (studs/s)
	DiveSpeed = 80, -- horizontal speed while diving
	Acceleration = 5, -- how quickly horizontal speed reaches the target (higher = snappier)
	TurnResponsiveness = 25, -- how quickly the body turns to face travel direction
	LeanDegrees = 10, -- forward lean at full speed (40 for the old avatar; the pigeon flies level)
	StaminaMax = 100,
	StaminaRegenGround = 45, -- per second while standing
	StaminaRegenGlide = 6, -- per second while gliding
	LandCheckDistance = 2.0, -- ground distance below the root that counts as landing, at 1x (times the bird scale)
	MaxAltitude = 120, -- layout v2: keeps flight near the cover (was 260)
	LeafSpeed = 0.6, -- flight speed (cruise and top) while the bird is in leaves (InLeaves, Config.Leaves)
	-- Crash landing: a bird still falling from a wall crash (Config.Impact) that reaches the ground splats.
	SplatSeconds = 1.0, -- lies flat this long: no moving, no flapping
	SplatHopSpeed = 14, -- then hops up with this upward speed (studs/s)
	SplatFeathers = 10, -- feathers in the puff when it hits the ground
	SplatStarRate = 10, -- dizzy stars per second over its head while it lies there
	SplatStarHeight = 2.0, -- studs above the root, at 1x (times the bird scale)
	-- "Look": fly where the camera looks (Config.FlyLook). "Classic": hold-to-flap, Ctrl dives (the table above).
	-- In Studio, Config.FlyLook.SwapKey swaps the two mid-session.
	Scheme = "Look",
	-- Look scheme only. "Boost": stamina is a tank you hold Boost to spend on speed; climbing is free but slower
	-- (Config.Boost, docs/02 Build/Flight Boost Design.md). "Climb": the old rules, stamina pays for climbs and flaps.
	StaminaMode = "Boost",
	-- On the ground (both schemes): a tap of Space / Flap hops; holding it or pressing again mid-hop takes off.
	HopHeight = 4, -- studs
	HopHoldSeconds = 0.25, -- hold this long on the ground to take off
}

-- "Fly where you look" tuning (Config.Flight.Scheme = "Look"). Speeds in studs/s, angles in degrees.
-- Shared with Classic and kept above: DizzySinkSpeed, StaminaMax, StaminaRegenGround, LandCheckDistance, MaxAltitude.
Config.FlyLook = {
	-- Speed and momentum
	CruiseSpeed = 46, -- powered flight speed, same as Classic's CruiseSpeed
	MaxSpeed = 95, -- dive cap (Classic dove at about 80 across and 60 down)
	Acceleration = 30, -- studs/s^2 the wings add while below cruise
	Drag = 12, -- studs/s^2 bled off while above cruise, so dive speed lasts
	SlopeGravity = 45, -- studs/s^2 along the path: a straight-down dive gains this, a straight-up climb loses it
	AimPitchOffsetDegrees = 15, -- aim this far above the camera's centre line (the default camera looks ~15 down at the bird)
	TurnRate = 4, -- how fast the flight path swings toward where you aim (higher = snappier)
	MaxClimbDegrees = 45, -- steepest climb with an empty beak; times the cargo's speed share when carrying
	MaxDiveDegrees = 80, -- steepest dive
	-- No input: a slow, sinking glide, so grabs and nest landings stay precise
	GlideSpeed = 16,
	GlideSinkSpeed = 9, -- Classic's GlideSinkSpeed
	GlideEase = 1.5, -- how fast speed settles into the glide (higher = sooner)
	-- Ground skim: inside the skim zone the steepest allowed dive shrinks toward SkimMinShare of MaxDiveDegrees.
	-- The zone is SkimHeight deep, or SkimSeconds of the current sink speed if that is deeper.
	SkimHeight = 25,
	SkimSeconds = 2,
	SkimMinShare = 0.1,
	SkimPullRate = 10,-- how fast the path levels out inside the zone (higher = harder pull-up)
	-- Flap: one burst per tap of Space or the Flap button
	FlapUp = 30, -- upward speed added
	FlapForward = 10, -- forward speed added
	FlapHeavyShare = 0.55, -- a flap's strength at the heaviest cargo, as a share of full (Classic's rule)
	FlapCost = 10, -- stamina per flap
	FlapCooldown = 0.4,
	-- Stamina
	ClimbDrain = 0.8, -- stamina per stud of height gained on wing power (climbing on spare dive speed is free)
	StaminaRegenAir = 10, -- per second while gliding (no input) or descending
	TiredGlideDegrees = 8, -- at zero stamina the path must slope down at least this much...
	TiredRecoverShare = 0.25, -- ...and no climbing or flapping until stamina is back to this share of max
	-- Body
	LeanDegrees = 10, -- forward lean at cruise, as Classic
	BodyPitchShare = 0.8, -- how much of the climb/dive angle the body shows
	BankMaxDegrees = 40,
	BankPerTurnRate = 0.6, -- bank share per radian/s of turning (1 = full bank at 1 rad/s)
	BankEase = 6, -- how fast the roll follows (higher = snappier)
	-- Camera
	CameraSpring = 10, -- follow spring stiffness (rad/s; higher = tighter)
	CameraLagMax = 5, -- the camera never trails the bird by more than this (studs)
	FovSpeedBoost = 8, -- field of view added at MaxSpeed (none at cruise)
	DiveFovBoost = 10, -- added on top while diving (steep and fast), like Classic's Dive key
	DivePitchDegrees = 35, -- "diving" for the camera and wind: nose down at least this much...
	DiveFxSpeed = 55, -- ...and at least this fast
	FovEase = 4,
	SwapKey = Enum.KeyCode.F7, -- Studio only: swap Look and Classic
	Crosshair = 14, -- the ring shown instead of the mouse cursor while the camera is locked (pixels)
	CrosshairOpacity = 0.85,
	CursorKey = Enum.KeyCode.LeftAlt, -- PC: toggles the camera (walking and flying) between locked (mouse aims) and free (cursor moves, right-drag turns)
}

-- Boost (Config.Flight.StaminaMode = "Boost", Look scheme): hold Boost (Left Shift, L2, the phone's Boost button)
-- while flying and steering to go faster. The tank is max stamina (Flight.StaminaMax, the Stamina stat, Explorer1).
Config.Boost = {
	Drain = 35, -- tank per second while boosting (a full 100 lasts about 3 s)
	RegenDelay = 1.5, -- seconds after letting go before the tank refills
	RegenAir = 12, -- per second in the air after the delay (standing: Flight.StaminaRegenGround)
	RecoverShare = 0.3, -- run dry: no boost until the tank is back to this share
	LowShare = 0.25, -- the arc is red below this share, and while locked
	Extra = 0.6, -- boost adds this share of cruise speed...
	HeavyShare = 0.25, -- ...times how far cargo Weight is from your Lift, never below this share of it
	Acceleration = 60, -- studs/s^2 toward boosted speed
	MaxSpeed = 90, -- boost never pushes speed past this (studs/s)
	ClimbSpeedShare = 0.6, -- climbing is free but slower: cruise falls to this share at the steepest climb
}

-- Boosted cruise speed: `cruise` (already times carry and Speed bonuses) plus Boost.Extra of it, scaled by how
-- light the cargo is (CarrySpeed 1 = full, Cargo.MinCarrySpeed = Weight at Lift = HeavyShare), capped at MaxSpeed.
function Config.boostTarget(cruise: number, carrySpeed: number): number
	local B = Config.Boost
	local light = math.clamp((carrySpeed - Config.Cargo.MinCarrySpeed) / (1 - Config.Cargo.MinCarrySpeed), 0, 1)
	return math.max(cruise, math.min(B.MaxSpeed, cruise + B.Extra * cruise * math.max(B.HeavyShare, light)))
end

-- Climbs are slower in Boost mode: the cruise share at climb angle `pitch` (radians), 1 when level or descending,
-- Boost.ClimbSpeedShare at the steepest allowed climb `maxClimb`.
function Config.climbSpeedShare(pitch: number, maxClimb: number): number
	if pitch <= 0 or maxClimb <= 0 then
		return 1
	end
	local steep = math.clamp(math.sin(pitch) / math.sin(maxClimb), 0, 1)
	return 1 - (1 - Config.Boost.ClimbSpeedShare) * steep
end

-- The bird itself (PigeonModel, BirdService, BirdClient): a grey-box pigeon replaces the player's avatar.
-- Sizes are at 1x; Config.Admin.BirdScales picks the scale. -Z is forward.
Config.Bird = {
	BodySize = Vector3.new(2, 1.6, 2.8), -- the collision box (HumanoidRootPart): width, height, length
	HipHeight = 0.8, -- legs under the box; the root's centre stands BodySize.Y / 2 + HipHeight above the ground
	CameraDistance = 11, -- camera zoom at 1x, times the bird's scale (the old avatar used Roblox's 12.5)
	ModelScale = 1.3, -- the imported pigeon meshes, times their size in the .blend (2.5 studs tall at 1x becomes 3.25)
	FlockScale = 0.45, -- recruited, wild and scattered pigeons, as a share of a 1x bird
	-- Animation (BirdClient for players, PigeonClient for the flock)
	FlapSeconds = 0.28, -- one wing beat
	FlapBeats = 2, -- beats shown per flap
	FlapDetect = 10, -- remote birds: upward speed gained in one frame (studs/s) that counts as a flap
	GlideSink = 4, -- in the air the wings beat on and on; sinking faster than this (studs/s) they glide instead...
	GlideExit = 2, -- ...until sinking slows below this again (the gap stops flicker)
	DiveFold = 20, -- wings fold while sinking faster than this (studs/s)
	TumbleSpin = 3, -- rad/s of body spin that shows the crash tumble
	GroundProbe = 0.8, -- radius (studs at 1x) of the ball BirdClient drops to tell ground from air
	WalkSpeed = 1, -- studs/s: faster than this on the ground walks (hops and head bob)
	HopRate = 7, -- hops per second while walking
	HopHeight = 0.25, -- studs at 1x
	PeckEvery = 3, -- idle on the ground: a peck at the ground about this often (seconds)
	PeckSeconds = 0.35, -- one peck, head down and up again
	Colors = { -- the mesh has its own colours; these are the collar without a nest (Body) and in menus (Neck)
		Body = Color3.fromHex("86828F"),
		Neck = Color3.fromHex("6FB89A"),
	},
}

-- Flying into a wall, a window or a tree (both schemes): the bird is stunned, drops its loot, bounces off and tumbles down.
-- Floors and roofs (surfaces facing up) never count: flying onto them is a landing.
Config.Impact = {
	MinSpeed = 30, -- studs/s straight into the surface needed to be stunned (a glide or a gentle bump is safe)
	MaxNormalY = 0.6, -- surfaces tilted up more than this count as floors, not walls
	Radius = 1, -- size of the bird for the check (studs at 1x, times the bird scale)
	StunSeconds = 1.5, -- no steering or flapping, falling while it lasts
	Bounce = 0.3, -- share of the impact speed the bird bounces back with
	KeepSpeed = 0.2, -- share of the sideways speed it keeps along the wall
	SpinSpeed = 8, -- tumble (radians/s)
}

Config.Lift = {
	Base = 2, -- Lift every bird starts with: a fry (Weight 1) flies at full speed, a hot dog (3) needs an upgrade
}

-- Stat ladder. Every stat starts at level 1; the next level costs BaseCost * CostGrowth^(level - 1).
-- Bought from the Upgrades panel (HUD button or U). Never sold for Robux: no pay-to-win.
-- Match mode: levels reset to 1 every match and are not saved. Each Lift level is a recruited pigeon.
-- BaseCosts are 0.6x the first draft, to match the value-by-weight loot (2026-12-02): about as many trips per level as before.
Config.Stats = {
	CostGrowth = 1.35,
	Order = { "Lift", "Speed", "Stamina", "Grip" }, -- panel order, and the only stat names the server accepts
	Lift = { BaseCost = 24, MaxLevel = 25, PerLevel = 1, Label = "Lift", Effect = "+1 Lift: recruit a pigeon", Short = "+1 Lift" },
	Speed = { BaseCost = 18, MaxLevel = 15, PerLevel = 0.03, Label = "Speed", Effect = "+3% flight speed", Short = "Faster" },
	Stamina = { BaseCost = 18, MaxLevel = 15, PerLevel = 8, Label = "Stamina", Effect = "+8 max stamina", Short = "Longer climbs" },
	Grip = { BaseCost = 36, MaxLevel = 10, PerLevel = 0.05, Label = "Grip", Effect = "+5% chance to keep loot when a human swats", Short = "Keep loot" },
}

-- Crumbs to go from `level` to `level + 1`, rounded to a whole Crumb.
function Config.statCost(stat: string, level: number): number
	local def = Config.Stats[stat]
	-- ChickPrice: Config.Chick.PriceMultiplier while chick mode runs (ChickService sets it on this folder for both sides)
	local share = script.Parent:GetAttribute("ChickPrice") or 1
	return math.max(1, math.floor(def.BaseCost * Config.Stats.CostGrowth ^ (level - 1) * share + 0.5))
end

-- Growth (match experiment): how a bird grows during a match. Two versions, to compare in playtests:
--   "Shop"         Crumbs buy stat levels in the Upgrades panel (Config.Stats).
--   "WildPigeons"  no shop: fly near a wild pigeon group to recruit (+1 Lift each), grab espresso for speed.
--                  Crumbs are only the score; Stamina and Grip stay at level 1.
-- Admins: "/growth shop|wild" in chat (or the admin panel) switches from the next match. Spots: Workspace.GrowthSpots (WildPigeons).
Config.Growth = {
	Mode = "Shop",
	TickSeconds = 0.2, -- how often the server checks birds against perches and cups
	RecruitRadius = 10, -- studs from a perch: closer than this and one of its pigeons joins you
	RecruitCooldown = 8, -- seconds before the same group gives the same player another
	GroupSize = 3, -- wild pigeons on a full perch
	RiskyTake = 2, -- pigeons per recruit from a risky perch (attribute Risky = true)
	RefillSeconds = 20, -- a perch below GroupSize gets one pigeon back this often
	MaxFlock = 12, -- most recruited pigeons one bird can have (performance)
	ScatterFlySpeed = 40, -- studs/s a lost pigeon flies to its new perch (drawn by PigeonClient)
	-- Scatter (both modes): a hawk catch, human swat or net scatters part of the flock where the bird was hit.
	ScatterFraction = 1 / 3, -- share of the recruited pigeons that scatter (rounded, at least 1)
	ScatterHoverSeconds = 6, -- they flutter at the spot this long; then to the nearest perch (WildPigeons) or away (Shop)
	ScatterSpread = 5, -- studs: hovering pigeons spread this far around the spot
	ScatterGrabRadius = 6, -- studs: any bird this close to a hovering pigeon recruits it
	ScatterGrabDelay = 1, -- seconds before anyone (the owner too) can grab them back
	ScatterBigCount = 3, -- this many scatter (or the leader's flock): toast for everyone and a compass marker
	ScatterFeathers = 30, -- particles in the feather burst
	EspressoRadius = 6, -- studs from a cup to grab it
	EspressoSeconds = 15, -- how long the speed lasts
	EspressoSpeed = 1.3, -- flight speed multiplier while it lasts
	EspressoRespawnSeconds = 45, -- a grabbed cup comes back after this long
	JitterDegrees = 6, -- espresso wobble: roll this far either way...
	JitterRate = 20, -- ...this fast (radians/s)
}

Config.Cargo = {
	GrabDistance = 12, -- how close you must be to grab
	AtHomeStuds = 1, -- a trophy lifted within this distance of its slot was taken off the nest (the owner's raid alert)
	TrophyHoldSeconds = 0.6, -- grabbing someone else's trophy takes a hold this long
	-- Food: hold time = Weight x GrabSecondsPerWeight, at most GrabMaxSeconds; under GrabInstantBelow it is instant.
	GrabSecondsPerWeight = 0.08,
	GrabMaxSeconds = 1.0,
	GrabInstantBelow = 0.15, -- fries and bread (Weight 1) stay instant
	HoldLeash = 16, -- holding cargo you cannot lift yet: let go beyond this distance
	DropLeash = 34, -- carrying: fly further than this from the cargo and you lose your grip
	HangOffset = 5, -- how far below the flock the cargo hangs
	FollowRate = 6, -- how tightly cargo follows the flock (higher = stiffer)
	MinCarrySpeed = 0.35, -- speed multiplier when Lift exactly equals Weight
	FullSpeedSurplus = 1.0, -- extra Lift, as a fraction of Weight, needed for full speed
	AbandonSeconds = 20, -- dropped cargo returns home after this long
	RespawnSeconds = 6, -- banked cargo reappears after this long
}

Config.Human = {
	NoticeRadius = 26, -- a bird this close makes a human suspicious
	ChaseSpeed = 17, -- studs/s on the ground
	ReturnSpeed = 10,
	SwatRange = 7.5, -- distance from the human's head that a swat connects
	SwatCooldown = 1.5,
	DizzySeconds = 2, -- how long a swatted bird cannot flap
	GiveUpSeconds = 9,
	GiveUpDistance = 95,
	SquawkRadius = 45, -- humans this close to a squawk get distracted
	DistractSeconds = 4,
	SquawkCooldown = 2,
	StartleSeconds = 0.8, -- a human who spots a theft freezes this long before chasing
	SwatWindupSeconds = 0.4, -- visible tell before a swat lands; leave SwatRange to dodge
	WindupTiltDegrees = 25, -- how far the body leans back during the wind-up
	MissMarkSeconds = 0.8, -- how long "huh?" stays up after a missed swat
	CalmSeconds = 6, -- after giving up a chase, a human ignores theft this long
	DefendRadius = 30, -- WildPigeons growth: the Guard chases any bird this close to the bandstand's centre, thief or not
	ShoutSeconds = 1.5, -- how long a speech bubble stays up
	UpSwingReach = 8, -- guards only (not snackers): the swat also reaches a column this far above the top of the head (~17 studs off the ground)
}

-- Heat (HeatService): how much the humans want a bird gone, 0 to Max, per bird, reset at match start.
-- Spec: docs/01 Design/Difficulty - Heat, Reach and Bots.md, section 2.
Config.Heat = {
	Max = 100,
	Gain = {
		Guarded = 20, -- grab food a guard watches (cart, cafe, picnic, cake) from its spot
		Snacker = 15, -- snatch a snack out of a snacker's hand
		Swatted = 10, -- a human's swat lands
	},
	CoolPerSecond = 4, -- heat lost per second while carrying nothing and not chased
	CoolDelay = 3, -- seconds since a human last chased you before cooling starts
	LeafCoolMultiplier = 2, -- cools this much faster while InLeaves
	WhistleRadius = 60, -- Wanted: every free human this close to the guard who spots you joins the chase
	WantedToast = "The park is after you!", -- the first time a bird reaches Wanted in a match
	-- From the lowest. A bird is at the last level whose From its (whole) heat has reached. Missing fields
	-- fall back to Config.Human. GiveUpSeconds applies to guards only; snackers keep Config.Snacker's.
	Levels = {
		{ Name = "Calm", From = 0 },
		{ Name = "Wary", From = 40, StartleSeconds = 0.5, GiveUpSeconds = 12, GiveUpDistance = 120 },
		{ Name = "Wanted", From = 70, StartleSeconds = 0.5, GiveUpSeconds = 12, GiveUpDistance = 120 }, -- plus the whistle; the hawk and seagull pick you first
	},
}

-- The Config.Heat.Levels entry for this much heat. Works on the server and the client.
function Config.heatLevel(heat: number)
	local result = Config.Heat.Levels[1]
	for _, level in Config.Heat.Levels do
		if heat >= level.From then
			result = level
		end
	end
	return result
end

-- Bots (BotService, BotBrain, BotRoutes): rivals for a lone player. Spec: docs/01 Design/Difficulty - Heat,
-- Reach and Bots.md, section 4. They follow every player rule (Lift, carry speed, grab time, land to bank,
-- lock near their nest, heat, humans, hawk, stamina, flight speeds from Config.FlyLook): no hidden bonuses.
-- They earn no XP or Feathers and never count for quests. Beatable, a little silly, worth robbing.
Config.Bots = {
	Enabled = true, -- on since the 2026-12-03 soak test passed (arrival, bank hold): see the Tuning Log
	FillTo = 6, -- birds per server: with fewer players, bots fill up to this. A joining player replaces a bot at the next match start
	FirstUserId = -1000, -- bots get UserIds counting down from here (Studio test players use -1, -2, ...)
	Names = { "Pidge", "Gary", "Crumbs McGee", "Sir Flaps", "Beaky", "Nugget", "Waddles", "Professor Coo", "Breadley", "Squabsworth" },
	Lineup = { "Greedy", "Opportunist", "Coward", "Greedy", "Opportunist", "Coward" }, -- the 1st, 2nd, ... bot's personality
	-- Gather/Raid/Defend: the chance of each job when a bot picks a new one (Raid only when some nest can be raided).
	--   FleeChance   a danger (chasing human, hawk, peck) makes it flee this often; otherwise it carries on
	--   LockChance   locks its nest after a bank this often (it must be near the nest, like a player)
	--   AnswerRaid   its nest is raided: it drops what it is doing to defend this often
	--   HomeRadius   gathers only within this many studs of its nest (nil: anywhere)
	--   ValueReach   how far loot is worth flying to: score = Value / (1 + distance / ValueReach)
	--   HidesInLeaves  flees into the nearest leaves (Canopy) and waits there
	Personalities = {
		Greedy = { Gather = 0.8, Raid = 0.05, Defend = 0.15, FleeChance = 0.5, LockChance = 0.1, AnswerRaid = 0.3, ValueReach = 250 },
		Opportunist = { Gather = 0.5, Raid = 0.4, Defend = 0.1, FleeChance = 1, LockChance = 0.3, AnswerRaid = 0.5, ValueReach = 80 },
		Coward = { Gather = 0.7, Raid = 0, Defend = 0.3, FleeChance = 1, LockChance = 1, AnswerRaid = 0.9, ValueReach = 80, HomeRadius = 230, HidesInLeaves = true },
	},
	-- Keeping them beatable
	ReactMin = 0.5, -- seconds before a bot acts on a new job or a danger (random between these)
	ReactMax = 1.2,
	CravingBias = 3, -- cravings: food its chick craves scores this many times its value when it picks what to gather
	WrongFoodChance = 0.15, -- picks a random food instead of the best one (it may be too heavy: it lets go)
	DefendGiveUpMin = 4, -- chasing a raider: gives up after this many seconds (random between these)
	DefendGiveUpMax = 12,
	-- Jobs
	ThinkSeconds = 0.2, -- how often each bot looks around
	PerchChance = 0.3, -- after a job, a short rest this often (on a wild pigeon perch in WildPigeons growth, else its nest)
	PerchMinSeconds = 3,
	PerchMaxSeconds = 8,
	GuardSeconds = 10, -- Defend with no raider about: sits on its nest this long
	FleeSeconds = 4, -- flies away from the danger this long
	-- Boost (Config.Flight.StaminaMode = "Boost"): a bot holds boost while fleeing, while carrying home with a danger
	-- in sight, chasing a raider this close, and racing to rare loot while its tank is above BoostRaceShare.
	BoostChaseRadius = 60, -- studs
	BoostRaceShare = 0.6,
	HideSeconds = 6, -- a bird that hides in leaves stays this long
	FleeDistance = 60, -- studs: where it flees to, away from the danger
	JobGiveUpSeconds = 45, -- a job not done by then is dropped
	BadLootSeconds = 30, -- loot it could not lift is ignored this long
	OwnerFarStuds = 80, -- the Opportunist raids only nests whose owner is at least this far from home
	HumanDangerStuds = 30, -- a human chasing the bot this close is a danger
	HawkDangerStuds = 60, -- a hawk stalking, warning or diving this close (flat) is a danger
	BuyChance = 0.7, -- Shop growth: after a bank, buys a Lift level when it can afford one
	-- Flying. Speeds, climb, stamina and flaps come from Config.FlyLook and Config.Flight, as for a player.
	TurnRateDegrees = 150, -- degrees/s the heading can turn (Hawk.turnToward)
	FlapBelowStuds = 8, -- flaps when its target is this far above it (and it has the stamina)
	FlapReserveShare = 0.5, -- ...but only while its stamina is above this share of max (flap spam grounded bots)
	TakeOffShare = 0.9, -- on the ground it rests until its stamina is back to this share of max, then takes off
	ClimbBackOffShare = 0.9, -- a target too steep above to climb to (less run than this x what the climb limit needs):
	ClimbRunShare = 1.2, -- it flies away, climbing, until it has this x the run it needs, then turns in
	UnderRoofHeight = 1.5, -- food with something overhead: it comes in this high over the food instead of ApproachHeight
	ApproachHeight = 6, -- comes in this far above loot or its nest, then drops onto it
	-- Arrival at food, a trophy, a perch or its nest: slows to ArriveSpeed within ArriveSlowRadius (holding its approach
	-- height), then within ArriveStopRadius sinks straight down onto the spot at DescendSpeed. A hover a player cannot do:
	-- it is the bots' stand-in for a player's careful landing, not a speed or Lift bonus.
	ArriveSlowRadius = 25,
	ArriveStopRadius = 6,
	ArriveSpeed = 10, -- studs/s, the hover speed
	DescendSpeed = 8, -- studs/s down onto the spot
	DescendCatchUp = 0.8, -- above its approach height it sinks this x the height to lose per second (at least DescendSpeed)
	ArriveEase = 4, -- how fast its velocity follows the arrival's (higher = sharper braking)
	GrabMargin = 2, -- stays this far inside the grab prompt's reach (Cargo.GrabDistance + the loot's size)
	MinClearance = 6, -- never sinks closer to the ground than this, except to land
	-- Waypoints (BotRoutes), made at server start from the map points Greybox reads
	CruiseHeight = 35, -- waypoints over the loot points and quarter centres sit this high over the lawn
	NestApproach = 10, -- a nest's waypoint is this far above its top
	NodeMergeStuds = 25, -- waypoints closer than this are one
	MaxLinkStuds = 200, -- longest straight link between two waypoints
	RouteRadius = 2.5, -- the sphere a link or a straight flight must clear (the bird with room to spare)
	SightTries = 8, -- waypoints tried, nearest first, when looking for one in sight
	IgnoreRefreshSeconds = 1, -- how often the waypoint checks' ignore list (loot, humans, birds) is rebuilt
	BankSlackStuds = 2, -- carrying stopped this close past Raid.NestRadius while standing: it banked (lock, buy Lift)
	ClearCheckSeconds = 0.5, -- how often a bot on waypoints checks if it can fly straight to its target
	StuckSeconds = 3, -- moved less than StuckStuds in this long: re-route through the nearest waypoint
	StuckStuds = 4,
}

-- Snackers: park visitors who stroll around the picnic lawn holding food you can snatch.
Config.Snacker = {
	WalkSpeed = 6, -- studs/s along their loop
	FlailSeconds = 2, -- frozen and flailing after being robbed, before the chase
	FlailDegrees = 18, -- how far they rock side to side while flailing
	FlailRate = 18, -- how fast they rock (radians/s)
	GiveUpSeconds = 4, -- snackers only chase briefly
	RegrowSeconds = 10, -- a robbed snacker has a new snack this long after the theft
	-- What a snacker holds, by its usual snack (Greybox): item weights, drawn at start and on each new snack.
	Snacks = {
		Fry = { Fry = 3, Donut = 1 },
		HotDog = { HotDog = 3, Donut = 1 },
	},
}

-- Speech bubbles. Kid-friendly, short. One line is picked at random.
Config.Shouts = {
	Spot = { "Hey! Put that back!", "Bird thief!", "Shoo! Shoo!", "I saw that!", "Come back here!" },
	Swat = { "Gotcha!", "Drop it!", "Not today, bird!", "Shoo, you rascal!", "Ha! Too slow!" },
	Miss = { "Huh?", "Where'd it go?", "Slippery bird!", "Whoa, fast!", "Missed!" },
	GiveUp = { "Fine, keep it...", "Ugh, birds!", "Next time, bird!", "I need a nap.", "Too fast for me!" },
	Robbed = { "MY LUNCH!", "HEY!", "NOT AGAIN!", "That was mine!", "Rude!" },
	FirstFry = { "Hey! My fries!" }, -- a first-timer's mid-heist start above this snacker (FirstMinute)
	Hat = { "My hat!", "Hey! My hat!", "Give that back!", "That's my hat!" }, -- a bird took this human's hat (HatService)
	Rain = { "It's pouring!", "Run for cover!", "My hair!", "Rain, rain, go away!", "Not my shoes!" },
	Whistle = { "Everyone, after that bird!", "It's that bird again!", "Help me catch it!", "Stop that pigeon!" },
}

-- Free Creator Store sounds. Volume is kept low; these play a lot.
Config.Sounds = {
	Flap = { Id = "rbxassetid://127183292018512", Volume = 0.15 }, -- "whoosh!" by LEV10_LEV20
	Squawk = { Id = "rbxassetid://9118066964", Volume = 0.4 }, -- "Raven 11 (SFX)" by ProSoundEffects
	-- Squawk Pack placeholders: the same squawk at other speeds (Speed = PlaybackSpeed) until Pavel supplies sounds.
	SquawkChirp = { Id = "rbxassetid://9118066964", Volume = 0.4, Speed = 1.6 },
	SquawkCroak = { Id = "rbxassetid://9118066964", Volume = 0.4, Speed = 0.7 },
	SquawkPeep = { Id = "rbxassetid://9118066964", Volume = 0.4, Speed = 2.2 },
	SquawkBellow = { Id = "rbxassetid://9118066964", Volume = 0.45, Speed = 0.5 },
	SwatHit = { Id = "rbxassetid://89277202507201", Volume = 0.4 }, -- "boing-dizzy" by pedque5347
	SwatMiss = { Id = "rbxassetid://138890894929151", Volume = 0.35 }, -- "Whoosh2" by Droid_Xr
	Grab = { Id = "rbxassetid://140323850218372", Volume = 0.35 }, -- "Pop Sound Effect" by Siegegeddon
	Bank = { Id = "rbxassetid://135483737426662", Volume = 0.45 }, -- "Coin Collect" by G00byBBQSauce
	Dizzy = { Id = "rbxassetid://109389910214427", Volume = 0.3 }, -- "Cartoon Dizzy" by Jaoofy
	Upgrade = { Id = "rbxassetid://84872960927850", Volume = 0.4 }, -- "PowerUp.mp3" by Teriyaki's Games
	Screech = { Id = "rbxassetid://346066990", Volume = 0.5 }, -- "Gull Call" by LudicrousCunningFox
	Fizz = { Id = "rbxassetid://9125805579", Volume = 0.35 }, -- "Rising Whoosh Hissing Build Up" by ProSoundEffects
	Banner = { Id = "rbxassetid://81614326929268", Volume = 0.5 }, -- "success-fanfare-trumpets-6185" by Akin_TR
	Tick = { Id = "rbxassetid://134410911353980", Volume = 0.6 }, -- "clock tick" by (official) soul fighters
	Crown = { Id = "rbxassetid://93661952952602", Volume = 0.5 }, -- "Ding SFX" by PrazerOsvaldo
	Rustle = { Id = "rbxassetid://9114518386", Volume = 0.5 }, -- "Foliage Movement 4 (SFX)" by ProSoundEffects
	Gulp = { Id = "rbxassetid://140323850218372", Volume = 0.5 }, -- chick mode: the chick swallows an item. Placeholder: the Grab pop
	Cheep = { Id = "rbxassetid://9118066964", Volume = 0.25 }, -- chick mode: a hungry chick. Placeholder: the squawk, quieter
	Burp = { Id = "rbxassetid://9118066964", Volume = 0.6, Speed = 0.35 }, -- snack power BURP. Placeholder: the squawk, slowed right down
	Pop = { Id = "rbxassetid://140323850218372", Volume = 0.6, Speed = 0.7 }, -- a BUBBLE pops. Placeholder: the Grab pop, lower
	Whistle = { Id = "", Volume = 0.5 }, -- Wanted: a guard's whistle. shortcut: no asset yet (plays silent); main session picks a free Creator Store whistle
}

-- Background music (MusicClient): one looping track in the between-matches menu, another in the park.
-- Roblox-licensed APM Music tracks from the Creator Store: free to use in any Roblox experience.
Config.Music = {
	Menu = { Id = "rbxassetid://1839712282", Volume = 0.25 }, -- "Easy Smile" by APMOfficial
	Match = { Id = "rbxassetid://1842283117", Volume = 0.18 }, -- "Jolly Pranks" by APMOfficial
	FadeSeconds = 1.5, -- crossfade when the menu opens or closes
}

-- Hiding in leaves (LeafService): a bird whose root is inside a Canopy box (trees, hedges) is InLeaves.
-- Flight speed there is Config.Flight.LeafSpeed. The hawk and the seagull cannot target it, and the hawk's
-- dive pulls up from Canopy boxes like from a roof. Humans and pecks ignore leaves.
Config.Leaves = {
	CheckSeconds = 0.1, -- how often the server checks every bird against the Canopy boxes
	EffectCooldown = 0.4, -- per bird: a rustle and a leaf burst at most this often (skimming an edge)
	BurstCount = 14, -- leaf particles per burst
	BurstSpeed = 8, -- studs/s, the particles fly out this fast
	BurstLifetime = 0.9, -- seconds
	LeafSize = 0.5, -- studs
	LeafColor = Color3.fromRGB(90, 160, 70),
}

-- The seagull bandit: circles the park and swoops on birds carrying loot.
Config.Seagull = {
	CircleRadius = 110, -- orbit around the park centre (studs)
	CircleHeight = 75,
	CircleSpeed = 25, -- studs/s while circling
	ApproachSpeed = 50, -- studs/s while closing in on a target
	ApproachTimeout = 12, -- gives up a chase it cannot close after this long
	TelegraphSeconds = 1, -- screech and glow before the swoop
	TelegraphDistance = 28, -- hovers this far behind the target during the tell
	TelegraphHeight = 10, -- and this far above
	SwoopSpeed = 55, -- studs/s, a straight line aimed where the target is heading
	SwoopOvershoot = 20, -- keeps flying this far past the aim point
	HitRadius = 4, -- a swoop passing this close steals the cargo
	FleeSpeed = 18, -- flies off with stolen cargo this slowly, so it can be caught
	FleeSeconds = 8, -- then it escapes and the loot goes back home
	MinFleeHeight = 30,
	CooldownSeconds = 35, -- between attacks, counted from the start of a swoop
	AttackChance = 0.6, -- off cooldown, each carry is rolled once; a failed roll leaves that carry alone
	MinWeight = 2, -- never targets loot lighter than this (fries are safe)
	GraceSeconds = 90, -- never targets a player in their first 90 seconds after joining
}

-- Cargo with personality. Each loot entry names its quirk.
Config.Quirks = {
	Slices = { -- pizza
		Count = 8,
		LossPerSlice = 10, -- payout lost per fallen slice (never below 0)
		TiltPerTurnRate = 0.25, -- degrees of tilt per degree/s of turning (the look only)
		TiltFollow = 4, -- how fast the tilt follows the turning (higher = twitchier)
		MinTurnSpeed = 10, -- slower than this (studs/s), turning does not count
		SharpTurnRate = 90, -- degrees/s of turning that counts as a sharp turn
		SharpTurnSpeed = 0.7, -- ...but only above this share of FlyLook.CruiseSpeed
		TurnChancePerSecond = 0.25, -- chance per second of such a turn that a slice falls
		HitSlicesMin = 1, -- a hit on a carrier (human swat, peck, crash, hawk) knocks off this many slices...
		HitSlicesMax = 2, -- ...up to this many
		SliceGrace = 0.6, -- seconds after a slice falls before a turn can drop another (hits ignore it)
		FallenSliceSeconds = 4, -- how long a dropped slice lies around before it disappears
	},
	Quality = { -- wedding cake
		DiveSpeed = 30, -- sinking faster than this (studs/s) damages it
		DiveLossPerSecond = 15, -- quality points lost per second of steep diving
		BumpDeltaV = 25, -- a sudden slow-down this big (studs/s) is a bump: a crash or hard landing
		BumpWindow = 0.15, -- seconds the speed is averaged over, so network smoothing cannot hide a bump
		BumpLoss = 8, -- quality points lost per bump
		BumpGrace = 0.5, -- seconds between counted bumps
	},
	Fizz = { -- soda six-pack
		MinSeconds = 3, -- random time between fizzes
		MaxSeconds = 5,
		JetSpeed = 40, -- sideways push on every carrier (studs/s)
		WarnSeconds = 1, -- the label shakes this long before a fizz
		ShowSeconds = 0.6, -- "FIZZ!" stays on the label this long
	},
}

-- Raid mode (experiment): every player has a nest, banked loot stays as a trophy that earns,
-- and other birds can steal trophies.
Config.Raid = {
	IncomeUnit = 0.2, -- Crumbs per second for each point of loot Income on display (fry Income 1 = 0.2/s at x1)
	IncomeTickSeconds = 1, -- how often income is paid
	NestRadius = 10, -- a carrier standing within this distance of their nest's centre banks there (Config.Bank.LandSeconds)
	TrophyRingRadius = 3, -- trophies sit in a ring this wide on the nest
	TrophiesPerRing = 6, -- after this many, the next ring stacks higher
	JoinProtectSeconds = 60, -- a nest is safe this long after its owner joins
	RaidProtectSeconds = 20, -- and this long after each successful raid on it
	AlertSeconds = 5, -- how long the raid alert shows (red Lock, compass flash)
	AlarmCooldown = 8, -- Guardian "Alarm": at most one per nest this often (a real theft always alerts)
	MoveCooldown = 60, -- seconds between "Move nest here" uses (the first move is free)
	TestStartTrophies = 0, -- unused in match mode (trophies belong to the match). Open-world aid: must be 0 before any public release

	-- Losing stings, not ruins. The repeat-raid lock is Config.Match.RepeatRaidSeconds.
	InsuranceShare = 0.25, -- the victim gets this share of a stolen trophy's Value when it is banked
	RecoverySeconds = 60, -- the victim can track a trophy this long after it leaves their nest
}

-- The in-match HUD: a quiet layer (outlined text, no plates, no lips). Sizes are points at scale 1.0 on a
-- phone 375 points high; the whole HUD sits under one UIScale (UIStyle.hudScaleFor). Menus, the Upgrades
-- panel, banners and results keep the chunky look and their own scale (UIStyle.scaleFor).
Config.Hud = {
	TouchBaseHeight = 375, -- touch: scale = viewport height / this, clamped below
	TouchMinScale = 1, -- 1: no shrinking below the 375-point base, so 44-point touch targets stay >= 44 px (phone check, 2026-12-05)
	TouchMaxScale = 1.3,
	MouseBaseHeight = 720, -- mouse and keyboard: scale = viewport height / this, clamped below
	MouseMinScale = 0.9,
	MouseMaxScale = 1.4,
	-- Polish pass tokens (2 December): one margin, spacing 4/8/12/16/24, text 12/14/18/24.
	Margin = 12, -- from the screen edges (below Roblox's top bar); the score chip sits this far right of Roblox's buttons
	StickGap = 12, -- phone: Upgrades and Lock start this far right of the move stick's visible ring (on the bottom edge)
	Gap = 8, -- between neighbours
	Stroke = 3, -- charcoal outline on HUD text over the world (feed, top 5, button labels); chip text has none
	MinTextPx = 13, -- no HUD or world text renders smaller than this: HUD text grows to it at small scales,
	-- and a world label that would shrink below it hides instead
	HeavyHintTimes = 3, -- "Too heavy: need N Lift" shows this many times; after that the tag on the item is enough
	-- Info chips (score, timer, Order Up, toast): charcoal at ChipOpacity, fully rounded, no outline, white text.
	ChipHeight = 28, -- toasts and feed lines
	TimerHeight = 30, -- UI Kit v1 section 7
	OrderHeight = 26, -- the Order Up pill
	ChipOpacity = 0.58, -- UI Kit v1: every top-bar pill and toast is charcoal at this opacity
	PillOutline = 1, -- the pills' thin light outline (white at PillOutlineTransparency); toasts colour it by kind
	PillOutlineTransparency = 0.62,
	ToastOutline = 2, -- a toast's coloured outline: red danger, yellow reward (hints keep the light one)
	ChipTextStroke = 1.5, -- thin charcoal outline on white pill text
	ScorePillHeight = 30, -- one line: crumb, score, income, heat dots
	ScoreIcon = 22, -- the crumb in the score pill
	ScoreIncomeText = 12,
	PlateIcon = 16, -- chick mode: the plate icon before the count of items on your nest (where the income was)
	EatRingGap = 3, -- chick mode: the eat-time dot ring sits this far outside the trophy tag's icon
	EatRingDot = 3, -- and its dots are this big
	ChipPadding = 12, -- inside a chip, from its ends
	ChipIcon = 16, -- icons in chips (the Order Up food is ChipIcon + 4)
	OrderMultText = 14, -- "x3", in yellow
	OrderTimeText = 12, -- the seconds left
	BannerHeight = 32, -- the danger banner (a Danger toast): taller, smaller text, a bigger warning
	BannerText = 14,
	BannerIcon = 22,
	ScoreText = 18, -- rank and score
	TimerText = 18,
	ToastText = 18,
	SmallText = 14, -- income, Order Up, feed, top 5
	LabelText = 12, -- badges, keycaps and the first-match button labels
	IconStroke = 2, -- every HUD line icon's stroke
	RoundButton = 44, -- Upgrades and Lock
	HitArea = 44, -- every touch target is at least this big, even when the visible button is smaller
	RoundOpacity = 0.58, -- charcoal fill of every round HUD button at rest
	Badge = 18, -- spendable Crumbs on the Upgrades button's top-right corner
	AdminButton = 32, -- the admin gear, under the compass
	RingDots = 24, -- the Lock button's draining/filling ring (dense enough to read as one ring)
	RingDot = 3,
	PulseScale = 1.25, -- Upgrades' one pulse when something becomes affordable
	PulseSeconds = 0.35,
	RaidPulseSeconds = 0.5, -- the red Lock pulse while you are raided (one beat)
	Top5Seconds = 4, -- the top 5 closes itself after this long
	Top5Row = 17,
	Top5Padding = 8, -- inside the standings pill
	-- Reward pop (Version D): a golden "+N" rises from the nest, then flies into the score along a sparkle trail.
	PopRise = 36, -- points it rises over the nest
	PopRiseSeconds = 0.45,
	PopHoldSeconds = 0.35,
	PopFlySeconds = 0.55,
	PopArriveScale = 0.5, -- its size when it reaches the score
	PopSparkles = 12, -- burst around it as it appears
	PopTrailEvery = 0.02, -- seconds between trail sparkles while it flies
	PopSparkle = 11, -- sparkle size (points); 6 was too small to see in a playtest
	PopSparkleSeconds = 0.6,
	PopNestDistance = 30, -- studs: the pop rises from your nest when you are this close to it, else from you
	ScoreTickSeconds = 0.4, -- the score counts up this long after a pop arrives
	ToastSeconds = 2.5,
	ToastMinWidth = 160, -- the toast chip narrows to keep clear of the compass and panels, never below this
	FeedWidth = 240,
	-- Action buttons. Phone: the thumb arc bottom right (UIStyle.ThumbArc), Dive left of Peck in the Classic scheme.
	-- PC: round keycaps in the centred key row (UIStyle.KeyRow).
	Flap = 72,
	Dive = 52,
	Grab = 52,
	Squawk = 52,
	Peck = 52,
	ActionLabelLift = 16, -- first match: the cluster rises this much so the labels under it sit on the margin
	ActionOpacity = 0.58, -- charcoal fill at rest (Config.Hud.RoundOpacity)
	ActionPressedOpacity = 0.65,
	ActionCooldownOpacity = 0.2, -- Peck and Squawk while cooling down (the icon dims too)
	GrabOpacity = 1, -- the yellow Grab/Drop: the only filled button
	ActionOutline = 3.5, -- coloured ring: Peck orange, Squawk purple (Dive and Upgrades: none)
	FlapOutline = 5, -- Flap, the one emphasised button: the thickest ring, blue
	-- Version D ring colours. Lock's teal ring fills while it recharges.
	FlapRing = Color3.fromHex("6FB3FF"), -- UI Kit v1 section 3
	PeckRing = Color3.fromHex("FF8A3D"),
	SquawkRing = Color3.fromHex("9B6BFF"),
	LockRing = Color3.fromHex("22B8A5"),
	LockRingDots = 40, -- denser than RingDots so it reads as one line
	LockRingDot = 4,
	ActionIconShare = 0.58, -- glyph size as a share of the button (UI Kit v1 section 6)
	PeckIconShare = 0.7, -- the bird head reads small at 58%
	GrabIconShare = 0.74, -- the foot on Grab, the carried food on Drop
	GrabShadow = 3, -- the amber shadow under the yellow Grab/Drop circle
	GrabOutline = 2, -- its dark outline
	-- The stamina (boost tank) arc beside the bird: short segments along an arc, reading as one thin line. Always shown.
	StaminaArc = 34, -- the arc's circle (pixels)
	StaminaArcDegrees = 110, -- how much of the circle it covers, centred on the bird's side
	StaminaArcSegments = 22,
	StaminaArcThickness = 3, -- segment width (pixels)
	StaminaArcEmptyTransparency = 0.6, -- the empty part: charcoal, this see-through
	StaminaOffset = Vector3.new(3.2, 0.6, 0), -- studs right of and above the bird's centre, so it sits beside it
	-- Boost button (phone, Boost mode): in Dive's slot left of Peck (Dive is Classic only), held like Flap.
	Boost = 52,
	BoostRing = Color3.fromHex("6FB3FF"), -- stamina blue: boosting is what spends it
}

-- Menus (chunky look: cream panels, 3 px outline, lipped buttons). Sizes in menu points (UIStyle.scaleFor).
Config.Menu = {
	UpgradeWidthShare = 0.4, -- touch: the Upgrades panel is this share of the screen wide, sliding in from the left
	UpgradeWidthMouse = 480, -- PC: this many menu points wide
	UpgradeMaxHeightShare = 0.7, -- the panel is as tall as its content, at most this share of the screen
	RowCorner = 8, -- upgrade rows and reward lines
	StickClearance = 8, -- phone: the panel ends this far above the move stick's ring
	-- Phone: the rows become a two-column grid of tiles, all visible at once (no scrolling).
	TileColumns = 2,
	TileHeight = 60,
	TileGap = 8,
	TileIcon = 30,
	LevelBadge = 18, -- the level, as a small number on the tile's icon
	SlimHeader = 30, -- the header shrinks to this one slim line if the tiles would not fit under the full one
	SlideSeconds = 0.25,
	Header = 52, -- panel header height
	Row = 52, -- one upgrade row (four rows fit a 375-point phone)
	RowGap = 4,
	RowColor = Color3.fromHex("F3E3C5"), -- each row's box, a shade darker than the cream panel
	RowIcon = 32,
	PriceWidth = 120,
	-- The results screen's numbers are UIStyle.Results (UI Kit v1).
}

-- The Records screen's rap sheet: the saved lifetime Stats, one boxed row each. Off: the old one-line records.
-- Key: a Stats counter (or Records.BestScore); Kind "Foods" = the TopFoods most-banked foods; "Heaviest" = the
-- heaviest item banked (Stats.HeaviestBank is a Weight: named by the banked food of that Weight, else WeightText).
Config.RapSheet = {
	Enabled = true,
	Title = "Rap sheet",
	RowHeight = 30,
	TopFoods = 3,
	NoneText = "None yet",
	WeightText = "Weight %d",
	FoodText = "%s x%s", -- name, count
	FoodSeparator = ", ",
	Rows = {
		{ Key = "MatchesPlayed", Label = "Matches played" },
		{ Key = "MatchesWon", Label = "Wins" },
		{ Key = "BestScore", Label = "Best score" },
		{ Kind = "Foods", Label = "Most banked" },
		{ Key = "RaidsCompleted", Label = "Raids done" },
		{ Key = "TimesRaided", Label = "Times raided" },
		{ Key = "HatsTaken", Label = "Hats taken" },
		{ Key = "CravingsFed", Label = "Cravings fed" },
		{ Key = "PowersUsed", Label = "Powers used" },
		{ Key = "TimesSwatted", Label = "Times swatted" },
		{ Key = "HawkCaught", Label = "Caught by the hawk" },
		{ Key = "SeagullLost", Label = "Lost to the seagull" },
		{ Kind = "Heaviest", Label = "Heaviest haul" },
	},
}

-- Every HUD icon by name. Swap the art by changing one line: a value is an image ("rbxassetid://...") or, until
-- the art exists, a text glyph ("glyph:" then the characters). Glyphs are placeholders.
Config.Icons = {
	-- "line:" values are UIStyle's drawn line icons (UIStyle.LineIcons): white, one stroke weight. "UI Kit": the
	-- ForgeGUI set on Pavel's account (docs/01 Design/UI Kit v1 - Assets and Build Guide.md section 4).
	Flap = "rbxassetid://77739317315072", -- UI Kit glyph_flap: white wing
	Dive = "line:Down", -- no kit glyph yet
	Boost = "line:Boost", -- no kit glyph yet
	Squawk = "rbxassetid://109251914254699", -- UI Kit glyph_squawk: white megaphone
	Peck = "rbxassetid://139848351261272", -- UI Kit glyph_peck: white bird head
	Grab = "rbxassetid://87040401964647", -- UI Kit glyph_grab: dark bird foot, for the yellow button
	Drop = "glyph:\u{1F354}", -- placeholder: generic food, for food with no entry in Foods
	Upgrades = "rbxassetid://104083283172718", -- UI Kit glyph_upgrades: white double chevron
	Lock = "rbxassetid://112484290706454", -- Ui Pack v6: padlock
	Shield = "rbxassetid://97055262032908", -- Free Icon Pack v3.1, Item/Shield
	Crumb = "rbxassetid://125144666908964", -- UI Kit icon_crumb
	Feather = "rbxassetid://88814515540431", -- placeholder: Ui Pack v6 bird (the feather emoji does not render); unused, no Feathers yet
	Crown = "rbxassetid://97698832800095", -- UI Kit icon_crown
	Nest = "rbxassetid://139402522588588", -- UI Kit icon_nest
	Warning = "rbxassetid://77156463028638", -- UI Kit icon_warning (in colour: never tint it)
	Star = "rbxassetid://83544025040308", -- UI Kit icon_star: rare loot on the compass, Explorer sparkles
	Pin = "glyph:\u{25C9}", -- placeholder: the yellow hint marker
	-- The carried food on Drop, by Config.Loot name.
	Foods = {
		["Whole pizza"] = "rbxassetid://138979703607323", -- Free Icon Pack v3.1, Food/Pizza
		["Bread piece"] = "rbxassetid://118018489812526", -- 20Free_icons, Loaf
		["Soda six-pack"] = "rbxassetid://99522293302450", -- 20Free_icons, BottleWater
		["French fry"] = "rbxassetid://96471876901517", -- UI Kit icon_fries
		["Hot dog"] = "rbxassetid://70900686817525", -- UI Kit icon_hotdog
		["Wedding cake"] = "glyph:\u{1F382}", -- placeholder
		["Pretzel"] = "glyph:\u{1F968}", -- placeholder
		["Watermelon"] = "glyph:\u{1F349}", -- placeholder
		["Picnic basket"] = "glyph:\u{1F9FA}", -- placeholder
		["Donut"] = "glyph:\u{1F369}", -- placeholder
		["Chilli"] = "glyph:\u{1F336}", -- placeholder
		["Bubblegum"] = "glyph:\u{1F36C}", -- placeholder
	},
	Eat = "glyph:\u{1F444}", -- placeholder "bite" icon: the Eat button (snack powers)
}

-- World labels: at most one text tag on screen, on the nearest thing you can interact with (FlightClient's
-- interact tag, else LabelClient's nest or bird tag). Everything else is an icon, a colour or nothing.
-- Distances in studs, sizes in pixels.
Config.Labels = {
	FadeShare = 0.2, -- every label fades out over the last 20% of its range
	FullSizeDistance = 24, -- labels are full size this close and shrink beyond it, never growing past full size
	MinScale = 0.55, -- icons never shrink below this share of full size (text hides first, see TagText)
	TagText = 18, -- the one text tag, at full size; it hides once it would render under Hud.MinTextPx
	TagIcon = 18,
	TagHeight = 7, -- studs above the thing a tag is on: clear of your own bird standing beside it
	KeyChip = 28, -- PC: the "E" key chip over the grab target, fixed pixels, always on top; a ring fills while holding
	KeyChipLift = 0.4, -- studs between the target's top and the chip's bottom
	NameHeight = 2, -- a bird's name, studs above its head
	Crown = 24, -- the leader's crown, at most this many pixels; it shrinks with distance like a marker
	CrownHeight = 1.4, -- studs above the leader's head centre
	InteractDistance = 20, -- the interact tag's range (grab range is Config.Cargo.GrabDistance plus reach)
	BirdNameDistance = 40, -- other birds' names show this close only
	NestNameDistance = 25, -- another nest's owner (and lock) shows this close only
	NestMarkerDistance = 400, -- beyond that the nest is a dot in the owner's colour, out to this range
	NestMarker = 16, -- a flag in the owner's colour, this many pixels tall
	NestMarkerHeight = 3, -- studs above the nest
	ShoutDistance = 40, -- humans' speech bubbles show this close only, one at a time
	EffectDistance = 60, -- short pop-ups ("+12", "SQUAWK!", peck hits) show this close only
	ThreatIcon = 30, -- the red "!" over a human winding up or chasing you
	ThreatDistance = 160,
	ThreatPulseSeconds = 0.4,
	ThreatHeight = 3, -- studs above the human's head
	HighlightFill = 0.85, -- the grab target (what E would pick): white outline, faint white fill (transparency)
	HighlightOutline = 0.3, -- too heavy, or a trophy you can't take yet: grey outline, no fill
}

-- Player attribute holding when `raider` may next raid the player with this UserId (server time).
-- Attribute names can't hold "-", and Studio test players have negative UserIds.
function Config.raidCooldownAttribute(userId: number): string
	return if userId < 0 then "RaidCooldown_n" .. -userId else "RaidCooldown_" .. userId
end

-- Saving (ProfileStore). Changing StoreName starts everyone from scratch: use it to wipe test data.
Config.Data = {
	LiveStoreName = "FlockHeist_Live_v1", -- live servers' store; the public test starts clean (the old live store was "FlockHeist_Test_v1")
	StudioStoreName = "FlockHeist_Studio_v1", -- Studio playtests use this one, so tests never touch live saves
	SchemaVersion = 2, -- DataService.migrate steps older profiles up to this (2: lifetime Stats, Birds, Shinies, Settings)
	NoSaveMessage = "Your progress couldn't be loaded, so it won't be saved this session.",
	NoSaveToastDelay = 2, -- seconds after the bird first enters the park (the menu hides toasts)
	SessionEndedMessage = "Your Flock Heist save was opened somewhere else. Please rejoin.",
	DebugForceLoadFail = false, -- testing aid: true makes every load fail (play on, nothing saved). Keep false
	DebugFailSeconds = 3, -- ...after this long, as a real failed load takes seconds of retries
}

-- The bird collection (chick mode only): at the final whistle each real player scoring MinScore or more gets one
-- grown-up bird, a record with no gameplay effect (AlbumService). Album slot = kind + rarity.
Config.Collection = {
	MinScore = 30,
	TopFoods = 3, -- foods listed in a bird's story
	-- Rarity: the first rule whose share of the score came from items of that rarity or better (Config.Rarity order)
	Rarities = {
		{ Id = "Rainbow", Share = 0.15 },
		{ Id = "Golden", Share = 0.25 },
		{ Id = "Shiny", Share = 0.30 },
	}, -- otherwise Common
	-- Size: score / Config.Chick.FullSizeScore below Below; the last has none
	Sizes = {
		{ Name = "Small", Below = 0.25 },
		{ Name = "Plump", Below = 0.6 },
		{ Name = "Chonky", Below = 1 },
		{ Name = "Absolute Unit" },
	},
	-- Kind: the food with the most swallowed value this match. Every Config.Loot id needs one (self-check below).
	-- Colour: the food's main colour (Config.Loot Color). Order here is the album's order.
	Kinds = {
		{ Food = "Fry", Name = "Fry Pigeon", Color = Color3.fromRGB(245, 205, 70) },
		{ Food = "HotDog", Name = "Hot Dog Pigeon", Color = Color3.fromRGB(205, 110, 70) },
		{ Food = "Pizza", Name = "Pizza Pigeon", Color = Color3.fromRGB(235, 150, 60) },
		{ Food = "Soda", Name = "Soda Pigeon", Color = Color3.fromRGB(70, 160, 230) },
		{ Food = "Bread", Name = "Bread Pigeon", Color = Color3.fromRGB(222, 184, 135) },
		{ Food = "Cake", Name = "Cake Pigeon", Color = Color3.fromRGB(250, 240, 245) },
		{ Food = "Pretzel", Name = "Pretzel Pigeon", Color = Color3.fromRGB(165, 95, 40) },
		{ Food = "Watermelon", Name = "Melon Pigeon", Color = Color3.fromRGB(60, 150, 70) },
		{ Food = "PicnicBasket", Name = "Picnic Pigeon", Color = Color3.fromRGB(190, 140, 80) },
		{ Food = "Donut", Name = "Donut Pigeon", Color = Color3.fromRGB(255, 127, 174) },
		{ Food = "Chilli", Name = "Chilli Pigeon", Color = Color3.fromRGB(220, 40, 30) },
		{ Food = "Bubblegum", Name = "Bubblegum Pigeon", Color = Color3.fromRGB(255, 150, 200) },
	},
}

-- The collection kind for a food id, or nil.
function Config.birdKind(food: string)
	for _, kind in Config.Collection.Kinds do
		if kind.Food == food then
			return kind
		end
	end
	return nil
end

-- "Golden Pizza Pigeon"; Common has no prefix.
function Config.birdName(food: string, rarity: string): string
	local kind = Config.birdKind(food)
	return (if rarity ~= "Common" then rarity .. " " else "") .. (if kind then kind.Name else food)
end

-- The first-minute guide (UI Design Spec section 5): only in a player's first match ever.
Config.Guide = {
	ForceShow = false, -- testing aid: true shows the guide every match, saved or not. Keep false
	IncomeStepSeconds = 6, -- "Your food earns Crumbs!" stays this long once income starts
	HintSeconds = 6, -- every first-minute hint (toast and dashed ring) fades after this long
	HintReturnSeconds = 20, -- and comes back after this long without the expected action
	-- Mid-heist start (FirstMinute): a first-timer spawns gliding toward their own nest with a fry in their beak.
	AirStart = true, -- false: first-timers spawn on their nest like everyone else
	AirStartHeight = 30, -- studs above the nest top
	AirStartMinDistance = 70, -- studs from the nest, flat
	AirStartMaxDistance = 90,
	AirStartTries = 16, -- directions tried around the nest for a clear line of flight
	AirStartLoot = "Fry", -- the item they carry (made for this moment: not a spawn, adds no heat)
	AirStartClearSeconds = 3, -- the AirStart player attribute is cleared after this long (a later respawn lands on the nest)
	AirStartAimAbove = 4, -- the clear-line check aims this far above the nest top...
	AirStartPathShare = 0.95, -- ...and checks this share of the way (the nest itself is not an obstacle)
	AirStartGroundDepth = 200, -- a start point needs ground within this many studs below it
	SnackerRadius = 25, -- a Snacker within this many studs (flat) of a start point: start above him, and he chases
	FlapHintHeight = 18, -- first-timer guide: "Hold to flap" shows once they sink below this many studs above the ground without having flapped
	NestNearDistance = 40, -- "Land on the ring" inside this many studs of your nest
	RivalNestDistance = 40, -- "Steal from their plate!" inside this many studs of a rival nest with a takeable item
	-- Exceptions for first-time players (docs/02 Build/Architecture.md "How the first minute works")
	ShieldSeconds = 90, -- their nest's shield (or the late-join shield, if longer)
	BotRaidFreeSeconds = 180, -- bots do not pick their nest as a raid target this long after their first spawn
}

-- Analytics (Analytics module; docs/02 Build/Analytics events.md). Server only; in Studio it prints instead of sending.
Config.Analytics = {
	Enabled = true, -- false: nothing is printed or sent
	RecentCount = 20, -- events kept for the admin panel's Analytics tab
	ShopOpenCooldown = 10, -- shop_open is sent at most this often per player
	RaidedRecentSeconds = 30, -- LeftEarly: raided this recently before leaving
	TabletMinSide = 600, -- a touch screen without a keyboard is a Tablet if its short side is at least this many pixels, else a Phone
}

-- Lock button (raid experiment): the owner seals their nest for a short time.
Config.Lock = {
	DurationSeconds = 45, -- the nest is locked this long (stops new grabs off the nest; carried trophies stay carried)
	RechargeSeconds = 90, -- then the button recharges this long before it can be used again
	BubbleRadius = 10, -- size of the visible shield bubble around a locked nest (studs)
	Range = 40, -- the owner must be within this many studs of their nest's top to lock it, flying or landed
	StateTickSeconds = 0.2, -- how often the LockState player attribute (Ready/Active/Recharging/TooFar/Off) is refreshed
}

-- Announced rare spawns (raid experiment): one-off Golden or Rainbow loot at a random food spot.
Config.Rare = {
	-- When rares spawn is Config.Timeline: one at RareAt, then every GoldenHour.RareEverySeconds.
	GoldenChance = 0.8, -- the rest are Rainbow
	BeamHeight = 60, -- the light beam above a rare item (studs)
	SpawnOffset = Vector3.new(3, 0, 0), -- placed beside the normal item at that food spot
	Kinds = {
		Golden = {
			Label = "GOLDEN",
			Multiplier = 1.5, -- x1.5 Value when banked and x1.5 income as a trophy
			Color = Color3.fromRGB(255, 200, 40),
		},
		Rainbow = {
			Label = "RAINBOW",
			Multiplier = 2, -- x2 Value and income
			Color = Color3.fromRGB(255, 120, 220),
		},
	},
}

-- Revenge mark (raid experiment): whoever raids your nest is marked for you for a while.
Config.Revenge = {
	Seconds = 60, -- how long the raider stays marked for their victim
	BonusMultiplier = 2, -- stealing from the marked raider's nest pays this many times the trophy's Value
}

-- Income multiplier per nest spot. High or far spots are safer and earn less;
-- low spots near food are exposed and earn more. Ids match Greybox's nest spots.
Config.NestSpots = {
	-- Layout v2: every nest is on the edge, so height alone sets the multiplier (lower earns more).
	Lamppost = 1.3, -- 20 up
	Chimney = 1.2, -- 30
	Billboard = 1.15, -- 35
	BigTree = 0.9, -- 52
	ClockTower = 0.85, -- 55
	WaterTower = 0.85, -- 60
	FerrisTower = 0.8, -- 65
	ChurchSteeple = 0.8, -- 70
}

-- Chick mode (experiment, docs/01 Design/Chick Mode Design.md): every nest has a chick, banked food sits on the
-- nest until the chick eats it, the fattest chick wins (ChickService). Enabled is read at each match start, so the
-- admin panel's toggle applies from the next match. Off: the Crumbs-and-income mode, unchanged.
Config.Chick = {
	Enabled = false,
	EatBaseSeconds = 45, -- eat time = EatBaseSeconds + EatSecondsPerValue x value, capped at EatMaxSeconds
	EatSecondsPerValue = 0.8, -- value: the item's bank value (rarity, Order Up and Golden Hour included)
	EatMaxSeconds = 150, -- eat timers run only while a match runs: frozen while paused and between matches
	PriceMultiplier = 0.2, -- every in-match Crumb price (Upgrades panel stat levels) x this while chick mode is on
	FirstBankInstant = true, -- each nest owner's first bank of a match is swallowed at once
	ShrinkTo = 0.4, -- while eaten, the item shrinks from full size to this share of it
	GulpAllAtWhistle = true, -- the match end swallows everything still on a plate, before the results
	LeaderEatMultiplier = 1.0, -- eat time x this for the current leader only; 1.0 means off
	MinSize = 2, -- chick diameter in studs at score 0
	MaxSize = 8, -- and at FullSizeScore or more (square-root curve between)
	FullSizeScore = 450, -- a 5-min chick-mode bot soak winner scored 219, so a 10-min winner ends near full size (Tuning Log)
	HungryAfterSeconds = 20, -- an empty plate this long: the chick cheeps
	CheepRepeatSeconds = 10, -- and again this often while the plate stays empty
	TickSeconds = 0.25, -- how often eat timers, shrinking, plate counts and chick sizes update
	SizeTweenSeconds = 0.6, -- chick growth tween
	PopScale = 1.2, -- a gulp puffs the chick up by this much for a moment
	PopSeconds = 0.12, -- how long the puff takes (it settles back in twice that)
	ChickGap = 1, -- studs between the nest's edge and the chick
	EyeShare = 0.18, -- eye diameter, as a share of the chick's
	EyeForward = 0.42, -- eyes sit this share of the diameter towards the nest...
	EyeUp = 0.15, -- ...this share up...
	EyeSide = 0.18, -- ...and this share either side of the middle
	Color = Color3.fromRGB(200, 200, 200), -- placeholder grey ball
	EyeColor = Color3.fromRGB(30, 30, 30),
}

-- Match mode (experiment): short server-wide matches. Score = Crumbs earned this match; spending never lowers it.
Config.Match = {
	LengthSeconds = 600, -- one match
	IntermissionSeconds = 35, -- between matches: the results screen (Progress.ResultsSeconds), then the menu
	LeaderTickSeconds = 0.5, -- how often the leader and the crown are checked
	LeaderboardSize = 5, -- rows on the HUD's live leaderboard
	LateJoinSeconds = 30, -- a player counts as a late joiner (catch-up Crumbs, analytics) only if they join this long after the start
	CatchUpShare = 0.5, -- a late joiner gets this share of the current median score in Crumbs (first join in a match only)
	RepeatRaidSeconds = 90, -- one banked raid per raider per victim this often, unless it is revenge; cleared each match
	LogSampleSeconds = 10, -- match log (both modes): items resting on each nest are counted this often for the average
	LogLeaderCheckSeconds = 300, -- match log: who leads this far into the match (5:00), compared with the winner
	-- Match XP and Feathers: Config.Progress.
	-- End-of-match awards, in this order; each player gets at most one (ties go to the higher rank). A title only.
	Awards = {
		{ Label = "Top Pecker", Stat = "PeckHits" }, -- most peck hits
		{ Label = "Biggest Heist", Stat = "BiggestBank" }, -- heaviest single fresh-loot bank (Weight)
		{ Label = "Master Thief", Stat = "Raids" }, -- most trophies raided into your nest
		{ Label = "Biggest Flock", Stat = "Pigeons" }, -- most recruited pigeons at the end
		{ Label = "Mad Hatter", Stat = "HatsTaken" }, -- most hats swooped off humans; none when hats are off
	},
	MaxVisiblePigeons = 8, -- recruited pigeons drawn per player (no count is shown above this)
	PigeonSpacing = 2.6, -- studs between pigeons in the V
	PigeonFollow = 6, -- how tightly pigeons follow (higher = stiffer)
	PigeonScatterSeconds = 2, -- a scattered pigeon flies off this long, then disappears
	NestColors = { -- owner colour per nest spot, in Greybox's nest order (bird colour, nest markers)
		Color3.fromRGB(230, 80, 80),
		Color3.fromRGB(80, 150, 240),
		Color3.fromRGB(90, 200, 100),
		Color3.fromRGB(240, 200, 60),
		Color3.fromRGB(180, 100, 230),
		Color3.fromRGB(250, 140, 50),
		Color3.fromRGB(60, 210, 210),
		Color3.fromRGB(240, 120, 190),
	},
}

-- Progress between matches (ProgressService, MenuClient). Saved: XP, Bird Level, Feathers, skill nodes,
-- species, cosmetic, records and daily quests.
Config.Progress = {
	CrumbsPerXp = 10, -- match XP = floor(Crumbs earned / this) + FinishXp + PlaceXp[rank]
	FinishXp = 40, -- every finished match with a score above 0
	FirstMatchXp = 2, -- x this on the whole XP of the first such match each UTC day
	CrumbsPerFeather = 50, -- match Feathers = floor(Crumbs earned / this) + PlaceFeathers[rank]
	PlaceXp = { 40, 25, 15 }, -- 1st, 2nd, 3rd; only with a score above 0
	PlaceFeathers = { 10, 6, 4 },
	LevelXp = { 0, 100, 250, 450, 700, 1000, 1400, 1900, 2500, 3200, 4000, 4900, 5900, 7000, 8200, 9500, 11000, 12700, 14600, 16700 }, -- total XP to be at each Bird Level
	PointLevels = 20, -- every level up to this one, level 1 included, gives PointsPerLevel skill points
	PointsPerLevel = 3, -- 60 at level 20: the whole tree
	NodeCost = 1, -- node N of a branch costs N x this (1, 2, 3, 4, 5: a branch is 15); Config.SkillNodes[id].Cost
	ResultsSeconds = 8, -- the results screen shows this long, then the menu opens (Continue opens it sooner)
	ReadyStartSeconds = 3, -- once everyone in the menu is Ready, the match starts this soon
	AlarmTickSeconds = 0.2, -- Guardian "Alarm": how often nests are checked for a landed raider
	ExplorerTickSeconds = 0.5, -- Explorer sparkles and "Treasure nose": how often the client looks over the loot
	XpBarHeight = 16, -- menu: the XP bar and quest bars
	MenuMargin = 12, -- inside the cream panel that the screens still use (UIStyle.Screens places it)
	MenuEdge = 3, -- room inside the scrolling list for a button outline (UIStyle Outline)
}

function Config.levelFor(xp: number): number
	local level = 1
	for index, need in Config.Progress.LevelXp do
		if xp >= need then
			level = index
		end
	end
	return level
end

-- Skill points a bird of this level has earned in all (spent or not).
function Config.skillPoints(level: number): number
	return math.min(level, Config.Progress.PointLevels) * Config.Progress.PointsPerLevel
end

-- The skill tree: branches in panel order, each a line of nodes; a node needs the one before it.
-- Text is shown with Value put in (%g); keep it under 17 characters, it is one line on a node button.
-- Description is the Skills screen's sentence, also with Value put in (Explorer3 uses it twice). The server applies the nodes a bird owns when its match starts
-- (the Skills player attribute); code reads a node with Config.skill(player, id).
Config.Skills = {
	Enabled = false, -- false: the Skills button hides and no node applies in matches; points still come from the level and owned nodes stay saved. Iterate the branches with ipairs
	{ Id = "Thief", Name = "Thief", Nodes = {
		{ Id = "Thief1", Name = "Quick claws", Text = "Grab hold x%g", Value = 0.9, Icon = "Grip",
			Description = "You grab food faster: the hold takes %g of the usual time." },
		{ Id = "Thief2", Name = "Sharp beak", Text = "Peck wait -%g s", Value = 0.5, Icon = "Clock",
			Description = "Your peck is ready again %g s sooner." },
		{ Id = "Thief3", Name = "Soft feet", Text = "Alert %g s late", Value = 0.5, Icon = "Warning",
			Description = "A nest owner hears about your raid %g s later." },
		{ Id = "Thief4", Name = "Light touch", Text = "Trophy hold -%g s", Value = 0.1, Icon = "Trophy",
			Description = "Grabbing a trophy from a nest takes %g s less." },
		{ Id = "Thief5", Name = "Pickpocket", Text = "Snatch +%g pigeon", Value = 1, Icon = "Target",
			Description = "A peck that knocks loot loose also steals %g pigeon from that bird's flock." },
	} },
	{ Id = "Guardian", Name = "Guardian", Nodes = {
		{ Id = "Guardian1", Name = "Long lock", Text = "Lock +%g s", Value = 5, Icon = "Lock",
			Description = "Your nest lock lasts %g s longer." },
		{ Id = "Guardian2", Name = "Home beak", Text = "Nest reach +%g", Value = 1, Icon = "House",
			Description = "Near your own nest, your peck reaches %g stud further." },
		{ Id = "Guardian3", Name = "Quick lock", Text = "Recharge -%g s", Value = 10, Icon = "Clock",
			Description = "Your nest lock is ready again %g s sooner." },
		{ Id = "Guardian4", Name = "Grudge", Text = "Revenge x%g", Value = 1.25, Icon = "Coin",
			Description = "Raiding a bird who raided you pays %g times the revenge bonus." },
		{ Id = "Guardian5", Name = "Alarm", Text = "See raiders land", Value = 1, Icon = "Shield",
			Description = "See a marker wherever a raider lands at your nest." },
	} },
	{ Id = "Hauler", Name = "Hauler", Nodes = {
		{ Id = "Hauler1", Name = "Strong back", Text = "Slow carry +%g%%", Value = 5, Icon = "Speed",
			Description = "When heavy cargo slows you, you fly %g%% faster, never past full speed." },
		{ Id = "Hauler2", Name = "Old friend", Text = "Start with %g pigeon", Value = 1, Icon = "Bird",
			Description = "Start every match with %g recruited pigeon." },
		{ Id = "Hauler3", Name = "Tight flock", Text = "Scatter -%g lost", Value = 1, Icon = "Flock",
			Description = "A scatter loses %g fewer pigeon, but always at least one." },
		{ Id = "Hauler4", Name = "Team lift", Text = "Shared: +%g Lift", Value = 1, Icon = "Upgrade",
			Description = "Get +%g Lift while you carry together with other birds." },
		{ Id = "Hauler5", Name = "Big wings", Text = "Quirk loss x%g", Value = 0.5, Icon = "Check",
			Description = "Cargo quirks cost you only %g of the value, and fizzy drinks push you less." },
	} },
	{ Id = "Explorer", Name = "Explorer", Nodes = {
		{ Id = "Explorer1", Name = "Deep breath", Text = "Max stamina +%g", Value = 8, Icon = "Stamina",
			Description = "Your stamina bar holds %g more." },
		{ Id = "Explorer2", Name = "Leaf dancer", Text = "Leaf speed %g", Value = 0.7, Icon = "Speed",
			Description = "Leaves slow you less: you keep %g of your speed instead of 0.6." },
		{ Id = "Explorer3", Name = "Keen eye", Text = "Sparkle range x%g", Value = 1.5, Icon = "Star",
			Description = "Rare loot sparkles %g times bigger and can be seen from %g times as far." },
		{ Id = "Explorer4", Name = "Coffee lover", Text = "Espresso +%g s", Value = 5, Icon = "Clock",
			Description = "An espresso cup keeps you fast %g s longer." },
		{ Id = "Explorer5", Name = "Treasure nose", Text = "Finds shiny loot", Value = 1, Icon = "Pin",
			Description = "An arrow points to the nearest Shiny or better item that nobody is holding." },
	} },
}

-- Every node by Id, with Prev (the node it needs) and Cost (its place in the branch x NodeCost).
Config.SkillNodes = {}
for _, branch in ipairs(Config.Skills) do
	for index, node in branch.Nodes do
		node.Prev = if index > 1 then branch.Nodes[index - 1].Id else nil
		node.Cost = index * Config.Progress.NodeCost
		Config.SkillNodes[node.Id] = node
	end
end

-- Skill points these owned nodes cost in all (an unknown id costs nothing).
function Config.pointsSpent(skills: { string }): number
	local spent = 0
	for _, id in skills do
		local node = Config.SkillNodes[id]
		spent += if node then node.Cost else 0
	end
	return spent
end

-- The Value of a node this bird has active this match, or nil. Works on the server and the client.
function Config.skill(player: Player, id: string): number?
	local active = player:GetAttribute("Skills")
	return if active and string.find(active, id, 1, true) then Config.SkillNodes[id].Value else nil
end

-- Species (placeholders: no abilities or looks yet) and the one cosmetic slot (collar colours). Price in Feathers;
-- Price 0 is owned from the start. The first entry of each is the default choice.
-- Bird select (MenuClient): Portrait is a UIStyle.Kit.Images name (none yet: the pigeon's); Tagline is a placeholder
-- line under the name; Strength and Weakness, once a species has an ability, are its two PLAYSTYLE lines.
Config.Species = {
	{ Id = "Pigeon", Name = "Pigeon", Price = 0, Portrait = "Bird", Tagline = "The park regular" },
	{ Id = "Sparrow", Name = "Sparrow", Price = 40, Tagline = "Small, quick, everywhere" },
	{ Id = "Crow", Name = "Crow", Price = 120, Portrait = "SpeciesCrow", Tagline = "The rooftop schemer" },
	{ Id = "Parrot", Name = "Parrot", Price = 300, Tagline = "Loud and proud" },
}
-- Cosmetic slots: Collar (Config.Cosmetics), Trail (Config.Trails), Squawk (Config.Squawks). Looks and sounds only:
-- no item changes speed, hitbox, name tag, squawk radius or cooldown. Each item's source is one of: Price 0 (free),
-- Price > 0 (Feathers, bought in the Shop), or Product = a Config.Products pass key (owned with the pass). The first
-- entry of each list is the default. docs/02 Build/How to/Add a cosmetic.md
Config.Cosmetics = {
	{ Id = "Nest", Name = "Nest colour", Price = 0 }, -- no Color: the collar keeps the owner's nest colour
	{ Id = "Red", Name = "Red collar", Price = 15, Color = Color3.fromRGB(220, 60, 60) },
	{ Id = "Sky", Name = "Sky collar", Price = 15, Color = Color3.fromRGB(90, 170, 250) },
	{ Id = "Gold", Name = "Gold collar", Price = 30, Color = Color3.fromRGB(245, 190, 50) },
	{ Id = "Mint", Name = "Mint collar", Product = "FancyFlock", Color = Color3.fromRGB(120, 230, 180) },
	{ Id = "Rose", Name = "Rose collar", Product = "FancyFlock", Color = Color3.fromRGB(250, 140, 190) },
	{ Id = "Violet", Name = "Violet collar", Product = "FancyFlock", Color = Color3.fromRGB(150, 110, 240) },
	{ Id = "Coal", Name = "Coal collar", Product = "FancyFlock", Color = Color3.fromRGB(45, 45, 55) },
	{ Id = "Snow", Name = "Snow collar", Product = "FancyFlock", Color = Color3.fromRGB(245, 245, 250) },
}
-- Trails (BirdClient draws them behind every bird for everyone). Colors: the gradient from the bird back. Placeholder art.
Config.Trails = {
	{ Id = "None", Name = "No trail", Price = 0 },
	{ Id = "Sunset", Name = "Sunset", Product = "FancyFlock", Colors = { Color3.fromRGB(255, 200, 80), Color3.fromRGB(240, 80, 90) } },
	{ Id = "Ocean", Name = "Ocean", Product = "FancyFlock", Colors = { Color3.fromRGB(120, 230, 255), Color3.fromRGB(40, 90, 220) } },
	{ Id = "Lime", Name = "Lime", Product = "FancyFlock", Colors = { Color3.fromRGB(230, 255, 120), Color3.fromRGB(60, 190, 90) } },
	{ Id = "Candy", Name = "Candy", Product = "FancyFlock", Colors = { Color3.fromRGB(255, 180, 230), Color3.fromRGB(150, 110, 255) } },
	{ Id = "Ember", Name = "Ember", Product = "FancyFlock", Colors = { Color3.fromRGB(255, 240, 150), Color3.fromRGB(255, 110, 30) } },
}
Config.TrailLook = { -- the same for every trail
	Lifetime = 0.5, -- seconds a point of the trail lasts
	Transparency = 0.35, -- at the bird; it fades to clear at the tail
	Offset = 0.6, -- studs above and below the root's centre for the two attachments: the trail is twice this wide at the bird
}
-- Squawks: Sound is a Config.Sounds name. Radius, cooldown and the effect on humans are the same for every squawk.
Config.Squawks = {
	{ Id = "Classic", Name = "Classic", Price = 0, Sound = "Squawk", Icon = "GlyphSquawk" },
	{ Id = "Chirp", Name = "Chirp", Product = "SquawkPack", Sound = "SquawkChirp", Icon = "SquawkDuck" },
	{ Id = "Croak", Name = "Croak", Product = "SquawkPack", Sound = "SquawkCroak", Icon = "SquawkHorn" },
	{ Id = "Peep", Name = "Peep", Product = "SquawkPack", Sound = "SquawkPeep", Icon = "SquawkBlower" },
	{ Id = "Bellow", Name = "Bellow", Product = "SquawkPack", Sound = "SquawkBellow", Icon = "SquawkOpera" },
}

-- Robux products (ShopService). Id 0: not created yet; its shop card reads "Coming soon" and cannot be pressed. Prices
-- are read from Roblox (MarketplaceService), never typed here. Nothing sold changes a match: see the Shop's rule.
-- docs/02 Build/How to/Set up the products.md
Config.Products = {
	Order = { "FancyFlock", "SquawkPack", "FeastForAll" }, -- shop card order
	FancyFlock = { Kind = "Pass", Id = 0, Name = "Fancy Flock", Text = "5 trails and 5 collar colours", Icon = "TrailRainbow" },
	SquawkPack = { Kind = "Pass", Id = 0, Name = "Squawk Pack", Text = "4 new squawk sounds", Icon = "SquawkPack" },
	FeastForAll = { Kind = "Product", Id = 0, Name = "Feast for All", Text = "+50% XP and Feathers for everyone in a match", Icon = "Feast" },
	RetrySeconds = 30, -- a failed pass check counts as not owned and is tried again this often...
	RetryTries = 5, -- ...this many times
	ReceiptsKept = 50, -- purchase ids kept in the profile to refuse a repeat grant (newest kept)
	SaveWaitSeconds = 15, -- ProcessReceipt waits this long for the profile to save the token, else NotProcessedYet (Roblox retries)
}

-- Feast for All: one per match, from the earliest-bought token of any player present at the start. Only XP and
-- Feathers at the final whistle; never Crumbs, score, eat times or anything inside the match.
Config.Feast = {
	Bonus = 0.5, -- +50% XP and Feathers for every real player scoring above 0, after all other bonuses
	Toast = "Feast for All! Hosted by %s", -- green toast to everyone at match start
	Thanks = "Thanks, %s!", -- results screen
}

-- Daily quests (placeholders). Stat is counted by ProgressService: Banks, Raids, Matches. Text takes Goal (%d).
-- The reward is paid when the goal is reached. Progress resets each UTC day. Icon: a UIStyle.Kit.Images name.
Config.Quests = {
	{ Id = "Bank", Text = "Bank %d items", Stat = "Banks", Goal = 5, Feathers = 5, Icon = "Fries" },
	{ Id = "Raid", Text = "Raid %d nests", Stat = "Raids", Goal = 2, Feathers = 8, Icon = "Nest" },
	{ Id = "Matches", Text = "Finish %d matches", Stat = "Matches", Goal = 2, Feathers = 6, Icon = "Park" },
}

-- Weekly quests (UI Kit v1 - Menu Screens section 7). Placeholders, off until their numbers are set together with
-- the species and shop prices. Off: nothing is counted or saved and the Quests screen shows only the daily panel.
-- Same fields and Stats as the daily ones; a new week starts Monday 00:00 UTC (Config.weekOf).
Config.WeeklyQuests = {
	Enabled = false,
	ChestFeathers = 150, -- paid by itself the moment every quest in List is done
	List = {
		{ Id = "Matches", Text = "Finish %d matches", Stat = "Matches", Goal = 15, Feathers = 100, Icon = "Park" },
		{ Id = "Raid", Text = "Raid %d nests", Stat = "Raids", Goal = 25, Feathers = 100, Icon = "Nest" },
		{ Id = "Bank", Text = "Bank %d items", Stat = "Banks", Goal = 60, Feathers = 100, Icon = "Fries" },
	},
}

-- The weekly quests' week number for a time in seconds (os.time, or GetServerTimeNow on a client). Weeks start
-- Monday 00:00 UTC; day 0, 1 January 1970, was a Thursday, hence the 3.
function Config.weekOf(time: number): number
	return (time // 86400 + 3) // 7
end

-- When a week starts, in the same seconds.
function Config.weekStarts(week: number): number
	return (week * 7 - 3) * 86400
end

-- Self-check: Monday 5 January 1970 starts week 1; the Sunday before is still week 0.
if Config.weekStarts(1) ~= 4 * 86400 or Config.weekOf(4 * 86400) ~= 1 or Config.weekOf(4 * 86400 - 1) ~= 0 then
	warn("Config.weekOf self-check failed")
end

-- The Shop screen (UI Kit v1 - Menu Screens section 5): one scrolling page, a section per entry in tab order, with a
-- jump tab each. A section lists all of Config[From] (Species or Cosmetics), and/or Items: "Species.Crow" or
-- "Cosmetics.Gold" for an item sold elsewhere in Config, a Robux item { Id, Name, Robux, Icon }, or a preview of one
-- whose feature is not built yet { Id, Name, Icon, Soon = true }: shown with a "COMING LATER" tag, no price, never
-- sold. A section with no items is hidden with its tab. Robux buttons stay disabled until a developer product exists
-- for them. Never sells Feathers or anything that changes a match. Icon: a UIStyle.Kit.Images name.
Config.Shop = {
	Sections = {
		{ Id = "Robux", Title = "ROBUX", Icon = "Star", Products = true }, -- the Config.Products cards (ShopService)
		{ Id = "Featured", Title = "FEATURED", Icon = "Star", Items = { "Cosmetics.Gold", "Species.Parrot" } }, -- placeholders
		{ Id = "Birds", Title = "BIRDS", Icon = "Bird", From = "Species" },
		{ Id = "Collars", Title = "COLLARS", Icon = "Collar", From = "Cosmetics" }, -- pass collars show what unlocks them
		-- Coming later: each needs its feature built first (Menu Screens section 5, "What exists and what doesn't").
		{ Id = "Skins", Title = "BIRD SKINS", Icon = "SkinGentleman", Items = { -- a skin slot on the bird
			{ Id = "Gentleman", Name = "Gentleman", Icon = "SkinGentleman", Soon = true },
			{ Id = "Pirate", Name = "Pirate", Icon = "SkinPirate", Soon = true },
			{ Id = "Chef", Name = "Chef", Icon = "SkinChef", Soon = true },
			{ Id = "Astronaut", Name = "Astronaut", Icon = "SkinAstronaut", Soon = true },
		} },
		{ Id = "Flock", Title = "FLOCK LOOKS", Icon = "FlockHats", Items = { -- accessories on recruited pigeons
			{ Id = "Hats", Name = "Party hats", Icon = "FlockHats", Soon = true },
			{ Id = "Shades", Name = "Shades", Icon = "FlockShades", Soon = true },
			{ Id = "Crowns", Name = "Tiny crowns", Icon = "FlockCrowns", Soon = true },
		} },
		{ Id = "Nests", Title = "NEST THEMES", Icon = "Nest", Items = { -- swappable nest models
			{ Id = "Picnic", Name = "Picnic", Icon = "NestPicnic", Soon = true },
			{ Id = "Disco", Name = "Disco", Icon = "NestDisco", Soon = true },
			{ Id = "Golden", Name = "Golden", Icon = "NestGold", Soon = true },
		} },
		{ Id = "Poses", Title = "VICTORY POSES", Icon = "PoseDance", Items = { -- podium animations
			{ Id = "Dance", Name = "Dance", Icon = "PoseDance", Soon = true },
			{ Id = "Flex", Name = "Flex", Icon = "PoseFlex", Soon = true },
			{ Id = "Bow", Name = "Bow", Icon = "PoseBow", Soon = true },
		} },
		{ Id = "Server", Title = "FOR THE WHOLE SERVER", Icon = "Crown", Items = { -- XP and Feathers bonus; a festival match
			{ Id = "Festival", Name = "Server Festival", Icon = "Festival", Soon = true },
		} },
	},
}

-- Grab hold time for a prompt: trophies have a fixed hold, food's grows with Weight. The server sets it on
-- every cargo; the client lowers its own (Thief nodes; its own trophy is instant).
function Config.grabSeconds(weight: number, trophy: boolean): number
	local tuning = Config.Cargo
	if trophy then
		return tuning.TrophyHoldSeconds
	end
	local hold = math.min(weight * tuning.GrabSecondsPerWeight, tuning.GrabMaxSeconds)
	return if hold < tuning.GrabInstantBelow then 0 else hold
end

-- Combat (match experiment): the peck, bird against bird. R or the Peck button, anywhere.
Config.Combat = {
	WindupSeconds = 0.25, -- the bird leans back and flashes; get out of range to dodge
	WindupLeanDegrees = 25, -- how far it leans back during the wind-up
	DashSpeed = 70, -- studs/s, a short dash forward after the wind-up
	DashSeconds = 0.15,
	BeakOffset = 2, -- studs in front of the root: where the beak is
	HitRange = 7, -- birds this close to the beak at the end of the dash are hit
	DefenderRange = 8, -- the reach instead, while the pecker is near their own nest (the old nest swat's range)
	DefenderRadius = 25, -- "near your own nest" (the old swat's guard radius)
	CooldownSeconds = 4,
	DizzySeconds = 1, -- a bird that was carrying loot is dizzy this long
	KnockbackScale = 0.4, -- a peck's knockback, as a share of Config.Knockback (a human swat)
	WhiffSeconds = 0.6, -- how long "whiff" shows after a miss

	-- Streaks: bank StreakBanks times within StreakWindowSeconds without being pecked or swatted.
	StreakBanks = 3,
	StreakWindowSeconds = 60,
	RollBonus = 0.1, -- "On a roll": +10% Crumbs on every bank (rounded), until pecked or swatted
	RollChickText = "On a roll! +%d for your chick", -- chick mode: the bonus joins that item's plate payout
	ShutdownBonus = 30, -- Crumbs for pecking a bird that is on a roll (counts toward score); 0.6x with the value-by-weight loot

	-- Leader bounty: the crown holder is worth more.
	LeaderPeckBounty = 15, -- Crumbs for landing a peck on the crown holder; 0.6x with the value-by-weight loot
	LeaderRaidBonus = 0.25, -- banking a trophy stolen from the crown holder's nest pays this share of its Value on top
	BountyPairCooldown = 90, -- shutdown and leader bounties pay once per pecker-victim pair this often; the peck still works
}

-- The match arc (match experiment): events at fixed match times, run by MatchTimeline.
-- Times are seconds from the match start. Nothing runs in the intermission.
-- Admins type "/event <name>" in chat (or use the admin panel) to jump the match clock to an event (AdminService).
Config.Timeline = {
	-- The schedule: retune a time here and nothing else. Event names are MatchTimeline's.
	Schedule = {
		{ At = 30, Event = "CalmOver" }, -- Order Up and the seagull start, so the opening is calm
		{ At = 120, Event = "Rare" }, -- the first announced rare spawn (Golden or Rainbow)
		{ At = 240, Event = "WorldEvent" }, -- one of WorldEventPool, at random
		{ At = 360, Event = "PestControl" }, -- the exterminator visits the leader's nest
		{ At = 480, Event = "GoldenHour" }, -- until the end of the match
		{ At = 590, Event = "Countdown" }, -- the final countdown, to the end of the match
	},
	WorldEventPool = { "Hawk", "BreadLady" }, -- "Rainstorm" also exists; add it here to put it back in the draw
	ForceWorldEvent = nil, -- testing aid: one world event name always; nil picks from the pool. Keep nil
	MidRareMinSeconds = 75, -- between the first rare and Golden Hour, a rare every 75 to 105 s (random)
	MidRareMaxSeconds = 105,
	MidRareEventGap = 30, -- never within this long of the start of the world event or Pest Control

	-- Every event's numbers live below: the one tuning table for the arc.
	Hawk = {
		Seconds = 60, -- how long it hunts, then it flies off
		CircleHeight = 80, -- circles this high over the park between strikes
		CircleRadius = 90,
		CruiseSpeed = 45, -- studs/s circling and stalking
		CruiseTurnRate = 120, -- degrees/s it can turn while cruising
		StalkHeight = 40, -- hovers this far above the target during the warning
		WarnSeconds = 1.5, -- shadow on the target plus a screech, then it dives
		DiveSpeed = 120, -- studs/s: big and fast in a dive
		DiveTurnRate = 20, -- degrees/s in a dive: slow to turn, so a sharp turn as it dives dodges it (35 until the lead)
		LeadShare = 1, -- aims where the bird will be: 1 = its whole move while the dive gets there, 0 = at the bird
		DiveMaxSeconds = 2.5, -- a dive that has not hit by then pulls up
		HitRadius = 6, -- a dive passing this close catches the bird
		BodyRadius = 4, -- too big for gaps narrower than this (hedge arch, under a table): the dive pulls up
		CooldownSeconds = 5, -- climbs back up this long before the next strike
		CarrierBonus = 150, -- a bird carrying cargo counts this many studs closer: it prefers them
		StunSeconds = 1.5, -- a caught bird drops its cargo and tumbles this long
		KnockbackScale = 0.8, -- the tumble's push, as a share of a human swat's
		ShadowSize = 10, -- the warning shadow's width on the ground (studs)
	},
	BreadLady = {
		Seconds = 60, -- she scatters bread at the bench this long, then walks off
		Pieces = 40, -- bread pieces over that time: lots of small free food in one spot
		GoldenChance = 0.1, -- 1 in 10 pieces is Golden
		Scatter = 10, -- pieces land up to this far from her (studs)
		WalkSpeed = 16, -- studs/s to and from the bench (about 20 s in from the east street)
	},
	Rainstorm = {
		Seconds = 45, -- every human shelters this long; their food is unguarded
	},
	GoldenHour = {
		CrumbMultiplier = 2, -- Crumbs from banking x2 (fresh loot, and the raid bonuses for banking a stolen trophy); trophy income is not
		RareEverySeconds = 30, -- a rare spawn this often until the end
		ClockTime = 17.8, -- the sun drops to a warm late afternoon
		TintColor = Color3.fromRGB(255, 214, 150), -- golden colour correction over everything
		Saturation = 0.15, -- a little richer colour
		TweenSeconds = 3, -- how long the light takes to change
		MusicId = "rbxassetid://9038575693", -- looped during Golden Hour ("Everybody Move (b 60)" by APMOfficial); "" plays none
		MusicVolume = 0.4,
	},
	PestControl = {
		Seconds = 60, -- he stays this long once he reaches the leader's nest
		WalkSpeed = 16, -- studs/s across the park to the nest
		WalkTimeout = 25, -- if he has not arrived by then he steps to the nest
		StartDistance = 70, -- he walks in from this far out (studs), on the side away from the park centre; past 80 an edge nest's start is behind the edge wall
		Range = 60, -- net range: studs from the leader's nest. The current leader in range is the only target; else the nearest bird in range
		ReloadSeconds = 2.5, -- one net this often
		NetSpeed = 35, -- studs/s along the aim: slow, so it can be dodged
		NetGravity = 30, -- studs/s2 pull on a net in flight, for the arc
		NetRadius = 3.5, -- a net passing this close to a bird catches it
		NetMaxSeconds = 4, -- a net that hits nothing falls away after this long
		CageSeconds = 3, -- a netted bird sits in a cage this long; it also drops its cargo and loses a pigeon
		NetGraceSeconds = 3, -- after the cage opens, nets ignore that bird this long so it can get away
		StunSeconds = 4, -- a peck stuns him this long: no nets
	},
}

-- Order Up: a server-wide order for one loot type, paying extra.
Config.Order = {
	IntervalSeconds = 60, -- a new order every minute; it lasts until the next
	Multiplier = 3, -- the next matching loot banked pays this many times its payout
	Pool = { "Fry", "HotDog", "Pizza", "Soda" }, -- loot that can be ordered (no cake: too rare)
	FilledShowSeconds = 4, -- "Order filled by ..." stays on the HUD this long
}

-- A landed swat throws the bird away from the human, up, with a spin.
Config.Knockback = {
	Speed = 45, -- horizontal push (studs/s), fades as the bird slows
	Up = 32, -- upward push (studs/s)
	SpinSpeed = 18, -- spin rate (radians/s)
	SpinSeconds = 0.6,
}

-- Banking celebration at the nest.
Config.Bank = {
	Burst = 30, -- particles for normal loot
	BigBurst = 90, -- particles for big loot
	BigWeight = 6, -- loot this heavy or more gets the big burst and a server-wide message
	FloatSeconds = 1.2, -- how long the "+70" floats before it fades out
	FloatRise = 6, -- how far it rises (studs)
	-- Land to bank: carried loot banks once a carrier stands on their own nest (within Raid.NestRadius) this long.
	LandSeconds = 0.4,
	LandRingRadius = 6.5, -- the landing ring drawn round your nest while you carry (studs; the nest is 10 wide)
	LandRingWidth = 0.8,
}

-- Speed feel on the client.
Config.Feel = {
	DiveFovBoost = 10, -- camera field of view added while diving
	FovTweenSeconds = 0.3,
	WindSpeed = 40, -- wind streaks appear above this speed (studs/s)
}

-- Map art. Forest = the KayKit Forest pack in ServerStorage.Assets.Forest, prepared by tools/PrepForest.luau.
Config.Map = {
	Forest = {
		TallestTree = 45, -- the one uniform factor puts the pack's tallest tree at this height (studs)
		BigTreeMinHeight = 30, -- a tree at least this tall after the uniform factor is a big tree
		-- Extra factor per category on top of the uniform one (whole categories, never single models).
		CategoryScale = {
			BigTree = 1.105, -- lifts the shortest big tree to 35; the tallest ends at about 50
			SmallTree = 1,
			Bush = 1.5,
			Rock = 0.6,
			Grass = 0.25, -- keeps every grass tuft under 1 stud
		},
		CanopyBottomPercentile = 0.05, -- leaves start at this share of upward probes that hit the tree
		TrunkSampleHeight = 0.15, -- trunk collider width comes from the mesh's lowest share of height
		BareTrunkTop = 0.6, -- bare trees: the box collider reaches this share of height; thin pole colliders go on to the top
		BarePoleProbes = 40, -- bare trees: probes up the trunk to follow its bends
		BarePoleProbesPerSegment = 4, -- probes per pole collider segment
		-- "Role" attribute on each model, by final height (studs): at least this tall, else the next role down.
		RoleMinHeight = {
			BigTree = 30, -- else Tree
			Tree = 20, -- else YoungTree
			Hedge = 6, -- else Shrub (no collision, no tags)
			Rock = 2, -- else Pebble (no collider)
		},
		RockColliderFill = 0.85, -- rock collider width as a share of the rock's bounding box (height is full)
	},
}

-- Loot table. Value is paid IN FULL to every carrier, never split. Value is about 5 x Weight^0.9, rounded.
-- Income is what the item earns as a trophy (fry = 1), times Raid.IncomeUnit; it is not tied to Weight.
-- SpawnSize: the smallest random spawn point (Config.Spawns) it fits; none = never a random spawn.
-- Shape (optional): an Enum.PartType name for the grey-box part.
-- Model (optional): a model in ServerStorage.LootModels shown inside the (then invisible) box: Config.LootLook.
Config.Loot = {
	{
		Id = "Fry",
		Name = "French fry",
		Weight = 1,
		Income = 1,
		Value = 5,
		SpawnSize = "Small",
		-- The fries carton's box (1.25 x 2 x 0.9 at 1.2x): the grey-box fry was 0.7 x 0.7 x 2.4. Same longest side,
		-- so the same grab reach (Cargo.GrabDistance + half of it).
		Size = Vector3.new(1.5, 2.4, 1.08),
		Model = "fries_carton_v2",
		Color = Color3.fromRGB(245, 205, 70),
	},
	{
		Id = "HotDog",
		Name = "Hot dog",
		Weight = 3,
		Income = 2,
		Value = 13,
		SpawnSize = "Small",
		Size = Vector3.new(1.2, 1.2, 3.6),
		Model = "hot_dog",
		Color = Color3.fromRGB(205, 110, 70),
	},
	{
		Id = "Pizza",
		Name = "Whole pizza",
		Weight = 6,
		Income = 4,
		Value = 25,
		SpawnSize = "Medium",
		Size = Vector3.new(6, 0.6, 6),
		Model = "pizza",
		Color = Color3.fromRGB(235, 150, 60),
		Quirk = "Slices",
	},
	{
		Id = "Soda",
		Name = "Soda six-pack",
		Weight = 2,
		Income = 1.5,
		Value = 9,
		SpawnSize = "Small",
		Size = Vector3.new(2.4, 1.6, 1.6),
		Model = "soda_six_pack",
		Color = Color3.fromRGB(70, 160, 230),
		Quirk = "Fizz",
	},
	{
		Id = "Bread",
		Name = "Bread piece",
		Weight = 1,
		Income = 0.5,
		Value = 4,
		Size = Vector3.new(1.6, 0.5, 1.2),
		Model = "bread_piece",
		Color = Color3.fromRGB(222, 184, 135),
		-- Only the Bread Lady drops it (Config.Timeline.BreadLady); never a fixed food spot.
	},
	{
		Id = "Cake",
		Name = "Wedding cake",
		Weight = 40,
		Income = 8,
		Value = 140,
		Size = Vector3.new(7, 9, 7),
		Model = "wedding_cake",
		Color = Color3.fromRGB(250, 240, 245),
		Quirk = "Quality",
	},
	{
		Id = "Pretzel",
		Name = "Pretzel",
		Weight = 5,
		Income = 3,
		Value = 21,
		SpawnSize = "Medium",
		Size = Vector3.new(3, 0.8, 2.6),
		Model = "pretzel",
		Color = Color3.fromRGB(165, 95, 40),
	},
	{
		Id = "Watermelon",
		Name = "Watermelon",
		Weight = 15,
		Income = 5,
		Value = 57,
		SpawnSize = "Large",
		Size = Vector3.new(4, 4, 4),
		Shape = "Ball",
		Model = "watermelon",
		Color = Color3.fromRGB(60, 150, 70),
	},
	{
		Id = "PicnicBasket",
		Name = "Picnic basket",
		Weight = 25,
		Income = 6,
		Value = 91,
		SpawnSize = "Large",
		Size = Vector3.new(5, 3, 3.5),
		Model = "picnic_basket",
		Color = Color3.fromRGB(190, 140, 80),
	},
	{
		Id = "Donut",
		Name = "Donut",
		Weight = 1,
		Income = 1, -- trophy income the same as the fry
		Value = 5,
		SpawnSize = "Small",
		Size = Vector3.new(1.6, 0.6, 1.6),
		Model = "donut",
		Color = Color3.fromRGB(255, 127, 174),
	},
	-- Snack-power foods (Config.Powers): grey-box placeholders, no model yet.
	{
		Id = "Chilli",
		Name = "Chilli",
		Weight = 1,
		Income = 1,
		Value = 4,
		SpawnSize = "Small",
		Size = Vector3.new(0.7, 0.7, 2),
		Color = Color3.fromRGB(220, 40, 30),
	},
	{
		Id = "Bubblegum",
		Name = "Bubblegum",
		Weight = 1,
		Income = 1,
		Value = 3,
		SpawnSize = "Small",
		Size = Vector3.new(1.2, 1.2, 1.2),
		Shape = "Ball",
		Color = Color3.fromRGB(255, 150, 200),
	},
}

-- Every spawn rolls a rarity (not Config.Rare's announced rare spawns, not trophies). The multiplier is on the
-- bank payout only; trophy income ignores it. Chances add up to 1, drawn in this order.
Config.Rarity = {
	Tiers = {
		{ Id = "Common", Chance = 0.85, Multiplier = 1 },
		{ Id = "Shiny", Chance = 0.10, Multiplier = 1.5, Sparkle = Color3.fromRGB(255, 255, 255) },
		-- Color recolours grey-box loot only; modelled loot (Config.LootLook) keeps its colours and gets the Outline.
		{ Id = "Golden", Chance = 0.04, Multiplier = 2, Sparkle = Color3.fromRGB(255, 215, 90), Color = Color3.fromRGB(255, 195, 40), Glow = true, Outline = Color3.fromRGB(255, 200, 50) },
		{ Id = "Rainbow", Chance = 0.01, Multiplier = 4, Sparkle = Color3.fromRGB(255, 160, 230), Trail = true, Announce = true, Outline = "rainbow" },
	},
	SparkleSize = 2.5, -- studs: big enough to spot from across the park
	SparkleRate = 5, -- per second
	SparkleLift = 2, -- sparkles start this far above the item's top (studs)
	GlowRange = 14,
	TrailSeconds = 0.8,
}

-- Modelled loot (LootLook): models in ServerStorage.LootModels (saved in the place, not in src/), shown inside
-- the loot's invisible box. Rarity shows as effects (Config.Rarity's Outline, sparkles, glow, trail), never a recolour.
Config.LootLook = {
	Folder = "LootModels",
	PizzaSlicePrefix = "slice_", -- the pizza model's slices: slice_1 .. slice_8 (Quirks.Slices.Count)
	CakeMiddle = "tier_middle",
	CakeTop = "tier_top",
	CakeTopper = "topper",
	CakeLeanMaxDegrees = 8, -- at 0% quality the top tier leans this far (the middle tier half of it)
	CakeTopperBelow = 50, -- the topper falls off once quality drops under this %
	RainbowCycleSeconds = 2, -- the Rainbow outline goes round the colours this often
	RainbowStepSeconds = 0.1, -- how often the server updates it
	OutlineTag = "FlockHeistRarityOutline", -- CollectionService tag on every rarity outline
	OutlineMax = 20, -- each client draws the rarity outline (Golden, Rainbow, rare spawns) on at most this many items...
	OutlineRadius = 150, -- ...the nearest ones within this many studs; the rest keep their sparkles
	OutlineRefreshSeconds = 0.5, -- how often the client re-picks them
}

function Config.getRarity(id: string)
	for _, tier in Config.Rarity.Tiers do
		if tier.Id == id then
			return tier
		end
	end
	error("Unknown rarity: " .. tostring(id))
end

-- Random loose loot (LootSpawner) on the Workspace.Map Loot attachments that have Quarter and Size.
Config.Spawns = {
	Loose = 20, -- loose items on the map at once
	RespawnMin = 5, -- seconds before a taken item is replaced at a random free point (never the one just used)
	RespawnMax = 10,
	SizeRank = { Small = 1, Medium = 2, Large = 3 }, -- a point fits items of its size or smaller
	-- Item weights by quarter; only items whose SpawnSize fits the chosen point are drawn. Chilli and Bubblegum are
	-- each about a tenth of the Small draws in their quarter (the quarter's other Small weights / 8).
	Weights = {
		NE = { Pizza = 4, Soda = 4, Fry = 2, Donut = 2, HotDog = 1, Pretzel = 1, Watermelon = 1, Chilli = 1.1, Bubblegum = 1.1 }, -- cafe market
		NW = { HotDog = 4, PicnicBasket = 4, Fry = 2, Soda = 1, Pretzel = 1, Pizza = 1, Chilli = 0.9, Bubblegum = 0.9 }, -- grove picnic
		SE = { Watermelon = 5, PicnicBasket = 5, Pizza = 2, Donut = 2, Fry = 1, Soda = 1, HotDog = 1, Chilli = 0.6, Bubblegum = 0.6 }, -- bandstand lawn
		SW = { HotDog = 4, Pretzel = 4, Fry = 2, Soda = 1, Pizza = 1, Watermelon = 1, Chilli = 0.9, Bubblegum = 0.9 }, -- pond
		Centre = { Fry = 3, Soda = 2, HotDog = 2, Donut = 2, Pretzel = 1, Pizza = 1, Chilli = 1.1, Bubblegum = 1.1 }, -- inside the path loop
	},
	-- Guarded posts keep their spot, but each spawn there is this item instead of the usual one at AltChance.
	PostStock = { Vendor = "Pretzel", Camper = "Pretzel" },
	AltChance = 0.5,
}

function Config.getLoot(id: string)
	for _, def in Config.Loot do
		if def.Id == id then
			return def
		end
	end
	error("Unknown loot id: " .. tostring(id))
end

-- Cravings (CravingService; chick mode only): every nest's chick craves one food for CravingSeconds, then rests for
-- RestSeconds, each nest starting at a random point of the cycle. The craved food is loose in the park, liftable by the
-- owner alone and never the chick's last craving (nothing fits: that cycle is skipped). The first one banked on that
-- nest while it lasts pays Multiplier times when swallowed (fixed at the bank) and ends the craving. While cravings
-- are on (and chick mode), the server-wide Order Up is off.
Config.Cravings = {
	Enabled = true,
	CravingSeconds = 45,
	RestSeconds = 15,
	Multiplier = 3,
	TickSeconds = 0.5,
	BubbleDistance = 60, -- studs: the thought bubble over the chick shows within this
	BubbleSize = 46, -- pixels
	BubbleUp = 1.5, -- studs above the chick's top
	Toast = "Chick wants %s!", -- the owner's green toast (five words or fewer), %s = the food's name in lower case
}

-- Named pigeons (StatService; how to add one: docs/02 Build/How to/Add a pigeon name.md): every pigeon that joins a
-- flock gets a name from List, not already used in that flock. The owner gets a low-priority toast (never over a
-- danger or reward toast, at most one every ToastGapSeconds). Fixed names only: players never type them. No name tags.
Config.PigeonNames = {
	Enabled = true,
	ToastGapSeconds = 4,
	Joined = "%s joined your flock",
	Left = "%s has left the flock",
	Moved = "%s joined %s", -- a pigeon moved to another bird (Pickpocket): the name, then that bird's display name
	List = {
		"Kevin", "Linda", "Gary", "Brenda", "Steve", "Karen", "Dave", "Sandra", "Barry", "Debbie",
		"Nigel", "Pam", "Trevor", "Sharon", "Keith", "Julie", "Derek", "Wendy", "Colin", "Tina",
		"Graham", "Carol", "Roger", "Denise", "Malcolm", "Janet", "Clive", "Lorraine", "Terry", "Maureen",
		"Doug", "Gail", "Phil", "Bev", "Stan", "Joyce", "Ron", "Sheila", "Frank", "Doreen",
		"Alan", "Barbara", "Neil", "Gloria", "Martin", "Rita", "Brian", "Elaine", "Howard", "Shirley",
		"Lionel", "Hazel", "Vernon", "Marjorie", "Dennis", "Valerie", "Ian", "Glenda", "Bernard", "Kath",
	},
}

-- The funny feed (FeedService; how to add a line: docs/02 Build/How to/Add a feed line.md). The server sends at most
-- one line every GapSeconds and drops the oldest when more than QueueMax wait. Each event has 3 to 5 variants, one
-- picked at random. Fields: {A} and {B} are display or bot names, {food} a food name, {rarity} a rarity label.
-- Off: the old plain lines (raids, rare banks, world events, pecks, crown) go out at once and the new events are silent.
Config.Feed = {
	Enabled = true,
	-- Hint and pigeon-name toasts leave the feed up while they sit in the top-centre slot (a 5-minute soak had the
	-- feed hidden 34% of its time). Off: every toast hides the feed, as before.
	LowToastsKeepFeed = true,
	GapSeconds = 1.5,
	QueueMax = 5,
	LinesPC = 4, -- lines on screen at once
	LinesTouch = 2, -- on a phone (UI spec: the phone budget)
	Seconds = 4, -- each line fades after this long
	FadeSeconds = 0.5,
	Lines = {
		Raid = { "{A} yoinked {B}'s {food}", "{A} borrowed {B}'s {food} forever", "{B}'s {food} now lives with {A}", "{A} snuck off with {B}'s {food}" },
		Seagull = { "{A} got seagulled", "A seagull mugged {A}", "{A} lost lunch to a seagull", "Seagull 1, {A} 0" },
		Hawk = { "{A} met the hawk", "{A} had a word with the hawk", "The hawk says hi to {A}", "{A} got hawked" },
		Netted = { "{A} got bagged", "{A} is in the net", "{A} got scooped", "Pest Control caught {A}" },
		Burp = { "{A} burped on {B}", "{B} caught {A}'s burp", "{A} out-burped {B}", "{B} smelled {A}'s soda" },
		Hat = { "{A} took the {B}'s hat", "{A} nicked the {B}'s hat", "{A} is wearing the {B}'s hat" },
		RareBanked = { "{A} served a {rarity} {food}", "{A} brought home a {rarity} {food}", "A {rarity} {food} for {A}'s nest", "{A} found a {rarity} {food}" },
		CravingFed = { "{A}'s chick got its {food}", "{A}'s chick is happy: {food}", "{A} fed the {food} craving", "{food} delivered to {A}'s chick" },
	},
}

-- Hats (HatService): every human wears a grey-box hat. A player's bird that swoops close past it at speed takes it
-- (no button, claws stay free); the human reacts as to a snack taken from the hand. Hats stack on the bird's head,
-- seen by all, with no effect on speed, Lift or hitbox. A landed peck or swat knocks the top one off; any player
-- flying over it picks it up. Each hat worn at the final whistle adds BonusPerHat Crumbs to the score. Bots never
-- take hats. Never sold. How to add one: docs/02 Build/How to/Add a hat.md.
Config.Hats = {
	Enabled = true, -- the admin Hats tab switches it from the next match
	SwoopDistance = 4, -- studs from the hat to the bird's root
	SwoopSpeed = 25, -- studs/s, measured between checks: slower birds just bump past (flight cruise is 46)
	MaxTrackSpeed = 200, -- studs/s: a faster move is a teleport (respawn, admin), never a swoop
	Max = 5, -- hats on one bird
	RegrowSeconds = 60, -- a human grows a new hat this long after losing one
	BonusPerHat = 15, -- Crumbs per hat worn at the final whistle
	DropSeconds = 20, -- a knocked-off hat lies this long, then vanishes
	PickupDistance = 5, -- studs from a hat on the ground to the bird's root
	LoserWaitSeconds = 3, -- the bird that lost a hat cannot pick it up again for this long
	FallSeconds = 0.6, -- a knocked-off hat's fall to the ground
	FallMaxStuds = 200, -- how far down it looks for the ground
	CheckSeconds = 0.1, -- how often the server looks for swoops and pickups
	FullToastSeconds = 3, -- "no room" at most this often
	StackGap = 0.05, -- studs between stacked hats
	LookHeadSize = 2.8, -- the human head size the Looks are made for (decrees scale hats with the head)
	HumanSink = 0.5, -- studs a hat sits down onto a human head
	BirdSink = 0.2, -- and onto a pigeon head
	BirdScale = 0.45, -- a hat on a pigeon is this size of the human's
	WobbleDegrees = 4, -- client wobble, times the hat's place in the stack
	WobbleRate = 5, -- radians per second
	-- By human role (the post's Name). Several looks: the role's humans take them in turn. Shape "Cylinder" or
	-- "Block"; Height, Width (and Depth for blocks) in studs at LookHeadSize; Name is for the how-to and debugging.
	Looks = {
		Chef = { { Name = "Chef's hat", Shape = "Cylinder", Height = 2.6, Width = 2.2, Color = Color3.fromRGB(250, 250, 250) } },
		Guard = { { Name = "Guard cap", Shape = "Cylinder", Height = 0.9, Width = 2.7, Color = Color3.fromRGB(40, 45, 70) } },
		Vendor = { { Name = "Paper hat", Shape = "Block", Height = 1.2, Width = 2.8, Depth = 0.8, Color = Color3.fromRGB(235, 235, 225) } },
		Camper = { { Name = "Sun hat", Shape = "Cylinder", Height = 0.6, Width = 3.8, Color = Color3.fromRGB(210, 190, 130) } },
		Snacker = {
			{ Name = "Red cap", Shape = "Cylinder", Height = 0.9, Width = 2.7, Color = Color3.fromRGB(210, 60, 60) },
			{ Name = "Sun hat", Shape = "Cylinder", Height = 0.6, Width = 3.8, Color = Color3.fromRGB(240, 220, 150) },
			{ Name = "Blue cap", Shape = "Cylinder", Height = 0.9, Width = 2.7, Color = Color3.fromRGB(60, 110, 210) },
			{ Name = "Pink sun hat", Shape = "Cylinder", Height = 0.6, Width = 3.8, Color = Color3.fromRGB(240, 160, 190) },
		},
	},
	Toast = "Hat stolen! (%d/%d)",
	PickupToast = "Picked up a hat! (%d/%d)",
	FullToast = "No room for more hats!",
	KnockedToast = "Your top hat fell off!",
	ResultsLine = "Hats worn x%d", -- the results screen; the value is "+<Crumbs>"
	AdminOn = "Hats on from the next match",
	AdminOff = "Hats off from the next match",
}
-- Snack powers (PowerService; how to add one: docs/02 Build/Add a snack power.md). A bird carrying a ByFood food
-- alone may eat it (F, or the Eat button) for a short power instead of banking it: no Crumbs, no heat, and it
-- respawns as usual. One power at a time; eating another replaces it. Powers come only from park food: never sold,
-- never saved, and bots never eat. Each entry: Power = its module in ServerScriptService.FlockHeist.Powers, Icon
-- (a Config.Icons-style value), then the power's own numbers. Duration and Radius are scaled by RarityScale.
Config.Powers = {
	Enabled = true, -- the admin Powers tab switches it live
	RarityScale = { Common = 1, Shiny = 1.25, Golden = 1.5, Rainbow = 2 }, -- on Duration and Radius
	HintTimes = 3, -- the first carries of a power food (per session) show the hint and the dashed ring on Eat
	HintText = "Eat it for a power!",
	EatKey = "F",
	EatSize = 56, -- points: the phone Eat button
	RingSize = 46, -- points: the active-power ring beside the stamina arc
	RingOffset = Vector3.new(0, 2.2, 0), -- studs above the stamina arc
	RingIconShare = 0.55, -- the power icon, as a share of the ring
	RingIconY = 0.42, -- its centre, as a share of the ring's height (the seconds sit under it)
	RingDot = 4, -- points: each dot of the time-left ring
	HintSize = Vector2.new(240, 24), -- points: the hint text box
	HintLift = 16, -- points: the hint sits this far above the Eat button
	ByFood = {
		Soda = {
			Power = "Burp",
			Icon = "glyph:\u{1F4A8}",
			Radius = 28, -- studs: other birds and humans inside it
			KnockbackScale = 1.5, -- times a peck's knockback (Config.Combat.KnockbackScale); carried loot drops as for a peck
			StartleSeconds = 1.5, -- humans inside it freeze this long
			RingSeconds = 0.5, -- the ring effect grows to Radius in this time, then is gone
			Color = Color3.fromRGB(120, 200, 255),
		},
		Chilli = {
			Power = "Rocket",
			Icon = "glyph:\u{1F525}",
			Duration = 5, -- seconds; ends early on any grab (pecking is fine)
			SpeedScale = 2.2, -- forward speed
			TurnScale = 0.5, -- turning rate
			NoBoost = true, -- Boost does nothing meanwhile
			FovBoost = 18, -- degrees of wider view for the player
			FlameSize = 4, -- the flame trail everyone sees
			FlameTip = Color3.fromRGB(255, 220, 80), -- the flame's second colour
			Color = Color3.fromRGB(255, 120, 30),
		},
		Bubblegum = {
			Power = "Bubble",
			Icon = "glyph:\u{1F388}",
			Duration = 10, -- seconds, or until it absorbs one hit (swat, net, hawk, peck, burp)
			SpeedScale = 0.85, -- flight speed
			FallScale = 0.6, -- sink speed (gliding and dizzy)
			Size = 7, -- studs across
			Transparency = 0.6,
			Color = Color3.fromRGB(255, 150, 200),
		},
	},
}

-- Decrees (DecreeService; how to add one: docs/02 Build/How to/Add a decree.md): one silly rule for a whole match.
-- After the podium the winner (a real player) picks one of Cards random decrees within ChoiceSeconds; with no pick, a
-- random decree at RandomChance, else none. A server's first match has none. Every decree applies to every bird the
-- same way; nothing here is sold. List[Id] = { Name (toast and card), Text (card line), Icon (a Config.Icons-style
-- value: by the timer and on the card), then the decree's own numbers }. Order lists the Ids in the draw.
Config.Decrees = {
	Enabled = true, -- the admin Decrees tab switches it from the next match
	Cards = 3,
	ChoiceSeconds = 8,
	ChoiceGraceSeconds = 1, -- a tap this late still counts (the trip to the server)
	RandomChance = 0.5,
	Toast = "Decree: %s!", -- green toast for everyone at the match start, %s = the decree's Name
	ToastBy = "Decree: %s! (picked by %s)", -- the winner's pick, with their display name
	PickedToast = "Next match: %s!", -- the winner's own toast after tapping a card
	CardTitle = "Pick the next match's decree!",
	ForceNext = "Next match: %s", -- admin replies (Decrees tab)
	ForceNone = "Next match: no forced decree",
	ForceUnknown = "Unknown decree",
	Order = { "LowGravity", "BigHeads", "TinyHumans", "GoldenPark", "RaidNight", "PowerHour" },
	-- Never dealt as a card or rolled at random; the module stays and the admin can still force it.
	-- LowGravity: 16 bot stuck events in its 5-minute soak (2026-12-05).
	OutOfPool = { LowGravity = true },
	List = {
		LowGravity = { Name = "Low gravity", Text = "Birds and dropped food fall slowly", Icon = "glyph:\u{1F4A8}", FallScale = 0.4 },
		BigHeads = { Name = "Big heads", Text = "Every head is twice the size", Icon = "glyph:\u{1F5FF}", HeadScale = 2, CheckSeconds = 1 },
		TinyHumans = { Name = "Tiny humans", Text = "Humans are small, with short arms", Icon = "glyph:\u{1F90F}", Scale = 0.6 },
		GoldenPark = { Name = "Golden park", Text = "Shiny, Golden and Rainbow food x5", Icon = "glyph:\u{2728}", ChanceScale = 5 },
		RaidNight = { Name = "Raid night", Text = "Nest locks don't work", Icon = "glyph:\u{1F319}", LockOffText = "Raid night: no locks!" },
		PowerHour = { Name = "Power hour", Text = "Power foods everywhere, powers last x2", Icon = "glyph:\u{26A1}", SpawnScale = 3, DurationScale = 2 },
	},
}

-- The ByFood entry for a power name ("Rocket"), or nil.
function Config.powerDef(name: string?)
	for _, def in Config.Powers.ByFood do
		if def.Power == name then
			return def
		end
	end
	return nil
end

-- Admin panel (AdminService, AdminClient): for running playtests in live servers. F2 on PC, the gear top
-- right on phone. Only these UserIds get the panel and the /event and /growth chat commands; the server
-- checks every action. In Studio everyone is an admin, so test players can use it too.
Config.Admin = {
	UserIds = { 1006087597 }, -- Pavel
	MatchLengths = { 2, 5, 10, 15 }, -- minutes, the Match tab's length buttons (applies to the current match too)
	BirdScales = { 0.75, 1, 1.5 }, -- every bird's character scale (the bird test)
	PigeonStep = 1, -- pigeons per Give or Remove press
	-- Chick tab: Config.Cravings values an admin may change live (cravings started or banked from then on).
	CravingSliders = {
		{ Key = "CravingSeconds", Min = 10, Max = 120, Step = 5 },
		{ Key = "RestSeconds", Min = 0, Max = 60, Step = 5 },
		{ Key = "Multiplier", Min = 1, Max = 10, Step = 1 },
	},
	XpStep = 250, -- XP per Give XP press
	FeatherStep = 100, -- Feathers per Give Feathers press
	TeleportHeight = 25, -- studs above the nest top or the quarter's ground
	ConfirmSeconds = 3, -- End match, Reset and Kick need a second press within this time
	InfoRefreshSeconds = 0.5, -- the Info tab's FPS, ping and player count
	BotDebugRefreshSeconds = 0.25, -- the World tab's bot debug view: labels and target lines
	-- Chick tab: Config.Chick values an admin may change live (they apply to items banked from then on).
	ChickSliders = {
		{ Key = "EatBaseSeconds", Min = 0, Max = 120, Step = 5 },
		{ Key = "EatSecondsPerValue", Min = 0, Max = 3, Step = 0.1 },
		{ Key = "EatMaxSeconds", Min = 10, Max = 300, Step = 10 },
		{ Key = "LeaderEatMultiplier", Min = 0.5, Max = 3, Step = 0.1 },
		{ Key = "PriceMultiplier", Min = 0.05, Max = 1, Step = 0.05 }, -- live: prices follow at once
	},
	-- Hats tab: Config.Hats values an admin may change live.
	HatSliders = {
		{ Key = "SwoopDistance", Min = 1, Max = 12, Step = 0.5 },
		{ Key = "BonusPerHat", Min = 0, Max = 100, Step = 5 },
		{ Key = "RegrowSeconds", Min = 5, Max = 300, Step = 5 },
	},
	-- Powers tab: Config.Powers.ByFood values an admin may change live (they apply to powers eaten from then on).
	PowerSliders = {
		{ Food = "Soda", Key = "Radius", Label = "Burp radius", Min = 8, Max = 60, Step = 2 },
		{ Food = "Chilli", Key = "SpeedScale", Label = "Rocket speed", Min = 1, Max = 4, Step = 0.1 },
		{ Food = "Chilli", Key = "Duration", Label = "Rocket seconds", Min = 1, Max = 15, Step = 0.5 },
		{ Food = "Bubblegum", Key = "Duration", Label = "Bubble seconds", Min = 2, Max = 30, Step = 1 },
	},
	-- Teleport targets besides the nests (X, Z on the park, see Pigeon Park Map).
	Quarters = {
		{ Name = "Plaza", X = 0, Z = 0 },
		{ Name = "NW Grove", X = -150, Z = -150 },
		{ Name = "NE Cafe", X = 150, Z = -150 },
		{ Name = "SE Bandstand", X = 150, Z = 150 },
		{ Name = "SW Pond", X = -150, Z = 150 },
	},
}

function Config.isAdmin(userId: number): boolean
	return table.find(Config.Admin.UserIds, userId) ~= nil or game:GetService("RunService"):IsStudio()
end

-- Anti-cheat (AntiCheat on the server): remote rate limits and the movement check. Never kicks or bans.
-- Off: no rate limits and no movement check, exactly as before.
Config.AntiCheat = {
	Enabled = true,
	Mode = "Log", -- quiet test: log only (see how often real phones exceed LagSeconds). "Log": only log breaches. "Correct": also put the bird back and refuse the grab, bank,
	-- peck, swoop, pickup, eat or lock asked for in that moment
	-- Movement: a distance budget that refills at the bird's top legal speed and holds at most LagSeconds of it,
	-- so a burst of late position updates after lag passes but a teleport or a steady speed hack does not.
	BaseSpeed = 110, -- studs/s: above every legal top speed (FlyLook.MaxSpeed 95, Boost.MaxSpeed 90, a dive with sink)
	Tolerance = 1.25, -- times the top speed (rounding, server/client frame timing)
	LagSeconds = 1, -- the budget holds this many seconds of top speed (a lag spike's catch-up); also the largest hop that passes
	SlackStuds = 12, -- always allowed on top (a knock against a wall, a steep fall)
	SpawnGraceSeconds = 3, -- after a new body: the server puts it on the nest or mid-air (the first minute)
	KnockGraceSeconds = 1.5, -- after a swat, peck, burp or hawk: the client throws the bird
	TeleportGraceSeconds = 1, -- after the server moves a bird (admin teleport)
	ReachSlack = 4, -- studs added to the server's grab reach for lag (always on, also with Enabled false)
	LogEverySeconds = 5, -- at most one breach line and analytics event per player this often
	TooFastText = "Too fast: try again", -- the admin panel's reply when its remote is over the rate limit
	-- Remotes: each player may fire each remote Burst times at once, refilling at PerSecond. Extra calls are ignored.
	Rates = {
		Default = { Burst = 5, PerSecond = 2 },
		Drop = { Burst = 5, PerSecond = 4 },
		Squawk = { Burst = 3, PerSecond = 2 }, -- the cooldown is Human.SquawkCooldown
		Peck = { Burst = 3, PerSecond = 3 }, -- the cooldown is Combat.CooldownSeconds
		LockNest = { Burst = 3, PerSecond = 1 },
		BuyStat = { Burst = 8, PerSecond = 4 },
		UpgradesPanel = { Burst = 6, PerSecond = 3 },
		Menu = { Burst = 20, PerSecond = 8 }, -- menu taps (buy, select, ready)
		Eat = { Burst = 3, PerSecond = 2 },
		Decree = { Burst = 3, PerSecond = 2 },
		Analytics = { Burst = 6, PerSecond = 2 },
		Admin = { Burst = 20, PerSecond = 10 },
	},
}

-- Guard: a failing step (one bird's, one service's) is logged and the match carries on.
Config.Guard = {
	WarnEverySeconds = 10, -- a step that keeps failing warns at most this often (per step name)
}

-- Performance (PigeonClient, BirdClient, PerformanceClient): what each client draws. Looks only: nothing here
-- changes a rule or what the server decides. Off: everything is drawn as before.
Config.Performance = {
	Enabled = true,
	FlockDrawDistance = 220, -- studs from the camera: a bird farther away draws no flock pigeons
	TrailDrawDistance = 180, -- studs: a bird's trail (cosmetic) stops drawing beyond this
	HatWobbleDistance = 80, -- studs: hats farther away stop wobbling (they stay on the head)
	CheckSeconds = 0.5, -- how often PerformanceClient re-checks trail distances
	-- Low detail: on by itself on touch devices without a keyboard; the admin Info tab can force it on or off
	-- for everyone in the server (the LowDetail attribute on ReplicatedStorage.FlockHeist). The player's Detail setting
	-- (Config.Settings) beats Auto; the admin's force beats both.
	LowDetail = {
		AutoOnTouch = true,
		FlockPigeonsPerBird = 3, -- instead of Match.MaxVisiblePigeons
		DistanceScale = 0.5, -- times every draw distance above
		ParticleScale = 0.4, -- times every particle emitter's Rate
		Trails = false, -- no trails at all (cosmetic and rare-food trails)
		SmallShadowSize = 4, -- parts smaller than this (studs, longest side) cast no shadow
	},
	AdminReply = "Low detail: %s", -- %s = "auto", "on" or "off"
}

-- True when this client should draw in low detail (Config.Performance.LowDetail). Client only.
function Config.lowDetail(): boolean
	local P = Config.Performance
	if not P.Enabled then
		return false
	end
	local forced = game:GetService("ReplicatedStorage"):WaitForChild("FlockHeist"):GetAttribute("LowDetail")
	if forced ~= nil then
		return forced
	end
	-- The player's choice, set on this client only by SettingsClient: "Low", "High", or nil for Auto.
	local me = game:GetService("Players").LocalPlayer -- nil on the server
	local chosen = me and me:GetAttribute(Config.Settings.DetailAttribute)
	if chosen ~= nil then
		return chosen == "Low"
	end
	local input = game:GetService("UserInputService")
	return P.LowDetail.AutoOnTouch and input.TouchEnabled and not input.KeyboardEnabled
end

-- Player settings (SettingsClient, ProgressService). Saved in the profile's Settings table as [key] = value; a key
-- not saved yet reads its Default. Every Default leaves the game as it was before settings existed. Enabled false:
-- no Settings button, the server ignores changes, every client uses the defaults. Looks and sound only: nothing here
-- changes a rule or anything the server decides.
--   Steps:  the value is a step number 1..#Steps (Steps[n] is what it does)
--   Toggle: true or false
--   Choice: one of Options
Config.Settings = {
	Enabled = true,
	List = {
		{ Key = "Music", Label = "Music", Kind = "Steps", Steps = { 0, 0.25, 0.5, 0.75, 1 }, Default = 5 }, -- volume x
		{ Key = "Sound", Label = "Sounds", Kind = "Steps", Steps = { 0, 0.25, 0.5, 0.75, 1 }, Default = 5 }, -- volume x
		{ Key = "Sensitivity", Label = "Look speed", Kind = "Steps", Steps = { 0.5, 0.75, 1, 1.5, 2 }, Default = 3 }, -- camera turn x
		{ Key = "InvertLook", Label = "Invert look", Kind = "Toggle", Default = false },
		{ Key = "Detail", Label = "Detail", Kind = "Choice", Options = { "Auto", "Low", "High" }, Default = "Auto" },
		{ Key = "Feed", Label = "Funny feed", Kind = "Toggle", Default = true },
	},
	Title = "SETTINGS",
	ButtonLabel = "Settings", -- the results screen and the standings pop-up
	OnText = "ON",
	OffText = "OFF",
	ShowTipsLabel = "Show tips again",
	ShowTipsReply = "Tips are on for this match, or the next one",
	-- Look speed and invert turn the camera after Roblox's camera has: a turn bigger than this in one frame is a
	-- reset (respawn, the menu or results letting go of the camera) and is left alone.
	LookResetRadians = 1, -- (a new body is always a reset too)
	SendDelaySeconds = 0.4, -- a change goes to the server this long after the tap, with the latest value (rate limit)
	LookMaxPitchRadians = 1.35, -- the up-down limit while turned here (Roblox's own camera stops near 1.4)
	PlusText = "+",
	MinusText = "-",
	DetailAttribute = "SettingDetail", -- on the LocalPlayer, set on that client only: "Low", "High" or nil (Auto)
	FeedAttribute = "SettingFeedOff", -- on the LocalPlayer, client only: true hides the funny feed
}

-- The setting def for a key, or nil.
function Config.settingDef(key: any)
	for _, def in Config.Settings.List do
		if def.Key == key then
			return def
		end
	end
	return nil
end

-- True if `value` is allowed for setting `key` (the server checks every change with this).
function Config.settingValid(key: any, value: any): boolean
	local def = Config.settingDef(key)
	if not def then
		return false
	elseif def.Kind == "Steps" then
		return type(value) == "number" and value == math.floor(value) and value >= 1 and value <= #def.Steps
	elseif def.Kind == "Toggle" then
		return type(value) == "boolean"
	end
	return type(value) == "string" and table.find(def.Options, value) ~= nil
end

-- The value of setting `key` in a saved Settings table (or nil), falling back to its Default.
function Config.setting(saved: { [string]: any }?, key: string): any
	local value = saved and saved[key]
	if Config.Settings.Enabled and value ~= nil and Config.settingValid(key, value) then
		return value
	end
	return (Config.settingDef(key) :: any).Default
end

-- Boost mode: the Stamina stat buys a bigger boost tank (same numbers, new words in the Upgrades panel).
if Config.Flight.StaminaMode == "Boost" then
	Config.Stats.Stamina.Effect = string.format("+%d boost tank", Config.Stats.Stamina.PerLevel)
	Config.Stats.Stamina.Short = "Bigger boost"
end

-- Chick mode: eat time for an item of this bank value; `leader` = the nest owner leads the match.
function Config.eatSeconds(value: number, leader: boolean?): number
	local C = Config.Chick
	local seconds = math.min(C.EatBaseSeconds + C.EatSecondsPerValue * value, C.EatMaxSeconds)
	return seconds * (if leader then C.LeaderEatMultiplier else 1)
end
assert(Config.eatSeconds(0) == Config.Chick.EatBaseSeconds and Config.eatSeconds(1e6) == Config.Chick.EatMaxSeconds, "Config.eatSeconds: base at 0, capped")

-- Chick mode: chick diameter for a score.
function Config.chickSize(score: number): number
	local C = Config.Chick
	return C.MinSize + (C.MaxSize - C.MinSize) * math.min(1, math.sqrt(math.max(score, 0) / C.FullSizeScore))
end
assert(Config.chickSize(0) == Config.Chick.MinSize and Config.chickSize(Config.Chick.FullSizeScore * 4) == Config.Chick.MaxSize, "Config.chickSize: min at 0, max at full")

-- Self-check: the boost maths (Config.boostTarget, Config.climbSpeedShare).
do
	local function near(a: number, b: number): boolean
		return math.abs(a - b) < 0.01
	end
	local B, cruise = Config.Boost, Config.FlyLook.CruiseSpeed
	assert(near(Config.boostTarget(cruise, 1), cruise * (1 + B.Extra)), "Config.boostTarget: an empty beak gets the full boost")
	assert(near(Config.boostTarget(cruise, Config.Cargo.MinCarrySpeed), cruise * (1 + B.Extra * B.HeavyShare)), "Config.boostTarget: cargo at Lift gets HeavyShare")
	assert(Config.boostTarget(B.MaxSpeed, 1) == B.MaxSpeed, "Config.boostTarget: capped at MaxSpeed")
	assert(Config.boostTarget(B.MaxSpeed + 10, 1) == B.MaxSpeed + 10, "Config.boostTarget: never slows a faster bird")
	local steepest = math.rad(Config.FlyLook.MaxClimbDegrees)
	assert(Config.climbSpeedShare(0, steepest) == 1 and Config.climbSpeedShare(-0.5, steepest) == 1, "Config.climbSpeedShare: level and descending are full speed")
	assert(near(Config.climbSpeedShare(steepest, steepest), B.ClimbSpeedShare), "Config.climbSpeedShare: the steepest climb is ClimbSpeedShare")
end

-- Self-check: every power food exists and names a power.
for food, def in Config.Powers.ByFood do
	assert(Config.getLoot(food) and def.Power and Config.powerDef(def.Power) == def, "Config.Powers.ByFood: bad entry " .. food)
end

-- Self-check: every food has a collection kind.
for event, lines in Config.Feed.Lines do
	assert(#lines >= 3 and #lines <= 5, "Config.Feed.Lines." .. event .. " needs 3 to 5 variants")
end
for _, loot in Config.Loot do
	assert(Config.birdKind(loot.Id), "Config.Collection.Kinds needs a kind for " .. loot.Id)
end
assert(Config.birdName("Pizza", "Golden") == "Golden Pizza Pigeon" and Config.birdName("Fry", "Common") == "Fry Pigeon", "Config.birdName self-check")
for _, def in Config.Settings.List do
	assert(Config.settingValid(def.Key, def.Default), "Config.Settings: bad Default for " .. def.Key)
end
assert(not Config.settingValid("Music", 6) and not Config.settingValid("Music", 2.5) and not Config.settingValid("Detail", "Ultra")
	and not Config.settingValid("Feed", 1) and not Config.settingValid("Nope", true) and Config.setting({ Music = 99 }, "Music") == 5,
	"Config.Settings self-check")

return Config
