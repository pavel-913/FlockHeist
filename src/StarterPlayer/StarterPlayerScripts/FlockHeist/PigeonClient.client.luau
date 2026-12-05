--!nonstrict
-- PigeonClient (match experiment): draws every bird's recruited pigeons.
--
-- Each Lift level above 1 is one recruited pigeon (the server keeps it as the LiftLevel attribute).
-- They fly behind their bird in a loose V. Only Config.Match.MaxVisiblePigeons are drawn per bird (no
-- count label: world text is kept to one tag, Config.Labels). When LiftLevel drops (a hit scattered some), they
-- vanish from the V: the server's hovering pigeons in Workspace.ScatteredPigeons take their place, drawn here
-- fluttering. One that expires (Expired attribute) flies off; one that is grabbed just goes (the grabber's V
-- gains one). Purely visual and local to this client: nothing here is replicated.
--
-- WildPigeons growth mode (Config.Growth): also draws each perch's wild pigeons (the Wild attribute on the parts
-- in Workspace.GrowthSpots.Perches), idle and pecking. A lost pigeon flies to the nearest perch instead (the
-- server adds it there when it lands), and a recruited one flies in from the perch it came from.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local PigeonModel = require(sharedFolder:WaitForChild("PigeonModel"))

local tuning = Config.Match
local SCALE = Config.Bird.FlockScale
local STAND = (Config.Bird.BodySize.Y / 2 + Config.Bird.HipHeight) * SCALE -- root height above the ground

local folder = Instance.new("Folder")
folder.Name = "Pigeons"
folder.Parent = Workspace

local flocks: { [Instance]: { Pigeons: { any }, Count: number } } = {}
local leaving = {} -- scattered pigeons flying off: the pigeon, plus its Velocity and Until
local wild: { [BasePart]: { any } } = {} -- each perch's drawn wild pigeons
local perf = Config.Performance
local flockCap, flockReach = tuning.MaxVisiblePigeons, math.huge -- this frame's limits (Config.Performance), set in RenderStepped

-- The players' pigeon (PigeonModel), scaled down. Body is its anchored root: moving it moves the whole bird.
local function makePigeon(at: CFrame)
	local model = PigeonModel.build()
	model:ScaleTo(SCALE)
	if perf.Enabled then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CastShadow = false -- a tiny pigeon's shadow is not worth drawing
			end
		end
	end
	model:PivotTo(at)
	model.Parent = folder
	return { Model = model, Body = model.PrimaryPart, Joints = PigeonModel.joints(model), Seed = math.random() }
end

local function destroy(pigeon)
	pigeon.Model:Destroy()
end

local function pose(pigeon, p)
	PigeonModel.pose(pigeon.Joints, p, SCALE)
end

local function perchParts(): { Instance }
	local spots = Workspace:FindFirstChild("GrowthSpots")
	local perches = spots and spots:FindFirstChild("Perches")
	return if perches then perches:GetChildren() else {}
end

-- The perch nearest `at` and its distance (WildPigeons mode only).
local function nearestPerch(at: Vector3): (BasePart?, number)
	local best, bestDistance = nil, math.huge
	if sharedFolder:GetAttribute("GrowthMode") == "WildPigeons" then
		for _, perch in perchParts() do
			local distance = (perch.Position - at).Magnitude
			if distance < bestDistance then
				best, bestDistance = perch, distance
			end
		end
	end
	return best, bestDistance
end

local function scatter(pigeon, from: CFrame)
	local perch = nearestPerch(pigeon.Body.Position)
	if perch then -- WildPigeons: it flies to that perch (the server adds it there when it arrives)
		local offset = perch.Position - pigeon.Body.Position
		pigeon.Velocity = offset.Unit * Config.Growth.ScatterFlySpeed
		pigeon.Until = os.clock() + offset.Magnitude / Config.Growth.ScatterFlySpeed
		table.insert(leaving, pigeon)
		return
	end
	local away = (from.RightVector * (math.random() - 0.5) * 2 + from.LookVector * -0.5).Unit
	pigeon.Velocity = away * 30 + Vector3.new(0, 25, 0)
	pigeon.Until = os.clock() + tuning.PigeonScatterSeconds
	table.insert(leaving, pigeon)
end

-- Wild pigeons stand in a little ring on their perch, each facing its own way, pecking now and then.
local function stepWild(t: number)
	for _, perch in perchParts() do
		local list = wild[perch] or {}
		wild[perch] = list
		local count = math.min(perch:GetAttribute("Wild") or 0, tuning.MaxVisiblePigeons)
		while #list > count do
			destroy(table.remove(list))
		end
		while #list < count do
			table.insert(list, makePigeon(perch.CFrame))
		end
		for index, pigeon in list do
			local angle = index / #list * 2 * math.pi
			local at = perch.CFrame * CFrame.new(math.cos(angle) * 1.3, perch.Size.Y / 2 + STAND, math.sin(angle) * 1.3) * CFrame.Angles(0, index * 2.1, 0)
			local peck = math.max(0, math.sin(t * 3 + index * 2)) ^ 8
			pigeon.Body.CFrame = at
			local p = PigeonModel.folded()
			p.HeadDown, p.HeadForward = 1.1 * peck, 0.3 * peck
			pose(pigeon, p)
		end
	end
end

