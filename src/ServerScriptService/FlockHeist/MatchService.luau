--!nonstrict
-- MatchService (match experiment): server-wide matches of Config.Match.LengthSeconds, then an
-- intermission, then the next match.
--
--   Start     everyone's Crumbs and score go to 0, stat levels reset to 1, every nest is emptied,
--             and everyone respawns at their nest. Saved data (XP) is untouched.
--   Score     Crumbs earned this match, kept in leaderstats.Score. Any rise in Crumbs while a match
--             runs adds to it; spending lowers Crumbs but never the score.
--   Leader    the highest score is MatchLeader; clients draw the crown (LabelClient). Ties keep the current leader.
--   End       ranking, XP and Feathers by score and place (ProgressService.reward), results sent to every client.
--             Awards (Config.Match.Awards): at most one per player, a title only.
--   Break     the intermission ends early once everyone in the menu is Ready (ProgressService.allReady). A bird
--             still in the menu at the start is not spawned (EnterMatch); it spawns when it presses Play.
--   Late join a player who first joins more than Config.Match.LateJoinSeconds into a match gets CatchUpShare of the median score in Crumbs (once per match). Their nest
--             already has the join shield (Config.Raid.JoinProtectSeconds). Tracked by UserId: leaving and
--             rejoining the same match gives nothing extra.
--   Report    at the end, one "[FlockHeist] Report" line per player in the server output (printReport).
--
-- Match state for clients lives as attributes on ReplicatedStorage.FlockHeist:
--   MatchState ("Running" or "Intermission"), MatchEndsAt and NextMatchAt (server time), MatchLeader (UserId).

