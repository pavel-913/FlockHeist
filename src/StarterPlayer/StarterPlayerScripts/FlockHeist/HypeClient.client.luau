--!nonstrict
-- HypeClient (match experiment): the look and sound of the match arc on this screen.
--
--   Rain   while ReplicatedStorage.FlockHeist's Weather attribute is "Rain", streaks fall around
--          the camera (a local part with a ParticleEmitter; nothing replicates).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")

-- Rain ---------------------------------------------------------------------

local rainCloud = Instance.new("Part")
rainCloud.Name = "RainCloud"
rainCloud.Size = Vector3.new(120, 1, 120)
rainCloud.Transparency = 1
rainCloud.Anchored = true
rainCloud.CanCollide = false
rainCloud.CanQuery = false
rainCloud.CanTouch = false

local rain = Instance.new("ParticleEmitter")
rain.Color = ColorSequence.new(Color3.fromRGB(190, 210, 240))
rain.LightEmission = 0.2
rain.Transparency = NumberSequence.new(0.35)
rain.Size = NumberSequence.new(0.12)
rain.Squash = NumberSequence.new(3) -- long thin streaks
rain.Orientation = Enum.ParticleOrientation.VelocityParallel
rain.EmissionDirection = Enum.NormalId.Bottom
rain.Speed = NumberRange.new(90, 110)
rain.Lifetime = NumberRange.new(0.8, 1)
rain.Rate = 600
rain.Enabled = false
rain.Parent = rainCloud
rainCloud.Parent = Workspace

local function updateWeather()
	rain.Enabled = sharedFolder:GetAttribute("Weather") == "Rain"
end
sharedFolder:GetAttributeChangedSignal("Weather"):Connect(updateWeather)
updateWeather()

RunService.RenderStepped:Connect(function()
	local camera = Workspace.CurrentCamera
	if rain.Enabled and camera then
		rainCloud.CFrame = CFrame.new(camera.CFrame.Position + Vector3.new(0, 40, 0))
	end
end)
