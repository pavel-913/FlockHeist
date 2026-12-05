--!nonstrict
-- AdminService: the admin panel's server side, for running playtests in live servers.
--
--   Who       Config.isAdmin: Config.Admin.UserIds, or anyone in Studio. Every request is checked here.
--   Panel     admins get a copy of ServerStorage.FlockHeistAdminGui (the Admin Panel v3 look, saved in the place,
--             not in src/) in their PlayerGui; AdminClient fills it. Nobody else gets the GUI.
--   Remote    ReplicatedStorage.FlockHeist.Remotes.Admin (RemoteFunction): (action, arg) -> result text, or the
--             panel's state for "State". Every action prints one "[FlockHeist] Admin" line with who did it.
--   Chat      "/event <name>" and "/growth shop|wild" run the same actions, for admins only.
--   Bird size the BirdScale attribute on ReplicatedStorage.FlockHeist; every character is scaled to it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local here = script.Parent
local CargoService = require(here:WaitForChild("CargoService"))
local MatchService = require(here:WaitForChild("MatchService"))
local MatchTimeline = require(here:WaitForChild("MatchTimeline"))
local PestControl = require(here:WaitForChild("PestControl"))
local ProgressService = require(here:WaitForChild("ProgressService"))
local FirstMinute = require(here:WaitForChild("FirstMinute"))
local Analytics = require(here:WaitForChild("Analytics"))
local RareService = require(here:WaitForChild("RareService"))
local ShopService = require(here:WaitForChild("ShopService"))
local StatService = require(here:WaitForChild("StatService"))
local PowerService = require(here:WaitForChild("PowerService"))
local DecreeService = require(here:WaitForChild("DecreeService"))
local WildPigeons = require(here:WaitForChild("WildPigeons"))
local WorldEvents = require(here:WaitForChild("WorldEvents"))
local AntiCheat = require(here:WaitForChild("AntiCheat"))

local AdminService = {}

local Admin = Config.Admin
local GROWTH_WORDS = { shop = "Shop", wild = "WildPigeons" }
local WORLD_EVENTS = { Hawk = true, BreadLady = true, Rainstorm = true }

local layout = nil
local notify = function(_player: Player, _text: string) end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function targetOf(userId: any): Player?
	return if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
end

local function teleport(admin: Player, position: Vector3): string?
	local root = rootOf(admin)
	if not root then
		return nil
	end
	CargoService.forceDrop(admin) -- cargo on a rope would be dragged across the park
	AntiCheat.trust(admin) -- a server move, not a cheat
	admin.Character:PivotTo(CFrame.new(position))
	return "ok"
end

local function scaleCharacter(character: Model)
	local scale = sharedFolder:GetAttribute("BirdScale") or 1
	if character.Parent and math.abs(character:GetScale() - scale) > 1e-3 then
		character:ScaleTo(scale)
	end
end

local function jump(word: any): string
	for _, entry in MatchTimeline.Jumps do
		if entry[1] == word then
			return MatchTimeline.jumpTo(entry[2], entry[3])
		end
	end
	local names = {}
	for _, entry in MatchTimeline.Jumps do
		table.insert(names, entry[1])
	end
	return "Use /event " .. table.concat(names, "|")
end

