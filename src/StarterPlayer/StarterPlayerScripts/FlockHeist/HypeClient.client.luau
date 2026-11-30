--!nonstrict
-- HypeClient (match experiment): the look and sound of the match arc on this screen.
--
--   Rain       while ReplicatedStorage.FlockHeist's Weather attribute is "Rain", streaks fall around
--              the camera (a local part with a ParticleEmitter; nothing replicates).
--   Banner     the Banner remote: a big centre-screen line with a fanfare, for BannerSeconds, then a fade.
--   Countdown  the Countdown remote (an end time): a big number each second with a tick.
--   Crown      a ding whenever the crown (MatchLeader attribute) passes to someone.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local remotes = sharedFolder:WaitForChild("Remotes")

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

-- Banners and countdown ----------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistHype"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5 -- above the HUD
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
UIStyle.attachScale(gui)

local function bigLabel(name: string, size: UDim2, y: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = UDim2.fromScale(0.5, y)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Font = UIStyle.Font
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = UIStyle.Colors.Charcoal
	label.Visible = false
	label.Parent = gui
	return label
end

-- In the free band between the top-left buttons and the action buttons; 380 wide fits the Galaxy A06.
local banner = bigLabel("Banner", UDim2.fromOffset(380, 60), 0.55, UIStyle.Colors.Yellow)
local countdown = bigLabel("Countdown", UDim2.fromOffset(200, 160), 0.45, Color3.new(1, 1, 1))

local bannerToken = 0
remotes:WaitForChild("Banner").OnClientEvent:Connect(function(text: string)
	local tuning = Config.Timeline
	bannerToken += 1
	local token = bannerToken
	banner.Text = text
	banner.TextTransparency = 0
	banner.TextStrokeTransparency = 0
	banner.Visible = true
	Sfx.play("Banner", SoundService)
	task.delay(tuning.BannerSeconds, function()
		if token ~= bannerToken then
			return -- a newer banner took over
		end
		local fade = TweenInfo.new(tuning.BannerFadeSeconds)
		TweenService:Create(banner, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		task.wait(tuning.BannerFadeSeconds)
		if token == bannerToken then
			banner.Visible = false
		end
	end)
end)

remotes:WaitForChild("Countdown").OnClientEvent:Connect(function(endsAt: number)
	local shown = nil
	while true do
		local left = math.ceil(endsAt - Workspace:GetServerTimeNow())
		if left <= 0 or sharedFolder:GetAttribute("MatchState") ~= "Running" then
			break
		end
		if left ~= shown then
			shown = left
			countdown.Text = tostring(left)
			countdown.Visible = true
			countdown.TextColor3 = if left <= 3 then Color3.fromRGB(255, 90, 80) else Color3.new(1, 1, 1)
			Sfx.play("Tick", SoundService)
		end
		task.wait(0.05)
	end
	countdown.Visible = false
end)

-- Crown --------------------------------------------------------------------

sharedFolder:GetAttributeChangedSignal("MatchLeader"):Connect(function()
	if sharedFolder:GetAttribute("MatchLeader") then
		Sfx.play("Crown", SoundService)
	end
end)
