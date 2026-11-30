--!nonstrict
-- Flock Heist prototype: flight controller and a minimal HUD.
--
-- Controls
--   Space / jump button   flap (hold to keep flapping). First flap takes off.
--   Move stick / WASD     steer, relative to the camera
--   Left Ctrl or C        dive
--   E                     grab or let go (the on-screen prompt)
--   F                     drop cargo
--   Q                     squawk (distracts humans)
--   U                     Upgrades panel (also a HUD button)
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

-- HUD ----------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistHud"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = false

local function makeLabel(name: string, size: UDim2, position: UDim2, anchor: Vector2): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = size
	label.Position = position
	label.AnchorPoint = anchor
	label.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
	label.BackgroundTransparency = 0.35
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Text = ""
	label.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingRight = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingBottom = UDim.new(0, 4)
	padding.Parent = label
	return label
end

local statusLabel = makeLabel("Status", UDim2.new(0, 420, 0, 34), UDim2.new(0.5, 0, 0, 8), Vector2.new(0.5, 0))
local toastLabel = makeLabel("Toast", UDim2.new(0, 520, 0, 38), UDim2.new(0.5, 0, 0, 50), Vector2.new(0.5, 0))
local orderLabel = makeLabel("Order", UDim2.new(0, 420, 0, 30), UDim2.new(0.5, 0, 0, 96), Vector2.new(0.5, 0))
orderLabel.TextColor3 = Color3.fromRGB(255, 220, 90)
orderLabel.Visible = false
toastLabel.Visible = false
local helpLabel = makeLabel("Help", UDim2.new(0, 700, 0, 30), UDim2.new(0.5, 0, 1, -44), Vector2.new(0.5, 1))
helpLabel.Text = "Space: flap   Ctrl/C: dive   E: grab   F: drop   Q: squawk   R: peck   L: lock nest   U: upgrades"

-- HUD arrows that point at a place in the world for a while:
-- red at your nest while it is raided, gold at a rare spawn.
local function makeArrow(name: string, color: Color3)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = UDim2.fromOffset(60, 60)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextScaled = true
	label.Text = ">"
	label.TextColor3 = color
	label.TextStrokeTransparency = 0
	label.Visible = false
	label.Parent = gui
	return { Label = label, Target = nil :: Vector3?, Until = 0 }
end
local raidArrow = makeArrow("RaidArrow", Color3.fromRGB(255, 90, 80))
local rareArrow = makeArrow("RareArrow", Color3.fromRGB(255, 210, 60))
local recoveryArrow = makeArrow("RecoveryArrow", Color3.fromRGB(255, 150, 40)) -- follows a part, not a point

-- Lock button: seals your nest for a while, then recharges. Shows the time left either way.
local lockButton = Instance.new("TextButton")
lockButton.Name = "LockButton"
lockButton.Size = UDim2.fromOffset(170, 44)
lockButton.Position = UDim2.new(1, -16, 1, -110)
lockButton.AnchorPoint = Vector2.new(1, 1)
lockButton.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
lockButton.BackgroundTransparency = 0.2
lockButton.Font = Enum.Font.GothamBold
lockButton.TextScaled = true
lockButton.TextColor3 = Color3.new(1, 1, 1)
lockButton.Text = "LOCK NEST [L]"
lockButton.Parent = gui
local lockCorner = Instance.new("UICorner")
lockCorner.CornerRadius = UDim.new(0, 8)
lockCorner.Parent = lockButton
lockButton.Activated:Connect(function()
	remotes:WaitForChild("LockNest"):FireServer()
end)

-- Upgrades: a button above Lock (or U) opens a panel to buy stat levels anywhere.
-- Costs and caps come from Config.Stats; the server checks every purchase again.
local function makeButton(name: string, text: string, size: UDim2, position: UDim2, anchor: Vector2, parent: Instance): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.Size = size
	button.Position = position
	button.AnchorPoint = anchor
	button.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
	button.BackgroundTransparency = 0.2
	button.Font = Enum.Font.GothamBold
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = text
	button.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button
	return button
end

local upgradesButton =
	makeButton("UpgradesButton", "UPGRADES [U]", UDim2.fromOffset(170, 44), UDim2.new(1, -16, 1, -162), Vector2.new(1, 1), gui)

