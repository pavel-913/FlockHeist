--!nonstrict
-- GuideClient: the first-minute guide (docs/01 Design/UI Design Spec.md section 5). It runs only while
-- the server's Guide attribute is set on the player (DataService: until their first match ends) and a
-- match is running. Each step starts when the previous action is done, never on a timer:
--
--   1  "Steal food. Grow your flock!"   FlightClient points at the nearest food you can lift
--   2  "Tap Grab!"                      a dashed ring around the Grab button          (food in reach)
--   3  "Land on your nest!"             FlightClient's nest pointer shows while carrying (grabbed)
--   4  "Your food earns Crumbs!"        the income line turns yellow (HudClient)    (income starts)
--      chick mode: "Your chick is eating!", right after the bank
--   5  "Recruit a pigeon!"              a dashed ring around Upgrades, then around Lift's price
--                                                                                   (Lift is affordable)
--                                      WildPigeons growth: the hint only, no ring, right away
-- Done once Lift goes up. Dropping the food in step 3 goes back to step 1.
-- Chick mode runs its own steps instead (GuideStep 11 to 17, chickGuide below), made for the mid-heist start.
-- Each hint (toast and ring) shows Config.Guide.HintSeconds, then returns after HintReturnSeconds without the action.
--
-- Talks to the other scripts through local attributes on the player: GuideStep (the number) and
-- GuideText (HudClient shows it as a hint toast whenever no other toast needs the slot).

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))

local touch = UIStyle.isTouch()

local TEXT = {
	"Steal food. Grow your flock!",
	if touch then "Tap Grab!" else "Press E to grab!",
	"Land on your nest!",
	"Your food earns Crumbs!",
	"Recruit a pigeon!",
}

-- The dashed ring: its own ScreenGui above the HUD, in the same coordinates (both below the top bar).
local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistGuide"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 4 -- above the HUD (2) and the Upgrades panel (3)
gui.Parent = player:WaitForChild("PlayerGui")

local DASHES = 18
local dashes = {}
for index = 1, DASHES do
	local dash = Instance.new("Frame")
	dash.Name = "Dash" .. index
	dash.Size = UDim2.fromOffset(10, 4)
	dash.AnchorPoint = Vector2.new(0.5, 0.5)
	dash.BackgroundColor3 = UIStyle.Colors.Yellow
	dash.BorderSizePixel = 0
	dash.Interactable = false -- taps go through to the button it circles
	dash.Visible = false
	local outline = Instance.new("UIStroke")
	outline.Color = UIStyle.Colors.Charcoal
	outline.Thickness = 1.5
	outline.Parent = dash
	dash.Parent = gui
	dashes[index] = dash
end

-- Rings `target` with dashes on an ellipse just outside it, slowly turning. nil hides the ring.
local function ring(target: GuiObject?)
	local shown = target ~= nil and target.Visible and target.AbsoluteSize.X > 0
	local centre = if shown then target.AbsolutePosition + target.AbsoluteSize / 2 else Vector2.zero
	local radius = if shown then target.AbsoluteSize / 2 + Vector2.new(8, 8) else Vector2.zero
	local turn = os.clock() * 0.6
	for index, dash in dashes do
		dash.Visible = shown
		if shown then
			local angle = turn + (index - 1) / DASHES * 2 * math.pi
			dash.Position = UDim2.fromOffset(centre.X + math.cos(angle) * radius.X, centre.Y + math.sin(angle) * radius.Y)
			dash.Rotation = math.deg(angle) + 90 -- along the ring
		end
	end
end

-- Food in reach: a prompt on loot that is not a trophy.
local foodInReach = 0
ProximityPromptService.PromptShown:Connect(function(prompt)
	local part = prompt.Parent
	if part and part:GetAttribute("Weight") and not part:GetAttribute("TrophyOwner") then
		foodInReach += 1
	end
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	local part = prompt.Parent
	if part and part:GetAttribute("Weight") and not part:GetAttribute("TrophyOwner") then
		foodInReach = math.max(0, foodInReach - 1)
	end
end)

local function stat(name: string): number
	local stats = player:FindFirstChild("leaderstats")
	local value = stats and stats:FindFirstChild(name)
	return if value then value.Value else 0
