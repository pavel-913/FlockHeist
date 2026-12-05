--!nonstrict
-- AntiCheat (Config.AntiCheat): remote rate limits and the server's movement check. Never kicks or bans.
--
--   Remotes   AntiCheat.connect(remote, handler) / AntiCheat.allow(player, name): each player gets a token bucket
--             per remote (Config.AntiCheat.Rates); calls over it are ignored.
--   Movement  flight is driven by the client. Every Heartbeat each player's root is sampled against a distance
--             budget that refills at the bird's top legal speed (BaseSpeed times the Speed stat, espresso and the
--             rocket, times Tolerance) and holds LagSeconds of it. A move over the budget is a breach: logged (no
--             name), and in "Correct" mode the bird is put back where it last was legal.
--   Gates     AntiCheat.verify(player) samples at once; services call it before acting on a position (grab, bank,
--             peck, hat swoop and pickup, eat, lock). It returns false on a breach in "Correct" mode.
--   Grace     a new body (SpawnGraceSeconds), a knockback (knock) and a server teleport (trust) skip the check.
-- Bots are flown by the server and never checked.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local AntiCheat = {}

local A = Config.AntiCheat
local buckets: { [Player]: { [string]: { Tokens: number, At: number } } } = {}
local states: { [Player]: any } = {}
local api = {
	Event = function(_player: Player, _name: string, _key: string?) end, -- Analytics.event
}

-- Rate limits ---------------------------------------------------------------

function AntiCheat.allow(player: Player, name: string): boolean
	if not A.Enabled then
		return true
	end
	local rate = A.Rates[name] or A.Rates.Default
	local mine = buckets[player]
	if not mine then
		mine = {}
		buckets[player] = mine
	end
	local now = os.clock()
	local bucket = mine[name]
	if not bucket then
		bucket = { Tokens = rate.Burst, At = now }
		mine[name] = bucket
	end
	bucket.Tokens = math.min(rate.Burst, bucket.Tokens + (now - bucket.At) * rate.PerSecond)
	bucket.At = now
	if bucket.Tokens < 1 then
		return false
	end
	bucket.Tokens -= 1
	return true
end

-- OnServerEvent through the rate limit. The remote's Name is its Rates key.
function AntiCheat.connect(remote: RemoteEvent, handler: (Player, ...any) -> ())
	remote.OnServerEvent:Connect(function(player, ...)
		if AntiCheat.allow(player, remote.Name) then
			handler(player, ...)
		end
	end)
end

-- Movement ------------------------------------------------------------------

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- The bird's top legal speed now: the same multipliers FlightClient's speedBonus uses that can raise it.
local function topSpeed(player: Player): number
	local scale = 1 + ((player:GetAttribute("SpeedLevel") or 1) - 1) * Config.Stats.Speed.PerLevel
	local now = Workspace:GetServerTimeNow()
	if (player:GetAttribute("EspressoUntil") or 0) > now then
		scale *= Config.Growth.EspressoSpeed
	end
	if (player:GetAttribute("PowerEndsAt") or 0) > now then
		local def = Config.powerDef(player:GetAttribute("Power"))
		scale *= def and def.SpeedScale or 1
	end
	return A.BaseSpeed * math.max(1, scale) * A.Tolerance
end

local function cap(rate: number): number
	return rate * A.LagSeconds + A.SlackStuds
end

local function reset(player: Player, graceSeconds: number)
	local root = rootOf(player)
	local state = states[player]
	if not state then
		state = {}
		states[player] = state
	end
	state.Good = root and root.CFrame
	state.At = os.clock()
	state.Budget = cap(topSpeed(player))
	state.GraceUntil = math.max(state.GraceUntil or 0, os.clock() + graceSeconds)
end

local function logBreach(player: Player, state, distance: number, budget: number)
	local now = os.clock()
	if now - (state.LoggedAt or -math.huge) < A.LogEverySeconds then
		return
	end
	state.LoggedAt = now
	-- No name in the line or the event (Analytics ties the event to the session itself).
	print(string.format("[FlockHeist] AntiCheat breach (%s): moved %d studs, allowed %d", A.Mode, distance, budget))
	api.Event(player, "anticheat_breach", A.Mode)
end

-- One sample. Returns false on a breach in "Correct" mode (the bird has been put back).
local function check(player: Player): boolean
	local root = rootOf(player)
	local state = states[player]
	local now = os.clock()
	if not root or not state then
		return true
	elseif not state.Good then -- the first sample of a new body (its spawn grace keeps running)
		state.Good, state.At = root.CFrame, now
		return true
	end
	-- A rocket or espresso that just ended: the bird only bleeds speed at FlyLook.Drag, so the allowance falls as slowly.
	local rate = math.max(topSpeed(player), (state.Rate or 0) - Config.FlyLook.Drag * A.Tolerance * (now - state.At))
	state.Rate = rate
	state.Budget = math.min(cap(rate), state.Budget + rate * (now - state.At))
	state.At = now
	local distance = (root.Position - state.Good.Position).Magnitude
	if root.Anchored or now < state.GraceUntil or distance <= state.Budget then
		state.Budget = if now < state.GraceUntil then cap(rate) else math.max(0, state.Budget - distance)
		state.Good = root.CFrame
		return true
	end
	logBreach(player, state, distance, state.Budget)
	if A.Mode ~= "Correct" then
		state.Good = root.CFrame
		state.Budget = 0
		return true
	end
	root.AssemblyLinearVelocity = Vector3.zero
	player.Character:PivotTo(state.Good)
	return false
end

-- Samples the player now; false = refuse what they asked for (a breach in "Correct" mode). Bots always pass.
function AntiCheat.verify(player: Player): boolean
	if not A.Enabled or not (typeof(player) == "Instance" and player:IsA("Player") and player.Parent == Players) then
		return true
	end
	return check(player)
end

-- The server is about to throw this bird (a swat, peck, burp or hawk): its client moves it fast for a moment.
function AntiCheat.knock(player: Player)
	if states[player] then
		reset(player, A.KnockGraceSeconds)
	end
end

-- The server moved this bird itself (admin teleport).
function AntiCheat.trust(player: Player)
	if states[player] then
		reset(player, A.TeleportGraceSeconds)
	end
end

function AntiCheat.init(options)
	api.Event = options.Event or api.Event
	local function watch(player: Player)
		player.CharacterAdded:Connect(function()
			reset(player, A.SpawnGraceSeconds)
		end)
		if player.Character then
			reset(player, A.SpawnGraceSeconds)
		end
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
		states[player] = nil
	end)
	RunService.Heartbeat:Connect(function()
		if not A.Enabled then
			return
		end
		for player in states do
			local ok, err = pcall(check, player)
			if not ok then
				warn("[FlockHeist] AntiCheat check failed: " .. tostring(err))
			end
		end
	end)
end

-- Self-check: a bird at top speed for a second stays inside the budget; a jump of twice the cap does not.
do
	local rate = A.BaseSpeed * A.Tolerance
	assert(rate >= Config.FlyLook.MaxSpeed and rate >= Config.Boost.MaxSpeed, "AntiCheat self-check: BaseSpeed under a legal top speed")
	assert(cap(rate) > rate and cap(rate) * 2 > cap(rate) + A.SlackStuds, "AntiCheat self-check: budget cap")
	assert(A.Mode == "Log" or A.Mode == "Correct", "AntiCheat self-check: Mode is Log or Correct")
	for name, rateDef in A.Rates do
		assert(rateDef.Burst >= 1 and rateDef.PerSecond > 0, "AntiCheat self-check: rate " .. name)
	end
end

return AntiCheat
