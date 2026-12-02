--!nonstrict
-- MatchTimeline (match experiment): the arc of one match. Config.Timeline.Schedule says when each
-- event fires, in seconds after the match starts:
--
--   CalmOver      Order Up and the seagull may start (CalmOver folder attribute)
--   Rare          the first announced rare spawn
--   WorldEvent    one of Config.Timeline.WorldEventPool (WorldEvents)
--   PestControl   the exterminator visits the leader's nest (PestControl)
--   GoldenHour    Golden Hour until the end
--   Countdown     the final countdown, to the end of the match
--
-- Between the first rare and Golden Hour a mid-match rare comes every 75 to 105 s, kept MidRareEventGap
-- from the world event and Pest Control.
--
-- Debug (Studio only): "/event <name>" in chat jumps the match clock to that event, skipping the ones
-- before it (CalmOver still runs). Names: calm, rare, world, hawk, bread, rain, pest, golden, countdown.
-- An event that already ran is run again now, without moving the clock.
--
-- MatchService calls start() when a match starts and stop() when it ends. stop() cancels every
-- event still waiting and ends the ones running, so nothing happens in the intermission.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local MatchTimeline = {}

local runId = 0 -- bumps on every start and stop; Golden Hour's rare loop runs only while its run is current
local scheduleId = 0 -- bumps whenever the waiting timers are replaced (start, stop, a debug jump)
local running = false
local startedAt = 0
local plan = {} -- this match's events: { Event, At, Fired }
local forcedWorldEvent: string? = nil -- the debug command's pick for the next world event
local golden = nil -- { Tint, ClockTime, Music } while Golden Hour runs

-- When `name` fires, from the schedule.
local function timeOf(name: string): number
	for _, entry in Config.Timeline.Schedule do
		if entry.Event == name then
			return entry.At
		end
	end
	error("Config.Timeline.Schedule has no " .. name)
end

-- The mid-match rare times: from the first rare, a step of MidRareMinSeconds to MidRareMaxSeconds each,
-- moved out of the MidRareEventGap window around the world event and Pest Control (earlier if that keeps
-- the minimum step from the previous rare, otherwise later), stopping before Golden Hour.
local function midRareTimes(random: Random): { number }
	local tuning = Config.Timeline
	local events = { timeOf("WorldEvent"), timeOf("PestControl") }
	local goldenAt = timeOf("GoldenHour")
	local times, previous = {}, timeOf("Rare")
	while true do
		local at = previous + random:NextNumber(tuning.MidRareMinSeconds, tuning.MidRareMaxSeconds)
		for _ = 1, 2 do -- a shift away from one event can land near the other; a second pass settles it
			for _, eventAt in events do
				if math.abs(at - eventAt) < tuning.MidRareEventGap then
					local before = eventAt - tuning.MidRareEventGap
					at = if at < eventAt and before >= previous + tuning.MidRareMinSeconds
						then before
						else eventAt + tuning.MidRareEventGap
				end
			end
		end
		if at >= goldenAt then
			return times
		end
		table.insert(times, at)
		previous = at
	end
end

-- Self-check on the real settings: every schedule keeps its distance from both events and from the
-- previous rare, and ends before Golden Hour.
do
	local tuning = Config.Timeline
	for seed = 1, 200 do
		local previous = timeOf("Rare")
		for _, at in midRareTimes(Random.new(seed)) do
			assert(at - previous >= tuning.MidRareMinSeconds - 1e-6, "mid rare too soon after the last")
			assert(math.abs(at - timeOf("WorldEvent")) >= tuning.MidRareEventGap - 1e-6, "mid rare near the world event")
			assert(math.abs(at - timeOf("PestControl")) >= tuning.MidRareEventGap - 1e-6, "mid rare near Pest Control")
			assert(at < timeOf("GoldenHour"), "mid rare in Golden Hour")
			previous = at
		end
	end
end

local api = {
	SpawnRare = function() end,
	StartWorldEvent = function(_kind: string?) end,
	StartPestControl = function() end,
	SetCrumbMultiplier = function(_multiplier: number) end,
	SetLocksOff = function(_reason: string?) end,
	Announce = function(_text: string, _kind: string?, _icon: string?) end, -- feed line; with a kind, also a toast for everyone
	StartCountdown = function(_seconds: number) end,
	SkipClock = function(_seconds: number) end, -- moves the match end this much closer (debug jump)
	StopAll = function() end, -- ends anything still running (world event, Pest Control, Golden Hour)
}

-- Seconds since this match started.
function MatchTimeline.elapsed(): number
	return os.clock() - startedAt
end

-- Golden Hour, until the match ends: Crumbs x CrumbMultiplier, every lock and post-raid shield off (the
-- late-join shield stays), a rare every
-- RareEverySeconds, a warm golden light and its own music (MusicId, if set).
function MatchTimeline.startGoldenHour()
	if golden then
		return
	end
	local id = runId
	local tuning = Config.Timeline.GoldenHour
	api.SetCrumbMultiplier(tuning.CrumbMultiplier)
	api.SetLocksOff("Lock off: Golden Hour")
	api.Announce(string.format("GOLDEN HOUR! Crumbs x%d, locks off!", tuning.CrumbMultiplier), "Reward", "Coin")
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "GoldenHour"
	tint.TintColor = Color3.new(1, 1, 1)
	tint.Parent = Lighting
	local music = nil
	if tuning.MusicId ~= "" then
		music = Instance.new("Sound")
		music.Name = "GoldenHourMusic"
		music.SoundId = tuning.MusicId
		music.Volume = tuning.MusicVolume
		music.Looped = true
		music.Parent = SoundService
		music:Play()
	end
	golden = { Tint = tint, ClockTime = Lighting.ClockTime, Music = music }
	local fade = TweenInfo.new(tuning.TweenSeconds)
	TweenService:Create(tint, fade, { TintColor = tuning.TintColor, Saturation = tuning.Saturation }):Play()
	TweenService:Create(Lighting, fade, { ClockTime = tuning.ClockTime }):Play()
	task.spawn(function()
		while id == runId do
			api.SpawnRare()
			task.wait(tuning.RareEverySeconds)
		end
	end)
