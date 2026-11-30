--!nonstrict
-- RareService (raid experiment): announced rare spawns.
--
-- Every MinIntervalSeconds to MaxIntervalSeconds a one-off Golden or Rainbow copy of a food spot's
-- loot appears beside it, with a server-wide announcement and an arrow on everyone's HUD.
-- The rarity multiplies the payout when banked and the income as a trophy, and it stays with the
-- trophy through raids. CargoService owns the cargo; this module only times and announces spawns.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local RareService = {}

local api = {
	SpawnRare = function(_entry, _rarity: string): Vector3?
		return nil
	end,
	NotifyAll = function(_text: string) end,
	ArrowAll = function(_position: Vector3) end,
}

local function rollRarity(): string
	return if math.random() < Config.Rare.GoldenChance then "Golden" else "Rainbow"
end

-- Spawns one rare now and announces it. Returns where it appeared.
function RareService.spawnNow(spawns)
	local spots = {}
	for _, entry in spawns do
		if entry.Place then -- only fixed food spots, not snackers' hands
			table.insert(spots, entry)
		end
	end
	local entry = spots[math.random(#spots)]
	local rarity = rollRarity()
	local position = api.SpawnRare(entry, rarity)
	if not position then
		return nil
	end
	local name = string.upper(Config.getLoot(entry.Id).Name)
	api.NotifyAll(string.format("A %s %s appeared at %s!", Config.Rare.Kinds[rarity].Label, name, entry.Place))
	api.ArrowAll(position)
	return position
end

function RareService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	local spawns = options.Layout.LootSpawns
	task.spawn(function()
		while true do
			local tuning = Config.Rare
			task.wait(tuning.MinIntervalSeconds + math.random() * (tuning.MaxIntervalSeconds - tuning.MinIntervalSeconds))
			if sharedFolder:GetAttribute("MatchState") == "Running" then -- none between matches
				RareService.spawnNow(spawns)
			end
		end
	end)
end

return RareService
