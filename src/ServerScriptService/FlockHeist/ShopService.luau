--!nonstrict
-- ShopService (match experiment): Robux products (Config.Products). Nothing sold here changes a match.
--
--   Passes    FancyFlock and SquawkPack unlock cosmetics (Config.Cosmetics, Trails, Squawks with Product = key).
--             Ownership is checked at join and when a pass prompt finishes. A failed check counts as "not owned"
--             and is retried (Config.Products.RetrySeconds); it never blocks joining. An Id of 0 is never checked.
--   Pretend   admin testing: pretend ownership of a pass, by UserId for this server's life (a rejoin keeps it), never saved.
--   Feast     FeastForAll is a developer product. ProcessReceipt adds one token (os.time()) to the buyer's saved
--             profile, records the PurchaseId so a repeat call cannot grant twice, and answers PurchaseGranted only
--             once the save holds it (NotProcessedYet on an unsaved copy, an unknown product or a failed save).
--             At match start the earliest token of any player present is used: that match is a feast (+Bonus XP and
--             Feathers at the whistle, in ProgressService.reward). One feast per match.
--   Prompts   the client asks through the Menu remote (ProgressService "BuyProduct"); the server prompts.
--   Analytics buy_prompt and buy_done with the product key (Analytics.event).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage:WaitForChild("FlockHeist"):WaitForChild("Config"))

local here = script.Parent
local Analytics = require(here:WaitForChild("Analytics"))
local DataService = require(here:WaitForChild("DataService"))

local PR = Config.Products

local ShopService = {}

local owned: { [Player]: { [string]: boolean } } = {}
local pretend: { [number]: { [string]: boolean } } = {} -- by UserId
local feast = nil -- { UserId, Name } of this match's host, or nil
local onChanged = function(_player: Player) end -- ProgressService pushes the new state
local notifyAll = function(_text: string, _kind: string?, _icon: string?) end

local function keyOfId(kind: string, id: number): string?
	for _, key in PR.Order do
		if PR[key].Kind == kind and PR[key].Id == id and id ~= 0 then
			return key
		end
	end
	return nil
end

-- Does this player own the pass `key` (really, or pretended by an admin)?
function ShopService.owns(player: Player, key: string): boolean
	return (owned[player] and owned[player][key]) or (pretend[player.UserId] and pretend[player.UserId][key]) or false
end

-- Can this player use a cosmetic item: free, bought with Feathers (`boughtList`), or its pass owned.
function ShopService.canUse(player: Player, item, boughtList: { string }): boolean
	if item.Product then
		return ShopService.owns(player, item.Product)
	end
	return item.Price == 0 or table.find(boughtList, item.Id) ~= nil
end

-- What the menu needs: owned pass keys and feast tokens waiting.
function ShopService.state(player: Player)
	local data = DataService.data(player)
	local list = {}
	for _, key in PR.Order do
		if ShopService.owns(player, key) then
			list[key] = true
		end
	end
	return { Owned = list, Feasts = if data then #data.Feasts.Tokens else 0 }
end

-- Checks every created pass once; failed ones are tried again later (up to RetryTries).
local function check(player: Player, tries: number)
	local failed = false
	for _, key in PR.Order do
		local product = PR[key]
		if product.Kind == "Pass" and product.Id ~= 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, product.Id)
			if player.Parent ~= Players then
				return
			end
			if ok then
				owned[player] = owned[player] or {}
				owned[player][key] = has or owned[player][key] -- a cached "no" right after a purchase never takes a pass away
			else
				failed = true -- counts as not owned for now
			end
		end
	end
	onChanged(player)
	if failed and tries < PR.RetryTries then
		task.delay(PR.RetrySeconds, function()
			if player.Parent == Players then
				check(player, tries + 1)
			end
		end)
	end
end

-- The Menu remote's BuyProduct (checked by ProgressService's caller only for the menu; checked here for the key).
function ShopService.prompt(player: Player, key: any)
	local product = type(key) == "string" and table.find(PR.Order, key) and PR[key]
	if not product or product.Id == 0 or (product.Kind == "Pass" and ShopService.owns(player, key)) then
		return
	end
	Analytics.event(player, "buy_prompt", key)
	if product.Kind == "Pass" then
		MarketplaceService:PromptGamePassPurchase(player, product.Id)
	else
		MarketplaceService:PromptProductPurchase(player, product.Id)
	end
end

-- Adds one feast token to a loaded profile. Returns false if there is none.
local function addToken(player: Player): boolean
	local data = DataService.data(player)
	if not data then
		return false
	end
	table.insert(data.Feasts.Tokens, os.time())
	return true