-- Each action: (admin, arg) -> the text shown to the admin and logged. `arg` comes from the client: checked.
local ACTIONS = {
	-- Match
	EndMatch = function()
		if not MatchService.isRunning() then
			return "No match running"
		end
		MatchService.endNow()
		return "Match ends now"
	end,
	Jump = function(_, word)
		return jump(word)
	end,
	MatchLength = function(_, minutes)
		if not table.find(Admin.MatchLengths, minutes) then
			return "Unknown length"
		end
		MatchService.setLength(minutes * 60)
		return string.format("Matches last %d min (this one too)", minutes)
	end,
	Pause = function(_, on)
		if type(on) ~= "boolean" then
			return "Bad request"
		elseif not MatchService.setPaused(on) then
			return "No match running"
		end
		MatchTimeline.setPaused(on)
		return if on then "Timer paused" else "Timer resumed"
	end,

	-- Growth
	Growth = function(_, mode)
		if mode ~= "Shop" and mode ~= "WildPigeons" then
			return "Use /growth shop|wild (now " .. tostring(sharedFolder:GetAttribute("GrowthMode")) .. ")"
		end
		WildPigeons.setNextMode(mode)
		return mode .. " from the next match"
	end,

	-- Chick mode
	ChickMode = function(_, enabled)
		if type(enabled) ~= "boolean" then
			return "Bad request"
		end
		Config.Chick.Enabled = enabled -- read at the next match start (ChickService.startMatch)
		return (if enabled then "Chick mode on" else "Chick mode off") .. " from the next match"
	end,
	ChickSet = function(_, arg)
		local key, value = type(arg) == "table" and arg.Key, type(arg) == "table" and arg.Value
		for _, slider in Admin.ChickSliders do
			if slider.Key == key and type(value) == "number" and value == value then
				value = math.clamp(math.round(value / slider.Step) * slider.Step, slider.Min, slider.Max)
				Config.Chick[key] = value -- items banked from now on
				return string.format("%s = %g", key, value)
			end
		end
		for _, slider in Admin.CravingSliders do
			if slider.Key == key and type(value) == "number" and value == value then
				value = math.clamp(math.round(value / slider.Step) * slider.Step, slider.Min, slider.Max)
				Config.Cravings[key] = value -- cravings started or banked from now on
				return string.format("%s = %g", key, value)
			end
		end
		return "Bad request"
	end,
	FeedOn = function(_, enabled)
		if type(enabled) ~= "boolean" then
			return "Bad request"
		end
		Config.Feed.Enabled = enabled -- live
		return if enabled then "Funny feed on" else "Funny feed off"
	end,
	CravingsOn = function(_, enabled)
		if type(enabled) ~= "boolean" then
			return "Bad request"
		end
		Config.Cravings.Enabled = enabled -- live; Order Up comes back while off
		return if enabled then "Cravings on" else "Cravings off"
	end,

	-- Decrees (from the next match)
	DecreesOn = function(_, enabled)
		if type(enabled) ~= "boolean" then
			return "Bad request"
		end
		Config.Decrees.Enabled = enabled -- read at the next match start (DecreeService.startMatch)
		return if enabled then "Decrees on from the next match" else "Decrees off from the next match"
	end,
	ForceDecree = function(_, id)
		return DecreeService.force(if type(id) == "string" then id else nil)
	end,

	-- Hats: on/off from the next match; Config.Admin.HatSliders live
	HatsOn = function(_, enabled)
		if type(enabled) ~= "boolean" then
			return "Bad request"
		end
		Config.Hats.Enabled = enabled -- read at the next match reset (HatService.resetForMatch)
		return if enabled then Config.Hats.AdminOn else Config.Hats.AdminOff
	end,
	HatSet = function(_, arg)
		local key, value = type(arg) == "table" and arg.Key, type(arg) == "table" and arg.Value
		for _, slider in Admin.HatSliders do
			if slider.Key == key and type(value) == "number" and value == value then
				value = math.clamp(math.round(value / slider.Step) * slider.Step, slider.Min, slider.Max)
				Config.Hats[key] = value
				return string.format("%s = %g", key, value)
			end
		end
		return "Bad request"
	end,

	-- Snack powers (live)
	PowersOn = function(_, enabled)
		if type(enabled) ~= "boolean" then
			return "Bad request"
		end
		PowerService.setEnabled(enabled)
		return if enabled then "Snack powers on" else "Snack powers off"
	end,
	PowerSet = function(_, arg)
		local slider = type(arg) == "table" and Admin.PowerSliders[arg.Index]
		local value = type(arg) == "table" and arg.Value
		if not slider or type(value) ~= "number" or value ~= value then
			return "Bad request"
		end
		value = math.clamp(math.round(value / slider.Step) * slider.Step, slider.Min, slider.Max)
		Config.Powers.ByFood[slider.Food][slider.Key] = value -- powers eaten from now on
		return string.format("%s = %g", slider.Label, value)
	end,
	GivePower = function(player, food)
		return PowerService.give(player, food)
	end,

	-- World
	SpawnRare = function()
		return if RareService.spawnNow() then "Rare spawned" else "No free spot for a rare"
	end,
	WorldEvent = function(_, kind)
		if not WORLD_EVENTS[kind] then
			return "Unknown world event"
		end
		WorldEvents.start(kind)
		return kind .. " started"
	end,
	PestControl = function()
		PestControl.start()
		return "Pest Control started (needs a leader with a nest)"
	end,
	GoldenHour = function()
		if not MatchService.isRunning() then
			return "No match running"
		end
		MatchTimeline.startGoldenHour()
		return "Golden Hour started"
	end,
	ShowBoxes = function(_, on) -- drawn on the admin's own screen by AdminClient; logged here
		return if on == true then "Canopy boxes and colliders shown" else "Canopy boxes and colliders hidden"
	end,

	-- Players
	TeleportToPlayer = function(admin, userId)
		local target = targetOf(userId)
		local root = target and rootOf(target)
		if not root then
			return "That bird is not in the park"
		end
		return if teleport(admin, root.Position + Vector3.new(0, 6, 0)) then "Teleported to " .. target.Name else "You have no bird"
	end,
	TeleportToNest = function(admin, index)
		local spot = type(index) == "number" and layout.NestSpots[index]
		if not spot then
			return "Unknown nest"
		end
		return if teleport(admin, spot.Top + Vector3.new(0, Admin.TeleportHeight, 0)) then "Teleported to the " .. spot.Name .. " nest" else "You have no bird"
	end,
	TeleportToQuarter = function(admin, index)
		local quarter = type(index) == "number" and Admin.Quarters[index]
		if not quarter then
			return "Unknown quarter"
		end
		local at = Vector3.new(quarter.X, layout.GroundY + Admin.TeleportHeight, quarter.Z)
		return if teleport(admin, at) then "Teleported to " .. quarter.Name else "You have no bird"
	end,
	GivePigeons = function(_, userId)
		local target = targetOf(userId)
		if not target then
			return "Player left"
		end
		return string.format("%s +%d pigeons", target.Name, StatService.addPigeons(target, Admin.PigeonStep))
	end,
	RemovePigeons = function(_, userId)
		local target = targetOf(userId)
		if not target then
			return "Player left"
		end
		return string.format("%s -%d pigeons", target.Name, StatService.removePigeons(target, Admin.PigeonStep))
	end,
	ResetPlayer = function(_, userId)
		local target = targetOf(userId)
		if not target then
			return "Player left"
		end
		CargoService.forceDrop(target)
		StatService.setLevels(target, {}) -- pigeons and stats back to level 1; Crumbs and score stay
		task.spawn(target.LoadCharacter, target) -- MatchService puts them back on their nest
		return target.Name .. " reset (stats, pigeons, respawned at nest)"
	end,
	Kick = function(_, userId)
		local target = targetOf(userId)
		if not target then
			return "Player left"
		end
		target:Kick("An admin removed you from this server.")
		return target.Name .. " kicked"
	end,

	-- Progress (the admin's own profile)
	GiveXp = function(admin)
		return ProgressService.adminGive(admin, "XP", Admin.XpStep)
	end,
	GiveFeathers = function(admin)
		return ProgressService.adminGive(admin, "Feathers", Admin.FeatherStep)
	end,
	GrantBird = function(admin)
		return ProgressService.adminGrantBird(admin)
	end,
	ResetProfile = function(admin)
		return ProgressService.adminReset(admin)
	end,
	UnlockNodes = function(admin)
		return ProgressService.adminUnlockAll(admin)
	end,
	ReplayGuide = function(admin)
		return FirstMinute.replay(admin)
	end,
	-- Low detail for everyone in this server (Config.Performance): true, false, or nil for auto (touch devices).
	LowDetail = function(_admin, on)
		if on ~= nil and type(on) ~= "boolean" then
			return "Bad value"
		end
		sharedFolder:SetAttribute("LowDetail", on)
		return string.format(Config.Performance.AdminReply, if on == nil then "auto" elseif on then "on" else "off")
	end,
	-- Products, for testing without real ones: pretend ownership is this session only; a token is saved.
	PretendFancy = function(admin)
		return ShopService.adminPretend(admin, "FancyFlock")
	end,
	PretendSquawk = function(admin)
		return ShopService.adminPretend(admin, "SquawkPack")
	end,
	FeastToken = function(admin)
		return ShopService.adminToken(admin)
	end,

	-- Bird size
	BirdScale = function(_, scale)
		if not table.find(Admin.BirdScales, scale) then
			return "Unknown size"
		end
		sharedFolder:SetAttribute("BirdScale", scale)
		for _, player in Players:GetPlayers() do
			if player.Character then
				task.spawn(scaleCharacter, player.Character)
			end
		end
		return string.format("Every bird at %gx", scale)
	end,
}

-- What the panel shows that only the server knows. Not an action: not logged.
local function state()
	local nests = {}
	for _, spot in layout.NestSpots do
		table.insert(nests, spot.Name)
	end
	return {
		Jumps = MatchTimeline.Jumps,
		Nests = nests,
		NextGrowth = WildPigeons.nextMode(),
		LengthMinutes = Config.Match.LengthSeconds / 60,
		Report = MatchService.lastReport(),
		ChickNext = Config.Chick.Enabled,
		Chick = Config.Chick, -- the slider values (a copy goes over the wire)
		Cravings = Config.Cravings,
		FeedOn = Config.Feed.Enabled,
		Powers = (function()
			local values = {}
			for index, slider in Admin.PowerSliders do
				values[index] = Config.Powers.ByFood[slider.Food][slider.Key]
			end
			return values
		end)(),
		Hats = { Enabled = Config.Hats.Enabled, SwoopDistance = Config.Hats.SwoopDistance, BonusPerHat = Config.Hats.BonusPerHat, RegrowSeconds = Config.Hats.RegrowSeconds },
		Decrees = { Enabled = Config.Decrees.Enabled, Current = DecreeService.state().Current, Forced = DecreeService.state().Forced },
		Analytics = Analytics.recent(), -- the last events fired in this server, newest first
	}
end

-- Runs one admin action and logs it. Returns the result text (or the state table).
function AdminService.run(player: Player, action: any, arg: any)
	if not Config.isAdmin(player.UserId) then
		warn(string.format("[FlockHeist] Admin request refused: %s (%d) is not an admin", player.Name, player.UserId))
		return "Not an admin"
	elseif action == "State" then
		return state()
	end
	local handler = type(action) == "string" and ACTIONS[action]
	if not handler then
		return "Unknown action"
	end
	local ok, result = pcall(handler, player, arg)
	result = if ok then result else "Failed: " .. tostring(result)
	print(string.format("[FlockHeist] Admin %s (%d): %s %s -> %s", player.Name, player.UserId, action, tostring(arg), result))
	return result
end

local function addChatCommand(name: string, alias: string, toAction: (string) -> (string, any))
	local folder = TextChatService:FindFirstChild("TextChatCommands") or Instance.new("Folder")
	folder.Name = "TextChatCommands"
	folder.Parent = TextChatService
	local command = Instance.new("TextChatCommand")
	command.Name = name
	command.PrimaryAlias = alias
	command.Parent = folder
	command.Triggered:Connect(function(source: TextSource, message: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player and Config.isAdmin(player.UserId) then -- everyone else: nothing happens
			local word = string.lower(string.match(message, "^%S+%s+(%a+)") or "")
			notify(player, AdminService.run(player, toAction(word)))
		end
	end)
end

local function onPlayerAdded(player: Player)
	player.CharacterAdded:Connect(function(character)
		scaleCharacter(character)
	end)
	player.CharacterAppearanceLoaded:Connect(scaleCharacter) -- the avatar's own scales land after CharacterAdded
	if not Config.isAdmin(player.UserId) then
		return
	end
	local template = ServerStorage:FindFirstChild("FlockHeistAdminGui")
	if not template then
		warn("[FlockHeist] ServerStorage.FlockHeistAdminGui is missing: no admin panel")
		return
	end
	local gui = template:Clone()
	gui.Name = "FlockHeistAdmin"
	gui.Parent = player:WaitForChild("PlayerGui")
end

function AdminService.init(options)
	layout = options.Layout
	notify = options.Notify

	local remote = Instance.new("RemoteFunction")
	remote.Name = "Admin" -- client -> server: (action, arg) -> result text; admins only
	remote.OnServerInvoke = function(player, action, arg)
		if AntiCheat.allow(player, "Admin") then
			return AdminService.run(player, action, arg)
		end
		return Config.AntiCheat.TooFastText -- over the rate limit: ignored
	end
	remote.Parent = sharedFolder:WaitForChild("Remotes")

	addChatCommand("FlockHeistEvent", "/event", function(word)
		return "Jump", word
	end)
	addChatCommand("FlockHeistGrowth", "/growth", function(word)
		return "Growth", GROWTH_WORDS[word]
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return AdminService
