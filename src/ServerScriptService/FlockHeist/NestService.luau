--!nonstrict
-- NestService (raid experiment): one nest per player, up to the number of nest slots in the park.
--
--   Assign    a joining player gets the first free nest, with their name on its sign.
--   Income    every resting trophy on a nest earns its owner Crumbs per second, by Weight.
--   Protect   a nest is safe for a while after its owner joins and after each successful raid.
--   Alert     the owner gets a toast and an arrow when someone lifts a trophy off their nest.
--   Defend    the owner can swat an intruder near them: wind-up, then knock loose and dizzy.
--
-- Trophies themselves are cargo records owned by CargoService; this module only keeps
-- the nests, their slots and their timers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local NestService = {}

local NEST_SIZE = Vector3.new(10, 1, 10)
local OWNED_COLOR = Color3.fromRGB(160, 120, 80)
local EMPTY_COLOR = Color3.fromRGB(120, 120, 120)

local nests = {}
local byPlayer: { [Player]: any } = {}
local lastSwat: { [Player]: number } = {}

local api = {
	Notify = function(_player: Player, _text: string) end,
	TrophyWeight = function(_nest): number
		return 0
	end,
	RemoveTrophies = function(_nest) end,
	ForceDrop = function(_player: Player, _dizzySeconds: number) end,
	Knockback = function(_player: Player, _from: Vector3) end,
	RaidAlert = function(_player: Player, _nestPosition: Vector3) end,
	CarriesTrophyOf = function(_player: Player, _nest): boolean
		return false
	end,
}

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	-- fwjelaa-ignore: findfirstchild-chain (returned with a type cast, not indexed; callers nil-check it)
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function protectedFor(nest, now: number): number
	return math.max(0, nest.ProtectedUntil - now)
end

local function updateSign(nest, now: number)
	if not nest.Owner then
		nest.Sign.Text = "Empty nest"
		return
	end
	local rate = api.TrophyWeight(nest) * Config.Raid.IncomePerWeightPerSecond
	local text = string.format("%s's nest\n+%.1f Crumbs/s", nest.Owner.DisplayName, rate)
	local shield = protectedFor(nest, now)
	if shield > 0 then
		text ..= string.format("\nSHIELD %ds", math.ceil(shield))
	end
	nest.Sign.Text = text
	nest.Sign.TextColor3 = if shield > 0 then Color3.fromRGB(140, 210, 255) else Color3.new(1, 1, 1)
end

local function createNest(top: Vector3, index: number, folder: Instance)
	local part = Instance.new("Part")
	part.Name = "Nest" .. index
	part.Size = NEST_SIZE
	part.Position = top + Vector3.new(0, NEST_SIZE.Y / 2, 0)
	part.Anchored = true
	part.Color = EMPTY_COLOR
	part.Material = Enum.Material.WoodPlanks
	part.TopSurface = Enum.SurfaceType.Smooth
	part.Parent = folder

	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromOffset(200, 66)
	gui.StudsOffset = Vector3.new(0, 7, 0)
	gui.MaxDistance = 200
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui

	local nest = {
		Index = index,
		Part = part,
		Sign = label,
		Top = top + Vector3.new(0, NEST_SIZE.Y, 0),
		Owner = nil :: Player?,
		ProtectedUntil = 0,
		Slots = {}, -- [slot index] = true while a trophy sits there
		LastAlert = -math.huge,
		IncomeCarry = 0, -- fractional Crumbs not yet paid
	}
	table.insert(nests, nest)
	updateSign(nest, os.clock())
end

local function assign(player: Player)
	for _, nest in nests do
		if not nest.Owner then
			nest.Owner = player
			nest.ProtectedUntil = os.clock() + Config.Raid.JoinProtectSeconds
			nest.Part.Color = OWNED_COLOR
			nest.IncomeCarry = 0
			byPlayer[player] = nest
			updateSign(nest, os.clock())
			return
		end
	end
	api.Notify(player, "All nests are taken. You can still steal and carry loot.")
end

local function release(player: Player)
	local nest = byPlayer[player]
	byPlayer[player] = nil
	lastSwat[player] = nil
	if not nest then
		return
	end
	api.RemoveTrophies(nest) -- trophies resting on a nest leave with its owner
	nest.Owner = nil
	nest.Slots = {}
	nest.Part.Color = EMPTY_COLOR
	updateSign(nest, os.clock())
end

-- Public API ---------------------------------------------------------------

function NestService.nestOf(player: Player)
	return byPlayer[player]
end

function NestService.ownerName(nest): string
	return if nest.Owner then nest.Owner.DisplayName else "Nobody"
end

-- The nest this cargo position banks into: the nest of one of its carriers, within NestRadius.
function NestService.findBankNest(position: Vector3, carriers: { Player })
	for _, player in carriers do
		local nest = byPlayer[player]
		if nest and (position - nest.Top).Magnitude <= Config.Raid.NestRadius then
			return nest
		end
	end
	return nil
end

-- Reserves the first free trophy slot on a nest. Returns the slot index and where the trophy rests.
function NestService.claimSlot(nest, size: Vector3): (number, CFrame)
	local index = 1
	while nest.Slots[index] do
		index += 1
	end
	nest.Slots[index] = true
	local tuning = Config.Raid
	local ring = math.floor((index - 1) / tuning.TrophiesPerRing)
	local angle = ((index - 1) % tuning.TrophiesPerRing) / tuning.TrophiesPerRing * 2 * math.pi
	local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * tuning.TrophyRingRadius
	local height = size.Y / 2 + ring * 2
	return index, CFrame.new(nest.Top + offset + Vector3.new(0, height, 0))
