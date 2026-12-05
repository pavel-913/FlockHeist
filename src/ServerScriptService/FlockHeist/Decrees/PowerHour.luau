--!nonstrict
-- POWER HOUR: power foods (Config.Powers.ByFood) spawn Def.SpawnScale times as often, and timed powers last
-- Def.DurationScale times as long (powers eaten during the decree).

local PowerHour = {}

function PowerHour.start(decree)
	local Config = decree.Api.Config
	for _, weights in Config.Spawns.Weights do
		for food in Config.Powers.ByFood do
			if weights[food] then
				decree.Set(weights, food, weights[food] * decree.Def.SpawnScale)
			end
		end
	end
	for _, def in Config.Powers.ByFood do
		if def.Duration then
			decree.Set(def, "Duration", def.Duration * decree.Def.DurationScale)
		end
	end
end

function PowerHour.stop(_decree) end

return PowerHour
