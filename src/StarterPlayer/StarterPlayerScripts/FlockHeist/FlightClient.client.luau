--!nonstrict
-- Flock Heist: flight controller, the action buttons, stamina ring, pointers and grab/drop.
-- (Score, Upgrades, Lock, toasts and the feed are HudClient's.) Buttons from UIStyle.
--
-- Controls (spec section 6), each also an on-screen button bottom right
--   Space / Flap button   flap (hold to keep flapping). First flap takes off.
--   Move stick / WASD     steer, relative to the camera
--   Left Ctrl / C / Dive  dive (hold)
--   E / Grab-Drop button  grab what is in reach, or drop what you carry (hold for a rival's trophy)
--   Q / Squawk            squawk (distracts humans)
--   R / Peck              peck
--
-- Model: once airborne the bird always glides (slow fall). Flaps add height and cost
-- stamina; diving trades height for speed. The server only sees the resulting motion,
-- because the client owns its own character.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local remotes = sharedFolder:WaitForChild("Remotes")
local F = Config.Flight

local player = Players.LocalPlayer

local bird = {
	Character = nil :: Model?,
	Humanoid = nil :: Humanoid?,
	Root = nil :: BasePart?,
	Mover = nil :: LinearVelocity?,
	Aligner = nil :: AlignOrientation?,
	Flying = false,
	Diving = false,
	Velocity = Vector3.zero,
	Facing = Vector3.new(0, 0, -1),
	Stamina = F.StaminaMax,
	LastFlap = 0,
	SpinUntil = 0, -- after a swat: tumbling, the aligner lets go until this time
	Wind = nil :: ParticleEmitter?,
	FovBoosted = false,
}

local baseFov = Workspace.CurrentCamera and Workspace.CurrentCamera.FieldOfView or 70

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local function refreshRayFilter()
	local ignore: { Instance } = {}
	if bird.Character then
		table.insert(ignore, bird.Character)
	end
	-- Cargo hangs right under the bird, so it must never count as ground.
	local world = Workspace:FindFirstChild("FlockHeist")
	local loot = world and world:FindFirstChild("Loot")
	if loot then
		table.insert(ignore, loot)
	end
	rayParams.FilterDescendantsInstances = ignore
end

local function isDizzy(): boolean
	return (player:GetAttribute("DizzyUntil") or 0) > Workspace:GetServerTimeNow()
end

local function carrySpeed(): number
	return player:GetAttribute("CarrySpeed") or 1
end

-- Stat ladder levels, set by the server's StatService.
local function statLevel(stat: string): number
	return player:GetAttribute(stat .. "Level") or 1
end

local function staminaMax(): number
	return F.StaminaMax + (statLevel("Stamina") - 1) * Config.Stats.Stamina.PerLevel
end

local function speedBonus(): number
	return 1 + (statLevel("Speed") - 1) * Config.Stats.Speed.PerLevel
end

-- HUD: pointers, action buttons, stamina ring, grab and drop ---------------
-- The information layer (score, Upgrades, Lock, toasts, feed, timer) is HudClient's.

local C = UIStyle.Colors
local S = UIStyle.Size
local touch = UIStyle.isTouch()

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistControls"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false
gui.DisplayOrder = 2 -- above Roblox's invisible move-stick touch area
UIStyle.attachScale(gui)

-- Pointers sit on a ring around the bird, never in the corners: red at your raided nest, orange at your
-- stolen trophy (the spec's threat and tracking pointers). Rare spawns are on the minimap and in a banner.
-- One pointer at a time, the stolen trophy first: the phone budget allows one.
local POINTER_RING = 120 -- layout points from the screen centre
local function makeArrow(name: string, color: Color3)
	local chip = UIStyle.chip({ Name = name, Size = UDim2.fromOffset(S.MinTouch, S.MinTouch), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui, Visible = false })
	local label = UIStyle.label({ Name = "Arrow", Text = "\u{25B6}", TextSize = UIStyle.TextSize.Heading, Color = color, Parent = chip })
	return { Label = chip, Arrow = label, Target = nil :: Vector3?, Until = 0 }
end
local raidArrow = makeArrow("RaidArrow", C.Red)
local recoveryArrow = makeArrow("RecoveryArrow", C.Amber) -- follows a part, not a point

-- Stamina ring beside the bird: 12 dots, hidden when full, red under 25%.
local RING_DOTS = 12
local staminaRing = Instance.new("BillboardGui")
staminaRing.Name = "StaminaRing"
staminaRing.Size = UDim2.fromOffset(40, 40)
staminaRing.StudsOffset = Vector3.new(2.6, 1.2, 0)
staminaRing.AlwaysOnTop = true
staminaRing.Enabled = false
local ringDots = {}
for index = 1, RING_DOTS do
	local angle = (index - 1) / RING_DOTS * 2 * math.pi
	local dot = Instance.new("Frame")
	dot.Size = UDim2.fromOffset(8, 8)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.Position = UDim2.new(0.5, math.sin(angle) * 14, 0.5, -math.cos(angle) * 14)
	dot.BorderSizePixel = 0
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(1, 0)
	round.Parent = dot
	local outline = Instance.new("UIStroke")
	outline.Color = C.Charcoal
	outline.Thickness = 1.5
	outline.Parent = dot
	dot.Parent = staminaRing
	ringDots[index] = dot
end
staminaRing.Parent = player:WaitForChild("PlayerGui")

gui.Parent = player:WaitForChild("PlayerGui")

-- Flight -------------------------------------------------------------------

local function startFlying()
	local root, humanoid = bird.Root, bird.Humanoid
	if not root or not humanoid or not bird.Mover or not bird.Aligner then
		return
	end
	bird.Flying = true
	local current = root.AssemblyLinearVelocity
	bird.Velocity = Vector3.new(current.X, 0, current.Z)
	humanoid.PlatformStand = true
	-- Physics state: the Humanoid stops applying its own forces, so only our movers fly the bird.
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- Space only flaps while airborne
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	bird.Mover.VectorVelocity = bird.Velocity
	bird.Mover.Enabled = true
	bird.Aligner.Enabled = true
	refreshRayFilter()
end

local function stopFlying()
	bird.Flying = false
	bird.Velocity = Vector3.zero
	if bird.Mover then
		bird.Mover.Enabled = false
	end
	if bird.Aligner then
		bird.Aligner.Enabled = false
	end
	local humanoid = bird.Humanoid
	if humanoid and humanoid.Health > 0 then
		humanoid.PlatformStand = false
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

local function flap()
	local root, humanoid = bird.Root, bird.Humanoid
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end
	local now = os.clock()
	if now - bird.LastFlap < F.FlapCooldown then
		return
	end
	if isDizzy() or bird.Stamina < F.FlapCost then
		return
	end
	bird.LastFlap = now
	bird.Stamina -= F.FlapCost
	Sfx.play("Flap", root)
	if not bird.Flying then
		startFlying()
	end
	-- Heavy cargo makes every flap weaker, so a barely-lifted cake climbs slowly.
	local power = F.FlapImpulse * (0.55 + 0.45 * carrySpeed())
	bird.Velocity = Vector3.new(bird.Velocity.X, power, bird.Velocity.Z)
end

local function step(dt: number)
	local root, humanoid = bird.Root, bird.Humanoid
	if not root or not humanoid or humanoid.Health <= 0 then
		return
	end

	if not bird.Flying then
		bird.Stamina = math.min(staminaMax(), bird.Stamina + F.StaminaRegenGround * dt)
		return
	end

	-- The default controller can knock us out of Physics; put it back every frame.
	if humanoid:GetState() ~= Enum.HumanoidStateType.Physics then
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end

	-- Hold to keep flapping: JumpRequest stops repeating in Physics, but Humanoid.Jump stays true while held.
	if humanoid.Jump or bird.FlapHeld then
		flap()
	end

	local mover, aligner = bird.Mover, bird.Aligner
	if not mover or not aligner then
		return
	end

	local dizzy = isDizzy()
	local diving = bird.Diving and not dizzy

	-- Steering: MoveDirection is stick/WASD already turned camera-relative by the default controls.
	-- (The new PlayerModule in StarterPlayer has no GetControls, so we do not require it.)
	local wish = if dizzy then Vector3.zero else humanoid.MoveDirection
	if wish.Magnitude > 1 then
		wish = wish.Unit
	end

	local topSpeed = (if diving then F.DiveSpeed else F.CruiseSpeed) * carrySpeed() * speedBonus()
	local horizontal = Vector3.new(bird.Velocity.X, 0, bird.Velocity.Z)
	horizontal = horizontal:Lerp(wish * topSpeed, 1 - math.exp(-F.Acceleration * dt))
	if os.clock() < (bird.DashUntil or 0) then
		horizontal = bird.DashDir * Config.Combat.DashSpeed -- the peck dash
	end

	local sink = if dizzy then F.DizzySinkSpeed elseif diving then F.DiveSinkSpeed else F.GlideSinkSpeed
	local vertical = math.max(bird.Velocity.Y - F.Gravity * dt, -sink)
	if root.Position.Y > F.MaxAltitude then
		vertical = math.min(vertical, 0)
	end

	bird.Velocity = Vector3.new(horizontal.X, vertical, horizontal.Z)
	mover.VectorVelocity = bird.Velocity

	if horizontal.Magnitude > 2 then
		bird.Facing = horizontal.Unit
	end
	local lean = math.rad(F.LeanDegrees) * math.clamp(horizontal.Magnitude / F.CruiseSpeed, 0, 1)
	if os.clock() < (bird.WindupUntil or 0) then
		lean = -math.rad(Config.Combat.WindupLeanDegrees) -- the peck tell: lean back
	end
	aligner.CFrame = CFrame.lookAt(Vector3.zero, bird.Facing) * CFrame.Angles(-lean, 0, 0)
	aligner.Enabled = os.clock() >= bird.SpinUntil -- free to tumble right after a swat

	bird.Stamina = math.min(staminaMax(), bird.Stamina + F.StaminaRegenGlide * dt)

	-- Land when sinking onto something solid.
	if vertical <= 0 and os.clock() - bird.LastFlap > 0.25 then
		local hit = Workspace:Raycast(root.Position, Vector3.new(0, -F.LandCheckDistance, 0), rayParams)
		if hit then
			stopFlying()
		end
	end
end

-- Character lifecycle ------------------------------------------------------

local function onCharacter(character: Model)
	bird.Flying = false
	bird.Velocity = Vector3.zero
	bird.Stamina = staminaMax()
	bird.Character = character

	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	bird.Humanoid = humanoid
	bird.Root = root
	-- No jumping: flight starts with a flap. Jump height 0 also hides Roblox's own jump button on phones,
	-- whose spot the Flap button takes.
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = 0
	staminaRing.Adornee = root

	local attachment = Instance.new("Attachment")
	attachment.Name = "FlightAttachment"
	attachment.Parent = root

	local mover = Instance.new("LinearVelocity")
	mover.Name = "FlightMover"
	mover.Attachment0 = attachment
	mover.RelativeTo = Enum.ActuatorRelativeTo.World
	mover.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	mover.MaxForce = 1e6
	mover.VectorVelocity = Vector3.zero
	mover.Enabled = false
	mover.Parent = root
	bird.Mover = mover

	local aligner = Instance.new("AlignOrientation")
	aligner.Name = "FlightAligner"
	aligner.Mode = Enum.OrientationAlignmentMode.OneAttachment
	aligner.Attachment0 = attachment
	aligner.MaxTorque = 1e6
	aligner.Responsiveness = F.TurnResponsiveness
	aligner.Enabled = false
	aligner.Parent = root
	bird.Aligner = aligner

	-- Faint wind streaks that trail behind at speed.
	local wind = Instance.new("ParticleEmitter")
	wind.Name = "Wind"
	wind.Rate = 30
	wind.Lifetime = NumberRange.new(0.25, 0.4)
	wind.Speed = NumberRange.new(0)
	wind.SpreadAngle = Vector2.new(180, 180)
	wind.Size = NumberSequence.new(0.12, 0)
	wind.Transparency = NumberSequence.new(0.6, 1)
	wind.LightEmission = 0.3
	wind.Enabled = false
	wind.Parent = attachment
	bird.Wind = wind
	bird.SpinUntil = 0

	refreshRayFilter()

	humanoid.Died:Connect(function()
		bird.Flying = false
		mover.Enabled = false
		aligner.Enabled = false
	end)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end

-- Input --------------------------------------------------------------------

-- JumpRequest covers Space and gamepad A; the Flap button sets FlapHeld while pressed.
UserInputService.JumpRequest:Connect(flap)

local function setDiving(on: boolean)
	bird.Diving = on
end

ContextActionService:BindAction("FlockDive", function(_name, inputState)
	setDiving(inputState == Enum.UserInputState.Begin)
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB)

local lastSquawk = 0
local function squawk()
	lastSquawk = os.clock()
	remotes:WaitForChild("Squawk"):FireServer()
end

ContextActionService:BindAction("FlockSquawk", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		squawk()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)

-- Peck: the server judges the hit; this client only leans the bird back for the wind-up, then dashes it.
local function peck()
	local Combat = Config.Combat
	local root = bird.Root
	if not root or isDizzy() or (player:GetAttribute("PeckReadyAt") or 0) > Workspace:GetServerTimeNow() then
		return
	end
	remotes:WaitForChild("Peck"):FireServer()
	bird.WindupUntil = os.clock() + Combat.WindupSeconds
	task.delay(Combat.WindupSeconds, function()
		if not bird.Root or isDizzy() then
			return
		end
		if not bird.Flying then
			startFlying()
		end
		local look = bird.Root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		bird.DashDir = if flat.Magnitude > 0.01 then flat.Unit else bird.Facing
		bird.DashUntil = os.clock() + Combat.DashSeconds
		bird.LastFlap = os.clock() -- counts as airborne: no instant landing mid-dash
	end)
end

ContextActionService:BindAction("FlockPeck", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		peck()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.R, Enum.KeyCode.ButtonR1)

-- Grab and drop ------------------------------------------------------------
-- The server's ProximityPrompts still decide what is in reach. Their own UI and keys are switched off
-- here (Custom style, no key code); the Grab button and E press whichever prompt is showing.
-- Food is instant. Someone else's trophy has the server's TrophyHoldSeconds hold; your own is instant.

local ProximityPromptService = game:GetService("ProximityPromptService")
local shownPrompt: ProximityPrompt? = nil
local holdStart: number? = nil
local holdInput: InputObject? = nil -- the touch or click holding the Grab button; its end ends the hold even off the button
local revengeUntil: { [number]: number } = {} -- [raider UserId] = os.clock() the mark runs out

local function adoptPrompt(prompt: ProximityPrompt)
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ClickablePrompt = false
	-- Keys nobody presses, so only the Grab button and E grab. Not Unknown: that is KeyCode.None, which a
	-- tap or click also has, so every tap on the screen would start a grab.
	prompt.KeyboardKeyCode = Enum.KeyCode.F15
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonL3
end
for _, descendant in Workspace:GetDescendants() do
	if descendant:IsA("ProximityPrompt") then
		adoptPrompt(descendant)
	end
end
Workspace.DescendantAdded:Connect(function(descendant)
	if descendant:IsA("ProximityPrompt") then
		adoptPrompt(descendant)
	end
end)
ProximityPromptService.PromptShown:Connect(function(prompt)
	shownPrompt = prompt
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	if prompt == shownPrompt then
		shownPrompt = nil
		holdStart = nil
	end
end)
ProximityPromptService.PromptTriggered:Connect(function()
	holdStart = nil
end)

-- Why this trophy can't be raided right now, if it can't (only a label: the server checks every grab).
local function blockedReason(prompt: ProximityPrompt): string?
	local ownerId = prompt.Parent and prompt.Parent:GetAttribute("TrophyOwner")
	local owner = ownerId and ownerId ~= player.UserId and Players:GetPlayerByUserId(ownerId)
	if not owner then
		return nil
	end
	local left = math.ceil((player:GetAttribute(Config.raidCooldownAttribute(ownerId)) or 0) - Workspace:GetServerTimeNow())
	if left > 0 and (revengeUntil[ownerId] or 0) < os.clock() then
		return string.format("%d:%02d", left // 60, left % 60)
	end
	return nil
end

local function grabPress()
	if player:GetAttribute("Carrying") then
		remotes:WaitForChild("Drop"):FireServer()
		return
	end
	local prompt = shownPrompt
	if not prompt or blockedReason(prompt) then
		return
	end
	if prompt.Parent and prompt.Parent:GetAttribute("TrophyOwner") == player.UserId then
		prompt.HoldDuration = 0 -- carrying your own trophy back is instant
	end
	prompt:InputHoldBegin()
	if prompt.HoldDuration <= 0 then
		prompt:InputHoldEnd()
	else
		holdStart = os.clock()
	end
end

local function grabRelease()
	if holdStart and shownPrompt then
		shownPrompt:InputHoldEnd()
	end
	holdStart = nil
	holdInput = nil
end

ContextActionService:BindAction("FlockGrab", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		grabPress()
	elseif inputState == Enum.UserInputState.End then
		grabRelease()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.E, Enum.KeyCode.ButtonX)

-- Action buttons (bottom right) ---------------------------------------------
-- Flap is the largest, in the corner. Dive to its left, Squawk above Dive, Peck left of Dive, and
-- Grab or Drop above Flap, always in that one spot. All clear of the move stick (bottom left).

local function isPress(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function actionButton(name: string, text: string, key: string, size: Vector2, right: number, bottom: number, color: string)
	return UIStyle.button({
		Name = name,
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = UDim2.new(1, -right, 1, -bottom),
		AnchorPoint = Vector2.new(1, 1),
		Text = text,
		Sub = if touch then nil else key,
		TextSize = UIStyle.TextSize.Label,
		Color = color,
		Parent = gui,
	})
end

local M, G, A, FL = S.Margin, S.Gap, S.Action, S.Flap
local flapButton = actionButton("Flap", "Flap", "Space", Vector2.new(FL, FL), M, M, "Yellow")
flapButton.Label.TextSize = UIStyle.TextSize.Heading
local diveButton = actionButton("Dive", "Dive", "Ctrl", Vector2.new(A, A), M + FL + G, M, "Cream")
local squawkButton = actionButton("Squawk", "Squawk", "Q", Vector2.new(A, A), M + FL + G, M + A + G, "Cream")
local peckButton = actionButton("Peck", "Peck", "R", Vector2.new(A, A), M + FL + G + A + G, M, "Cream")
local grabButton = actionButton("Grab", "Grab", "E", Vector2.new(FL, S.GrabHeight), M, M + FL + G, "Yellow")
grabButton.Button.Visible = false

-- Hold progress for a trophy grab, drawn across the Grab button's face.
local holdFill = Instance.new("Frame")
holdFill.Name = "HoldFill"
holdFill.BackgroundColor3 = C.Amber
holdFill.BorderSizePixel = 0
holdFill.Size = UDim2.fromScale(0, 1)
holdFill.ZIndex = 0
holdFill.Interactable = false
local holdCorner = Instance.new("UICorner")
holdCorner.CornerRadius = UDim.new(0, S.ButtonCorner)
holdCorner.Parent = holdFill
holdFill.Parent = grabButton.Face

flapButton.Button.InputBegan:Connect(function(input)
	if isPress(input) then
		bird.FlapHeld = true
		flap()
	end
end)
flapButton.Button.InputEnded:Connect(function(input)
	if isPress(input) then
		bird.FlapHeld = false
	end
end)
diveButton.Button.InputBegan:Connect(function(input)
	if isPress(input) then
		setDiving(true)
	end
end)
diveButton.Button.InputEnded:Connect(function(input)
	if isPress(input) then
		setDiving(false)
	end
end)
squawkButton.Button.Activated:Connect(squawk)
peckButton.Button.Activated:Connect(peck)
grabButton.Button.InputBegan:Connect(function(input)
	if isPress(input) then
		holdInput = input
		grabPress()
	end
end)
grabButton.Button.InputEnded:Connect(function(input)
	if isPress(input) then
		grabRelease()
	end
end)

local function updateControls()
	local now = Workspace:GetServerTimeNow()

	-- Grab or Drop: only when it can be used, always in the same spot.
	if holdInput and holdInput.UserInputState == Enum.UserInputState.End then
		grabRelease() -- the finger came up somewhere else
	end
	local carried = player:GetAttribute("Carrying")
	local prompt = shownPrompt
	if carried then
		grabButton.Button.Visible = true
		grabButton:setColor("Cream")
		grabButton:setText("Drop", if touch then tostring(carried) else "E  " .. tostring(carried))
		holdFill.Size = UDim2.fromScale(0, 1)
	elseif prompt and prompt.Parent then
		grabButton.Button.Visible = true
		local blocked = blockedReason(prompt)
		local isCargo = prompt.Parent:GetAttribute("Weight") ~= nil
		local verb = if isCargo then "Grab" else prompt.ActionText
		if blocked then
			grabButton:setColor("Grey")
			grabButton:setText("Wait", blocked)
		elseif holdStart then
			grabButton:setColor("Yellow")
			grabButton:setText("Hold", prompt.ObjectText)
			local fraction = math.clamp((os.clock() - holdStart) / math.max(prompt.HoldDuration, 0.01), 0, 1)
			holdFill.Size = UDim2.fromScale(fraction, 1)
		else
			grabButton:setColor("Yellow")
			grabButton:setText(verb, if touch then prompt.ObjectText else "E  " .. prompt.ObjectText)
			holdFill.Size = UDim2.fromScale(0, 1)
		end
	else
		grabButton.Button.Visible = false
	end

	-- Peck and Squawk show their cooldowns.
	local peckLeft = (player:GetAttribute("PeckReadyAt") or 0) - now
	if peckLeft > 0 then
		peckButton:setColor("Grey")
		peckButton:setText(string.format("%ds", math.ceil(peckLeft)), if touch then nil else "R")
	else
		peckButton:setColor("Cream")
		peckButton:setText("Peck", if touch then nil else "R")
	end
	local squawkLeft = lastSquawk + Config.Human.SquawkCooldown - os.clock()
	squawkButton:setColor(if squawkLeft > 0 then "Grey" else "Cream")

	-- Stamina ring: hidden when full, red under 25%.
	local fraction = math.clamp(bird.Stamina / staminaMax(), 0, 1)
	staminaRing.Enabled = fraction < 0.999 and bird.Root ~= nil
	local lit = math.ceil(fraction * RING_DOTS)
	local color = if fraction < 0.25 or isDizzy() then C.Red else C.Blue
	for index, dot in ringDots do
		dot.BackgroundColor3 = if index <= lit then color else C.Charcoal
	end
end

-- Swat knockback: thrown away from the human and upward, tumbling for a moment.
remotes:WaitForChild("Swatted").OnClientEvent:Connect(function(fromPosition: Vector3, scale: number?)
	local root = bird.Root
	if not root then
		return
	end
	if not bird.Flying then
		startFlying()
	end
	local K = Config.Knockback
	local away = Vector3.new(root.Position.X - fromPosition.X, 0, root.Position.Z - fromPosition.Z)
	away = if away.Magnitude > 0.1 then away.Unit else -root.CFrame.LookVector
	scale = scale or 1 -- a peck knocks back less than a human swat
	bird.Velocity = (away * K.Speed + Vector3.new(0, K.Up, 0)) * scale
	bird.LastFlap = os.clock() -- counts as airborne: no instant landing on the way up
	bird.SpinUntil = os.clock() + K.SpinSeconds
	if bird.Aligner then
		bird.Aligner.Enabled = false
	end
	root.AssemblyAngularVelocity = Vector3.new(0, K.SpinSpeed, 0)
end)

remotes:WaitForChild("RaidAlert").OnClientEvent:Connect(function(nestPosition: Vector3)
	raidArrow.Target = nestPosition
	raidArrow.Until = os.clock() + Config.Raid.AlertSeconds
end)

-- Recovery window: one of your trophies left your nest. Highlight it and point at it wherever it goes.
remotes:WaitForChild("TrophyTaken").OnClientEvent:Connect(function(part: BasePart, seconds: number)
	local glow = Instance.new("Highlight")
	glow.FillColor = Color3.fromRGB(255, 150, 40)
	glow.OutlineColor = Color3.fromRGB(255, 220, 120)
	glow.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop -- visible through buildings
	glow.Parent = part
	task.delay(seconds, function()
		glow:Destroy()
	end)
	recoveryArrow.Part = part
	recoveryArrow.Until = os.clock() + seconds
end)

-- Revenge mark: a red marker over the bird who raided you. It is made here, on your own client,
-- so only you see it.
remotes:WaitForChild("RevengeMark").OnClientEvent:Connect(function(raider: Player, seconds: number)
	revengeUntil[raider.UserId] = os.clock() + seconds
	local head = raider.Character and raider.Character:FindFirstChild("Head")
	if not head then
		return
	end
	local old = player.PlayerGui:FindFirstChild("Revenge_" .. raider.UserId)
	if old then
		old:Destroy()
	end
	local marker = Instance.new("BillboardGui")
	marker.Name = "Revenge_" .. raider.UserId
	marker.Adornee = head
	marker.Size = UDim2.fromOffset(140, 50)
	marker.StudsOffset = Vector3.new(0, 4, 0)
	marker.AlwaysOnTop = true
	local text = Instance.new("TextLabel")
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.TextScaled = true
	text.Font = UIStyle.Font
	text.TextColor3 = UIStyle.Colors.Red
	text.TextStrokeTransparency = 0
	text.Text = "REVENGE"
	text.Parent = marker
	marker.Parent = player.PlayerGui
	task.delay(seconds, function()
		marker:Destroy()
	end)
end)

-- Points a pointer chip at its target from a ring around the bird (the screen centre), never a corner.
local GuiService = game:GetService("GuiService")
local function updateArrow(arrow)
	local chip = arrow.Label
	local camera = Workspace.CurrentCamera
	local part = arrow.Part
	local target = if part then (if part.Parent then part.Position else nil) else arrow.Target
	if not target or os.clock() > arrow.Until or not camera then
		chip.Visible = false
		return
	end
	local viewport = camera.ViewportSize
	local point = camera:WorldToViewportPoint(target)
	local centre = viewport / 2
	local direction = Vector2.new(point.X, point.Y) - centre
	if point.Z < 0 then
		direction = -direction -- behind the camera: flip so the pointer points the right way
	end
	if direction.Magnitude < 1 then
		direction = Vector2.new(0, 1)
	end
	-- The gui sits below the top bar inset and is drawn at UIStyle's scale: convert pixels to layout points.
	local inset = GuiService:GetGuiInset()
	local scale = UIStyle.scaleFor(viewport)
	local middle = (centre - inset) / scale
	-- An ellipse that fits the screen: below the toast row, clear of the side columns.
	local rx = math.min(POINTER_RING * 1.4, middle.X - 250) -- 250: clear of the Lock button and the right-hand buttons
	local ry = math.min(POINTER_RING, middle.Y - 76)
	local unit = direction.Unit
	local at = middle + Vector2.new(unit.X * rx, unit.Y * ry)
	chip.Position = UDim2.fromOffset(at.X, at.Y)
	arrow.Arrow.Rotation = math.deg(math.atan2(direction.Y, direction.X))
	chip.Visible = true
end

-- Fizzing soda: a sideways shove while flying.
remotes:WaitForChild("Jolt").OnClientEvent:Connect(function(push: Vector3)
	if bird.Flying then
		bird.Velocity += push
	end
end)

-- Speed feel: a wider view while diving, and wind streaks when fast.
local function updateFeel()
	local camera = Workspace.CurrentCamera
	local root = bird.Root
	if not camera or not root then
		return
	end
	local feel = Config.Feel
	local boost = bird.Flying and bird.Diving and not isDizzy()
	if boost ~= bird.FovBoosted then
		bird.FovBoosted = boost
		local goal = baseFov + (if boost then feel.DiveFovBoost else 0)
		TweenService:Create(camera, TweenInfo.new(feel.FovTweenSeconds), { FieldOfView = goal }):Play()
	end
	if bird.Wind then
		bird.Wind.Enabled = bird.Flying and root.AssemblyLinearVelocity.Magnitude > feel.WindSpeed
	end
end

RunService.PreSimulation:Connect(step)
RunService.RenderStepped:Connect(function()
	updateControls()
	updateFeel()
	updateArrow(recoveryArrow)
	updateArrow(raidArrow)
	if recoveryArrow.Label.Visible then
		raidArrow.Label.Visible = false -- one pointer at a time
	end
end)
