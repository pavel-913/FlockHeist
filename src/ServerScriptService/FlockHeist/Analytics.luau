--!nonstrict
-- Analytics: every AnalyticsService call goes through here (docs/02 Build/Analytics events.md).
--
--   Funnel    the one-time onboarding funnel, steps 1 to 8 (STEPS). The profile keeps the highest step logged and
--             the steps reached, so each is logged once per player ever and always in order: a step reached early
--             waits until the ones before it are logged. Players who finished the guide before this existed are
--             left out (their funnel starts at the last step).
--   Once      one-time custom events (ONCE), remembered in the profile.
--   MatchEnd  one custom event per real player at the final whistle; LeftEarly when one leaves mid-match.
--
-- Config.Analytics.Enabled off: nothing happens. In Studio it prints instead of sending (AnalyticsService only records
-- published games anyway). Every call is wrapped: a failed call never reaches gameplay. Only Players are logged,
-- never bots, and no names, chat or other personal data go into any event.

local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DataService = require(script.Parent:WaitForChild("DataService"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local Analytics = {}

local STEPS = {
	"Joined",
	"Took control in the air",
	"First bank",
	"First park grab",
	"Second bank",
	"Finished first match",
	"Started second match",
	"Came back on a later day",
}
local LAST_STEP = #STEPS
-- Allowed one-time custom events. "Album" and "Control" arrive from the client (validated below).
local ONCE = { first_upgrade = true, first_raid_done = true, first_time_raided = true, first_album_open = true }
local DEVICES = { Phone = true, Tablet = true, PC = true, Console = true }

local F1 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name
local F2 = Enum.AnalyticsCustomFieldKeys.CustomField02.Name
local F3 = Enum.AnalyticsCustomFieldKeys.CustomField03.Name

local studio = RunService:IsStudio()
local recent = {} -- newest last, at most Config.Analytics.RecentCount lines (admin panel)
local device: { [Player]: string } = {}
local lastRaided: { [Player]: number } = {}

local function isPlayer(player): boolean
	return typeof(player) == "Instance" and player:IsA("Player") and player.Parent == Players
end

local function fieldText(fields): string
	local parts = {}
	for _, key in { F1, F2, F3 } do
		if fields and fields[key] then
			table.insert(parts, fields[key])
		end
	end
	return table.concat(parts, " | ")
end

-- One call. `kind`: "Funnel" or "Custom". Prints in Studio, sends live; never throws.
local function send(kind: string, player: Player, name: string, number: number?, fields)
	if not Config.Analytics.Enabled then
		return
	end
	local line = string.format("%s %s %s %s", os.date("!%H:%M:%S"), kind, name, if number then tostring(number) else "")
	if fields then
		line ..= " [" .. fieldText(fields) .. "]"
	end
	table.insert(recent, line)
	while #recent > Config.Analytics.RecentCount do
		table.remove(recent, 1)
	end
	if studio then
		print("[FlockHeist] Analytics " .. line)
		return
	end
	local ok, problem = pcall(function()
		if kind == "Funnel" then
			AnalyticsService:LogOnboardingFunnelStepEvent(player, number, name)
		else
			AnalyticsService:LogCustomEvent(player, name, number or 1, fields)
		end
	end)
	if not ok then
		warn("[FlockHeist] Analytics call failed: " .. tostring(problem))
	end
end

local function analyticsData(player: Player)
	local data = DataService.data(player)
	local saved = data and data.Analytics
	if saved and saved.Funnel == -1 then
		-- First look at this profile: players who finished the guide before the funnel existed stay out of it.
		saved.Funnel = if data.GuideDone then LAST_STEP else 0
	end
	return saved
end

-- Funnel: `step` is reached. Logs it and any waiting steps after it, in order, each once ever.
function Analytics.reach(player: Player, step: number)
	pcall(function()
		local saved = isPlayer(player) and analyticsData(player)
		if not saved or step <= saved.Funnel then
			return
		end
		saved.Reached[tostring(step)] = true
		while saved.Funnel < LAST_STEP and saved.Reached[tostring(saved.Funnel + 1)] do
			saved.Funnel += 1
			saved.Reached[tostring(saved.Funnel)] = nil
			send("Funnel", player, STEPS[saved.Funnel], saved.Funnel)
		end
	end)
end

-- A one-time custom event (ONCE), once per player ever.
function Analytics.once(player: Player, name: string)
	pcall(function()
		local saved = ONCE[name] and isPlayer(player) and analyticsData(player)
		if saved and not saved.Once[name] then
			saved.Once[name] = true
			send("Custom", player, name, 1)
		end
	end)
end

-- The profile loaded (DataService.OnLoaded): step 1, and step 8 for a player whose first join was an earlier UTC day.
function Analytics.onLoaded(player: Player)
	pcall(function()
		local data = DataService.data(player)
		if not data then
			return
		end
		Analytics.reach(player, 1)
		if data.FirstJoin > 0 and os.time() // 86400 > data.FirstJoin // 86400 then
			Analytics.reach(player, 8)
		end
	end)
end

-- A custom shop event (shop_open, buy_prompt, buy_done); `key`: the Config.Products key, if any.
function Analytics.event(player: Player, name: string, key: string?)
	if isPlayer(player) then
		send("Custom", player, name, 1, if key then { [F1] = key } else nil)
	end
end

-- From the client (the Analytics remote): "Control" (first flap or dive in the air), "Album" (opened), "Shop"
-- (opened), "Device".
local shopOpenAt: { [Player]: number } = setmetatable({}, { __mode = "k" }) -- shop_open rate limit (a client can send "Shop" at will)
local function onClient(player: Player, what: any, value: any)
	if type(what) ~= "string" then
		return
	end
	if what == "Control" then
		Analytics.reach(player, 2)
	elseif what == "Album" then
		Analytics.once(player, "first_album_open")
	elseif what == "Shop" and os.clock() - (shopOpenAt[player] or -math.huge) >= Config.Analytics.ShopOpenCooldown then
		shopOpenAt[player] = os.clock()
		Analytics.event(player, "shop_open")
	elseif what == "Device" and type(value) == "string" and DEVICES[value] then
		device[player] = value
	end
end

-- Banked (carriers): funnel steps 3 and 5.
function Analytics.onBanked(carriers: { Player })
	for _, player in carriers do
		if isPlayer(player) then
			Analytics.reach(player, if (player:GetAttribute("SessionBanks") or 0) <= 1 then 3 else 5) -- FirstMinute counts them
		end
	end
end

-- Grabbed something: food from the park (not a trophy, not the first-timer's fry) is funnel step 4.
function Analytics.onGrabbed(player: Player, parkFood: boolean)
	if parkFood then
		Analytics.reach(player, 4)
	end
end

function Analytics.onRaided(victim: Player, thieves: { Player })
	if isPlayer(victim) then
		lastRaided[victim] = os.clock()
		Analytics.once(victim, "first_time_raided")
	end
	for _, thief in thieves do
		Analytics.once(thief, "first_raid_done")
	end
end

-- The bird spawned into a match: funnel step 7 once step 6 (the final whistle) was reached. A spawn always comes after
-- that whistle, in a later match.
function Analytics.onEnteredMatch(player: Player)
	pcall(function()
		local saved = isPlayer(player) and analyticsData(player)
		if saved and (saved.Funnel >= 6 or saved.Reached["6"]) then
			Analytics.reach(player, 7)
		end
	end)
end

local function bucket(count: number): string
	return if count >= 3 then "3+" else tostring(count)
end

-- The final whistle, for one real player: funnel step 6 and the MatchEnd event. `place`: overall, bots included.
-- The score is the event's value; Roblox reads only three custom fields, so each carries two facts.
function Analytics.onMatchEnd(player: Player, place: number, score: number, done, chick: boolean)
	if not isPlayer(player) then
		return
	end
	pcall(function()
		Analytics.reach(player, 6)
		local placeText = if place <= 3 then tostring(place) elseif place <= 6 then "4-6" else "7+"
		send("Custom", player, "MatchEnd", math.max(0, math.floor(score)), {
			[F1] = string.format("Chick %s / %s", if chick then "on" else "off", device[player] or "Unknown"),
			[F2] = string.format("Place %s / %s", placeText, if done and done.LateJoin then "Late" else "Start"),
			[F3] = string.format("Raids %s / Raided %s", bucket(done and done.Raids or 0), bucket(done and done.Raided or 0)),
		})
	end)
end

-- A player left. Mid-match (and in the park, not the menu): LeftEarly with the match minute.
function Analytics.onLeaving(player: Player, running: boolean, chick: boolean)
	pcall(function()
		if running and not player:GetAttribute("InMenu") then
			local endsAt = sharedFolder:GetAttribute("MatchEndsAt") or 0
			local elapsed = Config.Match.LengthSeconds - (endsAt - Workspace:GetServerTimeNow())
			local minute = math.clamp(math.floor(elapsed / 60) + 1, 1, math.ceil(Config.Match.LengthSeconds / 60))
			local raided = lastRaided[player] and os.clock() - lastRaided[player] <= Config.Analytics.RaidedRecentSeconds
			send("Custom", player, "LeftEarly", minute, {
				[F1] = if raided then "Raided just before" else "Not raided just before",
				[F2] = if chick then "Chick on" else "Chick off",
			})
		end
	end)
	device[player], lastRaided[player] = nil, nil
end

-- The admin panel's Analytics tab: the last events fired in this server, newest first.
function Analytics.recent(): { string }
	local list = {}
	for index = #recent, 1, -1 do
		table.insert(list, recent[index])
	end
	return list
end

function Analytics.init()
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Analytics" -- client -> server: ("Control" | "Album" | "Device", value)
	remote.Parent = sharedFolder:WaitForChild("Remotes")
	AntiCheat.connect(remote, onClient)
end

return Analytics
