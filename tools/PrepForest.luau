-- Prepares the KayKit Forest pack in ServerStorage.Assets.Forest for use in the map:
-- scale, base-centre pivots, a "Role" attribute, collision settings, colliders and tagged Canopy boxes.
-- Run in Studio Edit mode (command bar or the Studio MCP). Safe to run again: it rebuilds from MeshSize.
-- Every number comes from Config.Map.Forest. Returns a count per role, then one line per model.
local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local C = require(ReplicatedStorage.FlockHeist.Config:Clone()).Map.Forest -- a clone skips the require cache
local R = C.RoleMinHeight
local forest = ServerStorage.Assets.Forest

local function meshOf(model: Model): MeshPart
	local parts = {}
	for _, d in model:GetDescendants() do
		if d:IsA("MeshPart") then table.insert(parts, d) end
	end
	assert(#parts == 1, model.Name .. ": expected exactly one MeshPart, found " .. #parts)
	return parts[1]
end

local function addBox(model: Model, name: string, cf: CFrame, size: Vector3, solid: boolean)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = solid
	p.CanQuery = solid -- canopies stay out of raycasts so landing checks never stand on leaves
	p.CanTouch = not solid -- canopies keep Touched for the later hide-in-leaves code
	p.Transparency = 1
	p.CastShadow = false
	p.CFrame = cf
	p.Size = size
	p.Parent = model
	if name == "Canopy" then CollectionService:AddTag(p, "Canopy") end
	return p
end

local function roleOf(category: string, height: number): string
	if category == "BigTree" or category == "SmallTree" then
		return if height >= R.BigTree then "BigTree" elseif height >= R.Tree then "Tree" else "YoungTree"
	elseif category == "Bush" then
		return if height >= R.Hedge then "Hedge" else "Shrub"
	elseif category == "Rock" then
		return if height >= R.Rock then "Rock" else "Pebble"
	end
	return "Grass"
end

-- Uniform factor: tallest tree in the pack -> C.TallestTree studs.
local tallest = 0
for _, m in forest:GetChildren() do
	if m.Name:match("^Tree_") then tallest = math.max(tallest, meshOf(m).MeshSize.Y) end
end
local uniform = C.TallestTree / tallest

local lines, counts = {}, {}
for _, model in forest:GetChildren() do
	for _, child in model:GetChildren() do
		if child.Name == "Collider" or child.Name == "Canopy" then child:Destroy() end
	end
	local mesh = meshOf(model)
	local name = model.Name
	local category = name:match("^(%a+)_")
	if category == "Tree" then
		category = if mesh.MeshSize.Y * uniform >= C.BigTreeMinHeight then "BigTree" else "SmallTree"
	end
	local catScale = assert(C.CategoryScale[category], name .. ": no category")
	model:ScaleTo(uniform * catScale)
	local role = roleOf(category, mesh.Size.Y)
	model:SetAttribute("Role", role)
	counts[role] = (counts[role] or 0) + 1

	mesh.Anchored = true
	mesh.CollisionFidelity = Enum.CollisionFidelity.Box
	mesh.CanCollide = false
	mesh.CanQuery = false -- the colliders are what raycasts and landings see
	mesh.CanTouch = false
	if category == "Grass" then mesh.CastShadow = false end

	-- Mesh space -> world: Roblox centres the mesh bounds in the part and stretches by Size / MeshSize.
	local k = mesh.Size / mesh.MeshSize
	local pivot = mesh.CFrame * CFrame.new(0, -mesh.Size.Y / 2, 0)
	local extra = ""

	if role == "Rock" then
		addBox(model, "Collider", mesh.CFrame, mesh.Size * Vector3.new(C.RockColliderFill, 1, C.RockColliderFill), true)
	elseif role == "Hedge" then
		addBox(model, "Canopy", mesh.CFrame, mesh.Size, false)
	elseif category == "BigTree" or category == "SmallTree" then
		local em = AssetService:CreateEditableMeshAsync(Content.fromUri(mesh.MeshId))
		local verts = {}
		local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, v in em:GetVertices() do
			local q = em:GetPosition(v)
			table.insert(verts, q)
			mn, mx = mn:Min(q), mx:Max(q)
		end
		local centre, h = (mn + mx) / 2, mx.Y - mn.Y
		local function toWorld(q: Vector3) return mesh.CFrame * ((q - centre) * k) end

		-- Trunk footprint: the mesh's lowest slice.
		local bmn, bmx = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, q in verts do
			if q.Y < mn.Y + h * C.TrunkSampleHeight then bmn, bmx = bmn:Min(q), bmx:Max(q) end
		end

		-- Leaves start where upward probes (outside the trunk) first hit the mesh.
		local isBare = name:match("^Tree_Bare") ~= nil
		local trunkTop = mn.Y + h * C.BareTrunkTop
		if not isBare then
			local hits, N = {}, 16
			for i = 0, N do
				for j = 0, N do
					local x = mn.X + (mx.X - mn.X) * i / N
					local z = mn.Z + (mx.Z - mn.Z) * j / N
					if x > bmn.X and x < bmx.X and z > bmn.Z and z < bmx.Z then continue end
					local _, hit = em:RaycastLocal(Vector3.new(x, mn.Y - 1, z), Vector3.new(0, h * 2, 0))
					if hit then table.insert(hits, hit.Y) end
				end
			end
			assert(#hits > 0, name .. ": no canopy found")
			table.sort(hits)
			trunkTop = hits[math.max(1, math.ceil(#hits * C.CanopyBottomPercentile))]
		end

		-- Bare trees: follow the trunk up from its base with sideways rays cast from inside it
		-- (the first wall hit each way recentres the probe), then chain thin boxes to the top.
		local pole = {}
		if isBare then
			local reach = (mx - mn).Magnitude
			local c = Vector3.new((bmn.X + bmx.X) / 2, 0, (bmn.Z + bmx.Z) / 2)
			for i = 1, C.BarePoleProbes do
				local y = mn.Y + h * i / C.BarePoleProbes
				local origin = Vector3.new(c.X, y, c.Z)
				local d = {}
				for n, dir in { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis } do
					local _, hit = em:RaycastLocal(origin, dir * reach)
					d[n] = hit and (hit - origin).Magnitude
				end
				if not (d[1] and d[2] and d[3] and d[4]) then break end -- past the tip
				c = Vector3.new(c.X + (d[1] - d[2]) / 2, 0, c.Z + (d[3] - d[4]) / 2)
				if y >= trunkTop - h / C.BarePoleProbes then
					table.insert(pole, { p = Vector3.new(c.X, y, c.Z), w = math.max(d[1] + d[2], d[3] + d[4]) })
				end
			end
			assert(#pole > 0, name .. ": lost the trunk")
			local last = pole[#pole]
			table.insert(pole, { p = Vector3.new(last.p.X, mx.Y, last.p.Z), w = last.w }) -- on to full height
		end
		em:Destroy()

		-- Trees pivot on the trunk base, not the bounding-box centre (crowns lean off the trunk).
		pivot = CFrame.new(toWorld(Vector3.new((bmn.X + bmx.X) / 2, mn.Y, (bmn.Z + bmx.Z) / 2)))
		local trunkMin = Vector3.new(bmn.X, mn.Y, bmn.Z)
		local trunkMax = Vector3.new(bmx.X, trunkTop, bmx.Z)
		local collider = addBox(model, "Collider", CFrame.new(toWorld((trunkMin + trunkMax) / 2)), (trunkMax - trunkMin) * k, true)
		extra = string.format("  trunk %.1f wide x %.1f tall", math.max(collider.Size.X, collider.Size.Z), collider.Size.Y)

		if isBare then
			local step, segments = C.BarePoleProbesPerSegment, 0
			local i = 1
			while i < #pole do
				local j = math.min(i + step, #pole)
				local a, b = toWorld(pole[i].p), toWorld(pole[j].p)
				local dir = (b - a).Unit
				local up = if math.abs(dir.X) < math.abs(dir.Z) then Vector3.xAxis else Vector3.zAxis
				local w = (pole[i].w + pole[j].w) / 2 * k.X
				-- Each segment overlaps its neighbour by one width so bends leave no gap.
				addBox(model, "Collider", CFrame.lookAt((a + b) / 2, b, up), Vector3.new(w, w, (b - a).Magnitude + w), true)
				segments += 1
				i = j
			end
			extra ..= string.format(", pole %d segments to %.1f", segments, toWorld(pole[#pole].p).Y - pivot.Y)
		else
			-- Canopy box: every vertex above the trunk top.
			local cmn, cmx = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, q in verts do
				if q.Y >= trunkTop then cmn, cmx = cmn:Min(q), cmx:Max(q) end
			end
			local canopy = addBox(model, "Canopy", CFrame.new(toWorld((cmn + cmx) / 2)), (cmx - cmn) * k, false)
			extra ..= string.format(", canopy %.1f to %.1f", canopy.Position.Y - canopy.Size.Y / 2 - pivot.Y, canopy.Position.Y + canopy.Size.Y / 2 - pivot.Y)
		end
	end

	model.WorldPivot = pivot
	table.insert(lines, string.format("%-30s %-9s %5.2f studs%s", name, role, mesh.Size.Y, extra))
	task.wait()
end

local summary = { string.format("uniform factor %.5f", uniform) }
for _, role in { "BigTree", "Tree", "YoungTree", "Hedge", "Shrub", "Rock", "Pebble", "Grass" } do
	table.insert(summary, string.format("%s: %d", role, counts[role] or 0))
end
return table.concat(summary, ", ") .. "\n" .. table.concat(lines, "\n")
