--!nonstrict
-- AdminClient: the admin panel for running playtests (AdminService is the server side and checks every action).
-- Only admins get the FlockHeistAdmin ScreenGui (the Admin Panel v3 look); for everyone else this script just waits.
-- F2 on PC, and the gear button under the standings. Its pages are rebuilt here from v3's own parts (tab,
-- header, green and red button, key/value row), so the look stays v3's. Numbers: Config.Admin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local gui = player:WaitForChild("PlayerGui"):WaitForChild("FlockHeistAdmin", math.huge) -- admins only (AdminService)

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local UIStyle = require(sharedFolder:WaitForChild("UIStyle"))
local remote = sharedFolder:WaitForChild("Remotes"):WaitForChild("Admin")

local Admin = Config.Admin
local CANOPY_COLOR, COLLIDER_COLOR = Color3.fromRGB(90, 220, 110), Color3.fromRGB(240, 70, 70)

local frame = gui:WaitForChild("AdminFrame")
local body = frame.Body
local tabs = body.Sidebar.Tabs
local pages = body.Pages

-- v3's parts, kept as templates before its own pages go.
local T = {
	Tab = tabs.Players:Clone(),
	Header = pages.Players.Target.TargetHeader:Clone(),
	Green = pages.Players.Actions.Grid.Heal:Clone(),
	Red = pages.Players.Actions.Grid.Kill:Clone(),
	Row = pages.Server.Stats.Card.Players:Clone(),
}
for _, tab in tabs:GetChildren() do
	if tab:IsA("GuiButton") then
		tab:Destroy()
	end
end
pages:ClearAllChildren()
body.Sidebar.RankBadge.Text = "ADMIN"
frame.BackgroundTransparency = 0.1 -- v3's 0.45 lets the results screen show through
body.Size = UDim2.fromScale(body.Size.X.Scale, 0.71)

-- The last action's result, under the pages.
local status = T.Header:Clone()
status.Name = "Status"
status.Text = "F2 opens and closes this panel"
status.TextColor3 = Color3.new(1, 1, 1)
status.Position = UDim2.fromScale(0.025, 0.925)
status.Size = UDim2.fromScale(0.95, 0.05)
status.Parent = frame

-- Building blocks ------------------------------------------------------------------

local order = 0
local function add(item: GuiObject, parent: Instance): GuiObject
	order += 1
	item.LayoutOrder = order
	item.Parent = parent
	return item
end

local function list(parent: GuiObject, padding: number)
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, padding)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = parent
end

local function header(parent: Instance, text: string): TextLabel
	local label = T.Header:Clone()
	label.Text = string.upper(text)
	label.Size = UDim2.new(1, -8, 0, 20)
	return add(label, parent)
end

local function row(parent: Instance, key: string): TextLabel
	local item = T.Row:Clone()
	item.Name = key
	item.Key.Text = key
	item.Value.Text = "-"
	item.Size = UDim2.new(1, -8, 0, 22)
	add(item, parent)
	return item.Value
end

