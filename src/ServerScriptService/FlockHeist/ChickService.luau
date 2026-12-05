--!nonstrict
-- ChickService (chick mode, Config.Chick; design: docs/01 Design/Chick Mode Design.md). Off, it does nothing.
--
--   Mode      Config.Chick.Enabled is read at each match start (startMatch); ChickMode on ReplicatedStorage.FlockHeist
--             tells clients. The admin panel's toggle therefore applies from the next match.
--   Plate     a trophy resting on a nest is food on the chick's plate. CargoService calls plate() when one lands there
--             (a bank, a raid, a return home) and unplate() when it is lifted off. Each has its own eat timer:
--             Config.eatSeconds(value), x LeaderEatMultiplier for the leader's nest, 0 for an owner's first bank of the
--             match (FirstBankInstant). Lifted off, the timer and size reset.
--   Shrink    while eaten it shrinks to ShrinkTo of full size (LootLook.setScale, then the cake's lean is re-applied).
--   Gulp      when the timer ends the chick swallows it: every payout recorded at the bank is paid in Crumbs (score),
--             the item leaves the game. Timers run only while the match clock runs (frozen while paused or between matches). gulpAll() at the final whistle swallows everything still resting on a plate.
--   Chick     one grey ball with eyes beside each owned nest, no collision or queries; its size follows the owner's
--             score (Config.chickSize). An empty plate for HungryAfterSeconds makes it cheep every CheepRepeatSeconds.
--   HUD       PlateCount on the owner (items resting on their nest); EatEndsAt and EatSeconds on each plate item.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local Birds = require(script.Parent:WaitForChild("Birds"))
local CargoQuirks = require(script.Parent:WaitForChild("CargoQuirks"))
local LootLook = require(script.Parent:WaitForChild("LootLook"))

local ChickService = {}

local on = false -- chick mode for the match running now
local plates = {} -- [cargo] = true for every trophy with a Plate record
local firstBanked: { [Player]: boolean } = {} -- nest owners whose first bank of this match is done
local chicks = {} -- [nest] = { Body, Eyes, Size, Owner, EmptySince, LastCheep }

local api = {
	Nests = function(): { any }
		return {}
	end,
	Leader = function(): Player?
		return nil
	end,
	Swallow = function(_cargo) end, -- CargoService.swallow
	OnPlate = function(_cargo): boolean -- resting on its nest; a grip that has not lifted it still counts
		return false
	end,
	RestingCount = function(_nest): number
		return 0
	end,
	OnSwallowed = function(_player: Player, _amount: number, _food: string, _rarity: string) end, -- match log, collection
	Notify = function(_player: Player, _text: string) end,
	Running = function(): boolean -- the match clock is running (not paused, not between matches)
		return true
	end,
}

local function scoreOf(player: Player): number
	local stats = player:FindFirstChild("leaderstats")
	local score = stats and stats:FindFirstChild("Score")
	return if score then score.Value else 0
end

local function addCrumbs(player: Player, amount: number)
	local stats = player:FindFirstChild("leaderstats")
	local crumbs = stats and stats:FindFirstChild("Crumbs")
	if crumbs then
		crumbs.Value += amount
	end
end

-- The item at `scale` of its full size: the modelled look, or the grey-box part itself.
local function setScale(cargo, scale: number)
	if cargo.Look then
		LootLook.setScale(cargo.Look, scale)
		CargoQuirks.refreshLook(cargo) -- re-applies the cake's lean to the scaled tiers; hidden slices stay hidden
	else
		cargo.Part.Size = cargo.Def.Size * scale
	end
end

-- Chicks -------------------------------------------------------------------



-- Puts the chick at diameter `size` beside its nest (tweened over `seconds`, or at once).
local function place(chick, nest, size: number, seconds: number)
	local half = nest.Part.Size.X / 2
	local centre = nest.Top + Vector3.new(half + Config.Chick.ChickGap + size / 2, size / 2, 0)
	local info = TweenInfo.new(seconds, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	local function go(part: BasePart, cframe: CFrame, partSize: Vector3)
		if seconds > 0 then
			TweenService:Create(part, info, { CFrame = cframe, Size = partSize }):Play()
		else
			part.CFrame, part.Size = cframe, partSize
		end
	end
	go(chick.Body, CFrame.new(centre), Vector3.one * size)
	for index, eye in chick.Eyes do
		local side = if index == 1 then 1 else -1
		-- On the side facing the plate (towards the nest's centre), a little up.
		local C = Config.Chick
		local at = centre + Vector3.new(-C.EyeForward * size, C.EyeUp * size, side * C.EyeSide * size)
		go(eye, CFrame.new(at), Vector3.one * size * C.EyeShare)
	end
end

local function ghostPart(name: string, color: Color3, parent: Instance): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false -- never blocks landing, banking or grabbing
	part.CanQuery = false -- nor raycasts (landing, bots, the camera)
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function setVisible(chick, visible: boolean)
	chick.Body.Transparency = if visible then 0 else 1
	for _, eye in chick.Eyes do
		eye.Transparency = chick.Body.Transparency
	end
end

local function buildChick(nest)
	local C = Config.Chick
	local body = ghostPart("Chick", C.Color, nest.Part)
	CollectionService:AddTag(body, "FlockHeistChick") -- LabelClient draws its craving bubble
	local chick = { Body = body, Eyes = { ghostPart("Eye", C.EyeColor, body), ghostPart("Eye", C.EyeColor, body) }, Size = C.MinSize, Owner = nil, EmptySince = os.clock(), LastCheep = -math.huge }
	place(chick, nest, C.MinSize, 0)
	setVisible(chick, false) -- shown once the nest has an owner (tick)
	return chick
end

-- Plate ----------------------------------------------------------------------

-- The chick swallows a plate item: every payout goes to its bird (still in the server) as Crumbs.
local function gulp(cargo)
	local plate = cargo.Plate
	local nest = cargo.Trophy and cargo.Trophy.Nest
	plates[cargo] = nil
	for player, amount in plate.Payouts do
		if player.Parent and amount > 0 then
			addCrumbs(player, amount)
			api.OnSwallowed(player, amount, cargo.Def.Id, cargo.Rarity or "Common")
			api.Notify(player, string.format(if player == cargo.Trophy.Owner then "Your chick ate it! +%d" else "A chick ate food you carried! +%d", amount))
		end
	end
	local chick = nest and chicks[nest]
	if chick then
		Sfx.play("Gulp", chick.Body)
		place(chick, nest, chick.Size * Config.Chick.PopScale, Config.Chick.PopSeconds) -- a small pop
		task.delay(Config.Chick.PopSeconds, function()
			if chicks[nest] == chick then
				place(chick, nest, chick.Size, Config.Chick.PopSeconds * 2)
			end
		end)
	end
	api.Swallow(cargo)
end

-- Cravings: the food name this nest's chick craves (its thought bubble), or nil.
function ChickService.setCraving(nest, name: string?)
	local chick = chicks[nest]
	if chick then
		chick.Body:SetAttribute("Craving", name)
	end
end

-- Chick mode is on for the match running now.
function ChickService.isOn(): boolean
	return on
end

-- A trophy came to rest on a nest. `payouts` ([Player] = Crumbs) and `value` (sets the eat time) are fixed now;
-- nil keeps the ones it had (back home after a drop), or gives the owner its Value. `fresh`: a bank of new loot.
function ChickService.plate(cargo, payouts: { [Player]: number }?, value: number?, fresh: boolean)
	local owner = cargo.Trophy and cargo.Trophy.Owner
	if not on or not owner then
		return
	end
	local old = cargo.Plate
	value = value or (old and old.Value) or cargo.Part:GetAttribute("Value") or 0
	local seconds = Config.eatSeconds(value, api.Leader() == owner)
	if fresh then
		if Config.Chick.FirstBankInstant and not firstBanked[owner] then
			seconds = 0
		end
		firstBanked[owner] = true
	end
	cargo.Plate = {
		Payouts = payouts or (old and old.Payouts) or { [owner] = value },
		Value = value,
		Seconds = seconds,
		Eaten = 0, -- seconds eaten so far; grows only while the match clock runs (tick)
		Eating = true,
	}
	plates[cargo] = true
	setScale(cargo, 1)
	cargo.Part:SetAttribute("EatEndsAt", Workspace:GetServerTimeNow() + seconds)
	cargo.Part:SetAttribute("EatSeconds", seconds)
end

-- A plate item was lifted off its nest: full size, timer stopped (plate() starts it again from full).
function ChickService.unplate(cargo)
	local plate = cargo.Plate
	if not plate or not plate.Eating then
		return
	end
	plate.Eating = false
	setScale(cargo, 1)
	cargo.Part:SetAttribute("EatEndsAt", nil)
	cargo.Part:SetAttribute("EatSeconds", nil)
end

-- The final whistle (before the results): every item resting on a plate is swallowed now. Food in the air or on
-- the ground counts for nobody. Returns true if anything was swallowed (Crumbs changed this frame).
function ChickService.gulpAll(): boolean
	if not on or not Config.Chick.GulpAllAtWhistle then
		return false
	end
	local any = false
	for cargo in table.clone(plates) do
		if cargo.State ~= "Removed" and cargo.Plate.Eating and api.OnPlate(cargo) then
			gulp(cargo)
			any = true
		end
	end
	return any
end

-- A new match: chick mode on or off from Config.Chick.Enabled, every chick back to its smallest.
function ChickService.startMatch()
	on = Config.Chick.Enabled == true
	sharedFolder:SetAttribute("ChickMode", on or nil)
	sharedFolder:SetAttribute("ChickPrice", if on then Config.Chick.PriceMultiplier else nil) -- Config.statCost
	table.clear(plates)
	table.clear(firstBanked)
	for nest, chick in chicks do
		chick.Body:Destroy()
		chicks[nest] = nil
	end
	for _, player in Birds.all() do
		player:SetAttribute("PlateCount", nil)
	end
	if on then
		for _, nest in api.Nests() do
			chicks[nest] = buildChick(nest)
		end
	end
end

local function tick(dt: number)
	local now = os.clock()
	local C = Config.Chick
	local frozen = not api.Running() -- paused, or no match: timers hold (the HUD ring is held by moving EatEndsAt)
	sharedFolder:SetAttribute("ChickPrice", C.PriceMultiplier) -- live, so the admin stepper applies at once
	for cargo in table.clone(plates) do
		local plate = cargo.Plate
		if cargo.State == "Removed" or not cargo.Trophy then
			plates[cargo] = nil
		elseif plate.Eating and api.OnPlate(cargo) then
			if frozen then
				cargo.Part:SetAttribute("EatEndsAt", Workspace:GetServerTimeNow() + plate.Seconds - plate.Eaten)
				continue
			end
			plate.Eaten += dt
			local progress = plate.Eaten / math.max(plate.Seconds, 1e-3)
			if progress >= 1 then
				gulp(cargo)
			else
				setScale(cargo, 1 - (1 - C.ShrinkTo) * progress)
			end
		end
	end
	for nest, chick in chicks do
		local owner = nest.Owner
		if owner ~= chick.Owner then
			chick.Owner, chick.EmptySince = owner, now -- a new owner (late join, move): the hungry clock starts again
			setVisible(chick, owner ~= nil)
		end
		if owner then
			local size = Config.chickSize(scoreOf(owner))
			if math.abs(size - chick.Size) > 0.01 then
				chick.Size = size
				place(chick, nest, size, C.SizeTweenSeconds)
			end
			local count = api.RestingCount(nest)
			owner:SetAttribute("PlateCount", count)
			if count > 0 then
				chick.EmptySince = nil
			else
				chick.EmptySince = chick.EmptySince or now
				if now - chick.EmptySince >= C.HungryAfterSeconds and now - chick.LastCheep >= C.CheepRepeatSeconds then
					chick.LastCheep = now
					Sfx.play("Cheep", chick.Body)
				end
			end
		end
	end
end

function ChickService.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		if not on then
			since = 0 -- no huge first step when chick mode turns on
			return
		end
		since += dt
		if since < Config.Chick.TickSeconds then
			return
		end
		local elapsed = since
		since = 0
		tick(elapsed)
	end)
end

return ChickService
