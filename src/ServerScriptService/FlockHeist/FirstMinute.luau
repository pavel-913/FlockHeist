--!nonstrict
-- FirstMinute: a first-time player (saved guide flag not set) starts mid-heist (docs/02 Build/Architecture.md
-- "How the first minute works"). All numbers in Config.Guide.
--
--   Start     about AirStartHeight up and AirStartMin/MaxDistance from their own nest, facing it, gliding (the client
--             reads the AirStart attribute: FlightClient), carrying a fry made for this moment (CargoService.giveCarried).
--             A start above a Snacker is preferred: he shouts "Hey! My fries!" and chases as for any stolen snack.
--   Shelter   until their first bank the seagull ignores them (FirstTimer attribute); their nest keeps a join shield for
--             ShieldSeconds; bots do not raid them for BotRaidFreeSeconds (RaidFreeUntil attribute, server time).
--   Guide     SessionBanks (player attribute) counts banks; the second saves the guide flag (the guide keeps showing
--             for the rest of the match). The end of the first match saves it too (Main).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Birds = require(script.Parent:WaitForChild("Birds"))
local CargoService = require(script.Parent:WaitForChild("CargoService"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local HumanService = require(script.Parent:WaitForChild("HumanService"))
local NestService = require(script.Parent:WaitForChild("NestService"))
local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local FirstMinute = {}

local started: { [Player]: boolean } = {} -- had their mid-heist start (once per guide; Replay clears it)

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = true

-- A clear line from `from` to just above the nest, and ground under `from`.
local function clear(from: Vector3, top: Vector3): boolean
	local ignore = {}
	for _, player in Players:GetPlayers() do
		table.insert(ignore, player.Character)
	end
	local world = Workspace:FindFirstChild("FlockHeist")
	table.insert(ignore, world) -- humans, loot and nests: nothing to bump into on the way
	rayParams.FilterDescendantsInstances = ignore
	local G = Config.Guide
	local path = top + Vector3.new(0, G.AirStartAimAbove, 0) - from
	return Workspace:Raycast(from, path * G.AirStartPathShare, rayParams) == nil and Workspace:Raycast(from, Vector3.new(0, -G.AirStartGroundDepth, 0), rayParams) ~= nil
end

-- A start point (flat, at nest-top height) and the snacker under it, if any. Snacker spots first; any clear spot after.
local function pick(top: Vector3): (Vector3, string?)
	local G = Config.Guide
	local up = Vector3.new(0, G.AirStartHeight, 0)
	local fallback = nil
	local turn = math.random() * 2 * math.pi
	for index = 1, G.AirStartTries do
		local angle = turn + index * 2 * math.pi / G.AirStartTries
		local distance = G.AirStartMinDistance + math.random() * (G.AirStartMaxDistance - G.AirStartMinDistance)
		local point = top + Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance
		local guardId, body = HumanService.snackerNear(point, G.SnackerRadius)
		if guardId then
			local spot = Vector3.new(body.X, top.Y, body.Z)
			local flat = (spot - top).Magnitude
			if flat >= G.AirStartMinDistance and flat <= G.AirStartMaxDistance and clear(spot + up, top) then
				return spot, guardId
			end
		end
		if not fallback and clear(point + up, top) then
			fallback = point
		end
	end
	return fallback or top + Vector3.new(G.AirStartMinDistance, 0, 0), nil
end

local function firstTimer(player: Player): boolean
	local data = DataService.data(player)
	return data ~= nil and not data.GuideDone
end

-- MatchService, as the bird spawns: true if it got the mid-heist start (so it is not put on its nest).
function FirstMinute.spawn(player: Player, character: Model, nest): boolean
	local G = Config.Guide
	if not G.AirStart or Birds.isBot(player) or started[player] or not nest or not firstTimer(player) then
		return false
	end
	if not character:WaitForChild("HumanoidRootPart", 5) or player.Character ~= character then
		return false
	end
	started[player] = true
	player:SetAttribute("Guide", true) -- after a Replay the guide comes back with the start
	local top = nest.Top
	local point, guardId = pick(top)
	local start = point + Vector3.new(0, G.AirStartHeight, 0)
	local cframe = CFrame.lookAt(start, Vector3.new(top.X, start.Y, top.Z))
	player:SetAttribute("AirStart", cframe) -- FlightClient: put the bird here, gliding
	character:PivotTo(cframe)
	task.delay(G.AirStartClearSeconds, function()
		if player:GetAttribute("AirStart") == cframe then
			player:SetAttribute("AirStart", nil)
		end
	end)

	player:SetAttribute("FirstTimer", true) -- the seagull ignores them until their first bank
	player:SetAttribute("RaidFreeUntil", Workspace:GetServerTimeNow() + G.BotRaidFreeSeconds)
	NestService.extendJoinShield(player, G.ShieldSeconds)

	if CargoService.giveCarried(player, G.AirStartLoot, guardId) and guardId then
		HumanService.onRobbed(guardId, player, "FirstFry")
	end
	return true
end

-- Banked (carriers): SessionBanks for the guide and the funnel; the first ends the seagull's grace, the second saves
-- the guide flag (the guide keeps running for this match).
function FirstMinute.onBanked(carriers: { Player })
	for _, player in carriers do
		if not Birds.isBot(player) then
			local count = (player:GetAttribute("SessionBanks") or 0) + 1
			player:SetAttribute("SessionBanks", count)
			player:SetAttribute("FirstTimer", nil)
			if count == 2 and firstTimer(player) then
				DataService.finishGuide(player, true)
			end
		end
	end
end

-- Admin "Replay my first minute": clears the guide flag; the next spawn (the next match start) is a first-timer's.
function FirstMinute.replay(player: Player): string
	if not DataService.replayGuide(player) then
		return "Profile not loaded"
	end
	started[player] = true -- not on a respawn in this match: onMatchStart clears it
	player:SetAttribute("SessionBanks", nil)
	player:SetAttribute("Guide", if Config.Guide.AirStart then nil else true) -- with the start on, it comes back with it
	return "Guide flag cleared: you start as a first-timer at the next match start"
end

-- A new match: every first-timer may have their start again (a Replay waits for this).
function FirstMinute.onMatchStart()
	table.clear(started)
end

-- The whistle: the seagull's grace ends for anyone who never banked.
function FirstMinute.onMatchEnd(player: Player)
	player:SetAttribute("FirstTimer", nil)
end

Players.PlayerRemoving:Connect(function(player)
	started[player] = nil
end)

return FirstMinute
