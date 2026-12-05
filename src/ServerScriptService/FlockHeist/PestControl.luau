--!nonstrict
-- PestControl (match experiment): at the PestControl time in Config.Timeline.Schedule an exterminator
-- (an R6 human with a net gun) walks across the park to the current leader's nest and stays
-- PestControl.Seconds.
--
--   While he is there the leader's lock and shields are off (NestService.setLockOff): anyone can loot it.
--   Every ReloadSeconds he fires a slow net in an arc: at the current leader if they are within Range of the
--   nest, otherwise at the nearest bird within Range. The net
--   flies to where the bird WAS, so moving dodges it. A netted bird drops its cargo, sits in a small cage
--   for CageSeconds and loses one recruited pigeon, like a human swat (Main: Netted).
--   Any bird can peck him (CombatService target): stunned for StunSeconds, no nets meanwhile.
--   He visits whoever leads when the event starts, even if the crown moves later.
--
-- Mild: nets and a cage, nobody is hurt; he is "stunned" (dizzy stars) by pecks.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local Birds = require(script.Parent:WaitForChild("Birds"))
local PowerService = require(script.Parent:WaitForChild("PowerService"))

local PestControl = {}

local runId = 0
local groundY = 0
local folder: Instance? = nil
local current = nil -- { Man, Root, Leader, StunnedUntil }
local nets: { BasePart } = {}
local safeUntil: { [Player]: number } = {} -- just let out of a cage: no nets until then

local api = {
	Leader = function(): Player?
		return nil
	end,
	NestOf = function(_player: Player)
		return nil
	end,
	SetLockOff = function(_player: Player?, _reason: string?) end,
	AddTarget = function(_part: BasePart, _onHit: (Player) -> ()) end,
	RemoveTarget = function(_part: BasePart) end,
	Netted = function(_player: Player) end, -- drop the cargo, lose a pigeon, tell them
	Announce = function(_text: string, _kind: string?, _icon: string?) end, -- feed line; with a kind, also a toast for everyone
	Notify = function(_player: Player, _text: string, _kind: string?, _icon: string?) end,
}

-- The launch velocity that lands a net on `aim` after flying at `speed` under `gravity`: a lob.
function PestControl.launchVelocity(from: Vector3, aim: Vector3, speed: number, gravity: number): (Vector3, number)
	local seconds = math.max((aim - from).Magnitude / speed, 0.1)
	return (aim - from) / seconds + Vector3.new(0, 0.5 * gravity * seconds, 0), seconds
end

do -- self-check: the lob lands where it was aimed
	local from, aim = Vector3.new(0, 4, 0), Vector3.new(20, 60, -15)
	local velocity, seconds = PestControl.launchVelocity(from, aim, 35, 30)
	local landed = from + velocity * seconds - Vector3.new(0, 0.5 * 30 * seconds * seconds, 0)
	assert((landed - aim).Magnitude < 1e-3, "net lob misses its aim point")
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or player:GetAttribute("Caged") or (safeUntil[player] or 0) > os.clock() then
		return nil
	end
	-- fwjelaa-ignore: findfirstchild-chain (returned with a type cast, not indexed; callers nil-check it)
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function makeExterminator(at: Vector3): Model
	local description = Instance.new("HumanoidDescription")
	local skin = Color3.fromRGB(240, 200, 170)
	description.HeadColor = skin
	description.LeftArmColor = skin
	description.RightArmColor = skin
	description.TorsoColor = Color3.fromRGB(70, 140, 70) -- green overalls
	description.LeftLegColor = Color3.fromRGB(45, 70, 45)
	description.RightLegColor = Color3.fromRGB(45, 70, 45)
	local man = Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R6)
	man.Name = "Exterminator"
	local humanoid = man:FindFirstChildOfClass("Humanoid")
	humanoid.WalkSpeed = Config.Timeline.PestControl.WalkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false) -- nobody gets hurt

	local arm = man:FindFirstChild("Right Arm")
	local gun = Instance.new("Part")
	gun.Name = "NetGun"
	gun.Size = Vector3.new(0.8, 0.8, 3)
	gun.Color = Color3.fromRGB(230, 150, 40)
	gun.Material = Enum.Material.SmoothPlastic
	gun.CanCollide = false
	gun.CanQuery = false
	gun.Massless = true
	gun.CFrame = arm.CFrame * CFrame.new(0, -1, -1.2)
	gun.Parent = man
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = arm
	weld.Part1 = gun
	weld.Parent = gun

	man:PivotTo(CFrame.new(at + Vector3.new(0, 3, 0)))
	man.Parent = folder
	man.HumanoidRootPart:SetNetworkOwner(nil) -- the server walks him
	man.HumanoidRootPart:SetAttribute("MapIcon", "Warning") -- the compass shows him (MatchClient)
	CollectionService:AddTag(man.HumanoidRootPart, "FlockHeistMapEvent")
	return man
