--!nonstrict
-- Guard: runs one step (a player's, a bird's, a service's) so its error is logged and everything else carries on.
-- Used by the match loop, the match start and end hooks, and the per-item loops of the busy Heartbeat steps.
-- A step that keeps failing warns at most once per label every Config.Guard.WarnEverySeconds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local Guard = {}

Guard.failures = 0 -- since the server started (the soak prints it)
local warnedAt: { [string]: number } = {}

-- Calls fn(...) in a protected call. Returns true if it ran without an error.
function Guard.run(label: string, fn: (...any) -> ...any, ...): boolean
	local ok, err = xpcall(fn, debug.traceback, ...)
	if not ok then
		Guard.failures += 1
		local now = os.clock()
		if now - (warnedAt[label] or -math.huge) >= Config.Guard.WarnEverySeconds then
			warnedAt[label] = now
			warn("[FlockHeist] " .. label .. " failed, the match carries on: " .. tostring(err))
		end
	end
	return ok
end

return Guard
