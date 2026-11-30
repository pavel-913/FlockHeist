--!nonstrict
-- DataService: saves and loads each player's progress with ProfileStore (session-locked).
--
-- Saved: Crumbs, stat levels, the trophies they own (loot id plus rarity) and their peak Nest Value.
-- Not saved: nest spot, lock, shields and timers. A player gets whatever free spot is open when
-- they join, and their trophies are rebuilt there.
--
-- Leaving: the live state is copied into the profile first, then the nest and its trophies leave
-- the server with the player (so offline nests can't be raided), then the session ends and saves.
-- A failed load kicks the player instead of handing out a blank profile that could overwrite
-- real data.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))
local ProfileStore = require(ServerStorage:WaitForChild("ProfileStore"))

local DataService = {}

local TEMPLATE = {
	Crumbs = 0,
	Stats = { Lift = 1, Speed = 1, Stamina = 1, Grip = 1 }, -- stat levels; level 1 is the starting value
	Trophies = {}, -- { { Id = "Fry", Rarity = nil or "Golden" }, ... }
	Initialized = false, -- false until the first join has been set up (TestStartTrophies)
	PeakNestValue = { Value = 0, Time = 0 }, -- for Raid Rating; Time is os.time()
}

local store = nil
local profiles: { [Player]: any } = {}
local trophiesPlaced: { [Player]: boolean } = {} -- false if they had no nest: keep the saved list as it was

local api = {
	NestOf = function(_player: Player)
		return nil
	end,
	AddTrophy = function(_nest, _lootId: string, _rarity: string?) end,
	OwnedTrophies = function(_player: Player): { any }
		return {}
	end,
	ReleaseNest = function(_player: Player) end,
	GetStatLevels = function(_player: Player): { [string]: number }
		return {}
	end,
	SetStatLevels = function(_player: Player, _levels: { [string]: number }) end,
	GetPeak = function(_player: Player)
		return nil
	end,
	SetPeak = function(_player: Player, _peak) end,
}

local function getCrumbs(player: Player): IntValue?
	local stats = player:FindFirstChild("leaderstats")
	return stats and stats:FindFirstChild("Crumbs")
end

-- Copies the player's live state into their profile. Safe to call any time after load.
local function snapshot(player: Player)
	local profile = profiles[player]
	if not profile then
		return
	end
	local data = profile.Data
	local crumbs = getCrumbs(player)
	if crumbs then
		data.Crumbs = crumbs.Value
	end
	data.Stats = api.GetStatLevels(player)
	data.PeakNestValue = api.GetPeak(player) or data.PeakNestValue
	if trophiesPlaced[player] then
		data.Trophies = api.OwnedTrophies(player)
	end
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

	-- Restore.
	local data = profile.Data
	player:WaitForChild("leaderstats")
	local crumbs = getCrumbs(player)
	if crumbs then
		crumbs.Value = data.Crumbs
	end
	api.SetStatLevels(player, data.Stats)
	api.SetPeak(player, data.PeakNestValue)

	local nest = api.NestOf(player)
	if nest then
		for _, trophy in data.Trophies do
			api.AddTrophy(nest, trophy.Id, trophy.Rarity)
		end
		if not data.Initialized then
			for _ = 1, Config.Raid.TestStartTrophies do
				api.AddTrophy(nest, "Fry", nil)
			end
		end
		trophiesPlaced[player] = true
	end
	data.Initialized = true
	player:SetAttribute("DataLoaded", true) -- for playtest checks and future loading screens
end

-- Called by Main when a player leaves: save first, then let the nest go, then end the session.
function DataService.onLeave(player: Player)
	snapshot(player)
	api.ReleaseNest(player)
	trophiesPlaced[player] = nil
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

	task.spawn(function()
		while true do
			task.wait(Config.Data.SnapshotSeconds)
			for player in profiles do
				snapshot(player)
			end
		end
	end)
end

return DataService
