--!nonstrict
-- NestService (raid experiment): one nest per player, on 8 landmark spots across the park.
--
--   Assign    a joining player gets a random free spot, with their name on its sign.
--   Move      any free spot has a "Move nest here" prompt; your trophies and shield move with you.
--   Income    every resting trophy earns its owner Crumbs per second, by its Income, times the spot's
--             multiplier (safe high spots earn less, exposed spots near food earn more).
--   Protect   a nest is safe for a while after its owner joins and after each successful raid.
--   Lock      the owner's Lock button seals the nest (Config.Lock), even loose trophies, then recharges.
--   Revenge   whoever raids your nest is marked for you (Config.Revenge): stealing back from them
--             pays a bonus and ignores their post-raid shield.
--   Alert     the owner gets a toast and an arrow when someone lifts a trophy off their nest.
--   Defend    the owner can swat an intruder near them: wind-up, then knock loose and dizzy.
--
-- Trophies themselves are cargo records owned by CargoService; this module only keeps
-- the nests, their slots and their timers.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local NestService = {}

local NEST_SIZE = Vector3.new(10, 1, 10)
local OWNED_COLOR = Color3.fromRGB(160, 120, 80)
local EMPTY_COLOR = Color3.fromRGB(120, 120, 120)

local nests = {}
local byPlayer: { [Player]: any } = {}
local lastSwat: { [Player]: number } = {}
local lastMove: { [Player]: number } = {}
local lockReadyAt: { [Player]: number } = {}
local revenge: { [Player]: { [Player]: number } } = {} -- [victim][raider] = until when the raider is marked

local api = {
	Notify = function(_player: Player, _text: string) end,
	TrophyIncome = function(_nest): number
		return 0
	end,
	RemoveTrophies = function(_nest) end,
	ForceDrop = function(_player: Player, _dizzySeconds: number) end,
	Knockback = function(_player: Player, _from: Vector3) end,
	RaidAlert = function(_player: Player, _nestPosition: Vector3) end,
	CarriesTrophyOf = function(_player: Player, _nest): boolean
		return false
	end,
	MoveTrophies = function(_from, _to) end,
	KnockLoose = function(_nest) end,
	RevengeMark = function(_victim: Player, _raider: Player, _seconds: number) end,
	UnderdogBonus = function(_raider: Player, _owner: Player, _value: number): number
		return 0
	end,
	OnRaided = function(_victim: Player, _thieves: { Player }, _value: number): number
		return 0 -- RaidFairness: repeat-raid timers and insurance; returns the insurance paid
	end,
}

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	-- fwjelaa-ignore: findfirstchild-chain (returned with a type cast, not indexed; callers nil-check it)
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Seconds of shield left, from joining (or moving in without a nest) or from the last raid.
local function protectedFor(nest, now: number): number
	return math.max(0, nest.ProtectedUntil - now, nest.RaidShieldUntil - now)
end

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

local function updateSign(nest, now: number)
	if not nest.Owner then
		nest.Sign.Text = string.format("%s\nFree nest spot\nx%.3g income", nest.Name, nest.Multiplier)
		nest.Sign.TextColor3 = Color3.fromRGB(200, 200, 200)
		return
	end
	local text = string.format(
		"%s: %s's nest\nNest Value %.1f Crumbs/s (x%.3g)",
		nest.Name,
		nest.Owner.DisplayName,
		valueOf(nest),
		nest.Multiplier
	)
	local shield = protectedFor(nest, now)
	local locked = math.max(0, nest.LockedUntil - now)
	if locked > 0 then
		text ..= string.format("\nLOCKED %ds", math.ceil(locked))
	elseif shield > 0 then
		text ..= string.format("\nSHIELD %ds", math.ceil(shield))
	end
	nest.Sign.Text = text
	nest.Sign.TextColor3 = if locked > 0
		then Color3.fromRGB(255, 200, 90)
		elseif shield > 0 then Color3.fromRGB(140, 210, 255)
		else Color3.new(1, 1, 1)
	nest.Bubble.Transparency = if locked > 0 then 0.7 else 1
end