end

local function liftLevel(): number
	return player:GetAttribute("LiftLevel") or 1
end

local step = 1
local scoreAtGrab = 0
local letGoAt = nil -- step 3: when the food left your hands; banking adds the score a moment later
local incomeSince = nil -- step 4: when the income started
local liftAtStart = nil -- step 5: the Lift level to beat
local finished = false
local hintStep, hintShownAt, hintHiddenAt = nil, nil, nil

local function show(number: number?, text: string?)
	if player:GetAttribute("GuideStep") ~= number then
		player:SetAttribute("GuideStep", number)
	end
	if player:GetAttribute("GuideText") ~= text then
		player:SetAttribute("GuideText", text)
	end
end

-- Every hint (its toast and its dashed ring) shows for Config.Guide.HintSeconds, then waits HintReturnSeconds
-- before showing again. Doing the expected action moves to a later step, whose hint starts fresh; falling back
-- to an earlier step (food out of reach, dropped) keeps the timer, so the hint does not nag.
local CHICK_STEP4 = "Your chick is eating!"
local function hint(number: number, override: string?): boolean
	local now = os.clock()
	if hintStep == nil or number > hintStep then
		hintShownAt, hintHiddenAt = now, nil
	end
	hintStep = number
	if hintHiddenAt and now - hintHiddenAt >= Config.Guide.HintReturnSeconds then
		hintShownAt, hintHiddenAt = now, nil
	elseif not hintHiddenAt and now - hintShownAt >= Config.Guide.HintSeconds then
		hintHiddenAt = now
	end
	local text = override or (if number == 4 and sharedFolder:GetAttribute("ChickMode") then CHICK_STEP4 else TEXT[number])
	show(number, if hintHiddenAt then nil else text)
	return hintHiddenAt == nil
end

-- The upgrade hint (old step 5, chick step 17): a dashed ring around Upgrades, then around Lift's price. Returns the
-- ring's target, and true once Lift went up.
local function upgradeHint(number: number): (GuiObject?, boolean)
	local hud = player.PlayerGui:FindFirstChild("FlockHeistHud")
	local level = liftLevel()
	liftAtStart = liftAtStart or level
	if level > liftAtStart then
		return nil, true
	elseif sharedFolder:GetAttribute("GrowthMode") == "WildPigeons" then
		hint(number, TEXT[5]) -- no shop: just the hint, no ring (wild pigeons are recruited by flying to them)
	elseif level < Config.Stats.Lift.MaxLevel and stat("Crumbs") >= Config.statCost("Lift", level) then
		local menu = player.PlayerGui:FindFirstChild("FlockHeistMenu")
		local panel = menu and menu:FindFirstChild("UpgradePanel")
		if not hint(number, TEXT[5]) then
			return nil, false
		elseif panel and panel.Visible then
			local tiles = panel:FindFirstChild("Tiles")
			return if tiles and tiles.Visible then tiles:FindFirstChild("BuyLift") else panel:FindFirstChild("Rows") and panel.Rows:FindFirstChild("BuyLift", true), false -- phone tiles or PC rows
		else
			return hud and hud:FindFirstChild("Upgrades", true), false -- inside the HUD's left column
		end
	else
		show(nil, nil) -- saving up for the first pigeon
	end
	return nil, false
end

-- Chick mode's guide (GuideStep 11 to 17), for the mid-heist start (FirstMinute). Each step starts with the action
-- before it; one toast at a time. SessionBanks (server) counts banks; AirStartAt and ControlAt are FlightClient's.
--   11 "Fly to your nest!" (nest pointer; "Hold to flap" and a ring on Flap if they sink without flapping)
--   12 "Land on the ring" (near the nest)   13 "Fattest chick wins!" (first bank)
--   14 "Steal more food" (food pin, Grab ring)   15 "Rivals can steal this!" (second bank)
--   16 "Steal from their plate!" (first time near a rival nest with a takeable item)   17 the upgrade hint
-- Not carrying in 11/12 (the fry dropped): the pin points at food and "Grab the fries!" shows.
local CHICK_TEXT = {
	[11] = "Fly to your nest!",
	[12] = "Land on the ring",
	[13] = "Fattest chick wins!",
	[14] = "Steal more food",
	[15] = "Rivals can steal this!",
	[16] = "Steal from their plate!",
}
local FLAP_TEXT = if touch then "Hold to flap" else "Hold Space"
local DROPPED_TEXT = "Grab the fries!"
local chickStep, chickSince = 11, os.clock()
local airStartSeen, flapHint = nil, false
local groundRay = RaycastParams.new()
groundRay.FilterType = Enum.RaycastFilterType.Include -- the park and terrain only: birds, loot and humans are not ground

