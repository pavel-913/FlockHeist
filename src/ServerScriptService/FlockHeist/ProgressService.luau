--!nonstrict
-- ProgressService (match experiment): what a bird keeps between matches, and the between-matches menu's server side.
--
--   Rewards   at match end (MatchService): XP and Feathers from the score and the place (Config.Progress), Bird
--             Level from total XP, records, and the "Finish matches" quest.
--   Skills    owned node ids are saved; the nodes a bird plays with are fixed when its match starts, as the
--             Skills player attribute ("Thief1,Thief2"). Every effect reads it through Config.skill(player, id).
--   Choices   the selected species (Species attribute; placeholders, no abilities) applies at the same moment.
--   Looks     the equipped collar (Collar attribute, a Color3 or nil for the nest colour), trail (Trail attribute, an
--             id; BirdClient draws both) and squawk (Squawk attribute, a Config.Sounds name; Main plays it) apply at
--             once, also mid-match: they change nothing in play. An item the player cannot use now (a pass check
--             failed or pretend ownership ended) falls back to the slot's default without losing the saved choice.
--   Skills    off while Config.Skills.Enabled is false: no node applies (the Skills attribute stays empty), owned
--             nodes stay saved and points still come from the level.
--   Quests    Config.Quests, counted here (addQuest), paid in Feathers at the goal, reset each UTC day.
--             Config.WeeklyQuests (when Enabled) the same way, reset each Monday 00:00 UTC, plus the weekly chest
--             paid by itself once all of them are done. Each resets when it is next touched, so nothing runs on a timer.
--   Menu      InMenu and Ready player attributes. The menu opens for every player who joins (mid-match too: Play
--             spawns them into the running match) and after the results (Continue, or by itself after
--             ResultsSeconds). A bird in the menu has no character. At match start Ready birds spawn; the rest stay in
--             the menu and spawn when they press Play (no catch-up Crumbs: they were here at the start).
--   Remotes   Menu (client -> server: action, id), Progress (server -> client: the saved progress to draw).
--
-- The saved table is DataService's (DataService.data); everything here writes into it, so it is saved.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local here = script.Parent
local AlbumService = require(here:WaitForChild("AlbumService"))
local DataService = require(here:WaitForChild("DataService"))
local MatchService = require(here:WaitForChild("MatchService"))
local ShopService = require(here:WaitForChild("ShopService"))
local StatService = require(here:WaitForChild("StatService"))
local AntiCheat = require(here:WaitForChild("AntiCheat"))

local P = Config.Progress

local ProgressService = {}

local notify = function(_player: Player, _text: string, _kind: string?, _icon: string?) end
local progressRemote: RemoteEvent
local menuOpensAt = 0 -- os.clock() when this intermission's results give way to the menu for everyone

local function find(list, id: any)
	for _, item in list do
		if item.Id == id then
			return item
		end
	end
	return nil
end

local function owns(owned: { string }, item): boolean
	return item.Price == 0 or table.find(owned, item.Id) ~= nil
end

-- Today's quest table: a new UTC day starts every quest again.
local function questsOf(data)
	local day = os.time() // 86400
	if data.Quests.Day ~= day then
		data.Quests = { Day = day, Progress = {}, Paid = {} }
	end
	return data.Quests
end

-- This week's quest table. data.Weekly is not in DataService's template: it is only written while weekly quests are on.
local function weeklyOf(data)
	local week = Config.weekOf(os.time())
	if not data.Weekly or data.Weekly.Week ~= week then
		data.Weekly = { Week = week, Progress = {}, Paid = {}, ChestPaid = false }
	end
	return data.Weekly
end

local function push(player: Player, data)
	questsOf(data)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("Level", data.Level)
	progressRemote:FireClient(player, {
		XP = data.XP,
		Level = data.Level,
		Feathers = data.Feathers,
		Skills = data.Skills,
		Species = data.Species,
		Cosmetics = data.Cosmetics,
		Records = data.Records,
		Stats = data.Stats,
		Birds = data.Birds, -- the album (MatchClient)
		Settings = data.Settings, -- SettingsClient (checked values only)
		Quests = data.Quests,
		Shop = ShopService.state(player), -- owned passes and feast tokens waiting
		Weekly = if Config.WeeklyQuests.Enabled then weeklyOf(data) else nil,
	})
