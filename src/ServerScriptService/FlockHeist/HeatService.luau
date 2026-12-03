--!nonstrict
-- HeatService: how much the humans want each bird gone (docs/01 Design/Difficulty - Heat, Reach and Bots.md,
-- section 2). The server keeps a heat value per bird, 0 to Config.Heat.Max, reset at match start.
--
--   Heat       player attribute, whole number 0..Max: what the HUD shows
--   HeatLevel  player attribute, the Config.Heat.Levels name ("Calm", "Wary", "Wanted"). HumanService tunes
--              its chase by it; Hawk and SeagullService pick a Wanted bird first
--
-- Gains come from CargoService (grabbing guarded food or a snack) and HumanService (a swat). Raids and pecks
-- add nothing: heat is about the humans. Cooling runs here, read from the Carrying and InLeaves attributes.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local HeatService = {}

local heat: { [Player]: number } = {}
local lastChased: { [Player]: number } = {} -- os.clock() of the last frame a human chased this bird
local warned: { [Player]: boolean } = {} -- already told "The park is after you!" this match
local notify = function(_player: Player, _text: string, _kind: string?, _icon: string?) end

-- Heat after `dt` seconds: no cooling while carrying or within CoolDelay of a chase, twice as fast in leaves.
function HeatService.cool(value: number, dt: number, carrying: boolean, chasedAgo: number, inLeaves: boolean): number
	local tuning = Config.Heat
	if carrying or chasedAgo < tuning.CoolDelay then
		return value
	end
	return math.max(0, value - tuning.CoolPerSecond * dt * (if inLeaves then tuning.LeafCoolMultiplier else 1))
end

do -- self-check: cooling rules and level bands
	local rate = Config.Heat.CoolPerSecond
	assert(HeatService.cool(50, 1, true, math.huge, false) == 50, "heat: cooled while carrying")
	assert(HeatService.cool(50, 1, false, 0, false) == 50, "heat: cooled during a chase")
	assert(HeatService.cool(50, 1, false, math.huge, false) == 50 - rate, "heat: wrong cooling rate")
	assert(HeatService.cool(50, 1, false, math.huge, true) == 50 - rate * Config.Heat.LeafCoolMultiplier, "heat: leaves")
	assert(HeatService.cool(rate / 2, 1, false, math.huge, false) == 0, "heat: below zero")
	for index, level in Config.Heat.Levels do
		assert(Config.heatLevel(level.From) == level, "heat: level start")
		if index > 1 then
			assert(Config.heatLevel(level.From - 1) == Config.Heat.Levels[index - 1], "heat: level below")
		end
	end
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	-- fwjelaa-ignore: findfirstchild-chain (returned, not indexed; Sfx.play nil-checks it)
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function set(player: Player, value: number)
	value = math.clamp(value, 0, Config.Heat.Max)
	heat[player] = value
	local shown = math.floor(value) -- the attribute, the level and the HUD all use the whole number
	if player:GetAttribute("Heat") ~= shown then
		player:SetAttribute("Heat", shown)
	end
	local level = Config.heatLevel(shown).Name
	if player:GetAttribute("HeatLevel") == level then
		return
	end
	player:SetAttribute("HeatLevel", level)
	if level == "Wanted" and not warned[player] then
		warned[player] = true
		notify(player, Config.Heat.WantedToast, "Danger", "Warning")
		Sfx.play("Whistle", rootOf(player))
	end
end

-- Public API ---------------------------------------------------------------

function HeatService.add(player: Player, amount: number)
	set(player, (heat[player] or 0) + amount)
end

-- HumanService calls this every frame a human chases `player` (startle included).
function HeatService.onChased(player: Player)
	lastChased[player] = os.clock()
end

function HeatService.resetForMatch()
	table.clear(lastChased)
	table.clear(warned)
	for _, player in Players:GetPlayers() do
		set(player, 0)
	end
end

function HeatService.init(options)
	notify = options.Notify or notify

	Players.PlayerAdded:Connect(function(player)
		set(player, 0)
	end)
	for _, player in Players:GetPlayers() do
		set(player, 0)
	end
	Players.PlayerRemoving:Connect(function(player)
		heat[player] = nil
		lastChased[player] = nil
		warned[player] = nil
	end)

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for player, value in heat do
			if value > 0 then
				local carrying = player:GetAttribute("Carrying") ~= nil
				set(player, HeatService.cool(value, dt, carrying, now - (lastChased[player] or 0), player:GetAttribute("InLeaves") == true))
			end
		end
	end)
end

return HeatService