end

-- The netted bird: cargo gone, a pigeon gone (Main), and held in a cage for CageSeconds.
local function cage(player: Player, root: BasePart)
	local tuning = Config.Timeline.PestControl
	if PowerService.absorb(player) then
		return -- a bubble took the net (the net is still used up)
	end
	player:SetAttribute("Caged", true)
	api.Netted(player)
	root.Anchored = true
	local box = Instance.new("Part")
	box.Name = "Cage"
	box.Size = Vector3.new(5, 5, 5)
	box.CFrame = CFrame.new(root.Position)
	box.Color = Color3.fromRGB(90, 90, 100)
	box.Transparency = 0.75
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.Parent = folder
	local bars = Instance.new("SelectionBox")
	bars.Adornee = box
	bars.Color3 = Color3.fromRGB(60, 60, 70)
	bars.LineThickness = 0.12
	bars.Parent = box
	Sfx.play("Dizzy", root)
	task.delay(tuning.CageSeconds, function()
		box:Destroy()
		if root.Parent then
			root.Anchored = false
		end
		safeUntil[player] = os.clock() + tuning.NetGraceSeconds
		player:SetAttribute("Caged", nil)
	end)
end

local function fireNet(from: Vector3, aim: Vector3)
	local tuning = Config.Timeline.PestControl
	local velocity = PestControl.launchVelocity(from, aim, tuning.NetSpeed, tuning.NetGravity)
	local net = Instance.new("Part")
	net.Name = "Net"
	net.Size = Vector3.new(3.5, 0.3, 3.5)
	net.Color = Color3.fromRGB(245, 245, 230)
	net.Material = Enum.Material.Neon -- easy to see coming
	net.Transparency = 0.2
	net.Anchored = true
	net.CanCollide = false
	net.CanQuery = false
	net.CanTouch = false
	net.CFrame = CFrame.new(from)
	net.Parent = folder
	table.insert(nets, net)
	local started = os.clock()
	local position = from
	local connection
	connection = RunService.Heartbeat:Connect(function(dt)
		if not net.Parent then
			connection:Disconnect()
			return
		end
		local last = position
		position += velocity * dt
		velocity -= Vector3.new(0, tuning.NetGravity * dt, 0)
		net.CFrame = CFrame.lookAt(position, position + velocity) * CFrame.Angles(0, os.clock() * 6, 0)
		for _, player in Birds.all() do
			local root = rootOf(player)
			if root then
				-- The closest the net passed to the bird this frame.
				local path = position - last
				local t = if path.Magnitude > 1e-6 then math.clamp((root.Position - last):Dot(path) / path:Dot(path), 0, 1) else 0
				if (last + path * t - root.Position).Magnitude <= tuning.NetRadius then
					cage(player, root)
					net:Destroy()
					return
				end
			end
		end
		if os.clock() - started > tuning.NetMaxSeconds or position.Y < groundY then
			net:Destroy()
		end
	end)
end

local function finish()
	for _, net in nets do
		net:Destroy()
	end
	table.clear(nets)
	table.clear(safeUntil)
	if not current then
		return
	end
	local visit = current
	current = nil
	api.RemoveTarget(visit.Root)
	visit.Man:Destroy()
	api.SetLockOff(visit.Leader, nil)
end

local function onPecked(id: number, pecker: Player)
	local visit = current
	if id ~= runId or not visit then
		return
	end
	local tuning = Config.Timeline.PestControl
	visit.StunnedUntil = os.clock() + tuning.StunSeconds
	Sfx.play("Dizzy", visit.Root)
	api.Notify(pecker, string.format("Exterminator stunned %ds", tuning.StunSeconds), "Reward")
