--!nonstrict
-- StatService: the stat ladder (Lift, Speed, Stamina, Grip). Match mode: in-match upgrades, reset to
-- level 1 every match and never saved. Each Lift level above 1 is a recruited pigeon (drawn by PigeonClient).
--
-- Levels live on the player as attributes ("LiftLevel", "SpeedLevel", ...), so the client can show
-- them and apply Speed and Stamina to flight. Lift is also kept as the effective "Lift" attribute,
-- which cargo reads. Grip is rolled here when a swat would knock loot loose.
-- All costs, caps and effects come from Config.Stats.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local Stats = Config.Stats

local StatService = {}

local notify = function(_player: Player, _text: string) end
local onBought = function(_player: Player) end -- analytics: first_upgrade

local function levelOf(player: Player, stat: string): number
	return player:GetAttribute(stat .. "Level") or 1
end

-- Named pigeons (Config.PigeonNames): each recruited pigeon's name, in join order. Server only, never in the world.
local names: { [Player]: { string } } = setmetatable({}, { __mode = "k" })

-- A name from the list not already in `flock` ("Pigeon" once all are used).
function StatService.pickName(flock: { string }, roll: number): string
	local free = {}
	for _, name in Config.PigeonNames.List do
		if not table.find(flock, name) then
			table.insert(free, name)
		end
	end
	return if #free > 0 then free[math.clamp(math.floor(roll * #free) + 1, 1, #free)] else "Pigeon"
end

-- Sets a stat level. For Lift, the flock's names follow: new pigeons get a name, lost ones (at random) go, and the
-- owner hears of each unless `quiet` (a load or reset). Returns the names that joined or left.
local function setLevel(player: Player, stat: string, level: number, quiet: boolean?): { string }
	player:SetAttribute(stat .. "Level", level)
	local changed = {}
	if stat == "Lift" then
		player:SetAttribute("Lift", Config.Lift.Base + (level - 1) * Stats.Lift.PerLevel)
		local P = Config.PigeonNames
		if P.Enabled then
			local flock = names[player] or {}
			names[player] = flock
			while #flock < level - 1 do
				local name = StatService.pickName(flock, math.random())
				table.insert(flock, name)
				table.insert(changed, name)
				if not quiet then
					notify(player, string.format(P.Joined, name), "Flock", "Bird")
				end
			end
			while #flock > math.max(0, level - 1) do
				local name = table.remove(flock, math.random(#flock))
				table.insert(changed, name)
				if not quiet then
					notify(player, string.format(P.Left, name), "Flock", "Bird")
				end
			end
		end
	end
	return changed
end

-- For saving: { Lift = 3, Speed = 1, ... }.
function StatService.getLevels(player: Player): { [string]: number }
	local levels = {}
	for _, stat in Stats.Order do
		levels[stat] = levelOf(player, stat)
	end
	return levels
end

-- For loading. Clamped, so a saved level above a lowered cap comes back at the cap.
function StatService.setLevels(player: Player, levels: { [string]: number })
	for _, stat in Stats.Order do
		local level = tonumber(levels[stat]) or 1
		setLevel(player, stat, math.clamp(math.floor(level), 1, Stats[stat].MaxLevel), true)
	end
end

-- A swat, hawk catch or net scatters about Config.Growth.ScatterFraction of the recruited pigeons (at least 1):
-- -1 Lift level each, never below level 1. Returns how many scattered.
function StatService.scatterPigeons(player: Player): number
	local recruited = levelOf(player, "Lift") - 1
	local count = math.min(recruited, math.max(1, math.round(recruited * Config.Growth.ScatterFraction)))
	count = math.min(count, math.max(1, count - (Config.skill(player, "Hauler3") or 0))) -- "Tight flock": fewer, at least 1
	if count > 0 then
		setLevel(player, "Lift", recruited + 1 - count)
	end
	return count
end

-- WildPigeons mode: up to `count` wild pigeons join (+1 Lift level each), capped at Config.Growth.MaxFlock.
-- Returns how many joined.
function StatService.addPigeons(player: Player, count: number): number
	local level = levelOf(player, "Lift")
	local added = math.max(0, math.min(count, math.min(Stats.Lift.MaxLevel, Config.Growth.MaxFlock + 1) - level))
	if added > 0 then
		setLevel(player, "Lift", level + added)
	end
	return added
end

-- Thief "Pickpocket": one recruited pigeon moves from one bird to another. False if `from` has none or `to` is full.
-- The same pigeon changes flocks: it keeps its name unless `to` already has one called that. Both owners hear of it.
function StatService.movePigeon(from: Player, to: Player): boolean
	local level = levelOf(to, "Lift")
	if levelOf(from, "Lift") <= 1 or level >= math.min(Stats.Lift.MaxLevel, Config.Growth.MaxFlock + 1) then
		return false
	end
	local name = setLevel(from, "Lift", levelOf(from, "Lift") - 1, true)[1]
	local new = setLevel(to, "Lift", level + 1, true)[1]
	local flock = names[to]
	if name and new and flock and not table.find(flock, name) then
		flock[table.find(flock, new) :: number] = name
		new = name
	end
	if new then
		local P = Config.PigeonNames
		notify(from, string.format(P.Moved, new, to.DisplayName), "Flock", "Bird")
		notify(to, string.format(P.Joined, new), "Flock", "Bird")
	end
	return true
end

-- Admin: up to `count` pigeons leave (-1 Lift level each, never below level 1; nothing scatters).
-- Returns how many left.
function StatService.removePigeons(player: Player, count: number): number
	local level = levelOf(player, "Lift")
	local removed = math.clamp(count, 0, level - 1)
	if removed > 0 then
		setLevel(player, "Lift", level - removed)
	end
	return removed
end

-- True if this player's Grip holds on through a swat.
function StatService.gripHolds(player: Player): boolean
	return math.random() < (levelOf(player, "Grip") - 1) * Stats.Grip.PerLevel
end

-- Client asked to buy one level of `stat`. Everything is checked here; the client only asks.
function StatService.buy(player: Player, stat: any)
	if type(stat) ~= "string" or not table.find(Stats.Order, stat) then
		return
	end
	if sharedFolder:GetAttribute("GrowthMode") == "WildPigeons" then
		return -- no shop in this mode (the client hides it too)
	end
	if not player:GetAttribute("DataLoaded") then
		return -- a purchase before the save loads would be overwritten by it
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	local crumbs = leaderstats and leaderstats:FindFirstChild("Crumbs")
	if not crumbs then
		return
	end

	local def = Stats[stat]
	local level = levelOf(player, stat)
	if level >= def.MaxLevel then
		notify(player, string.format("%s maxed", def.Label))
		return
	end
	local cost = Config.statCost(stat, level)
	if crumbs.Value < cost then
		notify(player, string.format("Need %d Crumbs", cost))
		return
	end

	crumbs.Value -= cost
	setLevel(player, stat, level + 1)
	local character = player.Character
	Sfx.play("Upgrade", character and character:FindFirstChild("HumanoidRootPart"))
	notify(player, string.format("%s level %d!", def.Label, level + 1))
	onBought(player)
end

function StatService.init(options)
	notify = options.Notify or notify
	onBought = options.OnBought or onBought
end

do -- self-check: a full list never repeats a name in one flock, then falls back to "Pigeon"
	local flock = {}
	for _ = 1, #Config.PigeonNames.List do
		local name = StatService.pickName(flock, math.random())
		assert(not table.find(flock, name), "pigeon names: repeated " .. name)
		table.insert(flock, name)
	end
	assert(StatService.pickName(flock, 0.5) == "Pigeon", "pigeon names: no fallback")
end

return StatService
