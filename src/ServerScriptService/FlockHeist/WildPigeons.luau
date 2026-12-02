--!nonstrict
-- WildPigeons (match experiment): the second way to grow during a match, to compare with the Upgrades shop.
--
--   Mode      Config.Growth.Mode, "Shop" or "WildPigeons". Studio: "/growth shop|wild" in chat switches it from the
--             next match. The mode in play is the GrowthMode attribute on ReplicatedStorage.FlockHeist; clients hide
--             the shop by it and StatService refuses purchases in WildPigeons.
--   Perches   parts in Workspace.GrowthSpots.Perches, saved in the place so they can be moved in Studio. Each holds
--             its wild pigeons as the Wild attribute (PigeonClient draws them). Flying within RecruitRadius takes
--             one (RiskyTake from a part with Risky = true); that group then ignores that player for RecruitCooldown.
--             A perch below GroupSize refills one pigeon every RefillSeconds.
--   Scatter   (both modes) pigeons lost to a swat, the hawk or a net flutter where the bird was hit for
--             ScatterHoverSeconds: any bird flying through one recruits it (after ScatterGrabDelay, the owner
--             too). Leftovers land on the nearest perch (WildPigeons) or fly away (Shop). Each hovering pigeon is
--             an invisible part in Workspace.ScatteredPigeons (PigeonClient draws it); a big scatter tags its
--             feather-burst part FlockHeistScatter for the minimap.
--   Espresso  parts in Workspace.GrowthSpots.EspressoCups. Flying within EspressoRadius grabs one: EspressoSeconds of
--             speed (EspressoUntil attribute, applied by FlightClient). It comes back after EspressoRespawnSeconds.
-- In Shop mode perches are empty and cups hidden. All numbers: Config.Growth.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local Growth = Config.Growth
local MODES = { shop = "Shop", wild = "WildPigeons" }

local WildPigeons = {}

local pending = Growth.Mode -- the mode the next match uses
local perches: { BasePart } = {}
local cups: { BasePart } = {}
local cupReadyAt: { [BasePart]: number } = {}
local refillAt: { [BasePart]: number } = {}
local cooldowns: { [Player]: { [BasePart]: number } } = {}
local hovering: { { Part: BasePart, ReadyAt: number, EndsAt: number } } = {} -- scattered pigeons, until grabbed or gone
local hoverFolder: Folder

local api = {
	AddPigeons = function(_player: Player, _count: number): number
		return 0
	end,
	Notify = function(_player: Player, _text: string, _kind: string?, _icon: string?) end,
	OnEspresso = function(_player: Player) end, -- match report
	OnScatterGrab = function(_player: Player) end, -- match report
	IsLeader = function(_player: Player): boolean
		return false
	end,
}

-- Default spots for a place without Workspace.GrowthSpots, on Greybox's landmarks: { name, surface point, risky }.
local DEFAULT_PERCHES = {
	{ "GroveClearing", Vector3.new(-150, 1, -141) }, -- beside the Camper's picnic
	{ "GroveRock", Vector3.new(-178.4, 10.1, -101.5) },
	{ "CafeAwning1", Vector3.new(118, 10.6, -172) },
	{ "CafeAwning2", Vector3.new(172, 10.6, -118) },
	{ "Bridge", Vector3.new(-150, 9.5, 150) },
	{ "BenchRing1", Vector3.new(109.8, 5.5, 45.5) },
	{ "BenchRing2", Vector3.new(-109.8, 5.5, 45.5) },
	{ "BenchRing3", Vector3.new(45.5, 5.5, -109.8) },
	{ "BandstandRoof", Vector3.new(150, 17, 150), true }, -- over the cake: the Guard chases anyone this close
	{ "FountainRim", Vector3.new(-6, 3, -6), true }, -- mid-plaza, where everyone crosses
}
local DEFAULT_CUPS = { Vector3.new(147, 4.8, -166), Vector3.new(147, 4.8, -140) } -- the two cafe tables