end

-- Returns the new Bird Level if this XP reached one.
local function addXp(player: Player, data, amount: number): number?
	data.XP += amount
	local level = Config.levelFor(data.XP)
	local up = level > data.Level
	data.Level = level
	if up then
		notify(player, string.format("Level up! Bird Level %d", level), "Reward", "Star")
	end
	return if up then level else nil
end

-- The equipped item of one slot if this player can use it now, else the slot's default.
local function equipped(player: Player, data, list, id: string)
	local item = find(list, id)
	return if item and ShopService.canUse(player, item, data.Cosmetics.Owned) then item else list[1]
end

-- Collar, trail and squawk: looks and sound only, so they apply at once.
local function applyLooks(player: Player, data)
	local looks = data.Cosmetics
	player:SetAttribute("Collar", equipped(player, data, Config.Cosmetics, looks.Selected).Color)
	player:SetAttribute("Trail", equipped(player, data, Config.Trails, looks.Trail).Id)
	player:SetAttribute("Squawk", equipped(player, data, Config.Squawks, looks.Squawk).Sound)
end

-- The saved choices become this match's: skills, species, looks. `starting`: the bird enters a running match
-- now, so "start with a pigeon" is given.
local function apply(player: Player, data, starting: boolean)
	player:SetAttribute("Skills", if Config.Skills.Enabled then table.concat(data.Skills, ",") else nil)
	player:SetAttribute("Species", data.Species.Selected)
	applyLooks(player, data)
	if starting then
		StatService.addPigeons(player, Config.skill(player, "Hauler2") or 0)
	end
end

local function setMenu(player: Player, open: boolean)
	player:SetAttribute("InMenu", open or nil)
	player:SetAttribute("Ready", nil)
	if open and player.Character then
		player.Character:Destroy() -- no bird while in the menu; it spawns on Ready or Play
		player.Character = nil
	end
end

-- Opens the menu for a bird that may have it now: on joining, always; otherwise only between matches.
local function openMenu(player: Player, joining: boolean?)
	local data = DataService.data(player)
	if data and (joining or not MatchService.isRunning()) and not player:GetAttribute("InMenu") then
		setMenu(player, true)
		push(player, data)
	end
end

-- Menu actions --------------------------------------------------------------
-- Each: (player, data, id). `id` comes from the client: checked. Only while the player is in the menu.

local function buy(data, list, owned: { string }, id: any): boolean
	local item = find(list, id)
	if not item or not item.Price or owns(owned, item) or data.Feathers < item.Price then -- no Price: a pass item
		return false
	end
	data.Feathers -= item.Price
	table.insert(owned, item.Id)
	return true
end

local function choose(list, slot, id: any)
	local item = find(list, id)
	if item and owns(slot.Owned, item) then
		slot.Selected = item.Id
	end
end

local ACTIONS = {
	Ready = function(player)
		player:SetAttribute("Ready", not player:GetAttribute("Ready") or nil)
	end,
	Play = function(player, data) -- still in the menu after the match started
		if MatchService.isRunning() then
			setMenu(player, false)
			apply(player, data, true)
			task.spawn(player.LoadCharacter, player) -- MatchService puts it on its nest
		end
	end,
	BuyNode = function(_, data, id)
		if not Config.Skills.Enabled and Config.AntiCheat.Enabled then
			return -- the tree is hidden: a client cannot spend points on it either
		end
		local node = type(id) == "string" and Config.SkillNodes[id]
		if not node or table.find(data.Skills, id) or (node.Prev and not table.find(data.Skills, node.Prev)) then
			return
		end
		if Config.skillPoints(data.Level) - Config.pointsSpent(data.Skills) >= node.Cost then
			table.insert(data.Skills, id)
		end
	end,
	ResetSkills = function(_, data)
		if not Config.Skills.Enabled and Config.AntiCheat.Enabled then
			return
		end
		data.Skills = {}
	end,
	BuySpecies = function(_, data, id)
		buy(data, Config.Species, data.Species.Owned, id)
	end,
	SelectSpecies = function(_, data, id)
		choose(Config.Species, data.Species, id)
	end,
	BuyCosmetic = function(_, data, id)
		buy(data, Config.Cosmetics, data.Cosmetics.Owned, id)
	end,
	SelectCosmetic = function(player, data, id)
		local item = find(Config.Cosmetics, id)
		if item and ShopService.canUse(player, item, data.Cosmetics.Owned) then
			data.Cosmetics.Selected = item.Id
			applyLooks(player, data)
		end
	end,
	SelectTrail = function(player, data, id)
		local item = find(Config.Trails, id)
		if item and ShopService.canUse(player, item, data.Cosmetics.Owned) then
			data.Cosmetics.Trail = item.Id
			applyLooks(player, data)
		end
	end,
	SelectSquawk = function(player, data, id)
		local item = find(Config.Squawks, id)
		if item and ShopService.canUse(player, item, data.Cosmetics.Owned) then
			data.Cosmetics.Squawk = item.Id
			applyLooks(player, data)
		end
	end,
	BuyProduct = function(player, _, key)
		ShopService.prompt(player, key)
	end,
}

