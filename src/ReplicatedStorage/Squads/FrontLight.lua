--[[
	FrontLight - the light and the weather of every front (tier-1 lighting pass, owner-approved 10 Dec 2026).
	Pure data and pure functions, the same on the server and every client:
	  FL.Presets[name]          the light presets (Lighting / Atmosphere / grade / bloom values, colours as {r,g,b})
	  FL.NIGHT                  the shared night, made brighter or darker by each front's moon
	  FL.Fronts[frontId]        each front: G (real sun height), NightG (real moon height), Moon (phase 0 new .. 1 full),
	                            Snow (snow lies on the ground), States (its weather: preset, sky, particles, AM/PM weights)
	  FL.FrontOf(area, camp)    -> frontId, row  (the player's real front: Campaign if it is fought on this map)
	  FL.StateAt(row, id, t?)   -> stateA, stateB, mix (0..1), isAM, seg   (the weather on the shared clock)
	  FL.SunG(row)              -> the GeographicLatitude used by day (sun behind / beside the attacker)
	  FL.GAt(row, clock)        -> the GeographicLatitude at this hour (day G, blended to the night G at dusk / dawn)
	  FL.NightLight(row, cloud) -> 0..1, how much moonlight reaches the ground
	  FL.HazeColor(area, camp)  -> Color3, the front's usual haze colour (Outskirts paints its skyline in it)
	Weather events (owner-approved 10 Dec 2026, vault "03 Combat and AI/Weather Events Proposal.md"):
	  FL.Classes[class]         the gameplay layer: CLEAR RAIN STORM SNOWSTORM FOG SANDSTORM -> Vis, Hear, Smoke, Grounded
	                            (every state has a Class; Title = its own banner / word: BLIZZARD, DUST CLOUD, DOWNPOUR, SLEET)
	  FL.Gameplay(id, t?, row?) -> { Vis, Hear, Smoke, Grounded, nl, Class, Word, NextAt, FromClass, NextClass, NextWord }
	                            lerped on the same smoothstep as the visuals; Grounded flips at mix 0.5 (the boundary)
	  FL.NextChange(id, t?, row?) -> boundaryTime, fromClass, toClass, fromState, toState (nil: no change coming)
	  FL.BannerFor(id, fromState, toState) -> title, sub, Color3, feed line
	  FL.GroundedCall(supportId, area, camp, t?) -> the weather word when that air call is grounded, else nil
	Test switches (workspace attributes, set by the server): WeatherOverride = "<state name>" or "<CLASS>" pins the
	weather (a class the front has no state for gets a stand-in state); "<name>@<server time>" schedules the change for
	that moment (the banner, countdown and blend run as for a real change). FidOff_Weather = true: gameplay back to the
	old rules (no weather effect on spotting, smoke or aircraft; nights a flat 16 studs; no banners).
	Read by AreaLighting, ClockHUD, MenuClient and SupportClient (client) and SessionKit.Weather (server).
	Spec: vault "06 Client and UI/Lighting Pass Spec.md"; history: "Front Light and Weather.md".

	The sun (owner, 10 Dec 2026): every map attacks toward -Z, and at any G below 23.5 the sun stands toward -Z, in
	the attacker's face. So every front uses the far-side branch G' = 47 - G: the same height on every hour, but the
	sun comes up on the right, stands BEHIND the attacker at noon and sets on the left. Enemy tanks are lit, never
	black silhouettes against the sun.
	The moon (owner, 10 Dec 2026): Roblox puts the moon on the sun's path 12 hours later, so a winter front's moon would
	ride as low as its winter sun. Each front has a night G of its own (its real moon height on the key night, always on
	the +Z side: never ahead), blended in 17:30-18:30 and back 05:30-06:30, when sun and moon both sit on the horizon.
]]
local DayNight = require(script.Parent:WaitForChild("DayNight"))
local FL = {}

-- ============================================ presets ============================================
-- colours are {r,g,b}; Atm = {Density, Offset, Color, Decay, Glare, Haze}; Mood = {B, C, S, Tint} (added to the base
-- grade); Bloom = {Intensity, Size, Threshold}; Sun = the sun disc may show and sun rays are allowed;
-- Cloud = 0..1, how much cloud hides the moon at night. Soft (ShadowSoftness) never above 0.6: past that a tank's
-- ground shadow all but vanishes and it looks like it floats (verified 10 Dec, spec V5).
local Z = { 0, 0, 0 }
local P = {}
P.ClearSummer  = { Clock = 13,   Bright = 2.4,  Amb = { 70, 68, 62 },  Out = { 138, 136, 128 }, Top = { 255, 246, 230 }, Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.15, Exp = 0,
	Atm = { 0.28, 0.06, { 200, 212, 224 }, { 128, 140, 156 }, 0.15, 1.0 }, Mood = { 0, 0.02, 0, { 255, 250, 240 } },       Bloom = { 0.5, 24, 1.8 },  Sun = true,  Cloud = 0.1 }
P.BrokenSummer = { Clock = 13,   Bright = 2.0,  Amb = { 66, 66, 62 },  Out = { 142, 142, 136 }, Top = { 255, 248, 238 }, Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.35, Exp = 0,
	Atm = { 0.32, 0.07, { 192, 204, 214 }, { 124, 136, 148 }, 0.05, 1.4 }, Mood = { 0, 0.02, -0.02, { 252, 250, 244 } },   Bloom = { 0.45, 24, 1.9 }, Sun = true,  Cloud = 0.4 }
P.DustyHeat    = { Clock = 14,   Bright = 2.6,  Amb = { 78, 70, 58 },  Out = { 150, 138, 116 }, Top = { 255, 236, 206 }, Bot = { 24, 18, 8 }, EnvD = 1, EnvS = 0.7, Soft = 0.2, Exp = -0.05,
	Atm = { 0.36, 0.12, { 214, 196, 160 }, { 170, 140, 100 }, 0.25, 2.0 }, Mood = { 0, 0.04, -0.04, { 255, 240, 214 } },   Bloom = { 0.55, 24, 1.7 }, Sun = true,  Cloud = 0.1 }
P.FairCumulus  = { Clock = 14.5, Bright = 2.5,  Amb = { 72, 72, 66 },  Out = { 146, 146, 136 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.2,  Exp = 0,
	Atm = { 0.26, 0.05, { 196, 214, 230 }, { 110, 150, 190 }, 0.3, 0.8 },  Mood = { 0, 0.02, 0.10, { 255, 250, 238 } },    Bloom = { 0.5, 24, 1.8 },  Sun = true,  Cloud = 0.3 }
P.TropicalGlare = { Clock = 13,  Bright = 2.8,  Amb = { 80, 78, 70 },  Out = { 160, 156, 144 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.12, Exp = -0.1,
	Atm = { 0.24, 0.04, { 214, 222, 230 }, { 150, 170, 190 }, 0.5, 1.2 },  Mood = { 0.02, 0.04, -0.02, { 255, 248, 232 } }, Bloom = { 0.6, 28, 1.6 },  Sun = true,  Cloud = 0.1 }
P.TropicalHaze = { Clock = 13,   Bright = 2.2,  Amb = { 64, 70, 58 },  Out = { 140, 146, 128 }, Top = { 255, 250, 236 }, Bot = Z, EnvD = 1, EnvS = 0.9, Soft = 0.3, Exp = 0,
	Atm = { 0.38, 0.08, { 206, 214, 200 }, { 150, 160, 140 }, 0.3, 2.2 },  Mood = { 0, 0.02, -0.02, { 250, 252, 236 } },   Bloom = { 0.55, 26, 1.7 }, Sun = true,  Cloud = 0.3 }
P.Downpour     = { Clock = 13,   Bright = 1.0,  Amb = { 52, 58, 58 },  Out = { 112, 122, 120 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.6,  Exp = 0,
	Atm = { 0.5, 0.02, { 150, 162, 164 }, { 96, 108, 108 }, 0, 2.6 },      Mood = { 0, -0.02, -0.10, { 232, 242, 244 } },  Bloom = { 0.35, 20, 2.2 }, Sun = false, Cloud = 0.7 }
P.Overcast     = { Clock = 12,   Bright = 1.25, Amb = { 60, 62, 62 },  Out = { 138, 142, 140 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.6,  Exp = 0.1,
	Atm = { 0.4, 0.1, { 178, 184, 186 }, { 110, 118, 120 }, 0, 2.0 },      Mood = { 0, 0, -0.08, { 240, 244, 240 } },      Bloom = { 0.4, 24, 2.0 },  Sun = false, Cloud = 0.6 }
P.Storm        = { Clock = 15,   Bright = 1.1,  Amb = { 50, 52, 58 },  Out = { 108, 114, 126 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.6,  Exp = -0.05,
	Atm = { 0.48, 0.05, { 132, 140, 152 }, { 74, 82, 96 }, 0, 2.4 },       Mood = { 0, 0.08, -0.12, { 226, 234, 248 } },   Bloom = { 0.35, 20, 2.2 }, Sun = false, Cloud = 0.75 }
P.Fog          = { Clock = 9,    Bright = 0.9,  Amb = { 70, 72, 76 },  Out = { 150, 154, 158 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.6,  Exp = 0.15,
	Atm = { 0.58, 0, { 190, 194, 198 }, { 150, 156, 162 }, 0, 2.8 },       Mood = { 0.02, -0.04, -0.18, { 236, 240, 244 } }, Bloom = { 0.3, 30, 2.2 }, Sun = false, Cloud = 0.6 }
P.Snowfall     = { Clock = 13.5, Bright = 1.1,  Amb = { 74, 80, 92 },  Out = { 156, 162, 176 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.6,  Exp = 0.1,
	Atm = { 0.46, 0.08, { 196, 202, 212 }, { 120, 130, 148 }, 0, 2.4 },    Mood = { 0, 0.02, -0.14, { 232, 240, 255 } },   Bloom = { 0.35, 24, 2.2 }, Sun = false, Cloud = 0.7 }
P.ClearWinter  = { Clock = 11,   Bright = 2.2,  Amb = { 72, 80, 96 },  Out = { 132, 146, 172 }, Top = { 255, 232, 205 }, Bot = { 10, 14, 24 }, EnvD = 1, EnvS = 1, Soft = 0.12, Exp = -0.1,
	Atm = { 0.3, 0.04, { 198, 212, 232 }, { 150, 160, 190 }, 0.35, 0.9 },  Mood = { 0, 0.08, -0.06, { 240, 246, 255 } },   Bloom = { 0.45, 24, 2.0 }, Sun = true,  Cloud = 0 }
P.ClearCold    = { Clock = 12,   Bright = 2.1,  Amb = { 66, 68, 72 },  Out = { 128, 134, 146 }, Top = { 255, 244, 228 }, Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.15, Exp = 0,
	Atm = { 0.26, 0.05, { 196, 208, 222 }, { 130, 140, 160 }, 0.25, 0.8 }, Mood = { 0, 0.05, -0.04, { 246, 248, 255 } },   Bloom = { 0.45, 24, 1.9 }, Sun = true,  Cloud = 0.15 }
P.AutumnGold   = { Clock = 14,   Bright = 2.0,  Amb = { 68, 64, 58 },  Out = { 136, 130, 118 }, Top = { 255, 238, 210 }, Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.18, Exp = 0,
	Atm = { 0.3, 0.07, { 206, 204, 196 }, { 150, 136, 116 }, 0.25, 1.2 },  Mood = { 0, 0.06, -0.02, { 255, 242, 222 } },   Bloom = { 0.5, 24, 1.8 },  Sun = true,  Cloud = 0.2 }
P.Thaw         = { Clock = 12,   Bright = 1.3,  Amb = { 58, 60, 58 },  Out = { 128, 132, 128 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.6,  Exp = 0.05,
	Atm = { 0.44, 0.06, { 168, 172, 170 }, { 104, 108, 104 }, 0, 2.2 },    Mood = { 0, 0.04, -0.16, { 236, 240, 236 } },   Bloom = { 0.35, 24, 2.1 }, Sun = false, Cloud = 0.65 }
P.PaleSun      = { Clock = 12,   Bright = 1.7,  Amb = { 62, 64, 64 },  Out = { 132, 136, 136 }, Top = { 250, 244, 232 }, Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.4,  Exp = 0,
	Atm = { 0.36, 0.06, { 190, 196, 198 }, { 130, 136, 140 }, 0.15, 1.6 }, Mood = { 0, 0.04, -0.12, { 246, 246, 242 } },   Bloom = { 0.45, 24, 1.9 }, Sun = true,  Cloud = 0.35 }
P.SmokePall    = { Clock = 16.5, Bright = 1.4,  Amb = { 66, 56, 48 },  Out = { 132, 112, 96 },  Top = { 255, 206, 160 }, Bot = Z, EnvD = 1, EnvS = 0.7, Soft = 0.6, Exp = -0.1,
	Atm = { 0.46, 0.16, { 150, 132, 114 }, { 112, 84, 64 }, 0.1, 1.8 },    Mood = { 0, 0.10, -0.18, { 255, 234, 212 } },   Bloom = { 0.5, 26, 1.6 },  Sun = false, Cloud = 0.5 }
P.OilPall      = { Clock = 13,   Bright = 0.9,  Amb = { 48, 44, 42 },  Out = { 100, 92, 86 },   Top = { 220, 180, 140 }, Bot = Z, EnvD = 1, EnvS = 0.6, Soft = 0.6, Exp = -0.2,
	Atm = { 0.55, 0.2, { 96, 88, 82 }, { 62, 52, 46 }, 0, 2.0 },           Mood = { 0, 0.08, -0.25, { 236, 226, 214 } },   Bloom = { 0.4, 24, 1.8 },  Sun = false, Cloud = 0.8 }
P.Sandstorm    = { Clock = 15,   Bright = 1.5,  Amb = { 84, 70, 52 },  Out = { 156, 130, 96 },  Top = { 255, 210, 150 }, Bot = { 30, 20, 8 }, EnvD = 1, EnvS = 0.6, Soft = 0.6, Exp = -0.05,
	Atm = { 0.6, 0.18, { 196, 160, 112 }, { 150, 108, 64 }, 0.2, 2.6 },    Mood = { 0, 0.02, -0.10, { 255, 234, 200 } },   Bloom = { 0.4, 24, 1.9 },  Sun = false, Cloud = 0.6 }
P.Desert       = { Clock = 15,   Bright = 2.6,  Amb = { 86, 76, 62 },  Out = { 158, 146, 124 }, Top = { 255, 242, 220 }, Bot = { 28, 20, 10 }, EnvD = 1, EnvS = 0.8, Soft = 0.12, Exp = -0.1,
	Atm = { 0.32, 0.1, { 232, 214, 176 }, { 196, 160, 110 }, 0.45, 1.8 },  Mood = { 0, 0.06, -0.02, { 255, 240, 214 } },   Bloom = { 0.55, 24, 1.7 }, Sun = true,  Cloud = 0 }
-- Leningrad, September 1941 (Art Director, 10 Dec 2026; owner: "cool early-autumn light", not the sepia of AutumnGold /
-- SmokePall). Its own presets so no other front changes. A clean northern light at about 60 N: a sun only faintly warm
-- (noon 33 deg), cool sky-blue shadows and horizon, the base grade's warm tint cancelled by a cool Mood; under cloud a
-- cool grey with enough contrast not to go dead; the shelling smoke a neutral grey veil, not a brown one.
P.LenClear     = { Clock = 11,   Bright = 2.3,  Amb = { 64, 68, 76 },  Out = { 130, 138, 150 }, Top = { 255, 247, 234 }, Bot = Z, EnvD = 1, EnvS = 0.85, Soft = 0.15, Exp = 0,
	Atm = { 0.28, 0.05, { 200, 210, 222 }, { 128, 146, 170 }, 0.22, 1.1 }, Mood = { 0, 0.06, -0.06, { 238, 244, 255 } },   Bloom = { 0.45, 24, 1.9 }, Sun = true,  Cloud = 0.2 }
P.LenShowers   = { Clock = 12,   Bright = 1.4,  Amb = { 60, 64, 68 },  Out = { 140, 146, 152 }, Top = Z,                 Bot = Z, EnvD = 1, EnvS = 1,   Soft = 0.55, Exp = 0.12,
	Atm = { 0.38, 0.08, { 176, 186, 196 }, { 104, 116, 132 }, 0, 1.8 },    Mood = { 0, 0.05, -0.08, { 234, 242, 255 } },   Bloom = { 0.4, 24, 2.0 },  Sun = false, Cloud = 0.6 }
P.LenSmoke     = { Clock = 15,   Bright = 1.8,  Amb = { 64, 64, 66 },  Out = { 134, 134, 138 }, Top = { 255, 240, 220 }, Bot = Z, EnvD = 1, EnvS = 0.8, Soft = 0.4, Exp = 0,
	Atm = { 0.46, 0.14, { 178, 178, 174 }, { 120, 118, 116 }, 0.35, 2.6 }, Mood = { 0, 0.08, -0.16, { 238, 244, 252 } },  Bloom = { 0.45, 24, 1.9 }, Sun = true,  Cloud = 0.5 }  -- (0.5: a smoky night stays starless, as SmokePall's)
FL.Presets = P

-- the documentary base grade under every daylight preset (layer 1): contrast up a little, colour down a little,
-- a faint warm tint. A preset's Mood is added on top (layer 2).
FL.BASE_GRADE = { B = 0, C = 0.10, S = -0.12, Tint = { 255, 248, 236 } }

-- the shared night. nl = night light 0..1 (FL.NightLight). Brightness = BrightLo + BrightK * nl; Ambient and
-- OutdoorAmbient lerp from their no-moon to their full-moon colour by nl.
FL.NIGHT = { BrightLo = 0.25, BrightK = 0.5,
	Amb = { { 4, 5, 9 }, { 12, 14, 22 } }, Out = { { 20, 24, 36 }, { 52, 60, 86 } },
	Moon = { 128, 146, 180 },               -- ColorShift_Top at night (was 150,170,215: "lavender tanks", review bug 5)
	Soft = 0.5, SoftNoMoon = 0.6, EnvD = 0.25, EnvS = 0.3, Exp = 0,
	Atm = { 0.44, 0.05, { 40, 48, 70 }, { 22, 28, 42 }, 0, 1.3 },   -- night Density = max(0.44, 0.9 x the day state's)
	CC = { 0, 0.1, -0.45, { 176, 196, 255 } }, Bloom = { 0.8, 24, 1.3 },
	-- the night lift (owner, 10 Dec 2026: "moonlit tanks get a small lift at night so they stay readable").
	-- Tanks are painted dark (Panzergrau, 4BO green: a few % reflectance against snow's ~85 %), so no light can
	-- lift them without lifting the snow 10-20 times as much (measured: OutdoorAmbient, Ambient, ColorShift_Bottom,
	-- EnvironmentSpecularScale, a PointLight per tank). What made them pure-black blobs was the night grade: its
	-- +0.1 contrast clipped everything below about luma 12 to 0. The lift takes the contrast down to C and trims the
	-- exposure by Exp so the moonlit ground stays where it was: the darkest things (tank hulls, trunks, the sky)
	-- sit at a dark navy grey instead of pure black. Scaled by night light: Min + (1 - Min) x nl (new moon: Min).
	Lift = { C = -0.04, Exp = -0.65, Min = 0.35 } }

-- ============================================ fronts ============================================
-- G     : the Historian's GeographicLatitude (real noon sun height = 90 - |G - 23.5|). The game uses 47 - G (FL.SunG).
-- NightG: 23.5 + (90 - MoonH), the moon's real culmination height on MoonDate, on the +Z side (behind the attacker).
--         MoonH from the Astronomical Almanac's low-precision lunar formulae (about 0.3 deg), checked against
--         the NASA phases in the Historian's note (every phase agrees). See the spec, section 2.4.
-- Moon  : phase on the key nights, 0 new .. 1 full (Historian, NASA tables). Snow: snow lies on the ground.
-- States: { Name, Preset, Sky, Wx = { {WEATHER kind, rate scale <= 1} }, AM / PM weights (00-12 / 12-24 segments) }
local function S(name, preset, sky, wx, am, pm) return { Name = name, Preset = preset, Sky = sky, Wx = wx, AM = am, PM = pm or am } end
local F = {}
F.Pacific    = { G = -2,    NightG = 41.8,  MoonH = 71.7, Moon = 0,    Snow = false, States = { S("Fair", "FairCumulus", "CloudyDay", {}, 1) } }  -- tutorial: fixed 14:30, one state
F.JGuadalcanal = { G = 21,  NightG = 41.8,  MoonH = 71.7, Moon = 0.9,  Snow = false, States = { S("Fair", "FairCumulus", "CloudyDay", {}, 0.75, 0.35),
	S("Rain", "Downpour", "Stormy", { { "Drizzle", 1 } }, 0.25, 0.65) } }
-- Leningrad: September 1941 (owner, 10 Dec 2026: relit as September, no snowfall; later 10 Dec: its own cool presets LenClear / LenShowers / LenSmoke)
F.Leningrad  = { G = -33,   NightG = 77.1,  MoonH = 36.4, Moon = 0.5,  Snow = false, States = { S("Clear", "LenClear", "CloudyDay", { { "LightAsh", 1 } }, 0.45),
	S("Showers", "LenShowers", "Overcast", { { "Drizzle", 0.5 }, { "LightAsh", 0.5 } }, 0.40),
	S("SmokeHaze", "LenSmoke", "CloudyDay", { { "LightAsh", 1 }, { "Smoke", 1 } }, 0.15) } }
F.UKArnhem   = { G = -27.5, NightG = 77.1,  MoonH = 36.4, Moon = 0.15, Snow = false, States = { S("Fine", "AutumnGold", "CloudyDay", {}, 0.30),
	S("Showers", "Overcast", "Overcast", { { "Drizzle", 0.6 } }, 0.70) } }
F.Paris      = { G = -2,    NightG = 75.3,  MoonH = 38.2, Moon = 0.45, Snow = false, States = { S("Summer", "ClearSummer", "CloudyDay", {}, 0.70),
	S("OilPall", "OilPall", "Overcast", { { "Smoke", 1 }, { "LightAsh", 1 } }, 0.30) } }
F.UKArras    = { G = -6.5,  NightG = 91.4,  MoonH = 22.1, Moon = 0.9,  Snow = false, States = { S("Summer", "ClearSummer", "CloudyDay", {}, 1) } }
F.Moscow     = { G = -55,   NightG = 60.9,  MoonH = 52.6, Moon = 0.85, Snow = true,  States = { S("Blizzard", "Snowfall", "Overcast", { { "Snow", 1 } }, 0.45),
	S("Frost", "ClearWinter", "CloudyDay", {}, 0.40),
	S("Grey", "Snowfall", "Overcast", { { "LightSnow", 0.3 } }, 0.15) } }
F.Stalingrad = { G = -34,   NightG = 62.1,  MoonH = 51.4, Moon = 0.6,  Snow = false, States = { S("Smoke", "SmokePall", "Backlit", { { "Ash", 1 }, { "Smoke", 1 } }, 0.50),
	S("Clear", "AutumnGold", "CloudyDay", { { "LightAsh", 1 }, { "Smoke", 1 } }, 0.25),
	S("Rain", "Overcast", "Overcast", { { "Drizzle", 1 }, { "LightAsh", 0.3 } }, 0.15),
	S("FirstSnow", "Snowfall", "Overcast", { { "LightSnow", 1 }, { "LightAsh", 0.5 } }, 0.10) } }
F.UKCassino  = { G = 0,     NightG = 86.2,  MoonH = 27.3, Moon = 0.75, Snow = false, States = { S("SmokeDust", "SmokePall", "Overcast", { { "Smoke", 1 }, { "Dust", 0.5 }, { "LightAsh", 0.5 } }, 0.60),
	S("Spring", "ClearSummer", "CloudyDay", { { "Smoke", 1 } }, 0.40) } }
F.Tunisia    = { G = -23,   NightG = 43.2,  MoonH = 70.3, Moon = 0.75, Snow = false, States = { S("ClearCold", "ClearCold", "AridSky", { { "Dust", 0.4 } }, 0.30, 0.50),
	S("Sandstorm", "Sandstorm", "AridSky", { { "Dust", 1 } }, 0.25, 0.25),
	S("Fog", "Fog", "Overcast", {}, 0.30, 0),
	S("Rain", "Overcast", "Overcast", { { "Drizzle", 0.8 } }, 0.15, 0.25) } }
F.UKAlamein  = { G = -19,   NightG = 47.8,  MoonH = 65.7, Moon = 1.0,  Snow = false, States = { S("Desert", "Desert", "AridSky", { { "Dust", 0.4 } }, 0.75),
	S("DustCloud", "Sandstorm", "AridSky", { { "Dust", 1 } }, 0.25) } }
F.Kursk      = { G = -5.5,  NightG = 70.0,  MoonH = 43.5, Moon = 0.4,  Snow = false, States = { S("Heat", "DustyHeat", "CloudyDay", { { "Dust", 1 }, { "Smoke", 1 } }, 0.70, 0.40),
	S("Thunderstorm", "Storm", "Stormy", { { "Drizzle", 1 }, { "Smoke", 0.5 } }, 0, 0.60),
	S("LowCloud", "Overcast", "Overcast", { { "Smoke", 1 } }, 0.30, 0) } }
F.DDay       = { G = -3,    NightG = 92.5,  MoonH = 21.0, Moon = 0.9,  Snow = false, States = { S("Grey", "Overcast", "Stormy", { { "Smoke", 1 } }, 0.75, 0.45),
	S("SunnySpells", "BrokenSummer", "CloudyDay", { { "Smoke", 1 } }, 0.15, 0.45),
	S("BeachSmoke", "SmokePall", "Stormy", { { "Smoke", 1 } }, 0.10, 0.10) } }
F.Normandy   = { G = -4.5,  NightG = 68.8,  MoonH = 44.7, Moon = 0.45, Snow = false, States = { S("Showers", "Overcast", "Overcast", { { "Drizzle", 0.6 } }, 0.65),
	S("BrokenSun", "BrokenSummer", "CloudyDay", {}, 0.35) } }
F.UKCaen     = { G = -4.5,  NightG = 51.1,  MoonH = 62.4, Moon = 0.15, Snow = false, States = { S("Clear", "ClearSummer", "CloudyDay", { { "Dust", 0.5 }, { "Smoke", 1 } }, 0.80, 0.20),
	S("Thunderstorm", "Storm", "Stormy", { { "Drizzle", 1 }, { "Smoke", 0.5 } }, 0, 0.60),
	S("Broken", "BrokenSummer", "CloudyDay", { { "Smoke", 1 } }, 0.20, 0.20) } }
F.Bastogne   = { G = -50,   NightG = 65.5,  MoonH = 48.0, Moon = 0.8,  Snow = true,  States = { S("Clear", "ClearWinter", "CloudyDay", {}, 0.60),
	S("Fog", "Fog", "Overcast", { { "LightSnow", 0.3 } }, 0.20),
	S("Snowstorm", "Snowfall", "Overcast", { { "Snow", 1 } }, 0.20) } }
F.Bulge      = { G = -50,   NightG = 96.0,  MoonH = 17.5, Moon = 0.05, Snow = true,  States = { S("Fog", "Fog", "Overcast", { { "Drizzle", 0.3 } }, 0.75, 0.25),
	S("Snowfall", "Snowfall", "Overcast", { { "Snow", 1 } }, 0.15, 0.45),
	S("Clear", "ClearWinter", "CloudyDay", {}, 0.10, 0.30) } }
F.UKReichswald = { G = -43.5, NightG = 97.1, MoonH = 16.4, Moon = 0.2, Snow = true,  States = { S("Thaw", "Thaw", "Overcast", { { "Drizzle", 0.6 } }, 0.60),
	S("HeavyRain", "Storm", "Overcast", { { "Drizzle", 1 } }, 0.40) } }
F.Vienna     = { G = -28.5, NightG = 93.2,  MoonH = 20.3, Moon = 0.25, Snow = false, States = { S("Fog", "Fog", "Overcast", { { "Drizzle", 0.3 } }, 0.35, 0.05),
	S("Sleet", "Thaw", "Overcast", { { "Drizzle", 0.4 }, { "LightSnow", 0.6 } }, 0.25, 0.35),
	S("Thaw", "Thaw", "Overcast", { { "Drizzle", 0.6 }, { "Smoke", 1 } }, 0.30, 0.40),
	S("WaterySun", "PaleSun", "CloudyDay", { { "Smoke", 1 } }, 0.10, 0.20) } }
F.Berlin     = { G = -14.5, NightG = 97.1,  MoonH = 16.4, Moon = 0.75, Snow = false, States = { S("Smoke", "SmokePall", "Backlit", { { "Ash", 1 }, { "Smoke", 1 } }, 0.50),
	S("Rain", "Overcast", "Overcast", { { "Drizzle", 0.8 }, { "LightAsh", 0.5 } }, 0.35),
	S("SpringSun", "ClearSummer", "CloudyDay", { { "LightAsh", 1 }, { "Smoke", 1 } }, 0.15) } }
F.NewGuinea  = { G = 9,     NightG = 51.4,  MoonH = 62.1, Moon = 0.7,  Snow = false, States = { S("HumidSun", "TropicalHaze", "CloudyDay", {}, 0.65, 0.35),
	S("Downpour", "Downpour", "Stormy", { { "Drizzle", 1 } }, 0.20, 0.50),
	S("Steaming", "Overcast", "Overcast", {}, 0.15, 0.15) } }
F.Okinawa    = { G = 13.5,  NightG = 67.8,  MoonH = 45.7, Moon = 0.45, Snow = false, States = { S("Fair", "FairCumulus", "CloudyDay", {}, 0.60),
	S("Rains", "Downpour", "Stormy", { { "Drizzle", 1 } }, 0.40) } }
F.JShuri     = { G = 13.5,  NightG = 67.8,  MoonH = 45.7, Moon = 0.45, Snow = false, States = { S("Fair", "FairCumulus", "CloudyDay", {}, 0.75),
	S("Showers", "Overcast", "Overcast", { { "Drizzle", 0.5 } }, 0.25) } }
F.JSaipan    = { G = 15,    NightG = 30.9,  MoonH = 82.6, Moon = 0.15, Snow = false, States = { S("Fair", "FairCumulus", "CloudyDay", {}, 0.70),
	S("Showers", "Downpour", "Stormy", { { "Drizzle", 0.6 } }, 0.30) } }
F.JPeleliu   = { G = 19.5,  NightG = 30.0,  MoonH = 83.5, Moon = 0.05, Snow = false, States = { S("Glare", "TropicalGlare", "CloudyDay", {}, 0.80),
	S("Shower", "Downpour", "Stormy", { { "Drizzle", 0.8 } }, 0.20) } }
F.JLeyte     = { G = 2,     NightG = 52.2,  MoonH = 61.3, Moon = 0.3,  Snow = false, States = { S("Rain", "Downpour", "Stormy", { { "Drizzle", 1 } }, 0.60),
	S("Clearing", "TropicalHaze", "CloudyDay", {}, 0.40) } }
F.JLuzon     = { G = -11.5, NightG = 26.5,  MoonH = 87.0, Moon = 0.85, Snow = false, States = { S("DryClear", "DustyHeat", "CloudyDay", { { "Dust", 0.5 } }, 0.70),
	S("ManilaSmoke", "SmokePall", "Backlit", { { "Ash", 1 }, { "Smoke", 1 } }, 0.30) } }
F.JIwoJima   = { G = -12.5, NightG = 31.0,  MoonH = 82.5, Moon = 0.5,  Snow = false, States = { S("Fair", "ClearCold", "CloudyDay", {}, 0.70, 0.30),
	S("GreyWind", "Overcast", "Overcast", {}, 0.30, 0.70) } }
F.JKyushu    = { G = -22.5, NightG = 51.5,  MoonH = 62.0, Moon = 0.05, Snow = false, States = { S("Autumn", "AutumnGold", "CloudyDay", {}, 0.65),
	S("Rain", "Overcast", "Overcast", { { "Drizzle", 0.7 } }, 0.35) } }
F.JNagasaki  = { G = -32.5, NightG = 32.5,  MoonH = 81.0, Moon = 0.85, Snow = false, States = { S("Monsoon", "Overcast", "Overcast", {}, 0.55),
	S("ClearCold", "ClearCold", "CloudyDay", {}, 0.45) } }
F.JHiroshima = { G = -32,   NightG = 34.8,  MoonH = 78.7, Moon = 0.85, Snow = false, States = { S("ClearCold", "ClearCold", "CloudyDay", {}, 0.60),
	S("Overcast", "Overcast", "Overcast", {}, 0.40) } }
F.JTokyo     = { G = -20,   NightG = 79.5,  MoonH = 34.0, Moon = 0.05, Snow = false, States = { S("ClearWindy", "ClearCold", "CloudyDay", {}, 0.60),
	S("Rain", "Overcast", "Overcast", { { "Drizzle", 0.7 } }, 0.40) } }
F.UKGold, F.JBuna, F.TestRange = F.DDay, F.NewGuinea, F.Pacific
FL.Fronts = F

-- a front with no row of its own yet (Korea, Vietnam): one state from its map theme, today's G, a half moon
local function one(preset, sky, wx) return { G = 0, NightG = 56.5, MoonH = 57, Moon = 0.5, Snow = false, States = { S("Default", preset, sky, wx or {}, 1) } } end
FL.THEME_DEFAULT = {
	Beach = one("FairCumulus", "CloudyDay"), City = one("ClearSummer", "CloudyDay"), Snow = one("Snowfall", "Overcast", { { "Snow", 1 } }),
	Ruins = one("SmokePall", "Backlit", { { "Ash", 1 }, { "Smoke", 1 } }), Desert = one("Desert", "AridSky", { { "Dust", 0.4 } }),
	Steppe = one("ClearSummer", "CloudyDay"), Bocage = one("Overcast", "Overcast", { { "Drizzle", 0.6 } }), SnowTown = one("Snowfall", "Overcast", { { "Snow", 1 } }),
	Forest = one("Snowfall", "Overcast", { { "Snow", 1 } }), Jungle = one("TropicalHaze", "CloudyDay"), Ash = one("Overcast", "Overcast"),
}
FL.DEFAULT = one("ClearSummer", "CloudyDay")

-- ============================================ functions ============================================
local Defs
local function defs()
	if not Defs then Defs = require(script.Parent:WaitForChild("AreaDefs")) end
	return Defs
end
-- the player's real front: the Campaign attribute when that front is fought on this map (sub-campaign fronts get their
-- own light), else the map id (covers the frame between the two attribute writes)
function FL.FrontOf(areaId, campaignId)
	if not areaId then return nil, nil end
	local D = defs()
	local id = areaId
	if typeof(campaignId) == "string" and D.MapOf and D.MapOf(campaignId) == areaId then id = campaignId end
	local row = F[id]
	if not row then
		local d = D.Get(id) or D.Get(areaId)
		row = (d and FL.THEME_DEFAULT[d.Theme]) or FL.DEFAULT
	end
	return id, row
end

-- the day GeographicLatitude: the far-side branch, sun behind / beside the attacker on every map (owner, 10 Dec)
function FL.SunG(row) return row.SunG or (47 - row.G) end

local function smooth(x) x = math.clamp(x, 0, 1); return x * x * (3 - 2 * x) end
FL.Smooth = smooth
-- 0 by day .. 1 by night: the night G comes in 17:30-18:30 and goes 05:30-06:30 (sun and moon on the horizon at 18 / 06)
function FL.NightGWeight(clock)
	local h = clock % 24
	if h >= 18.5 or h <= 5.5 then return 1 end
	if h >= 6.5 and h <= 17.5 then return 0 end
	if h > 17.5 then return smooth(h - 17.5) end
	return smooth(6.5 - h)
end
function FL.GAt(row, clock)
	local w = FL.NightGWeight(clock)
	local gd, gn = FL.SunG(row), row.NightG or FL.SunG(row)
	return gd + (gn - gd) * w
end

-- moonlight reaching the ground: the phase (plus snow throwing it back), cut by cloud
function FL.NightLight(row, cloud)
	return math.clamp((row.Moon or 0.5) + (row.Snow and 0.15 or 0), 0, 1) * (1 - 0.6 * (cloud or 0))
end

-- ---- the weather on the shared clock ----
-- two segments per DayNight cycle (CYCLE / 2 = 420 s each), changing at 12:00 and 00:00 game time. Even segments
-- run 12:00 -> 24:00 (PM), odd ones 00:00 -> 12:00 (AM). Each change blends over BLEND seconds centred on the boundary.
FL.SEG = DayNight.CYCLE / 2
FL.BLEND = 90
local NOON_T = DayNight.DAY_S / 2       -- noon is this far into DayNight's day
local function hash(s)
	local h = 5381
	for i = 1, #s do h = (h * 33 + string.byte(s, i)) % 1000003 end
	return h
end
-- which state a segment has: seeded only by the front and the segment, so every client and the server agree
function FL.Pick(row, frontId, seg)
	local am = seg % 2 == 1
	local total = 0
	for _, s in row.States do total += (am and s.AM or s.PM) end
	if total <= 0 then return row.States[1] end
	local r = Random.new(hash(tostring(frontId)) * 7919 + seg):NextNumber() * total
	for _, s in row.States do
		r -= (am and s.AM or s.PM)
		if r < 0 then return s end
	end
	return row.States[#row.States]
end
function FL.Segment(t)
	t = t or workspace:GetServerTimeNow()
	local x = (t + (DayNight.OFFSET or 200) - NOON_T) / FL.SEG
	local seg = math.floor(x)
	return seg, (x - seg) * FL.SEG
end
-- ---- weather classes (the gameplay layer; the presets stay purely visual) ----
-- Vis: spotting range factor (140 studs x Vis), Hear: engine-noise range factor, Smoke: smoke-screen life factor,
-- Grounded: no aircraft for either side. Banner / Sub / Col: the battle-event card; Word: the ClockHUD word.
local CL = {}
CL.CLEAR     = { Vis = 1,    Hear = 1,    Smoke = 1,    Grounded = false, Word = nil,            Banner = "CLEARING",       Col = { 255, 222, 140 } }
CL.RAIN      = { Vis = 0.8,  Hear = 0.85, Smoke = 0.75, Grounded = false, Word = "HEAVY RAIN",     Banner = "HEAVY RAIN",     Col = { 150, 176, 196 },
	Sub = "Sight a little shorter, smoke washes out fast." }
CL.STORM     = { Vis = 0.7,  Hear = 0.7,  Smoke = 0.6,  Grounded = true,  Word = "THUNDERSTORM",   Banner = "THUNDERSTORM",   Col = { 150, 170, 210 },
	Sub = "Rain and thunder - shorter sight, engines hard to hear. Aircraft grounded." }
CL.SNOWSTORM = { Vis = 0.6,  Hear = 0.8,  Smoke = 0.75, Grounded = true,  Word = "SNOWSTORM",      Banner = "SNOWSTORM",      Col = { 200, 214, 236 },
	Sub = "Driving snow - both sides see a third less. Aircraft grounded." }
CL.FOG       = { Vis = 0.45, Hear = 1,    Smoke = 1.25, Grounded = true,  Word = "FOG",            Banner = "FOG ROLLING IN", Col = { 170, 196, 222 },
	Sub = "Both sides see less than half as far - aircraft grounded. Listen for engines." }
CL.SANDSTORM = { Vis = 0.4,  Hear = 0.6,  Smoke = 0.5,  Grounded = true,  Word = "SANDSTORM",      Banner = "SANDSTORM",      Col = { 222, 178, 112 },
	Sub = "Brown-out - both sides nearly blind past close range. Aircraft grounded." }
FL.Classes = CL
-- which states are not CLEAR (the Weather Events Proposal, 1.2), with their own title where they have one
local CLASS_OF = {
	Tunisia = { Fog = "FOG", Sandstorm = "SANDSTORM", Rain = "RAIN" }, UKAlamein = { DustCloud = { "SANDSTORM", "DUST CLOUD" } },
	Kursk = { Thunderstorm = "STORM" }, UKCaen = { Thunderstorm = "STORM" },
	Moscow = { Blizzard = { "SNOWSTORM", "BLIZZARD" } }, Bastogne = { Fog = "FOG", Snowstorm = "SNOWSTORM" }, Bulge = { Fog = "FOG", Snowfall = "SNOWSTORM" },
	Stalingrad = { Rain = "RAIN" }, Vienna = { Fog = "FOG", Sleet = { "RAIN", "SLEET" } }, UKReichswald = { HeavyRain = "RAIN" },
	-- (the tropics: DOWNPOUR)
	NewGuinea = { Downpour = { "RAIN", "DOWNPOUR" } }, Okinawa = { Rains = { "RAIN", "DOWNPOUR" } }, JGuadalcanal = { Rain = { "RAIN", "DOWNPOUR" } },
	JSaipan = { Showers = { "RAIN", "DOWNPOUR" } }, JPeleliu = { Shower = { "RAIN", "DOWNPOUR" } }, JLeyte = { Rain = { "RAIN", "DOWNPOUR" } },
}
for fid, m in CLASS_OF do
	local row = F[fid]
	if row then
		for _, s in row.States do
			local c = m[s.Name]
			if typeof(c) == "table" then s.Class, s.Title = c[1], c[2] elseif c then s.Class = c end
		end
	end
end
-- the front's own feed line for a change (sources: vault "Front Light and Weather" B1-B3, T1, K1-K2, O1); others: generic
local FEED = {
	Bulge = { FOG = "FOG over the Ardennes - no air support until it lifts." },
	Bastogne = { CLEAR = "The sky is clearing over Bastogne - the air drops can come in." },
	Tunisia = { SANDSTORM = "SANDSTORM - the panzers attacked at Sidi Bou Zid under cover of one just like it." },
	Kursk = { STORM = "Thunderstorm building over the steppe - the dust turns to mud." },
	Vienna = { FOG = "Fog over the Seregélyes fields - visibility under two hundred metres." },
}
-- the player's air calls that need flying weather (artillery, Karl, mortar smoke, AA, tanks and infantry don't)
FL.AIR_CALLS = { Recon = true, Strafe = true, GroundPound = true, Bomb = true, Carpet = true, CarpetHeavy = true, AirRaid = true,
	ProjectZ = true, Tallboy = true, AntiCAS = true }
-- stand-in states for WeatherOverride = "<CLASS>" on a front with no state of that class (tests, the admin panel)
local SYN = {
	CLEAR = S("Clear", "ClearSummer", "CloudyDay", {}, 1), RAIN = S("Rain", "Downpour", "Stormy", { { "Drizzle", 1 } }, 1),
	STORM = S("Thunderstorm", "Storm", "Stormy", { { "Drizzle", 1 } }, 1), SNOWSTORM = S("Snowstorm", "Snowfall", "Overcast", { { "Snow", 1 } }, 1),
	FOG = S("Fog", "Fog", "Overcast", {}, 1), SANDSTORM = S("Sandstorm", "Sandstorm", "AridSky", { { "Dust", 1 } }, 1),
}
for c, s in SYN do s.Class = c; s.Stand = true end
local function classOf(s) return (s and s.Class) or "CLEAR" end
FL.ClassOf = classOf
function FL.WordOf(s)
	local c = classOf(s)
	if c == "CLEAR" then return nil end
	return s.Title or CL[c].Word
end

-- WeatherOverride: "<name>" or "<name>@<server time>" -> name, at
local function override()
	local v = workspace:GetAttribute("WeatherOverride")
	if typeof(v) ~= "string" or v == "" then return nil end
	local name, at = string.match(v, "^([%w_]+)@([%d%.]+)$")
	if name then return name, tonumber(at) end
	return v, nil
end
-- a state name of this front, else a class name (any case): the front's first state of that class, else a stand-in
local function pinned(row, name)
	if not name then return nil end
	for _, s in row.States do if s.Name == name then return s end end
	local c = string.upper(name)
	if not CL[c] then return nil end
	for _, s in row.States do if classOf(s) == c then return s end end
	return SYN[c]
end
-- the weather the shared clock gives (no override)
local function natural(row, frontId, seg, into)
	if #row.States == 1 then return row.States[1], row.States[1], 0 end
	local cur = FL.Pick(row, frontId, seg)
	local half = FL.BLEND / 2
	if into < half then
		local prev = FL.Pick(row, frontId, seg - 1)
		if prev ~= cur then return prev, cur, smooth((into + half) / FL.BLEND) end
	elseif into > FL.SEG - half then
		local nxt = FL.Pick(row, frontId, seg + 1)
		if nxt ~= cur then return cur, nxt, smooth((into - FL.SEG + half) / FL.BLEND) end
	end
	return cur, cur, 0
end
-- -> stateA, stateB, mix (0 = all A .. 1 = all B), isAM, seg. Outside a change A == B and mix == 0.
-- workspace attribute WeatherOverride pins the state (look-tests, trailer captures, the admin panel): see the header.
function FL.StateAt(row, frontId, t)
	t = t or workspace:GetServerTimeNow()
	local seg, into = FL.Segment(t)
	local am = seg % 2 == 1
	local name, at = override()
	local pin = pinned(row, name)
	if pin and not at then return pin, pin, 0, am, seg end
	local A, B, mix = natural(row, frontId, seg, into)
	if pin and at then
		local half = FL.BLEND / 2
		if t >= at + half then return pin, pin, 0, am, seg end
		if t > at - half then
			local from = mix < 0.5 and A or B
			if from == pin then return pin, pin, 0, am, seg end
			return from, pin, smooth((t - at + half) / FL.BLEND), am, seg
		end
	end
	return A, B, mix, am, seg
end

-- the next weather change: boundaryTime, fromClass, toClass, fromState, toState (nil when none is coming: one state,
-- or the weather pinned). The classes can be the same (Clear -> Overcast): the caller decides what to announce.
function FL.NextChange(frontId, t, row)
	row = row or F[frontId] or FL.DEFAULT
	t = t or workspace:GetServerTimeNow()
	local name, at = override()
	local pin = pinned(row, name)
	if pin and not at then return nil end
	if pin and at then
		if t >= at + FL.BLEND / 2 then return nil end
		local s0, i0 = FL.Segment(at - FL.BLEND / 2)
		local A, B, mix = natural(row, frontId, s0, i0)
		local from = mix < 0.5 and A or B
		return at, classOf(from), classOf(pin), from, pin
	end
	if #row.States == 1 then return nil end
	local seg, into = FL.Segment(t)
	local from, to = FL.Pick(row, frontId, seg), FL.Pick(row, frontId, seg + 1)
	-- (snapped to a whole second: t - into wobbles by float error from call to call, and the announcer took each
	--  wobble for a new change - the same weather card repeated about every 10 s. The boundaries are whole seconds.)
	return math.floor(t - into + FL.SEG + 0.5), classOf(from), classOf(to), from, to
end

-- the gameplay weather now (or at t): what the server's spotting, smoke and air rules use, and the HUD shows.
-- FidOff_Weather: the old rules (Vis 1, nl 0 = the flat 16-stud night).
local OFF = table.freeze({ Vis = 1, Hear = 1, Smoke = 1, Grounded = false, nl = 0, Class = "CLEAR", Off = true })
FL.WEATHER_OFF = OFF
function FL.Gameplay(frontId, t, row)
	if workspace:GetAttribute("FidOff_Weather") then return OFF end
	row = row or F[frontId] or FL.DEFAULT
	t = t or workspace:GetServerTimeNow()
	local A, B, mix = FL.StateAt(row, frontId, t)
	local ca, cb = CL[classOf(A)], CL[classOf(B)]
	local pa, pb = P[A.Preset] or P.ClearSummer, P[B.Preset] or P.ClearSummer
	local function l(k) return ca[k] + (cb[k] - ca[k]) * mix end
	local dom = mix < 0.5 and A or B
	local w = { Vis = l("Vis"), Hear = l("Hear"), Smoke = l("Smoke"), Grounded = CL[classOf(dom)].Grounded,
		nl = FL.NightLight(row, (pa.Cloud or 0) + ((pb.Cloud or 0) - (pa.Cloud or 0)) * mix),
		Class = classOf(dom), Word = FL.WordOf(dom), State = dom.Name }
	local at, fc, tc, _, ts = FL.NextChange(frontId, t, row)
	if at then
		w.NextAt, w.FromClass, w.NextClass = at, fc, tc
		w.NextWord = tc == "CLEAR" and "CLEARING" or FL.WordOf(ts)
	end
	return w
end

-- the battle-event card for a change: title, sub, colour, feed line (house style: subtitles only, no voice)
function FL.BannerFor(frontId, fromState, toState)
	local fc, tc = classOf(fromState), classOf(toState)
	local c = CL[tc]
	local title, sub
	if tc == "CLEAR" then
		title = "CLEARING"
		sub = CL[fc].Grounded and "Visibility returning - aircraft can fly again. Expect enemy planes." or "Visibility returning - the rain is passing."
	else
		title = (toState and toState.Title) or c.Banner
		sub = c.Sub
	end
	local f = FEED[frontId] and FEED[frontId][tc]
	return title, sub, Color3.fromRGB(c.Col[1], c.Col[2], c.Col[3]), f or (title .. ": " .. sub)
end

-- a player's air call in grounded weather: the word to show ("FOG"), else nil. Never in the tutorial.
function FL.GroundedCall(id, areaId, campaignId, t)
	if not FL.AIR_CALLS[id] or not areaId then return nil end
	local d = defs().Get(areaId)
	if d and d.Tutorial then return nil end
	local fid, row = FL.FrontOf(areaId, campaignId)
	if not fid then return nil end
	local w = FL.Gameplay(fid, t, row)
	if w.Grounded then return w.Word or w.Class end
	return nil
end

-- the front's usual haze colour (its first state's): Outskirts paints the far skyline once, so it must not depend
-- on whatever weather happened to be up at build time
function FL.HazeColor(areaId, campaignId)
	local _, row = FL.FrontOf(areaId, campaignId)
	local st = row and row.States[1]
	local p = st and P[st.Preset]
	if not p then return nil end
	local c = p.Atm[3]
	return Color3.fromRGB(c[1], c[2], c[3])
end

return FL
