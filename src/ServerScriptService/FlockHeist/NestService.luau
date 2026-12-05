--!nonstrict
-- NestService (raid experiment): one nest per player, on 8 landmark spots across the park.
--
--   Assign    a joining player gets a random free spot (clients show the owner's name near it).
--   Move      any free spot has a "Move nest here" prompt; your trophies and shield move with you.
--   Income    every resting trophy earns its owner Crumbs per second, by its Income, times the spot's
--             multiplier (safe high spots earn less, exposed spots near food earn more).
--   Protect   a nest is safe for a while after its owner joins and after each successful raid.
--   Lock      the owner's Lock button, within Config.Lock.Range of their nest, stops new grabs of the trophies
--             resting on it (Config.Lock), then recharges. Trophies already carried stay carried.
--             The LockState player attribute tells the HUD Ready, Active, Recharging, TooFar or Off.
--   Revenge   whoever raids your nest is marked for you (Config.Revenge): stealing back from them
--             pays a bonus and ignores their post-raid shield.
--   Alert     one RaidAlert per trophy lifted off the nest: the owner's banner (tappable to track it),
--             red Lock and compass flash.
--   Defend    the owner pecks raiders (CombatService) with a longer reach near their nest.
--
-- Trophies themselves are cargo records owned by CargoService; this module only keeps
-- the nests, their slots and their timers.

local CollectionService = game:GetService("CollectionService")
local Birds = require(script.Parent:WaitForChild("Birds"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))

local NestService = {}

local NEST_SIZE = Vector3.new(10, 1, 10)
local OWNED_COLOR = Color3.fromRGB(160, 120, 80)
local EMPTY_COLOR = Color3.fromRGB(120, 120, 120)

local nests = {}
local byPlayer: { [Player]: any } = {}
local lastMove: { [Player]: number } = {}
local lockReadyAt: { [Player]: number } = {}
local revenge: { [Player]: { [Player]: number } } = {} -- [victim][raider] = until when the raider is marked
local lockOff: { [Player]: string } = {} -- [player] = why their lock is off (Pest Control)
local allLocksOff: string? = nil -- why every lock is off (Golden Hour)
local decreeLocksOff: string? = nil -- why every lock is off all match (the Raid night decree); raid shields stay

-- Why this player's lock is off, or nil.
local function lockOffFor(player: Player): string?
	return allLocksOff or decreeLocksOff or lockOff[player]
end

local api = {
	Notify = function(_player: Player, _text: string) end,
	TrophyIncome = function(_nest): number
		return 0
	end,
	RemoveTrophies = function(_nest) end,
	RaidAlert = function(_player: Player, _nestPosition: Vector3, _thief: Player?, _part: BasePart?, _itemName: string?) end, -- thief, part, item: the lifted trophy (all nil for the Alarm)
	MoveTrophies = function(_from, _to) end,
	RevengeMark = function(_victim: Player, _raider: Player, _seconds: number) end,
	OnRaided = function(_victim: Player, _thieves: { Player }, _value: number, _food: string?): number
		return 0 -- RaidFairness: repeat-raid timers and insurance; returns the insurance paid
	end,
	BankMultiplier = function(): number
		return 1 -- Golden Hour x2 on the revenge bonus
	end,
	OnIncome = function(_player: Player, _amount: number) end, -- trophy income paid (match report)
	OnRaidTry = function(_thief: Player) end, -- a trophy was lifted off someone else's nest (match log)
	ChickOn = function(): boolean
		return false -- chick mode: no trophy income
	end,
}

-- Is `avenger` still allowed revenge on `raider`?
local function hasRevenge(avenger: Player, raider: Player?, now: number): boolean
	local marks = revenge[avenger]
	return raider ~= nil and marks ~= nil and (marks[raider] or 0) > now
end

-- Nest Value: what the nest earns per second right now, spot multiplier included.
local function valueOf(nest): number
	return api.TrophyIncome(nest) * Config.Raid.IncomeUnit * nest.Multiplier
end

local function addCrumbs(player: Player, amount: number)
	local stats = player:FindFirstChild("leaderstats")
	local crumbs = stats and stats:FindFirstChild("Crumbs")
	if crumbs then
		crumbs.Value += amount
	end
end

-- Server time (rounded, so the attribute only replicates when it really changes) for an os.clock() time.
local function serverTime(clockTime: number, now: number): number?
	if clockTime <= now then
		return nil
	end
	return math.round((Workspace:GetServerTimeNow() + clockTime - now) * 10) / 10
end

-- Is the owner's bird within Config.Lock.Range of their nest (flying or landed)?
local function nearNest(player: Player, nest): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - nest.Top).Magnitude <= Config.Lock.Range
end

