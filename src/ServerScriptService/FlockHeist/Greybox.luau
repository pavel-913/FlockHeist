--!nonstrict
-- Builds the grey-box test park from code every time the server starts.
-- Nothing here is saved into the place, so the layout is always reproducible:
-- edit the numbers, press Play, and the park rebuilds.

local Workspace = game:GetService("Workspace")

local Greybox = {}

local GROUND_Y = 1 -- top surface of the lawn

local function make(className: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(className)
	if instance:IsA("BasePart") then
		instance.Anchored = true
		instance.TopSurface = Enum.SurfaceType.Smooth
		instance.BottomSurface = Enum.SurfaceType.Smooth
		instance.Material = Enum.Material.SmoothPlastic
	end
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

-- A block whose BOTTOM sits at `base`.
local function block(name: string, size: Vector3, base: Vector3, color: Color3, parent: Instance): BasePart
	return make("Part", {
		Name = name,
		Size = size,
		Position = base + Vector3.new(0, size.Y / 2, 0),
		Color = color,
	}, parent)
end

local function sign(text: string, adornee: BasePart, height: number)
	local gui = make("BillboardGui", {
		Name = "Sign",
		Size = UDim2.fromOffset(220, 44),
		StudsOffset = Vector3.new(0, height, 0),
		AlwaysOnTop = false,
		MaxDistance = 220,
		Adornee = adornee,
	}, adornee)
	make("TextLabel", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = text,
		TextScaled = true,
		Font = Enum.Font.GothamBold,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.4,
	}, gui)
end

