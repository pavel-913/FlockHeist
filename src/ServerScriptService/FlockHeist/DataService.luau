--!nonstrict
-- DataService: saves and loads each player's progress with ProfileStore (session-locked).
--
-- Match mode: Crumbs, stat levels and trophies belong to the match, so they are no longer loaded or
-- written. Their old saved values stay in the profile untouched (Crumbs, Stats, Trophies).
-- Saved and loaded: XP (Bird Level comes later) and the peak Nest Value.
-- Not saved: nest spot, lock, shields and timers.
--
-- Leaving: the live state is copied into the profile first, then the nest and its trophies leave
-- the server with the player, then the session ends and saves.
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
	PeakNestValue = { Value = 0, Time = 0 }, -- for Raid Rating; Time is os.time()
	XP = 0, -- from matches; Bird Level comes later
}

local store = nil
local profiles: { [Player]: any } = {}

local api = {
	ReleaseNest = function(_player: Player) end,
	GetPeak = function(_player: Player)
		return nil
	end,
	SetPeak = function(_player: Player, _peak) end,
}

-- Copies the player's live state into their profile. Safe to call any time after load.
local function snapshot(player: Player)
	local profile = profiles[player]
	if profile then
		profile.Data.PeakNestValue = api.GetPeak(player) or profile.Data.PeakNestValue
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

	local data = profile.Data
	api.SetPeak(player, data.PeakNestValue)
	data.Initialized = true
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("DataLoaded", true) -- for playtest checks and future loading screens
end

-- Adds match XP to the profile. Returns false if the profile is not loaded (nothing is saved then).
function DataService.addXp(player: Player, amount: number): boolean
	local profile = profiles[player]
	if not profile then
		return false
	end
	profile.Data.XP += amount
	player:SetAttribute("XP", profile.Data.XP)
	return true
end

-- Called by Main when a player leaves: save first, then let the nest go, then end the session.
function DataService.onLeave(player: Player)
	snapshot(player)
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
