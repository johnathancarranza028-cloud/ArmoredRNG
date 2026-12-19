--[[
	InfantryKit (shared data) - the infantry roles' numbers (Coder, 15 Dec 2026; spec: vault "Infantry Roles and
	Trenches" §1, owner-approved 14 Dec). Read by SessionKit.InfantryRoles (server), SoldierAnim and InfantryFX (client).
	Game numbers, not metres: infantry ranges are compressed (a rifle reaches 55 studs). EST = estimate, tunable.

	Weapons (the soldier's attributes, set by Squads.Outfitter from Squads.GunBuilds): Weapon "Rifle" | "SMG",
	GunKind (build key), GunName, Action "Bolt" | "Semi" | "Auto".
]]
local K = {}

-- the SMG leader (spec §1.2): bursts at close range only
K.SMG = {
	Reach = 25,                 -- studs; beyond it he holds his fire
	Rounds = { 3, 6 },          -- rounds in a burst (the look; damage is per burst)
	Every = { 1.3, 1.9 },       -- s between bursts
	HitNear = 0.5, Near = 10,   -- 50 % per burst at 10 studs or less...
	HitFar = 0.2,               -- ...falling in a straight line to 20 % at Reach
	CoverMul = 0.5,             -- x vs a man in Cover or in a building
	Dmg = 50,
	SoftHp = 3, SoftP = 0.4,    -- soft vehicles and AT guns
	Noise = 40,
}
-- riflemen: a bolt-action rifle as before; a semi-automatic one (M1 Garand) fires faster (EST, tunable)
K.Rifle = {
	Reach = 55, Dmg = 55, Hit = 0.25, HitCover = 0.12, Noise = 45,
	Every = { Bolt = { 1.4, 2.6 }, Semi = { 1.0, 1.8 } },
}
-- rounds a minute, for the burst's look and sound only (spec §1.2; PPSh figure as the spec's source gives it)
K.RPM = {
	PPSh41 = 1250, PPS43 = 550, ThompsonM1A1 = 750, M3 = 450, StenMk2 = 550, StenMk5 = 550, MP40 = 525,
	Type100 = 450,
}
K.RPM_DEFAULT = 600
function K.RoundGap(kind) return 60 / (K.RPM[kind or ""] or K.RPM_DEFAULT) end

-- reloads (Animator's spec "Infantry reloads" in the Dig-in Defences note; owner-approved 15 Dec 2026).
-- CAP: rounds in the magazine / clip by GunKind. RELOAD: the reload's length in s, the longer (B) variant of the
-- Animator's clips. Every length is an ESTIMATE (no timed source). The Garand keeps its earlier 3.0 s reload.
-- Launchers by LauncherKind(ATName): the bazooka loaded alone, the Panzerfaust's spare drawn from his back.
K.CAP = {
	Mosin = 5, Kar98k = 5, Arisaka = 5, MAS36 = 5, LeeEnfield = 10, Garand = 8,
	PPSh41 = 71, PPS43 = 35, ThompsonM1A1 = 30, M3 = 30, StenMk2 = 32, StenMk5 = 32, MP40 = 32,
}
K.RELOAD = {
	Mosin = 3.6, Kar98k = 3.2, Arisaka = 3.2, MAS36 = 3.5, LeeEnfield = 5.4, Garand = 3.0,
	PPSh41 = 5.2, PPS43 = 4.5, ThompsonM1A1 = 3.8, M3 = 4.9, StenMk2 = 4.5, StenMk5 = 4.5, MP40 = 4.3,
	Bazooka = 3.6, Panzerfaust = 3.1,
}
K.RELOAD_DEFAULT = 3.0
function K.Cap(kind) return K.CAP[kind or ""] end
function K.ReloadLen(kind) return K.RELOAD[kind or ""] or K.RELOAD_DEFAULT end
function K.LauncherKind(atName)
	atName = tostring(atName or "")
	if atName:find("Bazooka") then return "Bazooka" end
	if atName:find("Panzerfaust") then return "Panzerfaust" end
	return nil
end

-- losing the SMG leader (spec §1.2, owner Q5 yes): the group is leaderless for T s - fire rate x FireMul, and
-- each man pops up from cover PopDelay s later. Both sides (the enemy: every man of the leader's zone).
K.Leaderless = { T = 20, FireMul = 0.75, PopDelay = 0.5 }

-- our men's incoming-fire roll: an enemy SMG man counts 2.0 within Near studs, 0.5 beyond (a rifleman 1.0)
K.Threat = { SMGNear = 2.0, SMGFar = 0.5, Near = 25 }

-- the enemy's SMG share of a zone's men, by nation and year (spec §1.4; tunable). Fronts carry a year only:
-- "mid-1943" counts from 1943 (Kursk is July 1943), "after Leyte" (Dec 1944) from 1945.
function K.SMGRatio(nation, year)
	year = tonumber(year) or 1944
	nation = tostring(nation or "")
	if nation:sub(1, 7) == "Germany" then return 0.2 end
	if nation == "USSR" then return year >= 1943 and 0.35 or 0.2 end
	if nation == "Japan" then return year >= 1945 and 0.1 or 0 end
	if nation == "France" then return 0 end           -- MAS 38 not yet sourced: rifle leaders
	return 0.2                                         -- US, UK
end
-- which leader template: the later SMG for part of the leaders, once it reached the front (tunable shares)
--   USSR PPS-43 about 1 in 3 from mid-1943; US M3 about 1 in 2 from summer 1944; UK Sten Mk V 1 in 2 from 1944
K.LATE = { USSR = { From = 1943, P = 1 / 3 }, US = { From = 1944, P = 0.5 }, UK = { From = 1944, P = 0.5 } }
function K.LeaderTemplate(nation, year)
	local L = K.LATE[tostring(nation or "")]
	if L and (tonumber(year) or 1944) >= L.From and math.random() < L.P then return "SMG_Late" end
	return "SMG"
end

return K
