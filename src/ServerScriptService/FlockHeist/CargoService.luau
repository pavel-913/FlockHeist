--!nonstrict
-- CargoService: loot, grabbing, combined Lift, carrying and banking.
--
-- The rule the whole game rests on:
--   cargo moves when the summed Lift of everyone holding it >= its Weight.
--
-- Carrying is NOT real rope physics. The server owns the cargo and eases it toward
-- the average position of its carriers. Ropes are Beams, purely visual. This keeps
-- the cargo stable no matter how many birds hold it or how laggy they are.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local CargoQuirks = require(script.Parent:WaitForChild("CargoQuirks"))
local LootLook = require(script.Parent:WaitForChild("LootLook"))
local HeatService = require(script.Parent:WaitForChild("HeatService"))
local Birds = require(script.Parent:WaitForChild("Birds"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))
local Guard = require(script.Parent:WaitForChild("Guard"))

local CargoService = {}

local cargos = {} -- every cargo record
local byPart: { [BasePart]: any } = {} -- cargo record by its part, for bots (grab, holdBegin, holdEnd)
local carrying = {} -- [Player] = cargo record they hold
local Nests = nil -- NestService (raid experiment): where loot banks and who may raid
local Chick = nil -- ChickService (chick mode): eat timers on items resting on a nest
local groundY = 0
local lootFolder: Instance? = nil
local notify = function(_player: Player, _text: string) end
local onRobbed = function(_guardId: string, _player: Player) end
local onBanked = function(_def, _carriers: { Player }, _value: number, _position: Vector3, _rarity: string?, _roll: string?, _payouts: { [Player]: number }?) end
local onRecovered = function(_cargo) end
local payoutMultiplier = function(_lootId: string, _carriers: { Player }, _nest: any?): number -- _nest: where it banks
	return 1
end
local gripHolds = function(_player: Player): boolean
	return false
end
local canTakeTrophy = function(_raider: Player, _owner: Player): (boolean, string?)
	return true, nil
end
local onLooseTaken = function(_point) end -- LootSpawner: a loose item left its spawn point
local onGrabbed = function(_player: Player, _parkFood: boolean) end

-- x1 for normal loot; Golden and Rainbow multiply the payout and the trophy income.
local function rarityMultiplier(cargo): number
	return if cargo.Rarity then Config.Rare.Kinds[cargo.Rarity].Multiplier else 1
end

-- The spawn's rolled rarity (Config.Rarity): multiplies the bank payout only, never trophy income.
local function rollMultiplier(cargo): number
	return if cargo.Roll then Config.getRarity(cargo.Roll).Multiplier else 1
end

local function rollRarity(): string
	local draw = math.random()
	for _, tier in Config.Rarity.Tiers do
		draw -= tier.Chance
		if draw < 0 then
			return tier.Id
		end
	end
	return Config.Rarity.Tiers[1].Id
end

-- Sets a cargo's rolled rarity and its look: Shiny and up sparkle, Golden glows gold, Rainbow trails.
local function setRoll(cargo, roll: string?)
	local part, def = cargo.Part, cargo.Def
	for _, child in part:GetChildren() do
		if child.Name == "RollDress" then
			child:Destroy()
		end
	end
	cargo.Roll = if roll == "Common" then nil else roll
	part:SetAttribute("Roll", cargo.Roll)
	part:SetAttribute("Value", math.floor(def.Value * rollMultiplier(cargo) + 0.5))
	if cargo.Rarity then
		return -- an announced rare keeps its own look (dressRare)
	end
	part.Color = def.Color
	part.Material = Enum.Material.SmoothPlastic
	if not cargo.Roll then
		return
	end
	local tier, R = Config.getRarity(cargo.Roll), Config.Rarity
	local modelled = cargo.Look ~= nil -- keeps its own colours: an outline instead of a recolour
	local function dress(instance: Instance, parent: Instance?)
		instance.Name = "RollDress"
		instance.Parent = parent or part
		return instance
	end
	local top = dress(Instance.new("Attachment"))
	top.Position = Vector3.new(0, part.Size.Y / 2 + R.SparkleLift, 0)
	local sparkle = dress(Instance.new("ParticleEmitter"), top)
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Color = ColorSequence.new(tier.Sparkle)
	sparkle.Rate = R.SparkleRate
	sparkle.Lifetime = NumberRange.new(0.8, 1.2)
	sparkle.Speed = NumberRange.new(1, 2)
	sparkle.SpreadAngle = Vector2.new(30, 30)
	sparkle.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, R.SparkleSize), NumberSequenceKeypoint.new(1, 0) })
	sparkle.LightEmission = 1
	sparkle.LightInfluence = 0
	if modelled and tier.Outline then
		LootLook.outline(part, tier.Outline)
	elseif tier.Color and not modelled then
		part.Color = tier.Color
		part.Material = Enum.Material.Foil
	end
	if tier.Glow then
		local light = dress(Instance.new("PointLight"))
		light.Color = tier.Color or tier.Sparkle
		light.Range = R.GlowRange
		light.Brightness = 2
	end
	if tier.Trail then
		local half = math.max(part.Size.X, part.Size.Z) / 2
		local left, right = dress(Instance.new("Attachment")), dress(Instance.new("Attachment"))
		left.Position = Vector3.new(-half, 0, 0)
		right.Position = Vector3.new(half, 0, 0)
		local trail = dress(Instance.new("Trail"))
		trail.Attachment0 = left
		trail.Attachment1 = right
		trail.Lifetime = R.TrailSeconds
		trail.LightEmission = 1
		trail.Transparency = NumberSequence.new(0.2, 1)
		trail.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 80)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 220, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(100, 140, 255)),
		})
	end
end

-- A guarded post's stock for this spawn: its usual item, or Config.Spawns.PostStock's at AltChance.
-- A snacker's snack: drawn from Config.Snacker.Snacks by its usual snack.
local function stockFor(entry): string
	local weights = entry.Holder and Config.Snacker.Snacks[entry.Id]
	if weights then
		local total = 0
		for _, weight in weights do
			total += weight
		end
		local draw = math.random() * total
		for id, weight in weights do
			draw -= weight
			if draw < 0 then
				return id
			end
		end
		return entry.Id
	end
	local alt = entry.Guard and Config.Spawns.PostStock[entry.Guard]
	return if alt and math.random() < Config.Spawns.AltChance then alt else entry.Id
