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
-- Saves: ProfileStore's auto-save, save() at each match end (ProgressService.reward) and the session end on leaving.
-- A failed load never kicks: the player plays on a blank copy that is never written (Unsaved), sees one toast
-- (Config.Data.NoSaveMessage), and their real profile is left untouched.
-- Store: Config.Data.StudioStoreName in Studio, LiveStoreName in live servers.
-- Schema: Version in the profile; migrate() steps an older profile up to Config.Data.SchemaVersion after loading.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))
local ProfileStore = require(ServerStorage:WaitForChild("ProfileStore"))

local DataService = {}

local TEMPLATE = {
	Version = 0, -- schema version; 0 = saved before versioning (Reconcile fills it in), migrate() raises it
	FirstJoin = 0, -- os.time() of the first load
	Shinies = 0, -- not earned anywhere yet
	-- Lifetime counters, added at each final whistle (ProgressService.reward). Banked: count by food id.
	-- HeaviestBank: the Weight of the heaviest fresh loot banked. Version 1 kept stat levels here (migrate drops them).
	Stats = {
		MatchesPlayed = 0,
		MatchesWon = 0,
		Banked = {},
		RaidsCompleted = 0,
		TimesRaided = 0,
		TimesSwatted = 0,
		HawkCaught = 0,
		SeagullLost = 0,
		HeaviestBank = 0,
		PowersUsed = 0, -- snack powers eaten (PowerService, at once)
		CravingsFed = 0, -- chick mode cravings fed (from the match log, at the final whistle)
		HatsTaken = 0, -- hats swooped off humans (HatService, at the final whistle)
	},
	Birds = {}, -- the bird collection: ["Food_Rarity"] = { Count, First, Best } (AlbumService)
	Settings = {}, -- nothing yet
	Crumbs = 0, -- open-world wallet; kept but unused in match mode
	Trophies = {}, -- open-world trophies; kept but unused in match mode
	Initialized = false,
	XP = 0, -- from matches (Config.Progress)
	GuideDone = false, -- the first-minute guide: set after the second bank or at the end of the first match
	Analytics = { Funnel = -1, Reached = {}, Once = {} }, -- Analytics: highest onboarding step logged (-1: not set up), steps reached ("3" = true), one-time events sent
	Level = 1, -- Bird Level, from XP (Config.levelFor)
	Feathers = 0,
	Skills = {}, -- owned skill node ids
	Species = { Owned = {}, Selected = Config.Species[1].Id }, -- Owned: bought ones; Price 0 needs no entry
	-- Owned: collars bought with Feathers. Selected (collar), Trail, Squawk: the equipped ids, checked against ownership
	-- when applied (a pass-only item counts only while ShopService says the pass is owned).
	Cosmetics = { Owned = {}, Selected = Config.Cosmetics[1].Id, Trail = Config.Trails[1].Id, Squawk = Config.Squawks[1].Id },
	Feasts = { Tokens = {}, Receipts = {} }, -- Feast for All: Tokens = os.time() of each unused purchase; Receipts = recent PurchaseIds granted (ShopService)
	Records = { Matches = 0, Wins = 0, BestScore = 0 },
	Quests = { Day = 0, Progress = {}, Paid = {} }, -- Day: the UTC day the progress belongs to
}
-- What "reset my profile" (admin panel) puts back to the template.
-- Weekly (ProgressService, only while Config.WeeklyQuests is on) has no template entry, so a reset removes it.
local PROGRESS_KEYS = { "XP", "GuideDone", "Analytics", "Level", "Feathers", "Skills", "Species", "Cosmetics", "Records", "Quests", "Weekly", "Shinies", "Stats", "Birds", "Settings" }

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
	Notify = function(_player: Player, _text: string) end,
}

-- Steps a loaded profile up to Config.Data.SchemaVersion. Each step only adds or moves; it never empties progress.
local function migrate(data)
	if data.Version < 2 then
		-- 2: Stats becomes lifetime counters. The old stat levels (unused since match mode) go; matches and wins
		-- start from the Records the menu already kept.
		for _, key in { "Lift", "Speed", "Stamina", "Grip" } do
			data.Stats[key] = nil
		end
		data.Stats.MatchesPlayed = math.max(data.Stats.MatchesPlayed, data.Records.Matches)
		data.Stats.MatchesWon = math.max(data.Stats.MatchesWon, data.Records.Wins)
	end
	data.Version = math.max(data.Version, Config.Data.SchemaVersion) -- never lowers a newer profile (rollback)
	if data.FirstJoin == 0 then
		data.FirstJoin = os.time()
	end
