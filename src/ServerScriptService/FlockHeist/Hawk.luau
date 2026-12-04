--!nonstrict
-- Hawk (match experiment): a world event. For Config.Timeline.Hawk.Seconds a big hawk hunts birds.
--
-- States (the body's State attribute):
--   Circle   high over the park; picks the nearest bird, counting carriers CarrierBonus studs closer.
--   Stalk    flies to a point StalkHeight above the target.
--   Warn     hovers there for WarnSeconds: a shadow grows on the ground under the target and it screeches.
--   Dive     a fast dive aimed where the bird will be if it keeps going (LeadShare), so a straight line, boost
--            or not, cannot outrun it. It turns only DiveTurnRate degrees/s, so a sharp turn dodges it. It is
--            BodyRadius thick: if that sphere would hit anything (a hedge arch, a table, the ground, leaves) it
--            pulls up, so a bird under cover is safe.
--   Climb    back up to circle height; the next strike waits CooldownSeconds.
--   Leave    time is up: it flies off and is removed.
--
-- A caught bird drops its cargo (Grip does not apply) and tumbles for StunSeconds (Main: Catch).
-- Mild: the hawk never hurts a bird, it knocks it about and the bird is dizzy.
-- Like the seagull it is an anchored server part; the target and catch logic follow SeagullService.

local CollectionService = game:GetService("CollectionService")
local Birds = require(script.Parent:WaitForChild("Birds"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local LeafService = require(script.Parent:WaitForChild("LeafService"))

local Hawk = {}

local hawk = nil -- the running hunt: { Body, Shadow, State, Since, Dir, Target, EndsAt, LastStrike, Angle, Connection }
local layout = nil
local queryParams = RaycastParams.new()
queryParams.FilterType = Enum.RaycastFilterType.Exclude

local api = {
	Catch = function(_player: Player, _from: Vector3) end, -- drop the cargo, tumble, stun
	IsCarrying = function(_player: Player): boolean
		return false
	end,
	Announce = function(_text: string, _kind: string?, _icon: string?) end,
}

-- Turns unit vector `from` toward unit vector `to` by at most `maxRadians`.
function Hawk.turnToward(from: Vector3, to: Vector3, maxRadians: number): Vector3
	local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
	if angle <= maxRadians then
		return to
	end
	local axis = from:Cross(to)
	if axis.Magnitude < 1e-6 then -- exactly opposite: any perpendicular axis will do
		axis = from:Cross(if math.abs(from.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis)
	end
	return (CFrame.fromAxisAngle(axis.Unit, maxRadians) * from).Unit
end

do -- self-check: a limited turn moves exactly the limit, toward the goal
	local turned = Hawk.turnToward(Vector3.xAxis, Vector3.zAxis, math.rad(30))
	assert(math.abs(math.deg(math.acos(turned:Dot(Vector3.xAxis))) - 30) < 0.01, "hawk turn: wrong angle")
	assert(turned:Dot(Vector3.zAxis) > 0, "hawk turn: wrong way")
	assert(Hawk.turnToward(Vector3.xAxis, Vector3.zAxis, math.rad(100)) == Vector3.zAxis, "hawk turn: overshoot")
	assert(math.abs(Hawk.turnToward(Vector3.xAxis, -Vector3.xAxis, 0.5).Magnitude - 1) < 1e-6, "hawk turn: opposite")
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	-- fwjelaa-ignore: findfirstchild-chain (returned with a type cast, not indexed; callers nil-check it)
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- A bird the hawk can go for: alive, not dizzy (just caught or swatted), not in a Pest Control cage, not in leaves.
local function huntable(player: Player): BasePart?
	if (player:GetAttribute("DizzyUntil") or 0) > Workspace:GetServerTimeNow() or player:GetAttribute("Caged") or player:GetAttribute("InLeaves") then
		return nil
	end
	return rootOf(player)
end

local function pickTarget(from: Vector3): Player?
	local best, bestScore, bestWanted = nil, math.huge, false
	for _, player in Birds.all() do
		local root = huntable(player)
		if root then
			local score = (root.Position - from).Magnitude - (if api.IsCarrying(player) then Config.Timeline.Hawk.CarrierBonus else 0)
			local wanted = player:GetAttribute("HeatLevel") == "Wanted" -- Wanted birds first (HeatService)
			if (wanted and not bestWanted) or (wanted == bestWanted and score < bestScore) then
				best, bestScore, bestWanted = player, score, wanted
			end
		end
	end
	return best
end

-- Everything the hawk's body and its shadow should ignore: birds, loot, humans, itself.
local function refreshQuery()
	local ignore = { layout.LootFolder, layout.HumanFolder }
	if hawk then
		table.insert(ignore, hawk.Body)
		table.insert(ignore, hawk.Shadow)
	end
	for _, player in Birds.all() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	queryParams.FilterDescendantsInstances = ignore
end

local function setState(state: string, target: Player?)
	hawk.State = state
	hawk.Since = os.clock()
	hawk.Target = target
	hawk.Body:SetAttribute("State", state)
	if state ~= "Warn" and state ~= "Dive" then
		hawk.Shadow.Transparency = 1
	end
end

-- Straight toward `goal` at `speed`, facing the way it moves. Returns the distance left.
local function flyToward(goal: Vector3, speed: number, dt: number): number
	local position = hawk.Body.Position
	local offset = goal - position
	local distance = offset.Magnitude
	if distance < 0.05 then
		return 0
	end
	local step = math.min(distance, speed * dt)
	hawk.Dir = offset.Unit
	local at = position + hawk.Dir * step
	hawk.Body.CFrame = CFrame.lookAt(at, at + hawk.Dir)
	return distance - step
end

-- The warning shadow on whatever is under the target. `share` 0..1 grows it.
local function placeShadow(root: BasePart, share: number)
	local tuning = Config.Timeline.Hawk
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -300, 0), queryParams)
	local ground = if hit then hit.Position else Vector3.new(root.Position.X, layout.GroundY, root.Position.Z)
	local size = tuning.ShadowSize * (0.3 + 0.7 * share)
	hawk.Shadow.Size = Vector3.new(0.2, size, size)
	hawk.Shadow.CFrame = CFrame.new(ground + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	hawk.Shadow.Transparency = 0.45
end

-- The closest the segment a..b passes to point p.
local function segmentDistance(a: Vector3, b: Vector3, p: Vector3): number
	local ab = b - a
	local t = if ab.Magnitude > 1e-6 then math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1) else 0
	return (a + ab * t - p).Magnitude
end

-- Where the dive aims from `from`: the bird plus LeadShare of how far it moves while the dive gets there.
local function leadPoint(root: BasePart, from: Vector3): Vector3
	local tuning = Config.Timeline.Hawk
	return root.Position + root.AssemblyLinearVelocity * tuning.LeadShare * ((root.Position - from).Magnitude / tuning.DiveSpeed)
end

local function step(dt: number)
	local tuning = Config.Timeline.Hawk
	local now = os.clock()
	local elapsed = now - hawk.Since
	local position = hawk.Body.Position

	if now >= hawk.EndsAt and hawk.State ~= "Leave" then
		setState("Leave")
		api.Announce("The hawk flies off.")
	end

	if hawk.State == "Leave" then
		local out = Vector3.new(position.X, 0, position.Z)
		out = if out.Magnitude > 1 then out.Unit else Vector3.xAxis
		flyToward(position + (out + Vector3.new(0, 0.5, 0)) * 50, tuning.CruiseSpeed * 1.5, dt)
		if elapsed > 6 then
			Hawk.stop()
		end
		return
	end

	if hawk.State == "Circle" then
		hawk.Angle += tuning.CruiseSpeed / tuning.CircleRadius * dt
		local goal = Vector3.new(math.cos(hawk.Angle) * tuning.CircleRadius, tuning.CircleHeight, math.sin(hawk.Angle) * tuning.CircleRadius)
		flyToward(goal, tuning.CruiseSpeed, dt)
		if now - hawk.LastStrike >= tuning.CooldownSeconds then
			local target = pickTarget(position)
			if target then
				setState("Stalk", target)
			end
		end
		return
	end

	local target = hawk.Target
	local root = target and huntable(target)

	if hawk.State == "Stalk" or hawk.State == "Warn" then
		if not root or (hawk.State == "Stalk" and elapsed > 10) then
			hawk.LastStrike = now
			setState("Circle") -- lost it (or too slow to get there)
			return
		end
		local hoverAt = root.Position + Vector3.new(0, tuning.StalkHeight, 0)
		if hawk.State == "Stalk" then
			if flyToward(hoverAt, tuning.CruiseSpeed * 1.5, dt) < 8 then
				refreshQuery()
				setState("Warn", target)
				Sfx.play("Screech", hawk.Body)
			end
			return
		end
		-- Warn: keep above the target, look down at it, grow the shadow, then commit.
		flyToward(hoverAt, tuning.CruiseSpeed * 2, dt)
		hawk.Body.CFrame = CFrame.lookAt(hawk.Body.Position, leadPoint(root, hawk.Body.Position)) -- the dive starts on the lead
		hawk.Dir = hawk.Body.CFrame.LookVector
		placeShadow(root, math.min(1, elapsed / tuning.WarnSeconds))
		if elapsed >= tuning.WarnSeconds then
			refreshQuery()
			setState("Dive", target)
		end
		return
	end

	if hawk.State == "Dive" then
		if not root then
			hawk.LastStrike = now
			setState("Climb")
			return
		end
		local toward = leadPoint(root, position) - position
		if toward.Magnitude > 1e-3 then
			hawk.Dir = Hawk.turnToward(hawk.Dir, toward.Unit, math.rad(tuning.DiveTurnRate) * dt)
		end
		local move = hawk.Dir * tuning.DiveSpeed * dt
		placeShadow(root, 1)
		if segmentDistance(position, position + move, root.Position) <= tuning.HitRadius then
			api.Catch(target, position)
			Sfx.play("Screech", hawk.Body)
			hawk.LastStrike = now
			setState("Climb")
			return
		end
		-- Canopy boxes are not queryable (landing rays pass through them), so leaves are checked apart.
		local blocked = Workspace:Spherecast(position, tuning.BodyRadius, move, queryParams) or LeafService.inLeaves(position + move, tuning.BodyRadius)
		if blocked or elapsed > tuning.DiveMaxSeconds then
			hawk.LastStrike = now
			setState("Climb") -- too big to follow it in there (or it missed): pull up
			return
		end
		local at = position + move
		hawk.Body.CFrame = CFrame.lookAt(at, at + hawk.Dir)
		return
	end

	if hawk.State == "Climb" then
		local goal = Vector3.new(position.X, tuning.CircleHeight, position.Z) + Vector3.new(hawk.Dir.X, 0, hawk.Dir.Z) * 30
		if flyToward(goal, tuning.CruiseSpeed, dt) < 10 or elapsed > 6 then
			hawk.Angle = math.atan2(position.Z, position.X)
			setState("Circle")
		end
	end
end

local function makeBody(): (BasePart, BasePart)
	local body = Instance.new("Part")
	body.Name = "Hawk"
	body.Size = Vector3.new(3, 2.2, 7)
	body.Color = Color3.fromRGB(120, 80, 50)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CanQuery = false -- never ground for a landing bird
	body.CanTouch = false
	body.CFrame = CFrame.new(Config.Timeline.Hawk.CircleRadius, Config.Timeline.Hawk.CircleHeight + 40, 0)
	for _, side in { -1, 1 } do
		local wing = Instance.new("Part")
		wing.Name = "Wing"
		wing.Size = Vector3.new(7, 0.4, 3.2)
		wing.Color = Color3.fromRGB(95, 60, 40)
		wing.Material = Enum.Material.SmoothPlastic
		wing.CanCollide = false
		wing.CanQuery = false
		wing.CanTouch = false
		wing.Massless = true
		wing.CFrame = body.CFrame * CFrame.new(side * 4.8, 0.3, 0.4)
		wing.Parent = body
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = wing
		weld.Parent = wing
	end
	local beak = Instance.new("Part")
	beak.Name = "Beak"
	beak.Size = Vector3.new(0.8, 0.8, 1.2)
	beak.Color = Color3.fromRGB(240, 190, 60)
	beak.CanCollide = false
	beak.CanQuery = false
	beak.CanTouch = false
	beak.Massless = true
	beak.CFrame = body.CFrame * CFrame.new(0, 0, -4)
	beak.Parent = body
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = beak
	weld.Parent = beak
	body:SetAttribute("MapIcon", "Warning") -- the compass shows it while it hunts (MatchClient)
	CollectionService:AddTag(body, "FlockHeistMapEvent")
	body.Parent = layout.Root

	local shadow = Instance.new("Part")
	shadow.Name = "HawkShadow"
	shadow.Shape = Enum.PartType.Cylinder
	shadow.Color = Color3.fromRGB(20, 20, 25)
	shadow.Material = Enum.Material.SmoothPlastic
	shadow.Anchored = true
	shadow.CanCollide = false
	shadow.CanQuery = false
	shadow.CanTouch = false
	shadow.CastShadow = false
	shadow.Transparency = 1
	shadow.Parent = layout.Root
	return body, shadow
end

function Hawk.start()
	Hawk.stop()
	local body, shadow = makeBody()
	hawk = {
		Body = body,
		Shadow = shadow,
		Dir = Vector3.new(0, 0, 1),
		EndsAt = os.clock() + Config.Timeline.Hawk.Seconds,
		LastStrike = os.clock() - Config.Timeline.Hawk.CooldownSeconds + 2, -- first strike a moment after it arrives
		Angle = 0,
	}
	setState("Circle")
	Sfx.play("Screech", body)
	api.Announce("A hawk is hunting! Hide under cover!", "Danger", "Warning")
	hawk.Connection = RunService.Heartbeat:Connect(step)
end

function Hawk.stop()
	if not hawk then
		return
	end
	hawk.Connection:Disconnect()
	hawk.Body:Destroy()
	hawk.Shadow:Destroy()
	hawk = nil
end

function Hawk.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	layout = options.Layout
end

return Hawk
