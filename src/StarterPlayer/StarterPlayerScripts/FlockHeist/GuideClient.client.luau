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
-- Each hint (toast and ring) shows Config.Guide.HintSeconds, then returns after HintReturnSeconds without the action.
--
-- Talks to the other scripts through local attributes on the player: GuideStep (the number) and
-- GuideText (HudClient shows it as a hint toast whenever no other toast needs the slot).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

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
local function hint(number: number): boolean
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
	local text = if number == 4 and sharedFolder:GetAttribute("ChickMode") then CHICK_STEP4 else TEXT[number]
	show(number, if hintHiddenAt then nil else text)
	return hintHiddenAt == nil
end

RunService.RenderStepped:Connect(function()
	local active = player:GetAttribute("Guide") == true and sharedFolder:GetAttribute("MatchState") == "Running" and not finished and not player:GetAttribute("InMenu") -- not over the menu
	if not active then
		show(nil, nil)
		ring(nil)
		hintStep = nil
		if player:GetAttribute("Guide") ~= true then
			step, finished = 1, false -- a later first match (Studio tests) starts again from the top
		end
		return
	end

	local controls = player.PlayerGui:FindFirstChild("FlockHeistHud") -- the touch buttons live in the HUD root
	local hud = player.PlayerGui:FindFirstChild("FlockHeistHud")
	local carrying = player:GetAttribute("Carrying") ~= nil
	local target = nil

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
		local level = liftLevel()
		liftAtStart = liftAtStart or level
		if level > liftAtStart then
			finished = true
		elseif sharedFolder:GetAttribute("GrowthMode") == "WildPigeons" then
			hint(5) -- no shop: just the hint, no ring (wild pigeons are recruited by flying to them)
		elseif level < Config.Stats.Lift.MaxLevel and stat("Crumbs") >= Config.statCost("Lift", level) then
			local menu = player.PlayerGui:FindFirstChild("FlockHeistMenu")
			local panel = menu and menu:FindFirstChild("UpgradePanel")
			if not hint(5) then
				target = nil
			elseif panel and panel.Visible then
				local tiles = panel:FindFirstChild("Tiles")
				target = if tiles and tiles.Visible then tiles:FindFirstChild("BuyLift") else panel:FindFirstChild("Rows") and panel.Rows:FindFirstChild("BuyLift", true) -- phone tiles or PC rows
			else
				target = hud and hud:FindFirstChild("Upgrades", true) -- inside the HUD's left column
			end
		else
			show(nil, nil) -- saving up for the first pigeon
		end
	end
	ring(target)
end)