-- The Lock button's state for the HUD, as the player attribute LockState (nil without a nest).
local function updateLockState(player: Player, now: number)
	local nest = byPlayer[player]
	local state = nil
	if nest then
		state = if lockOffFor(player) then "Off"
			elseif nest.LockedUntil > now then "Active"
			elseif (lockReadyAt[player] or -math.huge) > now then "Recharging"
			elseif not nearNest(player, nest) then "TooFar"
			else "Ready"
	end
	player:SetAttribute("LockState", state)
end

-- No sign: clients draw the nest marker and the owner's name nearby (LabelClient). The client's interact
-- tag and labels read these attributes to say "12s" with a lock and to hide Grab (spec 4.2).
local function updateNest(nest, now: number)
	nest.Part:SetAttribute("LockedUntil", serverTime(nest.LockedUntil, now))
	local pestOff = nest.Owner ~= nil and lockOff[nest.Owner] ~= nil -- Pest Control: every shield off
	local raidOff = pestOff or allLocksOff ~= nil -- Golden Hour: only the post-raid shield off
	nest.Part:SetAttribute("JoinShieldUntil", if pestOff then nil else serverTime(nest.ProtectedUntil, now))
	nest.Part:SetAttribute("RaidShieldUntil", if raidOff then nil else serverTime(nest.RaidShieldUntil, now))
	nest.Bubble.Transparency = if nest.Owner and nest.LockedUntil > now then 0.7 else 1
end

local function setOwner(nest, player: Player?)
	nest.Owner = player
	nest.Part.Color = if player then OWNED_COLOR else EMPTY_COLOR
	nest.MovePrompt.Enabled = player == nil -- only free spots can be moved into
	nest.IncomeCarry = 0
	nest.Part:SetAttribute("OwnerId", if player then player.UserId else nil) -- for the compass and nest markers
	if player then
		player:SetAttribute("LockOff", lockOffFor(player) ~= nil or nil) -- joining during Golden Hour
		byPlayer[player] = nest
	end
	updateNest(nest, os.clock())
end

local move -- defined below; the move prompt calls it