end

-- The current leader if they are within Range of the nest top, else the nearest bird within Range, or nil.
local function pickBird(nestTop: Vector3): BasePart?
	local range = Config.Timeline.PestControl.Range
	local leader = api.Leader()
	local leaderRoot = leader and rootOf(leader)
	if leaderRoot and (leaderRoot.Position - nestTop).Magnitude <= range then
		return leaderRoot
	end
	local best, bestDistance = nil, range
	for _, player in Birds.all() do
		local root = rootOf(player)
		local distance = root and (root.Position - nestTop).Magnitude
		if distance and distance <= bestDistance then
			best, bestDistance = root, distance
		end
	end
	return best
end

-- The visit: he walks in from the park edge to the foot of the nest, nets birds, leaves after Seconds.
function PestControl.start()
	runId += 1
	local id = runId
	finish()
	local leader = api.Leader()
	local nest = leader and api.NestOf(leader)
	if not nest then
		print("[FlockHeist] Pest Control: no leader with a nest, nobody to visit")
		return
	end
	local tuning = Config.Timeline.PestControl

	-- He stands on the side of the nest away from the park centre, clear of the landmark under it.
	local foot = Vector3.new(nest.Top.X, groundY, nest.Top.Z)
	local out = Vector3.new(foot.X, 0, foot.Z)
	out = if out.Magnitude > 1 then out.Unit else Vector3.new(1, 0, 0)
	local standAt = foot + out * 20
	local man = makeExterminator(foot + out * tuning.StartDistance)
	local root = man.HumanoidRootPart
	current = { Man = man, Root = root, Leader = leader, StunnedUntil = 0 }
	api.AddTarget(root, function(pecker)
		onPecked(id, pecker)
	end)
	api.SetLockOff(leader, "Lock off: Pest Control")
	api.Announce(string.format("Pest Control is heading for %s's nest!", leader.DisplayName))
	api.Notify(leader, "Pest Control is coming for YOUR nest! Lock off", "Danger", "Warning")
	for _, player in Players:GetPlayers() do
		if player ~= leader then
			api.Notify(player, string.format("Pest Control vs %s! Loot their nest!", leader.DisplayName), "Hint", "Warning")
		end
	end

	task.spawn(function()
		-- Walk over; re-issue MoveTo now and then (it gives up after 8 s), step there if stuck.
		local humanoid = man:FindFirstChildOfClass("Humanoid")
		local walkStarted = os.clock()
		while id == runId and leader.Parent do
			local flat = Vector3.new(root.Position.X - standAt.X, 0, root.Position.Z - standAt.Z)
			if flat.Magnitude < 4 then
				break
			end
			if os.clock() - walkStarted > tuning.WalkTimeout then
				man:PivotTo(CFrame.new(standAt + Vector3.new(0, 3, 0)))
				break
			end
			humanoid:MoveTo(standAt)
			task.wait(1)
		end

		local endsAt = os.clock() + tuning.Seconds
		local nextShot = os.clock() + 1
		while id == runId and os.clock() < endsAt and leader.Parent do
			local now = os.clock()
			local visit = current
			if visit and now >= visit.StunnedUntil and now >= nextShot then
				local bird = pickBird(nest.Top)
				if bird then
					nextShot = now + tuning.ReloadSeconds
					local at = root.Position
					man:PivotTo(CFrame.lookAt(at, Vector3.new(bird.Position.X, at.Y, bird.Position.Z)))
					fireNet(at + Vector3.new(0, 1.5, 0) + root.CFrame.LookVector * 2, bird.Position)
				end
			elseif visit and now < visit.StunnedUntil then
				nextShot = math.max(nextShot, visit.StunnedUntil) -- a stun pauses the reload
			end
			task.wait(0.1)
		end
		if id == runId then
			finish()
			api.Announce("Pest Control packs up and leaves.")
		end
	end)
end

-- The match ended: the man and his nets go now.
function PestControl.stop()
	runId += 1
	finish()
end

function PestControl.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	groundY = options.Layout.GroundY
	folder = options.Layout.HumanFolder
end

return PestControl
