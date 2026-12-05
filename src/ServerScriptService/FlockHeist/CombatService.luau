--!nonstrict
-- CombatService (match experiment): the peck, bird against bird.
--
--   Peck   R or the Peck button, anywhere. The server checks the cooldown, flashes the bird for
--          WindupSeconds (its own client leans it back and then dashes it forward), then hits every
--          other bird within HitRange of the beak (DefenderRange near the pecker's own nest).
--   Hit    a bird carrying loot drops it (Grip never applies), is dizzy for DizzySeconds and knocked
--          back a little; the pecker grabs the loot at once if their claws are free. A bird carrying
--          nothing is only knocked back. A bird inside their join shield is never hit.
--   Miss   "whiff" over the pecker's head.
--   Streak StreakBanks banks inside StreakWindowSeconds, unbroken by a peck or a human swat: "On a roll"
--          (OnRoll attribute, a glow, +RollBonus on each bank). Pecking a bird on a roll pays ShutdownBonus.
--   Bounty landing a peck on the crown holder pays LeaderPeckBounty; banking a trophy stolen from the
--          crown holder's nest pays LeaderRaidBonus of its Value.
--          Peck bounties (shutdown, leader) pay once per pecker-victim pair every BountyPairCooldown.
--   Shield pecking ends the pecker's own join shield ("Shield dropped.").
-- All numbers in Config.Combat. The client mirrors the cooldown from the PeckReadyAt attribute.

local Birds = require(script.Parent:WaitForChild("Birds"))
local PowerService = require(script.Parent:WaitForChild("PowerService"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))

local CombatService = {}

local readyAt: { [Player]: number } = {} -- os.clock() when each bird may peck again
local bankTimes: { [Player]: { number } } = {} -- os.clock() of each recent bank, for streaks
local onRoll: { [Player]: boolean } = {}
local bountyPaidAt: { [Player]: { [number]: number } } = {} -- [pecker][victim UserId] = os.clock() of the last bounty paid
local targets: { [BasePart]: (Player) -> () } = {} -- NPCs a peck can hit (the exterminator)

local api = {
	NestOf = function(_player: Player)
		return nil
	end,
	Snatch = function(_victim: Player, _pecker: Player, _dizzySeconds: number): (string?, boolean)
		return nil, false
	end,
	Knockback = function(_player: Player, _from: Vector3, _scale: number) end,
	Notify = function(_player: Player, _text: string) end,
	Feed = function(_text: string) end,
	IsLeader = function(_player: Player): boolean
		return false
	end,
	DropShield = function(_player: Player): boolean
		return false
	end,
	OnPeckHit = function(_pecker: Player) end, -- for the Top Pecker award
	KnockHat = function(_victim: Player) end, -- HatService.knock: a landed peck knocks off the top hat
	MovePigeon = function(_from: Player, _to: Player): boolean -- Thief "Pickpocket"
		return false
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

local function bubble(head: BasePart?, text: string, color: Color3, seconds: number)
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(120, 36)
	gui.StudsOffset = Vector3.new(0, 3, 0)
	gui.AlwaysOnTop = false -- nothing shows through walls but the threat icon and the own-nest pointer
	gui.MaxDistance = Config.Labels.EffectDistance
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = text
	label.Parent = gui
	gui.Parent = head
	task.delay(seconds, function()
		gui:Destroy()
	end)
end

-- Inside the 60 s join shield (Config.Raid.JoinProtectSeconds): pecks pass through.
local function joinShielded(player: Player): boolean
	local nest = api.NestOf(player)
	return nest ~= nil and nest.ProtectedUntil > os.clock()
end

local function reachOf(pecker: Player, root: BasePart): number
	local tuning = Config.Combat
	local nest = api.NestOf(pecker)
	if nest and (root.Position - nest.Top).Magnitude <= tuning.DefenderRadius then
		return tuning.DefenderRange + (Config.skill(pecker, "Guardian2") or 0)
	end
	return tuning.HitRange
end

-- Where the beak is: in front of the root, on the level (the bird's lean must not aim it at the ground).
local function beakOf(root: BasePart): Vector3
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	return root.Position + flat * Config.Combat.BeakOffset
end

local function addCrumbs(player: Player, amount: number)
	local stats = player:FindFirstChild("leaderstats")
	local crumbs = stats and stats:FindFirstChild("Crumbs")
	if crumbs then
		crumbs.Value += amount
	end
end

-- Streaks ------------------------------------------------------------------

-- The "On a roll" glow: a Highlight on the character, put back after a respawn.
local function setGlow(player: Player, on: boolean)
	local character = player.Character
	local glow = character and character:FindFirstChild("RollGlow")
	if on and character and not glow then
		glow = Instance.new("Highlight")
		glow.Name = "RollGlow"
		glow.FillColor = Color3.fromRGB(255, 170, 40)
		glow.FillTransparency = 0.7
		glow.OutlineColor = Color3.fromRGB(255, 220, 90)
		glow.Parent = character
	elseif not on and glow then
		glow:Destroy()
	end
end

-- Pecked or swatted: the bank count starts again and any roll ends. Returns true if a roll ended.
local function breakStreak(player: Player): boolean
	bankTimes[player] = nil
	if not onRoll[player] then
		return false
	end
	onRoll[player] = nil
	player:SetAttribute("OnRoll", nil)
	setGlow(player, false)
	return true
end

local function hit(pecker: Player, victim: Player, from: Vector3)
	local tuning = Config.Combat
	if PowerService.absorb(victim) then
		api.Notify(pecker, "Popped their bubble!") -- the peck's cooldown is spent all the same
		return
	end
	api.OnPeckHit(pecker)
	api.KnockHat(victim)
	-- Bounties (shutdown, leader) pay once per pecker-victim pair every BountyPairCooldown; the peck itself always works.
	local paid = bountyPaidAt[pecker] or {}
	bountyPaidAt[pecker] = paid
	local bountyReady = os.clock() - (paid[victim.UserId] or -math.huge) >= tuning.BountyPairCooldown
	local bountyDue = false
	if breakStreak(victim) then
		bountyDue = true
		if bountyReady then
			addCrumbs(pecker, tuning.ShutdownBonus)
			api.Notify(pecker, string.format("Shutdown! +%d Crumbs", tuning.ShutdownBonus))
			api.Feed(string.format("%s shut down %s's roll! +%d", pecker.DisplayName, victim.DisplayName, tuning.ShutdownBonus))
		else
			api.Feed(string.format("%s shut down %s's roll!", pecker.DisplayName, victim.DisplayName))
		end
	end
	if api.IsLeader(victim) then
		bountyDue = true
		if bountyReady then
			addCrumbs(pecker, tuning.LeaderPeckBounty)
			api.Notify(pecker, string.format("Leader bounty +%d", tuning.LeaderPeckBounty))
		end
	end
	if bountyDue then
		if bountyReady then
			paid[victim.UserId] = os.clock()
		else
			local left = math.ceil(paid[victim.UserId] + tuning.BountyPairCooldown - os.clock())
			api.Notify(pecker, string.format("No bounty for %ds", left))
		end
	end
	local victimRoot = getRoot(victim)
	local loot, grabbed = api.Snatch(victim, pecker, tuning.DizzySeconds)
	api.Knockback(victim, from, tuning.KnockbackScale)
	Sfx.play("SwatHit", victimRoot)
	bubble(victim.Character and victim.Character:FindFirstChild("Head"), "PECK!", Color3.fromRGB(255, 160, 80), 0.8)
	if loot then
		Sfx.play("Dizzy", victimRoot)
		api.Notify(victim, string.format("%s pecked you!", pecker.DisplayName))
		if grabbed then
			api.Notify(pecker, string.format("Snatched the %s!", string.lower(loot)))
			for _ = 1, Config.skill(pecker, "Thief5") or 0 do -- "Pickpocket": the snatch takes a pigeon too
				if api.MovePigeon(victim, pecker) then
					api.Notify(pecker, "Pickpocket! +1 pigeon", "Reward", "Bird")
				end
			end
			api.Feed(string.format("%s snatched %s's %s!", pecker.DisplayName, victim.DisplayName, loot))
		else
			api.Notify(pecker, string.format("Knocked the %s loose!", string.lower(loot)))
		end
	else
		api.Notify(victim, string.format("%s pecked you!", pecker.DisplayName))
	end
end

local function resolve(pecker: Player)
	local root = getRoot(pecker)
	if not root or not AntiCheat.verify(pecker) then -- judged where the server saw the bird move legally
		return
	end
	local beak = beakOf(root)
	local reach = reachOf(pecker, root)
	local any = false
	for _, other in Birds.all() do
		local otherRoot = other ~= pecker and getRoot(other)
		if otherRoot and (otherRoot.Position - beak).Magnitude <= reach and not joinShielded(other) then
			any = true
			hit(pecker, other, root.Position)
		end
	end
	for part, onHit in targets do
		if part.Parent and (part.Position - beak).Magnitude <= reach then
			any = true
			Sfx.play("SwatHit", part)
			onHit(pecker)
		end
	end
	if not any then
		Sfx.play("SwatMiss", root)
		bubble(pecker.Character and pecker.Character:FindFirstChild("Head"), "whiff", Color3.fromRGB(220, 220, 220), Config.Combat.WhiffSeconds)
	end
end

-- The client pressed Peck. Everything is checked here; the client only asks (and animates itself).
function CombatService.peck(pecker: Player)
	local tuning = Config.Combat
	local now = os.clock()
	local root = getRoot(pecker)
	if not root or now < (readyAt[pecker] or 0) then
		return
	end
	if (pecker:GetAttribute("DizzyUntil") or 0) > Workspace:GetServerTimeNow() then
		return
	end
	local cooldown = tuning.CooldownSeconds - (Config.skill(pecker, "Thief2") or 0)
	readyAt[pecker] = now + cooldown
	pecker:SetAttribute("PeckReadyAt", Workspace:GetServerTimeNow() + cooldown)
	if api.DropShield(pecker) then
		api.Notify(pecker, "Shield dropped.") -- attacking ends your own protection
	end

	-- The tell: a flash everyone can see for the wind-up.
	local flash = Instance.new("Highlight")
	flash.FillColor = Color3.new(1, 1, 1)
	flash.FillTransparency = 0.4
	flash.OutlineColor = Color3.fromRGB(255, 200, 80)
	flash.Parent = pecker.Character
	task.delay(tuning.WindupSeconds, function()
		flash:Destroy()
	end)

	-- Resolve after the wind-up and the dash, on the server's view of where everyone is.
	task.delay(tuning.WindupSeconds + tuning.DashSeconds, function()
		if pecker.Parent then
			resolve(pecker)
		end
	end)
end

-- Fresh loot banked, paying `value` to each carrier. A bird on a roll gets RollBonus on top;
-- StreakBanks banks inside StreakWindowSeconds start a roll. Chick mode passes the item's `payouts`
-- (paid when the chick swallows it): the bonus joins them, fixed at banking, instead of paying now.
function CombatService.onBanked(carriers: { Player }, value: number, payouts: { [Player]: number }?)
	local tuning = Config.Combat
	local now = os.clock()
	for _, player in carriers do
		if onRoll[player] then
			local bonus = math.floor(value * tuning.RollBonus + 0.5)
			if bonus > 0 and payouts then
				payouts[player] = (payouts[player] or 0) + bonus
				api.Notify(player, string.format(tuning.RollChickText, bonus))
			elseif bonus > 0 then
				addCrumbs(player, bonus)
				api.Notify(player, string.format("On a roll! +%d", bonus))
			end
		else
			local times = bankTimes[player] or {}
			bankTimes[player] = times
			table.insert(times, now)
			while times[1] and now - times[1] > tuning.StreakWindowSeconds do
				table.remove(times, 1)
			end
			if #times >= tuning.StreakBanks then
				onRoll[player] = true
				player:SetAttribute("OnRoll", true)
				setGlow(player, true)
				api.Notify(player, string.format("On a roll! +%d%% per bank", tuning.RollBonus * 100))
				api.Feed(string.format("%s is on a roll!", player.DisplayName))
			end
		end
	end
end

-- A trophy from `victim`'s nest was banked by `thieves`. If the victim wears the crown at that moment,
-- each thief gets LeaderRaidBonus of the trophy's Value on top.
function CombatService.onRaided(victim: Player, thieves: { Player }, value: number)
	if not api.IsLeader(victim) then
		return
	end
	local bonus = math.floor(value * Config.Combat.LeaderRaidBonus + 0.5)
	for _, thief in thieves do
		if thief ~= victim and bonus > 0 then
			addCrumbs(thief, bonus)
			api.Notify(thief, string.format("Leader bounty +%d", bonus))
		end
	end
end

-- An NPC birds can peck (Pest Control's exterminator). `onHit(pecker)` runs on every peck that reaches it.
function CombatService.addTarget(part: BasePart, onHit: (Player) -> ())
	targets[part] = onHit
end

function CombatService.removeTarget(part: BasePart)
	targets[part] = nil
end

-- A human swatted this bird: the streak breaks (no shutdown bonus; humans don't collect).
function CombatService.onSwatted(player: Player)
	breakStreak(player)
end

-- A new match: nobody is on a roll, and every bounty timer is gone.
function CombatService.resetForMatch()
	table.clear(bountyPaidAt)
	for _, player in Birds.all() do
		breakStreak(player)
	end
end

function CombatService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	local function track(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(function()
				setGlow(player, onRoll[player] == true)
			end)
		end)
	end
	Birds.onAdded(track)
	Birds.onRemoving(function(player)
		readyAt[player] = nil
		bankTimes[player] = nil
		onRoll[player] = nil
		bountyPaidAt[player] = nil
	end)
end

return CombatService
