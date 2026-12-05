--!nonstrict
-- RAID NIGHT: nest locks do nothing all match (raid shields still work). Pressing Lock shows Def.LockOffText.

local RaidNight = {}

function RaidNight.start(decree)
	decree.Api.SetLocksOff(decree.Def.LockOffText)
end

function RaidNight.stop(decree)
	decree.Api.SetLocksOff(nil)
end

return RaidNight
