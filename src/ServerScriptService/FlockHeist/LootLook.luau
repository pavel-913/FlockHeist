--!nonstrict
-- LootLook: the modelled look of loot (Config.Loot's Model). The cargo Part stays the grab, weight and collision
-- box at the loot's Config size, made invisible; a clone of ServerStorage.LootModels[Model] sits inside it, scaled to
-- fit, welded, white (so the mesh's painted colours show), never colliding, touching or taken by raycasts.
--
--   build(part, def)          adds the look to a fresh cargo part; returns the look ({ Model, Welds }) or nil
--   dropPiece(look, name)     hides one part of the look (a pizza slice, the cake topper) and drops a copy of it
--   lean(look, degrees)       the cake: middle and top tiers lean by up to `degrees`, the top twice as much
--   outline(part, color)      a rarity outline on the look (or the grey-box part); "rainbow" cycles its colour
--   setPiece(look, name, on)  shows or hides one piece; setVisible(look, on) the whole look
--
-- Loot without a Model keeps its grey-box part; build returns nil.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local LL = Config.LootLook
local RAINBOW_TAG = "FlockHeistRainbowOutline"

local LootLook = {}

local templates = ServerStorage:WaitForChild(LL.Folder)

function LootLook.build(part: BasePart, def)
	local template = def.Model and templates:FindFirstChild(def.Model)
	if not template then
		return nil
	end
	local model = template:Clone()
	model.Name = "Look"
	local _, size = model:GetBoundingBox()
	-- Uniform scale so the whole model fits inside the box (the box covers the model, never the other way).
	local scale = math.min(def.Size.X / size.X, def.Size.Y / size.Y, def.Size.Z / size.Z)
	model:ScaleTo(model:GetScale() * scale)
	local centre = model:GetBoundingBox()
	model:PivotTo(part.CFrame * centre:ToObjectSpace(model:GetPivot()))
	local welds = {}
	for _, piece in model:GetDescendants() do
		if piece:IsA("BasePart") then
			piece.Anchored = false
			piece.CanCollide = false
			piece.CanQuery = false
			piece.CanTouch = false
			piece.Massless = true
			piece.Color = Color3.new(1, 1, 1)
			local weld = Instance.new("Weld") -- a Weld, not a WeldConstraint: lean() moves its C0
			weld.Part0 = part
			weld.Part1 = piece
			weld.C0 = part.CFrame:ToObjectSpace(piece.CFrame)
			weld.Parent = piece
			welds[piece.Name] = { Weld = weld, C0 = weld.C0, Piece = piece }
		end
	end
	model.Parent = part
	part.Transparency = 1
	return { Model = model, Welds = welds, Part = part }
end

-- Hides `name` on the look and drops a loose copy of it, gone after Quirks.Slices.FallenSliceSeconds. False if there is no such
-- visible piece (the caller falls back to its grey-box chunk).
function LootLook.dropPiece(look, name: string): boolean
	local entry = look and look.Welds[name]
	if not entry or entry.Piece.Transparency >= 1 then
		return false
	end
	local fallen = entry.Piece:Clone()
	for _, child in fallen:GetChildren() do
		child:Destroy() -- its weld
	end
	fallen.Name = "Fallen" .. name
	fallen.CanCollide = true -- the template's collision fidelity is Box
	fallen.CFrame = entry.Piece.CFrame
	fallen.Parent = look.Part.Parent
	fallen:SetNetworkOwner(nil) -- the server owns everything cargo-related
	Debris:AddItem(fallen, Config.Quirks.Slices.FallenSliceSeconds) -- the cake topper too
	entry.Piece.Transparency = 1
	return true
end

-- Shows or hides one piece without dropping a copy (a trophy keeping its lost slices, a fresh pizza).
function LootLook.setPiece(look, name: string, visible: boolean)
	local entry = look and look.Welds[name]
	if entry then
		entry.Piece.Transparency = if visible then 0 else 1
	end
end

-- Shows or hides the whole look (the banked original waiting to respawn), keeping hidden pieces hidden.
function LootLook.setVisible(look, visible: boolean)
	if look then
		look.Model.Parent = if visible then look.Part else nil
	end
end

-- Chick mode: the whole look at `scale` of its built size, sinking so its bottom stays on the box's bottom.
-- Rescales each piece and its weld offset from the built values; the caller then re-applies lean
-- (CargoQuirks.refreshLook), which works from the scaled offsets. Hidden slices stay hidden.
function LootLook.setScale(look, scale: number)
	if not look or look.Scale == scale then
		return
	end
	look.Scale = scale
	local drop = Vector3.new(0, -(1 - scale) * look.Part.Size.Y / 2, 0)
	local named = {} -- [piece] = its Welds entry (one per name; lean() reads and leans these)
	for _, entry in look.Welds do
		named[entry.Piece] = entry
	end
	look.Bases = look.Bases or {} -- [piece] = { Size, C0 } as built, unleaned; every piece, also ones that share a name
	for _, piece in look.Model:GetDescendants() do
		local weld = piece:IsA("BasePart") and piece:FindFirstChildOfClass("Weld")
		if weld then
			local entry = named[piece]
			local base = look.Bases[piece] or { Size = piece.Size, C0 = if entry then entry.C0 else weld.C0 }
			look.Bases[piece] = base
			piece.Size = base.Size * scale
			weld.C0 = base.C0.Rotation + base.C0.Position * scale + drop
			if entry then
				entry.C0 = weld.C0 -- the unleaned offset at this scale: lean() (refreshLook) leans from it
			end
		end
	end
end

-- The cake's tiers lean over: the middle tier and everything on it tilt about the middle tier's base by half of
-- `degrees`, the top tier and topper by the other half again about the top tier's base.
function LootLook.lean(look, degrees: number)
	if not look then
		return
	end
	local function about(entryName: string, angle: number): CFrame
		local base = look.Welds[entryName]
		local bottom = base.C0 * CFrame.new(0, -base.Piece.Size.Y / 2, 0)
		return CFrame.new(bottom.Position) * CFrame.Angles(0, 0, math.rad(angle)) * CFrame.new(-bottom.Position)
	end
	if not (look.Welds[LL.CakeMiddle] and look.Welds[LL.CakeTop]) then
		return
	end
	local middle = about(LL.CakeMiddle, degrees / 2)
	local top = middle * about(LL.CakeTop, degrees / 2)
	look.Welds[LL.CakeMiddle].Weld.C0 = middle * look.Welds[LL.CakeMiddle].C0
	for _, name in { LL.CakeTop, LL.CakeTopper } do
		local entry = look.Welds[name]
		if entry then
			entry.Weld.C0 = top * entry.C0
		end
	end
end

-- A rarity outline (Highlight) on the look, or on the part when it has none. `color` "rainbow" cycles.
-- Named RollDress so CargoService's re-roll clears it with the rest of the dress. It starts disabled: each
-- client turns on only the nearest few (FlightClient, Config.LootLook.OutlineMax).
function LootLook.outline(part: BasePart, color: Color3 | string, name: string?): Highlight
	local glow = Instance.new("Highlight")
	glow.Name = name or "RollDress"
	glow.Adornee = part:FindFirstChild("Look") or part
	glow.FillTransparency = 1
	glow.OutlineTransparency = 0
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Enabled = false
	CollectionService:AddTag(glow, LL.OutlineTag)
	if color == "rainbow" then
		CollectionService:AddTag(glow, RAINBOW_TAG)
	else
		glow.OutlineColor = color :: Color3
	end
	glow.Parent = part
	return glow
end

local sinceCycle = 0
RunService.Heartbeat:Connect(function(dt)
	sinceCycle += dt
	if sinceCycle < LL.RainbowStepSeconds then
		return
	end
	sinceCycle = 0
	local hue = (os.clock() / LL.RainbowCycleSeconds) % 1
	for _, glow in CollectionService:GetTagged(RAINBOW_TAG) do
		glow.OutlineColor = Color3.fromHSV(hue, 0.8, 1)
	end
end)

return LootLook
