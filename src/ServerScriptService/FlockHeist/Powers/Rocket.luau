--!nonstrict
-- ROCKET (chilli, Duration): FlightClient flies faster (SpeedScale), turns slower (TurnScale), cannot Boost and widens
-- the view while the Power attribute says Rocket. Here: the flame trail everyone sees. Any grab ends it early.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Sfx = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Sfx"))

local Rocket = { EndsOnGrab = true }

function Rocket.start(power)
	local fire = Instance.new("Fire")
	fire.Name = "RocketFlame"
	fire.Size = power.Def.FlameSize
	fire.Heat = 0 -- flames stay where they were made, so they stream behind the bird
	fire.Color = power.Def.Color
	fire.SecondaryColor = power.Def.FlameTip
	fire.Parent = power.Root
	power.Flame = fire
	Sfx.play("Fizz", power.Root)
end

function Rocket.stop(power)
	if power.Flame then
		power.Flame:Destroy()
	end
end

return Rocket
