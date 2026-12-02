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
--   Scatter   a pigeon lost to a swat, the hawk or a net lands on the perch nearest the bird: anyone can recruit it.
--   Espresso  parts in Workspace.GrowthSpots.EspressoCups. Flying within EspressoRadius grabs one: EspressoSeconds of
--             speed (EspressoUntil attribute, applied by FlightClient). It comes back after EspressoRespawnSeconds.
-- In Shop mode perches are empty and cups hidden. All numbers: Config.Growth.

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

local api = {
	AddPigeons = function(_player: Player, _count: number): number
		return 0
	end,
	Notify = function(_player: Player, _text: string, _kind: string?, _icon: string?) end,
	OnEspresso = function(_player: Player) end, -- match report
}

-- Default spots for a place without Workspace.GrowthSpots, on Greybox's landmarks: { name, surface point, risky }.
local DEFAULT_PERCHES = {
	{ "PicnicLawn", Vector3.new(-12, 1, -40) },
	{ "TreeBranch", Vector3.new(0, 19, -141) },
	{ "ChurchRoof", Vector3.new(-160, 26, -90) },
	{ "HouseRoof", Vector3.new(-140, 21, 30) },
	{ "FountainRim", Vector3.new(-46, 3, 84) },
	{ "BenchBack", Vector3.new(70, 6, -58.8) },
	{ "HedgeArch", Vector3.new(-70, 14, -40) },
	{ "Bandstand", Vector3.new(10, 3, 150), true }, -- by the Guard and the cake
	{ "ClockTower", Vector3.new(110, 56, -20), true }, -- high and exposed
	{ "HotDogCart", Vector3.new(86, 1, 40) }, -- by the Vendor, who only chases thieves
}
local DEFAULT_CUPS = { Vector3.new(-89, 4.8, 33), Vector3.new(-89, 4.8, 59) } -- the two cafe tables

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

-- A pigeon scattered from `player`'s flock (StatService already took the Lift): in WildPigeons it lands on the
-- perch nearest the bird and is wild again.
function WildPigeons.onScattered(player: Player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local perch = isWild() and root and nearestPerch(root.Position)
	if perch then -- it lands when PigeonClient's flight there ends
		task.delay((perch.Position - root.Position).Magnitude / Growth.ScatterFlySpeed, function()
			perch:SetAttribute("Wild", (perch:GetAttribute("Wild") or 0) + 1)
		end)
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