end

-- A trophy's Crumbs per second on its nest, as NestService pays it, for the raider's label on the client.
local function setTrophyIncome(cargo)
	local trophy = cargo.Trophy
	cargo.Part:SetAttribute("Income", if trophy then cargo.Def.Income * rarityMultiplier(cargo) * Config.Raid.IncomeUnit * trophy.Nest.Multiplier else nil)
end

-- The rare look: its colour, a glow and a tall beam of light straight up.
local function dressRare(part: BasePart, rarity: string)
	local kind = Config.Rare.Kinds[rarity]
	if part:FindFirstChild("Look") then
		LootLook.outline(part, if rarity == "Rainbow" then "rainbow" else kind.Color, "RareOutline") -- keeps its colours
	else
		part.Color = kind.Color
		part.Material = Enum.Material.Neon
	end
	local light = Instance.new("PointLight")
	light.Color = kind.Color
	light.Range = 16
	light.Brightness = 2
	light.Parent = part
	local bottom = Instance.new("Attachment")
	bottom.Parent = part
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, Config.Rare.BeamHeight, 0)
	top.Parent = part
	local beam = Instance.new("Beam")
	beam.Attachment0 = bottom
	beam.Attachment1 = top
	beam.Width0 = 2
	beam.Width1 = 0.5
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.Transparency = NumberSequence.new(0.2, 0.9)
	beam.Color = if rarity == "Rainbow"
		then ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 80, 80)),
			ColorSequenceKeypoint.new(0.33, Color3.fromRGB(255, 230, 80)),
			ColorSequenceKeypoint.new(0.66, Color3.fromRGB(80, 220, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(100, 140, 255)),
		})
		else ColorSequence.new(kind.Color)
	beam.Parent = part
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getLift(player: Player): number
	return player:GetAttribute("Lift") or Config.Lift.Base
end

local function totalLift(cargo): number
	local sum = 0
	local shared = #cargo.Carriers > 1
	for _, player in cargo.Carriers do
		sum += getLift(player) + (if shared then Config.skill(player, "Hauler4") or 0 else 0) -- "Team lift"
	end
	return sum
end

-- No floating text on cargo (Config.Labels): the client's interact tag reads these attributes instead.
--   LiftNow    the carriers' total Lift, so a bird in reach sees how much Lift is still missing
--   QuirkText  the quirk state ("3/4 slices", "80%", "FIZZ!"), shown on the carrier's tag
local function updateLabel(cargo)
	local part = cargo.Part
	local lift = totalLift(cargo)
	if part:GetAttribute("LiftNow") ~= lift then
		part:SetAttribute("LiftNow", lift)
	end
	local quirk = CargoQuirks.state(cargo)
	if part:GetAttribute("QuirkText") ~= quirk then
		part:SetAttribute("QuirkText", quirk)
	end
end

local function attachRope(cargo, player: Player, root: BasePart)
	local grip = Instance.new("Attachment")
	grip.Name = "CarryGrip"
	grip.Position = Vector3.new(0, -root.Size.Y / 2, 0) -- the rope hangs from the bird's belly, at any size
	grip.Parent = root

	local beam = Instance.new("Beam")
	beam.Attachment0 = grip
	beam.Attachment1 = cargo.RopePoint
	beam.Width0 = 0.18
	beam.Width1 = 0.18
	beam.Segments = 1
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(70, 55, 40))
	beam.Parent = cargo.Part

	cargo.Ropes[player] = { grip, beam }
end

local function detachRope(cargo, player: Player)
	local rope = cargo.Ropes[player]
	if rope then
		for _, instance in rope do
			instance:Destroy()
		end
		cargo.Ropes[player] = nil
	end
end

-- Cargo with nobody holding it falls and waits to be picked up again.
local function settle(cargo)
	if cargo.Thief then
		return -- the seagull has it; it stays in its beak
	end
	if cargo.Lifted then
		cargo.Lifted = false
		cargo.Part.Anchored = false
		cargo.Part:SetNetworkOwner(nil) -- the server owns cargo, even while it falls
		cargo.Part.CanCollide = true
		cargo.Part.AssemblyLinearVelocity = Vector3.zero
	end
	if (cargo.Part.Position - cargo.Home.Position).Magnitude > 1 then
		cargo.DroppedAt = os.clock()
	end
end

local function removeCarrier(cargo, player: Player)
	local index = table.find(cargo.Carriers, player)
	if index then
		table.remove(cargo.Carriers, index)
	end
	detachRope(cargo, player)
	if carrying[player] == cargo then
		carrying[player] = nil
	end
	if player.Parent then
		player:SetAttribute("CarrySpeed", 1)
		player:SetAttribute("Carrying", nil)
	end
	if cargo.State == "Active" then
		if #cargo.Carriers == 0 then
			settle(cargo)
		end
		updateLabel(cargo)
	end
end

-- Takes a cargo out of the game for good (a trophy whose owner left).
local function removeCargo(cargo)
	for _, player in table.clone(cargo.Carriers) do
		removeCarrier(cargo, player)
	end
	cargo.Thief = nil -- so a seagull that still holds it cannot send it home again
	cargo.State = "Removed" -- dropped from the list on the next step
	byPart[cargo.Part] = nil
	cargo.Part:Destroy()
end

local spawnAt -- defined below; a food spot's respawn, and a snacker's new snack

