--!nonstrict
-- CravingService (Config.Cravings; chick mode only): every owned nest's chick runs its own cycle, a craving for
-- CravingSeconds then a rest for RestSeconds, each nest starting at a random point. The craved food is loose in the
-- park now, liftable by the owner alone and not the chick's last craving; nothing fits, that cycle is skipped.
-- The first one banked on that nest while the craving lasts pays Multiplier (claim(), from CargoService's payout
-- multiplier, so it is fixed at the bank like Order Up was) and ends the craving early.
--   Owner     CravingLoot (food name) and CravingEndsAt (server time): the HUD's Order Up slot; a green toast.
--   Chick     the chick's Craving attribute (food name): LabelClient's thought bubble over it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Guard = require(script.Parent:WaitForChild("Guard"))

local CravingService = {}

local api = {
	Nests = function(): { any }
		return {}
	end,
	ChickOn = function(): boolean
		return false
	end,
	Running = function(): boolean
		return false
	end,
	LooseFood = function(): { [string]: boolean } -- loot ids loose in the park now
		return {}
	end,
	SetChickCraving = function(_nest, _name: string?) end,
	Notify = function(_player: Player, _text: string, _kind: string?, _icon: string?) end,
	OnCraving = function(_player: Player, _fed: boolean, _food: string?) end, -- match log, stats, feed
}

local states = {} -- [nest] = { Owner, LootId, Last, Phase ("Craving" | "Rest"), EndsAt (os.clock) }

local function isOn(): boolean
	return Config.Cravings.Enabled == true and api.ChickOn()
end

local function show(nest, state)
	local owner = state.Owner
	local name = if state.LootId then Config.getLoot(state.LootId).Name else nil
	api.SetChickCraving(nest, name)
	if owner then
		owner:SetAttribute("CravingLoot", name)
		owner:SetAttribute(
			"CravingEndsAt",
			if name then Workspace:GetServerTimeNow() + math.max(0, state.EndsAt - os.clock()) else nil
		)
	end
end

local function rest(nest, state, now: number)
	state.Phase, state.LootId, state.EndsAt = "Rest", nil, now + Config.Cravings.RestSeconds
	show(nest, state)
end

-- Picks a craving: loose in the park, liftable by `lift` alone, not `last`. Nil when nothing fits.
function CravingService.pick(loose: { [string]: boolean }, lift: number, last: string?, roll: number): string?
	local fits = {}
	for _, def in Config.Loot do
		if loose[def.Id] and def.Weight <= lift and def.Id ~= last then
			table.insert(fits, def.Id)
		end
	end
	table.sort(fits) -- the roll alone decides, whatever order the loot table has
	return if #fits > 0 then fits[math.clamp(math.floor(roll * #fits) + 1, 1, #fits)] else nil
end

local function crave(nest, state, now: number)
	local C = Config.Cravings
	local owner = state.Owner
	local lootId = CravingService.pick(api.LooseFood(), owner:GetAttribute("Lift") or Config.Lift.Base, state.Last, math.random())
	if not lootId then
		state.Phase, state.EndsAt = "Rest", now + C.CravingSeconds + C.RestSeconds -- skip this cycle
		return
	end
	state.Phase, state.LootId, state.Last, state.EndsAt = "Craving", lootId, lootId, now + C.CravingSeconds
	show(nest, state)
	local name = Config.getLoot(lootId).Name
	api.Notify(owner, string.format(C.Toast, string.lower(name)), "Craving", name)
	api.OnCraving(owner, false, name)
end

local function clearAll()
	for nest, state in states do
		state.LootId = nil
		show(nest, state)
	end
	table.clear(states)
end

local function tick()
	if not isOn() or not api.Running() then
		clearAll()
		return
	end
	local now = os.clock()
	local C = Config.Cravings
	for _, nest in api.Nests() do
		local state = states[nest]
		if nest.Owner ~= (state and state.Owner) then
			if state then
				state.LootId = nil
				show(nest, state) -- clears the old owner's HUD
			end
			-- A new owner (match start, late join): a random point of the rest, so nests do not line up.
			state = { Owner = nest.Owner, Phase = "Rest", EndsAt = now + math.random() * (C.CravingSeconds + C.RestSeconds) }
			states[nest] = state
		end
		if state and state.Owner and now >= state.EndsAt then
			if state.Phase == "Craving" then
				rest(nest, state, now) -- not fed in time
			else
				crave(nest, state, now)
			end
		end
	end
end

-- From the payout multiplier at every bank (fresh loot or a raid into `nest`). Returns Multiplier and ends the
-- craving when `lootId` is what this nest's chick craves right now; 1 otherwise.
function CravingService.claim(nest, lootId: string): number
	local state = nest and states[nest]
	if not state or state.Phase ~= "Craving" or state.LootId ~= lootId or not isOn() then
		return 1
	end
	local name = Config.getLoot(lootId).Name
	rest(nest, state, os.clock())
	api.OnCraving(state.Owner, true, name)
	return Config.Cravings.Multiplier
end

function CravingService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	task.spawn(function()
		while true do
			task.wait(Config.Cravings.TickSeconds)
			Guard.run("Cravings", tick)
		end
	end)
end

do -- self-check: only loose, liftable food, never the last craving; nothing fits gives nil
	local loose = { Fry = true, Pizza = true, Cake = true }
	for roll = 0, 0.99, 0.05 do
		local id = CravingService.pick(loose, 3, "Fry", roll)
		assert(id ~= "Fry" and id ~= "Cake" and (id == nil or loose[id]), "cravings: picked food it should not")
	end
	assert(CravingService.pick({ Fry = true }, 3, "Fry", 0.5) == nil, "cravings: repeated the last craving")
	assert(CravingService.pick({}, 99, nil, 0.5) == nil, "cravings: craved food not in the park")
end

return CravingService
