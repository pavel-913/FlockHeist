--!nonstrict
-- PigeonClient (match experiment): draws every bird's recruited pigeons.
--
-- Each Lift level above 1 is one recruited pigeon (the server keeps it as the LiftLevel attribute).
-- They fly behind their bird in a loose V. Only Config.Match.MaxVisiblePigeons are drawn per bird;
-- above that the last pigeon carries an "xN" count. When LiftLevel drops (a human swat scattered one),
-- a pigeon flies off and disappears. Purely visual and local to this client: nothing here is replicated.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local tuning = Config.Match
local GREY = Color3.fromRGB(140, 145, 155)

local folder = Instance.new("Folder")
folder.Name = "Pigeons"
folder.Parent = Workspace

local flocks: { [Player]: { Pigeons: { any }, Count: number } } = {}
local leaving = {} -- scattered pigeons flying off: { Body, Head, Velocity, Until }

local function makePart(size: Vector3, shape: Enum.PartType): BasePart
	local part = Instance.new("Part")
	part.Shape = shape
	part.Size = size
	part.Color = GREY
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = folder
	return part
end

local function makePigeon(at: CFrame)
	local body = makePart(Vector3.new(0.9, 0.7, 1.3), Enum.PartType.Block)
	local head = makePart(Vector3.new(0.6, 0.6, 0.6), Enum.PartType.Ball)
	body.CFrame = at
	head.CFrame = at * CFrame.new(0, 0.4, -0.7)
	return { Body = body, Head = head }
end

local function setCount(pigeon, count: number?)
	local gui = pigeon.Body:FindFirstChild("Count")
	if not count then
		if gui then
			gui:Destroy()
		end
		return
	end
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "Count"
		gui.Size = UDim2.fromOffset(60, 26)
		gui.StudsOffset = Vector3.new(0, 1.6, 0)
		gui.MaxDistance = 150
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextColor3 = Color3.new(1, 1, 1)
		text.TextStrokeTransparency = 0.3
		text.Parent = gui
		gui.Parent = pigeon.Body
	end
	gui.TextLabel.Text = "x" .. count
end

local function scatter(pigeon, from: CFrame)
	local away = (from.RightVector * (math.random() - 0.5) * 2 + from.LookVector * -0.5).Unit
	setCount(pigeon, nil)
	table.insert(leaving, {
		Body = pigeon.Body,
		Head = pigeon.Head,
		Velocity = away * 30 + Vector3.new(0, 25, 0),
		Until = os.clock() + tuning.PigeonScatterSeconds,
	})
end

-- Where pigeon `index` flies, behind the bird: alternating left and right, one row further back each pair.
local function slot(root: CFrame, index: number, t: number): CFrame
	local row = math.ceil(index / 2)
	local side = if index % 2 == 1 then -1 else 1
	local spacing = tuning.PigeonSpacing
	local bob = math.sin(t * 6 + index) * 0.4
	return root * CFrame.new(side * row * spacing, 1 + bob, row * spacing)
end

local function stepFlock(p: Player, dt: number, t: number)
	local flock = flocks[p]
	if not flock then
		flock = { Pigeons = {}, Count = 0 }
		flocks[p] = flock
	end
	local count = math.max(0, (p:GetAttribute("LiftLevel") or 1) - 1)
	local character = p.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local pigeons = flock.Pigeons

	-- Lost pigeons fly off, one per level lost (as many as are drawn).
	local lost = flock.Count - count
	for _ = 1, math.min(lost, #pigeons) do
		local pigeon = table.remove(pigeons)
		scatter(pigeon, if root then root.CFrame else pigeon.Body.CFrame)
	end
	flock.Count = count

	local visible = if root then math.min(count, tuning.MaxVisiblePigeons) else 0
	while #pigeons > visible do
		local pigeon = table.remove(pigeons)
		pigeon.Body:Destroy()
		pigeon.Head:Destroy()
	end
	while #pigeons < visible do
		table.insert(pigeons, makePigeon(slot(root.CFrame, #pigeons + 1, t)))
	end

	local alpha = 1 - math.exp(-tuning.PigeonFollow * dt)
	for index, pigeon in pigeons do
		local target = slot(root.CFrame, index, t)
		local at = pigeon.Body.CFrame:Lerp(target, alpha)
		pigeon.Body.CFrame = at
		pigeon.Head.CFrame = at * CFrame.new(0, 0.4, -0.7)
		setCount(pigeon, if index == #pigeons and count > visible then count else nil)
	end
end

local function clear(p: Player)
	local flock = flocks[p]
	if flock then
		for _, pigeon in flock.Pigeons do
			pigeon.Body:Destroy()
			pigeon.Head:Destroy()
		end
		flocks[p] = nil
	end
end

Players.PlayerRemoving:Connect(clear)

RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for _, p in Players:GetPlayers() do
		stepFlock(p, dt, t)
	end
	for index = #leaving, 1, -1 do
		local pigeon = leaving[index]
		if t >= pigeon.Until then
			pigeon.Body:Destroy()
			pigeon.Head:Destroy()
			table.remove(leaving, index)
		else
			local at = pigeon.Body.CFrame + pigeon.Velocity * dt
			pigeon.Body.CFrame = at
			pigeon.Head.CFrame = at * CFrame.new(0, 0.4, -0.7)
		end
	end
end)
