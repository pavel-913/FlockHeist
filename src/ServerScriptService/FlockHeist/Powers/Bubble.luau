--!nonstrict
-- BUBBLE (bubblegum, Duration): a pink bubble everyone sees. It absorbs one hit of any kind (PowerService.absorb) and
-- pops. FlightClient flies a little slower (SpeedScale) and sinks slower (FallScale) while the Power attribute says
-- Bubble. Grabbing and carrying are allowed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sfx = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Sfx"))

local Bubble = { Absorbs = true }

function Bubble.start(power)
	local def, root = power.Def, power.Root
	local ball = Instance.new("Part")
	ball.Name = "PowerBubble"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.one * def.Size
	ball.Color = def.Color
	ball.Material = Enum.Material.SmoothPlastic
	ball.Transparency = def.Transparency
	ball.CanCollide = false
	ball.CanQuery = false -- flight rays, grabs and pecks go through it
	ball.CanTouch = false
	ball.Massless = true -- the bird flies exactly as before
	ball.CFrame = root.CFrame
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = ball
	weld.Parent = ball
	ball.Parent = root.Parent
	power.Ball = ball
end

function Bubble.stop(power)
	if power.Ball then
		power.Ball:Destroy()
	end
	if power.Popped then
		Sfx.play("Pop", power.Root)
	end
end

return Bubble