-- Where pigeon `index` flies, behind the bird: alternating left and right, one row further back each pair.
local function slot(root: CFrame, index: number, t: number): CFrame
	local row = math.ceil(index / 2)
	local side = if index % 2 == 1 then -1 else 1
	local spacing = tuning.PigeonSpacing
	local bob = math.sin(t * 6 + index) * 0.4
	return root * CFrame.new(side * row * spacing, 1 + bob, row * spacing)
end

local function stepFlock(p: Instance, character: Model?, dt: number, t: number)
	local flock = flocks[p]
	if not flock then
		flock = { Pigeons = {}, Count = 0 }
		flocks[p] = flock
	end
	local count = math.max(0, (p:GetAttribute("LiftLevel") or 1) - 1)
	-- (character: a player's Character, or a bot's body from its Character ObjectValue)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local pigeons = flock.Pigeons

	-- Lost pigeons leave the V (the hovering ones from the server replace them; see the header).
	local lost = flock.Count - count
	for _ = 1, math.min(lost, #pigeons) do
		destroy(table.remove(pigeons))
	end
	flock.Count = count

	local camera = Workspace.CurrentCamera
	local near = root ~= nil and (not camera or (root.Position - camera.CFrame.Position).Magnitude <= flockReach)
	local visible = if near then math.min(count, flockCap) else 0
	while #pigeons > visible do
		destroy(table.remove(pigeons))
	end
	while #pigeons < visible do
		-- A recruit flies in from the perch beside the bird (the follow below carries it over).
		local perch, distance = nearestPerch(root.Position)
		local from = if perch and distance <= Config.Growth.RecruitRadius * 1.5 then perch.CFrame else slot(root.CFrame, #pigeons + 1, t)
		table.insert(pigeons, makePigeon(from))
	end

	local alpha = 1 - math.exp(-tuning.PigeonFollow * dt)
	for index, pigeon in pigeons do
		local target = slot(root.CFrame, index, t)
		local at = pigeon.Body.CFrame:Lerp(target, alpha)
		pigeon.Body.CFrame = at
		pose(pigeon, PigeonModel.flapping(t, pigeon.Seed))
	end
end

local function clear(p: Instance)
	local flock = flocks[p]
	if flock then
		for _, pigeon in flock.Pigeons do
			destroy(pigeon)
		end
		flocks[p] = nil
	end
end

Players.PlayerRemoving:Connect(clear)
-- Bots: each is a Folder in ReplicatedStorage.FlockHeist.Bots with a player's attributes (LiftLevel) and its
-- body in the Character ObjectValue.
local botsFolder = sharedFolder:WaitForChild("Bots")
botsFolder.ChildRemoved:Connect(clear)

-- Scattered pigeons hovering where a bird was hit (WildPigeons.onScattered on the server).
local hoverFolder = Workspace:WaitForChild("ScatteredPigeons")
local hovering: { [BasePart]: any } = {}

local function onHoverAdded(part: Instance)
	if part:IsA("BasePart") and part.Name == "Pigeon" then
		hovering[part] = makePigeon(part.CFrame)
	end
end

hoverFolder.ChildAdded:Connect(onHoverAdded)
for _, part in hoverFolder:GetChildren() do
	onHoverAdded(part)
end
hoverFolder.ChildRemoved:Connect(function(part)
	local pigeon = hovering[part]
	hovering[part] = nil
	if pigeon and part:GetAttribute("Expired") then
		scatter(pigeon, pigeon.Body.CFrame) -- to the nearest perch (WildPigeons) or away (Shop)
	elseif pigeon then
		destroy(pigeon)
	end
end)

-- Panicked flutter: a fast bob, a little sideways jitter, turning on the spot.
local function stepHovering(t: number)
	for part, pigeon in hovering do
		local seed = part.Position.X * 7.3
		local at = CFrame.new(part.Position + Vector3.new(math.sin(t * 9 + seed) * 0.4, math.abs(math.sin(t * 14 + seed)) * 0.8, math.cos(t * 7 + seed) * 0.4))
			* CFrame.Angles(math.sin(t * 20 + seed) * 0.3, t * 2 + seed, 0)
		pigeon.Body.CFrame = at
		pose(pigeon, PigeonModel.flapping(t * 1.5, pigeon.Seed))
	end
end

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	if perf.Enabled then
		local low = Config.lowDetail()
		flockCap = if low then math.min(perf.LowDetail.FlockPigeonsPerBird, tuning.MaxVisiblePigeons) else tuning.MaxVisiblePigeons
		flockReach = perf.FlockDrawDistance * (if low then perf.LowDetail.DistanceScale else 1)
	end
	for _, p in Players:GetPlayers() do
		stepFlock(p, p.Character, dt, t)
	end
	for _, bot in botsFolder:GetChildren() do
		local ref = bot:FindFirstChild("Character")
		stepFlock(bot, ref and ref.Value, dt, t)
	end
	stepWild(t)
	stepHovering(t)
	for index = #leaving, 1, -1 do
		local pigeon = leaving[index]
		if t >= pigeon.Until then
			destroy(pigeon)
			table.remove(leaving, index)
		else
			local at = pigeon.Body.CFrame + pigeon.Velocity * dt
			pigeon.Body.CFrame = at
			pose(pigeon, PigeonModel.flapping(t, pigeon.Seed))
		end
	end
end)
