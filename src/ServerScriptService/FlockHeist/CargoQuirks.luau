--!nonstrict
-- CargoQuirks: cargo with personality. CargoService calls in while cargo is in the air.
--
--   Slices   (pizza)  a hit on a carrier knocks slices off; a sharp, fast turn may too. Each lost slice pays less.
--   Quality  (cake)   bumps and steep dives lower a 0-100% quality; the payout scales with it.
--   Fizz     (soda)   every few seconds it fizzes and jets every carrier sideways.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local LootLook = require(script.Parent:WaitForChild("LootLook"))

local CargoQuirks = {}

local FRESH_GAP = 0.25 -- seconds without a step: the cargo was put down, so turning and bumps start over

local jolt = function(_player: Player, _push: Vector3) end

local function nextFizzTime(now: number): number
	local fizz = Config.Quirks.Fizz
	return now + fizz.MinSeconds + math.random() * (fizz.MaxSeconds - fizz.MinSeconds)
end

-- The look (LootLook) follows the quirk: lost slices hidden, the cake leaning, its topper gone below
-- CakeTopperBelow. `drop`: the change just happened, so the piece falls off instead of vanishing.
local function refreshLook(cargo, drop: boolean?)
	local look, q, kind = cargo.Look, cargo.Quirk, cargo.Def.Quirk
	if not look or not q then
		return
	end
	local LL = Config.LootLook
	if kind == "Slices" then
		for index = 1, Config.Quirks.Slices.Count do
			local name = LL.PizzaSlicePrefix .. index
			if index > q.Slices and drop then
				LootLook.dropPiece(look, name) -- false (nothing) once it is already hidden
			else
				LootLook.setPiece(look, name, index <= q.Slices)
			end
		end
	elseif kind == "Quality" then
		LootLook.lean(look, LL.CakeLeanMaxDegrees * (100 - q.Quality) / 100)
		local topperOn = q.Quality >= LL.CakeTopperBelow
		if not topperOn and drop then
			LootLook.dropPiece(look, LL.CakeTopper)
		else
			LootLook.setPiece(look, LL.CakeTopper, topperOn)
		end
	end
end
CargoQuirks.refreshLook = refreshLook

local function dropSlice(cargo)
	if cargo.Look then
		refreshLook(cargo, true) -- the modelled slice falls off
		Sfx.play("Grab", cargo.Part)
		return
	end
	local slices = Config.Quirks.Slices
	local slice = Instance.new("Part")
	slice.Name = "PizzaSlice"
	slice.Size = Vector3.new(2, 0.5, 2.5)
	slice.Color = cargo.Def.Color
	slice.Material = Enum.Material.SmoothPlastic
	slice.CFrame = cargo.Part.CFrame
	slice.Parent = cargo.Part.Parent
	slice:SetNetworkOwner(nil) -- the server owns everything cargo-related
	Debris:AddItem(slice, slices.FallenSliceSeconds)
	Sfx.play("Grab", cargo.Part)
end

function CargoQuirks.init(options)
	jolt = options.Jolt or jolt
end

-- Fresh state: a whole pizza, a perfect cake, a calm six-pack.
function CargoQuirks.reset(cargo)
	cargo.Quirk = {
		LastStep = 0,
		-- Slices
		Slices = Config.Quirks.Slices.Count,
		Tilt = 0,
		Heading = nil,
		LastSlice = 0,
		-- Quality
		Quality = 100,
		LastVelocity = nil,
		LastBump = 0,
		-- Fizz
		NextFizz = 0,
		FizzShownUntil = 0,
	}
	refreshLook(cargo)
end

