--!nonstrict
-- Birds: every bird in the match, players and bots, so every service runs the same rules on both.
--
--   all()           Players:GetPlayers() plus the bots in play
--   onAdded(fn)     fn(bird) for every bird here now and every one that joins (PlayerAdded or a new bot)
--   onRemoving(fn)  fn(bird) when a player leaves or a bot is removed
--   isBot(bird)     true for a bot
--   holder(bird)    the Instance to parent a bird's leaderstats to: the Player, or the bot's Folder
--   wire(bird)      what to send a client for a bird: the Player, or for a bot a plain table
--                   { UserId, Name, DisplayName, Bot = true, Character } (thief.DisplayName works on both)
--   newBot / removeBot / setCharacter   BotService only
--
-- A bot is a table that answers everything services ask a Player: UserId (negative, Config.Bots.FirstUserId),
-- Name, DisplayName, Character, Parent (nil once removed), GetAttribute, SetAttribute, GetAttributes,
-- GetAttributeChangedSignal, FindFirstChild and WaitForChild (its leaderstats), CharacterAdded and
-- LoadCharacter. Its attributes and leaderstats live on a Folder in ReplicatedStorage.FlockHeist.Bots (with a
-- Character ObjectValue and the attributes UserId, DisplayName and Bot), so clients read a bot like a player.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")

local Birds = {}

local bots = {} -- the bots in play, in join order
-- [bot] = { Folder, Added, Ref, Spawn }: kept off the bot table so a client never gets it. Kept after removal
-- (weak keys), so a late call on a removed bot (a delayed peck, a timer) still works on its destroyed Folder.
local private = setmetatable({}, { __mode = "k" })
local addedHandlers, removingHandlers = {}, {}

local old = sharedFolder:FindFirstChild("Bots")
if old then
	old:Destroy()
end
local botsFolder = Instance.new("Folder")
botsFolder.Name = "Bots"
botsFolder.Parent = sharedFolder

local Bot = {}

function Bot:GetAttribute(name: string)
	return private[self].Folder:GetAttribute(name)
end

function Bot:SetAttribute(name: string, value: any)
	private[self].Folder:SetAttribute(name, value)
end

function Bot:GetAttributes()
	return private[self].Folder:GetAttributes()
end

function Bot:GetAttributeChangedSignal(name: string)
	return private[self].Folder:GetAttributeChangedSignal(name)
end

function Bot:FindFirstChild(name: string)
	return private[self].Folder:FindFirstChild(name)
end

function Bot:WaitForChild(name: string, timeout: number?)
	return private[self].Folder:WaitForChild(name, timeout)
end

function Bot:LoadCharacter()
	private[self].Spawn(self)
end

local meta = {
	__index = function(self, key)
		if key == "CharacterAdded" then
			return private[self].Added.Event
		end
		return Bot[key]
	end,
	__tostring = function(self)
		return self.Name
	end,
}

function Birds.isBot(bird): boolean
	return getmetatable(bird) == meta
end

function Birds.all(): { any }
	local list = Players:GetPlayers()
	table.move(bots, 1, #bots, #list + 1, list)
	return list
end

function Birds.bots(): { any }
	return table.clone(bots)
end

function Birds.holder(bird): Instance
	return if Birds.isBot(bird) then private[bird].Folder else bird
end

function Birds.wire(bird)
	if not Birds.isBot(bird) then
		return bird
	end
	return { UserId = bird.UserId, Name = bird.Name, DisplayName = bird.DisplayName, Bot = true, Character = bird.Character }
end

function Birds.onAdded(fn: (any) -> ())
	Players.PlayerAdded:Connect(fn)
	table.insert(addedHandlers, fn)
	for _, bird in Birds.all() do
		task.spawn(fn, bird)
	end
end

function Birds.onRemoving(fn: (any) -> ())
	Players.PlayerRemoving:Connect(fn)
	table.insert(removingHandlers, fn)
end

-- A new bot joins: every onAdded handler runs for it, like PlayerAdded. `spawn(bot)` builds its body
-- (LoadCharacter calls it).
function Birds.newBot(name: string, userId: number, spawn: (any) -> ())
	local folder = Instance.new("Folder")
	folder.Name = name
	folder:SetAttribute("UserId", userId)
	folder:SetAttribute("DisplayName", name)
	folder:SetAttribute("Bot", true)
	local ref = Instance.new("ObjectValue")
	ref.Name = "Character"
	ref.Parent = folder
	folder.Parent = botsFolder
	local bot = setmetatable({ UserId = userId, Name = name, DisplayName = name, Character = nil, Parent = botsFolder }, meta)
	private[bot] = { Folder = folder, Added = Instance.new("BindableEvent"), Ref = ref, Spawn = spawn }
	table.insert(bots, bot)
	for _, fn in addedHandlers do
		task.spawn(fn, bot)
	end
	return bot
end

-- The bot's body changed: Character, the replicated ObjectValue, then CharacterAdded (like a respawn).
function Birds.setCharacter(bot, character: Model?)
	local old = bot.Character
	bot.Character = character
	private[bot].Ref.Value = character
	if old and old ~= character then
		old:Destroy()
	end
	if character then
		private[bot].Added:Fire(character)
	end
end

-- The bot leaves: every onRemoving handler runs first (it may still be carrying), then it is gone.
function Birds.removeBot(bot)
	local index = table.find(bots, bot)
	if not index then
		return
	end
	for _, fn in removingHandlers do
		task.spawn(fn, bot) -- one failing handler must not stop the removal (or the match start that called it)
	end
	table.remove(bots, index)
	Birds.setCharacter(bot, nil)
	bot.Parent = nil
	private[bot].Folder:Destroy()
	private[bot].Added:Destroy()
end

return Birds
