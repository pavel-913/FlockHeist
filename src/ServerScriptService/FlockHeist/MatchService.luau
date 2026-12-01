--!nonstrict
-- MatchService (match experiment): server-wide matches of Config.Match.LengthSeconds, then an
-- intermission, then the next match.
--
--   Start     everyone's Crumbs and score go to 0, stat levels reset to 1, every nest is emptied,
--             and everyone respawns at their nest. Saved data (XP) is untouched.
--   Score     Crumbs earned this match, kept in leaderstats.Score. Any rise in Crumbs while a match
--             runs adds to it; spending lowers Crumbs but never the score.
--   Leader    the highest score wears a crown visible across the map (ties keep the current leader).
--   End       ranking, XP by placement and actions (saved by DataService), results sent to every client.
--             Awards (Config.Match.Awards): at most one per player, +AwardXp each.
--   Late join a player who first joins mid-match gets CatchUpShare of the median score in Crumbs (once per match). Their nest
--             already has the join shield (Config.Raid.JoinProtectSeconds).
--
-- Match state for clients lives as attributes on ReplicatedStorage.FlockHeist:
--   MatchState ("Running" or "Intermission"), MatchEndsAt and NextMatchAt (server time), MatchLeader (UserId).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local MatchService = {}

local running = false
local crumbMultiplier = 1 -- Golden Hour: every Crumb earned is multiplied by this
local leader: Player? = nil
local crown: BillboardGui? = nil
local actions: { [Player]: { Banks: number, Raids: number, PeckHits: number, BiggestBank: number } } = {}
local joinedThisMatch: { [number]: boolean } = {} -- UserIds that already had their chance at catch-up Crumbs

