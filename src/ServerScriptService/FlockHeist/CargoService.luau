--!nonstrict
-- CargoService: loot, grabbing, combined Lift, carrying and banking.
--
-- The rule the whole game rests on:
--   cargo moves when the summed Lift of everyone holding it >= its Weight.
--
-- Carrying is NOT real rope physics. The server owns the cargo and eases it toward
-- the average position of its carriers. Ropes are Beams, purely visual. This keeps
-- the cargo stable no matter how many birds hold it or how laggy they are.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local CargoQuirks = require(script.Parent:WaitForChild("CargoQuirks"))

local CargoService = {}

local cargos = {} -- every cargo record
local carrying = {} -- [Player] = cargo record they hold
local nestPosition = Vector3.zero
local groundY = 0
local lootFolder: Instance? = nil
local notify = function(_player: Player, _text: string) end
local onRobbed = function(_guardId: string, _player: Player) end
local onBanked = function(_def, _carriers: { Player }, _value: number) end
local onRecovered = function(_cargo) end
local payoutMultiplier = function(_lootId: string, _carriers: { Player }): number
	return 1
end

local COLOR_IDLE = Color3.new(1, 1, 1)
local COLOR_READY = Color3.fromRGB(120, 235, 130)
local COLOR_HEAVY = Color3.fromRGB(255, 120, 110)

local function getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function getLift(player: Player): number
	return player:GetAttribute("Lift") or Config.Lift.Base
end

local function totalLift(cargo): number
	local sum = 0
	for _, player in cargo.Carriers do
		sum += getLift(player)
	end
	return sum
end

local function updateLabel(cargo)
	local def = cargo.Def
	local title = CargoQuirks.title(cargo)
	if cargo.Thief then
		cargo.Label.Text = title .. " - grab it back!"
		cargo.Label.TextColor3 = COLOR_HEAVY
	elseif #cargo.Carriers == 0 then
		cargo.Label.Text = string.format("%s - Weight %d", title, def.Weight)
		cargo.Label.TextColor3 = COLOR_IDLE
	else
		local lift = totalLift(cargo)
		cargo.Label.Text = string.format("%s - Lift %d / %d", title, lift, def.Weight)
		cargo.Label.TextColor3 = if lift >= def.Weight then COLOR_READY else COLOR_HEAVY
	end
end

local function attachRope(cargo, player: Player, root: BasePart)
	local grip = Instance.new("Attachment")
	grip.Name = "CarryGrip"
	grip.Position = Vector3.new(0, -2.5, 0)
	grip.Parent = root

	local beam = Instance.new("Beam")
	beam.Attachment0 = grip
	beam.Attachment1 = cargo.RopePoint
	beam.Width0 = 0.18
	beam.Width1 = 0.18
	beam.Segments = 1
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(70, 55, 40))
	beam.Parent = cargo.Part

	cargo.Ropes[player] = { grip, beam }
end

local function detachRope(cargo, player: Player)
	local rope = cargo.Ropes[player]
	if rope then
		for _, instance in rope do
			instance:Destroy()
		end
		cargo.Ropes[player] = nil
	end
end

-- Cargo with nobody holding it falls and waits to be picked up again.
local function settle(cargo)
	if cargo.Thief then
		return -- the seagull has it; it stays in its beak
	end
	if cargo.Lifted then
		cargo.Lifted = false
		cargo.Part.Anchored = false
		cargo.Part:SetNetworkOwner(nil) -- the server owns cargo, even while it falls
		cargo.Part.CanCollide = true
		cargo.Part.AssemblyLinearVelocity = Vector3.zero
	end
	if (cargo.Part.Position - cargo.Home.Position).Magnitude > 1 then
		cargo.DroppedAt = os.clock()
	end
end

local function removeCarrier(cargo, player: Player)
	local index = table.find(cargo.Carriers, player)
	if index then
		table.remove(cargo.Carriers, index)
	end
	detachRope(cargo, player)
	if carrying[player] == cargo then
		carrying[player] = nil
	end
	if player.Parent then
		player:SetAttribute("CarrySpeed", 1)
		player:SetAttribute("Carrying", nil)
	end
	if cargo.State == "Active" then
		if #cargo.Carriers == 0 then
			settle(cargo)
		end
		updateLabel(cargo)
	end
end

