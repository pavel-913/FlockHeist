--!nonstrict
-- RareService (raid experiment): announced rare spawns.
--
-- When MatchTimeline says so (Config.Timeline), a one-off Golden or Rainbow copy of a food spot's
-- loot appears beside it, with a server-wide announcement; it shows as a star on everyone's minimap.
-- The rarity multiplies the payout when banked and the income as a trophy, and it stays with the
-- trophy through raids. CargoService owns the cargo; this module picks the spot and announces it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local RareService = {}

local api = {
	SpawnRare = function(_entry, _rarity: string): Vector3?
		return nil
	end,
	NotifyAll = function(_text: string, _kind: string?, _icon: string?) end,
}

local function rollRarity(): string
	return if math.random() < Config.Rare.GoldenChance then "Golden" else "Rainbow"
end

-- Spawns one rare now and announces it. Returns where it appeared.
local spawns = {}

function RareService.spawnNow()
	local spots, rareSpots = {}, {}
	for _, entry in spawns do
		if entry.Place then -- only fixed food spots, not snackers' hands
			table.insert(spots, entry)
			if entry.RareSpot then -- map Loot attachments marked RareSpot (the plaza blankets)
				table.insert(rareSpots, entry)
			end
		end
	end
	if #rareSpots > 0 then
		spots = rareSpots
	end
	local entry = spots[math.random(#spots)]
	local rarity = rollRarity()
	local position = api.SpawnRare(entry, rarity)
	if not position then
		return nil
	end
	local name = string.upper(Config.getLoot(entry.Id).Name)
	api.NotifyAll(string.format("RARE SPAWN! %s %s at %s!", Config.Rare.Kinds[rarity].Label, string.lower(name), entry.Place), "Reward", "Star")
	return position
end

function RareService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	spawns = options.Layout.LootSpawns
end

return RareService