function Greybox.build()
	local old = Workspace:FindFirstChild("FlockHeist")
	if old then
		old:Destroy()
	end

	local root = make("Folder", { Name = "FlockHeist" }, Workspace)
	local map = make("Folder", { Name = "Map" }, root)
	local lootFolder = make("Folder", { Name = "Loot" }, root)
	local humanFolder = make("Folder", { Name = "Humans" }, root)

	local grass = Color3.fromRGB(108, 168, 96)
	local wood = Color3.fromRGB(140, 104, 74)
	local stone = Color3.fromRGB(170, 170, 176)
	local cloth = Color3.fromRGB(214, 84, 84)

	-- Lawn. Sits just above the default Baseplate if the place has one.
	block("Lawn", Vector3.new(440, 1, 440), Vector3.new(0, GROUND_Y - 1, 0), grass, map)

	make("SpawnLocation", {
		Name = "ParkSpawn",
		Size = Vector3.new(12, 1, 12),
		Position = Vector3.new(0, GROUND_Y + 0.5, 0),
		Color = stone,
		Neutral = true,
		Duration = 0,
	}, map)

	-- The Big Tree: the nest sits on top, so banking loot means flying it up there.
	local treeBase = Vector3.new(0, GROUND_Y, -150)
	block("Trunk", Vector3.new(10, 50, 10), treeBase, wood, map)
	-- Branches: rest stops on the way up, so a tired bird can land, refill stamina and keep climbing.
	block("BranchLow", Vector3.new(8, 1, 8), treeBase + Vector3.new(0, 17, 9), wood, map) -- top at y=18, faces spawn
	block("BranchHigh", Vector3.new(8, 1, 8), treeBase + Vector3.new(-9, 34, 0), wood, map) -- top at y=35, west side
	local platform =
		block("NestPlatform", Vector3.new(38, 2, 38), treeBase + Vector3.new(0, 50, 0), Color3.fromRGB(96, 150, 84), map)
	sign("NESTS: bring loot to yours", platform, 9)
	local nestTop = platform.Position + Vector3.new(0, platform.Size.Y / 2, 0)

	local perch = block("UpgradePerch", Vector3.new(4, 3, 4), nestTop + Vector3.new(13, 0, 0), Color3.fromRGB(240, 200, 80), map)
	sign("Upgrade Lift", perch, 4)

	-- Raid mode: up to 8 player nests. Four on the Big Tree's crown, two on each of two rooftops nearby.
	local nestSlots = {}
	for _, corner in { Vector3.new(-12, 0, -12), Vector3.new(-12, 0, 12), Vector3.new(12, 0, -12), Vector3.new(12, 0, 12) } do
		table.insert(nestSlots, nestTop + corner)
	end
	local buildingColor = Color3.fromRGB(150, 140, 160)
	for _, x in { -75, 75 } do
		local roofBase = Vector3.new(x, GROUND_Y, -120)
		local building = block("Rooftop", Vector3.new(30, 40, 30), roofBase, buildingColor, map)
		local roofTop = roofBase + Vector3.new(0, building.Size.Y, 0)
		table.insert(nestSlots, roofTop + Vector3.new(0, 0, -7))
		table.insert(nestSlots, roofTop + Vector3.new(0, 0, 7))
	end

	local lootSpawns = {}
	local function addLoot(id: string, surface: Vector3, guard: string?)
		table.insert(lootSpawns, { Id = id, Surface = surface, Guard = guard })
	end

	-- Picnic lawn: unguarded fries. This is the tutorial area next to spawn.
	local blanketSpots = {
		Vector3.new(26, GROUND_Y, -18),
		Vector3.new(-24, GROUND_Y, -26),
		Vector3.new(34, GROUND_Y, 22),
		Vector3.new(-30, GROUND_Y, 18),
		Vector3.new(4, GROUND_Y, 38),
	}
	for index, spot in blanketSpots do
		local blanket = block("Blanket" .. index, Vector3.new(12, 0.2, 12), spot, cloth, map)
		local top = spot + Vector3.new(0, blanket.Size.Y, 0)
		addLoot("Fry", top + Vector3.new(-2.5, 0, 1.5), nil)
		addLoot("Fry", top + Vector3.new(2.5, 0, -2), nil)
	end

	-- Hot dog stand, guarded by the Vendor.
	local cartBase = Vector3.new(78, GROUND_Y, 34)
	local cart = block("HotDogCart", Vector3.new(10, 4, 5), cartBase, Color3.fromRGB(220, 70, 60), map)
	sign("HOT DOGS", cart, 5)
	local cartTop = cartBase + Vector3.new(0, cart.Size.Y, 0)
	for offset = -3, 3, 2 do
		addLoot("HotDog", cartTop + Vector3.new(offset, 0, 0), "Vendor")
	end

	-- Cafe terrace: two pizzas, guarded by the Chef.
	local tableSpots = { Vector3.new(-86, GROUND_Y, 36), Vector3.new(-86, GROUND_Y, 62) }
	for index, spot in tableSpots do
		block("CafeLeg" .. index, Vector3.new(2, 3.2, 2), spot, stone, map)
		local top = block("CafeTable" .. index, Vector3.new(9, 0.6, 9), spot + Vector3.new(0, 3.2, 0), wood, map)
		addLoot("Pizza", top.Position + Vector3.new(0, top.Size.Y / 2, 0), "Chef")
		addLoot("Soda", top.Position + Vector3.new(3, top.Size.Y / 2, 3), "Chef") -- six-pack beside the pizza
	end

	-- Bandstand: the wedding cake, guarded by the Guard.
	local standBase = Vector3.new(0, GROUND_Y, 160)
	local stand = block("Bandstand", Vector3.new(32, 2, 32), standBase, stone, map)
	sign("WEDDING", stand, 16)
	addLoot("Cake", standBase + Vector3.new(0, stand.Size.Y, 0), "Guard")

	local humanPosts = {
		{ Id = "Vendor", Name = "Vendor", Position = cartBase + Vector3.new(0, 0, 9), Color = Color3.fromRGB(90, 130, 220) },
		{ Id = "Chef", Name = "Chef", Position = Vector3.new(-74, GROUND_Y, 49), Color = Color3.fromRGB(245, 245, 245) },
		{ Id = "Guard", Name = "Guard", Position = standBase + Vector3.new(0, 0, -22), Color = Color3.fromRGB(60, 60, 70) },
	}

	-- Snackers stroll one shared loop around the picnic lawn, spaced evenly, food in hand.
	local snackerLoop = {}
	for index = 0, 7 do
		local angle = index / 8 * 2 * math.pi
		table.insert(snackerLoop, Vector3.new(math.cos(angle) * 52, GROUND_Y, math.sin(angle) * 52))
	end
	local snackerStarts = {
		{ Start = 1, Snack = "Fry", Color = Color3.fromRGB(230, 150, 190) },
		{ Start = 3, Snack = "HotDog", Color = Color3.fromRGB(120, 200, 160) },
		{ Start = 5, Snack = "Fry", Color = Color3.fromRGB(240, 190, 90) },
		{ Start = 7, Snack = "HotDog", Color = Color3.fromRGB(150, 140, 230) },
	}
	for index, snacker in snackerStarts do
		table.insert(humanPosts, {
			Id = "Snacker" .. index,
			Name = "Snacker",
			Position = snackerLoop[snacker.Start],
			Color = snacker.Color,
			Loop = snackerLoop,
			StartIndex = snacker.Start % #snackerLoop + 1, -- head for the next point on the loop
			Snack = snacker.Snack,
		})
	end

	return {
		Root = root,
		LootFolder = lootFolder,
		HumanFolder = humanFolder,
		NestPosition = nestTop + Vector3.new(0, 4, 0),
		NestSlots = nestSlots, -- top-surface centres for player nests
		UpgradePerch = perch,
		LootSpawns = lootSpawns,
		HumanPosts = humanPosts,
		GroundY = GROUND_Y,
	}
end

return Greybox