local function createNest(spot, index: number, folder: Instance)
	local top = spot.Top
	local multiplier = Config.NestSpots[spot.Id]
	assert(multiplier, "Config.NestSpots has no multiplier for " .. spot.Id)
	local part = Instance.new("Part")
	part.Name = "Nest" .. index
	part.Size = NEST_SIZE
	part.Position = top + Vector3.new(0, NEST_SIZE.Y / 2, 0)
	part.Anchored = true
	part.Color = EMPTY_COLOR
	part.Material = Enum.Material.WoodPlanks
	part.TopSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("NestIndex", index) -- picks the owner colour on the bird and the nest marker
	part:SetAttribute("Multiplier", multiplier) -- a free spot's tag shows it
	CollectionService:AddTag(part, "FlockHeistNest")
	part.Parent = folder

	-- The lock's shield bubble: invisible until the nest is locked.
	local bubble = Instance.new("Part")
	bubble.Name = "LockBubble"
	bubble.Shape = Enum.PartType.Ball
	bubble.Size = Vector3.one * Config.Lock.BubbleRadius * 2
	bubble.Position = top
	bubble.Anchored = true
	bubble.CanCollide = false
	bubble.CanQuery = false
	bubble.CanTouch = false
	bubble.Material = Enum.Material.ForceField
	bubble.Color = Color3.fromRGB(255, 200, 90)
	bubble.Transparency = 1
	bubble.Parent = part

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Move nest here"
	prompt.ObjectText = spot.Name
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	local nest = {
		Index = index,
		Id = spot.Id,
		Name = spot.Name,
		Multiplier = multiplier,
		Part = part,
		MovePrompt = prompt,
		Bubble = bubble,
		Top = top + Vector3.new(0, NEST_SIZE.Y, 0),
		Owner = nil :: Player?,
		ProtectedUntil = 0, -- join shield (also after moving in without a nest)
		RaidShieldUntil = 0, -- post-raid shield; a revenge steal ignores it
		LockedUntil = 0, -- the owner's Lock button; moves with the owner
		Slots = {}, -- [slot index] = true while a trophy sits there
		Landed = {}, -- [Player] = true while that other bird stands on this nest (Guardian "Alarm")
		LastAlarm = -math.huge, -- the last Guardian "Alarm" (Config.Raid.AlarmCooldown)
		IncomeCarry = 0, -- fractional Crumbs not yet paid
	}
	table.insert(nests, nest)
	prompt.Triggered:Connect(function(player)
		move(player, nest)
	end)
	updateNest(nest, os.clock())
end

local function freeNests()
	local free = {}
	for _, nest in nests do
		if not nest.Owner then
			table.insert(free, nest)
		end
	end
	return free
end

