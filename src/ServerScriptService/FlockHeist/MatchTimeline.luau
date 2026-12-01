--!nonstrict
-- MatchTimeline (match experiment): the arc of one match. Events fire at fixed times after the
-- match starts (Config.Timeline):
--
--   CalmSeconds                Order Up and the seagull may start (CalmOver folder attribute)
--   RareAt                     the first announced rare spawn
--   then every 75 to 105 s     a mid-match rare, kept MidRareEventGap from the world event and Pest Control
--   WorldEventAt               a world event (WorldEvents)
--   PestControlAt              Pest Control raids the leader's nest (PestControl)
--   GoldenHourAt               Golden Hour until the end
--   end - CountdownSeconds     the final countdown
--
-- MatchService calls start() when a match starts and stop() when it ends. stop() cancels every
-- event still waiting and ends the ones running, so nothing happens in the intermission.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local MatchTimeline = {}

local runId = 0 -- bumps on every start and stop; a waiting event fires only if its run is still current
local startedAt = 0
local golden = nil -- { Tint, ClockTime } while Golden Hour runs

-- The mid-match rare times: from RareAt, a step of MidRareMinSeconds to MidRareMaxSeconds each, moved out
-- of the MidRareEventGap window around the world event and Pest Control (earlier if that keeps the
-- minimum step from the previous rare, otherwise later), stopping before Golden Hour.
local function midRareTimes(tuning, random: Random): { number }
	local times, previous = {}, tuning.RareAt
	while true do
		local at = previous + random:NextNumber(tuning.MidRareMinSeconds, tuning.MidRareMaxSeconds)
		for _ = 1, 2 do -- a shift away from one event can land near the other; a second pass settles it
			for _, eventAt in { tuning.WorldEventAt, tuning.PestControlAt } do
				if math.abs(at - eventAt) < tuning.MidRareEventGap then
					local before = eventAt - tuning.MidRareEventGap
					at = if at < eventAt and before >= previous + tuning.MidRareMinSeconds
						then before
						else eventAt + tuning.MidRareEventGap
				end
			end
		end
		if at >= tuning.GoldenHourAt then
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
		local previous = tuning.RareAt
		for _, at in midRareTimes(tuning, Random.new(seed)) do
			assert(at - previous >= tuning.MidRareMinSeconds - 1e-6, "mid rare too soon after the last")
			assert(math.abs(at - tuning.WorldEventAt) >= tuning.MidRareEventGap - 1e-6, "mid rare near the world event")
			assert(math.abs(at - tuning.PestControlAt) >= tuning.MidRareEventGap - 1e-6, "mid rare near Pest Control")
			assert(at < tuning.GoldenHourAt, "mid rare in Golden Hour")
			previous = at
		end
	end
end

local api = {
	SpawnRare = function() end,
	StartWorldEvent = function() end,
	StartPestControl = function() end,
	SetCrumbMultiplier = function(_multiplier: number) end,
	SetLocksOff = function(_reason: string?) end,
	Announce = function(_text: string, _big: (boolean | string)?) end, -- feed line; big ones also get a banner (a string: its icon)
	StartCountdown = function(_seconds: number) end,
	StopAll = function() end, -- ends anything still running (world event, Pest Control, Golden Hour)
}

-- Seconds since this match started.
function MatchTimeline.elapsed(): number
	return os.clock() - startedAt
end

-- Golden Hour, until the match ends: Crumbs x CrumbMultiplier, every lock off, a rare every
-- RareEverySeconds, and a warm golden light. (No music track exists yet, so no faster music.)
function MatchTimeline.startGoldenHour()
	local id = runId
	local tuning = Config.Timeline.GoldenHour
	api.SetCrumbMultiplier(tuning.CrumbMultiplier)
	api.SetLocksOff("Golden Hour: every lock is off!")
	api.Announce(string.format("GOLDEN HOUR! All Crumbs x%d, locks off, rares everywhere!", tuning.CrumbMultiplier), "Coin")
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "GoldenHour"
	tint.TintColor = Color3.new(1, 1, 1)
	tint.Parent = Lighting
	golden = { Tint = tint, ClockTime = Lighting.ClockTime }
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
	Lighting.ClockTime = golden.ClockTime
	golden = nil
end

function MatchTimeline.start()
	runId += 1
	local id = runId
	startedAt = os.clock()
	local tuning = Config.Timeline
	local events = {
		{
			Name = "Rare",
			At = tuning.RareAt,
			Run = function()
				api.SpawnRare()
				api.Announce("RARE SPAWN! Find the star on your map!", "Star")
			end,
		},
		{
			Name = "Calm over",
			At = tuning.CalmSeconds,
			Run = function()
				sharedFolder:SetAttribute("CalmOver", true) -- Order Up and the seagull may start
			end,
		},
		{ Name = "WorldEvent", At = tuning.WorldEventAt, Run = api.StartWorldEvent },
		{ Name = "PestControl", At = tuning.PestControlAt, Run = api.StartPestControl },
		{ Name = "GoldenHour", At = tuning.GoldenHourAt, Run = MatchTimeline.startGoldenHour },
		{
			Name = "Countdown",
			At = Config.Match.LengthSeconds - tuning.CountdownSeconds,
			Run = function()
				api.StartCountdown(tuning.CountdownSeconds)
			end,
		},
	}
	for _, at in midRareTimes(tuning, Random.new()) do
		table.insert(events, { Name = "MidRare", At = at, Run = api.SpawnRare })
	end
	for _, event in events do
		task.delay(event.At, function()
			if id == runId then
				print(string.format("[FlockHeist] Timeline: %s at %.1f s", event.Name, MatchTimeline.elapsed()))
				event.Run()
			end
		end)
	end
end

function MatchTimeline.stop()
	runId += 1
	sharedFolder:SetAttribute("CalmOver", nil)
	api.StopAll()
	MatchTimeline.stopGoldenHour()
end

function MatchTimeline.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
end

return MatchTimeline