local function resetHome(cargo)
	if cargo.Given then
		removeCargo(cargo) -- a first-timer's fry has no home to go back to (its "home" is in mid-air)
		return
	end
	local trophy = cargo.Trophy
	if trophy and trophy.Nest.Owner ~= trophy.Owner then
		removeCargo(cargo) -- its owner left; the nest is empty or someone else's now
		return
	end
	if cargo.Loose and cargo.Taken then
		removeCargo(cargo) -- abandoned loose loot is gone: LootSpawner already replaced it
		return
	end
	if cargo.Holder and not cargo.InHand then
		-- The snacker gets a new snack, rolled again (Config.Snacker.Snacks), with a fresh rarity roll.
		removeCargo(cargo)
		spawnAt(cargo.Source)
		return
	end
	for _, player in table.clone(cargo.Carriers) do
		removeCarrier(cargo, player)
	end
	cargo.Thief = nil
	cargo.LeftSpot = false -- back on its spot: the next take heats again
	if not trophy then
		CargoQuirks.reset(cargo) -- a trophy keeps its slices and quality wherever it goes
	end
	local part = cargo.Part
	part.Anchored = true
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
	if cargo.Holder then
		cargo.RegrowAt = nil
		part.CanCollide = false
		part.CFrame = cargo.Holder.CFrame * cargo.HoldOffset
	else
		part.CanCollide = true
		part.CFrame = cargo.Home
	end
	part.Transparency = if cargo.Look then 1 else 0 -- a modelled item shows its look, never the box
	LootLook.setVisible(cargo.Look, true)
	cargo.Prompt.Enabled = true
	cargo.Lifted = false
	cargo.DroppedAt = nil
	cargo.State = "Active"
	updateLabel(cargo)
	if trophy and Chick.isOn() then
		Chick.plate(cargo, nil, nil, false) -- back in its nest slot: on the plate again, full timer
	end
end

local createCargo -- defined below; banking makes a trophy copy with it

-- What banking this cargo pays one carrier: quirks (fallen slices, a squashed cake), the order/Golden Hour
-- `multiplier`, rarity and roll. `penaltyScale` is a "Big wings" carrier's quirk penalty.
local function bankValue(cargo, multiplier: number, penaltyScale: number?): number
	return math.floor(CargoQuirks.payout(cargo, penaltyScale) * multiplier * rarityMultiplier(cargo) * rollMultiplier(cargo) + 0.5) -- x1.5 can leave a half
end

-- Chick mode: what each carrier will be paid when the chick swallows this cargo, at today's multipliers.
-- Returns the payouts and the bank value (no "Big wings") that sets the eat time.
local function platePayouts(cargo, carriers: { Player }): ({ [Player]: number }, number)
	local multiplier = payoutMultiplier(cargo.Def.Id, carriers, cargo.Trophy and cargo.Trophy.Nest)
	local payouts = {}
	for _, player in carriers do
		payouts[player] = bankValue(cargo, multiplier, Config.skill(player, "Hauler5")) -- full value to every carrier
	end
	return payouts, bankValue(cargo, multiplier, nil)
end

-- A trophy carried into a nest moves there. Into someone else's nest, that is a successful raid.
local function moveTrophy(cargo, nest)
	local trophy = cargo.Trophy
	local oldNest = trophy.Nest
	local carriers = table.clone(cargo.Carriers)
	Nests.freeSlot(oldNest, trophy.Slot)
	local slot, home = Nests.claimSlot(nest, cargo.Part.Size)
	cargo.Trophy = { Nest = nest, Slot = slot, Owner = nest.Owner }
	cargo.Part:SetAttribute("TrophyOwner", nest.Owner.UserId)
	cargo.Home = home
	resetHome(cargo) -- drops the carriers and sets it down on its new nest
	if Chick.isOn() and oldNest ~= nest then
		-- Chick mode: resetHome put it back on a plate with its old payouts; a thief's bank gets the multipliers
		-- that apply now instead.
		local payouts, value = platePayouts(cargo, carriers)
		Chick.plate(cargo, payouts, value, false)
	end
	if oldNest ~= nest then
		Sfx.play("Bank", cargo.Part)
		for _, player in carriers do
			notify(player, string.format("Raided a %s!", string.lower(cargo.Def.Name)))
		end
		-- After the "Raided" toasts, so a revenge bonus toast is the one the raider sees last.
		Nests.onRaided(oldNest, carriers, cargo.Def.Value * rarityMultiplier(cargo), cargo.Def.Name)
	end
end

local retire -- defined below bank: banked or eaten food leaves the park and respawns

-- Fresh loot banked in a nest: pay every carrier, then leave a trophy on the nest.
local function bank(cargo, nest)
	cargo.State = "Banked"
	local def = cargo.Def
	local carriers = table.clone(cargo.Carriers)
	-- Quirks can lower the payout (fallen slices, a squashed cake); an order can multiply it.
	local multiplier = payoutMultiplier(def.Id, carriers, nest)
	local value = bankValue(cargo, multiplier, nil) -- for the celebration and the match report; a "Big wings" carrier may get more
	local bonus = if multiplier > 1 then string.format(" (x%d)", multiplier) else ""
	local chick = Chick.isOn()
	local payouts = {} -- chick mode: paid when the chick swallows it, not now
	for _, player in carriers do
		local stats = player:FindFirstChild("leaderstats")
		local crumbs = stats and stats:FindFirstChild("Crumbs")
		local mine = bankValue(cargo, multiplier, Config.skill(player, "Hauler5"))
		if chick then
			payouts[player] = mine -- full value to every carrier, like the Crumbs below
			notify(player, string.format("For your chick: +%d%s", mine, bonus))
		else
			if crumbs then
				-- Full payout to every carrier. Never split: one more bird must never cost anyone.
				crumbs.Value += mine
			end
			notify(player, string.format("+%d Crumbs%s", mine, bonus))
		end
		removeCarrier(cargo, player)
	end
	-- After the personal "Banked" toasts, so a server-wide message is not overwritten by them.
	onBanked(def, carriers, value, nest.Top, cargo.Rarity, cargo.Roll, if chick then payouts else nil) -- a roll bonus joins payouts

	-- The loot stays on display. The park's own copy respawns as before.
	local slot, home = Nests.claimSlot(nest, cargo.Part.Size)
	local copy = createCargo({
		Id = def.Id,
		Home = home,
		Trophy = { Nest = nest, Slot = slot, Owner = nest.Owner },
		Rarity = cargo.Rarity, -- a golden pizza stays golden on the nest
		Roll = cargo.Roll, -- the look only: trophy income ignores the roll
	}, lootFolder)
	copy.Quirk = table.clone(cargo.Quirk) -- the trophy keeps its slices and quality
	CargoQuirks.refreshLook(copy) -- and shows them (hidden slices, a leaning cake)
	updateLabel(copy)
	if chick then
		Chick.plate(copy, payouts, value, true)
	end

	retire(cargo)
