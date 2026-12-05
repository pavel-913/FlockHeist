--!nonstrict
-- SettingsClient: the player's settings (Config.Settings). Looks and sound only, on this screen only.
--
--   Panel    chunky menu style (UIStyle.SettingsPanel): one row per setting and Show tips again, scrolling when the
--            screen is short. Opened by firing the Open BindableEvent in the FlockHeistSettings ScreenGui (MenuClient's
--            hub button, MatchClient's results button, HudClient's standings pop-up).
--   Apply    a change applies here at once, then goes to the server on the Menu remote ("Setting", key, value); the
--            server checks and saves it (ProgressService); sends wait Config.Settings.SendDelaySeconds and carry the
--            latest value. The saved values arrive with the first Progress push (a tap made before it wins).
--            Music: every looped Sound parented straight to SoundService (MusicClient's tracks, Golden Hour) joins a Music
--            SoundGroup; every other Sound joins a Sounds group. Look speed and invert: after Roblox's camera turns,
--            the turn it made this frame is scaled (and its up-down flipped). Detail and Feed: attributes on the
--            LocalPlayer, set on this client only, read by Config.lowDetail (PerformanceClient) and HudClient.
--   Off      Config.Settings.Enabled false: nothing is built and nothing changes (every default is the old game).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local remotes = sharedFolder:WaitForChild("Remotes")
local menuRemote = remotes:WaitForChild("Menu")

local S = Config.Settings
if not S.Enabled then
	return
end
local P = UIStyle.SettingsPanel
local K = UIStyle.Kit
local KC = K.Colors

-- Current values ----------------------------------------------------------------

local current = {}
for _, def in S.List do
	current[def.Key] = def.Default
end
local loaded = false -- the saved values came (first Progress push); later pushes never undo a tap made since

local function stepValue(key: string): number
	return Config.settingDef(key).Steps[current[key]]
end

-- Sound groups: Music for looped sounds straight under SoundService (music tracks loop; Sfx never does, even
-- when it plays a banner or tick under SoundService), Sounds for the rest.
local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "FlockHeistMusic"
musicGroup.Parent = SoundService
local soundGroup = Instance.new("SoundGroup")
soundGroup.Name = "FlockHeistSounds"
soundGroup.Parent = SoundService

local function group(item: Instance)
	if item:IsA("Sound") and item.SoundGroup == nil then
		item.SoundGroup = if item.Parent == SoundService and item.Looped then musicGroup else soundGroup
	end
end
for _, root in { Workspace, SoundService, player:WaitForChild("PlayerGui") } do
	for _, item in root:GetDescendants() do
		group(item)
	end
	root.DescendantAdded:Connect(group)
end

local function apply()
	musicGroup.Volume = stepValue("Music")
	soundGroup.Volume = stepValue("Sound")
	player:SetAttribute(S.DetailAttribute, if current.Detail == "Auto" then nil else current.Detail)
	player:SetAttribute(S.FeedAttribute, if current.Feed then nil else true)
end
apply()

local redraw = function() end -- the panel, once built (below)

-- Sends wait SendDelaySeconds and carry the latest value of each key, so held taps stay under the Menu rate
-- limit and the last value is always the one saved. Before the profile has loaded, a tap is kept and sent after.
local dirty: { [string]: boolean } = {} -- changed here, not sent yet
local sending = false
local function flush()
	sending = false
	if not loaded then
		return -- the load below sends them
	end
	for key in dirty do
		menuRemote:FireServer("Setting", key, current[key])
	end
	table.clear(dirty)
end

local function set(key: string, value: any)
	if current[key] == value or not Config.settingValid(key, value) then
		return
	end
	current[key] = value
	apply()
	redraw()
	dirty[key] = true
	if not sending then
		sending = true
		task.delay(S.SendDelaySeconds, flush)
	end
end

remotes:WaitForChild("Progress").OnClientEvent:Connect(function(data)
	if loaded or type(data) ~= "table" then
		return
	end
	loaded = true
	for _, def in S.List do
		if not dirty[def.Key] then -- a tap made while loading wins
			current[def.Key] = Config.setting(data.Settings, def.Key)
		end
	end
	apply()
	redraw()
	flush()
end)
menuRemote:FireServer("State") -- a push now, in case the first one came before this script listened

-- Look speed and invert ---------------------------------------------------------
-- Roblox's camera reads its next turn from the camera's own look, so changing the look here sticks.

local lastLook: Vector3? = nil
local lastSubject: Instance? = nil
local function angles(look: Vector3): (number, number)
	return math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
end
-- Camera + 1: after Roblox's camera; FlightClient's crosshair (FlockLookMouse) reads it at Camera + 2.
RunService:BindToRenderStep("FlockHeistLookSettings", Enum.RenderPriority.Camera.Value + 1, function()
	local camera = Workspace.CurrentCamera
	local speed = stepValue("Sensitivity")
	if not camera or camera.CameraType ~= Enum.CameraType.Custom or (speed == 1 and not current.InvertLook) then
		lastLook = nil -- the default: Roblox's camera alone, exactly as before
		return
	end
	if camera.CameraSubject ~= lastSubject then -- a new body (respawn): a reset, not a turn
		lastSubject = camera.CameraSubject
		lastLook = nil
	end
	local frame = camera.CFrame
	local look = frame.LookVector
	if lastLook then
		local yaw0, pitch0 = angles(lastLook)
		local yaw1, pitch1 = angles(look)
		local turn = (yaw1 - yaw0 + math.pi) % (2 * math.pi) - math.pi
		local tilt = pitch1 - pitch0
		if math.abs(turn) + math.abs(tilt) < S.LookResetRadians then
			local yaw = yaw0 + turn * speed
			local pitch = math.clamp(pitch0 + tilt * speed * (if current.InvertLook then -1 else 1), -S.LookMaxPitchRadians, S.LookMaxPitchRadians)
			-- Turn the whole camera about the focus, so any offset Roblox's camera added (shoulder, spring) stays.
			local pivot = CFrame.new(camera.Focus.Position)
			local before = pivot * CFrame.fromEulerAnglesYXZ(pitch1, yaw1, 0)
			local after = pivot * CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)
			camera.CFrame = after * before:ToObjectSpace(frame)
			look = camera.CFrame.LookVector
		end
	end
	lastLook = look
end)

