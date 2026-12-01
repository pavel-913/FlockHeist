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
--   Alert     the owner's Lock turns red and a pointer shows their nest when someone lifts a trophy off it
--             (the red "stolen" banner comes from CargoService's TrophyTaken).
--   Defend    the owner pecks raiders (CombatService) with a longer reach near their nest.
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
local UIStyle = require(sharedFolder:WaitForChild("UIStyle")) -- the nest signs use the HUD look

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

local api = {
	Notify = function(_player: Player, _text: string) end,
	TrophyIncome = function(_nest): number
		return 0
	end,
	RemoveTrophies = function(_nest) end,
	RaidAlert = function(_player: Player, _nestPosition: Vector3) end,
	MoveTrophies = function(_from, _to) end,
	KnockLoose = function(_nest) end,
	RevengeMark = function(_victim: Player, _raider: Player, _seconds: number) end,
	OnRaided = function(_victim: Player, _thieves: { Player }, _value: number): number
		return 0 -- RaidFairness: repeat-raid timers and insurance; returns the insurance paid
	end,
}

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

-- Server time (rounded, so the attribute only replicates when it really changes) for an os.clock() time.
local function serverTime(clockTime: number, now: number): number?
	if clockTime <= now then
		return nil
	end
	return math.round((Workspace:GetServerTimeNow() + clockTime - now) * 10) / 10
end

-- A one-line chip that sizes to its text, at the bottom centre of a sign.
local function smallChip(name: string, color: Color3, parent: Instance): (Frame, TextLabel)
	local frame = UIStyle.chip({ Name = name, Size = UDim2.fromOffset(0, 28), Position = UDim2.fromScale(0.5, 1), AnchorPoint = Vector2.new(0.5, 1), Parent = parent })
	frame.AutomaticSize = Enum.AutomaticSize.X
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.Parent = frame
	local label = UIStyle.label({ Name = "Text", TextSize = UIStyle.TextSize.Body, Color = color, Size = UDim2.fromScale(0, 1), Parent = frame })
	label.AutomaticSize = Enum.AutomaticSize.X
	return frame, label
end

local function updateSign(nest, now: number)
	local sign = nest.Sign
	-- The client's raid label reads these to say "Locked for 12s" and hide Grab (spec 4.2).
	nest.Part:SetAttribute("LockedUntil", serverTime(nest.LockedUntil, now))
	nest.Part:SetAttribute("JoinShieldUntil", serverTime(nest.ProtectedUntil, now))
	nest.Part:SetAttribute("RaidShieldUntil", serverTime(nest.RaidShieldUntil, now))
	-- A free spot is one small chip; an owned nest has the full sign. The owner's client swaps the full sign
	-- for the one-line Compact chip when they are close (FlightClient), so it never sits on their bird.
	sign.Free.Visible = nest.Owner == nil
	sign.Chip.Visible = nest.Owner ~= nil
	if not nest.Owner then
		sign.FreeText.Text = string.format("Free spot x%.3g", nest.Multiplier)
		nest.Bubble.Transparency = 1
		return
	end
	sign.Title.Text = string.format("%s's nest", nest.Owner.DisplayName)
	sign.Line.Text = string.format("+%.1f Crumbs/s  (%s x%.3g)", valueOf(nest), nest.Name, nest.Multiplier)
	sign.CompactText.Text = string.format("%s's nest  +%.1f/s", nest.Owner.DisplayName, valueOf(nest))
	local shield = protectedFor(nest, now)
	local locked = math.max(0, nest.LockedUntil - now)
	sign.Status.Visible = locked > 0 or shield > 0
	sign.Chip.Size = UDim2.new(1, 0, 0, if sign.Status.Visible then 78 else 58)
	if locked > 0 then
		sign.Status.Text = string.format("Locked for %ds", math.ceil(locked))
		sign.Status.TextColor3 = UIStyle.Colors.Yellow
	elseif shield > 0 then
		sign.Status.Text = string.format("Protected for %ds", math.ceil(shield))
		sign.Status.TextColor3 = UIStyle.Colors.Blue
	end
	sign.Icon.Image = if locked > 0 then UIStyle.Icons.Lock elseif shield > 0 then UIStyle.Icons.Shield else UIStyle.Icons.House
	nest.Bubble.Transparency = if locked > 0 then 0.7 else 1
end

local function setOwner(nest, player: Player?)
	nest.Owner = player
	nest.Part.Color = if player then OWNED_COLOR else EMPTY_COLOR
	nest.MovePrompt.Enabled = player == nil -- only free spots can be moved into
	nest.IncomeCarry = 0
	nest.Part:SetAttribute("OwnerId", if player then player.UserId else nil) -- for the minimap
	if player then
		player:SetAttribute("LockOff", (allLocksOff or lockOff[player]) ~= nil or nil) -- joining during Golden Hour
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

	-- The sign: UIStyle chips. Its bottom edge sits Config.Raid.SignHeight above the nest, clear of a bird
	-- standing there (SizeOffset lifts the gui by half its height), and it shows within SignDistance only.
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(230, 78)
	gui.SizeOffset = Vector2.new(0, 0.5)
	gui.StudsOffset = Vector3.new(0, NEST_SIZE.Y / 2 + Config.Raid.SignHeight, 0)
	gui.MaxDistance = Config.Raid.SignDistance
	gui.Parent = part
	local chip = UIStyle.chip({ Name = "Chip", Size = UDim2.new(1, 0, 0, 58), Position = UDim2.fromScale(0, 1), AnchorPoint = Vector2.new(0, 1), Parent = gui })
	local free, freeText = smallChip("Free", UIStyle.Colors.Grey, gui)
	local compact, compactText = smallChip("Compact", UIStyle.Colors.White, gui)
	compact.Visible = false
	local sign = {
		Chip = chip,
		Free = free,
		FreeText = freeText,
		Compact = compact,
		CompactText = compactText,
		Icon = UIStyle.icon({ Image = UIStyle.Icons.House, Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(8, 6), Parent = chip }),
		Title = UIStyle.label({ Name = "Title", TextSize = UIStyle.TextSize.Label, Color = UIStyle.Colors.White, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -48, 0, 26), Position = UDim2.fromOffset(40, 6), Parent = chip }),
		Line = UIStyle.label({ Name = "Line", TextSize = UIStyle.TextSize.Body, Color = UIStyle.Colors.Green, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 34), Parent = chip }),
		Status = UIStyle.label({ Name = "Status", TextSize = UIStyle.TextSize.Body, Color = UIStyle.Colors.Yellow, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 54), Parent = chip, Visible = false }),
	}
	sign.Title.TextTruncate = Enum.TextTruncate.AtEnd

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
		Sign = sign,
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
			if allLocksOff or lockOff[owner] then
				nest.LockedUntil = 0
				owner:SetAttribute("LockedUntil", nil)
			end
			owner:SetAttribute("LockOff", (allLocksOff or lockOff[owner]) ~= nil or nil)
			updateSign(nest, os.clock())
		end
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
	updateSign(nest, os.clock())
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
	local off = allLocksOff or lockOff[player]
	if off then
		api.Notify(player, off)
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
	api.RaidAlert(owner, nest.Top) -- the red "stolen" banner comes from the TrophyTaken remote (CargoService)
end

-- A trophy from this nest was banked in someone else's nest: shield it for a while.
-- `value` is the stolen trophy's Value (rarity included).
-- Pays the revenge bonus, then marks the thieves for the victim.
function NestService.onRaided(nest, thieves: { Player }, value: number)
	local now = os.clock()
	local victim = nest.Owner
	nest.RaidShieldUntil = now + Config.Raid.RaidProtectSeconds
	local tuning = Config.Revenge
	for _, thief in thieves do
		if victim and thief ~= victim then
			if hasRevenge(thief, victim, now) then
				local bonus = math.floor(value * tuning.BonusMultiplier)
				addCrumbs(thief, bonus)
				api.Notify(thief, string.format("REVENGE on %s! +%d bonus Crumbs", victim.DisplayName, bonus))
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
				owner:SetAttribute("Income", valueOf(nest)) -- Crumbs per second, for the HUD's score chip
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
