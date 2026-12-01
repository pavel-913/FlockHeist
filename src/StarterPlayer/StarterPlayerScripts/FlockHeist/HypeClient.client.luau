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

-- Banner: a yellow plate with an icon, in the free band between the top-left buttons and the action
-- buttons (380 wide fits the Galaxy A06). Not a button, so no lip. Long lines wrap to two.
local banner, bannerPop = plate("Banner", UDim2.fromOffset(380, 60), 0.55, UDim.new(0, UIStyle.Size.ButtonCorner))
local bannerIcon = UIStyle.icon({ Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5), Parent = banner })
local bannerText = UIStyle.label({ Name = "Text", TextSize = UIStyle.TextSize.Heading, Size = UDim2.new(1, -64, 1, -8), Position = UDim2.fromOffset(58, 4), Parent = banner })
bannerText.TextScaled = true
bannerText.TextWrapped = true
local fit = Instance.new("UITextSizeConstraint")
fit.MinTextSize = UIStyle.TextSize.Body
fit.MaxTextSize = UIStyle.TextSize.Heading
fit.Parent = bannerText

-- Countdown: a small round badge with the seconds, top centre. Toasts wait while it shows (HudClient), so
-- it takes their slot; any lower and it covers the bird on a 280-point-tall phone. Red for the last three.
local countdown, countdownPop = plate("Countdown", UDim2.fromOffset(56, 56), 0, UDim.new(1, 0))
countdown.AnchorPoint = Vector2.new(0.5, 0)
countdown.Position = UDim2.new(0.5, 0, 0, UIStyle.Size.Margin)
local countdownText = UIStyle.label({ Name = "Text", TextSize = 32, Size = UDim2.fromScale(1, 1), Parent = countdown })

local bannerToken = 0
remotes:WaitForChild("Banner").OnClientEvent:Connect(function(text: string, iconName: string?)
	local tuning = Config.Timeline
	bannerToken += 1
	local token = bannerToken
	local image = iconName and (UIStyle.Icons[iconName] or UIStyle.FoodIcons[iconName])
	bannerIcon.Image = image or ""
	bannerIcon.Visible = image ~= nil
	bannerText.Size = if image then UDim2.new(1, -64, 1, -8) else UDim2.new(1, -16, 1, -8)
	bannerText.Position = UDim2.fromOffset(if image then 58 else 8, 4)
	bannerText.Text = text
	banner.GroupTransparency = 0
	banner.Visible = true
	bannerPop.Scale = 0.6
	TweenService:Create(bannerPop, POP, { Scale = 1 }):Play()
	Sfx.play("Banner", SoundService)
	task.delay(tuning.BannerSeconds, function()
		if token ~= bannerToken then
			return -- a newer banner took over
		end
		TweenService:Create(banner, TweenInfo.new(tuning.BannerFadeSeconds), { GroupTransparency = 1 }):Play()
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
