--!nonstrict
-- Sfx: plays a sound named in Config.Sounds at a part. Works on server and client.
-- Played on the server, everyone nearby hears it; played on the client, only that player does.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local Sfx = {}

function Sfx.play(name: string, parent: Instance?)
	local def = Config.Sounds[name]
	if not def or not parent then
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = def.Id
	sound.Volume = def.Volume
	sound.Parent = parent
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

return Sfx
