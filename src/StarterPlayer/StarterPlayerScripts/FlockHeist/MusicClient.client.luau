--!nonstrict
-- MusicClient: background music (Config.Music). The Menu track plays while the between-matches menu is open
-- (the InMenu player attribute), the Match track in the park; switching crossfades. Only this player hears it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local M = Config.Music
local player = Players.LocalPlayer
local fade = TweenInfo.new(M.FadeSeconds)

local tracks = {}
for _, name in { "Menu", "Match" } do
	local sound = Instance.new("Sound")
	sound.Name = "Music" .. name
	sound.SoundId = M[name].Id
	sound.Looped = true
	sound.Volume = 0
	sound.Parent = SoundService -- not in a part: heard the same everywhere
	tracks[name] = sound
end

local function update()
	local now = if player:GetAttribute("InMenu") then "Menu" else "Match"
	for name, sound in tracks do
		local on = name == now
		if on and not sound.IsPlaying then
			sound:Play()
		end
		TweenService:Create(sound, fade, { Volume = if on then M[name].Volume else 0 }):Play()
	end
end

player:GetAttributeChangedSignal("InMenu"):Connect(update)
update()
