--!nonstrict
-- WorldEvents (match experiment): the 4:00 world event, one from Config.Timeline.WorldEventPool at random.
--
--   Hawk         a hawk hunts birds for a minute (Hawk module).
--   Bread Lady   an NPC walks to the park bench (Greybox BreadBench), scatters Pieces bread pieces
--                (Weight 1, Value 3) around it over Seconds, then walks off. GoldenChance of them are Golden.
--                Lots of free food in one spot pulls the birds together.
--   Rainstorm    Seconds of rain: every human runs to the nearest shelter (HumanService) and stays,
--                so the food they guard is unguarded. Clients draw the rain from the Weather attribute.
--
-- MatchTimeline starts one; stop() ends whatever is running (match end). Bread already on the ground
-- is one-off loot that CargoService clears at the match end.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Hawk = require(script.Parent:WaitForChild("Hawk"))

local WorldEvents = {}

local runId = 0
local path: { Vector3 } = {}
local bench = Vector3.zero -- where the Bread Lady stands to scatter bread
local folder: Instance? = nil
local lady: BasePart? = nil
local gloom: ColorCorrectionEffect? = nil

local api = {
	SpawnOneOff = function(_lootId: string, _surface: Vector3, _rarity: string?) end,
	SetRaining = function(_on: boolean) end,
	Announce = function(_text: string, _kind: string?, _icon: string?) end, -- feed line; with a kind, also a toast for everyone
}

local function makeLady(at: Vector3): BasePart
	local body = Instance.new("Part")
	body.Name = "BreadLady"
	body.Size = Vector3.new(3, 6.5, 2)
	body.Color = Color3.fromRGB(190, 120, 170)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CFrame = CFrame.new(at + Vector3.new(0, body.Size.Y / 2, 0))
	body.Parent = folder
	return body
end

-- Walks the lady from `from` to `to` at WalkSpeed. False if the event was cancelled on the way.
local function walk(id: number, from: Vector3, to: Vector3): boolean
	local seconds = (to - from).Magnitude / Config.Timeline.BreadLady.WalkSpeed
	local started = os.clock()
	while id == runId and lady do
		local t = math.min(1, (os.clock() - started) / seconds)
		local at = from:Lerp(to, t)
		lady.CFrame = CFrame.lookAt(at, at + (to - from).Unit) + Vector3.new(0, lady.Size.Y / 2, 0)
		if t >= 1 then
			return true
		end
		RunService.Heartbeat:Wait()
	end
	return false
end

local function breadLady(id: number)
	local tuning = Config.Timeline.BreadLady
	lady = makeLady(path[1])
	lady:SetAttribute("MapIcon", "Bread piece") -- the minimap shows her while she is out (MatchClient)
	CollectionService:AddTag(lady, "FlockHeistMapEvent")
	api.Announce("The Bread Lady is coming to the bench! Free bread!", "Reward", "Bread piece")
	task.spawn(function()
		if not walk(id, path[1], bench) then
			return
		end
		-- One piece every Seconds / Pieces, scattered around her at the bench.
		local every = tuning.Seconds / tuning.Pieces
		for _ = 1, tuning.Pieces do
			if id ~= runId then
				return
			end
			local angle = math.random() * 2 * math.pi
			local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (2 + math.random() * tuning.Scatter)
			local rarity = if math.random() < tuning.GoldenChance then "Golden" else nil
			api.SpawnOneOff("Bread", bench + offset, rarity)
			task.wait(every)
		end
		api.Announce("The Bread Lady heads home.")
		if walk(id, bench, path[2]) and lady then
			lady:Destroy()
			lady = nil
		end
	end)
end

local function setRain(on: boolean)
	sharedFolder:SetAttribute("Weather", if on then "Rain" else nil)
	api.SetRaining(on)
	if on and not gloom then
		gloom = Instance.new("ColorCorrectionEffect")
		gloom.Name = "RainGloom"
		gloom.Brightness = -0.08
		gloom.Saturation = -0.35
		gloom.TintColor = Color3.fromRGB(200, 215, 235)
		gloom.Parent = Lighting
	elseif not on and gloom then
		gloom:Destroy()
		gloom = nil
	end
end

local function rainstorm(id: number)
	setRain(true)
	api.Announce("RAINSTORM! The humans run for cover. Their food is unguarded!", "Reward")
	task.delay(Config.Timeline.Rainstorm.Seconds, function()
		if id == runId then
			setRain(false)
			api.Announce("The rain stops.")
		end
	end)
end

-- Starts a world event: `kind` (the debug command), else Config.Timeline.ForceWorldEvent, else one
-- from WorldEventPool at random.
function WorldEvents.start(kind: string?)
	runId += 1
	local pool = Config.Timeline.WorldEventPool
	kind = kind or Config.Timeline.ForceWorldEvent or pool[math.random(#pool)]
	if kind == "Hawk" then
		Hawk.start()
	elseif kind == "BreadLady" then
		breadLady(runId)
	elseif kind == "Rainstorm" then
		rainstorm(runId)
	else
		warn("[FlockHeist] Unknown world event: " .. tostring(kind))
	end
	return kind
end

-- The match ended: whatever is running stops now.
function WorldEvents.stop()
	runId += 1
	Hawk.stop()
	if lady then
		lady:Destroy()
		lady = nil
	end
	if sharedFolder:GetAttribute("Weather") then
		setRain(false)
	end
end

function WorldEvents.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	path = options.Layout.BreadLadyPath
	bench = options.Layout.BreadBench
	Hawk.init(options)
	folder = options.Layout.HumanFolder
end

return WorldEvents
