--[[
	Tracers — the colour of each nation's tracer rounds (every gun: main guns, machine guns, aircraft guns, AT rifles)
	  Germany: green · US (and Japan's stand-ins): red · USSR: yellow - except the Soviet 12.7 mm (DShK / UBT,
	  red) and 14.5 mm (PTRS / PTRD / KPV, green)
	T.Color(faction, calibreMM) -> Color3
]]
local T = {}
local GREEN = Color3.fromRGB(110, 255, 120)
local RED = Color3.fromRGB(255, 80, 60)
local YELLOW = Color3.fromRGB(255, 230, 90)
function T.Nation(fac)
	fac = tostring(fac or "")
	if fac:find("Germany") or fac == "France" or fac == "Hungary" then return "Germany" end
	if fac:find("USSR") or fac:find("Soviet") then return "USSR" end
	if fac == "US" or fac == "Japan" or fac:find("US") then return "US" end
	return fac
end
function T.Color(fac, cal)
	local n = T.Nation(fac)
	cal = tonumber(cal) or 0
	if n == "Germany" then return GREEN end
	if n == "US" then return RED end
	if n == "USSR" then
		if math.abs(cal - 12.7) < 0.6 then return RED end
		if math.abs(cal - 14.5) < 0.6 then return GREEN end
		return YELLOW
	end
	return Color3.fromRGB(255, 200, 120)
end
return T