local upgradePanel = Instance.new("Frame")
upgradePanel.Name = "UpgradePanel"
upgradePanel.Size = UDim2.fromOffset(460, 52 + 56 * #Config.Stats.Order)
upgradePanel.Position = UDim2.fromScale(0.5, 0.5)
upgradePanel.AnchorPoint = Vector2.new(0.5, 0.5)
upgradePanel.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
upgradePanel.BackgroundTransparency = 0.1
upgradePanel.Visible = false
upgradePanel.Parent = gui
local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 10)
panelCorner.Parent = upgradePanel

local panelTitle = Instance.new("TextLabel")
panelTitle.Size = UDim2.new(1, -60, 0, 36)
panelTitle.Position = UDim2.fromOffset(14, 8)
panelTitle.BackgroundTransparency = 1
panelTitle.Font = Enum.Font.GothamBlack
panelTitle.TextScaled = true
panelTitle.TextXAlignment = Enum.TextXAlignment.Left
panelTitle.TextColor3 = Color3.fromRGB(255, 220, 90)
panelTitle.Text = "Upgrades"
panelTitle.Parent = upgradePanel

local closeButton = makeButton("Close", "X", UDim2.fromOffset(36, 36), UDim2.new(1, -8, 0, 8), Vector2.new(1, 0), upgradePanel)
closeButton.Activated:Connect(function()
	upgradePanel.Visible = false
end)

local upgradeRows = {}
for index, stat in Config.Stats.Order do
	local def = Config.Stats[stat]
	local y = 52 + 56 * (index - 1)
	local info = Instance.new("TextLabel")
	info.Size = UDim2.new(1, -170, 0, 46)
	info.Position = UDim2.fromOffset(14, y)
	info.BackgroundTransparency = 1
	info.Font = Enum.Font.GothamBold
	info.TextScaled = true
	info.TextXAlignment = Enum.TextXAlignment.Left
	info.TextColor3 = Color3.new(1, 1, 1)
	info.Parent = upgradePanel
	local buy = makeButton("Buy" .. stat, "", UDim2.fromOffset(140, 42), UDim2.new(1, -14, 0, y + 2), Vector2.new(1, 0), upgradePanel)
	buy.BackgroundColor3 = Color3.fromRGB(60, 130, 70)
	buy.Activated:Connect(function()
		remotes:WaitForChild("BuyStat"):FireServer(stat)
	end)
	upgradeRows[stat] = { Info = info, Buy = buy, Def = def }
end

local function refreshUpgrades()
	for stat, row in upgradeRows do
		local level = statLevel(stat)
		row.Info.Text = string.format("%s  Lv %d/%d\n%s per level", row.Def.Label, level, row.Def.MaxLevel, row.Def.Effect)
		if level >= row.Def.MaxLevel then
			row.Buy.Text = "MAX"
			row.Buy.AutoButtonColor = false
		else
			row.Buy.Text = string.format("Buy %d", Config.statCost(stat, level))
			row.Buy.AutoButtonColor = true
		end
	end
end

local function toggleUpgrades()
	upgradePanel.Visible = not upgradePanel.Visible
	if upgradePanel.Visible then
		refreshUpgrades()
	end
end
upgradesButton.Activated:Connect(toggleUpgrades)

local staminaBack = Instance.new("Frame")
staminaBack.Name = "Stamina"
staminaBack.Size = UDim2.new(0, 260, 0, 12)
staminaBack.Position = UDim2.new(0.5, 0, 1, -24)
staminaBack.AnchorPoint = Vector2.new(0.5, 1)
staminaBack.BackgroundColor3 = Color3.fromRGB(20, 24, 32)
staminaBack.BackgroundTransparency = 0.35
staminaBack.BorderSizePixel = 0
staminaBack.Parent = gui

local staminaFill = Instance.new("Frame")
staminaFill.Name = "Fill"
staminaFill.Size = UDim2.fromScale(1, 1)
staminaFill.BackgroundColor3 = Color3.fromRGB(120, 220, 255)
staminaFill.BorderSizePixel = 0
staminaFill.Parent = staminaBack

gui.Parent = player:WaitForChild("PlayerGui")

local toastToken = 0
local function toast(text: string)
	toastToken += 1
	local token = toastToken
	toastLabel.Text = text
	toastLabel.Visible = true
	task.delay(3.5, function()
		if token == toastToken then
			toastLabel.Visible = false
		end
	end)
end

remotes:WaitForChild("Notify").OnClientEvent:Connect(toast)

