--!nonstrict
-- Reads the park from Workspace.Map, which is saved in the place so it can be edited in Studio.
-- Map folders: Ground, Paths, Trees, Props, Buildings, Landmarks. Multi-part things are Models.
--
-- Gameplay points are Attachments inside the map parts, so moving a part moves its points:
--   NestSpot (Id, Name, Order)            a player nest spot; Order matches Config.NestColors
--   NestCentre                            the Big Tree's celebration point
--   Loot (Kind, Guard, Place, RareSpot)   a fixed food spot on a surface; RareSpot: rares appear only at these (if any)
--   Loot (Quarter, Size, Hidden, Place)   a random spawn point (LootSpawner); no Kind. Size: Small, Medium, Large
--   HumanPost (Id, Name, Color, Defends)  a human's post; with Defends he guards his parent part's centre
--   Shelter                               ground under a rain shelter
--   BreadSpot                             where the Bread Lady scatters bread
--   BreadLadyPath (Order)                 where she walks in from (1) and out to (2)
-- Snackers stroll the circle drawn by Map.Paths.PathLoop (its centre and width).
-- The minimap outlines parts tagged FlockHeistMapShape (MapRound attribute for round ones).

local Workspace = game:GetService("Workspace")

local Greybox = {}

-- The four snackers on the loop: the loop point each starts on (of 8), what it eats, its shirt.
local SNACKERS = {
	{ Start = 1, Snack = "Fry", Color = Color3.fromRGB(230, 150, 190) },
	{ Start = 3, Snack = "HotDog", Color = Color3.fromRGB(120, 200, 160) },
	{ Start = 5, Snack = "Fry", Color = Color3.fromRGB(240, 190, 90) },
	{ Start = 7, Snack = "HotDog", Color = Color3.fromRGB(150, 140, 230) },
}
local LOOP_POINTS = 8

local function byOrder(a, b)
	return a.Order < b.Order
end

function Greybox.build()
	local map = Workspace:FindFirstChild("Map")
	assert(map, "[FlockHeist] Workspace.Map is missing: the park is saved in the place, not built by code")

	local old = Workspace:FindFirstChild("FlockHeist")
	if old then
		old:Destroy()
	end
	local root = Instance.new("Folder")
	root.Name = "FlockHeist"
	local lootFolder = Instance.new("Folder")
	lootFolder.Name = "Loot"
	lootFolder.Parent = root
	local humanFolder = Instance.new("Folder")
	humanFolder.Name = "Humans"
	humanFolder.Parent = root
	root.Parent = Workspace

	local lawn = map.Ground.Lawn
	local groundY = lawn.Position.Y + lawn.Size.Y / 2

	local nestSpots, lootSpawns, lootPoints, humanPosts, shelters, breadPath = {}, {}, {}, {}, {}, {}
	local nestPosition, breadBench
	for _, point in map:GetDescendants() do
		if not point:IsA("Attachment") then
			continue
		end
		local at = point.WorldPosition
		local kind = point.Name
		if kind == "NestSpot" then
			table.insert(nestSpots, { Id = point:GetAttribute("Id"), Name = point:GetAttribute("Name"), Top = at, Order = point:GetAttribute("Order") })
		elseif kind == "NestCentre" then
			nestPosition = at
		elseif kind == "Loot" and point:GetAttribute("Size") then
			table.insert(lootPoints, { Surface = at, Quarter = point:GetAttribute("Quarter"), Size = point:GetAttribute("Size"), Hidden = point:GetAttribute("Hidden"), Place = point:GetAttribute("Place") })
		elseif kind == "Loot" then
			table.insert(lootSpawns, { Id = point:GetAttribute("Kind"), Surface = at, Guard = point:GetAttribute("Guard"), Place = point:GetAttribute("Place"), RareSpot = point:GetAttribute("RareSpot") })
		elseif kind == "HumanPost" then
			local centre = point.Parent.Position
			table.insert(humanPosts, {
				Id = point:GetAttribute("Id"),
				Name = point:GetAttribute("Name"),
				Position = at,
				Color = point:GetAttribute("Color"),
				Defends = if point:GetAttribute("Defends") then Vector3.new(centre.X, groundY, centre.Z) else nil,
			})
		elseif kind == "Shelter" then
			table.insert(shelters, at)
		elseif kind == "BreadSpot" then
			breadBench = at
		elseif kind == "BreadLadyPath" then
			table.insert(breadPath, { Order = point:GetAttribute("Order"), Position = at })
		end
	end
	table.sort(nestSpots, byOrder)
	table.sort(breadPath, byOrder)
	assert(nestPosition and breadBench and #breadPath == 2 and #nestSpots > 0, "[FlockHeist] Workspace.Map is missing gameplay attachments")

	-- The layout promises: nest spots at least 80 studs apart, between 20 and 70 studs up. Warn only, so a
	-- layout edit in Studio never stops the server.
	for i, a in nestSpots do
		local height = a.Top.Y - groundY
		if height < 20 or height > 70 then
			warn(string.format("[FlockHeist] %s nest is %.0f studs up (want 20 to 70)", a.Name, height))
		end
		for j = i + 1, #nestSpots do
			local b = nestSpots[j]
			local apart = (Vector3.new(a.Top.X, 0, a.Top.Z) - Vector3.new(b.Top.X, 0, b.Top.Z)).Magnitude
			if apart < 80 then
				warn(string.format("[FlockHeist] %s and %s are only %.0f studs apart (want 80)", a.Name, b.Name, apart))
			end
		end
	end

	-- Snackers stroll one shared loop around the picnic lawn, spaced evenly, food in hand.
	local pathLoop = map.Paths.PathLoop
	local loopRadius = pathLoop.Size.X / 2
	local snackerLoop = {}
	for index = 0, LOOP_POINTS - 1 do
		local angle = index / LOOP_POINTS * 2 * math.pi
		table.insert(snackerLoop, Vector3.new(pathLoop.Position.X + math.cos(angle) * loopRadius, groundY, pathLoop.Position.Z + math.sin(angle) * loopRadius))
	end
	for index, snacker in SNACKERS do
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
		NestPosition = nestPosition,
		NestSpots = nestSpots, -- { Id, Name, Top } for each player nest spot
		LootSpawns = lootSpawns,
		LootPoints = lootPoints, -- random spawn points { Surface, Quarter, Size, Hidden, Place }
		HumanPosts = humanPosts,
		Shelters = shelters, -- ground points under each rain shelter
		BreadLadyPath = { breadPath[1].Position, breadPath[2].Position }, -- she walks in from here to the bench, then out to here
		BreadBench = breadBench, -- where she scatters bread
		GroundY = groundY,
	}
end

return Greybox