end

-- Banked or eaten (snack powers): the food leaves the park and comes back the usual way.
function retire(cargo)
	cargo.State = "Banked"
	if cargo.OneOff or cargo.Loose then
		removeCargo(cargo) -- a rare spawn does not come back; loose loot was replaced when it was taken
		return
	end

	setRoll(cargo, nil) -- the hidden original must not sparkle or glow while it waits (its respawn rolls again)
	local part = cargo.Part
	part.Anchored = true
	part.CanCollide = false
	part.Transparency = 1
	LootLook.setVisible(cargo.Look, false)
	cargo.Prompt.Enabled = false
	cargo.Lifted = false

	-- A snatched snack comes back on the snacker's schedule, other loot on the respawn timer.
	local delay = if cargo.RegrowAt then math.max(0, cargo.RegrowAt - os.clock()) else Config.Cargo.RespawnSeconds
	task.delay(delay, function()
		if cargo.Holder then
			resetHome(cargo)
		elseif cargo.State == "Banked" then
			-- A food spot respawns as a new item: a fresh rarity roll and, at a guarded post, maybe other stock.
			removeCargo(cargo)
			spawnAt(cargo.Source)
		end
	end)
end

local function tryGrab(cargo, player: Player)
	if cargo.State ~= "Active" then
		return
	end
	-- Triggering the prompt on cargo you already hold lets go of it.
	if carrying[player] == cargo then
		removeCarrier(cargo, player)
		return
	end
	if carrying[player] then
		notify(player, "Drop your food first")
		return
	end
	local root = getRoot(player)
	if not root or not AntiCheat.verify(player) then -- a grab right after a teleport is refused
		return
	end
	if (player:GetAttribute("DizzyUntil") or 0) > Workspace:GetServerTimeNow() then
		return
	end
	local reach = Config.Cargo.GrabDistance + cargo.Reach + Config.AntiCheat.ReachSlack
	if (root.Position - cargo.Part.Position).Magnitude > reach then
		return
	end
	-- Someone else's trophy, carried or not: raid fairness decides first (the repeat-raid lock).
	local trophy = cargo.Trophy
	if trophy and player ~= trophy.Owner then
		local ok, reason = canTakeTrophy(player, trophy.Owner)
		if not ok then
			notify(player, reason)
			return
		end
	end
	-- A trophy nobody is carrying: a lock or shield keeps the ones resting on the nest (NestService.canRaid).
	if trophy and #cargo.Carriers == 0 and not cargo.Thief then
		local resting = not cargo.DroppedAt
		local ok, left, reason = Nests.canRaid(player, trophy.Nest, resting)
		if not ok then
			notify(player, string.format("Nest %s: %ds", reason, math.ceil(left)))
			return
		end
		-- The owner's raid banner and the thief's toast wait for the real lift (stepCargo), so grab spam sends nothing.
		if resting then
			cargo.AwayFromNest = false -- lifted off its nest; it only counts as returned once it has left
		end
	end

	table.insert(cargo.Carriers, player)
	carrying[player] = cargo
	cargo.DroppedAt = nil
	attachRope(cargo, player, root)
	player:SetAttribute("Carrying", cargo.Def.Name)
	updateLabel(cargo)
	Sfx.play("Grab", cargo.Part)
	onGrabbed(player, not trophy and not cargo.Given) -- analytics: first grab of food from the park

	-- Heat: taking a snack from a hand. Guarded food heats its carriers when it leaves its spot (stepCargo).
	if cargo.InHand then
		HeatService.add(player, Config.Heat.Gain.Snacker)
	end

	local lift = totalLift(cargo)
	local wasHeld = cargo.InHand or cargo.Thief ~= nil
	if cargo.Thief then
		-- Grabbed back out of the seagull's beak.
		cargo.Thief = nil
		onRecovered(cargo)
	elseif cargo.InHand then
		-- Snatched out of a snacker's hand.
		cargo.InHand = false
		cargo.RegrowAt = os.clock() + Config.Snacker.RegrowSeconds
		if cargo.ShockedBy ~= player then
			onRobbed(cargo.Guard, player) -- an instant grab: no hold went first
		end
		cargo.ShockedBy = nil
	end
	if wasHeld and lift < cargo.Def.Weight then
		-- Too heavy to fly off with: it is knocked loose and falls.
		cargo.Part.Anchored = false
		cargo.Part:SetNetworkOwner(nil)
		cargo.Part.CanCollide = true
	end
	if lift < cargo.Def.Weight then
		notify(
			player,
			-- A hint (white); the HUD shows it the first Config.Hud.HeavyHintTimes times, then the tag says it.
			string.format("Too heavy: need %d Lift", cargo.Def.Weight - lift)
		)
	end
end

-- A bird holding a grab already counts as a thief to the guard: he is startled when the hold starts.
local function holdBegan(cargo, player: Player)
	if cargo.State ~= "Active" or carrying[player] or table.find(cargo.Holders, player) then
		return
	end
	table.insert(cargo.Holders, player)
	if cargo.InHand and cargo.Guard then
		cargo.ShockedBy = player -- a snacker reacts now, not again when the snack is taken
		onRobbed(cargo.Guard, player)
	end
end

local function holdEnded(cargo, player: Player)
	local index = table.find(cargo.Holders, player)
	if index then
		table.remove(cargo.Holders, index)
	end
end

