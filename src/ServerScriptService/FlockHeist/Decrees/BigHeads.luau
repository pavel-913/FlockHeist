--!nonstrict
-- BIG HEADS: every bird's and human's head is Def.HeadScale times its size. Birds that spawn during the match get
-- one too (checked every Def.CheckSeconds). The look only: the hitbox is the bird's root box, which never changes.

local BigHeads = {}

-- A pigeon's Head grows around its neck joint: the Neck motor's offset in the head grows with it.
local function grow(decree, head: BasePart, neck: Motor6D)
	decree.Heads[head] = { Size = head.Size, C1 = neck.C1, Neck = neck }
	local scale = decree.Def.HeadScale
	head.Size *= scale
	neck.C1 = CFrame.new(neck.C1.Position * scale) * neck.C1.Rotation
end

function BigHeads.start(decree)
	decree.Heads = {}
	decree.Running = true
	decree.Api.SetHumanLook(1, decree.Def.HeadScale)
	task.spawn(function()
		while decree.Running do
			for _, bird in decree.Api.Birds.all() do
				local head = bird.Character and bird.Character:FindFirstChild("Head")
				local neck = head and head:FindFirstChild("Neck")
				if neck and not decree.Heads[head] then
					grow(decree, head, neck)
				end
			end
			task.wait(decree.Def.CheckSeconds)
		end
	end)
end

function BigHeads.stop(decree)
	decree.Running = false
	decree.Api.SetHumanLook(1, 1)
	for head, was in decree.Heads do
		if head.Parent then
			head.Size = was.Size
			was.Neck.C1 = was.C1
		end
	end
	decree.Heads = {}
end

return BigHeads
