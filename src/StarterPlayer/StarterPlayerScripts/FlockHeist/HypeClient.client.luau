--!nonstrict
-- HypeClient (match experiment): the look and sound of the match arc on this screen.
--
--   Rain       while ReplicatedStorage.FlockHeist's Weather attribute is "Rain", streaks fall around
--              the camera (a local part with a ParticleEmitter; nothing replicates).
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

-- Countdown ---------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistHype"
gui.ResetOnSpawn = false
gui.DisplayOrder = 5 -- above the HUD
gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
local guiScale = UIStyle.attachScale(gui)

local C = UIStyle.Colors
local POP = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

-- A CanvasGroup so the whole thing fades together; a UIScale for the pop-in.
local function plate(name: string, size: UDim2, y: number, radius: UDim): (CanvasGroup, UIScale)
	local group = Instance.new("CanvasGroup")
	group.Name = name
	group.Size = size
	group.Position = UDim2.fromScale(0.5, y)
	group.AnchorPoint = Vector2.new(0.5, 0.5)
	group.BackgroundColor3 = C.Yellow
	group.Visible = false
	group.Interactable = false
	group.Parent = gui
	local round = Instance.new("UICorner")
	round.CornerRadius = radius
	round.Parent = group
	local outline = Instance.new("UIStroke")
	outline.Color = C.Charcoal
	outline.Thickness = UIStyle.Size.Outline
	outline.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	outline.Parent = group
	local pop = Instance.new("UIScale")
	pop.Parent = group
	return group, pop
end

-- Countdown: a small round badge with the seconds, top centre, Config.Hud.Gap under the compass (MatchClient).
-- Toasts wait while it shows (HudClient), so it takes their slot; any lower and it covers the bird on a
-- 280-point-tall phone. Red for the last three.
local countdown, countdownPop = plate("Countdown", UDim2.fromOffset(56, 56), 0, UDim.new(1, 0))
countdown.AnchorPoint = Vector2.new(0.5, 0)
local countdownText = UIStyle.label({ Name = "Text", TextSize = 32, Size = UDim2.fromScale(1, 1), Parent = countdown })

-- Under the compass when it exists; the top margin otherwise. Screen pixels into this gui's layout points.
local function placeCountdown()
	local topbar = Players.LocalPlayer.PlayerGui:FindFirstChild("FlockHeistTopbar")
	local strip = topbar and topbar:FindFirstChild("Strip")
	local compass = strip and strip:FindFirstChild("Compass")
	local compassGui = compass and compass:FindFirstAncestorOfClass("ScreenGui")
	if compass and compass:IsA("GuiObject") and compass.AbsoluteSize.Y > 0 and compassGui and compassGui.Enabled then
		local bottom = (compass.AbsolutePosition.Y + compass.AbsoluteSize.Y - gui.AbsolutePosition.Y) / guiScale.Scale
		countdown.Position = UDim2.new(0.5, 0, 0, bottom + Config.Hud.Gap)
	else
		countdown.Position = UDim2.new(0.5, 0, 0, UIStyle.Size.Margin)
	end
end

remotes:WaitForChild("Countdown").OnClientEvent:Connect(function(endsAt: number)
	local shown = nil
	while true do
		local left = math.ceil(endsAt - Workspace:GetServerTimeNow())
		if left <= 0 or sharedFolder:GetAttribute("MatchState") ~= "Running" then
			break
		end
		if left ~= shown then
			shown = left
			placeCountdown() -- each tick: the compass moves if the screen turns or resizes
			countdownText.Text = tostring(left)
			local last = left <= 3
			countdown.BackgroundColor3 = if last then C.Red else C.Yellow
			countdownText.TextColor3 = if last then C.White else C.Charcoal
			countdown.Visible = true
			countdownPop.Scale = 1.3 -- a pulse on every tick
			TweenService:Create(countdownPop, POP, { Scale = 1 }):Play()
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