local function updateHud()
	local stats = player:FindFirstChild("leaderstats")
	local crumbs = stats and stats:FindFirstChild("Crumbs")
	local carried = player:GetAttribute("Carrying")
	statusLabel.Text = string.format(
		"Crumbs %d   |   Lift %d   |   %s",
		if crumbs then crumbs.Value else 0,
		player:GetAttribute("Lift") or Config.Lift.Base,
		if carried then "Carrying " .. tostring(carried) else "Empty beak"
	)
	staminaFill.Size = UDim2.fromScale(math.clamp(bird.Stamina / staminaMax(), 0, 1), 1)
	if upgradePanel.Visible then
		refreshUpgrades()
	end
	staminaFill.BackgroundColor3 = if isDizzy() then Color3.fromRGB(255, 120, 110) else Color3.fromRGB(120, 220, 255)

	-- Order Up: the live order with a countdown, or who just filled it.
	local now = Workspace:GetServerTimeNow()

	-- Lock button state.
	local lockedFor = (player:GetAttribute("LockedUntil") or 0) - now
	local readyIn = (player:GetAttribute("LockReadyAt") or 0) - now
	if player:GetAttribute("LockOff") then
		lockButton.Text = "LOCK OFF" -- Pest Control or Golden Hour
		lockButton.TextColor3 = Color3.fromRGB(150, 150, 150)
	elseif lockedFor > 0 then
		lockButton.Text = string.format("LOCKED %ds", math.ceil(lockedFor))
		lockButton.TextColor3 = Color3.fromRGB(255, 200, 90)
	elseif readyIn > 0 then
		lockButton.Text = string.format("Recharging %ds", math.ceil(readyIn))
		lockButton.TextColor3 = Color3.fromRGB(150, 150, 150)
	else
		lockButton.Text = "LOCK NEST [L]"
		lockButton.TextColor3 = Color3.new(1, 1, 1)
	end
	local orderName = sharedFolder:GetAttribute("OrderLoot")
	local endsAt = sharedFolder:GetAttribute("OrderEndsAt")
	local filledAt = sharedFolder:GetAttribute("OrderFilledAt")
	if orderName and endsAt and now < endsAt then
		orderLabel.Text = string.format("ORDER UP: %s pays x%d - %ds", orderName, Config.Order.Multiplier, math.ceil(endsAt - now))
		orderLabel.Visible = true
	elseif filledAt and now - filledAt < Config.Order.FilledShowSeconds then
		orderLabel.Text = string.format("Order filled by %s!", tostring(sharedFolder:GetAttribute("OrderFilledBy")))
		orderLabel.Visible = true
	else
		orderLabel.Visible = false
	end
end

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
	if humanoid.Jump then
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

-- JumpRequest covers Space, the mobile jump button and gamepad A, and repeats while held.
UserInputService.JumpRequest:Connect(flap)

ContextActionService:BindAction("FlockDive", function(_name, inputState)
	bird.Diving = inputState == Enum.UserInputState.Begin
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonB)
ContextActionService:SetTitle("FlockDive", "Dive")

ContextActionService:BindAction("FlockDrop", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		remotes:WaitForChild("Drop"):FireServer()
	end
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.F, Enum.KeyCode.ButtonX)
ContextActionService:SetTitle("FlockDrop", "Drop")

ContextActionService:BindAction("FlockSquawk", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		remotes:WaitForChild("Squawk"):FireServer()
	end
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.Q, Enum.KeyCode.ButtonY)
ContextActionService:SetTitle("FlockSquawk", "Squawk")

-- Peck: the server judges the hit; this client only leans the bird back for the wind-up, then dashes it.
local function peck()
	local C = Config.Combat
	local root = bird.Root
	if not root or isDizzy() or (player:GetAttribute("PeckReadyAt") or 0) > Workspace:GetServerTimeNow() then
		return
	end
	remotes:WaitForChild("Peck"):FireServer()
	bird.WindupUntil = os.clock() + C.WindupSeconds
	task.delay(C.WindupSeconds, function()
		if not bird.Root or isDizzy() then
			return
		end
		if not bird.Flying then
			startFlying()
		end
		local look = bird.Root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		bird.DashDir = if flat.Magnitude > 0.01 then flat.Unit else bird.Facing
		bird.DashUntil = os.clock() + C.DashSeconds
		bird.LastFlap = os.clock() -- counts as airborne: no instant landing mid-dash
	end)
