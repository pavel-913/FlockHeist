--!nonstrict
-- DataService: saves and loads each player's progress with ProfileStore (session-locked).
--
-- Match mode: Crumbs, stat levels and trophies belong to the match, so they are no longer loaded or
-- written. Their old saved values stay in the profile untouched (Crumbs, Stats, Trophies).
-- Saved and loaded: the progress fields (XP, Level, Feathers, Skills, Species, Cosmetics, Records, Quests, Weekly),
-- which ProgressService reads and writes through DataService.data, and GuideDone: whether the first-minute
-- guide has been shown (it is set at the end of the player's first match; the client reads the Guide
-- attribute). Old profiles may still hold PeakNestValue from the dropped Raid Rating; nothing reads it.
-- Not saved: nest spot, lock, shields and timers.
--
-- Leaving: the nest and its trophies leave the server with the player, then the session ends and saves.
-- XP is written into the profile the moment it is earned, so there is no live state to copy.
-- A failed load kicks the player instead of handing out a blank profile that could overwrite
-- real data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))
local ProfileStore = require(ServerStorage:WaitForChild("ProfileStore"))

local DataService = {}

local TEMPLATE = {
	Crumbs = 0, -- open-world wallet; kept but unused in match mode
	Stats = { Lift = 1, Speed = 1, Stamina = 1, Grip = 1 }, -- saved stat levels; kept but not applied in match mode
	Trophies = {}, -- open-world trophies; kept but unused in match mode
	Initialized = false,
	XP = 0, -- from matches (Config.Progress)
	GuideDone = false, -- the first-minute guide shows until the end of the first match
	Level = 1, -- Bird Level, from XP (Config.levelFor)
	Feathers = 0,
	Skills = {}, -- owned skill node ids
	Species = { Owned = {}, Selected = Config.Species[1].Id }, -- Owned: bought ones; Price 0 needs no entry
	Cosmetics = { Owned = {}, Selected = Config.Cosmetics[1].Id },
	Records = { Matches = 0, Wins = 0, BestScore = 0 },
	Quests = { Day = 0, Progress = {}, Paid = {} }, -- Day: the UTC day the progress belongs to
}
-- What "reset my profile" (admin panel) puts back to the template.
-- Weekly (ProgressService, only while Config.WeeklyQuests is on) has no template entry, so a reset removes it.
local PROGRESS_KEYS = { "XP", "GuideDone", "Level", "Feathers", "Skills", "Species", "Cosmetics", "Records", "Quests", "Weekly" }

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

local store = nil
local profiles: { [Player]: any } = {}

local api = {
	ReleaseNest = function(_player: Player) end,
	OnLoaded = function(_player: Player) end, -- the profile is ready (ProgressService)
}

local function setGuide(player: Player, data)
	player:SetAttribute("Guide", (Config.Guide.ForceShow or not data.GuideDone) or nil) -- GuideClient runs the guide while this is true
end

local function onPlayerAdded(player: Player)
	local profile = if Config.Data.DebugForceLoadFail
		then nil -- testing aid: behave exactly like a failed load
		else store:StartSessionAsync("Player_" .. player.UserId, {
			Cancel = function()
				return player.Parent ~= Players
			end,
		})
	if not profile then
		if player.Parent == Players then
			player:Kick(Config.Data.KickMessage)
		end
		return
	end
	profile:AddUserId(player.UserId) -- GDPR
	profile:Reconcile()
	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick(Config.Data.SessionEndedMessage)
		end
	end)
	if player.Parent ~= Players then
		profile:EndSession() -- left while loading
		return
	end
	profiles[player] = profile

	local data = profile.Data
	data.Initialized = true
	setGuide(player, data)
	player:SetAttribute("DataLoaded", true) -- for playtest checks and future loading screens
	api.OnLoaded(player)
end

-- The player's saved table, or nil while the profile is not loaded. Changes to it are saved.
function DataService.data(player: Player)
	local profile = profiles[player]
	return profile and profile.Data
end

-- Admin: the progress fields go back to a new player's. Returns false if the profile is not loaded.
function DataService.resetProgress(player: Player): boolean
	local data = DataService.data(player)
	if not data then
		return false
	end
	for _, key in PROGRESS_KEYS do
		data[key] = deepCopy(TEMPLATE[key])
	end
	setGuide(player, data)
	return true
end

-- The player saw a whole match end: the first-minute guide is done for good.
function DataService.finishGuide(player: Player)
	local profile = profiles[player]
	if profile then
		profile.Data.GuideDone = true
	end
	player:SetAttribute("Guide", nil)
end

-- Called by Main when a player leaves: let the nest go, then end the session (which saves).
function DataService.onLeave(player: Player)
	api.ReleaseNest(player)
	local profile = profiles[player]
	profiles[player] = nil
	if profile then
		profile:EndSession()
	end
end

function DataService.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

function DataService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	store = ProfileStore.New(Config.Data.StoreName, TEMPLATE)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService
