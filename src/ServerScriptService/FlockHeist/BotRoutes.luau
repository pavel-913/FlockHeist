--!nonstrict
-- BotRoutes: the waypoint graph bots fly along when the straight way is blocked.
--
-- Built once at server start from the points Greybox reads out of Workspace.Map (the map itself is never
-- edited): a waypoint above every nest spot (the nest lines), above every fixed food spot and random loot
-- point (they sit along the paths, avenues and quarters), and over each quarter's centre. Waypoints closer than
-- Config.Bots.NodeMergeStuds are merged, ones inside a solid part dropped, and two are linked when a sphere
-- of RouteRadius flies clear between them.
--
--   clear(a, b)      a RouteRadius sphere flies from a to b without touching anything solid (birds, loot,
--                    humans and leaves do not count)
--   route(from, to)  the points to fly through: { to } when the way is clear, else the shortest waypoint path
--                    from the nearest waypoint in sight of `from` to the nearest in sight of `to`, then `to`
--   nearest(p)       the nearest waypoint in sight of p (any waypoint if none is): BotService's stuck re-route

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local BotRoutes = {}

local SHAPECAST_LIMIT = 1000 -- Roblox shapecasts stop at 1024 studs

local nodes: { Vector3 } = {}
local links: { { [number]: number } } = {} -- [i][j] = length
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

-- Things a flying bird passes through or that move: loot, humans and every bird (BotService refreshes it).
function BotRoutes.setIgnore(list: { Instance })
	params.FilterDescendantsInstances = list
end

function BotRoutes.clear(a: Vector3, b: Vector3): boolean
	local offset = b - a
	if offset.Magnitude < 0.1 then
		return true
	end
	if offset.Magnitude > SHAPECAST_LIMIT then
		return false
	end
	return Workspace:Spherecast(a, Config.Bots.RouteRadius, offset, params) == nil
end

-- Waypoints sorted by distance to p, nearest first.
local function byDistance(p: Vector3): { number }
	local order = {}
	for index in nodes do
		table.insert(order, index)
	end
	table.sort(order, function(i, j)
		return (nodes[i] - p).Magnitude < (nodes[j] - p).Magnitude
	end)
	return order
end

local function inSight(p: Vector3): number?
	local order = byDistance(p)
	for k = 1, math.min(Config.Bots.SightTries, #order) do
		if BotRoutes.clear(p, nodes[order[k]]) then
			return order[k]
		end
	end
	return nil
end

function BotRoutes.nearest(p: Vector3): Vector3?
	local index = inSight(p) or byDistance(p)[1]
	return index and nodes[index]
end

-- Dijkstra over the links (a few dozen waypoints: the plain O(n^2) version is plenty).
local function shortest(from: number, to: number): { number }?
	local dist, prev, done = { [from] = 0 }, {}, {}
	while true do
		local current, best = nil, math.huge
		for index, d in dist do
			if not done[index] and d < best then
				current, best = index, d
			end
		end
		if not current then
			return nil
		end
		if current == to then
			break
		end
		done[current] = true
		for other, length in links[current] do
			if best + length < (dist[other] or math.huge) then
				dist[other] = best + length
				prev[other] = current
			end
		end
	end
	local path = { to }
	while path[1] ~= from do
		table.insert(path, 1, prev[path[1]])
	end
	return path
end

function BotRoutes.route(from: Vector3, to: Vector3): { Vector3 }
	if BotRoutes.clear(from, to) then
		return { to }
	end
	local first, last = inSight(from), inSight(to)
	local path = first and last and shortest(first, last)
	if not path then
		return { to } -- no way round known: fly straight and let the stuck check re-route
	end
	local points = {}
	for _, index in path do
		table.insert(points, nodes[index])
	end
	table.insert(points, to)
	return points
end

function BotRoutes.build(layout)
	local B = Config.Bots
	local cruise = layout.GroundY + B.CruiseHeight
	local candidates = {}
	for _, spot in layout.NestSpots do
		table.insert(candidates, spot.Top + Vector3.new(0, B.NestApproach, 0))
	end
	local quarters = {}
	for _, list in { layout.LootSpawns, layout.LootPoints } do
		for _, point in list do
			table.insert(candidates, Vector3.new(point.Surface.X, cruise, point.Surface.Z))
			if point.Quarter then
				local q = quarters[point.Quarter] or { Sum = Vector3.zero, Count = 0 }
				q.Sum += Vector3.new(point.Surface.X, cruise, point.Surface.Z)
				q.Count += 1
				quarters[point.Quarter] = q
			end
		end
	end
	for _, q in quarters do
		table.insert(candidates, q.Sum / q.Count)
	end

	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = params.FilterDescendantsInstances
	overlap.RespectCanCollide = true
	table.clear(nodes)
	for _, point in candidates do
		local merged = false
		for _, node in nodes do
			if (node - point).Magnitude < B.NodeMergeStuds then
				merged = true
				break
			end
		end
		if not merged and #Workspace:GetPartBoundsInRadius(point, B.RouteRadius, overlap) == 0 then
			table.insert(nodes, point)
		end
	end

	table.clear(links)
	for i in nodes do
		links[i] = {}
	end
	local count = 0
	for i = 1, #nodes do
		for j = i + 1, #nodes do
			local length = (nodes[i] - nodes[j]).Magnitude
			if length <= B.MaxLinkStuds and BotRoutes.clear(nodes[i], nodes[j]) then
				links[i][j] = length
				links[j][i] = length
				count += 1
			end
		end
	end
	print(string.format("[FlockHeist] Bot waypoints: %d, links: %d", #nodes, count))
end

return BotRoutes