end

ContextActionService:BindAction("FlockPeck", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		peck()
	end
	return Enum.ContextActionResult.Pass
end, true, Enum.KeyCode.R, Enum.KeyCode.ButtonR1)
ContextActionService:SetTitle("FlockPeck", "Peck")

ContextActionService:BindAction("FlockLockNest", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		remotes:WaitForChild("LockNest"):FireServer()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.L) -- phones use the on-screen Lock button instead

ContextActionService:BindAction("FlockUpgrades", function(_name, inputState)
	if inputState == Enum.UserInputState.Begin then
		toggleUpgrades()
	end
	return Enum.ContextActionResult.Pass
end, false, Enum.KeyCode.U) -- phones use the on-screen Upgrades button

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

remotes:WaitForChild("RareSpawn").OnClientEvent:Connect(function(position: Vector3)
	rareArrow.Target = position
	rareArrow.Until = os.clock() + Config.Rare.ArrowSeconds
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
local revengeUntil: { [number]: number } = {} -- [raider UserId] = os.clock() the mark runs out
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
	text.Font = Enum.Font.GothamBlack
	text.TextColor3 = Color3.fromRGB(255, 60, 60)
	text.TextStrokeTransparency = 0
	text.Text = "REVENGE"
	text.Parent = marker
	marker.Parent = player.PlayerGui
	task.delay(seconds, function()
		marker:Destroy()
	end)
end)

-- Trophy prompts say why you can't raid that nest. Only a label: the server checks every grab itself.
local shownPrompts: { [ProximityPrompt]: string } = {} -- [prompt] = the server's own ActionText
local ProximityPromptService = game:GetService("ProximityPromptService")
ProximityPromptService.PromptShown:Connect(function(prompt)
	shownPrompts[prompt] = shownPrompts[prompt] or prompt.ActionText
end)
ProximityPromptService.PromptHidden:Connect(function(prompt)
	local original = shownPrompts[prompt]
	shownPrompts[prompt] = nil
	if original then
		prompt.ActionText = original
	end
end)

local function blockedReason(prompt: ProximityPrompt): string?
	local ownerId = prompt.Parent and prompt.Parent:GetAttribute("TrophyOwner")
	local owner = ownerId and ownerId ~= player.UserId and Players:GetPlayerByUserId(ownerId)
	if not owner then
		return nil
	end
	local left = math.ceil((player:GetAttribute(Config.raidCooldownAttribute(ownerId)) or 0) - Workspace:GetServerTimeNow())
	if left > 0 and (revengeUntil[ownerId] or 0) < os.clock() then
		return string.format("Raided recently: %d:%02d", left // 60, left % 60)
	end
	return nil
end

local function updatePrompts()
	for prompt, original in shownPrompts do
		prompt.ActionText = blockedReason(prompt) or original
	end
end

-- Points an arrow at its target: over it when on screen, at the screen edge when not.
local function updateArrow(arrow)
	local label = arrow.Label
	local camera = Workspace.CurrentCamera
	local part = arrow.Part
	local target = if part then (if part.Parent then part.Position else nil) else arrow.Target
	if not target or os.clock() > arrow.Until or not camera then
		label.Visible = false
		return
	end
	local viewport = camera.ViewportSize
	local point, onScreen = camera:WorldToViewportPoint(target)
	if onScreen then
		label.Position = UDim2.fromOffset(point.X, point.Y - 50)
		label.Rotation = 90 -- pointing down at it
	else
		local centre = viewport / 2
		local direction = Vector2.new(point.X, point.Y) - centre
		if point.Z < 0 then
			direction = -direction -- behind the camera: flip so the arrow points the right way
		end
		if direction.Magnitude < 1 then
			direction = Vector2.new(0, 1)
		end
		local edge = centre + direction.Unit * (math.min(viewport.X, viewport.Y) / 2 - 50)
		label.Position = UDim2.fromOffset(edge.X, edge.Y)
		label.Rotation = math.deg(math.atan2(direction.Y, direction.X))
	end
	label.Visible = true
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
	updateHud()
	updateFeel()
	updateArrow(raidArrow)
	updateArrow(rareArrow)
	updateArrow(recoveryArrow)
	updatePrompts()
end)

task.delay(25, function()
	helpLabel.Visible = false
end)
