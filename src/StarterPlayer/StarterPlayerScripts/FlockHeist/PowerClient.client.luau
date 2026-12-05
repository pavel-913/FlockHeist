--!nonstrict
-- PowerClient (snack powers): asks the server to eat the carried power food, and shows the power running.
--
--   Eat       phone: an Eat button beside Grab/Drop, only while carrying a power food (Config.Powers.ByFood).
--             PC: the F key (Config.Powers.EatKey), shown as a small keycap above the Grab key. The server checks
--             everything (PowerService.eat): alone on it, not stunned.
--   Ring      while a timed power runs: its icon and seconds left in a ring above the stamina arc.
--   Hint      the first Config.Powers.HintTimes carries of a power food this session: "Eat it for a power!" and the
--             guide's dashed ring on Eat (or the F keycap).
-- Movement effects (rocket, bubble) are FlightClient's; the server owns everything else.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local eatRemote = sharedFolder:WaitForChild("Remotes"):WaitForChild("Eat")

local P = Config.Powers
local H = Config.Hud
local C = UIStyle.Colors

-- Carried food name ("Chilli") -> its power entry.
local powerByName = {}
for food, def in P.ByFood do
	powerByName[Config.getLoot(food).Name] = def
end

local hud = player:WaitForChild("PlayerGui"):WaitForChild("FlockHeistHud")
local actions = hud:WaitForChild("Actions")
local squawk = actions:WaitForChild("Squawk")

-- Phone: the Eat button, in the HUD's action cluster so it scales with it.
local eat = UIStyle.roundButton({ Name = "Eat", Size = P.EatSize, AnchorPoint = Vector2.new(0.5, 0.5), Parent = actions })
eat.Face.BackgroundTransparency = 1 - H.ActionOpacity
UIStyle.iconView({ Icon = Config.Icons.Eat, Size = UDim2.fromScale(H.ActionIconShare, H.ActionIconShare), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = eat.Face })
eat.Button.Visible = false
eat.Button.Activated:Connect(function()
	eatRemote:FireServer()
end)

-- PC: a small display-only keycap above the Grab key.
local key = UIStyle.roundButton({ Name = "EatKey", Size = UIStyle.KeyRow.Size, AnchorPoint = Vector2.new(0.5, 0.5), Parent = hud })
key.Button.Interactable = false
key.Button.Visible = false
UIStyle.chipText({ Name = "Key", Text = P.EatKey, TextSize = UIStyle.Layout.KeyText, Size = UDim2.fromScale(1, 1), Parent = key.Face })
UIStyle.hudText({ Name = "Caption", Text = "Eat", TextSize = H.LabelText, Size = UDim2.fromOffset(UIStyle.KeyRow.Size, H.ActionLabelLift), Position = UDim2.new(0.5, 0, 0.5, UIStyle.KeyRow.Size / 2), AnchorPoint = Vector2.new(0.5, 0), Parent = key.Button })

UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode[P.EatKey] then
		eatRemote:FireServer()
	end
end)

-- The hint and its dashed ring, above the HUD.
local overlay = Instance.new("ScreenGui")
overlay.Name = "FlockHeistPowers"
overlay.ResetOnSpawn = false
overlay.IgnoreGuiInset = false
overlay.DisplayOrder = 4
overlay.Parent = player.PlayerGui
local dashed = UIStyle.dashedRing(overlay)
local hint = UIStyle.hudText({ Name = "Hint", Text = P.HintText, TextSize = H.LabelText, Size = UDim2.fromOffset(P.HintSize.X, P.HintSize.Y), AnchorPoint = Vector2.new(0.5, 1), Parent = overlay })
hint.Visible = false

-- The active-power ring, beside the stamina arc on the bird.
local ring = Instance.new("BillboardGui")
ring.Name = "PowerRing"
ring.Size = UDim2.fromOffset(P.RingSize, P.RingSize)
ring.StudsOffset = H.StaminaOffset + P.RingOffset
ring.AlwaysOnTop = false
ring.ResetOnSpawn = false
ring.Enabled = false
local ringFace = Instance.new("Frame")
ringFace.Size = UDim2.fromScale(1, 1)
ringFace.BackgroundTransparency = 1
ringFace.Parent = ring
local _, setRingIcon = UIStyle.iconView({ Size = UDim2.fromScale(P.RingIconShare, P.RingIconShare), Position = UDim2.fromScale(0.5, P.RingIconY), AnchorPoint = Vector2.new(0.5, 0.5), Parent = ringFace })
local seconds = UIStyle.hudText({ Name = "Seconds", Text = "", TextSize = H.LabelText, Size = UDim2.fromScale(1, 0.4), Position = UDim2.fromScale(0.5, 1), AnchorPoint = Vector2.new(0.5, 1), Parent = ringFace })
local setDots = UIStyle.dotRing(ringFace, H.RingDots, P.RingSize / 2, P.RingDot)
ring.Parent = player.PlayerGui

local hintsShown, lastCarried = 0, nil

RunService.RenderStepped:Connect(function()
	local carried = player:GetAttribute("Carrying")
	local food = carried and powerByName[carried]
	local can = food ~= nil and sharedFolder:GetAttribute("PowersOn") == true
	local touch = UIStyle.isTouch()

	-- Eat sits left of Squawk, a gap clear of it: left of Grab it overlapped Squawk, above Grab the standings and feed.
	eat.Button.Visible = touch and can
	eat.Button.Position = squawk.Position + UDim2.fromOffset(-(H.Squawk + P.EatSize) / 2 - H.Gap - 2 * H.ActionOutline, 0)
	local grabKey = hud:FindFirstChild("GrabKey")
	key.Button.Visible = not touch and can and grabKey ~= nil and grabKey.Visible
	if grabKey then
		key.Button.Position = grabKey.Position - UDim2.fromOffset(0, UIStyle.KeyRow.Size + H.ActionLabelLift)
	end

	-- A new carry of a power food counts towards the hint.
	if carried ~= lastCarried and can then
		hintsShown += 1
	end
	lastCarried = carried
	local target = if eat.Button.Visible then eat.Face elseif key.Button.Visible then key.Face else nil
	local hinting = can and hintsShown <= P.HintTimes and target ~= nil
	dashed(if hinting then target else nil)
	hint.Visible = hinting
	if hinting then
		local top = target.AbsolutePosition + Vector2.new(target.AbsoluteSize.X / 2, -P.HintLift)
		hint.Position = UDim2.fromOffset(top.X, top.Y)
	end

	-- The running power.
	local def = Config.powerDef(player:GetAttribute("Power"))
	local left = (player:GetAttribute("PowerEndsAt") or 0) - Workspace:GetServerTimeNow()
	local character = player.Character
	ring.Adornee = character and character:FindFirstChild("HumanoidRootPart")
	ring.Enabled = def ~= nil and left > 0 and ring.Adornee ~= nil
	if ring.Enabled then
		setRingIcon(def.Icon)
		seconds.Text = tostring(math.ceil(left))
		setDots(left / (player:GetAttribute("PowerSeconds") or left), def.Color)
	end
end)
