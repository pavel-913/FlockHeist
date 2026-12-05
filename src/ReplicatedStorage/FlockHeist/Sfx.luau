--!nonstrict
-- Sfx: plays a sound named in Config.Sounds at a part. Works on server and client.
-- Played on the server, everyone nearby hears it; played on the client, only that player does.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local Sfx = {}

function Sfx.play(name: string, parent: Instance?)
	local def = Config.Sounds[name]
	if not def or def.Id == "" or not parent then -- an empty Id is a sound not picked yet
		return
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = def.Id
	sound.Volume = def.Volume
	sound.PlaybackSpeed = def.Speed or 1
	sound.Parent = parent
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

return Sfx