end

function MatchTimeline.stopGoldenHour()
	if not golden then
		return
	end
	api.SetCrumbMultiplier(1)
	api.SetLocksOff(nil)
	golden.Tint:Destroy()
	if golden.Music then
		golden.Music:Destroy()
	end
	Lighting.ClockTime = golden.ClockTime
	golden = nil
end

-- What each scheduled event does. Looked up when it fires, so init() has filled in the api by then.
local RUN = {
	CalmOver = function()
		sharedFolder:SetAttribute("CalmOver", true) -- Order Up and the seagull may start
	end,
	Rare = function()
		api.SpawnRare() -- RareService toasts it to everyone; the minimap shows a star
	end,
	MidRare = function()
		api.SpawnRare()
	end,
	WorldEvent = function()
		local kind = forcedWorldEvent
		forcedWorldEvent = nil
		api.StartWorldEvent(kind)
	end,
	PestControl = function()
		api.StartPestControl()
	end,
	GoldenHour = function()
		MatchTimeline.startGoldenHour()
	end,
	Countdown = function(at: number)
		api.StartCountdown(Config.Match.LengthSeconds - at)
	end,
}

local function fire(event)
	event.Fired = true
	print(string.format("[FlockHeist] Timeline: %s at %.1f s", event.Event, MatchTimeline.elapsed()))
	RUN[event.Event](event.At)
end

-- (Re)starts a timer for every event that has not fired; older timers stop counting.
local function schedule()
	scheduleId += 1
	local id = scheduleId
	for _, event in plan do
		if not event.Fired then
			task.delay(math.max(0, event.At - MatchTimeline.elapsed()), function()
				if id == scheduleId and not event.Fired then
					fire(event)
				end
			end)
		end
	end
end

function MatchTimeline.start()
	runId += 1
	running = true
	startedAt = os.clock()
	plan = {}
	for _, entry in Config.Timeline.Schedule do
		assert(RUN[entry.Event], "Config.Timeline.Schedule: unknown event " .. tostring(entry.Event))
		table.insert(plan, { Event = entry.Event, At = entry.At, Fired = false })
	end
	for _, at in midRareTimes(Random.new()) do
		table.insert(plan, { Event = "MidRare", At = at, Fired = false })
	end
	table.sort(plan, function(a, b)
		return a.At < b.At
	end)
	schedule()
end

function MatchTimeline.stop()
	runId += 1
	scheduleId += 1
	running = false
	forcedWorldEvent = nil
	sharedFolder:SetAttribute("CalmOver", nil)
	api.StopAll()
	MatchTimeline.stopGoldenHour()
end

-- Debug: jump the match clock to the next `name` event (it fires now). Returns what happened.
function MatchTimeline.jumpTo(name: string, worldEvent: string?): string
	if not running then
		return "No match running"
	end
	forcedWorldEvent = worldEvent
	local target = nil
	for _, event in plan do
		if event.Event == name and not event.Fired then
			target = event
			break
		end
	end
	if not target then
		RUN[name](MatchTimeline.elapsed()) -- already ran: run it again, the clock stays
		return name .. " run again now"
	end
	local skip = target.At - MatchTimeline.elapsed()
	if skip > 0 then
		startedAt -= skip
		api.SkipClock(skip)
	end
	for _, event in plan do
		if not event.Fired and event.At < target.At then
			if event.Event == "CalmOver" then
				fire(event) -- the rest of the match expects the calm to be over
			else
				event.Fired = true -- skipped
			end
		end
	end
	schedule()
	return string.format("Jumped %.0f s to %s", math.max(skip, 0), name)
end

local COMMANDS = {
	calm = { "CalmOver" },
	rare = { "Rare" },
	world = { "WorldEvent" },
	hawk = { "WorldEvent", "Hawk" },
	bread = { "WorldEvent", "BreadLady" },
	rain = { "WorldEvent", "Rainstorm" },
	pest = { "PestControl" },
	golden = { "GoldenHour" },
	countdown = { "Countdown" },
}

-- Studio only: "/event <name>" in chat.
local function addDebugCommand(notify: (Player, string) -> ())
	local folder = TextChatService:FindFirstChild("TextChatCommands") or Instance.new("Folder")
	folder.Name = "TextChatCommands"
	folder.Parent = TextChatService
	local command = Instance.new("TextChatCommand")
	command.Name = "FlockHeistEvent"
	command.PrimaryAlias = "/event"
	command.Parent = folder
	command.Triggered:Connect(function(source: TextSource, message: string)
		local word = string.lower(string.match(message, "^%S+%s+(%a+)") or "")
		local pick = COMMANDS[word]
		local names = {}
		for key in COMMANDS do
			table.insert(names, key)
		end
		table.sort(names)
		local result = if pick then MatchTimeline.jumpTo(pick[1], pick[2]) else "Use /event " .. table.concat(names, "|")
		print("[FlockHeist] /event " .. word .. ": " .. result)
		local player = game:GetService("Players"):GetPlayerByUserId(source.UserId)
		if player then
			notify(player, result)
		end
	end)
end

function MatchTimeline.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	if RunService:IsStudio() then
		addDebugCommand(options.Notify)
	end
end

return MatchTimeline
