--!nonstrict
-- BirdService: every player is a grey-box pigeon (PigeonModel), not their Roblox avatar.
--
-- init() puts the pigeon in StarterPlayer as StarterCharacter and turns off avatar loading, so Roblox spawns
-- the pigeon itself: its HumanoidRootPart (Config.Bird.BodySize) is the only collision box and hitbox, and
-- Humanoid.HipHeight its legs. AdminService's BirdScale (Model:ScaleTo) scales box and HipHeight together.
-- The default Animate script is removed from each bird: BirdClient animates the joints by code.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))
local PigeonModel = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("PigeonModel"))

local BirdService = {}

local function onCharacter(character: Model)
	local function strip(child: Instance)
		if child.Name == "Animate" then
			child:Destroy()
		end
	end
	character.ChildAdded:Connect(strip)
	for _, child in character:GetChildren() do
		strip(child)
	end
end

function BirdService.init()
	StarterPlayer.LoadCharacterAppearance = false -- no hats, clothes or face on the pigeon
	if Config.Flight.StaminaMode == "Boost" then
		StarterPlayer.EnableMouseLockOption = false -- Shift is Boost, not Roblox's shift-lock (Look flying locks the camera itself)
	end
	local old = StarterPlayer:FindFirstChild("StarterCharacter")
	if old then
		old:Destroy()
	end
	local rig = PigeonModel.build(true)
	rig.Name = "StarterCharacter"
	rig.Parent = StarterPlayer

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(onCharacter)
		if player.Character then
			if player.Character:FindFirstChild("PigeonBody") then
				onCharacter(player.Character)
			else
				task.spawn(player.LoadCharacter, player) -- spawned before the pigeon existed (Studio's first player)
			end
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
end

return BirdService