-- Called every frame while the cargo is lifted. `velocity` is the carriers' average velocity.
function CargoQuirks.step(cargo, velocity: Vector3, dt: number, now: number)
	local kind = cargo.Def.Quirk
	local q = cargo.Quirk
	if not kind or not q then
		return
	end
	local fresh = now - q.LastStep > FRESH_GAP
	q.LastStep = now

	if kind == "Slices" then
		local tuning = Config.Quirks.Slices
		if fresh then
			q.Heading = nil
			q.Tilt = 0
		end
		local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
		local turnRate = 0
		if horizontal.Magnitude >= tuning.MinTurnSpeed then
			local heading = math.atan2(horizontal.X, horizontal.Z)
			if q.Heading then
				local change = (heading - q.Heading + math.pi) % (2 * math.pi) - math.pi
				turnRate = math.deg(change) / dt
			end
			q.Heading = heading
		else
			q.Heading = nil
		end
		local target = math.clamp(turnRate * tuning.TiltPerTurnRate, -90, 90)
		q.Tilt += (target - q.Tilt) * (1 - math.exp(-tuning.TiltFollow * dt))
		local sharp = math.abs(turnRate) >= tuning.SharpTurnRate
			and horizontal.Magnitude >= tuning.SharpTurnSpeed * Config.FlyLook.CruiseSpeed
		if sharp and q.Slices > 0 and now - q.LastSlice > tuning.SliceGrace and math.random() < tuning.TurnChancePerSecond * dt then
			q.Slices -= 1
			q.LastSlice = now
			q.Tilt *= 0.3 -- the pizza settles a little after losing a slice
			dropSlice(cargo)
		end
	elseif kind == "Quality" then
		local tuning = Config.Quirks.Quality
		if fresh or not q.LastVelocity then
			q.LastVelocity = velocity
		end
		-- LastVelocity is a short running average. The server gets the bird's velocity smoothed by the
		-- network, so a crash shows up over several steps; compare against the average, not the last step.
		-- Only slowing down counts: a flap speeds the bird up and must not hurt the cake.
		local slowdown = q.LastVelocity.Magnitude - velocity.Magnitude
		q.LastVelocity = q.LastVelocity:Lerp(velocity, 1 - math.exp(-dt / tuning.BumpWindow))
		if slowdown >= tuning.BumpDeltaV and now - q.LastBump > tuning.BumpGrace then
			q.Quality -= tuning.BumpLoss
			q.LastBump = now
		end
		if velocity.Y < -tuning.DiveSpeed then
			q.Quality -= tuning.DiveLossPerSecond * dt
		end
		q.Quality = math.clamp(q.Quality, 0, 100)
		if math.abs(q.Quality - (q.ShownQuality or 100)) >= 1 then
			q.ShownQuality = q.Quality
			refreshLook(cargo, true) -- lean a little more; the topper falls off below CakeTopperBelow
		end
	elseif kind == "Fizz" then
		local tuning = Config.Quirks.Fizz
		if fresh then
			q.NextFizz = nextFizzTime(now)
		end
		if now >= q.NextFizz then
			q.NextFizz = nextFizzTime(now)
			q.FizzShownUntil = now + tuning.ShowSeconds
			Sfx.play("Fizz", cargo.Part)
			-- Sideways relative to the way the flock is flying, left or right at random.
			local horizontal = Vector3.new(velocity.X, 0, velocity.Z)
			local forward = if horizontal.Magnitude > 1 then horizontal.Unit else Vector3.new(0, 0, -1)
			local side = Vector3.new(-forward.Z, 0, forward.X) * (if math.random() < 0.5 then -1 else 1)
			for _, player in cargo.Carriers do
				jolt(player, side * tuning.JetSpeed)
			end
		end
	end
end

-- A hit on one of the carriers (human swat, peck, wall crash, hawk): the pizza loses HitSlicesMin..Max slices.
-- Returns how many fell.
function CargoQuirks.hit(cargo, now: number): number
	local q = cargo.Quirk
	if cargo.Def.Quirk ~= "Slices" or not q or q.Slices <= 0 then
		return 0
	end
	local tuning = Config.Quirks.Slices
	local lost = math.min(q.Slices, math.random(tuning.HitSlicesMin, tuning.HitSlicesMax))
	q.Slices -= lost
	q.LastSlice = now
	dropSlice(cargo)
	return lost
end

-- Extra rotation for the cargo part (the pizza's tilt).
function CargoQuirks.rotation(cargo): CFrame
	local q = cargo.Quirk
	if cargo.Def.Quirk == "Slices" and q then
		return CFrame.Angles(0, 0, math.rad(q.Tilt))
	end
	return CFrame.identity
end

-- What this cargo pays a carrier right now, before any order bonus. `penaltyScale` shrinks what the quirk
-- took off (Hauler "Big wings": 0.5); nil = the whole penalty.
function CargoQuirks.payout(cargo, penaltyScale: number?): number
	local def, q = cargo.Def, cargo.Quirk
	local pays = def.Value
	if def.Quirk == "Slices" and q then
		local tuning = Config.Quirks.Slices
		pays = math.max(0, def.Value - (tuning.Count - q.Slices) * tuning.LossPerSlice)
	elseif def.Quirk == "Quality" and q then
		pays = math.floor(def.Value * q.Quality / 100 + 0.5)
	end
	return def.Value - (def.Value - pays) * (penaltyScale or 1)
end

-- The quirk state the carrier's tag shows ("3/4 slices", "80%", "FIZZ!"), or nil.
function CargoQuirks.state(cargo): string?
	local def, q = cargo.Def, cargo.Quirk
	if not q or not def.Quirk then
		return nil
	end
	if def.Quirk == "Slices" then
		return string.format("%d/%d slices", q.Slices, Config.Quirks.Slices.Count)
	elseif def.Quirk == "Quality" then
		return string.format("%d%%", math.floor(q.Quality + 0.5))
	elseif def.Quirk == "Fizz" then
		local now = os.clock()
		if now < q.FizzShownUntil then
			return "FIZZ!"
		elseif now - q.LastStep < FRESH_GAP and q.NextFizz - now < Config.Quirks.Fizz.WarnSeconds then
			return "shaking..."
		end
	end
	return nil
end

return CargoQuirks
