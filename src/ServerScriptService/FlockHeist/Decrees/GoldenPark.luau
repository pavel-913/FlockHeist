--!nonstrict
-- GOLDEN PARK: every rarity above Common (Shiny, Golden, Rainbow) is Def.ChanceScale times as likely; Common takes
-- what is left.

local GoldenPark = {}

function GoldenPark.start(decree)
	local tiers = decree.Api.Config.Rarity.Tiers
	local rest = 0
	for i = 2, #tiers do
		decree.Set(tiers[i], "Chance", tiers[i].Chance * decree.Def.ChanceScale)
		rest += tiers[i].Chance
	end
	decree.Set(tiers[1], "Chance", math.max(0, 1 - rest))
end

function GoldenPark.stop(_decree) end

return GoldenPark