-- entry: { Id, Guard, Surface } for loot that sits somewhere,
-- { Id, Guard, Holder, HoldOffset } for loot carried around in a human's hand,
-- or { Id, Home, Trophy } for a trophy on a player's nest.
-- Any of them may add Rarity ("Golden"/"Rainbow"); a rare spawn also sets OneOff.
-- A trophy may add Roll (its look); everything else rolls one (Config.Rarity) here.
-- Source: the map entry a food spot respawns from (spawnAt). Loose: LootSpawner's point for random loot.
function createCargo(entry, folder: Instance)
	local def = Config.getLoot(entry.Id)
	local home = if entry.Home
		then entry.Home
		elseif entry.Holder then entry.Holder.CFrame * entry.HoldOffset
		else CFrame.new(entry.Surface + Vector3.new(0, def.Size.Y / 2, 0))
	local reach = math.max(def.Size.X, def.Size.Y, def.Size.Z) / 2

	local part = Instance.new("Part")
	part.Name = def.Id
	if def.Shape then
		part.Shape = Enum.PartType[def.Shape]
	end
	part.Size = def.Size
	part.Color = def.Color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CFrame = home -- before the look, which is placed and welded where the part is
	local look = LootLook.build(part, def)
	if entry.Rarity then
		dressRare(part, entry.Rarity)
		part:SetAttribute("Rare", entry.Rarity) -- bots race for it (BotService.wantsBoost), as they see a player's view
		if entry.OneOff then
			CollectionService:AddTag(part, "FlockHeistRare") -- the compass shows loose rare spawns
		end
	end
	part.CanCollide = entry.Holder == nil -- birds must not bump into food held overhead
	part.CFrame = home
	part:SetAttribute("Weight", def.Weight)
	if entry.Trophy then
		part:SetAttribute("TrophyOwner", entry.Trophy.Owner.UserId) -- lets the client label raid prompts
		CollectionService:AddTag(part, "FlockHeistTrophy") -- the compass finds your stolen trophy
	end

	local ropePoint = Instance.new("Attachment")
	ropePoint.Name = "RopePoint"
	ropePoint.Position = Vector3.new(0, def.Size.Y / 2, 0)
	ropePoint.Parent = part

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Grab / let go"
	prompt.ObjectText = def.Name
	-- A trophy has a fixed hold; food's hold grows with Weight. Each client adjusts its own (FlightClient).
	prompt.HoldDuration = Config.grabSeconds(def.Weight, entry.Trophy ~= nil)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = Config.Cargo.GrabDistance + reach
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	part.Parent = folder

	local cargo = {
		Def = def,
		Part = part,
		Look = look, -- LootLook's modelled look, or nil for grey-box loot
		Home = home,
		Guard = entry.Guard,
		Holder = entry.Holder,
		HoldOffset = entry.HoldOffset,
		InHand = entry.Holder ~= nil,
		RegrowAt = nil,
		Thief = nil, -- the seagull part, while the seagull has it
		ThiefOffset = nil,
		Trophy = entry.Trophy, -- { Nest, Slot, Owner } while it is a trophy
		Rarity = entry.Rarity, -- "Golden" or "Rainbow" for announced rare spawns
		OneOff = entry.OneOff, -- a rare spawn: removed once banked instead of respawning
		Roll = nil, -- Config.Rarity tier ("Shiny", "Golden", "Rainbow"); nil = Common. Set by setRoll below
		Source = entry.Source, -- the map entry this food spot respawns from
		Loose = entry.Loose, -- LootSpawner's point: removed once banked or abandoned, never respawned
		Taken = false, -- loose loot: lifted off its point (LootSpawner has replaced it)
		LeftSpot = false, -- guarded food: lifted off its spot since it was last there (its heat is paid)
		Reach = reach,
		RopePoint = ropePoint,
		Prompt = prompt,
		Carriers = {},
		Holders = {}, -- birds holding the grab key on it right now (food with a hold time)
		ShockedBy = nil, -- the bird whose hold already shocked the snacker
		Ropes = {},
		Lifted = false,
		DroppedAt = nil,
		State = "Active",
	}

	prompt.Triggered:Connect(function(player)
		tryGrab(cargo, player)
	end)
	prompt.PromptButtonHoldBegan:Connect(function(player)
		holdBegan(cargo, player)
	end)
	prompt.PromptButtonHoldEnded:Connect(function(player)
		holdEnded(cargo, player)
	end)
	byPart[part] = cargo

	setRoll(cargo, if entry.Trophy then entry.Roll elseif entry.Rarity then nil else rollRarity())
	CargoQuirks.reset(cargo)
	updateLabel(cargo)
	setTrophyIncome(cargo)
	table.insert(cargos, cargo)
	return cargo
end

-- A map food spot's loot: its stock rolled (stockFor), remembering the entry it respawns from.
function spawnAt(entry)
	local stocked = table.clone(entry)
	stocked.Id = stockFor(entry)
	stocked.Source = entry
	return createCargo(stocked, lootFolder)
end

-- A bird standing on the ground or a roof: not flying (the client holds Physics while it flies) and
-- something solid right under its feet.
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.RespectCanCollide = true

local AIRBORNE = {
	[Enum.HumanoidStateType.Physics] = true,
	[Enum.HumanoidStateType.Freefall] = true,
	[Enum.HumanoidStateType.Jumping] = true,
	[Enum.HumanoidStateType.FallingDown] = true,
}

local function isGrounded(root: BasePart): boolean
	local humanoid = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
	if not humanoid or AIRBORNE[humanoid:GetState()] then
		return false
	end
	groundParams.FilterDescendantsInstances = { root.Parent }
	local reach = root.Size.Y / 2 + humanoid.HipHeight + 1
	return Workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), groundParams) ~= nil
end

-- The nest one of the carriers is standing on (their own, within Raid.NestRadius), or nil.
local function landedNest(cargo)
	for _, player in cargo.Carriers do
		local root = getRoot(player)
		local nest = root and Nests.findBankNest(root.Position, { player })
		if nest and isGrounded(root) and AntiCheat.verify(player) then -- no bank straight after a teleport
			return nest
		end
	end
	return nil
end

