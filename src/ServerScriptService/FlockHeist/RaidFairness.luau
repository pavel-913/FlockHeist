--!nonstrict
-- RaidFairness (raid experiment): who may raid whom, and what a raid pays on top.
--
--   Nest Value    the nest's income per second. Shown on its sign.
--   Raid Rating   hidden: the higher of the peak Nest Value in the last Config.Raid.RatingWindowDays
--                 and a floor of StatFloorPerLevel x total stat levels. Exposed as the "RaidRating"
--                 player attribute for debugging; the client reads it only to label trophy prompts.
--   Bands         you can't grab trophies from an owner rated below TooSmallRatio x yours.
--                 Banking a trophy from an owner rated above UnderdogRatio x yours pays an underdog bonus.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local RaidFairness = {}

local SECONDS_PER_DAY = 86400

local peaks: { [Player]: { Value: number, Time: number } } = {} -- Time is os.time(), so it survives saving

local api = {
	NestValue = function(_player: Player): number
		return 0
	end,
}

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
	return true, nil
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
				end
			end
			task.wait(Config.Raid.RatingTickSeconds)
		end
	end)
end

return RaidFairness
