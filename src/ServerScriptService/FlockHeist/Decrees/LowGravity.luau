--!nonstrict
-- LOW GRAVITY: birds and dropped food fall at Def.FallScale of their speed. Workspace.Gravity drops loose food (and
-- walking birds); the DecreeFallScale attribute scales flight's sink in FlightClient and BotService.

local LowGravity = {}

function LowGravity.start(decree)
	decree.Set(workspace, "Gravity", workspace.Gravity * decree.Def.FallScale)
	decree.SetAttribute(decree.Shared, "DecreeFallScale", decree.Def.FallScale)
end

function LowGravity.stop(_decree) end -- Set and SetAttribute put both back

return LowGravity