local function resetHome(cargo)
	for _, player in table.clone(cargo.Carriers) do
		removeCarrier(cargo, player)
	end
	cargo.Thief = nil
	CargoQuirks.reset(cargo)
	local part = cargo.Part
	part.Anchored = true
	part.AssemblyLinearVelocity = Vector3.zero
	part.AssemblyAngularVelocity = Vector3.zero
	if cargo.Holder then
		-- Held loot goes back into the holder's hand: a fresh snack.
		cargo.InHand = true
		cargo.RegrowAt = nil
		part.CanCollide = false
		part.CFrame = cargo.Holder.CFrame * cargo.HoldOffset
	else
		part.CanCollide = true
		part.CFrame = cargo.Home
	end
	part.Transparency = 0
	cargo.Prompt.Enabled = true
	cargo.Billboard.Enabled = true
	cargo.Lifted = false
	cargo.DroppedAt = nil
	cargo.State = "Active"
	updateLabel(cargo)
end

local function bank(cargo)
	cargo.State = "Banked"
	local def = cargo.Def
	local carriers = table.clone(cargo.Carriers)
	-- Quirks can lower the payout (fallen slices, a squashed cake); an order can multiply it.
	local multiplier = payoutMultiplier(def.Id, carriers)
	local value = CargoQuirks.payout(cargo) * multiplier
	local bonus = if multiplier > 1 then string.format(" (Order Up x%d!)", multiplier) else ""
	for _, player in carriers do
		local stats = player:FindFirstChild("leaderstats")
		local crumbs = stats and stats:FindFirstChild("Crumbs")
		if crumbs then
			-- Full payout to every carrier. Never split: one more bird must never cost anyone.
			crumbs.Value += value
		end
		notify(player, string.format("Banked %s: +%d Crumbs%s", def.Name, value, bonus))
		removeCarrier(cargo, player)
	end
	-- After the personal "Banked" toasts, so a server-wide message is not overwritten by them.
	onBanked(def, carriers, value)

	local part = cargo.Part
	part.Anchored = true
	part.CanCollide = false
	part.Transparency = 1
	cargo.Prompt.Enabled = false
	cargo.Billboard.Enabled = false
	cargo.Lifted = false

	-- A snatched snack comes back on the snacker's schedule, other loot on the respawn timer.
	local delay = if cargo.RegrowAt then math.max(0, cargo.RegrowAt - os.clock()) else Config.Cargo.RespawnSeconds
	task.delay(delay, function()
		resetHome(cargo)
	end)
end

local function tryGrab(cargo, player: Player)
	if cargo.State ~= "Active" then
		return
	end
	-- Triggering the prompt on cargo you already hold lets go of it.
	if carrying[player] == cargo then
		removeCarrier(cargo, player)
		return
	end
	if carrying[player] then
		notify(player, "Drop what you are carrying first (F)")
		return
	end
	local root = getRoot(player)
	if not root then
		return
	end
	if (player:GetAttribute("DizzyUntil") or 0) > Workspace:GetServerTimeNow() then
		return
	end
	local reach = Config.Cargo.GrabDistance + cargo.Reach + 4
	if (root.Position - cargo.Part.Position).Magnitude > reach then
		return
	end

	table.insert(cargo.Carriers, player)
	carrying[player] = cargo
	cargo.DroppedAt = nil
	attachRope(cargo, player, root)
	player:SetAttribute("Carrying", cargo.Def.Name)
	updateLabel(cargo)
	Sfx.play("Grab", cargo.Part)

	local lift = totalLift(cargo)
	local wasHeld = cargo.InHand or cargo.Thief ~= nil
	if cargo.Thief then
		-- Grabbed back out of the seagull's beak.
		cargo.Thief = nil
		onRecovered(cargo)
	elseif cargo.InHand then
		-- Snatched out of a snacker's hand.
		cargo.InHand = false
		cargo.RegrowAt = os.clock() + Config.Snacker.RegrowSeconds
		onRobbed(cargo.Guard, player)
	end
	if wasHeld and lift < cargo.Def.Weight then
		-- Too heavy to fly off with: it is knocked loose and falls.
		cargo.Part.Anchored = false
		cargo.Part:SetNetworkOwner(nil)
		cargo.Part.CanCollide = true
	end
	if lift < cargo.Def.Weight then
		notify(
			player,
			string.format("Too heavy! Lift %d of %d. Bring more birds or upgrade Lift at the nest.", lift, cargo.Def.Weight)
		)
	end
end