local function onMenu(player: Player, action: any, id: any, value: any)
	local data = DataService.data(player) -- an unsaved copy too: settings then last the session
	if not data then
		return
	elseif action == "State" then -- the client started after the first push
		push(player, data)
	elseif action == "Open" then -- Continue on the results screen
		openMenu(player)
	elseif action == "Setting" then -- any time, a match too; the client already applied it, so no push
		if Config.Settings.Enabled and Config.settingValid(id, value) then
			data.Settings[id] = value
		end
	elseif action == "ShowTips" and Config.Settings.Enabled then
		-- Only the tips (GuideClient runs while Guide is true): no first-timer start, fry, shield or seagull grace,
		-- since GuideDone stays true. Main clears Guide at the whistle, so they show for this or the next match.
		player:SetAttribute("Guide", true)
	elseif player:GetAttribute("InMenu") and type(action) == "string" and ACTIONS[action] then
		ACTIONS[action](player, data, id)
		push(player, data)
	end
end

-- Public API ---------------------------------------------------------------

-- Pass ownership or feast tokens changed (ShopService): looks and the menu follow.
function ProgressService.refresh(player: Player)
	local data = DataService.data(player)
	if data and progressRemote then
		applyLooks(player, data)
		push(player, data)
	end
end

-- DataService loaded this player's profile.
function ProgressService.onLoaded(player: Player)
	local data = DataService.data(player)
	if not data then
		return
	end
	data.Level = Config.levelFor(data.XP) -- profiles from before levels, or a retuned LevelXp table
	apply(player, data, MatchService.isRunning())
	push(player, data)
	if not data.GuideDone and Config.Guide.AirStart and MatchService.isRunning() then
		ACTIONS.Play(player, data) -- a first-timer skips the menu: straight into the running match, mid-heist (FirstMinute)
	else
		openMenu(player, true) -- every other player joins into the menu
	end
end

-- Match start, for each player. Returns true if the bird spawns now; false if it stays in the menu (not Ready).
function ProgressService.onMatchStart(player: Player): boolean
	local data = DataService.data(player)
	local firstTimer = data and not data.GuideDone and Config.Guide.AirStart -- never kept waiting in the menu
	if player:GetAttribute("InMenu") and not player:GetAttribute("Ready") and not firstTimer then
		return false
	end
	setMenu(player, false)
	if data then
		apply(player, data, true)
	end
	return true
end

-- The match ended (after the rewards): the menu opens for everyone still on the results after ResultsSeconds.
function ProgressService.onMatchEnd()
	menuOpensAt = os.clock() + P.ResultsSeconds
	task.delay(P.ResultsSeconds, function()
		for _, player in Players:GetPlayers() do
			openMenu(player)
		end
	end)
end

-- Is everyone in the menu Ready? Never before the results have given way to the menu.
function ProgressService.allReady(): boolean
	if os.clock() < menuOpensAt then
		return false
	end
	local any = false
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("InMenu") then
			if not player:GetAttribute("Ready") then
				return false
			end
			any = true
		end
	end
	return any
end

