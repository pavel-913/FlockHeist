--!nonstrict
-- Flock Heist prototype: server entry point.
-- Builds the grey-box park, then wires players, loot, humans and the nest together.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local Greybox = require(script.Parent:WaitForChild("Greybox"))
local CargoService = require(script.Parent:WaitForChild("CargoService"))
local HumanService = require(script.Parent:WaitForChild("HumanService"))
local Celebration = require(script.Parent:WaitForChild("Celebration"))
local SeagullService = require(script.Parent:WaitForChild("SeagullService"))
local OrderService = require(script.Parent:WaitForChild("OrderService"))
local NestService = require(script.Parent:WaitForChild("NestService"))
local RareService = require(script.Parent:WaitForChild("RareService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local StatService = require(script.Parent:WaitForChild("StatService"))
local RaidFairness = require(script.Parent:WaitForChild("RaidFairness"))
local MatchService = require(script.Parent:WaitForChild("MatchService"))
local CombatService = require(script.Parent:WaitForChild("CombatService"))
local MatchTimeline = require(script.Parent:WaitForChild("MatchTimeline"))
local WorldEvents = require(script.Parent:WaitForChild("WorldEvents"))
local PestControl = require(script.Parent:WaitForChild("PestControl"))
local WildPigeons = require(script.Parent:WaitForChild("WildPigeons"))
local LeafService = require(script.Parent:WaitForChild("LeafService"))
local AdminService = require(script.Parent:WaitForChild("AdminService"))
local BirdService = require(script.Parent:WaitForChild("BirdService"))
local LootSpawner = require(script.Parent:WaitForChild("LootSpawner"))
local ProgressService = require(script.Parent:WaitForChild("ProgressService"))
local ShopService = require(script.Parent:WaitForChild("ShopService"))
local HeatService = require(script.Parent:WaitForChild("HeatService"))
local Birds = require(script.Parent:WaitForChild("Birds"))
local BotService = require(script.Parent:WaitForChild("BotService"))
local ChickService = require(script.Parent:WaitForChild("ChickService"))
local CravingService = require(script.Parent:WaitForChild("CravingService"))
local FeedService = require(script.Parent:WaitForChild("FeedService"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local FirstMinute = require(script.Parent:WaitForChild("FirstMinute"))
local PowerService = require(script.Parent:WaitForChild("PowerService"))
local DecreeService = require(script.Parent:WaitForChild("DecreeService"))
local HatService = require(script.Parent:WaitForChild("HatService"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))
local Guard = require(script.Parent:WaitForChild("Guard"))

BirdService.init() -- first: players spawn as pigeons

-- Remotes ------------------------------------------------------------------

local oldRemotes = sharedFolder:FindFirstChild("Remotes")
if oldRemotes then
	oldRemotes:Destroy()
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"

local notifyRemote = Instance.new("RemoteEvent")
notifyRemote.Name = "Notify" -- server -> client: a toast (text, kind "Danger"|"Reward"|"Hint" or nil to guess, icon name)
notifyRemote.Parent = remotes

local dropRemote = Instance.new("RemoteEvent")
dropRemote.Name = "Drop" -- client -> server: let go of my cargo
dropRemote.Parent = remotes

local squawkRemote = Instance.new("RemoteEvent")
squawkRemote.Name = "Squawk" -- client -> server: distract nearby humans
squawkRemote.Parent = remotes

local swattedRemote = Instance.new("RemoteEvent")
swattedRemote.Name = "Swatted" -- server -> client: you were hit from this position (knockback, times an optional scale)
swattedRemote.Parent = remotes

local joltRemote = Instance.new("RemoteEvent")
joltRemote.Name = "Jolt" -- server -> client: a sideways push from fizzing soda
joltRemote.Parent = remotes

local peckRemote = Instance.new("RemoteEvent")
peckRemote.Name = "Peck" -- client -> server: peck (R or the Peck button); the server times and judges it
peckRemote.Parent = remotes

local raidAlertRemote = Instance.new("RemoteEvent")
-- server -> owner, once per theft: (nestPosition, thief?, part?, seconds?, itemName?). A lifted trophy sends all five
-- (tap the banner to track `part` for `seconds`); the Guardian "Alarm" sends only the position.
raidAlertRemote.Name = "RaidAlert"
raidAlertRemote.Parent = remotes

local lockNestRemote = Instance.new("RemoteEvent")
lockNestRemote.Name = "LockNest" -- client -> server: lock my nest (Lock button or L)
lockNestRemote.Parent = remotes

local revengeMarkRemote = Instance.new("RemoteEvent")
revengeMarkRemote.Name = "RevengeMark" -- server -> victim only: mark this raider for this many seconds
revengeMarkRemote.Parent = remotes

local buyStatRemote = Instance.new("RemoteEvent")
buyStatRemote.Name = "BuyStat" -- client -> server: buy one level of this stat (Upgrades panel)
buyStatRemote.Parent = remotes

local matchResultsRemote = Instance.new("RemoteEvent")
matchResultsRemote.Name = "MatchResults" -- server -> every client: the ranking at the end of a match (podium, results)
matchResultsRemote.Parent = remotes

local feedRemote = Instance.new("RemoteEvent")
feedRemote.Name = "Feed" -- server -> every client: one line for the event feed under the leaderboard
feedRemote.Parent = remotes

local upgradesPanelRemote = Instance.new("RemoteEvent")
upgradesPanelRemote.Name = "UpgradesPanel" -- client -> server: my Upgrades panel opened (true) or closed (false); match report only
upgradesPanelRemote.Parent = remotes

local countdownRemote = Instance.new("RemoteEvent")
countdownRemote.Name = "Countdown" -- server -> every client: the final countdown runs until this server time
countdownRemote.Parent = remotes

remotes.Parent = sharedFolder
Analytics.init() -- its remote joins the others
AntiCheat.init({ Event = Analytics.event })

local function notify(player: Player, text: string, kind: string?, icon: string?)
	if player.Parent and not Birds.isBot(player) then -- a bot has no screen
		notifyRemote:FireClient(player, text, kind, icon)
	end
end

-- Thrown away from `from` (a swat, peck or hawk), times an optional scale: the player's client does it, a bot's
-- body is flown by the server.
local function knockback(player: Player, from: Vector3, scale: number?)
	if Birds.isBot(player) then
		BotService.knockback(player, from, scale)
	elseif player.Parent then
		AntiCheat.knock(player) -- the client throws its bird fast for a moment
		swattedRemote:FireClient(player, from, scale)
	end
end

-- Players ------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	if player:FindFirstChild("leaderstats") then
		return
	end

	local stats = Instance.new("Folder")
	stats.Name = "leaderstats"

	local crumbs = Instance.new("IntValue")
	crumbs.Name = "Crumbs"
	crumbs.Parent = stats

	local lift = Instance.new("IntValue")
	lift.Name = "Lift"
	lift.Value = Config.Lift.Base
	lift.Parent = stats

	player:SetAttribute("Lift", Config.Lift.Base)
	player:SetAttribute("CarrySpeed", 1)
	player:SetAttribute("DizzyUntil", 0)

	-- Keep the leaderboard number in step if Lift is changed from anywhere (tests included).
	player:GetAttributeChangedSignal("Lift"):Connect(function()
		lift.Value = player:GetAttribute("Lift") or Config.Lift.Base
	end)

	stats.Parent = Birds.holder(player)
end

Birds.onAdded(onPlayerAdded) -- players and bots

-- World --------------------------------------------------------------------

local layout = Greybox.build()

local function notifyAll(text: string, kind: string?, icon: string?)
	notifyRemote:FireAllClients(text, kind, icon)
end

FeedService.init(feedRemote)
local feed = FeedService.line

-- An event line for the feed. With a kind ("Danger", "Reward", "Hint") it is also a toast for everyone
-- (icon: a UIStyle.Icons or food icon name) with the event fanfare.
local function announce(text: string, kind: string?, icon: string?, skipFeed: boolean?)
	if not skipFeed then -- the feed already has its own line for it
		feed(text)
	end
	if kind then
		notifyAll(text, kind, icon)
		Sfx.play("Banner", SoundService)
	end
end

Celebration.init({
	Layout = layout,
	NotifyAll = notifyAll,
})

OrderService.init({
	NotifyAll = notifyAll,
})

CargoService.init({
	Layout = layout,
	Notify = notify,
	Nests = NestService,
	Chick = ChickService,
	OnLooseTaken = LootSpawner.onTaken,
	OnGrabbed = function(player: Player, parkFood: boolean)
		Analytics.onGrabbed(player, parkFood)
		PowerService.onGrab(player) -- a grab ends the rocket
	end,
	OnBanked = function(def, carriers: { Player }, value: number, position: Vector3, rarity: string?, roll: string?)
		FirstMinute.onBanked(carriers) -- before Analytics: it counts SessionBanks
		Analytics.onBanked(carriers)
		Celebration.celebrate(def, carriers, value, position)
		local label = if rarity then Config.Rare.Kinds[rarity].Label elseif roll then string.upper(roll) else nil
		local funny = label ~= nil and carriers[1] ~= nil
			and (rarity ~= nil or Config.getRarity(roll).Announce)
			and FeedService.post("RareBanked", { A = carriers[1].DisplayName, rarity = string.lower(label), food = string.lower(def.Name) })
		if rarity and carriers[1] then
			if not funny then
				feed(string.format("%s banked a %s %s!", carriers[1].DisplayName, label, def.Name))
			end
		elseif roll and Config.getRarity(roll).Announce and carriers[1] then
			announce(string.format("%s banked a %s %s!", carriers[1].DisplayName, label, string.lower(def.Name)), "Reward", "Star", funny)
		end
		MatchService.onBanked(carriers, def.Weight, value, def.Id)
		if MatchService.isRunning() then
			for _, player in carriers do
				if not Birds.isBot(player) then -- bots' results never count for quests
					ProgressService.addQuest(player, "Banks", 1)
				end
			end
		end
		if not ChickService.isOn() then -- chick mode: banking pays nothing now, so no "On a roll" bonus either
			CombatService.onBanked(carriers, value) -- after the payout, so a roll started now pays from the next bank
		end
	end,
	OnRobbed = function(guardId: string, player: Player)
		HumanService.onRobbed(guardId, player)
	end,
	OnRecovered = function(cargo)
		SeagullService.onRecovered(cargo)
	end,
	PayoutMultiplier = function(lootId: string, carriers: { Player }, nest): number
		-- Order Up x3 (or the nest chick's craving x3), Golden Hour x2
		return OrderService.claim(lootId, carriers) * CravingService.claim(nest, lootId) * MatchService.bankMultiplier()
	end,
	GripHolds = StatService.gripHolds,
	CanTakeTrophy = RaidFairness.check,
	Jolt = function(player: Player, push: Vector3)
		push *= Config.skill(player, "Hauler5") or 1 -- "Big wings": a weaker fizz jet
		if Birds.isBot(player) then
			BotService.push(player, push)
		elseif player.Parent then
			joltRemote:FireClient(player, push)
		end
	end,
})

LootSpawner.init({
	Layout = layout,
	SpawnLoose = CargoService.spawnLoose,
})

NestService.init({
	Layout = layout,
	Notify = notify,
	BankMultiplier = MatchService.bankMultiplier, -- Golden Hour doubles the revenge bonus
	OnIncome = MatchService.onIncome, -- match report
	OnRaidTry = MatchService.onRaidTry, -- match log
	ChickOn = ChickService.isOn, -- chick mode: no trophy income
	TrophyIncome = CargoService.trophyIncome,
	RemoveTrophies = CargoService.removeTrophies,
	MoveTrophies = CargoService.moveNestTrophies,
	RevengeMark = function(victim: Player, raider: Player, seconds: number)
		if not Birds.isBot(victim) and victim.Parent then -- a bot's own mark is NestService's revenge table
			revengeMarkRemote:FireClient(victim, Birds.wire(raider), seconds)
		end
	end,
	OnRaided = function(victim: Player, thieves: { Player }, value: number, food: string?): number
		MatchService.onRaided(victim, thieves, value)
		Analytics.onRaided(victim, thieves)
		if MatchService.isRunning() then
			for _, thief in thieves do
				if not Birds.isBot(thief) then
					ProgressService.addQuest(thief, "Raids", 1)
				end
			end
		end
		-- Leader bounty, before the crown can move. Golden Hour doubles it (Crumbs for banking a stolen trophy).
		CombatService.onRaided(victim, thieves, value * MatchService.bankMultiplier())
		if not (food and FeedService.post("Raid", { A = thieves[1].DisplayName, B = victim.DisplayName, food = string.lower(food) })) then
			feed(string.format("%s raided %s's nest!", thieves[1].DisplayName, victim.DisplayName))
		end
		return RaidFairness.onRaided(victim, thieves, value)
	end,
	RaidAlert = function(player: Player, nestPosition: Vector3, thief: Player?, part: BasePart?, itemName: string?)
		-- Thief "Soft feet": the owner hears of a real raid a little later.
		task.delay(thief and Config.skill(thief, "Thief3") or 0, function()
			if Birds.isBot(player) then
				BotService.onRaidAlert(player, thief) -- the owner is a bot: it may come home to defend
			elseif player.Parent then
				local live = if part and part.Parent then part else nil -- banked or gone during the delay: not trackable
				local seconds = if live then Config.Raid.RecoverySeconds else nil
				raidAlertRemote:FireClient(player, nestPosition, thief and Birds.wire(thief), live, seconds, itemName)
			end
		end)
	end,
})

CombatService.init({
	NestOf = NestService.nestOf,
	Snatch = CargoService.snatch,
	Feed = feed,
	Knockback = function(player: Player, from: Vector3, scale: number)
		knockback(player, from, scale)
	end,
	Notify = notify,
	IsLeader = function(player: Player): boolean
		return MatchService.leader() == player
	end,
	DropShield = NestService.dropJoinShield,
	OnPeckHit = MatchService.onPeckHit,
	KnockHat = HatService.knock,
	MovePigeon = StatService.movePigeon, -- Thief "Pickpocket"
})

PowerService.init({
	Eat = CargoService.eat,
	Give = function(bird, food: string): boolean
		CargoService.forceDrop(bird)
		return CargoService.giveCarried(bird, food)
	end,
	Knock = function(bird, from: Vector3, scale: number) -- a burp: as a peck, harder
		if CargoService.isCarrying(bird) then
			CargoService.hit(bird)
			CargoService.forceDrop(bird, Config.Combat.DizzySeconds)
		end
		knockback(bird, from, scale * Config.Combat.KnockbackScale)
	end,
	Startle = HumanService.startle,
	Protected = function(bird): boolean
		local nest = NestService.nestOf(bird)
		return bird:GetAttribute("FirstTimer") == true or (nest ~= nil and nest.ProtectedUntil > os.clock())
	end,
	Notify = notify,
})

AntiCheat.connect(peckRemote, function(player)
	if MatchService.isRunning() or not Config.AntiCheat.Enabled then -- no pecks on the results screen
		CombatService.peck(player)
	end
end)

AntiCheat.connect(lockNestRemote, function(player)
	NestService.lock(player)
end)

RareService.init({
	Layout = layout,
	SpawnRare = CargoService.spawnRare,
	NotifyAll = notifyAll,
})

ProgressService.init({
	Notify = notify,
})
ShopService.init({
	OnChanged = ProgressService.refresh,
	NotifyAll = notifyAll, -- the feast toast
})

DataService.init({
	ReleaseNest = NestService.release,
	OnLoaded = function(player: Player)
		Analytics.onLoaded(player)
		ProgressService.onLoaded(player)
	end,
	Notify = notify, -- the "won't be saved" toast
})

RaidFairness.init({
	HasRevenge = NestService.hasRevenge,
})

StatService.init({
	Notify = notify,
	OnBought = function(player: Player)
		Analytics.once(player, "first_upgrade")
	end,
})

WildPigeons.init({
	AddPigeons = StatService.addPigeons,
	Notify = notify,
	OnEspresso = MatchService.onEspresso, -- match report
	OnScatterGrab = MatchService.onScatterGrab, -- match report
	IsLeader = function(player: Player): boolean
		return MatchService.leader() == player
	end,
})

-- A hit (swat, hawk, net) scatters part of the flock; they hover at the spot (WildPigeons.onScattered).
-- Returns the end of the owner's toast: "" or ", 3 pigeons scattered".
local function scatterPigeons(player: Player): string
	local count = StatService.scatterPigeons(player)
	WildPigeons.onScattered(player, count)
	return if count == 0 then "" elseif count == 1 then ", pigeon scattered" else string.format(", %d pigeons scattered", count)
end

WorldEvents.init({
	Layout = layout,
	SpawnOneOff = CargoService.spawnOneOff,
	SetRaining = HumanService.setRaining,
	Announce = announce,
	IsCarrying = CargoService.isCarrying,
	Catch = function(player: Player, from: Vector3) -- the hawk caught a bird: loot drops (no Grip), part of the flock scatters, it tumbles
		if PowerService.absorb(player) then
			return -- a bubble took the strike
		end
		MatchService.onMishap(player, "Hawked")
		CargoService.hit(player)
		local dropped = CargoService.forceDrop(player, Config.Timeline.Hawk.StunSeconds)
		local scattered = scatterPigeons(player)
		knockback(player, from, Config.Timeline.Hawk.KnockbackScale)
		local character = player.Character
		Sfx.play("Dizzy", character and character:FindFirstChild("HumanoidRootPart"))
		notify(player, (if dropped then "Caught by the hawk! Loot dropped" else "Caught by the hawk!") .. scattered, "Danger", "Warning")
		FeedService.post("Hawk", { A = player.DisplayName })
	end,
})

PestControl.init({
	Layout = layout,
	Leader = MatchService.leader,
	NestOf = NestService.nestOf,
	SetLockOff = NestService.setLockOff,
	AddTarget = CombatService.addTarget,
	RemoveTarget = CombatService.removeTarget,
	Announce = announce,
	Notify = notify,
	Netted = function(player: Player) -- like a human swat: loot drops (no Grip in a net), part of the flock scatters
		local dropped = CargoService.forceDrop(player, Config.Timeline.PestControl.CageSeconds)
		local scattered = scatterPigeons(player)
		CombatService.onSwatted(player)
		notify(player, "Netted!" .. (if dropped then " Loot dropped" else "") .. scattered, "Danger", "Warning")
		FeedService.post("Netted", { A = player.DisplayName })
	end,
})

MatchTimeline.init({
	SpawnRare = RareService.spawnNow,
	StartWorldEvent = WorldEvents.start,
	StartPestControl = PestControl.start,
	SetCrumbMultiplier = MatchService.setCrumbMultiplier,
	SetLocksOff = function(reason: string?)
		NestService.setLockOff(nil, reason)
	end,
	Announce = announce,
	StartCountdown = function(seconds: number)
		countdownRemote:FireAllClients(Workspace:GetServerTimeNow() + seconds)
	end,
	SkipClock = MatchService.skipClock,
	StopAll = function()
		WorldEvents.stop()
		PestControl.stop()
	end,
})

ChickService.init({
	Nests = NestService.all,
	Leader = MatchService.leader,
	Swallow = CargoService.swallow,
	OnPlate = CargoService.onPlate,
	RestingCount = CargoService.restingCount,
	OnSwallowed = MatchService.onSwallowed, -- match log
	Notify = notify,
	Running = MatchService.clockRunning, -- eat timers freeze while paused and between matches
})

CravingService.init({
	Nests = NestService.all,
	ChickOn = ChickService.isOn,
	Running = MatchService.clockRunning,
	LooseFood = CargoService.looseFood,
	SetChickCraving = ChickService.setCraving,
	Notify = notify,
	OnCraving = function(player: Player, fed: boolean, food: string?)
		MatchService.onCraving(player, fed)
		if fed and food then
			FeedService.post("CravingFed", { A = player.DisplayName, food = string.lower(food) })
		end
	end,
})

DecreeService.init({ -- before MatchService.init, whose first match calls it
	SetHumanLook = HumanService.setLook,
	SetLocksOff = NestService.setDecreeLocksOff,
	Notify = notify,
	NotifyAll = notifyAll,
})

-- Before MatchService.init: the first match starts inside it and fills the server with bots.
BotService.init({
	Layout = layout,
})

HatService.init({ -- before MatchService.init, whose first match resets the hats
	Humans = HumanService.hatHeads,
	OnHatTaken = HumanService.onHatTaken,
	OnHat = MatchService.onHat,
	OnBonus = MatchService.onHatBonus,
	Notify = notify,
	FeedPost = FeedService.post,
})

MatchService.init({
	ResetWorld = function()
		Guard.run("FirstMinute.onMatchStart", FirstMinute.onMatchStart)
		Guard.run("BotService.fill", BotService.fill) -- first: bots join or leave (Config.Bots.FillTo), so the resets below include them
		Guard.run("CargoService.resetForMatch", CargoService.resetForMatch) -- before the nests, so no trophy is left on a cleared slot
		Guard.run("LootSpawner.resetForMatch", LootSpawner.resetForMatch)
		Guard.run("NestService.resetForMatch", NestService.resetForMatch)
		Guard.run("RaidFairness.resetForMatch", RaidFairness.resetForMatch)
		Guard.run("CombatService.resetForMatch", CombatService.resetForMatch)
		Guard.run("PowerService.resetForMatch", PowerService.resetForMatch) -- powers never outlast a match
		Guard.run("HeatService.resetForMatch", HeatService.resetForMatch) -- every bird starts the match Calm
		Guard.run("ChickService.startMatch", ChickService.startMatch) -- chick mode on or off (Config.Chick.Enabled) from this match
		Guard.run("HatService.resetForMatch", HatService.resetForMatch) -- hats on or off (Config.Hats.Enabled) from this match
	end,
	OnMatchStart = function()
		-- Each service on its own: one that fails is logged and the others still start (Guard).
		Guard.run("Shop start", ShopService.startMatch) -- Feast for All: uses the earliest waiting token, if any
		Guard.run("Growth start", WildPigeons.onMatchStart) -- the growth mode switches here (/growth)
		Guard.run("Timeline start", MatchTimeline.start)
		Guard.run("Decree start", DecreeService.startMatch) -- after the resets, so nothing undoes it
	end,
	BeforeEnd = function()
		local gulped, paid = false, false
		Guard.run("Chick gulp", function()
			gulped = ChickService.gulpAll() -- chick mode: the whistle swallows every plate first
		end)
		Guard.run("Hat payout", function()
			paid = HatService.payout() -- every hat worn pays its Crumbs
		end)
		if gulped or paid then
			task.wait() -- Crumbs.Changed is deferred: let the scores take them before the match stops counting
		end
	end,
	RestingCount = CargoService.restingCount, -- match log
	OnMatchEnd = function()
		Guard.run("Decree stop", DecreeService.stopMatch) -- the final whistle undoes the decree
		Guard.run("Hat clear", HatService.clear) -- hats on birds and on the ground go (they were paid at BeforeEnd)
		Guard.run("Timeline stop", MatchTimeline.stop) -- ends running events, cancels waiting ones
		Guard.run("Rares removed", CargoService.removeRares)
		Guard.run("Loot report", LootSpawner.printReport)
		for _, player in Players:GetPlayers() do
			Guard.run("Match end for a player", function()
				FirstMinute.onMatchEnd(player)
				if player:GetAttribute("Guide") then -- an admin Replay (guide off until the next start) survives the whistle
					DataService.finishGuide(player) -- the first-minute guide shows in a player's first match only
				end
			end)
		end
		Guard.run("Menu after the match", ProgressService.onMatchEnd) -- the menu opens after the results
	end,
	ResetStats = function(player: Player)
		StatService.setLevels(player, {})
	end,
	NestOf = NestService.nestOf,
	Reward = function(player: Player, rank: number, score: number, done, place: number)
		if Birds.isBot(player) then
			return { Xp = 0, Feathers = 0, Saved = false } -- bots earn no XP or Feathers, and have no profile
		end
		Analytics.onMatchEnd(player, place, score, done, ChickService.isOn())
		return ProgressService.reward(player, rank, score, done, place, ChickService.isOn())
	end,
	SpawnFirstTimer = FirstMinute.spawn,
	OnEntered = function(player: Player)
		Analytics.onEnteredMatch(player)
		DecreeService.onEntered(player) -- the decree toast for a player who was in the menu at the start
	end,
	EnterMatch = function(player: Player): boolean
		return Birds.isBot(player) or ProgressService.onMatchStart(player) -- bots have no menu
	end,
	AllReady = ProgressService.allReady,
	Notify = notify,
	NotifyAll = notifyAll,
	Feed = feed,
	SendResults = function(results)
		matchResultsRemote:FireAllClients(results)
		DecreeService.offer(results) -- the winner picks the next decree after the podium
	end,
})

AntiCheat.connect(buyStatRemote, function(player, stat)
	if MatchService.isRunning() or not Config.AntiCheat.Enabled then -- the Upgrades panel is for the match
		StatService.buy(player, stat)
	end
end)

AntiCheat.connect(upgradesPanelRemote, function(player, open)
	MatchService.setUpgradesOpen(player, open)
end)

AdminService.init({
	Layout = layout,
	Notify = notify,
})

HeatService.init({
	Notify = notify,
})

LeafService.init() -- InLeaves on every bird, before the seagull and the hawk read it

SeagullService.init({
	Layout = layout,
	GetAirborneCarriers = CargoService.getAirborneCarriers,
	Steal = function(player: Player, thief: BasePart, offset: CFrame)
		local cargo = CargoService.steal(player, thief, offset)
		if cargo then
			MatchService.onMishap(player, "Gulled")
		end
		return cargo
	end,
	Release = CargoService.release,
	Notify = notify,
})

HumanService.init({
	Layout = layout,
	GetGuardedCarriers = CargoService.getGuardedCarriers,
	AddHeldLoot = CargoService.addHeldCargo,
	Swat = function(player: Player, human)
		MatchService.onMishap(player, "Swatted")
		HatService.knock(player) -- a landed swat knocks off the top hat
		CargoService.hit(player) -- slices fall even when Grip holds on
		local dropped = CargoService.forceDrop(player, Config.Human.DizzySeconds, true) -- Grip applies to human swats only
		local scattered = scatterPigeons(player)
		CombatService.onSwatted(player) -- and breaks any streak
		knockback(player, human.Body.Position)
		local character = player.Character
		Sfx.play("Dizzy", character and character:FindFirstChild("HumanoidRootPart"))
		local text = if dropped then "Swatted! Loot dropped" elseif CargoService.isCarrying(player) then "Swatted! Grip held" else "Swatted!"
		notify(player, text .. scattered, if scattered ~= "" then "Danger" else nil)
	end,
})

-- Drop and squawk ----------------------------------------------------------

AntiCheat.connect(dropRemote, function(player, reason)
	if reason == "Crash" then -- FlightClient's wall crash (it only costs the sender their own slices)
		CargoService.hit(player)
	end
	CargoService.forceDrop(player)
end)

local lastSquawk: { [Player]: number } = {}

AntiCheat.connect(squawkRemote, function(player)
	local now = os.clock()
	if now - (lastSquawk[player] or 0) < Config.Human.SquawkCooldown then
		return
	end
	lastSquawk[player] = now

	local character = player.Character
	local head = character and character:FindFirstChild("Head")
	if head then
		local bubble = Instance.new("BillboardGui")
		bubble.Size = UDim2.fromOffset(160, 40)
		bubble.StudsOffset = Vector3.new(0, 3, 0)
		bubble.AlwaysOnTop = false -- nothing shows through walls but the threat icon and the own-nest pointer
		bubble.MaxDistance = Config.Labels.EffectDistance
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.Font = Enum.Font.GothamBlack
		text.TextColor3 = Color3.fromRGB(255, 240, 120)
		text.TextStrokeTransparency = 0.2
		text.Text = "SQUAWK!"
		text.Parent = bubble
		bubble.Parent = head
		Debris:AddItem(bubble, 1)
	end
	Sfx.play(player:GetAttribute("Squawk") or "Squawk", head) -- the equipped squawk's sound (ProgressService); same radius and effect for all

	HumanService.onSquawk(player)
end)

Players.PlayerRemoving:Connect(function(player)
	lastSquawk[player] = nil
	Analytics.onLeaving(player, MatchService.isRunning(), ChickService.isOn())
	DataService.onLeave(player) -- saves, then releases their nest and trophies, then ends the session
end)

print("[FlockHeist] Prototype server ready")
