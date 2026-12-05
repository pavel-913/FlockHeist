--!nonstrict
-- SeagullService: one seagull bandit that circles the park and steals cargo in mid-air.
--
-- States:
--   Circle     orbiting high over the park, looking for a bird carrying airborne loot.
--   Approach   closing in behind the target.
--   Telegraph  hovers behind the target: screech and glow for a second. The warning.
--   Swoop      a straight dash aimed where the target is heading. Dive or turn sharply to dodge.
--   Flee       a hit: it flies off slowly with the cargo. Catch it and grab the loot back.
--
-- It never targets a bird carrying nothing or in leaves (InLeaves), and waits CooldownSeconds between swoops.
-- Like the humans, it never hurts a bird: it only takes the snack.

local Birds = require(script.Parent:WaitForChild("Birds"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local FeedService = require(script.Parent:WaitForChild("FeedService"))

-- No attacks between matches or in the calm opening (MatchTimeline sets CalmOver at CalmSeconds).
local function matchRunning(): boolean
	return sharedFolder:GetAttribute("MatchState") == "Running" and sharedFolder:GetAttribute("CalmOver") == true
end

local SeagullService = {}

local CARGO_OFFSET = CFrame.new(0, -3, 0) -- stolen loot dangles below the seagull
local CALM_COLOR = Color3.fromRGB(245, 245, 245)
local ANGRY_COLOR = Color3.fromRGB(255, 120, 60)

local gull = {
	Body = nil :: BasePart?,
	Light = nil :: PointLight?,
	State = "Circle",
	StateSince = 0,
	Angle = 0, -- position on the circle (radians)
	Target = nil :: Player?,
	LastSwoop = -math.huge,
	SwoopDirection = Vector3.zero,
	SwoopLeft = 0, -- studs still to fly in this swoop
	Cargo = nil, -- the stolen cargo record while fleeing
	FleeDirection = Vector3.zero,
}

local api = {
	GetAirborneCarriers = function(): { Player }
		return {}
	end,
	Steal = function(_player: Player, _thief: BasePart, _offset: CFrame)
		return nil
	end,
	Release = function(_cargo) end,
	Notify = function(_player: Player, _text: string) end,
}

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	-- fwjelaa-ignore: findfirstchild-chain (returned with a type cast, not indexed; callers nil-check it)
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setState(state: string, target: Player?)
	gull.State = state
	gull.StateSince = os.clock()
	gull.Target = target
	local angry = state == "Telegraph" or state == "Swoop"
	gull.Body.Material = if angry then Enum.Material.Neon else Enum.Material.SmoothPlastic
	gull.Body.Color = if angry then ANGRY_COLOR else CALM_COLOR
	gull.Light.Enabled = angry
	gull.Body:SetAttribute("State", state) -- visible in the Explorer and to playtest checks
end

-- Moves the seagull toward `goal` at `speed`, facing its direction of travel.
local function flyToward(goal: Vector3, speed: number, dt: number): number
	local position = gull.Body.Position
	local offset = goal - position
	local distance = offset.Magnitude
	if distance < 0.05 then
		return 0
	end
	local step = math.min(distance, speed * dt)
	local newPosition = position + offset.Unit * step
	gull.Body.CFrame = CFrame.lookAt(newPosition, newPosition + offset.Unit)
	return distance - step
end

-- Hover point behind and above a target: where the seagull waits before it swoops.
local function telegraphPoint(root: BasePart): Vector3
	local tuning = Config.Seagull
	local velocity = root.AssemblyLinearVelocity
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	local back = if flat.Magnitude > 1 then -flat.Unit else -root.CFrame.LookVector
	return root.Position + back * tuning.TelegraphDistance + Vector3.new(0, tuning.TelegraphHeight, 0)
end

local joinedAt: { [Player]: number } = {}
local rolled: { [Player]: boolean } = {} -- this carry's roll result; cleared when Carrying changes

local function carriedWeight(player: Player): number
	local name = player:GetAttribute("Carrying")
	for _, def in Config.Loot do
		if def.Name == name then
			return def.Weight
		end
	end
	return 0
end

-- Fries are safe, newcomers get a grace period, and each carry is rolled once.
local function eligible(player: Player, now: number): boolean
	local tuning = Config.Seagull
	if player:GetAttribute("FirstTimer") then
		return false -- a first-timer before their first bank (FirstMinute)
	end
	if now - (joinedAt[player] or now) < tuning.GraceSeconds then
		return false
	end
	if carriedWeight(player) < tuning.MinWeight then
		return false
	end
	if rolled[player] == nil then
		rolled[player] = math.random() < tuning.AttackChance
	end
	return rolled[player]
end

local function pickTarget(): Player?
	local best, bestDistance, bestWanted = nil, math.huge, false
	local now = os.clock()
	for _, player in api.GetAirborneCarriers() do
		local root = getRoot(player)
		if root and not player:GetAttribute("InLeaves") and eligible(player, now) then -- leaves hide a bird
			local distance = (root.Position - gull.Body.Position).Magnitude
			local wanted = player:GetAttribute("HeatLevel") == "Wanted" -- Wanted birds first (HeatService)
			if (wanted and not bestWanted) or (wanted == bestWanted and distance < bestDistance) then
				best, bestDistance, bestWanted = player, distance, wanted
			end
		end
	end
	return best
end

local function isCarrying(player: Player): boolean
	return table.find(api.GetAirborneCarriers(), player) ~= nil
end

local function step(dt: number)
	local tuning = Config.Seagull
	local now = os.clock()
	local elapsed = now - gull.StateSince

	if gull.State == "Circle" then
		gull.Angle += tuning.CircleSpeed / tuning.CircleRadius * dt
		local goal = Vector3.new(math.cos(gull.Angle), 0, math.sin(gull.Angle)) * tuning.CircleRadius
			+ Vector3.new(0, tuning.CircleHeight, 0)
		flyToward(goal, tuning.ApproachSpeed, dt) -- fast enough to rejoin the circle after a chase
		if matchRunning() and now - gull.LastSwoop >= tuning.CooldownSeconds then
			local target = pickTarget()
			if target then
				setState("Approach", target)
			end
		end
		return
	end

	if gull.State == "Approach" or gull.State == "Telegraph" then
		local target = gull.Target
		local root = target and getRoot(target)
		if not root or not isCarrying(target) or target:GetAttribute("InLeaves") or not matchRunning() then
			setState("Circle") -- it lost interest (or the match ended): no cooldown, nothing happened
			return
		end
		local goal = telegraphPoint(root)
		if gull.State == "Approach" then
			if elapsed > tuning.ApproachTimeout then
				gull.LastSwoop = now -- too slow to catch them: rest before trying again
				setState("Circle")
				return
			end
			if flyToward(goal, tuning.ApproachSpeed, dt) < 6 then
				setState("Telegraph", target)
				Sfx.play("Screech", gull.Body)
			end
			return
		end
		-- Telegraph: shadow the target, glowing, then commit to a swoop.
		flyToward(goal, tuning.ApproachSpeed * 2, dt)
		gull.Body.CFrame = CFrame.lookAt(gull.Body.Position, root.Position)
		if elapsed >= tuning.TelegraphSeconds then
			-- Aim where the target will be if it keeps flying the same way.
			local distance = (root.Position - gull.Body.Position).Magnitude
			local aim = root.Position + root.AssemblyLinearVelocity * (distance / tuning.SwoopSpeed)
			gull.SwoopDirection = (aim - gull.Body.Position).Unit
			gull.SwoopLeft = (aim - gull.Body.Position).Magnitude + tuning.SwoopOvershoot
			gull.LastSwoop = now
			setState("Swoop", target)
		end
		return
	end

	if gull.State == "Swoop" then
		local travel = math.min(gull.SwoopLeft, tuning.SwoopSpeed * dt)
		gull.SwoopLeft -= travel
		local newPosition = gull.Body.Position + gull.SwoopDirection * travel
		gull.Body.CFrame = CFrame.lookAt(newPosition, newPosition + gull.SwoopDirection)
		local target = gull.Target
		local root = target and getRoot(target)
		if root and not target:GetAttribute("InLeaves") and (root.Position - newPosition).Magnitude <= tuning.HitRadius then
			local cargo = api.Steal(target, gull.Body, CARGO_OFFSET)
			if cargo then
				gull.Cargo = cargo
				local away = Vector3.new(newPosition.X - root.Position.X, 0, newPosition.Z - root.Position.Z)
				gull.FleeDirection = if away.Magnitude > 0.1 then away.Unit else gull.SwoopDirection
				Sfx.play("Screech", gull.Body)
				api.Notify(target, "Seagull took it! Chase it!")
				FeedService.post("Seagull", { A = target.DisplayName })
				setState("Flee")
				return
			end
		end
		if gull.SwoopLeft <= 0 then
			setState("Circle") -- missed
		end
		return
	end

	if gull.State == "Flee" then
		if not gull.Cargo then
			setState("Circle") -- someone grabbed it back
			return
		end
		if elapsed >= tuning.FleeSeconds then
			api.Release(gull.Cargo) -- got away: the loot goes home
			gull.Cargo = nil
			setState("Circle")
			return
		end
		local position = gull.Body.Position
		local goal = position + gull.FleeDirection * tuning.FleeSpeed
		goal = Vector3.new(goal.X, math.max(goal.Y, tuning.MinFleeHeight), goal.Z)
		flyToward(goal, tuning.FleeSpeed, dt)
		return
	end
end

-- A bird grabbed the loot back out of the seagull's beak.
function SeagullService.onRecovered(cargo)
	if gull.Cargo == cargo then
		gull.Cargo = nil
	end
end

function SeagullService.init(options)
	local layout = options.Layout
	for key in api do
		api[key] = options[key] or api[key]
	end

	local tuning = Config.Seagull
	local body = Instance.new("Part")
	body.Name = "Seagull"
	body.Size = Vector3.new(2, 1.4, 3.5)
	body.Color = CALM_COLOR
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false -- never counts as ground for a landing bird
	body.CFrame = CFrame.new(tuning.CircleRadius, tuning.CircleHeight, 0)

	for _, side in { -1, 1 } do
		local wing = Instance.new("Part")
		wing.Name = "Wing"
		wing.Size = Vector3.new(4, 0.3, 2)
		wing.Color = Color3.fromRGB(200, 205, 215)
		wing.Material = Enum.Material.SmoothPlastic
		wing.Anchored = false
		wing.CanCollide = false
		wing.CanQuery = false
		wing.Massless = true
		wing.CFrame = body.CFrame * CFrame.new(side * 2.8, 0.2, 0)
		wing.Parent = body
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = wing
		weld.Parent = wing
	end

	local light = Instance.new("PointLight")
	light.Color = ANGRY_COLOR
	light.Range = 14
	light.Brightness = 3
	light.Enabled = false
	light.Parent = body

	body.Parent = layout.Root
	gull.Body = body
	gull.Light = light
	setState("Circle")

	local function track(player: Player)
		joinedAt[player] = os.clock()
		player:GetAttributeChangedSignal("Carrying"):Connect(function()
			rolled[player] = nil -- a new carry gets a new roll
		end)
	end
	Birds.onAdded(track)

	Birds.onRemoving(function(player)
		joinedAt[player] = nil
		rolled[player] = nil
		if gull.Target == player and gull.State ~= "Flee" then
			setState("Circle")
		end
	end)

	RunService.Heartbeat:Connect(step)
end

return SeagullService