-- The panel ---------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "FlockHeistSettings"
gui.ResetOnSpawn = false
gui.DisplayOrder = P.DisplayOrder
gui.Enabled = false
gui.Parent = player:WaitForChild("PlayerGui")
UIStyle.attachScale(gui, UIStyle.menuScaleFor)

local dim = Instance.new("TextButton") -- takes the taps behind the panel; a tap outside closes it
dim.Name = "Dim"
dim.Text = ""
dim.AutoButtonColor = false
dim.BackgroundColor3 = Color3.new(0, 0, 0)
dim.BackgroundTransparency = P.Dim
dim.Size = UDim2.fromScale(P.DimScale, P.DimScale) -- past every edge at any UIScale
dim.Position = UDim2.fromScale(0.5, 0.5)
dim.AnchorPoint = Vector2.new(0.5, 0.5)
dim.Parent = gui
dim.Activated:Connect(function()
	gui.Enabled = false
end)

-- As tall as the safe area allows, at most P.Height: on a short phone the list scrolls.
local panel = UIStyle.slice({ Name = "Panel", Piece = "Panel", SliceScale = K.SliceScale.Panel, Size = UDim2.new(0, P.Width, 1, -2 * P.Pad), Position = UDim2.fromScale(0.5, 0.5), AnchorPoint = Vector2.new(0.5, 0.5), Parent = gui })
panel.Active = true -- taps on the panel do not reach the dim
local tallest = Instance.new("UISizeConstraint")
tallest.MaxSize = Vector2.new(P.Width, P.Height)
tallest.Parent = panel
UIStyle.kitText({ Name = "Title", Text = S.Title, TextSize = K.Text.Title, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(1, -(2 * P.Pad + P.Close), 0, P.TitleHeight), Position = UDim2.fromOffset(P.Pad, P.Pad), Parent = panel })
local close = UIStyle.slice({ Name = "Close", Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(P.Close, P.Close), Position = UDim2.new(1, -P.Pad, 0, P.Pad / 2), AnchorPoint = Vector2.new(1, 0), Parent = panel })
UIStyle.icon({ Image = UIStyle.Icons.Close, Size = UDim2.fromOffset(P.CloseGlyph, P.CloseGlyph), Position = UDim2.new(0.5, 0, 0.5, -UIStyle.Lobby.LipShift), AnchorPoint = Vector2.new(0.5, 0.5), Parent = close })
close.Activated:Connect(function()
	gui.Enabled = false
end)

local top = P.Pad + math.max(P.TitleHeight, P.Close - P.Pad / 2) + P.Gap
local list = Instance.new("ScrollingFrame")
list.Name = "List"
list.BackgroundTransparency = 1
list.BorderSizePixel = 0
list.ScrollBarThickness = P.ScrollBar
list.ScrollBarImageColor3 = KC.Outline
list.AutomaticCanvasSize = Enum.AutomaticSize.Y
list.CanvasSize = UDim2.new()
list.Position = UDim2.fromOffset(P.Pad, top)
list.Size = UDim2.new(1, -2 * P.Pad, 1, -(top + P.Pad))
list.Parent = panel
local layout = Instance.new("UIListLayout")
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Padding = UDim.new(0, P.RowGap)
layout.Parent = list

