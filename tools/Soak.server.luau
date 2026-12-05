-- Bot soak test. Not part of the game (tools/ is not synced by Rojo).
-- How to run: docs/02 Build/How to/Run the tests.md. In short: start a playtest, then make a Script in
-- ServerScriptService, paste this file into it, and it runs. It must be a Script, not the command bar: the command
-- bar gets its own copies of the modules and breaks the running game.
--
-- It sets the switches below, ends the current match so the next one starts with them, lets bots play for
-- SOAK_SECONDS, ends that match (the "[FlockHeist] Log" block prints), then prints one summary line:
--   [Soak] PASS|FAIL errors E, warnings W, banks B, raids R, pecks P, stuck S
-- PASS means no error or warning from our scripts. Stuck events above a handful are worth a look.

local SOAK_SECONDS = 600
local SWITCHES = { -- Config paths set before the soak match; add or remove lines freely
	{ "Chick", "Enabled", true },
	{ "Cravings", "Enabled", true },
	{ "Powers", "Enabled", true },
	{ "Feed", "Enabled", true },
	{ "PigeonNames", "Enabled", true },
}
local SAMPLE_SECONDS = 0 -- above 0: print instance, part and memory counts this often (leak check; a 30-min soak uses 60)
local DECREE = nil -- a decree Id for the soak match ("LowGravity", ...; Config.Decrees.Order), or nil for none

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.FlockHeist.Config)
local MatchService = require(ServerScriptService.FlockHeist.MatchService)
local DecreeService = require(ServerScriptService.FlockHeist.DecreeService)

for _, line in SWITCHES do
	Config[line[1]][line[2]] = line[3]
end

local errors, warnings = {}, {}
LogService.MessageOut:Connect(function(message, kind)
	local ours = string.find(message, "FlockHeist", 1, true) ~= nil and not string.find(message, "[Soak]", 1, true)
	if kind == Enum.MessageType.MessageError and ours then
		table.insert(errors, message)
	elseif kind == Enum.MessageType.MessageWarning and ours then
		table.insert(warnings, message)
	end
end)

local function waitFor(running: boolean)
	while MatchService.isRunning() ~= running do
		task.wait(0.5)
	end
end

print("[Soak] restarting the match with the soak switches")
waitFor(true)
if DECREE then
	print("[Soak] " .. DecreeService.force(DECREE))
end
MatchService.endNow()
waitFor(false)
waitFor(true)
local WHATS = { "Banks", "Raids", "Pecks", "Stuck" }
local function botFolders()
	local found = {}
	for _, d in ReplicatedStorage:GetDescendants() do
		if d:IsA("Folder") and d:GetAttribute("Job") ~= nil then
			table.insert(found, d)
		end
	end
	return found
end
local before = {} -- [folder][what]: bot counters are per server, so note where each bot starts
for _, bot in botFolders() do
	before[bot] = {}
	for _, what in WHATS do
		before[bot][what] = bot:GetAttribute("Debug" .. what) or 0
	end
end
print(string.format("[Soak] running %d s", SOAK_SECONDS))
local Stats = game:GetService("Stats")
local function sample(label: string)
	local parts = 0
	for _, d in workspace:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	print(string.format(
		"[Soak] sample %s: instances %d, workspace parts %d, memory %.0f MB (scripts %.1f, signals %.1f), heartbeat %.2f ms, sent %.1f KB/s, guard failures %d",
		label, Stats.InstanceCount, parts, Stats:GetTotalMemoryUsageMb(),
		Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Script),
		Stats:GetMemoryUsageMbForTag(Enum.DeveloperMemoryTag.Signals),
		Stats.HeartbeatTimeMs, Stats.DataSendKbps, require(ServerScriptService.FlockHeist.Guard).failures
	))
end
if SAMPLE_SECONDS > 0 then
	local started = os.clock()
	sample("0 s")
	while os.clock() - started < SOAK_SECONDS do
		task.wait(math.min(SAMPLE_SECONDS, SOAK_SECONDS - (os.clock() - started)))
		sample(string.format("%d s", os.clock() - started))
	end
else
	task.wait(SOAK_SECONDS)
end
local counts = {}
local bots = botFolders()
for _, bot in bots do
	for _, what in WHATS do
		counts[what] = (counts[what] or 0) + (bot:GetAttribute("Debug" .. what) or 0) - (before[bot] and before[bot][what] or 0)
	end
end
if MatchService.isRunning() then -- a soak as long as the match finds it already ended
	MatchService.endNow()
end
task.wait(2)
for _, message in errors do
	print("[Soak] error: " .. message)
end
for _, message in warnings do
	print("[Soak] warning: " .. message)
end
print(string.format(
	"[Soak] %s errors %d, warnings %d, banks %d, raids %d, pecks %d, stuck %d (%d bots)",
	if #errors == 0 and #warnings == 0 then "PASS" else "FAIL",
	#errors, #warnings, counts.Banks or 0, counts.Raids or 0, counts.Pecks or 0, counts.Stuck or 0, #bots
))
