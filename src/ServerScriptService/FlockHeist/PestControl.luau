--!nonstrict
-- PestControl (match experiment): at Config.Timeline.PestControlAt a van drives to the leader's nest
-- and an exterminator stands on it for PestControl.Seconds.
--
--   While he is there the leader's lock is off (NestService.setLockOff). Every FlingEverySeconds he
--   throws one of the leader's resting trophies onto the ground nearby (CargoService.flingTrophy),
--   where anyone can grab it. Any bird can peck him (CombatService target): stunned for StunSeconds,
--   no flings meanwhile. He visits whoever leads when he arrives, even if the crown moves later.
--
-- Mild: he is "stunned" (dizzy stars), never hurt, and he only moves trophies.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local sharedFolder = ReplicatedStorage:WaitForChild("FlockHeist")
local Config = require(sharedFolder:WaitForChild("Config"))
local Sfx = require(sharedFolder:WaitForChild("Sfx"))

local PestControl = {}

local runId = 0
local groundY = 0
local folder: Instance? = nil
local current = nil -- { Van, Man, Label, Leader, StunnedUntil }

local api = {
	Leader = function(): Player?
		return nil
	end,
	NestOf = function(_player: Player)
		return nil
	end,
	FlingTrophy = function(_nest, _landing: Vector3, _flightSeconds: number, _arcHeight: number)
		return nil
	end,
	SetLockOff = function(_player: Player?, _reason: string?) end,
	AddTarget = function(_part: BasePart, _onHit: (Player) -> ()) end,
	RemoveTarget = function(_part: BasePart) end,
	Announce = function(_text: string, _big: (boolean | string)?) end, -- feed line; big ones also get a banner (a string: its icon)
	Notify = function(_player: Player, _text: string) end,
}

local function makePart(name: string, size: Vector3, color: Color3, cframe: CFrame): BasePart
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Anchored = true
	part.CanCollide = false
	part.CFrame = cframe
	part.Parent = folder
	return part
end

local function label(part: BasePart, text: string, height: number): TextLabel
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 50)
	gui.StudsOffset = Vector3.new(0, height, 0)
	gui.MaxDistance = 300
	gui.Parent = part
	local text_ = Instance.new("TextLabel")
	text_.Size = UDim2.fromScale(1, 1)
	text_.BackgroundTransparency = 1
	text_.TextScaled = true
	text_.Font = Enum.Font.GothamBlack
	text_.TextColor3 = Color3.fromRGB(150, 255, 120)
	text_.TextStrokeTransparency = 0.2
	text_.Text = text
	text_.Parent = gui
	return text_
end

local function finish()
	if not current then
		return
	end
	local visit = current
	current = nil
	api.RemoveTarget(visit.Man)
	visit.Man:Destroy()
	visit.Van:Destroy()
	api.SetLockOff(visit.Leader, nil)
end

local function onPecked(id: number, pecker: Player)
	local visit = current
	if id ~= runId or not visit then
		return
	end
	local tuning = Config.Timeline.PestControl
	visit.StunnedUntil = os.clock() + tuning.StunSeconds
	visit.Label.Text = "Exterminator\nSTUNNED"
	Sfx.play("Dizzy", visit.Man)
	api.Notify(pecker, string.format("You stunned the exterminator for %d s!", tuning.StunSeconds))
end

-- The visit: van in, man on the nest, flings on a timer, everything gone after Seconds.
function PestControl.start()
	runId += 1
	local id = runId
	finish()
	local leader = api.Leader()
	local nest = leader and api.NestOf(leader)
	if not nest then
		print("[FlockHeist] Pest Control: no leader with a nest, nobody to visit")
		return
	end
	local tuning = Config.Timeline.PestControl

	-- The van parks at the foot of the nest, on the side away from the park centre.
	local foot = Vector3.new(nest.Top.X, groundY, nest.Top.Z)
	local out = Vector3.new(foot.X, 0, foot.Z)
	out = if out.Magnitude > 1 then out.Unit else Vector3.new(1, 0, 0)
	local parkAt = foot + out * 10 + Vector3.new(0, 3.5, 0)
	local van = makePart("PestVan", Vector3.new(7, 7, 14), Color3.fromRGB(245, 245, 245), CFrame.lookAt(parkAt + out * tuning.VanFrom, parkAt))
	label(van, "PEST CONTROL", 6)
	TweenService:Create(van, TweenInfo.new(tuning.VanDriveSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		CFrame = CFrame.lookAt(parkAt, parkAt - out),
	}):Play()

	-- The exterminator stands at the edge of the nest itself, where he can reach the trophies.
	local standAt = nest.Top + out * 4 + Vector3.new(0, 3.25, 0)
	local man = makePart("Exterminator", Vector3.new(3, 6.5, 2), Color3.fromRGB(70, 140, 70), CFrame.lookAt(standAt, nest.Top + Vector3.new(0, 3.25, 0)))
	local text = label(man, "Exterminator", 5)
	current = { Van = van, Man = man, Label = text, Leader = leader, StunnedUntil = 0 }
	api.AddTarget(man, function(pecker)
		onPecked(id, pecker)
	end)
	api.SetLockOff(leader, "Pest Control switched off your lock!")
	api.Announce(string.format("PEST CONTROL is raiding %s's nest!", leader.DisplayName), "Warning")

	task.spawn(function()
		local endsAt = os.clock() + tuning.Seconds
		local nextFling = os.clock() + tuning.FlingEverySeconds
		while id == runId and os.clock() < endsAt and leader.Parent do
			local now = os.clock()
			local visit = current
			if visit and now >= visit.StunnedUntil then
				visit.Label.Text = "Exterminator"
				if now >= nextFling then
					nextFling = now + tuning.FlingEverySeconds
					local angle = math.random() * 2 * math.pi
					local landing = foot + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (4 + math.random() * tuning.FlingDistance)
					api.FlingTrophy(nest, landing, tuning.FlingFlightSeconds, tuning.FlingArcHeight)
				end
			elseif visit then
				nextFling = math.max(nextFling, visit.StunnedUntil) -- a stun pauses the fling timer
			end
			task.wait(0.2)
		end
		if id == runId then
			finish()
			api.Announce("Pest Control drives off.")
		end
	end)
end

-- The match ended: the van and the man go now.
function PestControl.stop()
	runId += 1
	finish()
end

function PestControl.init(options)
	for key in api do
		api[key] = options[key] or api[key]
	end
	groundY = options.Layout.GroundY
	folder = options.Layout.HumanFolder
end

return PestControl