-- A chunky button: yellow when `lit`, else navy. Returns the button and its label.
local function chunky(parent: Instance, name: string, width: number, x: number): (ImageButton, TextLabel)
	local button = UIStyle.slice({ Name = name, Piece = "Navy", Button = true, SliceScale = K.SliceScale.Button, Size = UDim2.fromOffset(width, P.Button), Position = UDim2.new(1, -x, 0.5, 0), AnchorPoint = Vector2.new(1, 0.5), Parent = parent })
	local label = UIStyle.kitText({ Name = "Label", TextSize = K.Text.Button, Size = UDim2.new(1, 0, 1, -2 * UIStyle.Lobby.LipShift), Parent = button })
	return button, label
end
local function light(button: ImageButton, label: TextLabel, lit: boolean)
	UIStyle.setPiece(button, if lit then "Yellow" else "Navy")
	label.TextColor3 = if lit then KC.OnButton else UIStyle.Colors.White
	local stroke = label:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Enabled = not lit
	end
end

local redraws = {} -- one per row: redraws it from `current`
local function row(order: number, text: string): Frame
	local frame = Instance.new("Frame")
	frame.Name = "Row" .. order
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.new(1, -P.ScrollBar, 0, P.RowHeight)
	frame.LayoutOrder = order
	frame.Parent = list
	UIStyle.kitText({ Name = "Label", Text = text, TextSize = K.Text.Button, XAlign = Enum.TextXAlignment.Left, Size = UDim2.new(0, P.LabelWidth, 1, 0), Parent = frame })
	return frame
end

for order, def in S.List do
	local frame = row(order, def.Label)
	if def.Kind == "Steps" then
		local count = #def.Steps
		local plus, plusLabel = chunky(frame, "Plus", P.Button, 0)
		plusLabel.Text = S.PlusText
		local pipsWidth = P.Width - 2 * P.Pad - P.ScrollBar - P.LabelWidth - 2 * P.Button - 3 * P.Gap
		local pipWidth = (pipsWidth - (count - 1) * P.Gap) / count
		local pips = {}
		for index = 1, count do
			local pip = Instance.new("Frame")
			pip.Name = "Pip" .. index
			pip.BorderSizePixel = 0
			pip.Size = UDim2.fromOffset(pipWidth, P.PipHeight)
			pip.Position = UDim2.new(1, -(P.Button + P.Gap + (count - index) * (pipWidth + P.Gap)), 0.5, 0)
			pip.AnchorPoint = Vector2.new(1, 0.5)
			pip.Parent = frame
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = pip
			pips[index] = pip
		end
		local minus, minusLabel = chunky(frame, "Minus", P.Button, P.Button + 2 * P.Gap + pipsWidth)
		minusLabel.Text = S.MinusText
		minus.Activated:Connect(function()
			set(def.Key, math.max(1, current[def.Key] - 1))
		end)
		plus.Activated:Connect(function()
			set(def.Key, math.min(count, current[def.Key] + 1))
		end)
		redraws[def.Key] = function()
			for index, pip in pips do
				pip.BackgroundColor3 = if index <= current[def.Key] then P.PipOn else P.PipOff
			end
		end
	elseif def.Kind == "Toggle" then
		local button, label = chunky(frame, "Toggle", P.ToggleWidth, 0)
		button.Activated:Connect(function()
			set(def.Key, not current[def.Key])
		end)
		redraws[def.Key] = function()
			label.Text = if current[def.Key] then S.OnText else S.OffText
			light(button, label, current[def.Key])
		end
	else -- Choice: one button per option, the chosen one yellow
		local buttons = {}
		for index, option in def.Options do
			local x = (#def.Options - index) * (P.ChoiceWidth + P.Gap)
			local button, label = chunky(frame, option, P.ChoiceWidth, x)
			label.Text = option
			button.Activated:Connect(function()
				set(def.Key, option)
			end)
			buttons[option] = { button, label }
		end
		redraws[def.Key] = function()
			for option, pair in buttons do
				light(pair[1], pair[2], current[def.Key] == option)
			end
		end
	end
end

-- Show tips again: turns the tips back on (the Guide attribute) for this match, or the next one.
local tipsRow = row(#S.List + 1, "")
local tips, tipsLabel = chunky(tipsRow, "ShowTips", P.Width - 2 * P.Pad - P.ScrollBar, 0)
tips.AnchorPoint = Vector2.new(0, 0.5)
tips.Position = UDim2.fromScale(0, 0.5)
local tipsDone = false
tips.Activated:Connect(function()
	if not tipsDone then
		tipsDone = true
		tipsLabel.Text = S.ShowTipsReply
		tipsLabel.TextSize = K.Text.Panel
		menuRemote:FireServer("ShowTips")
	end
end)

redraw = function()
	for _, draw in redraws do
		draw()
	end
	if not tipsDone then
		tipsLabel.Text = S.ShowTipsLabel
	end
end

local function open()
	redraw()
	list.CanvasPosition = Vector2.zero
	gui.Enabled = true
end
local openEvent = Instance.new("BindableEvent")
openEvent.Name = "Open"
openEvent.Event:Connect(open)
openEvent.Parent = gui