-- entry: { Id, Guard, Surface } for loot that sits somewhere,
-- or { Id, Guard, Holder, HoldOffset } for loot carried around in a human's hand.
local function createCargo(entry, folder: Instance)
	local def = Config.getLoot(entry.Id)
	local home = if entry.Holder
		then entry.Holder.CFrame * entry.HoldOffset
		else CFrame.new(entry.Surface + Vector3.new(0, def.Size.Y / 2, 0))
	local reach = math.max(def.Size.X, def.Size.Y, def.Size.Z) / 2

	local part = Instance.new("Part")
	part.Name = def.Id
	part.Size = def.Size
	part.Color = def.Color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = entry.Holder == nil -- birds must not bump into food held overhead
	part.CFrame = home
	part:SetAttribute("Weight", def.Weight)
	part:SetAttribute("Value", def.Value)

	local ropePoint = Instance.new("Attachment")
	ropePoint.Name = "RopePoint"
	ropePoint.Position = Vector3.new(0, def.Size.Y / 2, 0)
	ropePoint.Parent = part

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Info"
	billboard.Size = UDim2.fromOffset(230, 30)
	billboard.StudsOffset = Vector3.new(0, def.Size.Y / 2 + 2.2, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 70
	billboard.Parent = part

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextStrokeTransparency = 0.3
	label.Parent = billboard

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Grab / let go"
	prompt.ObjectText = def.Name
	prompt.HoldDuration = 0
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = Config.Cargo.GrabDistance + reach
	prompt.RequiresLineOfSight = false
	prompt.Parent = part

	part.Parent = folder

	local cargo = {
		Def = def,
		Part = part,
		Home = home,
		Guard = entry.Guard,
		Holder = entry.Holder,
		HoldOffset = entry.HoldOffset,
		InHand = entry.Holder ~= nil,
		RegrowAt = nil,
		Thief = nil, -- the seagull part, while the seagull has it
		ThiefOffset = nil,
		Reach = reach,
		RopePoint = ropePoint,
		Billboard = billboard,
		Label = label,
		Prompt = prompt,
		Carriers = {},
		Ropes = {},
		Lifted = false,
		DroppedAt = nil,
		State = "Active",
	}

	prompt.Triggered:Connect(function(player)
		tryGrab(cargo, player)
	end)

	CargoQuirks.reset(cargo)
	updateLabel(cargo)
	table.insert(cargos, cargo)
end

local function stepCargo(cargo, dt: number, now: number)
	local part = cargo.Part
	local tuning = Config.Cargo

	-- Let go of anyone who left, died or strayed too far.
	local leash = (if cargo.Lifted then tuning.DropLeash else tuning.HoldLeash) + cargo.Reach
	for index = #cargo.Carriers, 1, -1 do
		local player = cargo.Carriers[index]
		local root = getRoot(player)
		if not player.Parent or not root then
			removeCarrier(cargo, player)
		elseif (root.Position - part.Position).Magnitude > leash then
			removeCarrier(cargo, player)
			notify(player, "You lost your grip!")
		end
	end

	local count = #cargo.Carriers
	if count == 0 then
		if cargo.Thief then
			part.CFrame = cargo.Thief.CFrame * cargo.ThiefOffset -- dangling from the seagull
			updateLabel(cargo)
			return
		end
		if cargo.InHand then
			part.CFrame = cargo.Holder.CFrame * cargo.HoldOffset -- follow the snacker around
			return
		end
		if cargo.RegrowAt and now >= cargo.RegrowAt then
			resetHome(cargo) -- nobody is carrying the stolen snack any more: the snacker gets a new one
			return
		end
		if cargo.DroppedAt and now - cargo.DroppedAt > tuning.AbandonSeconds then
			resetHome(cargo)
		elseif part.Position.Y < groundY - 60 then
			resetHome(cargo)
		end
		return
	end

	local lift = totalLift(cargo)
	local weight = cargo.Def.Weight

	if lift < weight then
		-- Held but too heavy. If it was in the air (someone let go), it falls.
		if cargo.Lifted then
			cargo.Lifted = false
			part.Anchored = false
			part:SetNetworkOwner(nil)
			part.CanCollide = true
		end
		for _, player in cargo.Carriers do
			player:SetAttribute("CarrySpeed", 1)
		end
		updateLabel(cargo)
		return
	end

	if not cargo.Lifted then
		cargo.Lifted = true
		part.Anchored = true
		part.CanCollide = false
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
	end

	local sum = Vector3.zero
	local velocity = Vector3.zero
	for _, player in cargo.Carriers do
		local root = getRoot(player)
		if root then
			sum += root.Position
			velocity += root.AssemblyLinearVelocity
		end
	end
	local centroid = sum / count
	CargoQuirks.step(cargo, velocity / count, dt, now)

	local halfHeight = part.Size.Y / 2
	local target = centroid - Vector3.new(0, tuning.HangOffset + halfHeight, 0)
	-- Never sink below the lawn.
	target = Vector3.new(target.X, math.max(target.Y, groundY + halfHeight), target.Z)

	local alpha = 1 - math.exp(-tuning.FollowRate * dt)
	local position = part.Position:Lerp(target, alpha)
	part.CFrame = CFrame.new(position) * cargo.Home.Rotation * CargoQuirks.rotation(cargo)

	-- Surplus Lift buys speed: barely enough Lift is a slow, vulnerable crawl.
	local surplus = (lift - weight) / weight
	local speed = math.clamp(
		tuning.MinCarrySpeed + (1 - tuning.MinCarrySpeed) * (surplus / tuning.FullSpeedSurplus),
		tuning.MinCarrySpeed,
		1
	)
	for _, player in cargo.Carriers do
		player:SetAttribute("CarrySpeed", speed)
	end
	updateLabel(cargo)

	if (position - nestPosition).Magnitude <= Config.Nest.Radius then
		bank(cargo)
	end
end

-- Public API ---------------------------------------------------------------

-- Makes `player` let go of whatever they hold. Returns true if they held something.
function CargoService.forceDrop(player: Player, dizzySeconds: number?): boolean
	local cargo = carrying[player]
	if cargo then
		removeCarrier(cargo, player)
	end
	if dizzySeconds and dizzySeconds > 0 then
		player:SetAttribute("DizzyUntil", Workspace:GetServerTimeNow() + dizzySeconds)
	end
	return cargo ~= nil
end

function CargoService.isCarrying(player: Player): boolean
	return carrying[player] ~= nil
end

-- Everyone currently holding loot guarded by the human with this id.
function CargoService.getGuardedCarriers(guardId: string): { Player }
	local result = {}
	for _, cargo in cargos do
		if cargo.Guard == guardId and cargo.State == "Active" then
			for _, player in cargo.Carriers do
				table.insert(result, player)
			end
		end
	end
	return result
end

-- Every player whose carried cargo is in the air: what the seagull hunts.
function CargoService.getAirborneCarriers(): { Player }
	local result = {}
	for player, cargo in carrying do
		if cargo.Lifted and cargo.State == "Active" then
			table.insert(result, player)
		end
	end
	return result
end

-- The seagull snatches whatever `player` carries. Every carrier loses it. Returns the cargo or nil.
function CargoService.steal(player: Player, thief: BasePart, offset: CFrame)
	local cargo = carrying[player]
	if not cargo or not cargo.Lifted then
		return nil
	end
	cargo.Thief = thief
	cargo.ThiefOffset = offset
	for _, carrier in table.clone(cargo.Carriers) do
		removeCarrier(cargo, carrier)
	end
	cargo.Lifted = false
	cargo.DroppedAt = nil
	cargo.Part.Anchored = true
	cargo.Part.CanCollide = false
	updateLabel(cargo)
	return cargo
end

-- The seagull got away: the loot goes back where it came from.
function CargoService.release(cargo)
	if cargo.Thief then
		resetHome(cargo)
	end
end

-- Loot that a human carries around (a snacker's lunch). Called by HumanService.
function CargoService.addHeldCargo(entry)
	createCargo(entry, lootFolder)
end

function CargoService.init(options)
	local layout = options.Layout
	nestPosition = layout.NestPosition
	groundY = layout.GroundY
	lootFolder = layout.LootFolder
	notify = options.Notify or notify
	onRobbed = options.OnRobbed or onRobbed
	onBanked = options.OnBanked or onBanked
	onRecovered = options.OnRecovered or onRecovered
	payoutMultiplier = options.PayoutMultiplier or payoutMultiplier
	CargoQuirks.init({ Jolt = options.Jolt })

	for _, entry in layout.LootSpawns do
		createCargo(entry, layout.LootFolder)
	end

	Players.PlayerRemoving:Connect(function(player)
		CargoService.forceDrop(player)
		carrying[player] = nil
	end)

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, cargo in cargos do
			if cargo.State == "Active" then
				stepCargo(cargo, dt, now)
			end
		end
	end)
end

return CargoService