local api = {
	ResetWorld = function() end, -- empty every nest, send loot home
	OnMatchStart = function() end, -- start the match arc (MatchTimeline)
	OnMatchEnd = function() end, -- clear what must not last into the break (rare spawns)
	ResetStats = function(_player: Player) end, -- stat levels back to 1
	NestOf = function(_player: Player)
		return nil
	end,
	AddXp = function(_player: Player, _amount: number): boolean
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
	actions[player] = actions[player] or { Banks = 0, Raids = 0, PeckHits = 0, BiggestBank = 0 }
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
	for _, player in Players:GetPlayers() do
		if player ~= exclude then
			table.insert(scores, scoreOf(player))
		end
	end
	return median(scores)
end

-- Highest score first; equal scores by UserId, the same order MatchClient's leaderboard uses.
local function ranking(): { Player }
	local list = Players:GetPlayers()
	table.sort(list, function(a, b)
		local sa, sb = scoreOf(a), scoreOf(b)
		if sa ~= sb then
			return sa > sb
		end
		return a.UserId < b.UserId
	end)
	return list
end

local function spawnAtNest(player: Player, character: Model)
	local nest = api.NestOf(player)
	if nest and character:WaitForChild("HumanoidRootPart", 5) then
		character:PivotTo(CFrame.new(nest.Top + Vector3.new(0, 4, 0)))
	end
end

-- Crown -------------------------------------------------------------------

local function makeCrown(): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "LeaderCrown"
	gui.Size = UDim2.fromOffset(56, 56) -- fixed pixels, so it reads at any distance
	gui.StudsOffset = Vector3.new(0, Config.Match.CrownHeight, 0)
	gui.AlwaysOnTop = false -- nothing shows through walls but the threat icon and the own-nest pointer
	gui.MaxDistance = math.huge
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.Text = "👑"
	label.TextColor3 = Color3.fromRGB(255, 210, 60)
	label.Parent = gui
	return gui
end

local function updateLeader()
	local best, bestScore = leader, if leader and leader.Parent then scoreOf(leader) else 0
	if best and not best.Parent then
		best = nil
	end
	for _, player in Players:GetPlayers() do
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
	-- The crown sits on the leader's head; it dies with the character, so make a new one when needed.
	local head = leader and leader.Character and leader.Character:FindFirstChild("Head")
	if not head then
		if crown then
			crown:Destroy()
			crown = nil
		end
		return
	end
	if not crown or crown.Parent == nil then
		crown = makeCrown()
	end
	if crown.Parent ~= head then
		crown.Parent = head
	end
end

-- Match loop ---------------------------------------------------------------

local function startMatch()
	api.ResetWorld()
	table.clear(actions)
	table.clear(joinedThisMatch)
	for _, player in Players:GetPlayers() do
		local score, crumbs = stat(player, "Score"), stat(player, "Crumbs")
		if crumbs then
			crumbs.Value = 0
		end
		if score then
			score.Value = 0
		end
		api.ResetStats(player)
		joinedThisMatch[player.UserId] = true
		task.spawn(player.LoadCharacter, player) -- CharacterAdded puts them on their nest
	end
	leader = nil
	sharedFolder:SetAttribute("MatchLeader", nil)
	sharedFolder:SetAttribute("MatchEndsAt", Workspace:GetServerTimeNow() + Config.Match.LengthSeconds)
	sharedFolder:SetAttribute("MatchState", "Running")
	running = true
	api.OnMatchStart()
	local length = Config.Match.LengthSeconds
	api.NotifyAll(string.format("New match! Earn the most Crumbs in %d:%02d.", length // 60, length % 60))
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

local function endMatch()
	running = false
	api.OnMatchEnd()
	local xp = Config.Match.Xp
	local results = {}
	local ranked = ranking()
	local awards = assignAwards(ranked)
	for rank, player in ranked do
		local score = scoreOf(player)
		local done = actionsOf(player)
		local earned = 0
		if score > 0 then -- standing still earns nothing
			earned = (xp.Place[rank] or 0) + xp.Finish + done.Banks * xp.PerBank + done.Raids * xp.PerRaid
		end
		if awards[player] then
			earned += Config.Match.AwardXp
		end
		local saved = earned > 0 and api.AddXp(player, earned)
		table.insert(results, {
			UserId = player.UserId,
			Name = player.DisplayName,
			Score = score,
			Xp = earned,
			Award = awards[player],
			Saved = saved,
		})
	end
	leader = nil
	updateLeader() -- removes the crown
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
	local bonusOwed = 0 -- Crumbs this handler added itself (Golden Hour), so they are not multiplied again
	crumbs.Changed:Connect(function(value)
		local gain = value - last
		last = value
		if not running or gain <= 0 then
			return
		end
		score.Value += gain
		local own = math.min(gain, bonusOwed)
		bonusOwed -= own
		-- shortcut: a real gain that lands while a bonus change is still queued is taken for the bonus and
		-- not doubled. Rare (needs two gains in one frame); double at each payout instead if it matters.
		local extra = math.floor((gain - own) * (crumbMultiplier - 1))
		if extra > 0 then
			bonusOwed += extra
			crumbs.Value += extra
		end
	end)

	player.CharacterAdded:Connect(function(character)
		spawnAtNest(player, character)
	end)
	if player.Character then
		task.spawn(spawnAtNest, player, player.Character)
	end

	-- Catch-up only on the first join in a match: leaving and rejoining the same match gives none.
	if running and not joinedThisMatch[player.UserId] then
		joinedThisMatch[player.UserId] = true
		local catchUp = math.floor(medianScore(player) * Config.Match.CatchUpShare)
		if catchUp > 0 then
			crumbs.Value += catchUp -- counts toward their score, like any Crumbs earned in the match
			api.Notify(player, string.format("Match in progress! Catch-up bonus: +%d Crumbs.", catchUp))
		end
	end
end

-- Public API ---------------------------------------------------------------

-- Fresh loot of this Weight banked: one bank action for each carrier, and their heaviest bank so far.
function MatchService.onBanked(carriers: { Player }, weight: number)
	if running then
		for _, player in carriers do
			local done = actionsOf(player)
			done.Banks += 1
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

-- A trophy was raided into someone's nest: one raid action for each thief.
function MatchService.onRaided(thieves: { Player })
	if running then
		for _, player in thieves do
			actionsOf(player).Raids += 1
		end
	end
end

function MatchService.isRunning(): boolean
	return running
end

-- Golden Hour: every Crumb earned from now on is multiplied (1 = normal). Spending is not affected.
function MatchService.setCrumbMultiplier(multiplier: number)
	crumbMultiplier = multiplier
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

function MatchService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		actions[player] = nil
	end)

	task.spawn(function()
		while true do
			startMatch()
			local endsAt = os.clock() + Config.Match.LengthSeconds
			while os.clock() < endsAt and not forceEnd do
				updateLeader()
				task.wait(Config.Match.LeaderTickSeconds)
			end
			forceEnd = false
			endMatch()
			task.wait(Config.Match.IntermissionSeconds)
		end
	end)
end

return MatchService
