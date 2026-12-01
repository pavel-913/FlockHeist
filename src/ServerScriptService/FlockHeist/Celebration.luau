--!nonstrict
-- Celebration: the burst, sound and floating "+value" when loot is banked at the nest.
-- Big loot also gets a bigger burst and a message to the whole server.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local Celebration = {}

local anchor: BasePart? = nil
local emitter: ParticleEmitter? = nil
local notifyAll = function(_text: string) end

function Celebration.init(options)
	local layout = options.Layout
	notifyAll = options.NotifyAll or notifyAll

	-- An invisible anchored part at the nest that holds the emitter and the floating numbers.
	local part = Instance.new("Part")
	part.Name = "NestCelebration"
	part.Size = Vector3.new(1, 1, 1)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Position = layout.NestPosition
	part.Parent = layout.Root

	local particles = Instance.new("ParticleEmitter")
	particles.Rate = 0 -- only bursts, via Emit
	particles.Lifetime = NumberRange.new(0.6, 1.2)
	particles.Speed = NumberRange.new(14, 26)
	particles.SpreadAngle = Vector2.new(180, 180)
	particles.Acceleration = Vector3.new(0, -30, 0)
	particles.Size = NumberSequence.new(0.6, 0)
	particles.Color = ColorSequence.new(Color3.fromRGB(255, 215, 80), Color3.fromRGB(255, 255, 255))
	particles.LightEmission = 0.6
	particles.Parent = part

	anchor = part
	emitter = particles
end

-- `def` is the loot definition, `carriers` everyone who carried it in, `value` what each was paid,
-- `position` the nest it was banked in.
function Celebration.celebrate(def, carriers: { Player }, value: number, position: Vector3?)
	local part, particles = anchor, emitter
	if not part or not particles then
		return
	end
	if position then
		part.Position = position
	end
	local tuning = Config.Bank
	local big = def.Weight >= tuning.BigWeight

	particles:Emit(if big then tuning.BigBurst else tuning.Burst)
	Sfx.play("Bank", part)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(140, 50)
	gui.StudsOffset = Vector3.new(0, 2, 0)
	gui.AlwaysOnTop = false -- nothing shows through walls but the threat icon and the own-nest pointer
	gui.MaxDistance = Config.Labels.EffectDistance
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.fromRGB(255, 225, 90)
	label.TextStrokeTransparency = 0.2
	label.Text = "+" .. value
	label.Parent = gui
	gui.Parent = part

	local info = TweenInfo.new(tuning.FloatSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffset = Vector3.new(0, 2 + tuning.FloatRise, 0) }):Play()
	local fade = TweenService:Create(label, info, { TextTransparency = 1, TextStrokeTransparency = 1 })
	fade.Completed:Once(function()
		gui:Destroy()
	end)
	fade:Play()

	if big and carriers[1] then
		notifyAll(string.format("%s's flock stole a %s!", carriers[1].DisplayName, string.lower(def.Name)))
	end
end

return Celebration