local function grid(parent: Instance, columns: number?): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, -8, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	local n = columns or 3
	layout.CellSize = UDim2.new(1 / n - 0.02, 0, 0, 32)
	layout.CellPadding = UDim2.new(0.02, 0, 0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder
	return add(holder, parent)
end

-- Sends one action; the server's answer shows in the status line. Returns the answer (nil if none came).
local function send(action: string, arg: any?)
	local ok, result = pcall(remote.InvokeServer, remote, action, arg)
	status.Text = if ok then tostring(result) else "No answer from the server"
	return if ok then result else nil
end

-- A v3 button (green, or red for the risky ones). With `confirm`, the first press only arms it.
local function button(parent: Instance, text: string, onPress: () -> (), red: boolean?, confirm: boolean?): GuiButton
	local item = (if red then T.Red else T.Green):Clone()
	item.Name = text
	item.TextLabel.Text = text
	local armedAt = nil
	item.Activated:Connect(function()
		if confirm and not (armedAt and os.clock() - armedAt < Admin.ConfirmSeconds) then
			armedAt = os.clock()
			item.TextLabel.Text = "Sure?"
			task.delay(Admin.ConfirmSeconds, function()
				item.TextLabel.Text = text
			end)
			return
		end
		armedAt = nil
		item.TextLabel.Text = text
		task.spawn(onPress)
	end)
	return add(item, parent)
end

local function sendButton(parent: Instance, text: string, action: string, arg: any?, red: boolean?, confirm: boolean?)
	return button(parent, text, function()
		send(action, arg)
	end, red, confirm)
end

-- Tabs and pages -------------------------------------------------------------------

local pageList = {}
local onOpen = {} -- [page name] = refresh when it opens
local current = nil

local function show(name: string)
	current = name
	for pageName, page in pageList do
		page.Visible = pageName == name
		tabs[pageName].Highlight.Visible = pageName == name
	end
	if onOpen[name] then
		task.spawn(onOpen[name])
	end
end

local function newPage(name: string): ScrollingFrame
	local page = Instance.new("ScrollingFrame")
	page.Name = name
	page.Size = UDim2.fromScale(1, 1)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 4
	page.CanvasSize = UDim2.new()
	page.AutomaticCanvasSize = Enum.AutomaticSize.Y
	page.Visible = false
	list(page, 6)
	page.Parent = pages
	pageList[name] = page
	local tab = T.Tab:Clone()
	tab.Name = name
	tab.TextLabel.Text = name
	add(tab, tabs)
	tab.Activated:Connect(function()
		show(name)
	end)
	return page
end

local state = { Jumps = {}, Nests = {}, NextGrowth = "?", LengthMinutes = 0 }
local function refreshState() -- not an action: the status line keeps the last result
	local ok, result = pcall(remote.InvokeServer, remote, "State")
	state = if ok and type(result) == "table" then result else state
end
refreshState()

-- Match
do
	local page = newPage("Match")
	header(page, "Match")
	local controls = grid(page)
	sendButton(controls, "End match", "EndMatch", nil, true, true)
	sendButton(controls, "Pause timer", "Pause", true, true)
	sendButton(controls, "Resume timer", "Pause", false)
	header(page, "Jump to an event (/event)")
	local jumps = grid(page)
	for _, entry in state.Jumps do
		sendButton(jumps, entry[1], "Jump", entry[1])
	end
	local lengthHeader = header(page, "Match length")
	local lengths = grid(page, 4)
	for _, minutes in Admin.MatchLengths do
		button(lengths, minutes .. " min", function()
			send("MatchLength", minutes)
			refreshState()
			lengthHeader.Text = string.format("MATCH LENGTH (NOW %g MIN)", state.LengthMinutes)
		end)
	end
	onOpen.Match = function()
		lengthHeader.Text = string.format("MATCH LENGTH (NOW %g MIN)", state.LengthMinutes)
	end
end

-- Growth
do
	local page = newPage("Growth")
	header(page, "Growth mode")
	local now = row(page, "This match")
	local nextMatch = row(page, "Next match")
	local modes = grid(page, 2)
	for _, mode in { "Shop", "WildPigeons" } do
		button(modes, mode, function()
			send("Growth", mode)
			nextMatch.Text = mode
		end)
	end
	onOpen.Growth = function()
		refreshState()
		now.Text = tostring(sharedFolder:GetAttribute("GrowthMode"))
		nextMatch.Text = state.NextGrowth
	end
end

-- Chick mode: the toggle (next match) and Config.Admin.ChickSliders as -/+ steppers (live, for items banked from then on)
do
	local page = newPage("Chick")
	header(page, "Chick mode")
	local now = row(page, "This match")
	local nextMatch = row(page, "Next match")
	local modes = grid(page, 2)
	for _, enabled in { true, false } do
		button(modes, if enabled then "On" else "Off", function()
			send("ChickMode", enabled)
			nextMatch.Text = if enabled then "On" else "Off"
		end)
	end
	local values = {}
	header(page, "Cravings (live)")
	local cravingsNow = row(page, "Now")
	local cravingModes = grid(page, 2)
	for _, enabled in { true, false } do
		button(cravingModes, if enabled then "On" else "Off", function()
			send("CravingsOn", enabled)
			cravingsNow.Text = if enabled then "On" else "Off"
		end)
	end
	local sliders = table.clone(Admin.ChickSliders)
	table.move(Admin.CravingSliders, 1, #Admin.CravingSliders, #sliders + 1, sliders) -- ChickSet sets both
	for _, slider in sliders do
		header(page, slider.Key)
		local value = row(page, "Now")
		values[slider.Key] = value
		local steps = grid(page, 2)
		for _, sign in { -1, 1 } do
			button(steps, if sign < 0 then "-" .. slider.Step else "+" .. slider.Step, function()
				local current = tonumber(value.Text) or 0
				local answer = send("ChickSet", { Key = slider.Key, Value = current + sign * slider.Step })
				local set = type(answer) == "string" and tonumber(string.match(answer, "= (%S+)$"))
				if set then
					value.Text = string.format("%g", set)
				end
			end)
		end
	end
	onOpen.Chick = function()
		refreshState()
		now.Text = if sharedFolder:GetAttribute("ChickMode") then "On" else "Off"
		nextMatch.Text = if state.ChickNext then "On" else "Off"
		cravingsNow.Text = if state.Cravings and state.Cravings.Enabled then "On" else "Off"
		for key, value in values do
			local source = if state.Chick and state.Chick[key] ~= nil then state.Chick else state.Cravings
			value.Text = string.format("%g", source and source[key] or 0)
		end
	end
end

-- The funny feed (Config.Feed): on/off, live.
do
	local page = newPage("Feed")
	header(page, "Funny feed (live)")
	local now = row(page, "Now")
	local modes = grid(page, 2)
	for _, enabled in { true, false } do
		button(modes, if enabled then "On" else "Off", function()
			send("FeedOn", enabled)
			now.Text = if enabled then "On" else "Off"
		end)
	end
	onOpen.Feed = function()
		refreshState()
		now.Text = if state.FeedOn then "On" else "Off"
	end
end

-- Decrees (Config.Decrees): on/off from the next match, and the next match's decree.
do
	local page = newPage("Decrees")
	header(page, "Decrees (from the next match)")
	local now = row(page, "Now")
	local running = row(page, "This match")
	local forced = row(page, "Forced next")
	local modes = grid(page, 2)
	for _, enabled in { true, false } do
		button(modes, if enabled then "On" else "Off", function()
			send("DecreesOn", enabled)
			now.Text = if enabled then "On" else "Off"
		end)
	end
	header(page, "Force next decree")
	local picks = grid(page, 2)
	for _, id in Config.Decrees.Order do
		button(picks, Config.Decrees.List[id].Name, function()
			send("ForceDecree", id)
			forced.Text = Config.Decrees.List[id].Name
		end)
	end
	button(picks, "None", function()
		send("ForceDecree", nil)
		forced.Text = "-"
	end, true)
	onOpen.Decrees = function()
		refreshState()
		local d = state.Decrees or {}
		now.Text = if d.Enabled then "On" else "Off"
		running.Text = if d.Current then Config.Decrees.List[d.Current].Name else "-"
		forced.Text = if d.Forced then Config.Decrees.List[d.Forced].Name else "-"
	end
end

-- Hats (Config.Hats): on/off from the next match, Config.Admin.HatSliders as -/+ steppers (live).
do
	local page = newPage("Hats")
	header(page, "Hats (from the next match)")
	local now = row(page, "Now")
	local running = row(page, "This match")
	local modes = grid(page, 2)
	for _, enabled in { true, false } do
		button(modes, if enabled then "On" else "Off", function()
			send("HatsOn", enabled)
			now.Text = if enabled then "On" else "Off"
		end)
	end
	local values = {}
	for _, slider in Admin.HatSliders do
		header(page, slider.Key .. " (live)")
		local value = row(page, "Now")
		values[slider.Key] = value
		local steps = grid(page, 2)
		for _, sign in { -1, 1 } do
			button(steps, if sign < 0 then "-" .. slider.Step else "+" .. slider.Step, function()
				local current = tonumber(value.Text) or 0
				local answer = send("HatSet", { Key = slider.Key, Value = current + sign * slider.Step })
				local set = type(answer) == "string" and tonumber(string.match(answer, "= (%S+)$"))
				if set then
					value.Text = string.format("%g", set)
				end
			end)
		end
	end
	onOpen.Hats = function()
		refreshState()
		local h = state.Hats or {}
		now.Text = if h.Enabled then "On" else "Off"
		running.Text = if sharedFolder:GetAttribute("HatsOn") then "On" else "Off"
		for key, value in values do
			value.Text = string.format("%g", h[key] or 0)
		end
	end
end

-- Snack powers: on/off (live), Config.Admin.PowerSliders as -/+ steppers, and a power food in your claws.
do
	local page = newPage("Powers")
	header(page, "Snack powers")
	local now = row(page, "Now")
	local modes = grid(page, 2)
	for _, enabled in { true, false } do
		button(modes, if enabled then "On" else "Off", function()
			send("PowersOn", enabled)
			now.Text = if enabled then "On" else "Off"
		end)
	end
	local values = {}
	for index, slider in Admin.PowerSliders do
		header(page, slider.Label)
		local value = row(page, "Now")
		values[index] = value
		local steps = grid(page, 2)
		for _, sign in { -1, 1 } do
			button(steps, if sign < 0 then "-" .. slider.Step else "+" .. slider.Step, function()
				local current = tonumber(value.Text) or 0
				local answer = send("PowerSet", { Index = index, Value = current + sign * slider.Step })
				local set = type(answer) == "string" and tonumber(string.match(answer, "= (%S+)$"))
				if set then
					value.Text = string.format("%g", set)
				end
			end)
		end
	end
	header(page, "Give me")
	local gives = grid(page, 3)
	for _, food in { "Soda", "Chilli", "Bubblegum" } do
		sendButton(gives, food, "GivePower", food)
	end
	onOpen.Powers = function()
		refreshState()
		now.Text = if sharedFolder:GetAttribute("PowersOn") then "On" else "Off"
		for index, value in values do
			value.Text = string.format("%g", state.Powers and state.Powers[index] or 0)
		end
	end
end

-- World
do
	local page = newPage("World")
	header(page, "Start now")
	local events = grid(page)
	sendButton(events, "Rare", "SpawnRare")
	sendButton(events, "Hawk", "WorldEvent", "Hawk")
	sendButton(events, "Bread Lady", "WorldEvent", "BreadLady")
	sendButton(events, "Rainstorm", "WorldEvent", "Rainstorm")
	sendButton(events, "Pest Control", "PestControl")
	sendButton(events, "Golden Hour", "GoldenHour")
	header(page, "Canopy boxes and colliders (your screen only)")
	local boxes = grid(page, 2)
	for _, on in { true, false } do
		button(boxes, if on then "Show" else "Hide", function()
			send("ShowBoxes", on)
			local map = Workspace:FindFirstChild("Map")
			for _, part in (if map then map:GetDescendants() else {}) do
				if part:IsA("BasePart") and (part.Name == "Canopy" or part.Name == "Collider") then
					part.Transparency = if on then 0.6 else 1
					part.Color = if part.Name == "Canopy" then CANOPY_COLOR else COLLIDER_COLOR
				end
			end
		end)
	end

	-- Bot debug view: over each bot its personality, job, step and target (BotService's Debug* attributes on its
	-- Folder), and a line to where it is headed. Local instances only, so only this admin sees them.
	header(page, "Bot debug view (your screen only)")
	local debugOn = false
	local views = {} -- [bot Folder] = { Gui, Label, From, To, Beam }
	local function clearViews()
		for folder, view in views do
			view.Gui:Destroy()
			view.From:Destroy()
			view.To:Destroy()
			views[folder] = nil
		end
	end
	local botsFolder = sharedFolder:WaitForChild("Bots")
	local function refreshViews()
		for folder, view in views do
			if not folder.Parent then
				view.Gui:Destroy()
				view.From:Destroy()
				view.To:Destroy()
				views[folder] = nil
			end
		end
		for _, folder in botsFolder:GetChildren() do
			local ref = folder:FindFirstChild("Character")
			local root = ref and ref.Value and ref.Value:FindFirstChild("HumanoidRootPart")
			if not root then
				continue
			end
			local view = views[folder]
			if not view or view.From.Parent ~= root then
				if view then
					view.Gui:Destroy()
					view.From:Destroy()
					view.To:Destroy()
				end
				local gui = Instance.new("BillboardGui")
				gui.Name = "BotDebug"
				gui.Size = UDim2.fromOffset(220, 54)
				gui.StudsOffset = Vector3.new(0, 4, 0)
				gui.AlwaysOnTop = true
				gui.Adornee = root
				gui.Parent = player.PlayerGui
				local label = Instance.new("TextLabel")
				label.Size = UDim2.fromScale(1, 1)
				label.BackgroundTransparency = 0.4
				label.BackgroundColor3 = Color3.new(0, 0, 0)
				label.TextColor3 = Color3.new(1, 1, 1)
				label.Font = UIStyle.Font
				label.TextScaled = true
				label.Parent = gui
				local from = Instance.new("Attachment")
				from.Parent = root
				local to = Instance.new("Attachment")
				to.Parent = Workspace.Terrain
				local beam = Instance.new("Beam")
				beam.Attachment0, beam.Attachment1 = from, to
				beam.FaceCamera = true
				beam.Width0, beam.Width1 = 0.3, 0.3
				beam.Color = ColorSequence.new(Color3.fromRGB(255, 221, 0))
				beam.Parent = from
				view = { Gui = gui, Label = label, From = from, To = to, Beam = beam }
				views[folder] = view
			end
			local at = folder:GetAttribute("DebugTargetAt")
			view.Beam.Enabled = at ~= nil
			if at then
				view.To.WorldPosition = at
			end
			view.Label.Text = string.format(
				"%s %s  %s · %s\n-> %s\nbanks %d  raids %d  pecks %d  stuck %d",
				folder:GetAttribute("DisplayName") or folder.Name, folder:GetAttribute("Personality") or "?", folder:GetAttribute("Job") or "-",
				folder:GetAttribute("Step") or "-", folder:GetAttribute("DebugTarget") or "-",
				folder:GetAttribute("DebugBanks") or 0, folder:GetAttribute("DebugRaids") or 0,
				folder:GetAttribute("DebugPecks") or 0, folder:GetAttribute("DebugStuck") or 0
			)
		end
	end
	local debugButtons = grid(page, 2)
	for _, on in { true, false } do
		button(debugButtons, if on then "Show" else "Hide", function()
			debugOn = on
			if not on then
				clearViews()
			end
			status.Text = if on then "Bot debug view on" else "Bot debug view off"
		end)
	end
	task.spawn(function()
		while true do
			task.wait(Admin.BotDebugRefreshSeconds)
			if debugOn then
				refreshViews()
			end
		end
	end)
end

-- Players
do
	local page = newPage("Players")
	header(page, "Players")
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.new(1, 0, 0, 0)
	holder.AutomaticSize = Enum.AutomaticSize.Y
	list(holder, 4)
	add(holder, page)
	header(page, "Teleport me to a nest")
	local nests = grid(page)
	for index, name in state.Nests do
		sendButton(nests, name, "TeleportToNest", index)
	end
	header(page, "Teleport me to a quarter")
	local quarters = grid(page)
	for index, quarter in Admin.Quarters do
		sendButton(quarters, quarter.Name, "TeleportToQuarter", index)
	end

	local infoOf = {} -- [Player] = value label
	local function rebuild(gone: Player?)
		holder:ClearAllChildren()
		list(holder, 4)
		table.clear(infoOf)
		for _, other in Players:GetPlayers() do
			if other == gone then
				continue
			end
			infoOf[other] = row(holder, other.DisplayName .. " @" .. other.Name)
			local actions = grid(holder, 5)
			sendButton(actions, "Go to", "TeleportToPlayer", other.UserId)
			sendButton(actions, "+" .. Admin.PigeonStep .. " pigeon", "GivePigeons", other.UserId)
			sendButton(actions, "-" .. Admin.PigeonStep .. " pigeon", "RemovePigeons", other.UserId, true)
			sendButton(actions, "Reset", "ResetPlayer", other.UserId, true, true)
			sendButton(actions, "Kick", "Kick", other.UserId, true, true)
		end
	end
	Players.PlayerAdded:Connect(function()
		rebuild()
	end)
	Players.PlayerRemoving:Connect(rebuild)
	rebuild()

	-- Live numbers while the page shows.
	task.spawn(function()
		while true do
			if current == "Players" and frame.Visible then
				for other, label in infoOf do
					local score = other:FindFirstChild("leaderstats") and other.leaderstats:FindFirstChild("Score")
					label.Text = string.format("%d pigeons, score %d", (other:GetAttribute("LiftLevel") or 1) - 1, if score then score.Value else 0)
				end
			end
			task.wait(Admin.InfoRefreshSeconds)
		end
	end)
end

-- Progress (your own profile)
do
	local page = newPage("Progress")
	header(page, "My profile")
	local gives = grid(page, 2)
	sendButton(gives, "+" .. Admin.XpStep .. " XP", "GiveXp")
	sendButton(gives, "+" .. Admin.FeatherStep .. " Feathers", "GiveFeathers")
	sendButton(gives, "Unlock all nodes", "UnlockNodes")
	sendButton(gives, "Grant test bird", "GrantBird", nil, false, true)
	sendButton(gives, "Wipe my profile", "ResetProfile", nil, true, true)
	sendButton(gives, "Replay my first minute", "ReplayGuide", nil, false, true)
	sendButton(gives, "Pretend I own Fancy Flock", "PretendFancy")
	sendButton(gives, "Pretend I own Squawk Pack", "PretendSquawk")
	sendButton(gives, "Give me a feast token", "FeastToken")
end

-- Analytics: the last events this server fired (Analytics module), newest first. Refreshed when the tab opens.
do
	local page = newPage("Analytics")
	header(page, "Last events (Studio prints, live sends)")
	local lines = {}
	for index = 1, Config.Analytics.RecentCount do
		lines[index] = row(page, tostring(index))
	end
	onOpen.Analytics = function()
		refreshState()
		for index, line in lines do
			line.Text = (state.Analytics or {})[index] or "-"
		end
	end
end

-- Bird size
do
	local page = newPage("Bird size")
	header(page, "Every bird's size (bird test)")
	local now = row(page, "Now")
	local sizes = grid(page)
	for _, scale in Admin.BirdScales do
		button(sizes, scale .. "x", function()
			send("BirdScale", scale)
			now.Text = scale .. "x"
		end)
	end
	onOpen["Bird size"] = function()
		now.Text = (sharedFolder:GetAttribute("BirdScale") or 1) .. "x"
	end
end

-- Info
do
	local page = newPage("Info")
	header(page, "This server")
	local fps = row(page, "FPS")
	local ping = row(page, "Ping")
	local count = row(page, "Players")
	header(page, "Low detail (everyone in this server)") -- Config.Performance; auto = on for touch devices
	local detail = grid(page, 3)
	sendButton(detail, "Auto", "LowDetail", nil)
	sendButton(detail, "On", "LowDetail", true)
	sendButton(detail, "Off", "LowDetail", false)
	local reportHeader = header(page, "Last match report")
	local box = Instance.new("ScrollingFrame")
	box.BackgroundTransparency = 1
	box.BorderSizePixel = 0
	box.Size = UDim2.new(1, -8, 0, 170)
	box.ScrollingDirection = Enum.ScrollingDirection.XY
	box.ScrollBarThickness = 4
	box.CanvasSize = UDim2.new()
	box.AutomaticCanvasSize = Enum.AutomaticSize.XY
	add(box, page)

	local sheet = nil -- one row per player, as wide as its columns; the box scrolls sideways
	local function cell(text: any, color: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Font = UIStyle.Font
		label.TextScaled = true
		label.TextColor3 = color
		label.Text = tostring(text)
		label.LayoutOrder = #sheet:GetChildren() -- reading order
		label.Parent = sheet
	end
	onOpen.Info = function()
		refreshState()
		box:ClearAllChildren()
		local report = state.Report
		if not report then
			reportHeader.Text = "LAST MATCH REPORT (NONE YET)"
			return
		end
		reportHeader.Text = "LAST MATCH REPORT (" .. string.upper(report.Growth) .. ")"
		sheet = Instance.new("Frame")
		sheet.BackgroundTransparency = 1
		sheet.Size = UDim2.fromOffset(#report.Columns * 72, 0)
		sheet.AutomaticSize = Enum.AutomaticSize.Y
		sheet.Parent = box
		local layout = Instance.new("UIGridLayout")
		layout.CellSize = UDim2.fromOffset(70, 20)
		layout.CellPadding = UDim2.fromOffset(2, 2)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = sheet
		for _, column in report.Columns do
			cell(column, UIStyle.Colors.Yellow or Color3.fromRGB(255, 221, 0))
		end
		for _, line in report.Rows do
			for _, value in line do
				cell(value, Color3.new(1, 1, 1))
			end
		end
	end

	local frames = 0
	RunService.Heartbeat:Connect(function()
		frames += 1
	end)
	task.spawn(function()
		while true do
			task.wait(Admin.InfoRefreshSeconds)
			if current == "Info" and frame.Visible then
				fps.Text = tostring(math.round(frames / Admin.InfoRefreshSeconds))
				ping.Text = math.round(player:GetNetworkPing() * 1000) .. " ms"
				count.Text = #Players:GetPlayers() .. " / " .. Players.MaxPlayers
			end
			frames = 0
		end
	end)
end

-- Open and close ----------------------------------------------------------------------

local function toggle()
	frame.Visible = not frame.Visible
	if frame.Visible then
		show(current or "Match")
	end
end

frame.Header.CloseButton.Activated:Connect(function()
	frame.Visible = false
end)
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F2 then
		toggle()
	end
end)
-- Spec 4 "Everywhere": a small gear button H.Gap under the standings (HudClient's top bar), its face right-aligned with
-- them, on phone and PC (F2 still works on PC). It stays in this ScreenGui (so it still shows over the results screen)
-- at the HUD's scale.
do
	local H = Config.Hud
	local gear = UIStyle.roundButton({ Name = "AdminButton", Size = H.AdminButton, Line = "Gear", Parent = gui })
	local gearScale = Instance.new("UIScale")
	gearScale.Parent = gear.Button
	gear.Button.Activated:Connect(toggle)
	local standings: GuiObject? = nil -- found once, looked for again only if it goes
	RunService.RenderStepped:Connect(function()
		if not standings or not standings.Parent then
			local topbar = player.PlayerGui:FindFirstChild("FlockHeistTopbar")
			standings = topbar and topbar:FindFirstChild("Standings", true)
		end
		gear.Button.Visible = standings ~= nil and standings.Visible and standings.AbsoluteSize.X > 0
		if not gear.Button.Visible then
			return
		end
		local scale = UIStyle.hudScale()
		gearScale.Scale = scale
		local inset = (math.max(H.AdminButton, H.HitArea) - H.AdminButton) / 2 * scale -- hit area beyond the face
		local hit = math.max(H.AdminButton, H.HitArea) * scale
		local at = standings.AbsolutePosition + standings.AbsoluteSize - gui.AbsolutePosition -- its bottom-right corner
		gear.Button.Position = UDim2.fromOffset(at.X + inset - hit, at.Y + H.Gap * scale - inset)
	end)
end