end

local function setGuide(player: Player, data)
	player:SetAttribute("Guide", (Config.Guide.ForceShow or not data.GuideDone) or nil) -- GuideClient runs the guide while this is true
end

local function onPlayerAdded(player: Player)
	local profile = if Config.Data.DebugForceLoadFail
		then (task.wait(Config.Data.DebugFailSeconds) and nil) -- testing aid: behave like a failed load (nil after a wait)
		else store:StartSessionAsync("Player_" .. player.UserId, {
			Cancel = function()
				return player.Parent ~= Players
			end,
		})
	if not profile then
		if player.Parent == Players then
			-- Play on a blank copy that is never written: the real profile stays as it was.
			local data = deepCopy(TEMPLATE)
			migrate(data)
			profiles[player] = { Data = data, Unsaved = true }
			data.Initialized = true
			setGuide(player, data)
			player:SetAttribute("SaveOff", true) -- for playtest checks
			player:SetAttribute("DataLoaded", true)
			api.OnLoaded(player)
			task.spawn(function() -- toasts show on the HUD, which the menu hides: wait until the bird is in the park
				while player.Parent == Players and player:GetAttribute("InMenu") do
					player:GetAttributeChangedSignal("InMenu"):Wait()
				end
				task.wait(Config.Data.NoSaveToastDelay)
				if player.Parent == Players then
					api.Notify(player, Config.Data.NoSaveMessage)
				end
			end)
		end
		return
	end
	profile:AddUserId(player.UserId) -- GDPR
	profile:Reconcile()
	migrate(profile.Data)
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

-- The first-minute guide is done for good (the profile saves it). `keepShowing`: the guide keeps running for the rest of this
-- match (FirstMinute, after the second bank); otherwise it stops now (the end of the first match).
function DataService.finishGuide(player: Player, keepShowing: boolean?)
	local profile = profiles[player]
	if profile then
		profile.Data.GuideDone = true
	end
	if not keepShowing then
		player:SetAttribute("Guide", nil)
	end
end

-- Admin "Replay my first minute": the guide flag is cleared, so the next spawn is a first-timer's again.
function DataService.replayGuide(player: Player): boolean
	local data = DataService.data(player)
	if not data then
		return false
	end
	data.GuideDone = false
	return true
end

-- Called by Main when a player leaves: let the nest go, then end the session (which saves).
function DataService.onLeave(player: Player)
	api.ReleaseNest(player)
	local profile = profiles[player]
	profiles[player] = nil
	if profile and not profile.Unsaved then
		profile:EndSession()
	end
end

function DataService.isLoaded(player: Player): boolean
	return profiles[player] ~= nil
end

-- False while the player plays on an unsaved copy (the load failed).
function DataService.isSaving(player: Player): boolean
	local profile = profiles[player]
	return profile ~= nil and not profile.Unsaved
end

-- Saves now and waits (up to `timeout` s) until the saved copy passes `holds`. False on an unsaved copy or no save.
-- For ProcessReceipt: grant only once the purchase is really in the data store.
function DataService.commit(player: Player, holds: (any) -> boolean, timeout: number): boolean
	local profile = profiles[player]
	if not profile or profile.Unsaved or not profile:IsActive() then
		return false
	end
	if holds(profile.LastSavedData) then
		return true
	end
	local done = false
	local connection = profile.OnAfterSave:Connect(function(saved)
		done = done or holds(saved)
	end)
	profile:Save()
	local waited = 0
	while not done and waited < timeout and profile:IsActive() do
		waited += task.wait(0.2)
	end
	connection:Disconnect()
	return done
end

-- Writes the profile now (match end); the session stays open.
function DataService.save(player: Player)
	local profile = profiles[player]
	if profile and not profile.Unsaved and profile:IsActive() then
		profile:Save()
	end
end

function DataService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	store = ProfileStore.New(if RunService:IsStudio() then Config.Data.StudioStoreName else Config.Data.LiveStoreName, TEMPLATE)

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
end

return DataService
