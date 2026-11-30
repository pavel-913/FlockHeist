--!nonstrict
-- RaidFairness (raid and match experiments): limits on raiding the same bird, and what a raid pays the victim.
--
--   Repeat raids  a raider may bank one trophy per victim every Config.Match.RepeatRaidSeconds, unless
--                 they are taking revenge on that victim. Cleared at the start of every match.
--   Insurance     the victim gets Config.Raid.InsuranceShare of a stolen trophy's Value when it is banked.
--
-- Raid Rating and its bands were dropped in match mode: matches reset everyone (see Decisions).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local RaidFairness = {}

local lastRaid: { [Player]: { [number]: number } } = {} -- [raider][victim UserId] = os.clock() of the last banked raid

local api = {
	HasRevenge = function(_avenger: Player, _raider: Player): boolean
		return false
	end,
}

local function addCrumbs(player: Player, amount: number)
	local stats = player:FindFirstChild("leaderstats")
	local crumbs = stats and stats:FindFirstChild("Crumbs")
	if crumbs then
		crumbs.Value += amount
	end
end

-- Seconds until `raider` may bank another trophy from `victim` (0 if they may now).
local function cooldownLeft(raider: Player, victim: Player): number
	local last = lastRaid[raider] and lastRaid[raider][victim.UserId]
	return if last then math.max(0, last + Config.Match.RepeatRaidSeconds - os.clock()) else 0
end

-- May `raider` grab a trophy belonging to `owner`? Returns ok and, if not, the reason to show.
function RaidFairness.check(raider: Player, owner: Player): (boolean, string?)
	if raider == owner then
		return true, nil
	end
	local left = math.ceil(cooldownLeft(raider, owner))
	if left > 0 and not api.HasRevenge(raider, owner) then
		return false, string.format("You raided %s recently. Again in %d:%02d", owner.DisplayName, left // 60, left % 60)
	end
	return true, nil
end

-- `thieves` banked a trophy worth `value` from `victim`: start their repeat-raid timers and pay the
-- victim's insurance. Returns the insurance paid, for the victim's toast.
function RaidFairness.onRaided(victim: Player, thieves: { Player }, value: number): number
	local serverUntil = Workspace:GetServerTimeNow() + Config.Match.RepeatRaidSeconds
	for _, thief in thieves do
		if thief ~= victim then
			lastRaid[thief] = lastRaid[thief] or {}
			lastRaid[thief][victim.UserId] = os.clock()
			thief:SetAttribute(Config.raidCooldownAttribute(victim.UserId), serverUntil) -- for the prompt label
		end
	end
	local insurance = math.floor(value * Config.Raid.InsuranceShare)
	addCrumbs(victim, insurance)
	return insurance
end

-- A new match: every repeat-raid timer is gone, and so are the prompt-label attributes.
function RaidFairness.resetForMatch()
	table.clear(lastRaid)
	for _, player in Players:GetPlayers() do
		for name in player:GetAttributes() do
			if string.sub(name, 1, 13) == "RaidCooldown_" then
				player:SetAttribute(name, nil)
			end
		end
	end
end

function RaidFairness.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRaid[player] = nil
	end)
end

return RaidFairness