-- Builds Workspace.GrowthSpots from the defaults. Run once in Edit to put the folder in the place.
function WildPigeons.buildDefaultSpots(): Folder
	local root = Instance.new("Folder")
	root.Name = "GrowthSpots"
	local perchFolder = Instance.new("Folder")
	perchFolder.Name = "Perches"
	perchFolder.Parent = root
	local cupFolder = Instance.new("Folder")
	cupFolder.Name = "EspressoCups"
	cupFolder.Parent = root
	local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, parent: Instance): Part
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size
		p.CFrame = cframe
		p.Color = color
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.SmoothPlastic
		p.Parent = parent
		return p
	end
	for _, spot in DEFAULT_PERCHES do
		local perch = part(spot[1], Vector3.new(3, 0.4, 3), CFrame.new(spot[2] + Vector3.new(0, 0.2, 0)), if spot[3] then Color3.fromRGB(230, 80, 80) else Color3.fromRGB(240, 200, 60), perchFolder)
		perch.Transparency = 0.5 -- visible in Edit; hidden in play (the pigeons show the spot)
		perch:SetAttribute("Risky", spot[3] or false)
	end
	for index, at in DEFAULT_CUPS do
		-- A cylinder lies along X: turned upright.
		part("Espresso" .. index, Vector3.new(0.9, 0.8, 0.8), CFrame.new(at + Vector3.new(0, 0.45, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 55, 35), cupFolder)
	end
	root.Parent = Workspace
	return root
end

local function isWild(): boolean
	return sharedFolder:GetAttribute("GrowthMode") == "WildPigeons"
end

local function setCup(cup: BasePart, ready: boolean)
	cup.Transparency = if ready then 0 else 1
	cup:SetAttribute("Ready", ready)
end

local function nearestPerch(at: Vector3): BasePart?
	local best, bestDistance = nil, math.huge
	for _, perch in perches do
		local distance = (perch.Position - at).Magnitude
		if distance < bestDistance then
			best, bestDistance = perch, distance
		end
	end
	return best
end

-- Every Heartbeat, both modes: birds flying through hovering pigeons recruit them; expired ones leave.
local function stepHovering()
	local now = os.clock()
	for index = #hovering, 1, -1 do
		local pigeon = hovering[index]
		local part = pigeon.Part
		if now >= pigeon.EndsAt then
			table.remove(hovering, index)
			part:SetAttribute("Expired", true) -- PigeonClient flies it to the perch or away when the part goes
			Debris:AddItem(part, 0.5)
			local perch = isWild() and nearestPerch(part.Position)
			if perch then -- it lands when PigeonClient's flight there ends
				task.delay((perch.Position - part.Position).Magnitude / Growth.ScatterFlySpeed, function()
					perch:SetAttribute("Wild", (perch:GetAttribute("Wild") or 0) + 1)
				end)
			end
		elseif now >= pigeon.ReadyAt then
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				if root and (root.Position - part.Position).Magnitude <= Growth.ScatterGrabRadius and api.AddPigeons(player, 1) > 0 then
					table.remove(hovering, index)
					part:Destroy()
					Sfx.play("Upgrade", root)
					api.Notify(player, "+1 pigeon", "Reward", "Bird")
					api.OnScatterGrab(player)
					break
				end
			end
		end
	end
end

local function step()
	if not isWild() then
		return
	end
	local now = os.clock()
	for _, perch in perches do
		local count = perch:GetAttribute("Wild") or 0
		if count >= Growth.GroupSize then
			refillAt[perch] = now + Growth.RefillSeconds -- the refill clock starts when it drops below full
		elseif now >= (refillAt[perch] or 0) then
			perch:SetAttribute("Wild", count + 1)
			refillAt[perch] = now + Growth.RefillSeconds
		end
	end
	for _, cup in cups do
		if not cup:GetAttribute("Ready") and now >= (cupReadyAt[cup] or 0) then
			setCup(cup, true)
		end
	end

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local mine = cooldowns[player] or {}
			cooldowns[player] = mine
			for _, perch in perches do
				local count = perch:GetAttribute("Wild") or 0
				if count > 0 and now >= (mine[perch] or 0) and (root.Position - perch.Position).Magnitude <= Growth.RecruitRadius then
					local added = api.AddPigeons(player, math.min(count, if perch:GetAttribute("Risky") then Growth.RiskyTake else 1))
					if added > 0 then
						perch:SetAttribute("Wild", count - added)
						mine[perch] = now + Growth.RecruitCooldown
						Sfx.play("Upgrade", root)
						api.Notify(player, if added == 1 then "+1 pigeon" else string.format("+%d pigeons!", added), "Reward", "Bird")
					end
				end
			end
			for _, cup in cups do
				if cup:GetAttribute("Ready") and (root.Position - cup.Position).Magnitude <= Growth.EspressoRadius then
					setCup(cup, false)
					cupReadyAt[cup] = now + Growth.EspressoRespawnSeconds
					player:SetAttribute("EspressoUntil", Workspace:GetServerTimeNow() + Growth.EspressoSeconds)
					Sfx.play("Upgrade", root)
					api.Notify(player, string.format("Espresso! Speed for %ds", Growth.EspressoSeconds), "Reward", "Speed")
					api.OnEspresso(player)
				end
			end
		end
	end
end

local function invisiblePart(name: string, at: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one
	part.Position = at
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Parent = hoverFolder
	return part
end

-- `count` pigeons scattered from `player`'s flock (StatService already took the Lift): they hover where the bird
-- was hit, with a feather burst and a squawk. A big scatter is toasted to everyone else and marked on the minimap.
function WildPigeons.onScattered(player: Player, count: number)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if count <= 0 or not root then
		return
	end
	local spot = root.Position
	local now = os.clock()
	for _ = 1, count do
		local angle = math.random() * 2 * math.pi
		local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * math.random() * Growth.ScatterSpread
		local part = invisiblePart("Pigeon", spot + offset + Vector3.new(0, 1 + math.random() * 2, 0))
		table.insert(hovering, { Part = part, ReadyAt = now + Growth.ScatterGrabDelay, EndsAt = now + Growth.ScatterHoverSeconds })
	end

	local burst = invisiblePart("FeatherBurst", spot)
	local feathers = Instance.new("ParticleEmitter")
	feathers.Rate = 0 -- only the burst, via Emit
	feathers.Lifetime = NumberRange.new(1, 2)
	feathers.Speed = NumberRange.new(6, 14)
	feathers.SpreadAngle = Vector2.new(180, 180)
	feathers.Drag = 3
	feathers.Acceleration = Vector3.new(0, -4, 0) -- drift down slowly, like feathers
	feathers.RotSpeed = NumberRange.new(-200, 200)
	feathers.Size = NumberSequence.new(0.5, 0.3)
	feathers.Color = ColorSequence.new(Color3.fromRGB(235, 235, 240), Color3.fromRGB(140, 145, 155))
	feathers.Parent = burst
	feathers:Emit(Growth.ScatterFeathers)
	-- shortcut: Flap + Squawk stand in for a panicked flutter sound; add a Flutter entry to Config.Sounds when one is picked.
	Sfx.play("Flap", burst)
	Sfx.play("Squawk", burst)
	Debris:AddItem(burst, Growth.ScatterHoverSeconds)

	if count >= Growth.ScatterBigCount or api.IsLeader(player) then
		CollectionService:AddTag(burst, "FlockHeistScatter") -- the minimap marks it while the pigeons hover
		for _, other in Players:GetPlayers() do
			if other ~= player then
				api.Notify(other, player.DisplayName .. "'s flock scattered!", "Reward", "Bird")
			end
		end
	end
end

-- Match start: the pending mode takes over, perches fill (or empty in Shop), cups come back, cooldowns clear.
function WildPigeons.onMatchStart()
	sharedFolder:SetAttribute("GrowthMode", pending)
	local wild = isWild()
	for _, perch in perches do
		perch:SetAttribute("Wild", if wild then Growth.GroupSize else 0)
	end
	table.clear(cupReadyAt)
	for _, cup in cups do
		setCup(cup, wild)
	end
	table.clear(cooldowns)
	for _, pigeon in hovering do -- last match's scattered pigeons just go
		pigeon.Part:Destroy()
	end
	table.clear(hovering)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("EspressoUntil", nil)
	end
end

-- Studio only: "/growth shop|wild" in chat, from the next match.
local function addDebugCommand()
	local folder = TextChatService:FindFirstChild("TextChatCommands") or Instance.new("Folder")
	folder.Name = "TextChatCommands"
	folder.Parent = TextChatService
	local command = Instance.new("TextChatCommand")
	command.Name = "FlockHeistGrowth"
	command.PrimaryAlias = "/growth"
	command.Parent = folder
	command.Triggered:Connect(function(source: TextSource, message: string)
		local mode = MODES[string.lower(string.match(message, "^%S+%s+(%a+)") or "")]
		if mode then
			pending = mode
		end
		local result = if mode then mode .. " from the next match" else "Use /growth shop|wild (now " .. tostring(sharedFolder:GetAttribute("GrowthMode")) .. ")"
		print("[FlockHeist] /growth: " .. result)
		local player = Players:GetPlayerByUserId(source.UserId)
		if player then
			api.Notify(player, result)
		end
	end)
end

function WildPigeons.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	assert(table.find({ "Shop", "WildPigeons" }, Growth.Mode), "Config.Growth.Mode must be Shop or WildPigeons")

	hoverFolder = Instance.new("Folder")
	hoverFolder.Name = "ScatteredPigeons"
	hoverFolder.Parent = Workspace

	local spots = Workspace:FindFirstChild("GrowthSpots")
	if not spots then
		warn("[FlockHeist] Workspace.GrowthSpots is missing: using the default perches and cups")
		spots = WildPigeons.buildDefaultSpots()
	end
	for _, part in spots:WaitForChild("Perches"):GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 1
			table.insert(perches, part)
		end
	end
	for _, part in spots:WaitForChild("EspressoCups"):GetChildren() do
		if part:IsA("BasePart") then
			table.insert(cups, part)
		end
	end
	WildPigeons.onMatchStart() -- sets the world to the mode before the first match starts it again

	Players.PlayerRemoving:Connect(function(player)
		cooldowns[player] = nil
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		stepHovering() -- every frame: a diving bird covers about 1.6 studs a frame
		elapsed += dt
		if elapsed >= Growth.TickSeconds then
			elapsed = 0
			step()
		end
	end)
	if RunService:IsStudio() then
		addDebugCommand()
	end
end

return WildPigeons