-- A joining player gets a random free spot, shielded for JoinProtectSeconds.
local function assign(player: Player)
	local free = freeNests()
	if #free == 0 then
		if #Birds.bots() == 0 then -- otherwise BotService gives this player a bot's spot in a moment
			api.Notify(player, "No free nest yet")
		end
		return
	end
	local nest = free[math.random(#free)]
	setOwner(nest, player)
	nest.ProtectedUntil = os.clock() + Config.Raid.JoinProtectSeconds
	-- Saved trophies (and TestStartTrophies for brand-new profiles) are added by DataService.
end

-- "Move nest here": the player's nest, trophies and shield move to this free spot.
function move(player: Player, nest)
	if nest.Owner then
		return
	end
	local now = os.clock()
	local wait = Config.Raid.MoveCooldown - (now - (lastMove[player] or -math.huge))
	if wait > 0 then
		api.Notify(player, string.format("Move again in %ds", math.ceil(wait)))
		return
	end
	lastMove[player] = now
	local old = byPlayer[player]
	if old then
		api.MoveTrophies(old, nest)
		nest.ProtectedUntil = old.ProtectedUntil -- moving never resets or extends a shield
		nest.RaidShieldUntil = old.RaidShieldUntil
		old.RaidShieldUntil = 0
		nest.LockedUntil = old.LockedUntil -- nor a lock
		old.LockedUntil = 0
		old.Slots = {}
		setOwner(old, nil)
	else
		nest.ProtectedUntil = now + Config.Raid.JoinProtectSeconds
	end
	setOwner(nest, player)
	api.Notify(player, string.format("Nest moved: x%.3g income", nest.Multiplier))
end

-- The player left: their nest and the trophies on it leave with them.
-- Called by DataService after it has saved, so the trophies are in the save first.
local function release(player: Player)
	local nest = byPlayer[player]
	byPlayer[player] = nil
	lastMove[player] = nil
	lockReadyAt[player] = nil
	revenge[player] = nil
	lockOff[player] = nil
	if not nest then
		return
	end
	api.RemoveTrophies(nest) -- trophies resting on a nest leave with its owner
	nest.Slots = {}
	setOwner(nest, nil)
end

-- Public API ---------------------------------------------------------------

NestService.release = release
NestService.assign = assign -- BotService: a player who found no free spot gets the one a bot just left

-- Every nest spot, owned or free (ChickService puts a chick beside each).
function NestService.all()
	return nests
end

function NestService.nestOf(player: Player)
	return byPlayer[player]
end

-- A new match: every nest is empty (CargoService removes the trophies), with no lock, raid shield,
-- lock recharge or revenge mark left over. Owners keep their spots and join shields.
function NestService.resetForMatch()
	for _, nest in nests do
		nest.Slots = {}
		nest.RaidShieldUntil = 0
		nest.LockedUntil = 0
		nest.IncomeCarry = 0
	end
	table.clear(lockReadyAt)
	table.clear(revenge)
	for _, player in Birds.all() do
		player:SetAttribute("LockedUntil", nil)
		player:SetAttribute("LockReadyAt", nil)
	end
end

-- Turns locks off (Pest Control: one player; Golden Hour: `player` nil = everyone) or back on.
-- Turning off ends any lock in place now. `reason` is the toast for anyone who presses Lock meanwhile;
-- the HUD shows "LOCK OFF" from the LockOff attribute.
function NestService.setLockOff(player: Player?, reason: string?)
	if player then
		lockOff[player] = reason
	else
		allLocksOff = reason
	end
	for _, nest in nests do
		local owner = nest.Owner
		if owner and (player == nil or owner == player) then
			if lockOffFor(owner) then
				nest.LockedUntil = 0
				owner:SetAttribute("LockedUntil", nil)
			end
			owner:SetAttribute("LockOff", lockOffFor(owner) ~= nil or nil)
			updateNest(nest, os.clock())
		end
	end
end

-- Decrees (Raid night): every lock off all match (`reason` is the toast on Lock), or back on with nil. Raid
-- shields are untouched.
function NestService.setDecreeLocksOff(reason: string?)
	decreeLocksOff = reason
	NestService.setLockOff(nil, allLocksOff) -- re-applies to every nest without changing Golden Hour
end

-- A first-timer (FirstMinute): their nest keeps its join shield at least `seconds` from now.
function NestService.extendJoinShield(player: Player, seconds: number)
	local nest = byPlayer[player]
	if nest then
		nest.ProtectedUntil = math.max(nest.ProtectedUntil, os.clock() + seconds)
		updateNest(nest, os.clock())
	end
end

-- The player attacked (pecked): their join shield ends now. Returns true if one was up.
-- Lock and the post-raid shield protect the nest's trophies, not the bird, so they stay.
function NestService.dropJoinShield(player: Player): boolean
	local nest = byPlayer[player]
	if not nest or nest.ProtectedUntil <= os.clock() then
		return false
	end
	nest.ProtectedUntil = 0
	updateNest(nest, os.clock())
	return true
end

-- Has `avenger` got a live revenge mark on `raider`?
function NestService.hasRevenge(avenger: Player, raider: Player): boolean
	return hasRevenge(avenger, raider, os.clock())
end

function NestService.ownerName(nest): string
	return if nest.Owner then nest.Owner.DisplayName else "Nobody"
end

-- The nest this cargo position banks into: the nest of one of its carriers, within NestRadius.
function NestService.findBankNest(position: Vector3, carriers: { Player })
	for _, player in carriers do
		local nest = byPlayer[player]
		if nest and (position - nest.Top).Magnitude <= Config.Raid.NestRadius then
			return nest
		end
	end
	return nil
end

-- Reserves the first free trophy slot on a nest. Returns the slot index and where the trophy rests.
function NestService.claimSlot(nest, size: Vector3): (number, CFrame)
	local index = 1
	while nest.Slots[index] do
		index += 1
	end
	nest.Slots[index] = true
	local tuning = Config.Raid
	local ring = math.floor((index - 1) / tuning.TrophiesPerRing)
	local angle = ((index - 1) % tuning.TrophiesPerRing) / tuning.TrophiesPerRing * 2 * math.pi
	local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * tuning.TrophyRingRadius
	local height = size.Y / 2 + ring * 2
	return index, CFrame.new(nest.Top + offset + Vector3.new(0, height, 0))
end

function NestService.freeSlot(nest, index: number)
	nest.Slots[index] = nil
end

-- Can `player` grab a trophy of this nest that nobody is carrying?
-- The lock and shields only cover trophies resting on the nest.
-- Returns ok, seconds left and the reason ("locked" or "shielded").
function NestService.canRaid(player: Player, nest, resting: boolean): (boolean, number, string?)
	if nest.Owner == player then
		return true, 0, nil
	end
	local now = os.clock()
	if resting then
		local locked = nest.LockedUntil - now
		if locked > 0 then
			return false, locked, "locked"
		end
		-- Pest Control turns every shield off; Golden Hour keeps the late-join shield.
		local joinShield = nest.ProtectedUntil - now
		if joinShield > 0 and not lockOff[nest.Owner] then
			return false, joinShield, "shielded"
		end
		-- Revenge: the raider's post-raid shield does not apply to the bird they robbed.
		local raidShield = nest.RaidShieldUntil - now
		if raidShield > 0 and not (allLocksOff or lockOff[nest.Owner]) and not hasRevenge(player, nest.Owner, now) then
			return false, raidShield, "shielded"
		end
	end
	return true, 0, nil
end

-- The owner pressed Lock: seal the nest for DurationSeconds, then recharge for RechargeSeconds.
-- Only within Config.Lock.Range of the nest. Trophies already in the air are not knocked loose.
function NestService.lock(player: Player)
	local nest = byPlayer[player]
	if not nest then
		return
	end
	local off = lockOffFor(player)
	if off then
		api.Notify(player, off)
		return
	end
	local tuning = Config.Lock
	local now = os.clock()
	local wait = (lockReadyAt[player] or -math.huge) - now
	if wait > 0 then
		api.Notify(player, string.format("Lock ready in %ds", math.ceil(wait)))
		return
	end
	if not nearNest(player, nest) or not AntiCheat.verify(player) then
		api.Notify(player, "Fly home to lock your nest")
		return
	end
	local duration = tuning.DurationSeconds + (Config.skill(player, "Guardian1") or 0)
	local recharge = tuning.RechargeSeconds - (Config.skill(player, "Guardian3") or 0)
	nest.LockedUntil = now + duration
	lockReadyAt[player] = nest.LockedUntil + recharge
	-- The HUD counts down in server time.
	local serverNow = Workspace:GetServerTimeNow()
	player:SetAttribute("LockedUntil", serverNow + duration)
	player:SetAttribute("LockReadyAt", serverNow + duration + recharge)
	Sfx.play("Upgrade", nest.Part)
	updateNest(nest, now)
	updateLockState(player, now)
end

-- Someone lifted this trophy off this nest: tell the owner once per theft (no cooldown: each one is trackable).
function NestService.onRaidStarted(nest, thief: Player, part: BasePart, itemName: string)
	local owner = nest.Owner
	if not owner or owner == thief then
		return
	end
	api.OnRaidTry(thief)
	api.RaidAlert(owner, nest.Top, thief, part, itemName)
end

-- A trophy from this nest was banked in someone else's nest: shield it for a while.
-- `value` is the stolen trophy's Value (rarity included).
-- Pays the revenge bonus, then marks the thieves for the victim.
function NestService.onRaided(nest, thieves: { Player }, value: number, food: string?)
	local now = os.clock()
	local victim = nest.Owner
	nest.RaidShieldUntil = now + Config.Raid.RaidProtectSeconds
	local tuning = Config.Revenge
	for _, thief in thieves do
		if victim and thief ~= victim then
			if hasRevenge(thief, victim, now) then
				local bonus = math.floor(value * tuning.BonusMultiplier * api.BankMultiplier() * (Config.skill(thief, "Guardian4") or 1))
				addCrumbs(thief, bonus)
				api.Notify(thief, string.format("Revenge! +%d", bonus))
			end
		end
	end
	if victim and thieves[1] then
		local insurance = api.OnRaided(victim, thieves, value, food)
		api.Notify(
			victim,
			string.format("%s raided you! +%d", thieves[1].DisplayName, insurance)
		)
		revenge[victim] = revenge[victim] or {}
		for _, thief in thieves do
			if thief ~= victim then
				revenge[victim][thief] = now + tuning.Seconds
				api.RevengeMark(victim, thief, tuning.Seconds)
			end
		end
	end
	updateNest(nest, now)
end


function NestService.init(options)
	local layout = options.Layout
	for key in api do
		api[key] = options[key] or api[key]
	end

	local folder = Instance.new("Folder")
	folder.Name = "Nests"
	folder.Parent = layout.Root
	for index, spot in layout.NestSpots do
		createNest(spot, index, folder)
	end

	Birds.onAdded(assign)

	-- Guardian "Alarm": the moment another bird stands on a nest whose owner has the node, the owner's raid
	-- alert fires (red Lock, compass flash), without waiting for a trophy to be lifted.
	local sinceAlarm = 0
	RunService.Heartbeat:Connect(function(dt)
		sinceAlarm += dt
		if sinceAlarm < Config.Progress.AlarmTickSeconds then
			return
		end
		sinceAlarm = 0
		for _, nest in nests do
			local owner = nest.Owner
			local landed = {}
			if owner and Config.skill(owner, "Guardian5") then
				for _, player in Birds.all() do
					local character = player ~= owner and player.Character
					local root = character and character:FindFirstChild("HumanoidRootPart")
					local humanoid = character and character:FindFirstChildOfClass("Humanoid")
					-- Standing, not flying past: the client holds Physics while it flies.
					if root and humanoid and humanoid:GetState() ~= Enum.HumanoidStateType.Physics and (root.Position - nest.Top).Magnitude <= Config.Raid.NestRadius then
						landed[player] = true
						local now = os.clock()
						if not nest.Landed[player] and now - nest.LastAlarm >= Config.Raid.AlarmCooldown then
							nest.LastAlarm = now -- a bird hopping on the edge must not re-trigger it
							api.RaidAlert(owner, nest.Top)
						end
					end
				end
			end
			nest.Landed = landed
		end
	end)

	-- LockState for the HUD: TooFar changes as the bird flies, the rest as timers run out.
	local sinceLockState = 0
	RunService.Heartbeat:Connect(function(dt)
		sinceLockState += dt
		if sinceLockState < Config.Lock.StateTickSeconds then
			return
		end
		sinceLockState = 0
		local now = os.clock()
		for _, player in Birds.all() do
			updateLockState(player, now)
		end
	end)

	-- Income and signs.
	local tuning = Config.Raid
	local sinceTick = 0
	RunService.Heartbeat:Connect(function(dt)
		sinceTick += dt
		if sinceTick < tuning.IncomeTickSeconds then
			return
		end
		local elapsed = sinceTick
		sinceTick = 0
		local now = os.clock()
		for _, nest in nests do
			local owner = nest.Owner
			if owner then
				local perSecond = if api.ChickOn() then 0 else valueOf(nest) -- chick mode: food scores when eaten, never as income
				owner:SetAttribute("Income", perSecond) -- Crumbs per second, for the HUD's score chip
				nest.IncomeCarry += perSecond * elapsed
				local whole = math.floor(nest.IncomeCarry)
				if whole > 0 then
					nest.IncomeCarry -= whole
					addCrumbs(owner, whole)
					api.OnIncome(owner, whole)
				end
			end
			updateNest(nest, now)
		end
	end)
end

return NestService
