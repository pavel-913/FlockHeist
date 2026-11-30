--!nonstrict
-- RaidFairness (raid experiment): who may raid whom, and what a raid pays on top.
--
--   Nest Value    the nest's income per second. Shown on its sign.
--   Raid Rating   hidden: the higher of the peak Nest Value in the last Config.Raid.RatingWindowDays
--                 and a floor of StatFloorPerLevel x total stat levels. Exposed as the "RaidRating"
--                 player attribute for debugging; the client reads it only to label trophy prompts.
--   Bands         you can't grab trophies from an owner rated below TooSmallRatio x yours.
--                 Banking a trophy from an owner rated above UnderdogRatio x yours pays an underdog bonus.
--   Repeat raids  a raider may bank one trophy per victim every SameVictimCooldownSeconds, unless
--                 they are taking revenge on that victim.
--   Insurance     the victim gets InsuranceShare of a stolen trophy's Value when it is banked.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local RaidFairness = {}

local SECONDS_PER_DAY = 86400

local peaks: { [Player]: { Value: number, Time: number } } = {} -- Time is os.time(), so it survives saving
local lastRaid: { [Player]: { [number]: number } } = {} -- [raider][victim UserId] = os.clock() of the last banked raid

local api = {
	NestValue = function(_player: Player): number
		return 0
	end,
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
	return if last then math.max(0, last + Config.Raid.SameVictimCooldownSeconds - os.clock()) else 0
end

local function statLevels(player: Player): number
	local total = 0
	for _, stat in Config.Stats.Order do
		total += player:GetAttribute(stat .. "Level") or 1
	end
	return total
end

local function ratingOf(player: Player): number
	return player:GetAttribute("RaidRating") or 0
end

local function refresh(player: Player)
	local tuning = Config.Raid
	local value = api.NestValue(player)
	local now = os.time()
	local peak = peaks[player]
	-- shortcut: one saved peak, not a rolling 7-day maximum. When it expires the rating drops straight
	-- to today's Nest Value instead of the best of the last 7 days; keep daily peaks if that feels unfair.
	if not peak or value >= peak.Value or now - peak.Time > tuning.RatingWindowDays * SECONDS_PER_DAY then
		peak = { Value = value, Time = now }
		peaks[player] = peak
	end
	player:SetAttribute("NestValue", value)
	player:SetAttribute("RaidRating", math.max(peak.Value, tuning.StatFloorPerLevel * statLevels(player)))
end

-- May `raider` grab a trophy belonging to `owner`? Returns ok and, if not, the reason to show.
function RaidFairness.check(raider: Player, owner: Player): (boolean, string?)
	if raider == owner then
		return true, nil
	end
	if ratingOf(owner) < ratingOf(raider) * Config.Raid.TooSmallRatio then
		return false, "Too small to bother"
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
	local serverUntil = Workspace:GetServerTimeNow() + Config.Raid.SameVictimCooldownSeconds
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

-- Crumbs `raider` earns on top for banking a trophy worth `value` from a much stronger `owner`.
function RaidFairness.underdogBonus(raider: Player, owner: Player, value: number): number
	local tuning = Config.Raid
	if ratingOf(owner) > ratingOf(raider) * tuning.UnderdogRatio then
		return math.floor(value * tuning.UnderdogBonus)
	end
	return 0
end

-- For saving and loading the peak Nest Value: { Value, Time }.
function RaidFairness.getPeak(player: Player)
	return peaks[player]
end

function RaidFairness.setPeak(player: Player, peak)
	if type(peak) == "table" and tonumber(peak.Value) and tonumber(peak.Time) then
		peaks[player] = { Value = tonumber(peak.Value), Time = tonumber(peak.Time) }
		refresh(player)
	end
end

function RaidFairness.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				refresh(player)
			end
			for player in peaks do
				if player.Parent ~= Players then
					peaks[player] = nil -- left; DataService already saved it in PlayerRemoving
					lastRaid[player] = nil
				end
			end
			task.wait(Config.Raid.RatingTickSeconds)
		end
	end)
end

return RaidFairness
