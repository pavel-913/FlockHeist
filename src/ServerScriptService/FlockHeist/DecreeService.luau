--!nonstrict
-- DecreeService (Config.Decrees; how to add one: docs/02 Build/How to/Add a decree.md): one silly rule for a whole
-- match. The same rule applies to every bird; nothing here is sold.
--
--   Choosing  at the results, the winner (a real player) gets Config.Decrees.Cards random decree cards for
--             ChoiceSeconds through the Decree remote; the pick is the next match's decree. No pick (a bot won, no
--             answer): RandomChance of a random decree, else none. An admin's force() wins over both. A server's
--             first match has none.
--   Running   at match start the decree's module (Decrees/<Id>.luau, registered by name) gets start(decree); at the
--             final whistle stop(decree), then everything changed through decree.Set and decree.SetAttribute is put
--             back in reverse order. decree = { Id, Def (its Config entry), Shared (ReplicatedStorage.FlockHeist),
--             Api, Set(table or Instance, key, value), SetAttribute(instance, name, value) }.
--   Showing   the Decree attribute (Id) on ReplicatedStorage.FlockHeist (HudClient: the icon by the timer), a green
--             toast for everyone at the start, and the decree_started analytics event.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Birds = require(script.Parent:WaitForChild("Birds"))
local Analytics = require(script.Parent:WaitForChild("Analytics"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))

local DecreeService = {}

local modules = {} -- decree Id -> module
for _, module in script.Parent:WaitForChild("Decrees"):GetChildren() do
	modules[module.Name] = require(module)
end

-- Filled by init (Main): the services a decree reaches.
local api = {
	SetHumanLook = function(_bodyScale: number, _headScale: number) end, -- HumanService.setLook
	SetLocksOff = function(_reason: string?) end, -- NestService.setDecreeLocksOff
	NotifyAll = function(_text: string, _kind: string?) end,
	Notify = function(_player: Player, _text: string, _kind: string?) end,
	Config = Config, -- for decrees that change Config values through decree.Set
	Birds = Birds,
}

local matches = 0 -- matches started in this server
local current = nil -- the running decree
local picked: { Id: string, By: string }? = nil -- the winner's pick for the next match
local forced: string? = nil -- admin: the next match's decree
local offer: { Player: Player, Ids: { string }, Until: number }? = nil
local told: { [Player]: boolean } = {} -- players who saw this match's decree toast

