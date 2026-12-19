--[[
	DayNight — one clock for the whole server, worked out from the shared server time (no replication needed:
	the server's AI and every client's lighting agree on it).
	  A full day is CYCLE seconds: daylight (06:00→18:00) takes DAY_S, the night (18:00→06:00) NIGHT_S.
	  D.Clock()  -> hours 0..24       D.Dark() -> 0 (full day) .. 1 (full night), with dusk / dawn fades
	  D.IsNight() -> Dark() > 0.5     The tutorial front is always daytime (pass tutorial = true).
]]
local D = {}
D.DAY_S, D.NIGHT_S = 600, 240
local CYCLE = D.DAY_S + D.NIGHT_S
D.CYCLE = CYCLE
local OFFSET = 200          -- the server starts mid-morning
D.OFFSET = OFFSET          -- (read-only: FrontLight's weather segments change at 12:00 and 00:00 on this clock)
function D.Clock(t)
	-- workspace attribute ClockOverride (hours) pins the clock for server and clients (set by the server only:
	-- the admin panel's time of day, or a Studio test)
	local ov = workspace:GetAttribute("ClockOverride")
	if ov and not t then return ov end
	t = ((t or workspace:GetServerTimeNow()) + OFFSET) % CYCLE
	if t < D.DAY_S then return 6 + 12 * t / D.DAY_S end
	return (18 + 12 * (t - D.DAY_S) / D.NIGHT_S) % 24
end
-- darkness from the clock: full day 07:30→16:30, dusk 16:30→19:00, full night 19:00→05:00, dawn 05:00→07:30
function D.Dark(tutorial, t)
	if tutorial then return 0 end
	local h = D.Clock(t)
	if h >= 7.5 and h <= 16.5 then return 0 end
	if h > 16.5 and h < 19 then return (h - 16.5) / 2.5 end
	if h >= 19 or h <= 5 then return 1 end
	return 1 - (h - 5) / 2.5
end
function D.IsNight(tutorial, t) return D.Dark(tutorial, t) > 0.5 end
return D