-- Match end: XP and Feathers for this place and score, records and the matches quest.
-- Returns { Xp, Feathers, LevelUp (the new level, if any), Saved } for the results screen.
-- XP for a finished match. A score of 0 earns nothing; `first`: the first scoring match today.
local function matchXp(score: number, rank: number, first: boolean): number
	if score <= 0 then
		return 0
	end
	return (score // P.CrumbsPerXp + P.FinishXp + (P.PlaceXp[rank] or 0)) * (if first then P.FirstMatchXp else 1)
end

-- `done`: MatchService's counts for this match; `place`: overall place (bots included); `chick`: chick mode ran.
function ProgressService.reward(player: Player, rank: number, score: number, done, place: number, chick: boolean)
	local placed = score > 0 -- standing still earns no bonus
	local feathers = score // P.CrumbsPerFeather + (if placed then P.PlaceFeathers[rank] or 0 else 0)
	local data = DataService.data(player)
	-- Feast for All: +Bonus XP and Feathers after every other bonus, for a score above 0. Never touches the score.
	local host = ShopService.feast()
	local function feastOf(xp: number)
		if not host or not placed then
			return nil
		end
		return { Host = host.Name, Xp = math.floor(xp * Config.Feast.Bonus), Feathers = math.floor(feathers * Config.Feast.Bonus) }
	end
	if not data then
		local xp = matchXp(score, rank, false)
		local bonus = feastOf(xp)
		return { Xp = xp + (if bonus then bonus.Xp else 0), Feathers = feathers + (if bonus then bonus.Feathers else 0), Feast = bonus, Saved = false }
	end
	-- The first scoring match of the UTC day: kept with the quests, which reset each day.
	local quests = questsOf(data)
	local first = placed and not quests.Played
	quests.Played = quests.Played or placed
	local xp = matchXp(score, rank, first)
	local bonus = feastOf(xp)
	if bonus then
		xp += bonus.Xp
		feathers += bonus.Feathers
	end
	data.Feathers += feathers
	local levelUp = addXp(player, data, xp)
	local records = data.Records
	records.Matches += 1
	records.Wins += if rank == 1 and placed then 1 else 0
	records.BestScore = math.max(records.BestScore, score)
	local stats = data.Stats -- lifetime counters
	stats.MatchesPlayed += 1
	stats.MatchesWon += if rank == 1 and placed then 1 else 0
	for food, count in done.Banked do
		stats.Banked[food] = (stats.Banked[food] or 0) + count
	end
	stats.RaidsCompleted += done.Raids
	stats.TimesRaided += done.Raided
	stats.TimesSwatted += done.Swatted
	stats.HawkCaught += done.Hawked
	stats.SeagullLost += done.Gulled
	stats.HeaviestBank = math.max(stats.HeaviestBank, done.BiggestBank)
	stats.CravingsFed = (stats.CravingsFed or 0) + done.CravingsFed
	stats.HatsTaken = (stats.HatsTaken or 0) + done.HatsTaken
	local bird = if chick then AlbumService.hatch(done, score, place, os.time()) else nil
	local reveal = nil
	if bird then
		reveal = { Kind = bird.Kind, Rarity = bird.Rarity, Size = bird.Size, Champion = bird.Champion, New = AlbumService.add(data.Birds, bird) }
	end
	ProgressService.addQuest(player, "Matches", 1) -- pushes
	DataService.save(player)
	return { Xp = xp, Feathers = feathers, LevelUp = levelUp, FirstToday = first, Feast = bonus, Level = data.Level, Bird = reveal, Saved = DataService.isSaving(player) }
end

-- Counts `amount` of `stat` into one quest table (daily or weekly); a quest reaching its goal pays its Feathers once.
local function count(player: Player, data, list, quests, stat: string, amount: number)
	for _, quest in list do
		if quest.Stat == stat and not quests.Paid[quest.Id] then
			local done = math.min(quest.Goal, (quests.Progress[quest.Id] or 0) + amount)
			quests.Progress[quest.Id] = done
			if done >= quest.Goal then
				quests.Paid[quest.Id] = true
				data.Feathers += quest.Feathers
				notify(player, string.format("Quest done! +%d Feathers", quest.Feathers), "Reward", "Feather")
			end
		end
	end
end

-- `amount` more of a quest stat (Config.Quests' Stat), for the daily and, when on, the weekly quests.
function ProgressService.addQuest(player: Player, stat: string, amount: number)
	local data = DataService.data(player)
	if not data then
		return
	end
	count(player, data, Config.Quests, questsOf(data), stat, amount)
	local W = Config.WeeklyQuests
	if W.Enabled then
		local weekly = weeklyOf(data)
		count(player, data, W.List, weekly, stat, amount)
		local all = true
		for _, quest in W.List do
			all = all and weekly.Paid[quest.Id] == true
		end
		if all and not weekly.ChestPaid then
			weekly.ChestPaid = true
			data.Feathers += W.ChestFeathers
			notify(player, string.format("Weekly chest! +%d Feathers", W.ChestFeathers), "Reward", "Feather")
		end
	end
	push(player, data)
end

-- Admin panel. Each returns the text for the admin.
function ProgressService.adminGive(player: Player, kind: string, amount: number): string
	local data = DataService.data(player)
	if not data then
		return "Profile not loaded"
	end
	if kind == "XP" then
		addXp(player, data, amount)
	else
		data.Feathers += amount
	end
	push(player, data)
	return string.format("+%d %s (level %d, %d XP, %d Feathers)", amount, kind, data.Level, data.XP, data.Feathers)
end

function ProgressService.adminReset(player: Player): string
	if not DataService.resetProgress(player) then
		return "Profile not loaded"
	end
	push(player, DataService.data(player))
	return "Profile reset (this match keeps its skills; the first-match guide is back)"
end

-- Admin: a random bird for the album (a test record; it never affects play).
function ProgressService.adminGrantBird(player: Player): string
	local data = DataService.data(player)
	if not data then
		return "Profile not loaded"
	end
	local kinds, tiers = Config.Collection.Kinds, Config.Rarity.Tiers
	local food, rarity = kinds[math.random(#kinds)].Food, tiers[math.random(#tiers)].Id
	local score = math.random(Config.Collection.MinScore, Config.Chick.FullSizeScore)
	local bird = AlbumService.hatch({ Food = { [food] = score }, Rarity = { [rarity] = score }, Victims = {} }, score, 1, os.time())
	local new = AlbumService.add(data.Birds, bird)
	push(player, data)
	return string.format("%s%s (%s)", Config.birdName(food, bird.Rarity), if new then " NEW" else "", bird.Size)
end

function ProgressService.adminUnlockAll(player: Player): string
	local data = DataService.data(player)
	if not data then
		return "Profile not loaded"
	end
	data.Skills = {}
	for _, branch in ipairs(Config.Skills) do
		for _, node in branch.Nodes do
			table.insert(data.Skills, node.Id)
		end
	end
	push(player, data)
	return "All nodes owned (they apply from the next match)"
end

function ProgressService.init(options)
	notify = options.Notify or notify
	local remotes = sharedFolder:WaitForChild("Remotes")
	progressRemote = Instance.new("RemoteEvent")
	progressRemote.Name = "Progress" -- server -> client: the saved progress (XP, Level, Feathers, Skills, ...)
	progressRemote.Parent = remotes
	local menuRemote = Instance.new("RemoteEvent")
	menuRemote.Name = "Menu" -- client -> server: (action, id); see ACTIONS, plus "State" and "Open"
	AntiCheat.connect(menuRemote, onMenu)
	menuRemote.Parent = remotes

	-- A character that spawns for a bird in the menu (joining in the intermission) goes again.
	local function track(player: Player)
		player.CharacterAdded:Connect(function(character)
			if player:GetAttribute("InMenu") then
				task.defer(function()
					if player:GetAttribute("InMenu") and player.Character == character then
						character:Destroy()
						player.Character = nil
					end
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(track)
	for _, player in Players:GetPlayers() do
		track(player)
	end
end

-- Self-check: every node's Prev exists, and the level maths.
for id, node in Config.SkillNodes do
	assert(node.Prev == nil or Config.SkillNodes[node.Prev], "Skill node " .. id .. " needs a missing node")
end
assert(matchXp(0, 1, true) == 0 and matchXp(500, 1, false) == 50 + P.FinishXp + P.PlaceXp[1] and matchXp(500, 4, true) == (50 + P.FinishXp) * P.FirstMatchXp, "match XP self-check")
assert(Config.levelFor(0) == 1 and Config.levelFor(P.LevelXp[2]) == 2 and Config.skillPoints(1) == P.PointsPerLevel, "level self-check")
assert(Config.SkillNodes.Thief1.Cost == P.NodeCost and Config.pointsSpent({ "Thief1", "Thief2", "Nope" }) == 3 * P.NodeCost, "node cost self-check")

return ProgressService