local function randomIds(count: number): { string }
	local ids = {}
	for _, id in Config.Decrees.Order do
		if not Config.Decrees.OutOfPool[id] then
			table.insert(ids, id)
		end
	end
	for i = #ids, 2, -1 do
		local j = math.random(i)
		ids[i], ids[j] = ids[j], ids[i]
	end
	return { table.unpack(ids, 1, math.min(count, #ids)) }
end

local function stop()
	local decree = current
	if not decree then
		return
	end
	current = nil
	local ok, err = pcall(decree.Module.stop, decree) -- a broken decree must never stop the match loop
	if not ok then
		warn("[FlockHeist] Decree " .. decree.Id .. " stop failed: " .. tostring(err))
	end
	for i = #decree.Undo, 1, -1 do -- runs even after a failed stop
		pcall(decree.Undo[i])
	end
	sharedFolder:SetAttribute("Decree", nil)
end

local function start(id: string, by: string?)
	local def = Config.Decrees.List[id]
	local module = modules[id]
	if not def or not module then
		warn("[FlockHeist] Unknown decree: " .. tostring(id))
		return
	end
	local decree = { Id = id, Def = def, Module = module, Shared = sharedFolder, Api = api, Undo = {} }
	function decree.Set(target, key: string, value)
		local old = target[key]
		table.insert(decree.Undo, function()
			target[key] = old
		end)
		target[key] = value
	end
	function decree.SetAttribute(instance: Instance, name: string, value)
		local old = instance:GetAttribute(name)
		table.insert(decree.Undo, function()
			instance:SetAttribute(name, old)
		end)
		instance:SetAttribute(name, value)
	end
	decree.Text = if by then string.format(Config.Decrees.ToastBy, def.Name, by) else string.format(Config.Decrees.Toast, def.Name)
	current = decree
	local ok, err = pcall(module.start, decree)
	if not ok then
		warn("[FlockHeist] Decree " .. id .. " start failed: " .. tostring(err))
		stop() -- put back whatever it had set
		return
	end
	sharedFolder:SetAttribute("Decree", id)
	table.clear(told)
	for _, player in Players:GetPlayers() do
		if player.Character then -- in the park; the rest get it when they enter (onEntered)
			told[player] = true
			api.Notify(player, decree.Text, "Decree")
		end
		Analytics.event(player, "decree_started", id)
	end
end

-- A bird spawned into the running match (MatchService's OnEntered): a player still in the menu at the start sees
-- the decree toast once, on entering.
function DecreeService.onEntered(player: Player)
	if current and not told[player] then
		told[player] = true
		api.Notify(player, current.Text, "Decree")
	end
end

-- Match start (MatchService's OnMatchStart): the decree for this match, if any.
function DecreeService.startMatch()
	stop()
	matches += 1
	local D = Config.Decrees
	local choice, by = forced, nil
	if not choice and picked then
		choice, by = picked.Id, picked.By
	end
	if offer and offer.Player.Parent == Players then
		sharedFolder.Remotes.Decree:FireClient(offer.Player, {}, 0) -- an empty list closes cards still showing
	end
	forced, picked, offer = nil, nil, nil
	if not D.Enabled or matches == 1 and not choice then
		return
	end
	if not choice and math.random() < D.RandomChance then
		choice = randomIds(1)[1]
	end
	if choice then
		start(choice, by)
	end
end

-- The final whistle (MatchService's OnMatchEnd): the decree ends and everything it changed is put back.
function DecreeService.stopMatch()
	stop()
end

-- The results (MatchService's SendResults): a real winner gets the cards once the podium has shown.
function DecreeService.offer(results)
	local first = results[1]
	local winner = first and not first.Bot and Players:GetPlayerByUserId(first.UserId)
	if not Config.Decrees.Enabled or not winner then
		return
	end
	local D = Config.Decrees
	local at = matches
	task.delay(Config.Progress.ResultsSeconds, function()
		-- The break can end early (everyone Ready): no cards once the next match has started.
		if winner.Parent ~= Players or matches ~= at or sharedFolder:GetAttribute("MatchState") ~= "Intermission" then
			return
		end
		local ids = randomIds(D.Cards)
		offer = { Player = winner, Ids = ids, Until = os.clock() + D.ChoiceSeconds + D.ChoiceGraceSeconds }
		sharedFolder.Remotes.Decree:FireClient(winner, ids, D.ChoiceSeconds)
	end)
end

-- The winner tapped a card (the Decree remote).
local function onChoice(player: Player, id: any)
	if not offer or offer.Player ~= player or os.clock() > offer.Until or not table.find(offer.Ids, id) then
		return
	end
	offer = nil
	picked = { Id = id, By = player.DisplayName }
	api.Notify(player, string.format(Config.Decrees.PickedToast, Config.Decrees.List[id].Name), "Decree")
end

-- Admin: the next match's decree (an Id, or nil to clear).
function DecreeService.force(id: string?): string
	if id ~= nil and not Config.Decrees.List[id] then
		return Config.Decrees.ForceUnknown
	end
	forced = id
	return if id then string.format(Config.Decrees.ForceNext, Config.Decrees.List[id].Name) else Config.Decrees.ForceNone
end

function DecreeService.state()
	return { Current = current and current.Id, Forced = forced }
end

function DecreeService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	local remote = Instance.new("RemoteEvent")
	remote.Name = "Decree" -- server -> winner: (card Ids, seconds); winner -> server: the chosen Id
	AntiCheat.connect(remote, onChoice)
	remote.Parent = sharedFolder:WaitForChild("Remotes")
	Birds.onRemoving(function(player)
		told[player] = nil
		if offer and offer.Player == player then
			offer = nil
		end
	end)
end

-- Self-check: every listed decree has a module and a Config entry.
for _, id in Config.Decrees.Order do
	assert(modules[id] and Config.Decrees.List[id], "DecreeService self-check: decree " .. id .. " needs a module and a Config entry")
end
for id in Config.Decrees.OutOfPool do
	assert(Config.Decrees.List[id], "DecreeService self-check: OutOfPool names an unknown decree " .. id)
end

return DecreeService