local function setOwner(nest, player: Player?)
	nest.Owner = player
	nest.Part.Color = if player then OWNED_COLOR else EMPTY_COLOR
	nest.MovePrompt.Enabled = player == nil -- only free spots can be moved into
	nest.IncomeCarry = 0
	nest.Part:SetAttribute("OwnerId", if player then player.UserId else nil) -- for the minimap
	if player then
		byPlayer[player] = nest
	end
	updateSign(nest, os.clock())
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
	part:SetAttribute("NestIndex", index) -- picks the owner colour on the minimap
	CollectionService:AddTag(part, "FlockHeistNest")
	part.Parent = folder

	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(240, 90)
	gui.StudsOffset = Vector3.new(0, 7, 0)
	gui.MaxDistance = 200
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui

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
		Sign = label,
		MovePrompt = prompt,
		Bubble = bubble,
		Top = top + Vector3.new(0, NEST_SIZE.Y, 0),
		Owner = nil :: Player?,
		ProtectedUntil = 0, -- join shield (also after moving in without a nest)
		RaidShieldUntil = 0, -- post-raid shield; a revenge steal ignores it
		LockedUntil = 0, -- the owner's Lock button; moves with the owner
		Slots = {}, -- [slot index] = true while a trophy sits there
		LastAlert = -math.huge,
		IncomeCarry = 0, -- fractional Crumbs not yet paid
	}
	table.insert(nests, nest)
	prompt.Triggered:Connect(function(player)
		move(player, nest)
	end)
	updateSign(nest, os.clock())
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
		api.Notify(player, "All nests are taken. Fly to a free one when it opens up.")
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
		api.Notify(player, string.format("You can move your nest again in %ds.", math.ceil(wait)))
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
	api.Notify(player, string.format("Your nest moved to the %s (x%.3g income).", nest.Name, nest.Multiplier))
end

-- The player left: their nest and the trophies on it leave with them.
-- Called by DataService after it has saved, so the trophies are in the save first.
local function release(player: Player)
	local nest = byPlayer[player]
	byPlayer[player] = nil
	lastSwat[player] = nil
	lastMove[player] = nil
	lockReadyAt[player] = nil
	revenge[player] = nil
	if not nest then
		return
	end
	api.RemoveTrophies(nest) -- trophies resting on a nest leave with its owner
	nest.Slots = {}
	setOwner(nest, nil)
end

-- Public API ---------------------------------------------------------------

NestService.release = release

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
	for _, player in Players:GetPlayers() do
		player:SetAttribute("LockedUntil", nil)
		player:SetAttribute("LockReadyAt", nil)
	end
end

-- Has `avenger` got a live revenge mark on `raider`?
function NestService.hasRevenge(avenger: Player, raider: Player): boolean
	return hasRevenge(avenger, raider, os.clock())
end

-- The player's Nest Value (income per second), or 0 without a nest.
function NestService.nestValue(player: Player): number
	local nest = byPlayer[player]
	return if nest then valueOf(nest) else 0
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

-- Can `player` lift a resting trophy off this nest? Returns ok and the shield seconds left.
-- Can `player` grab a trophy of this nest that nobody is carrying?
-- A lock covers every such trophy; a shield only covers the ones resting on the nest.
-- Returns ok, seconds left and the reason ("locked" or "shielded").
function NestService.canRaid(player: Player, nest, resting: boolean): (boolean, number, string?)
	if nest.Owner == player then
		return true, 0, nil
	end
	local now = os.clock()
	local locked = nest.LockedUntil - now
	if locked > 0 then
		return false, locked, "locked"
	end
	if resting then
		local joinShield = nest.ProtectedUntil - now
		if joinShield > 0 then
			return false, joinShield, "shielded"
		end
		-- Revenge: the raider's post-raid shield does not apply to the bird they robbed.
		local raidShield = nest.RaidShieldUntil - now
		if raidShield > 0 and not hasRevenge(player, nest.Owner, now) then
			return false, raidShield, "shielded"
		end
	end
	return true, 0, nil
end

-- The owner pressed Lock: seal the nest for DurationSeconds, then recharge for RechargeSeconds.
-- Anyone carrying one of its trophies right now is knocked loose.
function NestService.lock(player: Player)
	local nest = byPlayer[player]
	if not nest then
		return
	end
	local tuning = Config.Lock
	local now = os.clock()
	local wait = (lockReadyAt[player] or -math.huge) - now
	if wait > 0 then
		api.Notify(player, string.format("Lock recharging: %ds.", math.ceil(wait)))
		return
	end
	nest.LockedUntil = now + tuning.DurationSeconds
	lockReadyAt[player] = nest.LockedUntil + tuning.RechargeSeconds
	-- The HUD counts down in server time.
	local serverNow = Workspace:GetServerTimeNow()
	player:SetAttribute("LockedUntil", serverNow + tuning.DurationSeconds)
	player:SetAttribute("LockReadyAt", serverNow + tuning.DurationSeconds + tuning.RechargeSeconds)
	api.KnockLoose(nest)
	Sfx.play("Upgrade", nest.Part)
	updateSign(nest, now)
end

