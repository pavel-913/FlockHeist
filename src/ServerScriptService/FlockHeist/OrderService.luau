--!nonstrict
-- OrderService: "Order Up!" Every IntervalSeconds a server-wide order names one loot type.
-- The next one of those banked pays Multiplier times. The order lives in attributes on
-- ReplicatedStorage.FlockHeist so every client's HUD can show it with a countdown:
--   OrderLootId, OrderLoot (display name), OrderEndsAt (server time),
--   OrderFilledBy, OrderFilledAt (server time) once someone fills it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Guard = require(script.Parent:WaitForChild("Guard"))

local OrderService = {}

local notifyAll = function(_text: string) end

local function setOrder(lootId: string?)
	sharedFolder:SetAttribute("OrderLootId", lootId)
	sharedFolder:SetAttribute("OrderLoot", if lootId then Config.getLoot(lootId).Name else nil)
	sharedFolder:SetAttribute(
		"OrderEndsAt",
		if lootId then Workspace:GetServerTimeNow() + Config.Order.IntervalSeconds else nil
	)
end

-- Called by CargoService on every bank. Returns the payout multiplier and fills the order if it matches.
function OrderService.claim(lootId: string, carriers: { Player }): number
	local cravings = Config.Cravings.Enabled and sharedFolder:GetAttribute("ChickMode") -- turned on mid-order: no x3 on top of x3
	if sharedFolder:GetAttribute("OrderLootId") ~= lootId or cravings then
		return 1
	end
	setOrder(nil)
	local who = if carriers[1] then carriers[1].DisplayName .. "'s flock" else "Someone"
	sharedFolder:SetAttribute("OrderFilledBy", who)
	sharedFolder:SetAttribute("OrderFilledAt", Workspace:GetServerTimeNow())
	return Config.Order.Multiplier
end

-- Orders run only during a match, from the CalmOver time in Config.Timeline.Schedule (MatchTimeline sets CalmOver),
-- and never while chick mode's cravings run (CravingService takes their place).
local function matchRunning(): boolean
	return sharedFolder:GetAttribute("MatchState") == "Running"
		and sharedFolder:GetAttribute("CalmOver") == true
		and not (Config.Cravings.Enabled and sharedFolder:GetAttribute("ChickMode"))
end

function OrderService.init(options)
	notifyAll = options.NotifyAll or notifyAll
	setOrder(nil)
	task.spawn(function()
		while true do
			local ok = Guard.run("Order Up", function()
				while not matchRunning() do
					task.wait(1)
				end
				local pool = Config.Order.Pool
				local lootId = pool[math.random(#pool)]
				setOrder(lootId)
				notifyAll(
					string.format("Order Up: %s x%d", string.lower(Config.getLoot(lootId).Name), Config.Order.Multiplier)
				)
				local nextAt = os.clock() + Config.Order.IntervalSeconds
				while os.clock() < nextAt and matchRunning() do
					task.wait(1)
				end
				if not matchRunning() then
					setOrder(nil) -- the break has no order
				end
			end)
			if not ok then
				task.wait(1) -- a step that keeps failing must not pick a new order every frame
			end
			task.wait()
		end
	end)
end

return OrderService