-- Studs from the root down to whatever is below (math.huge: nothing within FlapHintHeight).
local function heightAbove(root: BasePart): number
	groundRay.FilterDescendantsInstances = { Workspace:FindFirstChild("Map") or Workspace.Terrain, Workspace.Terrain }
	local hit = Workspace:Raycast(root.Position, Vector3.new(0, -G.FlapHintHeight, 0), groundRay)
	return if hit then root.Position.Y - hit.Position.Y else math.huge
end
local rivalShownAt, rivalDone, upgradeDone = nil, false, false

local function setChickStep(number: number)
	chickStep, chickSince = number, os.clock()
end

local function ownNestTop(): Vector3?
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		if nest:GetAttribute("OwnerId") == player.UserId then
			return nest.Position + Vector3.new(0, nest.Size.Y / 2, 0)
		end
	end
	return nil
end

-- Near a rival's nest that holds an item this bird could take now (no shield or lock, light enough).
local function rivalPlateNear(root: BasePart): boolean
	local world = Workspace:FindFirstChild("FlockHeist")
	local loot = world and world:FindFirstChild("Loot")
	local now = Workspace:GetServerTimeNow()
	local lift = player:GetAttribute("Lift") or Config.Lift.Base
	for _, nest in CollectionService:GetTagged("FlockHeistNest") do
		local owner = nest:GetAttribute("OwnerId")
		local top = nest.Position + Vector3.new(0, nest.Size.Y / 2, 0)
		local open = (nest:GetAttribute("JoinShieldUntil") or 0) <= now and (nest:GetAttribute("RaidShieldUntil") or 0) <= now and (nest:GetAttribute("LockedUntil") or 0) <= now
		if loot and owner and owner ~= player.UserId and open and (root.Position - top).Magnitude <= Config.Guide.RivalNestDistance then
			for _, part in loot:GetChildren() do
				if part:GetAttribute("TrophyOwner") == owner and (part:GetAttribute("Weight") or math.huge) <= lift and (part.Position - top).Magnitude <= Config.Raid.NestRadius then
					return true
				end
			end
		end
	end
	return false
end

