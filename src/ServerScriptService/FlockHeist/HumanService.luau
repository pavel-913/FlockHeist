--!nonstrict
-- HumanService: the grey-box humans who guard loot.
--
-- Each human is an anchored block the server slides along the ground. No pathfinding,
-- no animation: this exists to prove the chase is fun before anyone models a vendor.
--
-- States:
--   Idle        standing at their post. Shows "?" when a bird loiters nearby.
--   Chase       startled for a moment, then runs at whoever holds loot they guard. In WildPigeons growth the
--               Guard also chases any bird within Config.Human.DefendRadius of the bandstand (his post's Defends).
--               In range, winds up (leans back) and swats; flying out of range dodges it.
--   Distracted  lured toward a bird that squawked. Ignores theft and never swats.
--   Return      walking back to the post.
--   Walk        snackers only: strolling their loop around the picnic lawn, food in hand.
--   Shocked     snackers only: just robbed. Frozen and flailing, then they chase briefly.
--   Shelter     Rainstorm event: running to the nearest rain shelter and standing there. Ignores
--               theft and squawks, so the food they guard is up for grabs.
--
-- Humans never hurt birds. A swat makes the bird drop its loot and leaves it dizzy.
-- They cannot fly, but guards (not snackers) swing upwards: a swat reaches Config.Human.UpSwingReach above
-- the head, so hovering just over guarded food is not safe. Grab, then climb.
--
-- Heat (HeatService): the target's HeatLevel tunes the chase (startle, give-up time and distance). A guard
-- who spots a Wanted bird whistles and every free human within Config.Heat.WhistleRadius joins the chase.

local Birds = require(script.Parent:WaitForChild("Birds"))
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Guard = require(script.Parent:WaitForChild("Guard"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local HeatService = require(script.Parent:WaitForChild("HeatService"))
local PowerService = require(script.Parent:WaitForChild("PowerService"))

local HumanService = {}

-- True if a swat reaches a bird at `offset` from the top of the body. Every human reaches SwatRange around
-- that point; an upward swinger also reaches a column SwatRange wide, from there to UpSwingReach above
-- the top of the head (`headTop` studs above the body).
function HumanService.reaches(offset: Vector3, headTop: number, upward: boolean): boolean
	local tuning = Config.Human
	if offset.Magnitude <= tuning.SwatRange then
		return true
	end
	return upward
		and offset.Y >= 0
		and offset.Y <= headTop + tuning.UpSwingReach
		and Vector3.new(offset.X, 0, offset.Z).Magnitude <= tuning.SwatRange
end

do -- self-check: the upward swing reaches higher than the plain swat, but no higher than UpSwingReach
	local top = 2 + Config.Human.UpSwingReach
	local range = Config.Human.SwatRange
	assert(HumanService.reaches(Vector3.new(0, range, 0), 2, false), "reach: plain swat")
	assert(HumanService.reaches(Vector3.new(0, top - 0.1, 0), 2, true), "reach: upward swing")
	assert(not HumanService.reaches(Vector3.new(0, top + 0.1, 0), 2, true), "reach: above the swing")
	assert(not HumanService.reaches(Vector3.new(range + 0.1, top - 0.1, 0), 2, true), "reach: beside the swing")
	assert(not HumanService.reaches(Vector3.new(0, range + 0.1, 0), 2, false), "reach: snackers swing up")
end

local humans = {}
local shelters: { Vector3 } = {} -- Greybox's rain shelters
local raining = false
local getGuardedCarriers = function(_guardId: string): { Player }
	return {}
end
local swat = function(_player: Player, _human) end
local addHeldLoot = function(_entry) end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	if not character then
		return nil
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function setMark(human, text: string, holdSeconds: number?)
	local now = os.clock()
	if not holdSeconds and now < human.MarkHoldUntil then
		return -- keep a short-lived mark like "huh?" readable
	end
	human.MarkHoldUntil = if holdSeconds then now + holdSeconds else 0
	human.Body:SetAttribute("Mark", if text ~= "" then text else nil) -- for debugging only: clients draw icons, not marks
end

-- A speech bubble with a random line from Config.Shouts[kind].
local function shout(human, kind: string)
	local lines = Config.Shouts[kind]
	human.BubbleText.Text = lines[math.random(#lines)]
	human.Bubble.Enabled = true
	human.BubbleToken += 1
	local token = human.BubbleToken
	task.delay(Config.Human.ShoutSeconds, function()
		if human.BubbleToken == token then
			human.Bubble.Enabled = false
		end
	end)
end

local function cancelWindup(human)
	if human.WindupUntil then
		human.WindupUntil = nil
		human.WindupTarget = nil
		human.Body.CFrame = human.Upright
		human.Body:SetAttribute("WindupEndsAt", nil)
	end
end

local function setState(human, state: string, target: Player?)
	cancelWindup(human) -- any state change cancels a swat in progress
	if human.State == "Shocked" then
		human.Body.CFrame = human.FlailBase -- stop flailing upright, whatever comes next
	end
	human.State = state
	human.Target = target
	human.Joined = nil -- whistle(): set after this for a human who joins a Wanted chase
	if state ~= "Chase" and state ~= "Shocked" then
		human.HatThief = nil -- onHatTaken: kept from the shock into the chase, dropped after
	end
	human.Body:SetAttribute("TargetId", if target then target.UserId else nil) -- clients: who is being chased
	human.StateSince = os.clock()
	human.Body:SetAttribute("State", state) -- visible in the Explorer and to playtest checks
end

local function headPosition(human): Vector3
	return human.Body.Position + Vector3.new(0, human.Body.Size.Y / 2, 0)
end

local function inReach(human, root: BasePart): boolean
	return HumanService.reaches(root.Position - headPosition(human), human.HeadTop, human.Loop == nil) -- snackers flail, guards swing up
end

-- The Config.Heat.Levels entry of this bird; its fields override Config.Human's.
local function heatOf(player: Player)
	return Config.heatLevel(player:GetAttribute("Heat") or 0)
end

local function startleFor(player: Player): number
	return heatOf(player).StartleSeconds or Config.Human.StartleSeconds
end

-- Slides the human along the ground toward `goal`. Returns true on arrival.
local function moveToward(human, goal: Vector3, speed: number, dt: number): boolean
	local position = human.Body.Position
	local offset = Vector3.new(goal.X - position.X, 0, goal.Z - position.Z)
	local distance = offset.Magnitude
	if distance < 0.5 then
		return true
	end
	local direction = offset / distance
	local travel = math.min(distance, speed * dt)
	local newPosition = position + direction * travel
	human.Body.CFrame = CFrame.lookAt(newPosition, newPosition + direction)
	return false
end

-- Birds this human goes after: whoever holds loot he guards, plus (WildPigeons growth mode) any bird within
-- Config.Human.DefendRadius of the spot he defends (the Guard's bandstand).
local function targetsOf(human): { Player }
	local targets = getGuardedCarriers(human.Id)
	if human.Defends and sharedFolder:GetAttribute("GrowthMode") == "WildPigeons" then
		for _, player in Birds.all() do
			local root = getRoot(player)
			if root and not table.find(targets, player) and (root.Position - human.Defends).Magnitude <= Config.Human.DefendRadius then
				table.insert(targets, player)
			end
		end
	end
	return targets
end

-- Nearest bird this human goes after.
local function pickTarget(human): Player?
	local best: Player? = nil
	local bestDistance = math.huge
	for _, player in targetsOf(human) do
		local root = getRoot(player)
		if root then
			local distance = (root.Position - human.Body.Position).Magnitude
			if distance < bestDistance then
				best = player
				bestDistance = distance
			end
		end
	end
	return best
end

-- In range and off cooldown: start the wind-up. He freezes and leans back as the tell.
local function startSwat(human, target: Player, root: BasePart, now: number)
	if now - human.LastSwat < Config.Human.SwatCooldown then
		return
	end
	if not inReach(human, root) then
		return
	end
	human.WindupUntil = now + Config.Human.SwatWindupSeconds
	human.Body:SetAttribute("WindupEndsAt", Workspace:GetServerTimeNow() + Config.Human.SwatWindupSeconds) -- clients fill the threat ring
	human.WindupTarget = target
	human.Upright = human.Body.CFrame
	human.Body.CFrame = human.Upright * CFrame.Angles(math.rad(Config.Human.WindupTiltDegrees), 0, 0)
	setMark(human, "SWAT!")
end

-- End of the wind-up: the swat lands only if the target is still in range.
local function finishSwat(human, now: number)
	local target = human.WindupTarget
	human.WindupUntil = nil
	human.Body:SetAttribute("WindupEndsAt", nil)
	human.WindupTarget = nil
	human.Body.CFrame = human.Upright
	human.LastSwat = now -- a miss still costs the full cooldown
	local root = target and getRoot(target)
	if root and inReach(human, root) and PowerService.absorb(target) then
		Sfx.play("SwatMiss", human.Body) -- a bubble took it: no heat, no swat
		setMark(human, "huh?", Config.Human.MissMarkSeconds)
	elseif root and inReach(human, root) then
		Sfx.play("SwatHit", human.Body)
		shout(human, "Swat")
		HeatService.add(target, Config.Heat.Gain.Swatted)
		swat(target, human)
	else
		Sfx.play("SwatMiss", human.Body)
		shout(human, "Miss")
		setMark(human, "huh?", Config.Human.MissMarkSeconds)
	end
end

local function birdNearby(human): boolean
	for _, player in Birds.all() do
		local root = getRoot(player)
		if root and (root.Position - human.Body.Position).Magnitude <= Config.Human.NoticeRadius then
			return true
		end
	end
	return false
end

-- Wanted: the guard who spotted `target` whistles; every human nearby who is not busy joins the chase.
local function whistle(guard, target: Player, now: number)
	Sfx.play("Whistle", guard.Body)
	shout(guard, "Whistle")
	for _, human in humans do
		local free = (human.State == "Idle" or human.State == "Return" or human.State == "Walk") and now >= human.CalmUntil
		if human ~= guard and free and (human.Body.Position - guard.Body.Position).Magnitude <= Config.Heat.WhistleRadius then
			setState(human, "Chase", target)
			human.Joined = target -- keeps chasing this bird even though it holds none of his food
			human.StartleUntil = now + startleFor(target)
			setMark(human, "!")
		end
	end
end

local function stepHuman(human, dt: number, now: number)
	local tuning = Config.Human
	local elapsed = now - human.StateSince

	if human.State == "Shelter" then
		moveToward(human, human.ShelterSpot, tuning.ChaseSpeed, dt) -- run for cover, then stand there
		return
	end

	if now < human.BurpedUntil then
		setMark(human, "!?")
		return -- a snack-power burp: frozen whatever they were doing
	end

	if human.State == "Idle" or human.State == "Return" then
		-- Theft always wins their attention, unless they just gave up.
		if now >= human.CalmUntil then
			local thief = pickTarget(human)
			if thief then
				setState(human, "Chase", thief)
				human.StartleUntil = now + startleFor(thief)
				setMark(human, "!")
				shout(human, "Spot")
				if not human.Loop and heatOf(thief).Name == "Wanted" then
					whistle(human, thief, now)
				end
				return
			end
		end
		if human.State == "Return" then
			setMark(human, "...")
			if moveToward(human, human.Post, tuning.ReturnSpeed, dt) then
				setState(human, "Idle")
			end
		elseif human.Loop then
			setState(human, "Walk") -- snackers never stand still for long
		else
			setMark(human, if birdNearby(human) then "?" else "")
		end
		return
	end

	if human.State == "Walk" then
		setMark(human, if birdNearby(human) then "?" else "")
		if moveToward(human, human.Loop[human.LoopIndex], Config.Snacker.WalkSpeed, dt) then
			human.LoopIndex = human.LoopIndex % #human.Loop + 1
			human.Post = human.Loop[human.LoopIndex] -- after a chase they rejoin the loop here
		end
		return
	end

	if human.State == "Shocked" then
		local snacker = Config.Snacker
		if elapsed >= snacker.FlailSeconds then
			human.Body.CFrame = human.FlailBase
			setState(human, "Chase", human.Target)
			human.StartleUntil = now + startleFor(human.Target) -- same rules as every other chase
			setMark(human, "!")
			return
		end
		local rock = math.sin(elapsed * snacker.FlailRate) * math.rad(snacker.FlailDegrees)
		human.Body.CFrame = human.FlailBase * CFrame.Angles(0, 0, rock)
		return
	end

	if human.State == "Distracted" then
		local target = human.Target
		local root = target and getRoot(target)
		if not root or elapsed > tuning.DistractSeconds then
			setState(human, "Return")
			return
		end
		-- Distracted humans walk to the squawker but never swat.
		setMark(human, "?!")
		moveToward(human, root.Position, tuning.ChaseSpeed, dt)
		return
	end

	if human.State == "Chase" then
		local target = human.Target
		-- Their target dropped the loot (or left): go after whoever still has it.
		local stillThief = false
		if target then
			stillThief = target == human.Joined or target == human.HatThief or table.find(targetsOf(human), target) ~= nil
		end
		if not stillThief then
			target = pickTarget(human)
			if not target then
				setState(human, "Return")
				return
			end
			human.Target = target
			human.Body:SetAttribute("TargetId", target.UserId)
		end

		local root = getRoot(target)
		if not root then
			setState(human, "Return")
			return
		end
		HeatService.onChased(target) -- no cooling while a human is after you

		if now < human.StartleUntil then
			setMark(human, "!")
			return -- startled: frozen in place, gives the thief a head start
		end

		if human.WindupUntil then
			if now >= human.WindupUntil then
				finishSwat(human, now)
			end
			return -- frozen during the wind-up
		end

		local distance = (root.Position - human.Body.Position).Magnitude
		local heat = heatOf(target)
		local giveUpSeconds = if human.Loop then human.GiveUpSeconds else heat.GiveUpSeconds or human.GiveUpSeconds
		if elapsed > giveUpSeconds or distance > (heat.GiveUpDistance or tuning.GiveUpDistance) then
			human.CalmUntil = now + tuning.CalmSeconds
			shout(human, "GiveUp")
			setState(human, "Return")
			return
		end

		setMark(human, "!")
		moveToward(human, root.Position, tuning.ChaseSpeed, dt)
		startSwat(human, target, root, now)
		return
	end
end

local function createHuman(post, folder: Instance, groundY: number)
	local size = Vector3.new(3, 6.5, 2)

	local body = Instance.new("Part")
	body.Name = post.Name
	body.Size = size
	body.Color = post.Color
	body.Material = Enum.Material.SmoothPlastic
	body.TopSurface = Enum.SurfaceType.Smooth
	body.BottomSurface = Enum.SurfaceType.Smooth
	body.Anchored = true
	body.CanCollide = false -- birds should never get stuck on a human
	body.Position = Vector3.new(post.Position.X, groundY + size.Y / 2, post.Position.Z)

	local head = Instance.new("Part")
	head.Name = "Head"
	head.Shape = Enum.PartType.Ball
	head.Size = Vector3.new(2.8, 2.8, 2.8)
	head.Color = Color3.fromRGB(240, 200, 170)
	head.Material = Enum.Material.SmoothPlastic
	head.CanCollide = false
	head.Massless = true
	head.CFrame = body.CFrame * CFrame.new(0, size.Y / 2 + 1.2, 0)
	head.Parent = body

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = head
	weld.Parent = head

	local bubble = Instance.new("BillboardGui")
	bubble.Name = "Bubble"
	bubble.Size = UDim2.fromOffset(220, 46)
	bubble.StudsOffset = Vector3.new(0, size.Y / 2 + 8.5, 0)
	bubble.AlwaysOnTop = false -- nothing shows through walls but the threat icon and the own-nest pointer
	bubble.MaxDistance = Config.Labels.ShoutDistance -- LabelClient also shows only the nearest one
	bubble.Enabled = false
	bubble.Parent = body

	local bubbleText = Instance.new("TextLabel")
	bubbleText.Size = UDim2.fromScale(1, 1)
	bubbleText.BackgroundColor3 = Color3.new(1, 1, 1)
	bubbleText.TextColor3 = Color3.fromRGB(30, 30, 40)
	bubbleText.TextScaled = true
	bubbleText.Font = Enum.Font.GothamBold
	bubbleText.Parent = bubble
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.4, 0)
	corner.Parent = bubbleText
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 8)
	padding.PaddingRight = UDim.new(0, 8)
	padding.Parent = bubbleText

	local snacker = post.Loop ~= nil
	body:SetAttribute("State", if snacker then "Walk" else "Idle")
	CollectionService:AddTag(body, "FlockHeistHuman") -- LabelClient draws the threat icon; HudClient keeps danger toasts up
	body.Parent = folder

	table.insert(humans, {
		Id = post.Id,
		Body = body,
		Bubble = bubble,
		BubbleText = bubbleText,
		BubbleToken = 0,
		Post = body.Position,
		HeadTop = head.Position.Y + head.Size.Y / 2 - (body.Position.Y + size.Y / 2), -- top of the head above the body (inReach)
		-- setLook (decrees) rebuilds the look from these, so scale 1 puts back exactly what was made here.
		Head = head,
		HeadWeld = weld,
		GroundY = groundY,
		BaseSize = size,
		BaseHead = head.Size,
		HeadSink = size.Y / 2 + head.Size.Y / 2 - (head.Position.Y - body.Position.Y), -- how far the head sits into the body
		BaseBubble = bubble.StudsOffset,
		BaseHeadOffset = body.CFrame:ToObjectSpace(head.CFrame),
		BaseHeadTop = head.Position.Y + head.Size.Y / 2 - (body.Position.Y + size.Y / 2),
		Joined = nil, -- whistle(): the Wanted bird this human chases without guarding its food
		Defends = post.Defends, -- the Guard only: the bandstand he defends (targetsOf)
		State = if snacker then "Walk" else "Idle",
		Target = nil,
		StateSince = os.clock(),
		LastSwat = 0,
		CalmUntil = 0,
		StartleUntil = 0,
		BurpedUntil = 0, -- os.clock(): HumanService.startle (a burp) froze them
		MarkHoldUntil = 0,
		WindupUntil = nil,
		WindupTarget = nil,
		Upright = nil,
		GiveUpSeconds = if snacker then Config.Snacker.GiveUpSeconds else Config.Human.GiveUpSeconds,
		Loop = post.Loop, -- snackers only
		LoopIndex = post.StartIndex,
		FlailBase = nil,
	})

	if snacker then
		-- The snack rides above the snacker's head, where a bird can snatch it.
		addHeldLoot({
			Id = post.Snack,
			Guard = post.Id,
			Holder = body,
			HoldOffset = CFrame.new(0, size.Y / 2 + 3.4, 0),
		})
	end
end

-- Public API ---------------------------------------------------------------

-- Decrees: every human's body at `bodyScale` of its made size, feet on the ground, and the head at `bodyScale *
-- headScale`. (1, 1) puts back exactly the made look. Reach is Config.Human's, which the decree scales itself.
function HumanService.setLook(bodyScale: number, headScale: number)
	for _, human in humans do
		local body, head = human.Body, human.Head
		local size = human.BaseSize * bodyScale
		local rise = human.GroundY + size.Y / 2 - body.Position.Y
		body.Size = size
		body.CFrame += Vector3.new(0, rise, 0)
		for _, key in { "Upright", "FlailBase" } do -- saved poses keep the new height
			if human[key] then
				human[key] += Vector3.new(0, rise, 0)
			end
		end
		human.HeadWeld.Enabled = false -- moving a welded head would drag the anchored body with it
		head.Size = human.BaseHead * bodyScale * headScale
		local made = bodyScale == 1 and headScale == 1 -- the stored offset, so no rounding builds up over matches
		head.CFrame = body.CFrame * (if made then human.BaseHeadOffset else CFrame.new(0, size.Y / 2 + head.Size.Y / 2 - human.HeadSink * bodyScale, 0))
		human.HeadWeld.Enabled = true
		human.HeadTop = human.BaseHeadTop * bodyScale -- reach follows the body only: a big head does not swing higher
		local headTop = head.Position.Y + head.Size.Y / 2 - (body.Position.Y + size.Y / 2)
		human.Bubble.StudsOffset = human.BaseBubble * bodyScale + Vector3.new(0, headTop - human.HeadTop, 0) -- above a big head
	end
end

-- A squawk pulls every nearby human toward the squawker for a few seconds.
-- A snack-power burp at `point`: every human inside `radius` (not in shelter) freezes for `seconds`; a swat
-- winding up is called off.
function HumanService.startle(point: Vector3, radius: number, seconds: number)
	for _, human in humans do
		if human.State ~= "Shelter" and (human.Body.Position - point).Magnitude <= radius then
			human.BurpedUntil = os.clock() + seconds
			cancelWindup(human) -- the chase itself (target, timer, Wanted link) carries on
		end
	end
end

function HumanService.onSquawk(player: Player)
	if raining then
		return -- nobody leaves the shelter for a bird
	end
	local root = getRoot(player)
	if not root then
		return
	end
	for _, human in humans do
		-- A squawk never distracts the human whose loot you are holding.
		local robbingHim = table.find(getGuardedCarriers(human.Id), player) ~= nil
		if not robbingHim and (root.Position - human.Body.Position).Magnitude <= Config.Human.SquawkRadius then
			setState(human, "Distracted", player)
		end
	end
end

-- A bird snatched the snack out of this human's hand. `kind`: the Config.Shouts line set (default "Robbed").
function HumanService.onRobbed(guardId: string, player: Player, kind: string?)
	if raining then
		return -- a sheltering snacker stays put
	end
	for _, human in humans do
		if human.Id == guardId and human.Loop then
			setState(human, "Shocked", player)
			human.FlailBase = human.Body.CFrame
			setMark(human, "!?")
			shout(human, kind or "Robbed")
		end
	end
end

-- Hats (HatService): every human's id, role (the post's Name) and head.
function HumanService.hatHeads(): { any }
	local list = {}
	for _, human in humans do
		table.insert(list, { Id = human.Id, Role = human.Body.Name, Head = human.Head })
	end
	return list
end

-- A bird took this human's hat (HatService): as for a snack taken from the hand, the thief gets the same heat, and
-- the human shouts, is startled (a snacker flails first) and chases the thief, who holds none of his food.
function HumanService.onHatTaken(humanId: string, player: Player)
	HeatService.add(player, Config.Heat.Gain.Snacker)
	if raining then
		return -- nobody leaves the shelter, not even for a hat
	end
	for _, human in humans do
		if human.Id == humanId then
			if human.Loop then
				setState(human, "Shocked", player)
				human.FlailBase = human.Body.CFrame
			else
				setState(human, "Chase", player)
				human.StartleUntil = os.clock() + startleFor(player)
			end
			human.HatThief = player
			setMark(human, "!?")
			shout(human, "Hat")
		end
	end
end

-- The nearest snacker (a human with a walking loop) within `radius` studs of `point`, flat: (id, body position), or nil.
function HumanService.snackerNear(point: Vector3, radius: number): (string?, Vector3?)
	local bestId, bestPosition, bestDistance = nil, nil, radius
	for _, human in humans do
		local position = human.Body.Position
		local distance = Vector2.new(position.X - point.X, position.Z - point.Z).Magnitude
		if human.Loop and human.State ~= "Shelter" and distance <= bestDistance then
			bestId, bestPosition, bestDistance = human.Id, position, distance
		end
	end
	return bestId, bestPosition
end

-- Rainstorm: every human runs to the nearest shelter (on) or walks back to their post (off).
function HumanService.setRaining(on: boolean)
	raining = on
	for index, human in humans do
		if on then
			local best, bestDistance = nil, math.huge
			for _, spot in shelters do
				local distance = (spot - human.Body.Position).Magnitude
				if distance < bestDistance then
					best, bestDistance = spot, distance
				end
			end
			if best then
				local angle = index * 2.4 -- spread out under the roof instead of stacking
				human.ShelterSpot = best + Vector3.new(math.cos(angle) * 2.5, 0, math.sin(angle) * 2)
				setState(human, "Shelter")
				setMark(human, "")
				shout(human, "Rain")
			end
		elseif human.State == "Shelter" then
			setState(human, "Return")
		end
	end
end

function HumanService.init(options)
	local layout = options.Layout
	shelters = layout.Shelters or shelters
	getGuardedCarriers = options.GetGuardedCarriers or getGuardedCarriers
	swat = options.Swat or swat
	addHeldLoot = options.AddHeldLoot or addHeldLoot

	for _, post in layout.HumanPosts do
		createHuman(post, layout.HumanFolder, layout.GroundY)
	end

	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, human in humans do
			Guard.run("Human step", stepHuman, human, dt, now)
		end
	end)
end

return HumanService
