--!nonstrict
-- LootSpawner: random loose loot (Config.Spawns) on the map's random spawn points (Greybox's LootPoints).
--
-- Keeps Config.Spawns.Loose items out at once. When one is lifted off its point (CargoService's OnLooseTaken),
-- a replacement appears RespawnMin..RespawnMax seconds later at a random free point, never the one just used,
-- in the quarter with the fewest loose items, so no nest is luckier. The item is drawn from that quarter's
-- weights, among the items that fit the point's size. CargoService owns the cargo; this module only picks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local LootSpawner = {}

local QUARTERS = { "NW", "NE", "SE", "SW", "Centre" } -- report order

local points = {}
local occupied = {} -- [point] = true while an untaken item sits on it
local spawned = {} -- [quarter] = items spawned this match (the playtest report)
local generation = 0 -- bumped each match, so a respawn pending from the last match is dropped
local reportTo: Instance? = nil
local spawnLoose = function(_lootId: string, _point) end

local function report(): string
	local parts = {}
	for _, quarter in QUARTERS do
		table.insert(parts, string.format("%s %d", quarter, spawned[quarter] or 0))
	end
	local text = table.concat(parts, ", ")
	if reportTo then
		reportTo:SetAttribute("SpawnsByQuarter", text)
	end
	return text
end

local function looseIn(quarter: string): number
	local count = 0
	for point in occupied do
		if point.Quarter == quarter then
			count += 1
		end
	end
	return count
end

-- A weighted draw from the quarter's items that fit this point.
local function drawItem(point): string?
	local rank = Config.Spawns.SizeRank
	local pool, total = {}, 0
	for id, weight in Config.Spawns.Weights[point.Quarter] do
		local size = Config.getLoot(id).SpawnSize
		if size and rank[size] <= rank[point.Size] then
			table.insert(pool, { Id = id, Weight = weight })
			total += weight
		end
	end
	local draw = math.random() * total
	for _, item in pool do
		draw -= item.Weight
		if draw < 0 then
			return item.Id
		end
	end
	return if pool[1] then pool[#pool].Id else nil
end

local function spawnOne(exclude)
	local free = {}
	for _, point in points do
		if not occupied[point] and point ~= exclude then
			free[point.Quarter] = free[point.Quarter] or {}
			table.insert(free[point.Quarter], point)
		end
	end
	-- The quarter with the fewest loose items (ties at random).
	local best, fewest = {}, math.huge
	for quarter in free do
		local count = looseIn(quarter)
		if count < fewest then
			best, fewest = { quarter }, count
		elseif count == fewest then
			table.insert(best, quarter)
		end
	end
	if #best == 0 then
		return
	end
	local list = free[best[math.random(#best)]]
	local point = list[math.random(#list)]
	local id = drawItem(point)
	if not id then
		return
	end
	occupied[point] = true
	spawned[point.Quarter] = (spawned[point.Quarter] or 0) + 1
	report()
	spawnLoose(id, point)
end

local function fill()
	local count = 0
	for _ in occupied do
		count += 1
	end
	for _ = count + 1, Config.Spawns.Loose do
		spawnOne(nil)
	end
end

-- CargoService: the loose item on `point` was lifted. Replace it later, somewhere else.
function LootSpawner.onTaken(point)
	occupied[point] = nil
	local tuning = Config.Spawns
	local match = generation
	task.delay(tuning.RespawnMin + math.random() * (tuning.RespawnMax - tuning.RespawnMin), function()
		if match == generation then
			spawnOne(point)
		end
	end)
end

-- A new match: CargoService.resetForMatch has removed every loose item; start a fresh set and count.
function LootSpawner.resetForMatch()
	generation += 1
	table.clear(occupied)
	table.clear(spawned)
	fill()
end

-- The match ended: how many items each quarter got, in the output for playtests.
function LootSpawner.printReport()
	print("[FlockHeist] Loose loot spawned this match: " .. report())
end

function LootSpawner.init(options)
	spawnLoose = options.SpawnLoose
	reportTo = options.Layout.LootFolder
	for _, point in options.Layout.LootPoints do
		if Config.Spawns.Weights[point.Quarter] and Config.Spawns.SizeRank[point.Size] then
			table.insert(points, point)
		else
			warn(string.format("[FlockHeist] Loot point at %s has a bad Quarter or Size; skipped", tostring(point.Surface)))
		end
	end
	if #points < Config.Spawns.Loose then
		warn(string.format("[FlockHeist] Only %d random loot points for %d loose items", #points, Config.Spawns.Loose))
	end
	fill()
end

return LootSpawner
