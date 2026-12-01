--!nonstrict
-- WorldEvents (match experiment): the 4:00 world event, one picked at random (Config.Timeline).
--
--   Bread Lady   an NPC walks across the park along Greybox's BreadLadyPath and scatters Pieces bread
--                pieces (Weight 1, Value 3) over Seconds; GoldenChance of them are Golden.
--   Rainstorm    Seconds of rain: every human runs to the nearest shelter (HumanService) and stays,
--                so the food they guard is unguarded. Clients draw the rain from the Weather attribute.
--
-- MatchTimeline starts one; stop() ends whatever is running (match end). Bread already on the ground
-- is one-off loot that CargoService clears at the match end.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local WorldEvents = {}

local KINDS = { "BreadLady", "Rainstorm" }

local runId = 0
local path: { Vector3 } = {}
local folder: Instance? = nil
local lady: BasePart? = nil
local gloom: ColorCorrectionEffect? = nil

local api = {
	SpawnOneOff = function(_lootId: string, _surface: Vector3, _rarity: string?) end,
	SetRaining = function(_on: boolean) end,
	Announce = function(_text: string, _big: (boolean | string)?) end, -- feed line; big ones also get a banner (a string: its icon)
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
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(200, 50)
	gui.StudsOffset = Vector3.new(0, 5, 0)
	gui.MaxDistance = 250
	gui.Parent = body
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = "Bread Lady\nHere, birdies!"
	label.Parent = gui
	body.Parent = folder
	return body
end

local function breadLady(id: number)
	local tuning = Config.Timeline.BreadLady
	local from, to = path[1], path[2]
	lady = makeLady(from)
	api.Announce("The Bread Lady is here! Free bread!", "Bread piece")
	local started = os.clock()
	local dropped = 0
	local connection
	connection = RunService.Heartbeat:Connect(function()
		if id ~= runId or not lady then
			connection:Disconnect()
			return
		end
		local t = math.min(1, (os.clock() - started) / tuning.Seconds)
		local at = from:Lerp(to, t)
		lady.CFrame = CFrame.lookAt(at, at + (to - from).Unit) + Vector3.new(0, lady.Size.Y / 2, 0)
		-- One piece every Seconds / Pieces, scattered around her feet.
		while dropped < math.floor(t * tuning.Pieces + 0.0001) do
			dropped += 1
			local angle = math.random() * 2 * math.pi
			local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * math.random() * tuning.Scatter
			local rarity = if math.random() < tuning.GoldenChance then "Golden" else nil
			api.SpawnOneOff("Bread", at + offset, rarity)
		end
		if t >= 1 then
			connection:Disconnect()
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
	api.Announce("RAINSTORM! The humans run for cover. Their food is unguarded!", true)
	task.delay(Config.Timeline.Rainstorm.Seconds, function()
		if id == runId then
			setRain(false)
			api.Announce("The rain stops.")
		end
	end)
end

-- Starts a world event: Config.Timeline.ForceWorldEvent if set, otherwise one at random.
function WorldEvents.start()
	runId += 1
	local kind = Config.Timeline.ForceWorldEvent or KINDS[math.random(#KINDS)]
	if kind == "BreadLady" then
		breadLady(runId)
	else
		rainstorm(runId)
	end
	return kind
end

-- The match ended: whatever is running stops now.
function WorldEvents.stop()
	runId += 1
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
	folder = options.Layout.HumanFolder
end

return WorldEvents