-- One frame of the chick guide. Returns the dashed ring's target and whether the food pin shows.
local function chickGuide(): (GuiObject?, boolean)
	local G = Config.Guide
	local now = os.clock()
	local hud = player.PlayerGui:FindFirstChild("FlockHeistHud")
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local carrying = player:GetAttribute("Carrying") ~= nil
	local banks = player:GetAttribute("SessionBanks") or 0
	if not root then
		show(nil, nil)
		return nil, false
	end

	if chickStep <= 12 then
		if banks >= 1 then
			setChickStep(13)
		elseif not carrying then
			if foodInReach > 0 and hint(11, TEXT[2]) then
				return hud and hud:FindFirstChild("Grab", true), true
			end
			hint(11, DROPPED_TEXT)
			return nil, true
		else
			local startAt = player:GetAttribute("AirStartAt")
			if startAt ~= airStartSeen then
				airStartSeen, flapHint = startAt, false
			end
			local flapped = (player:GetAttribute("ControlAt") or 0) > (startAt or math.huge)
			if startAt and not flapped and heightAbove(root) < G.FlapHintHeight then -- sinking low without a flap
				flapHint = true
			end
			if flapHint and not flapped then
				show(11, FLAP_TEXT)
				return hud and hud:FindFirstChild("Flap", true), false
			end
			local top = ownNestTop()
			if top and (root.Position - top).Magnitude <= G.NestNearDistance then
				chickStep = 12 -- stays once reached: no flicker at the edge
			end
			hint(chickStep, CHICK_TEXT[chickStep])
			return nil, false
		end
	end
	if chickStep == 13 then
		hint(13, CHICK_TEXT[13])
		if now - chickSince >= G.HintSeconds then
			setChickStep(14)
		end
	elseif chickStep == 14 then
		if banks >= 2 then
			setChickStep(15)
		else
			local ring = hint(14, CHICK_TEXT[14]) and not carrying and foodInReach > 0
			return if ring and hud then hud:FindFirstChild("Grab", true) else nil, not carrying
		end
	elseif chickStep == 15 then
		hint(15, CHICK_TEXT[15])
		if now - chickSince >= G.HintSeconds then
			setChickStep(16)
		end
	else
		-- 16 and 17 wait for their first time, in either order; the rival hint shows its full time first.
		if not rivalDone and not rivalShownAt and rivalPlateNear(root) then
			rivalShownAt = now
		end
		if rivalShownAt and not rivalDone then
			show(16, CHICK_TEXT[16])
			rivalDone = now - rivalShownAt >= G.HintSeconds
			return nil, false
		end
		if not upgradeDone then
			local target, done = upgradeHint(17)
			upgradeDone = done
			return target, false
		end
		show(nil, nil)
		if rivalDone then
			finished = true
		end
	end
	return nil, false
end

RunService.RenderStepped:Connect(function()
	local active = player:GetAttribute("Guide") == true and sharedFolder:GetAttribute("MatchState") == "Running" and not finished and not player:GetAttribute("InMenu") -- not over the menu
	if not active then
		show(nil, nil)
		ring(nil)
		player:SetAttribute("GuidePin", nil)
		hintStep = nil
		if player:GetAttribute("Guide") ~= true then
			step, finished = 1, false -- a later first match (Studio tests) starts again from the top
			setChickStep(11)
			rivalShownAt, rivalDone, upgradeDone, liftAtStart = nil, false, false, nil
		end
		return
	end

	local controls = player.PlayerGui:FindFirstChild("FlockHeistHud") -- the touch buttons live in the HUD root
	local carrying = player:GetAttribute("Carrying") ~= nil
	local target = nil

	if sharedFolder:GetAttribute("ChickMode") then
		local pin
		target, pin = chickGuide()
		player:SetAttribute("GuidePin", pin or nil) -- FlightClient pins the nearest food it can lift
		ring(target)
		return
	end

	if step == 1 then
		hint(1)
		if carrying then
			step, scoreAtGrab = 3, stat("Score") -- already carrying something (a raided trophy, too): take it home
		elseif foodInReach > 0 then
			step = 2
		end
	elseif step == 2 then
		if hint(2) then
			target = controls and controls:FindFirstChild("Grab", true) -- inside the action cluster
		end
		if carrying then
			step, scoreAtGrab = 3, stat("Score")
		elseif foodInReach == 0 then
			step = 1
		end
	elseif step == 3 then
		hint(3)
		if carrying then
			letGoAt = nil
		else
			letGoAt = letGoAt or os.clock()
			if stat("Score") > scoreAtGrab or (player:GetAttribute("PlateCount") or 0) > 0 then -- chick mode: banked food waits on the plate
				step, letGoAt = 4, nil -- banked
			elseif os.clock() - letGoAt > 1 then
				step, letGoAt = 1, nil -- dropped on the way: find food again
			end
		end
	elseif step == 4 then
		-- Chick mode has no income: the bank itself starts step 4 (the first bank is eaten at once).
		if sharedFolder:GetAttribute("ChickMode") or (player:GetAttribute("Income") or 0) > 0 then
			incomeSince = incomeSince or os.clock()
			hint(4)
			if os.clock() - incomeSince > Config.Guide.IncomeStepSeconds then
				step = 5
			end
		else
			show(nil, nil) -- waiting for the trophy's first income tick
		end
	elseif step == 5 then
		local done
		target, done = upgradeHint(5)
		finished = done
	end
	player:SetAttribute("GuidePin", step == 1 or nil)
	ring(target)
end)
