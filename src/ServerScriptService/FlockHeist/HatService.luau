--!nonstrict
-- HatService (Config.Hats): every human wears a grey-box hat. A player's bird that swoops past a hat at speed
-- takes it: no button and no claws, so food can still be carried. The human shouts, is startled and chases, and
-- the thief gets heat, as for a snack taken from the hand (HumanService.onHatTaken). The human regrows a hat
-- after RegrowSeconds.
--
--   Stack     up to Max hats on the bird's Head, welded and massless: no effect on speed, Lift or hitbox. Clients
--             wobble them (BirdClient: parts tagged FlockHeistHat, attributes Stack and BaseC0).
--   Knock     a landed peck or swat (a bubble blocks both before they get here) knocks off the top hat: it falls,
--             any player flying within PickupDistance picks it up, and it vanishes after DropSeconds.
--   Whistle   each hat worn pays BonusPerHat Crumbs into the score (payout, at MatchService's BeforeEnd), shown as
--             its own line on the results.
--
-- Bots never take or pick up hats. Config.Hats.Enabled is read at each match reset: off = no hats anywhere.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local AntiCheat = require(script.Parent:WaitForChild("AntiCheat"))
local Guard = require(script.Parent:WaitForChild("Guard"))

local HatService = {}

-- Filled by init (Main).
local api = {
	Humans = function(): { any } -- HumanService.hatHeads: { Id, Role, Head }
		return {}
	end,
	OnHatTaken = function(_humanId: string, _player: Player) end, -- HumanService.onHatTaken
	OnHat = function(_player: Player) end, -- MatchService.onHat (Mad Hatter, lifetime stat)
	OnBonus = function(_player: Player, _count: number, _crumbs: number) end, -- MatchService.onHatBonus (results)
	Notify = function(_player: Player, _text: string, _kind: string?) end,
	FeedPost = function(_event: string, _fields: { [string]: string }) end,
}

local active = false -- this match has hats (Config.Hats.Enabled at the reset)
local humanHats = {} -- [humanId] = { Human, Look, Hat (Part or nil), RegrowAt }
local worn: { [Player]: { BasePart } } = {} -- bottom to top
local dropped = {} -- { Part, LandsAt, Until }
local fullToastAt: { [Player]: number } = {}
local lastSeen: { [Player]: { Position: Vector3, At: number } } = {} -- swoop speed from movement between checks
local folder: Folder

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

local function headOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("Head")
end

-- A hat part of `look` at `scale`. Cylinders lie along X, so they are turned upright.
local function makeHat(look, scale: number): BasePart
	local part = Instance.new("Part")
	part.Name = "Hat"
	part.Color = look.Color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CastShadow = false
	part:SetAttribute("Look", look.Name)
	part:SetAttribute("Height", look.Height)
	part:SetAttribute("Width", look.Width)
	part:SetAttribute("Depth", look.Depth or look.Width)
	part:SetAttribute("Cylinder", look.Shape == "Cylinder")
	part:SetAttribute("Role", look.Role)
	if look.Shape == "Cylinder" then
		part.Shape = Enum.PartType.Cylinder
	end
	HatService.resize(part, scale)
	return part
end

function HatService.resize(part: BasePart, scale: number)
	local height, width, depth = part:GetAttribute("Height") * scale, part:GetAttribute("Width") * scale, part:GetAttribute("Depth") * scale
	part.Size = if part:GetAttribute("Cylinder") then Vector3.new(height, width, width) else Vector3.new(width, height, depth)
	part:SetAttribute("Scale", scale)
end

local function heightOf(part: BasePart): number
	return part:GetAttribute("Height") * part:GetAttribute("Scale")
end

local function upright(part: BasePart): CFrame
	return if part:GetAttribute("Cylinder") then CFrame.Angles(0, 0, math.rad(90)) else CFrame.identity
end

-- Welds `hats` (bottom to top) on `head`, each on the one below.
local function stack(head: BasePart, hats: { BasePart }, sink: number)
	local y = head.Size.Y / 2 - sink
	for index, hat in hats do
		local h = heightOf(hat)
		local c0 = CFrame.new(0, y + h / 2, 0) * upright(hat)
		y += h + Config.Hats.StackGap
		-- fwjelaa-ignore: findfirstchild-chain (nil-checked on the next line)
		local weld = hat:FindFirstChild("HatWeld") :: Weld
		if not weld then
			weld = Instance.new("Weld")
			weld.Name = "HatWeld"
			weld.Parent = hat
		end
		hat.Anchored = false
		weld.Part0 = head
		weld.Part1 = hat
		weld.C0 = c0
		hat:SetAttribute("BaseC0", c0)
		hat:SetAttribute("Stack", index)
		hat.Parent = head
	end
end

local function restackBird(player: Player)
	local head = headOf(player)
	if head and worn[player] then
		stack(head, worn[player], Config.Hats.BirdSink)
	end
end

local function placeHumanHat(entry)
	local head = entry.Human.Head
	if entry.Hat and head then
		HatService.resize(entry.Hat, head.Size.Y / Config.Hats.LookHeadSize) -- Tiny humans and Big heads resize it
		stack(head, { entry.Hat }, Config.Hats.HumanSink)
		entry.Hat:SetAttribute("Stack", nil) -- humans' hats do not wobble
	end
end

local function growHat(entry)
	entry.Hat = makeHat(entry.Look, 1)
	CollectionService:AddTag(entry.Hat, "FlockHeistHumanHat")
	placeHumanHat(entry)
end

local function giveBird(player: Player, hat: BasePart)
	local hats = worn[player] or {}
	worn[player] = hats
	CollectionService:RemoveTag(hat, "FlockHeistHumanHat")
	HatService.resize(hat, Config.Hats.BirdScale)
	table.insert(hats, hat)
	CollectionService:AddTag(hat, "FlockHeistHat")
	restackBird(player)
end

local function full(player: Player): boolean
	if #(worn[player] or {}) < Config.Hats.Max then
		return false
	end
	local now = os.clock()
	if now >= (fullToastAt[player] or 0) then
		fullToastAt[player] = now + Config.Hats.FullToastSeconds
		api.Notify(player, Config.Hats.FullToast, "Hint")
	end
	return true
end

-- Distance from `point` to the segment a..b: the path flown since the last check, so a fast bird cannot skip a hat.
local function pathDistance(point: Vector3, a: Vector3, b: Vector3): number
	local ab = b - a
	local length = ab:Dot(ab)
	local t = if length > 0 then math.clamp((point - a):Dot(ab) / length, 0, 1) else 0
	return (a + ab * t - point).Magnitude
end

-- Every human's hat entry, once HumanService has made them (Main inits the matches first: the first reset is too early).
local built = false
local function buildHumans()
	local list = api.Humans()
	if built or #list == 0 then
		return
	end
	built = true
	local turns = {} -- [role] = looks handed out, so snackers take the role's looks in turn
	for _, human in list do
		local looks = Config.Hats.Looks[human.Role]
		if looks then
			turns[human.Role] = (turns[human.Role] or 0) % #looks + 1
			local look = table.clone(looks[turns[human.Role]])
			look.Role = human.Role
			local entry = { Human = human, Look = look, Hat = nil, RegrowAt = 0 }
			humanHats[human.Id] = entry
			human.Head:GetPropertyChangedSignal("Size"):Connect(function() -- decrees (Tiny humans, Big heads)
				placeHumanHat(entry)
			end)
		end
	end
end

local function step()
	local H = Config.Hats
	local now = os.clock()
	buildHumans() -- regrow (below) gives the first match its hats
	for _, entry in humanHats do
		if not entry.Hat and now >= entry.RegrowAt then
			growHat(entry)
		end
	end
	for index = #dropped, 1, -1 do
		local item = dropped[index]
		if now >= item.Until then
			item.Part:Destroy()
			table.remove(dropped, index)
		end
	end
	for _, player in Players:GetPlayers() do -- players only: bots never take hats
		local root = rootOf(player)
		if not root or not headOf(player) or not AntiCheat.verify(player) then -- a teleport never takes or picks up a hat
			continue
		end
		-- The flight controller moves the bird, so speed is measured from where the server last saw it.
		local last = lastSeen[player]
		local from = if last then last.Position else root.Position
		local speed = if last and now > last.At then (root.Position - from).Magnitude / (now - last.At) else 0
		lastSeen[player] = { Position = root.Position, At = now }
		if speed >= H.SwoopSpeed and speed <= H.MaxTrackSpeed then -- faster is a teleport (respawn), not a swoop
			for id, entry in humanHats do
				if entry.Hat and pathDistance(entry.Hat.Position, from, root.Position) <= H.SwoopDistance and not full(player) then
					local hat = entry.Hat
					entry.Hat = nil
					entry.RegrowAt = now + H.RegrowSeconds
					giveBird(player, hat)
					api.OnHat(player) -- swoops only: pickups would let two birds farm one hat by pecking
					api.OnHatTaken(id, player)
					api.Notify(player, string.format(H.Toast, #worn[player], H.Max), "Reward")
					api.FeedPost("Hat", { A = player.DisplayName, B = entry.Human.Role })
				end
			end
		end
		for index = #dropped, 1, -1 do
			local item = dropped[index]
			local waiting = item.From == player and now < item.FromUntil -- the loser cannot grab it straight back
			if now >= item.LandsAt and not waiting and (root.Position - item.Part.Position).Magnitude <= H.PickupDistance and not full(player) then
				table.remove(dropped, index)
				giveBird(player, item.Part)
				api.Notify(player, string.format(H.PickupToast, #worn[player], H.Max), "Reward")
			end
		end
	end
end

-- A landed peck or swat on `player`: the top hat falls off.
function HatService.knock(player: Player)
	local hats = worn[player]
	local hat = hats and table.remove(hats)
	if not hat or not hat.Parent then
		return -- none, or it went with a body that is gone
	end
	local H = Config.Hats
	local weld = hat:FindFirstChild("HatWeld")
	if weld then
		weld:Destroy()
	end
	CollectionService:RemoveTag(hat, "FlockHeistHat")
	hat:SetAttribute("Stack", nil)
	hat.Anchored = true
	hat.Parent = folder
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { folder, player.Character }
	local from = hat.Position
	local hit = Workspace:Raycast(from, Vector3.new(0, -H.FallMaxStuds, 0), params)
	local landY = (if hit then hit.Position.Y else from.Y - H.FallMaxStuds) + heightOf(hat) / 2
	TweenService:Create(hat, TweenInfo.new(H.FallSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		CFrame = CFrame.new(from.X, landY, from.Z) * upright(hat),
	}):Play()
	local now = os.clock()
	table.insert(dropped, { Part = hat, LandsAt = now + H.FallSeconds, Until = now + H.DropSeconds, From = player, FromUntil = now + H.LoserWaitSeconds })
	api.Notify(player, H.KnockedToast, "Danger")
end

-- The final whistle (MatchService's BeforeEnd, while the score still counts): BonusPerHat Crumbs per hat worn.
-- True if anything was paid.
function HatService.payout(): boolean
	local paid = false
	for player, hats in worn do
		local count = #hats
		local crumbs = player.Parent and player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Crumbs")
		if count > 0 and crumbs then
			local bonus = count * Config.Hats.BonusPerHat
			api.OnBonus(player, count, bonus)
			crumbs.Value += bonus
			paid = true
		end
	end
	return paid
end

-- After the whistle: hats on birds and on the ground go, and nothing more is taken until the next reset.
function HatService.clear()
	active = false
	for _, hats in worn do
		for _, hat in hats do
			hat:Destroy()
		end
	end
	table.clear(worn)
	for _, item in dropped do
		item.Part:Destroy()
	end
	table.clear(dropped)
end

-- Match reset (MatchService's ResetWorld): Config.Hats.Enabled decides this match; every human gets a fresh hat.
function HatService.resetForMatch()
	HatService.clear()
	for _, entry in humanHats do
		if entry.Hat then
			entry.Hat:Destroy()
			entry.Hat = nil
		end
	end
	active = Config.Hats.Enabled
	sharedFolder:SetAttribute("HatsOn", active)
	buildHumans()
	if active then
		for _, entry in humanHats do
			growHat(entry)
		end
	end
end

function HatService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	folder = Instance.new("Folder")
	folder.Name = "FlockHeistHats" -- hats lying on the ground
	folder.Parent = Workspace
	local function watch(player: Player)
		player.CharacterRemoving:Connect(function()
			worn[player] = nil -- the hats go with the body
		end)
		player.CharacterAdded:Connect(function(character)
			-- A new body has no hats, and a respawn is not a swoop.
			worn[player] = nil
			lastSeen[player] = nil
			local head = character:WaitForChild("Head", 10)
			if head then
				head:GetPropertyChangedSignal("Size"):Connect(function() -- Big heads
					restackBird(player)
				end)
			end
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		worn[player] = nil
		fullToastAt[player] = nil
		lastSeen[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Hats.CheckSeconds)
			if active then
				Guard.run("Hats", step)
			end
		end
	end)
end

return HatService