end

function NestService.freeSlot(nest, index: number)
	nest.Slots[index] = nil
end

-- Can `player` lift a resting trophy off this nest? Returns ok and the shield seconds left.
function NestService.canRaid(player: Player, nest): (boolean, number)
	if nest.Owner == player then
		return true, 0
	end
	local left = protectedFor(nest, os.clock())
	return left <= 0, left
end

-- Someone lifted a trophy off this nest: tell the owner, at most once per AlertCooldown.
function NestService.onRaidStarted(nest, thief: Player)
	local owner = nest.Owner
	local now = os.clock()
	if not owner or owner == thief or now - nest.LastAlert < Config.Raid.AlertCooldown then
		return
	end
	nest.LastAlert = now
	api.Notify(owner, "Your nest is being raided!")
	api.RaidAlert(owner, nest.Top)
end

-- A trophy from this nest was banked in someone else's nest: shield it for a while.
function NestService.onRaided(nest, thieves: { Player })
	nest.ProtectedUntil = os.clock() + Config.Raid.RaidProtectSeconds
	if nest.Owner and thieves[1] then
		api.Notify(nest.Owner, string.format("%s's flock raided your nest!", thieves[1].DisplayName))
	end
	updateSign(nest, os.clock())
end

-- The owner pressed Swat. Picks the nearest intruder within SwatRange and winds up.
function NestService.requestSwat(owner: Player)
	local nest = byPlayer[owner]
	local ownerRoot = getRoot(owner)
	local tuning = Config.Raid
	local now = os.clock()
	if not nest or not ownerRoot or now - (lastSwat[owner] or -math.huge) < tuning.SwatCooldown then
		return
	end
	local target, targetDistance = nil, math.huge
	for _, player in Players:GetPlayers() do
		local root = player ~= owner and getRoot(player)
		if root then
			local distance = (root.Position - ownerRoot.Position).Magnitude
			local intruder = (root.Position - nest.Top).Magnitude <= tuning.GuardRadius or api.CarriesTrophyOf(player, nest)
			if intruder and distance <= tuning.SwatRange and distance < targetDistance then
				target, targetDistance = player, distance
			end
		end
	end
	if not target then
		return
	end
	lastSwat[owner] = now

	-- The tell: "SWAT!" over the owner's head for the wind-up.
	local head = owner.Character and owner.Character:FindFirstChild("Head")
	if head then
		local bubble = Instance.new("BillboardGui")
		bubble.Size = UDim2.fromOffset(120, 36)
		bubble.StudsOffset = Vector3.new(0, 3, 0)
		bubble.AlwaysOnTop = true
		local text = Instance.new("TextLabel")
		text.Size = UDim2.fromScale(1, 1)
		text.BackgroundTransparency = 1
		text.TextScaled = true
		text.Font = Enum.Font.GothamBlack
		text.TextColor3 = Color3.fromRGB(255, 160, 80)
		text.TextStrokeTransparency = 0.2
		text.Text = "SWAT!"
		text.Parent = bubble
		bubble.Parent = head
		task.delay(tuning.SwatWindupSeconds, function()
			bubble:Destroy()
		end)
	end

	task.delay(tuning.SwatWindupSeconds, function()
		local fromRoot = getRoot(owner)
		local targetRoot = getRoot(target)
		if fromRoot and targetRoot and (targetRoot.Position - fromRoot.Position).Magnitude <= tuning.SwatRange then
			Sfx.play("SwatHit", fromRoot)
			api.ForceDrop(target, tuning.DizzySeconds)
			api.Knockback(target, fromRoot.Position)
			Sfx.play("Dizzy", targetRoot)
			api.Notify(target, string.format("%s swatted you off their nest!", owner.DisplayName))
		elseif fromRoot then
			Sfx.play("SwatMiss", fromRoot)
		end
	end)
end

function NestService.init(options)
	local layout = options.Layout
	for key in api do
		api[key] = options[key] or api[key]
	end

	local folder = Instance.new("Folder")
	folder.Name = "Nests"
	folder.Parent = layout.Root
	for index, top in layout.NestSlots do
		createNest(top, index, folder)
	end

	Players.PlayerAdded:Connect(assign)
	for _, player in Players:GetPlayers() do
		assign(player)
	end
	Players.PlayerRemoving:Connect(release)

	-- Income and signs.
	local tuning = Config.Raid
	local sinceTick = 0
	RunService.Heartbeat:Connect(function(dt)
		sinceTick += dt
		if sinceTick < tuning.IncomeTickSeconds then
			return
		end
		local elapsed = sinceTick
		sinceTick = 0
		local now = os.clock()
		for _, nest in nests do
			local owner = nest.Owner
			if owner then
				nest.IncomeCarry += api.TrophyWeight(nest) * tuning.IncomePerWeightPerSecond * elapsed
				local whole = math.floor(nest.IncomeCarry)
				if whole > 0 then
					nest.IncomeCarry -= whole
					local stats = owner:FindFirstChild("leaderstats")
					local crumbs = stats and stats:FindFirstChild("Crumbs")
					if crumbs then
						crumbs.Value += whole
					end
				end
			end
			updateSign(nest, now)
		end
	end)
end

return NestService