local function stepCargo(cargo, dt: number, now: number)
	local part = cargo.Part
	local tuning = Config.Cargo

	-- Let go of anyone who left, died or strayed too far.
	local leash = (if cargo.Lifted then tuning.DropLeash else tuning.HoldLeash) + cargo.Reach
	for index = #cargo.Carriers, 1, -1 do
		local player = cargo.Carriers[index]
		local root = getRoot(player)
		if not player.Parent or not root then
			removeCarrier(cargo, player)
		elseif (root.Position - part.Position).Magnitude > leash then
			removeCarrier(cargo, player)
			notify(player, "Lost your grip!")
		end
	end

	local count = #cargo.Carriers
	if count == 0 then
		if cargo.Thief then
			part.CFrame = cargo.Thief.CFrame * cargo.ThiefOffset -- dangling from the seagull
			updateLabel(cargo)
			return
		end
		if cargo.InHand then
			part.CFrame = cargo.Holder.CFrame * cargo.HoldOffset -- follow the snacker around
			return
		end
		if cargo.RegrowAt and now >= cargo.RegrowAt then
			resetHome(cargo) -- nobody is carrying the stolen snack any more: the snacker gets a new one
			return
		end
		if cargo.DroppedAt and now - cargo.DroppedAt > tuning.AbandonSeconds and not cargo.Given then -- a first-timer's fry stays where it fell
			resetHome(cargo)
		elseif part.Position.Y < groundY - 60 then
			resetHome(cargo)
		end
		return
	end

	local lift = totalLift(cargo)
	local weight = cargo.Def.Weight

	if lift < weight then
		-- Held but too heavy. If it was in the air (someone let go), it falls.
		if cargo.Lifted then
			cargo.Lifted = false
			part.Anchored = false
			part:SetNetworkOwner(nil)
			part.CanCollide = true
		end
		for _, player in cargo.Carriers do
			player:SetAttribute("CarrySpeed", 1)
		end
		updateLabel(cargo)
		return
	end

	if not cargo.Lifted then
		cargo.Lifted = true
		part.Anchored = true
		part.CanCollide = false
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
		if cargo.Loose and not cargo.Taken then
			cargo.Taken = true
			onLooseTaken(cargo.Loose)
		end
		-- Heat: guarded food (not a snack) heats every bird holding it once, as it leaves its spot; failed grabs add none.
		if cargo.Guard and not cargo.Holder and not cargo.LeftSpot then
			cargo.LeftSpot = true
			for _, player in cargo.Carriers do
				HeatService.add(player, Config.Heat.Gain.Guarded)
			end
		end
		-- A trophy really leaving its nest slot: one raid alert to the owner (naming the first thief) and each thief's toast.
		local trophy = cargo.Trophy
		if trophy and (part.Position - cargo.Home.Position).Magnitude <= Config.Cargo.AtHomeStuds then
			Chick.unplate(cargo) -- chick mode: off the plate, full size, timer reset
			local alerted = false
			for _, player in cargo.Carriers do
				if player ~= trophy.Owner then
					if not alerted then
						alerted = true
						Nests.onRaidStarted(trophy.Nest, player, part, cargo.Def.Name)
					end
					-- Spec 4.4 and 4.7: the thief's toast (FlightClient points home while you carry).
					notify(player, if Nests.hasRevenge(player, trophy.Owner) then "Revenge! Fly it home" else "Got it! Fly it home")
				end
			end
		end
	end

	local sum = Vector3.zero
	local velocity = Vector3.zero
	for _, player in cargo.Carriers do
		local root = getRoot(player)
		if root then
			sum += root.Position
			velocity += root.AssemblyLinearVelocity
		end
	end
	local centroid = sum / count
	CargoQuirks.step(cargo, velocity / count, dt, now)

	local halfHeight = part.Size.Y / 2
	local target = centroid - Vector3.new(0, tuning.HangOffset + halfHeight, 0)
	-- Never sink below the lawn.
	target = Vector3.new(target.X, math.max(target.Y, groundY + halfHeight), target.Z)

	local alpha = 1 - math.exp(-tuning.FollowRate * dt)
	local position = part.Position:Lerp(target, alpha)
	part.CFrame = CFrame.new(position) * cargo.Home.Rotation * CargoQuirks.rotation(cargo)

	-- Surplus Lift buys speed: barely enough Lift is a slow, vulnerable crawl.
	local surplus = (lift - weight) / weight
	local speed = math.clamp(
		tuning.MinCarrySpeed + (1 - tuning.MinCarrySpeed) * (surplus / tuning.FullSpeedSurplus),
		tuning.MinCarrySpeed,
		1
	)
	for _, player in cargo.Carriers do
		-- Hauler "Strong back": a slowed carrier is a little faster, never past full speed.
		local boost = if speed < 1 then 1 + (Config.skill(player, "Hauler1") or 0) / 100 else 1
		player:SetAttribute("CarrySpeed", math.min(1, speed * boost))
	end
	updateLabel(cargo)

	-- A trophy carried away from its own nest can be brought back later (see below).
	local trophy = cargo.Trophy
	if trophy and (position - trophy.Nest.Top).Magnitude > Config.Raid.NestRadius then
		cargo.AwayFromNest = true
	end

	-- Banks only when a carrier has stood on their own nest for Config.Bank.LandSeconds: landing is the commitment.
	local nest = landedNest(cargo)
	if not nest then
		cargo.LandedAt = nil
		return
	end
	cargo.LandedAt = cargo.LandedAt or now
	if now - cargo.LandedAt >= Config.Bank.LandSeconds then
		cargo.LandedAt = nil
		if not trophy then
			bank(cargo, nest)
		elseif trophy.Nest ~= nest then
			moveTrophy(cargo, nest) -- into someone else's nest: a raid
		elseif cargo.AwayFromNest then
			-- The owner (or a flock with them) flew it back home: it goes back in a free slot.
			-- No payout, no shield, no revenge: moveTrophy skips all that for the same nest.
			moveTrophy(cargo, nest)
		end
	end
end

-- Public API ---------------------------------------------------------------

-- Makes `player` let go of whatever they hold. Returns true if they let go of something.
-- `gripApplies` is set only for a human's swat: then the player's Grip may hold on.
-- A nest owner's swat on a raider always knocks the loot loose.
function CargoService.forceDrop(player: Player, dizzySeconds: number?, gripApplies: boolean?): boolean
	local cargo = carrying[player]
	if cargo and gripApplies and gripHolds(player) then
		cargo = nil
	end
	if cargo then
		removeCarrier(cargo, player)
	end
	if dizzySeconds and dizzySeconds > 0 then
		player:SetAttribute("DizzyUntil", Workspace:GetServerTimeNow() + dizzySeconds)
	end
	return cargo ~= nil
end

-- `player` was hit (human swat, peck, wall crash, hawk) while carrying: the cargo's quirk takes the knock
-- (a pizza loses slices). Call before forceDrop, which lets go of the cargo.
function CargoService.hit(player: Player)
	local cargo = carrying[player]
	if cargo then
		CargoQuirks.hit(cargo, os.clock())
	end
end