end

-- ProcessReceipt. Returns NotProcessedYet unless the token is saved; a repeated PurchaseId grants nothing more.
local function processReceipt(info)
	local player = Players:GetPlayerByUserId(info.PlayerId)
	local key = keyOfId("Product", info.ProductId)
	if not player or key ~= "FeastForAll" or not DataService.isSaving(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet -- not here, unknown product, or an unsaved copy
	end
	local data = DataService.data(player)
	local purchase = tostring(info.PurchaseId)
	local receipts = data.Feasts.Receipts
	if not table.find(receipts, purchase) then
		addToken(player)
		table.insert(receipts, purchase)
		while #receipts > PR.ReceiptsKept do
			table.remove(receipts, 1)
		end
		Analytics.event(player, "buy_done", key)
		onChanged(player)
	end
	local saved = DataService.commit(player, function(savedData)
		return savedData ~= nil and savedData.Feasts ~= nil and table.find(savedData.Feasts.Receipts, purchase) ~= nil
	end, PR.SaveWaitSeconds)
	return if saved then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
end
ShopService.processReceipt = processReceipt -- for scripted tests

-- Match start: the earliest token among the players present is used. Returns the host's name, or nil.
function ShopService.startMatch(): string?
	feast = nil
	local host, hostIndex, earliest = nil, nil, math.huge
	for _, player in Players:GetPlayers() do
		local data = DataService.data(player)
		if data then
			for index, at in data.Feasts.Tokens do
				if at < earliest then
					host, hostIndex, earliest = player, index, at
				end
			end
		end
	end
	if not host then
		return nil
	end
	table.remove(DataService.data(host).Feasts.Tokens, hostIndex)
	DataService.save(host)
	feast = { UserId = host.UserId, Name = host.DisplayName }
	notifyAll(string.format(Config.Feast.Toast, host.DisplayName), "Reward", "Feast")
	onChanged(host)
	return host.DisplayName
end

-- This match's feast host { UserId, Name }, or nil.
function ShopService.feast()
	return feast
end

-- Admin ------------------------------------------------------------------------

function ShopService.adminPretend(player: Player, key: string): string
	local mine = pretend[player.UserId] or {}
	pretend[player.UserId] = mine
	mine[key] = not mine[key] or nil
	onChanged(player)
	return string.format("Pretend %s: %s (this server only, never saved)", key, if mine[key] then "owned" else "off")
end

function ShopService.adminToken(player: Player): string
	if not addToken(player) then
		return "Profile not loaded"
	end
	onChanged(player)
	return string.format("Feast tokens: %d", #DataService.data(player).Feasts.Tokens)
end

function ShopService.init(options)
	onChanged = options.OnChanged or onChanged
	notifyAll = options.NotifyAll or notifyAll
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		local key = keyOfId("Pass", passId)
		if key and purchased then
			Analytics.event(player, "buy_done", key)
			owned[player] = owned[player] or {}
			owned[player][key] = true -- at once: UserOwnsGamePassAsync is cached and may still say no
			onChanged(player)
		end
		if key then
			task.spawn(check, player, 0) -- the real answer, whatever the prompt said
		end
	end)
	Players.PlayerAdded:Connect(function(player)
		task.spawn(check, player, 0)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(check, player, 0)
	end
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)

	-- Studio only: scripted tests reach this module through ServerStorage.ShopServiceTest (the command bar gets its
	-- own copies of modules). "Receipt" runs ProcessReceipt as if FeastForAll had that ProductId; "Data" reads a profile.
	if RunService:IsStudio() then
		local hook = Instance.new("BindableFunction")
		hook.Name = "ShopServiceTest"
		hook.OnInvoke = function(action: string, userId: number, info)
			local player = Players:GetPlayerByUserId(userId)
			if action == "Receipt" then
				local before = PR.FeastForAll.Id
				PR.FeastForAll.Id = info.ProductId
				local decision = processReceipt(info)
				PR.FeastForAll.Id = before
				return decision.Name
			end
			local data = player and DataService.data(player)
			return data and { Tokens = #data.Feasts.Tokens, Receipts = #data.Feasts.Receipts, Trail = data.Cosmetics.Trail, Squawk = data.Cosmetics.Squawk, Collar = data.Cosmetics.Selected, Nodes = #data.Skills, Feathers = data.Feathers, XP = data.XP }
		end
		hook.Parent = ServerStorage
	end
end

return ShopService