-- Someone lifted a trophy off this nest: tell the owner, at most once per AlertCooldown.
function NestService.onRaidStarted(nest, thief: Player)
	local owner = nest.Owner
	local now = os.clock()
	if not owner or owner == thief or now - nest.LastAlert < Config.Raid.AlertCooldown then
		return
	end
	nest.LastAlert = now
	api.Notify(owner, "Your nest is being raided!")
	api.RaidAlert(owner, nest.Top)
end

-- A trophy from this nest was banked in someone else's nest: shield it for a while.
-- `value` is the stolen trophy's Value (rarity included).
-- Pays revenge and underdog bonuses (one toast per thief, so neither hides the other),
-- then marks the thieves for the victim.
function NestService.onRaided(nest, thieves: { Player }, value: number)
	local now = os.clock()
	local victim = nest.Owner
	nest.RaidShieldUntil = now + Config.Raid.RaidProtectSeconds
	local tuning = Config.Revenge
	for _, thief in thieves do
		if victim and thief ~= victim then
			local total, title = 0, ""
			if hasRevenge(thief, victim, now) then
				total += math.floor(value * tuning.BonusMultiplier)
				title ..= string.format("REVENGE on %s! ", victim.DisplayName)
			end
			local underdog = api.UnderdogBonus(thief, victim, value)
			if underdog > 0 then
				total += underdog
				title ..= "UNDERDOG! "
			end
			if total > 0 then
				addCrumbs(thief, total)
				api.Notify(thief, string.format("%s+%d bonus Crumbs", title, total))
			end
		end
	end
	if victim and thieves[1] then
		local insurance = api.OnRaided(victim, thieves, value)
		api.Notify(
			victim,
			string.format("%s raided you! Insurance +%d Crumbs. Steal back for a revenge bonus", thieves[1].DisplayName, insurance)
		)
		revenge[victim] = revenge[victim] or {}
		for _, thief in thieves do
			if thief ~= victim then
				revenge[victim][thief] = now + tuning.Seconds
				api.RevengeMark(victim, thief, tuning.Seconds)
			end
		end
	end
	updateSign(nest, now)
end

-- The owner pressed Swat. Picks the nearest intruder within SwatRange and winds up.
function NestService.requestSwat(owner: Player)
	local nest = byPlayer[owner]
	local ownerRoot = getRoot(owner)
	local tuning = Config.Raid
	local now = os.clock()
	if not nest or not ownerRoot or now - (lastSwat[owner] or -math.huge) < tuning.SwatCooldown then
		return
	end
	local target, targetDistance = nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = player ~= owner and getRoot(player)
		if root then
			local distance = (root.Position - ownerRoot.Position).Magnitude
			local intruder = (root.Position - nest.Top).Magnitude <= tuning.GuardRadius or api.CarriesTrophyOf(player, nest)
			if intruder and distance <= tuning.SwatRange and distance < targetDistance then
				target, targetDistance = player, distance
			end
		end
	end
	if not target then
		return
	end
	lastSwat[owner] = now

	-- The tell: "SWAT!" over the owner's head for the wind-up.
	local head = owner.Character and owner.Character:FindFirstChild("Head")
	if head then
		local bubble = Instance.new("BillboardGui")
		bubble.Size = UDim2.fromOffset(120, 36)
		bubble.StudsOffset = Vector3.new(0, 3, 0)
		bubble.AlwaysOnTop = true
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.Font = Enum.Font.GothamBlack
		text.TextColor3 = Color3.fromRGB(255, 160, 80)
		text.TextStrokeTransparency = 0.2
		text.Text = "SWAT!"
		text.Parent = bubble
		bubble.Parent = head
		task.delay(tuning.SwatWindupSeconds, function()
			bubble:Destroy()
		end)
	end

	task.delay(tuning.SwatWindupSeconds, function()
		local fromRoot = getRoot(owner)
		local targetRoot = getRoot(target)
		if fromRoot and targetRoot and (targetRoot.Position - fromRoot.Position).Magnitude <= tuning.SwatRange then
			Sfx.play("SwatHit", fromRoot)
			api.ForceDrop(target, tuning.DizzySeconds)
			api.Knockback(target, fromRoot.Position)
			Sfx.play("Dizzy", targetRoot)
			api.Notify(target, string.format("%s swatted you off their nest!", owner.DisplayName))
		elseif fromRoot then
			Sfx.play("SwatMiss", fromRoot)
		end
	end)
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

	Players.PlayerAdded:Connect(assign)
	for _, player in Players:GetPlayers() do
		assign(player)
	end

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
				nest.IncomeCarry += valueOf(nest) * elapsed
				local whole = math.floor(nest.IncomeCarry)
				if whole > 0 then
					nest.IncomeCarry -= whole
					addCrumbs(owner, whole)
				end
			end
			updateSign(nest, now)
		end
	end)
end

return NestService