local Birds = require(script.Parent:WaitForChild("Birds"))
local Guard = require(script.Parent:WaitForChild("Guard"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local MatchService = {}

local running = false
local crumbMultiplier = 1 -- Golden Hour: Crumbs earned by banking are multiplied by this (income is not)
local leader: Player? = nil
local actions = {} -- [player] = this match's counts, see actionsOf
local joinedThisMatch: { [number]: boolean } = {} -- UserIds that already had their chance at catch-up Crumbs
local startedAt = 0 -- os.clock() at match start (late joiners: Config.Match.LateJoinSeconds)

local api = {
	ResetWorld = function() end, -- empty every nest, send loot home
	OnMatchStart = function() end, -- start the match arc (MatchTimeline)
	OnMatchEnd = function() end, -- clear what must not last into the break (rare spawns)
	BeforeEnd = function() end, -- the final whistle, while the match still counts Crumbs into scores (chick mode's gulp)
	RestingCount = function(_nest): number -- trophies resting on a nest (match log)
		return 0
	end,
	ResetStats = function(_player: Player) end, -- stat levels back to 1
	NestOf = function(_player: Player)
		return nil
	end,
	Reward = function(_player: Player, _rank: number, _score: number, _done, _place: number) -- ProgressService.reward
		return { Xp = 0, Feathers = 0, Saved = false }
	end,
	SpawnFirstTimer = function(_player: Player, _character: Model, _nest): boolean -- FirstMinute.spawn
		return false
	end,
	OnEntered = function(_player: Player) end, -- a bird spawned into the running match (analytics)
	EnterMatch = function(_player: Player): boolean -- false: still in the menu, do not spawn it yet
		return true
	end,
	AllReady = function(): boolean
		return false
	end,
	Notify = function(_player: Player, _text: string) end,
	NotifyAll = function(_text: string) end,
	Feed = function(_text: string) end,
	SendResults = function(_results) end,
}

local function stat(player: Player, name: string): IntValue?
	local stats = player:FindFirstChild("leaderstats")
	return stats and stats:FindFirstChild(name)
end

local function scoreOf(player: Player): number
	local score = stat(player, "Score")
	return if score then score.Value else 0
end

local function actionsOf(player: Player)
	actions[player] = actions[player]
		or {
			Banks = 0,
			Raids = 0, -- raids made
			PeckHits = 0,
			BiggestBank = 0,
			-- Match report only:
			Active = 0, -- Crumbs from banking fresh loot
			Passive = 0, -- Crumbs from trophy income
			Raided = 0, -- times their nest was raided
			PigeonsGained = 0, -- bought (Shop) or recruited (WildPigeons)
			PigeonsLost = 0,
			Espresso = 0, -- espresso cups grabbed (WildPigeons)
			ScatterGrabs = 0, -- pigeons grabbed from scattered flocks (own ones too)
			UpgradesSeconds = 0, -- time with the Upgrades panel open
			UpgradesOpenAt = nil, -- os.clock() when it opened, while open
			-- Match log (both modes, printLog):
			Swallowed = 0, -- chick mode: Crumbs from food the chick swallowed
			Lost = 0, -- Value of trophies raided out of their nest
			Gained = 0, -- Value of trophies they raided into their nest
			RaidTries = 0, -- trophies they lifted off someone else's nest
			PlateSum = 0, -- trophies resting on their nest, summed over the samples
			PlateSamples = 0,
			CravingsOffered = 0, -- chick mode cravings started for their chick
			CravingsFed = 0, -- and fed (the craved food banked in time)
			-- Lifetime stats and the bird collection (ProgressService.reward, AlbumService):
			Banked = {}, -- fresh loot banked, count by food id
			Swatted = 0, -- swats by a human
			Hawked = 0, -- caught by the hawk
			Gulled = 0, -- cargo taken by the seagull
			Food = {}, -- chick mode: swallowed value by food id
			Rarity = {}, -- chick mode: swallowed value by rarity id
			Victims = {}, -- value raided from each bird, by display name
			HatsTaken = 0, -- hats swooped off humans (Mad Hatter award, lifetime stat)
			-- Results only:
			HatsWorn = 0, -- hats worn at the final whistle (HatService.payout)
			HatBonus = 0, -- and the Crumbs they paid
		}
	return actions[player]
end

local function median(list: { number }): number
	if #list == 0 then
		return 0
	end
	table.sort(list)
	local middle = (#list + 1) / 2
	return (list[math.floor(middle)] + list[math.ceil(middle)]) / 2
end
assert(median({}) == 0 and median({ 5 }) == 5 and median({ 1, 9, 3 }) == 3 and median({ 10, 2, 4, 8 }) == 6, "median self-check")

-- Median of everyone's score except `exclude`; 0 with nobody else.
local function medianScore(exclude: Player?): number
	local scores = {}
	for _, player in Birds.all() do
		if player ~= exclude then
			table.insert(scores, scoreOf(player))
		end
	end
	return median(scores)
end

-- Highest score first; equal scores: players before bots, then by UserId (the HUD's standings use this order).
local function ranking(): { Player }
	local list = Birds.all()
	table.sort(list, function(a, b)
		local sa, sb = scoreOf(a), scoreOf(b)
		if sa ~= sb then
			return sa > sb
		end
		local botA, botB = Birds.isBot(a), Birds.isBot(b)
		if botA ~= botB then
			return botB
		end
		return a.UserId < b.UserId
	end)
	return list
end

local function spawnAtNest(player: Player, character: Model)
	local nest = api.NestOf(player)
	api.OnEntered(player)
	if api.SpawnFirstTimer(player, character, nest) then
		return -- a first-timer starts mid-heist instead (FirstMinute)
	end
	if nest and character:WaitForChild("HumanoidRootPart", 5) then
		character:PivotTo(CFrame.new(nest.Top + Vector3.new(0, 4, 0)))
	end
end

local function updateLeader()
	local best, bestScore = leader, if leader and leader.Parent then scoreOf(leader) else 0
	if best and not best.Parent then
		best = nil
	end
	for _, player in Birds.all() do
		local score = scoreOf(player)
		if score > bestScore then
			best, bestScore = player, score
		end
	end
	if bestScore <= 0 then
		best = nil
	end
	if best ~= leader then
		leader = best
		sharedFolder:SetAttribute("MatchLeader", if best then best.UserId else nil)
		if best then
			api.Feed(string.format("%s takes the crown!", best.DisplayName))
		end
	end
end

-- Match loop ---------------------------------------------------------------

local function startMatch()
	Guard.run("ResetWorld", api.ResetWorld)
	table.clear(actions)
	table.clear(joinedThisMatch)
	for _, player in Birds.all() do
		Guard.run("Match start for a bird", function()
			local score, crumbs = stat(player, "Score"), stat(player, "Crumbs")
			if crumbs then
				crumbs.Value = 0
			end
			if score then
				score.Value = 0
			end
			api.ResetStats(player)
			joinedThisMatch[player.UserId] = true
			if api.EnterMatch(player) then -- after the reset: a skill may give a pigeon
				task.spawn(player.LoadCharacter, player) -- CharacterAdded puts them on their nest
			end
		end)
	end
	leader = nil
	sharedFolder:SetAttribute("MatchLeader", nil)
	sharedFolder:SetAttribute("MatchEndsAt", Workspace:GetServerTimeNow() + Config.Match.LengthSeconds)
	sharedFolder:SetAttribute("MatchState", "Running")
	running = true
	startedAt = os.clock()
	Guard.run("OnMatchStart", api.OnMatchStart)
	api.NotifyAll(if sharedFolder:GetAttribute("ChickMode") then "New match! Fattest chick wins" else "New match! Most Crumbs wins")
end

-- One line per player in the server output (F9 on a live server), for playtests.
-- Active share = banking / (banking + income). Other Crumbs (pecks, raid bonuses, insurance, catch-up) are
-- in the score but in neither.
-- The same numbers are kept as a table for the admin panel's Info tab (lastReport).
local REPORT_COLUMNS = { "#", "Name", "Score", "Banking", "Income", "Active %", "Pigeons +", "Pigeons -", "Scatter grabs", "Espresso", "Raids", "Raided", "Upgrades s" }
local lastReport = nil -- { Growth, Columns, Rows } from the last match that ended
local function printReport()
	local now = os.clock()
	local growth = tostring(sharedFolder:GetAttribute("GrowthMode"))
	local rows = {}
	for rank, player in ranking() do
		local done = actionsOf(player)
		local upgrades = done.UpgradesSeconds + (if done.UpgradesOpenAt then now - done.UpgradesOpenAt else 0)
		local earned = done.Active + done.Passive
		local row = {
			rank, player.Name, scoreOf(player), done.Active, done.Passive, if earned > 0 then math.round(done.Active / earned * 100) else 0,
			done.PigeonsGained, done.PigeonsLost, done.ScatterGrabs, done.Espresso, done.Raids, done.Raided, math.round(upgrades),
		}
		table.insert(rows, row)
		print(string.format(
			"[FlockHeist] Report #%d %s (%d): growth %s, score %d, banking %d, income %d, active %d%%, pigeons +%d -%d, scatter grabs %d, espresso %d, raids %d, raided %d, upgrades open %ds",
			rank, player.Name, player.UserId, growth, table.unpack(row, 3)
		))
	end
	lastReport = { Growth = growth, Columns = REPORT_COLUMNS, Rows = rows }
end

-- Config.Match.Awards in order: each goes to the best player without an award yet (ties: higher rank).
local function assignAwards(ranked: { Player }): { [Player]: string }
	local given = {}
	for _, award in Config.Match.Awards do
		local best, bestValue = nil, 0
		for _, player in ranked do
			local value = if award.Stat == "Pigeons"
				then (player:GetAttribute("LiftLevel") or 1) - 1
				else actionsOf(player)[award.Stat]
			if not given[player] and value > bestValue then
				best, bestValue = player, value
			end
		end
		if best then
			given[best] = award.Label
		end
	end
	return given
end

-- The match log (both modes, for comparing chick mode with the Crumbs mode): one short block in the server output.
-- "Eaten" is Crumbs swallowed in chick mode and the whole score otherwise; values lost and gained are the stolen
-- trophies' Value (rarity included) in both modes.
local leaderAtCheck: Player? = nil -- the leader at Config.Match.LogLeaderCheckSeconds into the match
local leaderChecked = false
local function printLog(ranked: { Player })
	local chick = sharedFolder:GetAttribute("ChickMode") == true
	local raids = 0
	for _, player in ranked do
		raids += actionsOf(player).Raids
	end
	local winner = ranked[1]
	local checkAt = Config.Match.LogLeaderCheckSeconds
	print(string.format(
		"[FlockHeist] Log: %s mode, %d raids, leader at %d:%02d %s",
		if chick then "chick" else "crumbs", raids, checkAt // 60, checkAt % 60,
		if not leaderChecked then "(match too short)"
			elseif not leaderAtCheck then "nobody"
			else string.format("%s, %s", leaderAtCheck.Name, if leaderAtCheck == winner then "won" else "did not win")
	))
	for rank, player in ranked do
		local done = actionsOf(player)
		print(string.format(
			"[FlockHeist] Log #%d %s: score %d, banked %d, %s %d, lost %d, gained %d, raids %d/%d, nest avg %.1f, cravings fed %d/%d",
			rank, player.Name, scoreOf(player), done.Active, if chick then "eaten" else "earned",
			if chick then done.Swallowed else scoreOf(player), done.Lost, done.Gained, done.Raids, done.RaidTries,
			if done.PlateSamples > 0 then done.PlateSum / done.PlateSamples else 0,
			done.CravingsFed, done.CravingsOffered
		))
	end
end

-- Every LogSampleSeconds: count what rests on each nest; once, LogLeaderCheckSeconds in: note the leader.
local sinceSample = 0
local function sampleLog(dt: number, secondsIn: number)
	sinceSample += dt
	if sinceSample >= Config.Match.LogSampleSeconds then
		sinceSample = 0
		for _, player in Birds.all() do
			local nest = api.NestOf(player)
			if nest then
				local done = actionsOf(player)
				done.PlateSum += api.RestingCount(nest)
				done.PlateSamples += 1
			end
		end
	end
	if not leaderChecked and secondsIn >= Config.Match.LogLeaderCheckSeconds then
		leaderChecked, leaderAtCheck = true, leader
	end
end

local function endMatch()
	Guard.run("BeforeEnd", api.BeforeEnd) -- before `running` goes false: Crumbs it pays still count into the scores
	running = false
	Guard.run("OnMatchEnd", api.OnMatchEnd)
	Guard.run("Match report", printReport)
	Guard.run("Match log print", function()
		printLog(ranking())
	end)
	local results = {}
	local ranked = ranking()
	local awards = assignAwards(ranked)
	local playerRank = 0 -- XP and Feathers by place among players only; bots still take podium places
	for place, player in ranked do
		local score = scoreOf(player)
		if not Birds.isBot(player) then
			playerRank += 1
		end
		local reward = { Xp = 0, Feathers = 0, Saved = false } -- one player's failed reward must not stop the results
		Guard.run("Reward", function()
			reward = api.Reward(player, playerRank, score, actionsOf(player), place)
		end)
		table.insert(results, {
			UserId = player.UserId,
			Name = player.DisplayName,
			Score = score,
			Xp = reward.Xp,
			Feathers = reward.Feathers,
			LevelUp = reward.LevelUp,
			FirstToday = reward.FirstToday,
			Feast = reward.Feast, -- { Host, Xp, Feathers } when this match was a feast and they scored
			Award = awards[player],
			Saved = reward.Saved,
			Level = reward.Level,
			Bird = reward.Bird, -- chick mode: the grown-up bird this match earned (results reveal)
			Bot = Birds.isBot(player) or nil, -- the results list marks bots
			Hats = if actionsOf(player).HatsWorn > 0 then { Count = actionsOf(player).HatsWorn, Crumbs = actionsOf(player).HatBonus } else nil,
		})
	end
	leader = nil
	updateLeader() -- clears MatchLeader (LabelClient drops the crown)
	sharedFolder:SetAttribute("MatchLeader", nil)
	sharedFolder:SetAttribute("NextMatchAt", Workspace:GetServerTimeNow() + Config.Match.IntermissionSeconds)
	sharedFolder:SetAttribute("MatchState", "Intermission")
	api.SendResults(results)
	return results
end

-- Players ------------------------------------------------------------------

local function onPlayerAdded(player: Player)
	local stats = player:WaitForChild("leaderstats")
	local crumbs = stats:WaitForChild("Crumbs") :: IntValue
	local score = Instance.new("IntValue")
	score.Name = "Score"
	score.Parent = stats

	local last = crumbs.Value
	crumbs.Changed:Connect(function(value)
		local gain = value - last
		last = value
		if running and gain > 0 then
			score.Value += gain
		end
	end)

	-- Match report: pigeons are Lift levels above 1 (StatService's LiftLevel). The reset to 1 between
	-- matches happens while no match runs, so it is not counted.
	local lastLift = player:GetAttribute("LiftLevel") or 1
	player:GetAttributeChangedSignal("LiftLevel"):Connect(function()
		local level = player:GetAttribute("LiftLevel") or 1
		local change = level - lastLift
		lastLift = level
		if running and change ~= 0 then
			local done = actionsOf(player)
			if change > 0 then
				done.PigeonsGained += change
			else
				done.PigeonsLost -= change
			end
		end
	end)

	player.CharacterAdded:Connect(function(character)
		spawnAtNest(player, character)
	end)
	if player.Character then
		task.spawn(spawnAtNest, player, player.Character)
	end

	-- Catch-up only on the first join in a match: leaving and rejoining the same match gives none.
	-- A late joiner only joins more than LateJoinSeconds after the start; an earlier joiner is marked and gets none.
	if running and not joinedThisMatch[player.UserId] then
		joinedThisMatch[player.UserId] = true
		if os.clock() - startedAt <= Config.Match.LateJoinSeconds then
			return
		end
		actionsOf(player).LateJoin = true -- analytics: joined late
		local catchUp = math.floor(medianScore(player) * Config.Match.CatchUpShare)
		if catchUp > 0 then
			crumbs.Value += catchUp -- counts toward their score, like any Crumbs earned in the match
			api.Notify(player, string.format("Catch-up bonus +%d", catchUp))
		end
	end
end

-- Public API ---------------------------------------------------------------

-- Fresh loot of this Weight banked for `value` Crumbs each: one bank action for each carrier, their heaviest
-- bank so far, and the Crumbs for the report.
function MatchService.onBanked(carriers: { Player }, weight: number, value: number, food: string)
	if running then
		for _, player in carriers do
			local done = actionsOf(player)
			done.Banks += 1
			done.Banked[food] = (done.Banked[food] or 0) + 1
			done.Active += value
			done.BiggestBank = math.max(done.BiggestBank, weight)
		end
	end
end

-- A peck landed on another bird.
function MatchService.onPeckHit(pecker: Player)
	if running then
		actionsOf(pecker).PeckHits += 1
	end
end

-- A trophy was raided into someone's nest: one raid action for each thief, one "raided" for the victim.
function MatchService.onRaided(victim: Player, thieves: { Player }, value: number)
	if running then
		actionsOf(victim).Raided += 1
		actionsOf(victim).Lost += value
		for _, player in thieves do
			local done = actionsOf(player)
			done.Raids += 1
			done.Gained += value
			done.Victims[victim.DisplayName] = (done.Victims[victim.DisplayName] or 0) + value
		end
	end
end

-- A trophy was lifted off someone else's nest by `thief` (match log).
function MatchService.onRaidTry(thief: Player)
	if running then
		actionsOf(thief).RaidTries += 1
	end
end

-- Chick mode: the chick swallowed food worth `amount` Crumbs for `player` (match log).
function MatchService.onSwallowed(player: Player, amount: number, food: string, rarity: string)
	if running then
		local done = actionsOf(player)
		done.Swallowed += amount
		done.Food[food] = (done.Food[food] or 0) + amount
		done.Rarity[rarity] = (done.Rarity[rarity] or 0) + amount
	end
end

-- A mishap for the lifetime stats: "Swatted" (a human), "Hawked" (the hawk caught it), "Gulled" (the seagull took its cargo).
function MatchService.onMishap(player: Player, kind: string)
	if running then
		actionsOf(player)[kind] += 1
	end
end

-- Cravings (match log): one started for this bird's chick, or fed.
function MatchService.onCraving(player: Player, fed: boolean)
	if running then
		local done = actionsOf(player)
		if fed then
			done.CravingsFed += 1
		else
			done.CravingsOffered += 1
		end
	end
end

-- HatService: a hat swooped off a human or picked up.
function MatchService.onHat(player: Player)
	if running then
		actionsOf(player).HatsTaken += 1
	end
end

-- HatService.payout at the final whistle: hats worn and the Crumbs they paid (its own results line).
function MatchService.onHatBonus(player: Player, count: number, crumbs: number)
	if running then
		local done = actionsOf(player)
		done.HatsWorn, done.HatBonus = count, crumbs
	end
end

function MatchService.isRunning(): boolean
	return running
end

-- Golden Hour: Crumbs earned by banking (fresh loot, and the bonuses for banking a stolen trophy) are
-- multiplied from now on (1 = normal). Trophy income and spending are not affected.
function MatchService.setCrumbMultiplier(multiplier: number)
	crumbMultiplier = multiplier
end

function MatchService.bankMultiplier(): number
	return crumbMultiplier
end

-- Trophy income paid to `player` (match report).
function MatchService.onIncome(player: Player, amount: number)
	if running then
		actionsOf(player).Passive += amount
	end
end

-- An espresso cup was grabbed (match report).
function MatchService.onEspresso(player: Player)
	if running then
		actionsOf(player).Espresso += 1
	end
end

-- A pigeon was grabbed from a scattered flock (match report).
function MatchService.onScatterGrab(player: Player)
	if running then
		actionsOf(player).ScatterGrabs += 1
	end
end

-- The client opened or closed its Upgrades panel (match report). `open` comes from the client: checked.
function MatchService.setUpgradesOpen(player: Player, open: any)
	if not running or type(open) ~= "boolean" then
		return
	end
	local done = actionsOf(player)
	if open and not done.UpgradesOpenAt then
		done.UpgradesOpenAt = os.clock()
	elseif not open and done.UpgradesOpenAt then
		done.UpgradesSeconds += os.clock() - done.UpgradesOpenAt
		done.UpgradesOpenAt = nil
	end
end

-- The crown holder right now (nil if nobody has scored).
function MatchService.leader(): Player?
	return leader
end

-- Test aid: ends the current match now (the loop then runs the intermission as normal).
local forceEnd = false
function MatchService.endNow()
	forceEnd = true
end

-- Debug jump (MatchTimeline): the match ends `seconds` sooner, on the server and on every timer.
-- Negative seconds end it later (a longer match length).
local matchEndsAt = 0
local pausedLeft: number? = nil -- seconds left when an admin paused the timer; MatchPausedLeft for the HUD
function MatchService.skipClock(seconds: number)
	matchEndsAt -= seconds
	sharedFolder:SetAttribute("MatchEndsAt", (sharedFolder:GetAttribute("MatchEndsAt") or 0) - seconds)
	if pausedLeft then
		pausedLeft = math.max(0, pausedLeft - seconds)
		sharedFolder:SetAttribute("MatchPausedLeft", pausedLeft)
	end
end

-- Admin: stop or restart the match clock. The match cannot end while paused (End match still works).
-- Returns false if no match runs.
function MatchService.setPaused(on: boolean): boolean
	if not running then
		return false
	elseif on and not pausedLeft then
		pausedLeft = math.max(0, matchEndsAt - os.clock())
	elseif not on and pausedLeft then
		matchEndsAt = os.clock() + pausedLeft
		sharedFolder:SetAttribute("MatchEndsAt", Workspace:GetServerTimeNow() + pausedLeft)
		pausedLeft = nil
	end
	sharedFolder:SetAttribute("MatchPausedLeft", pausedLeft)
	return true
end

-- The match clock is ticking: a match runs and an admin has not paused it (chick mode's eat timers).
function MatchService.clockRunning(): boolean
	return running and pausedLeft == nil
end

-- Admin: the match length from now on, the running match included (it ends `seconds` after it started).
function MatchService.setLength(seconds: number)
	local change = seconds - Config.Match.LengthSeconds
	Config.Match.LengthSeconds = seconds -- the server's copy only; MatchTimeline's countdown reads it too
	if running then
		MatchService.skipClock(-change)
	end
end

function MatchService.lastReport()
	return lastReport
end

function MatchService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end

	Birds.onAdded(onPlayerAdded)
	Birds.onRemoving(function(player)
		actions[player] = nil
	end)

	task.spawn(function()
		while true do
			Guard.run("Match start", startMatch)
			matchEndsAt = os.clock() + Config.Match.LengthSeconds
			leaderChecked, leaderAtCheck, sinceSample = false, nil, 0
			while (pausedLeft or os.clock() < matchEndsAt) and not forceEnd do
				Guard.run("Leader", updateLeader)
				local dt = task.wait(Config.Match.LeaderTickSeconds)
				if not pausedLeft then
					Guard.run("Match log", sampleLog, dt, Config.Match.LengthSeconds - (matchEndsAt - os.clock()))
				end
			end
			forceEnd = false
			pausedLeft = nil
			sharedFolder:SetAttribute("MatchPausedLeft", nil)
			Guard.run("Match end", endMatch)
			-- The intermission, cut to ReadyStartSeconds once everyone in the menu is Ready.
			local nextAt = os.clock() + Config.Match.IntermissionSeconds
			local hurry = Config.Progress.ReadyStartSeconds
			while os.clock() < nextAt do
				local ready = false
				Guard.run("Ready check", function()
					ready = api.AllReady()
				end)
				if nextAt - os.clock() > hurry and ready then
					nextAt = os.clock() + hurry
					sharedFolder:SetAttribute("NextMatchAt", Workspace:GetServerTimeNow() + hurry)
				end
				task.wait(Config.Match.LeaderTickSeconds)
			end
		end
	end)
end

return MatchService
