--!nonstrict
-- TINY HUMANS: every park human is Def.Scale of their size, and their swat reaches that much less.

local TinyHumans = {}

function TinyHumans.start(decree)
	local scale = decree.Def.Scale
	local human = decree.Api.Config.Human
	decree.Set(human, "SwatRange", human.SwatRange * scale)
	decree.Set(human, "UpSwingReach", human.UpSwingReach * scale)
	decree.Api.SetHumanLook(scale, 1)
end

function TinyHumans.stop(decree)
	decree.Api.SetHumanLook(1, 1)
end

return TinyHumans
