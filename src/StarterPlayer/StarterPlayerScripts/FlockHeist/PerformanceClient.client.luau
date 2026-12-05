--!nonstrict
-- PerformanceClient (Config.Performance): what this client draws, never what the game does.
--
--   Trails     every Trail in the Workspace (cosmetic bird trails, rare-food trails) stops drawing beyond
--              TrailDrawDistance from the camera; in low detail none draw (LowDetail.Trails false).
--   Low detail (Config.lowDetail(): touch without keyboard, or the admin's LowDetail attribute) every
--              ParticleEmitter's Rate x ParticleScale, parts smaller than SmallShadowSize cast no shadow, and the
--              draw distances (here, PigeonClient, BirdClient) x DistanceScale. Turning it off puts every value back.
-- PigeonClient caps the flock pigeons per bird; BirdClient stops far hats wobbling.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))

local P = Config.Performance
if not P.Enabled then
	return
end

local trails: { [Trail]: boolean } = {} -- each trail's own Enabled when found: one made off is never turned on
local rates: { [ParticleEmitter]: number } = {} -- each emitter's own Rate, kept while low detail scales it
local shadows: { [BasePart]: boolean } = {} -- small parts whose shadow low detail turned off
local low = false

local function isSmall(part: BasePart): boolean
	local size = part.Size
	return math.max(size.X, size.Y, size.Z) < P.LowDetail.SmallShadowSize
end

local function apply(item: Instance)
	if item:IsA("Trail") then
		trails[item] = item.Enabled
	elseif item:IsA("ParticleEmitter") then
		if low and not rates[item] then
			rates[item] = item.Rate
			item.Rate *= P.LowDetail.ParticleScale
		end
	elseif item:IsA("BasePart") then
		if low and item.CastShadow and isSmall(item) then
			shadows[item] = true
			item.CastShadow = false
		end
	end
end

local function setLow(on: boolean)
	if on == low then
		return
	end
	low = on
	-- shortcut: leaving low detail puts back the Rate and shadow saved when it began, so a script that changes them
	-- meanwhile loses that change; none does today (every Rate is set once, when its emitter is made).
	if on then
		for _, item in Workspace:GetDescendants() do
			apply(item)
		end
	else
		for emitter, rate in rates do
			if emitter.Parent then
				emitter.Rate = rate
			end
		end
		for part in shadows do
			if part.Parent then
				part.CastShadow = true
			end
		end
		table.clear(rates)
		table.clear(shadows)
	end
end

for _, item in Workspace:GetDescendants() do
	if item:IsA("Trail") then
		trails[item] = item.Enabled
	end
end
Workspace.DescendantAdded:Connect(apply)
Workspace.DescendantRemoving:Connect(function(item)
	trails[item] = nil
	rates[item] = nil
	shadows[item] = nil
end)

local function refresh()
	setLow(Config.lowDetail())
end
sharedFolder:GetAttributeChangedSignal("LowDetail"):Connect(refresh)
UserInputService.LastInputTypeChanged:Connect(refresh) -- a keyboard plugged into a tablet
game:GetService("Players").LocalPlayer:GetAttributeChangedSignal(Config.Settings.DetailAttribute):Connect(refresh) -- the Detail setting
refresh()

-- Trails by distance, a few times a second.
while true do
	task.wait(P.CheckSeconds)
	local camera = Workspace.CurrentCamera
	local eye = camera and camera.CFrame.Position
	local reach = P.TrailDrawDistance * (if low then P.LowDetail.DistanceScale else 1)
	for trail, own in trails do
		local at = trail.Parent
		local place = if at and at:IsA("BasePart") then at.Position elseif at and at:IsA("Attachment") then at.WorldPosition else nil
		if own and place then
			local on = eye ~= nil and (place - eye).Magnitude <= reach and (not low or P.LowDetail.Trails)
			if trail.Enabled ~= on then
				trail.Enabled = on
			end
		end
	end
end