-- A peck knocked `victim`'s loot loose (Grip never applies) and left them dizzy. The pecker grabs it
-- at once if their claws are free; the normal grab rules still apply (raid lock, lock, shields).
-- Returns the loot's name (nil if the victim carried nothing) and whether the pecker now holds it.
function CargoService.snatch(victim: Player, pecker: Player, dizzySeconds: number): (string?, boolean)
	local cargo = carrying[victim]
	if not cargo then
		return nil, false
	end
	CargoService.hit(victim)
	CargoService.forceDrop(victim, dizzySeconds)
	if not carrying[pecker] then
		tryGrab(cargo, pecker)
	end
	return cargo.Def.Name, carrying[pecker] == cargo
end

-- Bots (BotService) use the same paths as a player's grab prompt: start or stop holding the grab on this
-- loot part, and the grab itself. BotService waits the hold time (Config.grabSeconds) and stays within the
-- prompt's reach (Config.Cargo.GrabDistance + the loot's size), as the prompt makes a player do.
function CargoService.holdBegin(player: Player, part: BasePart)
	local cargo = byPart[part]
	if cargo then
		holdBegan(cargo, player)
	end
end

function CargoService.holdEnd(player: Player, part: BasePart)
	local cargo = byPart[part]
	if cargo then
		holdEnded(cargo, player)
	end
end

function CargoService.grab(player: Player, part: BasePart)
	local cargo = byPart[part]
	if cargo then
		holdEnded(cargo, player)
		tryGrab(cargo, player)
	end
end

function CargoService.isCarrying(player: Player): boolean
	return carrying[player] ~= nil
end

-- Everyone currently holding loot guarded by the human with this id, or holding the grab key on it.
function CargoService.getGuardedCarriers(guardId: string): { Player }
	local result = {}
	for _, cargo in cargos do
		if cargo.Guard == guardId and cargo.State == "Active" then
			for _, player in cargo.Carriers do
				table.insert(result, player)
			end
			for _, player in cargo.Holders do
				if not table.find(result, player) then
					table.insert(result, player)
				end
			end
		end
	end
	return result
end

-- Every player whose carried cargo is in the air: what the seagull hunts.
function CargoService.getAirborneCarriers(): { Player }
	local result = {}
	for player, cargo in carrying do
		if cargo.Lifted and cargo.State == "Active" then
			table.insert(result, player)
		end
	end
	return result
end

-- The seagull snatches whatever `player` carries. Every carrier loses it. Returns the cargo or nil.
function CargoService.steal(player: Player, thief: BasePart, offset: CFrame)
	local cargo = carrying[player]
	if not cargo or not cargo.Lifted then
		return nil
	end
	cargo.Thief = thief
	cargo.ThiefOffset = offset
	for _, carrier in table.clone(cargo.Carriers) do
		removeCarrier(cargo, carrier)
	end
	cargo.Lifted = false
	cargo.DroppedAt = nil
	cargo.Part.Anchored = true
	cargo.Part.CanCollide = false
	updateLabel(cargo)
	return cargo
end

-- The seagull got away: the loot goes back where it came from.
function CargoService.release(cargo)
	if cargo.Thief then
		resetHome(cargo)
	end
end

