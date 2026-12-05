--!nonstrict
-- BURP (soda, instant): every other bird inside Radius takes a peck-like hit, harder (carried loot drops, knocked
-- back), and humans inside it freeze for StartleSeconds. Food on nests and plates is untouched. A ring everyone sees.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Sfx = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Sfx"))
local Birds = require(script.Parent.Parent:WaitForChild("Birds"))
local FeedService = require(script.Parent.Parent:WaitForChild("FeedService"))

local Burp = {}

function Burp.start(power)
	local api, def, from = power.Api, power.Def, power.Root.Position
	local first = nil -- the feed names one bird hit
	for _, other in Birds.all() do
		local root = other ~= power.Bird and api.RootOf(other)
		if root and (root.Position - from).Magnitude <= power.Radius and not api.Protected(other) and not api.Absorb(other) then
			api.Knock(other, from, def.KnockbackScale)
			first = first or other
		end
	end
	if first then
		FeedService.post("Burp", { A = power.Bird.DisplayName, B = first.DisplayName })
	end
	api.Startle(from, power.Radius, def.StartleSeconds)
	Sfx.play("Burp", power.Root)

	local ring = Instance.new("Part")
	ring.Name = "BurpRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Size = Vector3.new(0.4, 2, 2)
	ring.CFrame = CFrame.new(from) * CFrame.Angles(0, 0, math.pi / 2) -- lying flat
	ring.Color = def.Color
	ring.Material = Enum.Material.Neon
	ring.Transparency = 0.3
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Parent = workspace
	TweenService:Create(ring, TweenInfo.new(def.RingSeconds), { Size = Vector3.new(0.4, power.Radius * 2, power.Radius * 2), Transparency = 1 }):Play()
	Debris:AddItem(ring, def.RingSeconds)
end

function Burp.stop(_power) end

return Burp
