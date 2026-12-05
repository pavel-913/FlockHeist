--!nonstrict
-- PowerService (snack powers): "eat it or bank it". A bird carrying a power food (Config.Powers.ByFood) alone eats it
-- for a short power. The server owns every power; clients only read the attributes below.
--
--   eat(bird)          the Eat remote (F, the Eat button): CargoService.eat checks and removes the food, the power starts
--   absorb(bird)       every hit path asks first (swat, net, hawk, peck, burp): true = a power took the hit (the
--                      bubble pops) and the hit does nothing; the attacker's cooldown is already spent
--   onGrab(bird)       any grab ends a power whose module has EndsOnGrab (the rocket)
--   give(bird, food)   admin: a power food in the bird's claws
--
-- A power is a module in Powers/ (registered by its name) with start(power) and stop(power), and optional flags
-- Absorbs and EndsOnGrab. power = { Bird, Root, Def (its Config entry), Duration, Radius (both rarity-scaled), Api }.
-- One power at a time: eating another stops the current one. Powers end on respawn and at every match reset.
-- Attributes: Power (name) and PowerEndsAt / PowerSeconds (server time; timed powers only) on the bird, and
-- PowersOn on ReplicatedStorage.FlockHeist (Config.Powers.Enabled, which the admin tab switches live).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local Birds = require(script.Parent:WaitForChild("Birds"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))

local PowerService = {}

local modules = {} -- power name -> module
for _, module in script.Parent:WaitForChild("Powers"):GetChildren() do
	modules[module.Name] = require(module)
end

local active: { [any]: any } = {} -- [bird] = the running timed power

-- Filled by init (Main): the services a power reaches, passed in so none of them is required here.
local api = {
	Eat = function(_bird): (string?, string?) -- removes the carried power food: its id and rarity, or nil
		return nil, nil
	end,
	Give = function(_bird, _food: string): boolean
		return false
	end,
	Knock = function(_bird, _from: Vector3, _scale: number) end, -- a peck-like hit: carried loot drops, knocked back
	Startle = function(_point: Vector3, _radius: number, _seconds: number) end, -- humans freeze
	Protected = function(_bird): boolean -- a first-timer's or join-shielded bird: other birds' powers skip it
		return false
	end,
	Notify = function(_bird, _text: string, _kind: string?) end,
}

local function rootOf(bird): BasePart?
	local character = bird.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end
api.RootOf = rootOf
api.Absorb = function(bird)
	return PowerService.absorb(bird)
end

local function stop(bird)
	local power = active[bird]
	if not power then
		return
	end
	active[bird] = nil
	power.Module.stop(power)
	if bird.Parent then
		bird:SetAttribute("Power", nil)
		bird:SetAttribute("PowerEndsAt", nil)
		bird:SetAttribute("PowerSeconds", nil)
	end
end

local function start(bird, food: string, rarity: string?)
	local def = Config.Powers.ByFood[food]
	local root = rootOf(bird)
	if not def or not root then
		return
	end
	stop(bird) -- one power at a time
	local scale = Config.Powers.RarityScale[rarity or "Common"] or 1
	local power = {
		Bird = bird,
		Root = root,
		Def = def,
		Module = modules[def.Power],
		Duration = def.Duration and def.Duration * scale,
		Radius = def.Radius and def.Radius * scale,
		Api = api,
	}
	if power.Duration then
		active[bird] = power
		bird:SetAttribute("Power", def.Power)
		bird:SetAttribute("PowerSeconds", power.Duration)
		bird:SetAttribute("PowerEndsAt", Workspace:GetServerTimeNow() + power.Duration)
		task.delay(power.Duration, function()
			if active[bird] == power then
				stop(bird)
			end
		end)
	end
	power.Module.start(power)
	if not power.Duration then
		power.Module.stop(power) -- instant (the burp): done at once
	end
	Sfx.play("Gulp", root)
	api.Notify(bird, string.upper(def.Power) .. "!", "Reward")
end

function PowerService.eat(bird)
	if not Config.Powers.Enabled or not rootOf(bird) or not AntiCheat.verify(bird) then
		return
	end
	local food, rarity = api.Eat(bird)
	if not food then
		return
	end
	start(bird, food, rarity)
	local def = Config.Powers.ByFood[food]
	Analytics.event(bird, "power_used", def.Power)
	local data = not Birds.isBot(bird) and DataService.data(bird)
	if data and data.Stats then
		data.Stats.PowersUsed = (data.Stats.PowersUsed or 0) + 1
	end
end

function PowerService.absorb(bird): boolean
	local power = active[bird]
	if not power or not power.Module.Absorbs then
		return false
	end
	power.Popped = true
	stop(bird)
	api.Notify(bird, "Your bubble popped!")
	return true
end

function PowerService.onGrab(bird)
	local power = active[bird]
	if power and power.Module.EndsOnGrab then
		stop(bird)
	end
end

-- Admin: drops what the bird holds and puts a power food in its claws (a one-off: it does not respawn).
function PowerService.give(bird, food: string): string
	if not Config.Powers.ByFood[food] then
		return "Not a power food"
	end
	return if api.Give(bird, food) then "Gave a " .. Config.getLoot(food).Name else "Could not give it"
end

function PowerService.setEnabled(on: boolean)
	Config.Powers.Enabled = on
	sharedFolder:SetAttribute("PowersOn", on)
	if not on then
		PowerService.resetForMatch()
	end
end

function PowerService.resetForMatch()
	for bird in table.clone(active) do
		stop(bird)
	end
end

function PowerService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	sharedFolder:SetAttribute("PowersOn", Config.Powers.Enabled)
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Eat"
	remote.Parent = sharedFolder:WaitForChild("Remotes")
	AntiCheat.connect(remote, PowerService.eat)
	Birds.onAdded(function(bird)
		bird.CharacterAdded:Connect(function()
			stop(bird) -- a respawn (or the menu) ends any power
		end)
	end)
	Birds.onRemoving(stop)
end

return PowerService