-- Cravings: the loot ids lying free in the park now (not on a nest, carried, held by a human or in the seagull's beak).
function CargoService.looseFood(): { [string]: boolean }
	local ids = {}
	for _, cargo in cargos do
		if cargo.State == "Active" and not cargo.Trophy and not cargo.Holder and not cargo.Thief and #cargo.Carriers == 0 then
			ids[cargo.Def.Id] = true
		end
	end
	return ids
end

local function restingOn(cargo, nest): boolean
	return cargo.State == "Active"
		and cargo.Trophy ~= nil
		and cargo.Trophy.Nest == nest
		and #cargo.Carriers == 0
		and not cargo.DroppedAt
		and not cargo.Thief
end

-- How many trophies sit on a nest right now (the plate count in chick mode; the match log in both modes).
function CargoService.restingCount(nest): number
	local count = 0
	for _, cargo in cargos do
		if restingOn(cargo, nest) then
			count += 1
		end
	end
	return count
end

-- Chick mode: is this trophy on its plate? Resting on its slot, or gripped there by a bird too weak to lift it
-- (it has not left the plate). Not lifted, dropped elsewhere or in the seagull's beak.
function CargoService.onPlate(cargo): boolean
	return cargo.State == "Active" and cargo.Trophy ~= nil and not cargo.Lifted and not cargo.DroppedAt and not cargo.Thief
end

-- Chick mode: the chick swallowed this trophy. It leaves its slot and the game.
function CargoService.swallow(cargo)
	if cargo.State == "Removed" then
		return
	end
	if cargo.Trophy then
		Nests.freeSlot(cargo.Trophy.Nest, cargo.Trophy.Slot)
	end
	removeCargo(cargo)
end

-- Total Income of the trophies sitting on a nest (rarity included): what its income is paid on.
function CargoService.trophyIncome(nest): number
	local income = 0
	for _, cargo in cargos do
		if restingOn(cargo, nest) then
			income += cargo.Def.Income * rarityMultiplier(cargo)
		end
	end
	return income
end

-- A one-off rare copy of a food spot's loot, placed beside the normal one. Returns where it is.
function CargoService.spawnRare(entry, rarity: string): Vector3
	local cargo = createCargo({
		Id = entry.Id,
		Surface = entry.Surface + Config.Rare.SpawnOffset,
		Guard = entry.Guard,
		Rarity = rarity,
		OneOff = true,
	}, lootFolder)
	return cargo.Part.Position
end

-- One-off loot lying loose on a surface (the Bread Lady's bread). Gone once banked or when the match ends.
function CargoService.spawnOneOff(lootId: string, surface: Vector3, rarity: string?)
	createCargo({ Id = lootId, Surface = surface, Rarity = rarity, OneOff = true }, lootFolder)
end

-- LootSpawner's random loot at one of its points ({ Surface, ... }). OnLooseTaken(point) fires when it is lifted.
function CargoService.spawnLoose(lootId: string, point)
	createCargo({ Id = lootId, Surface = point.Surface, Loose = point }, lootFolder)
end

-- The nest's owner left: the trophies sitting on it go with them.
-- Trophies already in the air keep going; if they are dropped they disappear (see resetHome).
function CargoService.removeTrophies(nest)
	for _, cargo in cargos do
		if restingOn(cargo, nest) then
			removeCargo(cargo)
		end
	end
end

-- A player moved their nest: every trophy that belongs to the old one now belongs to the new one.
-- Resting trophies jump over at once; ones in the air or on the ground return to the new nest later.
function CargoService.moveNestTrophies(fromNest, toNest)
	for _, cargo in cargos do
		local trophy = cargo.Trophy
		if cargo.State == "Active" and trophy and trophy.Nest == fromNest then
			local resting = restingOn(cargo, fromNest)
			local slot, home = Nests.claimSlot(toNest, cargo.Part.Size)
			cargo.Trophy = { Nest = toNest, Slot = slot, Owner = trophy.Owner }
			cargo.Home = home
			setTrophyIncome(cargo) -- the new spot has its own multiplier
			if resting then
				cargo.Part.CFrame = home
			end
		end
	end
end

-- A trophy that appears on a nest without being carried there (TestStartTrophies).
function CargoService.addTrophy(nest, lootId: string, rarity: string?)
	local def = Config.getLoot(lootId)
	local slot, home = Nests.claimSlot(nest, def.Size)
	createCargo({
		Id = lootId,
		Home = home,
		Trophy = { Nest = nest, Slot = slot, Owner = nest.Owner },
		Rarity = rarity,
	}, lootFolder)
end

-- The trophies a player owns right now, for saving: { { Id, Rarity } }.
-- One being carried by anyone else is not counted: a raider in the air has it.
function CargoService.ownedTrophies(player: Player): { any }
	local list = {}
	for _, cargo in cargos do
		local trophy = cargo.Trophy
		if cargo.State == "Active" and trophy and trophy.Owner == player then
			local takenByOther = false
			for _, carrier in cargo.Carriers do
				if carrier ~= player then
					takenByOther = true
				end
			end
			if not takenByOther and not cargo.Thief then
				table.insert(list, { Id = cargo.Def.Id, Rarity = cargo.Rarity })
			end
		end
	end
	return list
end

-- A new match: every trophy, leftover rare spawn and loose item goes (LootSpawner refills), and all other loot goes back home.
-- Banked park loot is already on its respawn timer and is left alone.
function CargoService.resetForMatch()
	for _, cargo in table.clone(cargos) do
		if cargo.State ~= "Removed" and (cargo.Trophy or cargo.OneOff or cargo.Loose) then
			removeCargo(cargo)
		elseif cargo.State == "Active" then
			resetHome(cargo)
		end
	end
end

-- The match ended: every rare spawn not yet banked goes, carried or not.
function CargoService.removeRares()
	for _, cargo in table.clone(cargos) do
		if cargo.OneOff and cargo.State ~= "Removed" then
			removeCargo(cargo)
		end
	end
end

-- Loot that a human carries around (a snacker's lunch). Called by HumanService.
-- A first-timer's mid-heist start (FirstMinute): `lootId` made at their bird and put in their beak. One-off (gone once
-- banked or at the match end), outside LootSpawner's counts, and no heat: LeftSpot is already paid. `guardId`: the
-- snacker it was "stolen" from, who chases as for any guarded food. Dropped, it stays where it falls (Given).
function CargoService.giveCarried(player: Player, lootId: string, guardId: string?): boolean
	local root = getRoot(player)
	if not root or carrying[player] then
		return false
	end
	local def = Config.getLoot(lootId)
	local cargo = createCargo({ Id = lootId, Surface = root.Position - Vector3.new(0, def.Size.Y / 2, 0), Guard = guardId, OneOff = true }, lootFolder)
	cargo.Given = true
	cargo.LeftSpot = true
	tryGrab(cargo, player)
	return carrying[player] == cargo
end

-- Snack powers: `player` eats the power food (Config.Powers.ByFood) they carry alone, unless dizzy or caged. It pays
-- nothing, adds no heat and comes back like banked food. Returns its id and rarity, or nil if it cannot be eaten.
function CargoService.eat(player: Player): (string?, string?)
	local cargo = carrying[player]
	-- Never a trophy: eating a raided one would skip the owner's alert and recovery, and it never respawns.
	if not cargo or cargo.Trophy or #cargo.Carriers ~= 1 or not Config.Powers.ByFood[cargo.Def.Id] then
		return nil, nil
	end
	if (player:GetAttribute("DizzyUntil") or 0) > Workspace:GetServerTimeNow() or player:GetAttribute("Caged") then
		return nil, nil
	end
	removeCarrier(cargo, player)
	retire(cargo)
	return cargo.Def.Id, cargo.Rarity or cargo.Roll
end

function CargoService.addHeldCargo(entry)
	spawnAt(entry)
end

function CargoService.init(options)
	local layout = options.Layout
	Nests = options.Nests
	Chick = options.Chick
	groundY = layout.GroundY
	lootFolder = layout.LootFolder
	notify = options.Notify or notify
	onRobbed = options.OnRobbed or onRobbed
	onBanked = options.OnBanked or onBanked
	onRecovered = options.OnRecovered or onRecovered
	payoutMultiplier = options.PayoutMultiplier or payoutMultiplier
	gripHolds = options.GripHolds or gripHolds
	canTakeTrophy = options.CanTakeTrophy or canTakeTrophy
	onLooseTaken = options.OnLooseTaken or onLooseTaken
	onGrabbed = options.OnGrabbed or onGrabbed
	CargoQuirks.init({ Jolt = options.Jolt })

	for _, entry in layout.LootSpawns do
		spawnAt(entry)
	end

	Birds.onRemoving(function(player)
		CargoService.forceDrop(player)
		carrying[player] = nil
		for _, cargo in cargos do -- left mid-hold: a guard must not chase a bird that is gone
			holdEnded(cargo, player)
		end
	end)

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for index = #cargos, 1, -1 do
			local cargo = cargos[index]
			if cargo.State == "Active" then
				Guard.run("Cargo step", stepCargo, cargo, dt, now)
			end
			if cargo.State == "Removed" then
				table.remove(cargos, index)
			end
		end
	end)
end

return CargoService
