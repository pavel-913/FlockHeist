--!nonstrict
-- Builds the grey-box test park from code every time the server starts.
-- Nothing here is saved into the place, so the layout is always reproducible:
-- edit the numbers, press Play, and the park rebuilds.

local CollectionService = game:GetService("CollectionService")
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

-- The minimap draws a faint outline of every part tagged FlockHeistMapShape: its footprint (X and Z size,
-- turned with the part), round when MapRound is set.
local function onMap(part: BasePart, round: boolean?): BasePart
	CollectionService:AddTag(part, "FlockHeistMapShape")
	part:SetAttribute("MapRound", round or nil)
	return part
end

-- An invisible footprint for the minimap only (an area or a path that is not one part).
local function mapArea(name: string, size: Vector2, centre: Vector3, round: boolean, parent: Instance): BasePart
	return onMap(make("Part", {
		Name = name,
		Size = Vector3.new(size.X, 0.2, size.Y),
		Position = centre,
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
	}, parent), round)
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
	onMap(platform, true) -- the tree's crown
	local nestTop = platform.Position + Vector3.new(0, platform.Size.Y / 2, 0)

	-- Raid mode: 8 nest spots on landmarks across the park. High, far spots are safer and earn less;
	-- low spots near food are exposed and earn more (multipliers in Config.NestSpots).
	-- Each landmark is grey-box: whatever it is, its top surface is where the nest sits.
	local stoneGrey = Color3.fromRGB(165, 160, 170)
	local nestSpots = {}
	local function spot(id: string, name: string, x: number, z: number, height: number, width: number, color: Color3)
		local base = Vector3.new(x, GROUND_Y, z)
		block(id, Vector3.new(width, height, width), base, color, map)
		table.insert(nestSpots, { Id = id, Name = name, Top = base + Vector3.new(0, height, 0) })
		return base
	end

	table.insert(nestSpots, { Id = "BigTree", Name = "Big Tree", Top = nestTop + Vector3.new(-8, 0, 0) })

	local church = Vector3.new(-160, GROUND_Y, -110)
	block("Church", Vector3.new(30, 25, 40), church + Vector3.new(0, 0, 14), stoneGrey, map)
	spot("ChurchSteeple", "Church steeple", -160, -110, 70, 8, stoneGrey)

	local tower = spot("WaterTower", "Water tower", 160, -110, 60, 4, Color3.fromRGB(120, 130, 140))
	block("Tank", Vector3.new(14, 10, 14), tower + Vector3.new(0, 48, 0), Color3.fromRGB(110, 150, 190), map)

	local ferris = spot("FerrisTower", "Ferris tower", -10, -60, 65, 5, Color3.fromRGB(200, 90, 90))
	make("Part", {
		Name = "Wheel",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1, 50, 50),
		CFrame = CFrame.new(ferris + Vector3.new(0, 35, 3)) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(230, 200, 90),
		Transparency = 0.5,
		CanCollide = false,
	}, map)

	spot("Lamppost", "Lamppost", 60, 90, 20, 1.5, Color3.fromRGB(60, 60, 70))

	local fountain = Vector3.new(-40, GROUND_Y, 90)
	block("FountainBasin", Vector3.new(18, 2, 18), fountain, stoneGrey, map)
	spot("FountainStatue", "Fountain statue", -40, 90, 22, 3, Color3.fromRGB(190, 190, 200))

	local billboard = spot("Billboard", "Billboard", 150, 40, 35, 2, Color3.fromRGB(80, 80, 90))
	block("BillboardFace", Vector3.new(24, 10, 1), billboard + Vector3.new(0, 24, -2), Color3.fromRGB(240, 120, 60), map)

	local house = Vector3.new(-150, GROUND_Y, 30)
	block("House", Vector3.new(24, 20, 24), house + Vector3.new(6, 0, 0), Color3.fromRGB(200, 170, 140), map)
	spot("Chimney", "Chimney", -150, 30, 30, 4, Color3.fromRGB(150, 70, 60))

	-- The layout promises: spots at least 80 studs apart, nests between 20 and 70 studs up.
	for i, a in nestSpots do
		local height = a.Top.Y - GROUND_Y
		assert(height >= 20 and height <= 70, a.Name .. " nest height out of range: " .. height)
		for j = i + 1, #nestSpots do
			local b = nestSpots[j]
			local apart = (Vector3.new(a.Top.X, 0, a.Top.Z) - Vector3.new(b.Top.X, 0, b.Top.Z)).Magnitude
			assert(apart >= 80, string.format("%s and %s are only %.0f studs apart", a.Name, b.Name, apart))
		end
	end

	local lootSpawns = {}
	local function addLoot(id: string, surface: Vector3, guard: string?, place: string)
		table.insert(lootSpawns, { Id = id, Surface = surface, Guard = guard, Place = place })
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
		addLoot("Fry", top + Vector3.new(-2.5, 0, 1.5), nil, "the picnic blankets")
		addLoot("Fry", top + Vector3.new(2.5, 0, -2), nil, "the picnic blankets")
	end

	-- Hot dog stand, guarded by the Vendor.
	local cartBase = Vector3.new(78, GROUND_Y, 34)
	local cart = block("HotDogCart", Vector3.new(10, 4, 5), cartBase, Color3.fromRGB(220, 70, 60), map)
	onMap(cart)
	local cartTop = cartBase + Vector3.new(0, cart.Size.Y, 0)
	for offset = -3, 3, 2 do
		addLoot("HotDog", cartTop + Vector3.new(offset, 0, 0), "Vendor", "the hot dog cart")
	end

	-- Cafe terrace: two pizzas, guarded by the Chef.
	local tableSpots = { Vector3.new(-86, GROUND_Y, 36), Vector3.new(-86, GROUND_Y, 62) }
	for index, spot in tableSpots do
		block("CafeLeg" .. index, Vector3.new(2, 3.2, 2), spot, stone, map)
		local top = block("CafeTable" .. index, Vector3.new(9, 0.6, 9), spot + Vector3.new(0, 3.2, 0), wood, map)
		addLoot("Pizza", top.Position + Vector3.new(0, top.Size.Y / 2, 0), "Chef", "the cafe")
		addLoot("Soda", top.Position + Vector3.new(3, top.Size.Y / 2, 3), "Chef", "the cafe") -- six-pack beside the pizza
	end

	mapArea("CafeArea", Vector2.new(16, 42), Vector3.new(-86, GROUND_Y, 49), false, map) -- both cafe tables

	-- Bandstand: the wedding cake, guarded by the Guard.
	local standBase = Vector3.new(0, GROUND_Y, 160)
	local stand = block("Bandstand", Vector3.new(32, 2, 32), standBase, stone, map)
	onMap(stand)
	addLoot("Cake", standBase + Vector3.new(0, stand.Size.Y, 0), "Guard", "the bandstand")

	-- Rain shelters (Rainstorm event): a roof on four posts. Humans run under the nearest one.
	local shelters = {}
	local function shelter(name: string, x: number, z: number)
		local base = Vector3.new(x, GROUND_Y, z)
		for _, corner in { Vector3.new(-5, 0, -4), Vector3.new(5, 0, -4), Vector3.new(-5, 0, 4), Vector3.new(5, 0, 4) } do
			block(name .. "Post", Vector3.new(0.8, 9, 0.8), base + corner, wood, map)
		end
		block(name .. "Roof", Vector3.new(13, 0.8, 11), base + Vector3.new(0, 9, 0), Color3.fromRGB(70, 110, 160), map)
		table.insert(shelters, base)
	end
	shelter("Awning", -74, 76) -- by the cafe
	shelter("Bus shelter", 110, 60) -- by the hot dog cart
	shelter("Gazebo", 40, 130) -- by the bandstand

	-- Park bench (Bread Lady event): she stands in front of it and scatters bread.
	local benchBase = Vector3.new(70, GROUND_Y, -60)
	onMap(block("Bench", Vector3.new(10, 2, 3), benchBase, wood, map))
	block("BenchBack", Vector3.new(10, 3, 0.6), benchBase + Vector3.new(0, 2, 1.2), wood, map)
	local breadBench = benchBase + Vector3.new(0, 0, -5)

	-- Hedge arch (Hawk event): a bird fits through the 6-stud gap, the hawk does not.
	local hedge = Color3.fromRGB(60, 120, 60)
	local archBase = Vector3.new(-70, GROUND_Y, -40)
	block("HedgeLeft", Vector3.new(4, 10, 4), archBase + Vector3.new(-5, 0, 0), hedge, map)
	block("HedgeRight", Vector3.new(4, 10, 4), archBase + Vector3.new(5, 0, 0), hedge, map)
	onMap(block("HedgeTop", Vector3.new(14, 3, 4), archBase + Vector3.new(0, 10, 0), hedge, map))

	-- Clock tower: a tall landmark with a risky wild-pigeon perch on top (WildPigeons growth mode).
	local clockBase = Vector3.new(110, GROUND_Y, -20)
	onMap(block("ClockTower", Vector3.new(8, 55, 8), clockBase, stoneGrey, map))
	block("ClockFace", Vector3.new(6, 6, 0.4), clockBase + Vector3.new(0, 45, 4.2), Color3.fromRGB(245, 240, 225), map)

	local humanPosts = {
		{ Id = "Vendor", Name = "Vendor", Position = cartBase + Vector3.new(0, 0, 9), Color = Color3.fromRGB(90, 130, 220) },
		{ Id = "Chef", Name = "Chef", Position = Vector3.new(-74, GROUND_Y, 49), Color = Color3.fromRGB(245, 245, 245) },
		{ Id = "Guard", Name = "Guard", Position = standBase + Vector3.new(0, 0, -22), Color = Color3.fromRGB(60, 60, 70), Defends = standBase },
	}

	-- Snackers stroll one shared loop around the picnic lawn, spaced evenly, food in hand.
	local loopRadius = 52
	mapArea("PathLoop", Vector2.new(loopRadius * 2, loopRadius * 2), Vector3.new(0, GROUND_Y, 0), true, map) -- the path the snackers stroll
	local snackerLoop = {}
	for index = 0, 7 do
		local angle = index / 8 * 2 * math.pi
		table.insert(snackerLoop, Vector3.new(math.cos(angle) * loopRadius, GROUND_Y, math.sin(angle) * loopRadius))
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
		NestSpots = nestSpots, -- { Id, Name, Top } for each player nest spot
		LootSpawns = lootSpawns,
		HumanPosts = humanPosts,
		Shelters = shelters, -- ground points under each rain shelter
		BreadLadyPath = { Vector3.new(200, GROUND_Y, -40), Vector3.new(200, GROUND_Y, -90) }, -- she walks in from here to the bench, then out to here
		BreadBench = breadBench, -- where she scatters bread
		GroundY = GROUND_Y,
	}
end

return Greybox
