--!nonstrict
-- AlbumService (chick mode): the bird collection. At the final whistle each real player whose score is at least
-- Config.Collection.MinScore gets one grown-up bird. It is a record only: no gameplay effect, ever.
--
--   Bird     Kind (the food with the most swallowed value), Rarity (shares of the score from Rainbow / Golden-or-better /
--            Shiny-or-better items, Config.Collection.Rarities), Size (score against Config.Chick.FullSizeScore),
--            Champion (first place), Story (date, score, rank, top foods by value, the bird raided most from).
--   Album    the saved Birds table: one slot per "Food_Rarity" with Count, First (os.time first hatched) and Best
--            (the highest-scoring specimen: Size, Champion, Story). Nothing else is kept.
--   Match    MatchService counts per player: Food (swallowed value by food id), Rarity (by rarity id) and Victims
--            (value raided from each bird, by name); hatch reads those.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local AlbumService = {}

-- Value swallowed from items of rarity `id` or better (Config.Rarity.Tiers order).
local function atLeast(byRarity, id: string): number
	local total, counting = 0, false
	for _, tier in Config.Rarity.Tiers do
		counting = counting or tier.Id == id
		if counting then
			total += byRarity[tier.Id] or 0
		end
	end
	return total
end

-- The bird this match earns, or nil. `done`: MatchService's counts for the player; `rank`: overall place.
function AlbumService.hatch(done, score: number, rank: number, now: number)
	local C = Config.Collection
	if score < C.MinScore then
		return nil
	end
	local foods = {}
	for food, value in done.Food do
		if value > 0 and Config.birdKind(food) then
			table.insert(foods, { Food = food, Value = value })
		end
	end
	if #foods == 0 then
		return nil -- scored without the chick eating anything (catch-up Crumbs only)
	end
	table.sort(foods, function(a, b)
		return a.Value > b.Value or (a.Value == b.Value and a.Food < b.Food)
	end)
	local top = {}
	for index = 1, math.min(C.TopFoods, #foods) do
		top[index] = foods[index].Food
	end
	local rarity = "Common"
	for _, rule in C.Rarities do
		if atLeast(done.Rarity, rule.Id) >= rule.Share * score then
			rarity = rule.Id
			break
		end
	end
	local ratio, size = score / Config.Chick.FullSizeScore, nil
	for _, step in C.Sizes do
		if not step.Below or ratio < step.Below then
			size = step.Name
			break
		end
	end
	local victim, most = nil, 0
	for name, value in done.Victims do
		if value > most or (value == most and victim and name < victim) then
			victim, most = name, value
		end
	end
	return {
		Kind = foods[1].Food,
		Rarity = rarity,
		Size = size,
		Champion = rank == 1,
		Story = { Date = now, Score = score, Rank = rank, Top = top, Victim = victim },
	}
end

function AlbumService.slotKey(food: string, rarity: string): string
	return food .. "_" .. rarity
end

-- Files `bird` in the saved album. Returns true if it is the first in its slot.
function AlbumService.add(birds, bird): boolean
	local key = AlbumService.slotKey(bird.Kind, bird.Rarity)
	local slot = birds[key]
	if not slot then
		slot = { Count = 0, First = bird.Story.Date }
		birds[key] = slot
	end
	slot.Count += 1
	if not slot.Best or bird.Story.Score > slot.Best.Story.Score then
		slot.Best = { Size = bird.Size, Champion = bird.Champion, Story = bird.Story }
	end
	return slot.Count == 1
end

-- Self-check: kind, rarity, size, champion, victim and the album slot.
do
	local C = Config.Collection
	local full = Config.Chick.FullSizeScore
	local score = math.max(C.MinScore, full) -- Absolute Unit
	local done = {
		Food = { Pizza = score * 0.6, Fry = score * 0.3, Soda = score * 0.1 },
		Rarity = { Common = score * 0.8, Rainbow = score * 0.2 },
		Victims = { Gary = 10, Beaky = 25 },
	}
	local bird = AlbumService.hatch(done, score, 1, 0)
	assert(bird and bird.Kind == "Pizza" and bird.Rarity == "Rainbow" and bird.Size == "Absolute Unit" and bird.Champion, "AlbumService.hatch self-check")
	assert(bird.Story.Victim == "Beaky" and bird.Story.Top[1] == "Pizza" and bird.Story.Top[3] == "Soda", "AlbumService story self-check")
	done.Rarity = { Common = score * 0.7, Shiny = score * 0.3 }
	assert(AlbumService.hatch(done, score, 2, 0).Rarity == "Shiny", "AlbumService Shiny self-check")
	done.Rarity = { Common = score }
	assert(AlbumService.hatch(done, score, 2, 0).Rarity == "Common", "AlbumService Common self-check")
	assert(AlbumService.hatch(done, C.MinScore - 1, 1, 0) == nil, "AlbumService MinScore self-check")
	local birds = {}
	assert(AlbumService.add(birds, bird) and not AlbumService.add(birds, bird) and birds.Pizza_Rainbow.Count == 2, "AlbumService.add self-check")
end

return AlbumService
