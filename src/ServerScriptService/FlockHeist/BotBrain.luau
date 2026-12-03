--!nonstrict
-- BotBrain: the bots' choices, as pure functions (no Instances), so they can be checked here.
--
--   chooseJob(personality, canRaid, roll)   Gather, Raid or Defend by the personality's weights
--                                           (Config.Bots.Personalities); Raid only if some nest can be raided
--   pickLoot(list, personality, from, home, lift, roll, wrongRoll)   the loot a bot goes for, or nil
--
-- BotService runs the state machine (Gather, Raid, Defend, Flee, Perch) and asks these.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local BotBrain = {}

local JOBS = { "Gather", "Raid", "Defend" }

-- `roll` in [0, 1). A personality with nothing to raid shares the Raid weight among the other jobs.
function BotBrain.chooseJob(personality: string, canRaid: boolean, roll: number): string
	local weights = Config.Bots.Personalities[personality]
	local total = 0
	for _, job in JOBS do
		if job ~= "Raid" or canRaid then
			total += weights[job]
		end
	end
	local left = roll * total
	for _, job in JOBS do
		if job ~= "Raid" or canRaid then
			left -= weights[job]
			if left < 0 then
				return job
			end
		end
	end
	return "Gather"
end

-- `list`: { { Part, Position, Weight, Value } }. Loot it cannot lift is skipped, unless the mistake roll
-- (`wrongRoll` < Config.Bots.WrongFoodChance) picks any one at random. A Coward only looks near home.
function BotBrain.pickLoot(list, personality: string, from: Vector3, home: Vector3?, lift: number, roll: number, wrongRoll: number)
	local p = Config.Bots.Personalities[personality]
	local near = {}
	for _, loot in list do
		if not (p.HomeRadius and home and (loot.Position - home).Magnitude > p.HomeRadius) then
			table.insert(near, loot)
		end
	end
	if #near == 0 then
		return nil
	end
	if wrongRoll < Config.Bots.WrongFoodChance then
		return near[math.clamp(math.floor(roll * #near) + 1, 1, #near)]
	end
	local best, bestScore = nil, -math.huge
	for _, loot in near do
		local score = loot.Value / (1 + (loot.Position - from).Magnitude / p.ValueReach)
		if loot.Weight <= lift and score > bestScore then
			best, bestScore = loot, score
		end
	end
	return best
end

do -- self-check: the weights decide, Raid only when possible, the Coward never raids, Lift and home limit loot
	assert(BotBrain.chooseJob("Greedy", true, 0) == "Gather", "bots: Greedy mostly gathers")
	assert(BotBrain.chooseJob("Opportunist", true, 0.6) == "Raid", "bots: Opportunist raids at its weight")
	assert(BotBrain.chooseJob("Opportunist", false, 0.6) ~= "Raid", "bots: raided with nothing to raid")
	assert(BotBrain.chooseJob("Opportunist", false, 0.99) == "Defend", "bots: no Raid weight left over")
	for roll = 0, 0.99, 0.01 do
		assert(BotBrain.chooseJob("Coward", true, roll) ~= "Raid", "bots: the Coward raided")
	end
	local fry = { Weight = 1, Value = 5, Position = Vector3.new(10, 0, 0) }
	local cake = { Weight = 40, Value = 140, Position = Vector3.new(10, 0, 0) }
	assert(BotBrain.pickLoot({ fry, cake }, "Greedy", Vector3.zero, nil, 2, 0, 1) == fry, "bots: took loot it cannot lift")
	assert(BotBrain.pickLoot({ fry }, "Coward", Vector3.zero, Vector3.new(1000, 0, 0), 2, 0, 1) == nil, "bots: Coward strayed")
end

return BotBrain
