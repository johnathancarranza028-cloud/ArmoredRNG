--[[
	Upgrades — the four upgrade paths bought with Supplies in the factory (Menu > UPGRADES).
	  Main   : the whole platoon        Light/Recon : light tanks
	  Medium : medium tanks             Heavy       : heavy tanks
	Profiles keeps levels per player (d.Upgrades[id]); "PlatoonSize" is the number of tank slots (d.Unlocked).
	U.Apply(unit, levels, tankType) turns levels into the unit fields the combat code reads.
]]
local U = {}
U.Trees = { "Main", "Light", "Medium", "Heavy", "SPG", "Arty" }
U.TreeInfo = {
	Main   = { Name = "MAIN", Sub = "Whole platoon", Blurb = "Sight, crew experience, supply and repairs." },
	Light  = { Name = "LIGHT / RECON", Sub = "Light tanks", Blurb = "Scouting, field repairs, speed and camouflage." },
	Medium = { Name = "MEDIUM", Sub = "Medium tanks", Blurb = "Rate of fire, shooting on the move, better shot and spare tracks." },
	Heavy  = { Name = "HEAVY", Sub = "Heavy tanks", Blurb = "More plating, spall liners, HE-frag and sidescraping." },
	SPG    = { Name = "ASSAULT GUNS", Sub = "SPGs & tank destroyers", Blurb = "Camouflage nets, rangefinding, the ambush shot, dug-in positions and a faster gun crew." },
	Arty   = { Name = "ARTILLERY", Sub = "Self-propelled artillery", Blurb = "Observers, fire direction, adjusting fire, heavier shells, gun pits and counter-battery sound ranging." },
}
-- which tank classes each path improves (for the 'your tanks in this class' count)
U.TreeTypes = { Main = { "Light", "Medium", "Heavy", "SPG", "TD", "Artillery" }, Light = { "Light" }, Medium = { "Medium" }, Heavy = { "Heavy" }, SPG = { "SPG", "TD" }, Arty = { "Artillery" } }
U.List = {
	-- (platoon slots are bought in INVENTORY, not here)
	{ Id = "Vision", Tree = "Main", Name = "Vision", Max = 3, Costs = { 350, 700, 1200 },
		Desc = "+12% sight range per level for every tank." },
	{ Id = "Commander", Tree = "Main", Name = "Tank Commander", Max = 3, Costs = { 450, 900, 1500 },
		Desc = "Head out of the cupola: the commander watches all round the tank, spots tanks farther and faster, and the gunner sweeps quicker.",
		Levels = { "360° all-round view out to 55% of sight range; tanks spotted 8% farther and 20% faster.", "All-round view to 70%; tanks 16% farther, 40% faster.", "All-round view to 85%; tanks 24% farther, 60% faster." } },
	{ Id = "Experience", Tree = "Main", Name = "Experience", Max = 3, Costs = { 500, 1000, 1600 },
		Desc = "Crews learn the enemy's tanks.",
		Levels = { "Gunners know enemy weak spots and aim tighter at them.", "Holding crews angle their hull toward known threats.", "Hit from the flank, crews back off into cover." } },
	{ Id = "Quartermaster", Tree = "Main", Name = "Quartermaster", Max = 3, Costs = { 400, 800, 1300 },
		Desc = "+10% Supplies from every kill and capture per level." },
	-- the mechanic crews: knocked-out tanks are towed in and back in the fight sooner
	{ Id = "RepairCrews", Tree = "Main", Name = "Mechanic Crews", Max = 3, Costs = { 450, 900, 1500 },
		Desc = "Knocked-out tanks are repaired and back in the fight faster: -15% repair time per level.",
		Levels = { "-15% repair time for knocked-out tanks.", "-30% repair time.", "-45% repair time." } },

	{ Id = "Recon", Tree = "Light", Name = "Recon Range", Max = 3, Costs = { 300, 650, 1100 },
		Desc = "Light tanks spot +15% farther per level, and every tank in the platoon can engage what they spot." },
	{ Id = "Mechanic", Tree = "Light", Name = "Field Mechanic", Max = 3, Costs = { 350, 700, 1200 },
		Desc = "A light tank within 15 studs speeds up friends' field repairs: 25 / 40 / 55% faster." },
	{ Id = "ScoutSpeed", Tree = "Light", Name = "Scout Speed", Max = 3, Costs = { 250, 500, 900 },
		Desc = "+8% light tank top speed per level." },
	{ Id = "Camo", Tree = "Light", Name = "Camouflage", Max = 3, Costs = { 300, 600, 1000 },
		Desc = "A parked light tank takes 20% longer to spot per level." },

	{ Id = "Gunnery", Tree = "Medium", Name = "Gunnery Drills", Max = 3, Costs = { 350, 700, 1200 },
		Desc = "-8% reload time per level for medium tanks." },
	{ Id = "Stabilizer", Tree = "Medium", Name = "Fire on the Move", Max = 3, Costs = { 300, 650, 1100 },
		Desc = "-25% accuracy penalty while driving per level." },
	{ Id = "APCR", Tree = "Medium", Name = "Hard-core Shot", Max = 2, Costs = { 600, 1200 },
		Desc = "+12% penetration within 60 studs per level (every shell type)." },
	{ Id = "SpareTracks", Tree = "Medium", Name = "Spare Tracks", Max = 2, Costs = { 300, 700 },
		Desc = "Track repairs 35% faster and +4 mm side armour per level." },

	{ Id = "Plating", Tree = "Heavy", Name = "Extra Plating", Max = 3, Costs = { 400, 800, 1300 },
		Desc = "+8% health per level for heavy tanks." },
	{ Id = "Spall", Tree = "Heavy", Name = "Spall Liners", Max = 3, Costs = { 350, 700, 1200 },
		Desc = "-20% chance per level of engine, track or barrel damage when penetrated." },
	{ Id = "HEFrag", Tree = "Heavy", Name = "HE-Frag Shells", Max = 2, Costs = { 500, 1000 },
		Desc = "+25% blast against infantry and AT guns per level." },
	{ Id = "Sidescrape", Tree = "Heavy", Name = "Sidescraping", Max = 1, Costs = { 900 },
		Desc = "Heavy tanks keep their hull angled 30° to the biggest threat." },

	{ Id = "SPGNets", Tree = "SPG", Name = "Camouflage Nets", Max = 3, Costs = { 300, 650, 1100 },
		Desc = "A parked assault gun takes 18% longer to spot per level (on top of its low profile)." },
	{ Id = "Rangefinder", Tree = "SPG", Name = "Rangefinder", Max = 3, Costs = { 350, 700, 1200 },
		Desc = "+10% sight range and 15% tighter aim per level for assault guns." },
	{ Id = "AmbushShot", Tree = "SPG", Name = "Ambush Shot", Max = 2, Costs = { 600, 1200 },
		Desc = "The first shot after 10 s of silence hits 25% harder per level." },
	{ Id = "DugIn", Tree = "SPG", Name = "Dug-in Positions", Max = 2, Costs = { 500, 1000 },
		Desc = "Holding a position, an assault gun takes 12% less damage per level." },
	{ Id = "GunCrew", Tree = "SPG", Name = "Gun Crew Drill", Max = 3, Costs = { 350, 700, 1200 },
		Desc = "-7% reload and +15% gun laying speed per level for assault guns (the mount's arc is the real one - drill can't widen it)." },

	-- self-propelled artillery (TankCombat: indirect fire missions)
	{ Id = "ForwardObs", Tree = "Arty", Name = "Forward Observers", Max = 3, Costs = { 400, 800, 1300 },
		Desc = "+12% fire-mission range per level, and a target stays plotted 3 s longer after your tanks lose sight of it." },
	{ Id = "FireDirection", Tree = "Arty", Name = "Fire Direction Centre", Max = 3, Costs = { 350, 700, 1200 },
		Desc = "Plotting boards and range tables: -18% shell scatter per level." },
	{ Id = "AdjustFire", Tree = "Arty", Name = "Adjust Fire", Max = 2, Costs = { 450, 900 },
		Desc = "The observer corrects the fall of shot: every further round at the same target lands closer.",
		Levels = { "Each round at the same target lands 15% closer (down to 40% of the scatter).", "25% closer per round." } },
	{ Id = "HowitzerDrill", Tree = "Arty", Name = "Howitzer Drill", Max = 3, Costs = { 350, 700, 1200 },
		Desc = "-8% reload per level for artillery." },
	{ Id = "HeavyHE", Tree = "Arty", Name = "Heavy HE", Max = 2, Costs = { 500, 1000 },
		Desc = "+20% blast radius and splinter damage per level." },
	{ Id = "GunPits", Tree = "Arty", Name = "Gun Pits", Max = 2, Costs = { 450, 900 },
		Desc = "Parked artillery digs in under nets: -12% damage and +20% time to spot per level." },
	{ Id = "SoundRanging", Tree = "Arty", Name = "Sound Ranging", Max = 1, Costs = { 1400 },
		Desc = "Microphones plot enemy guns by their report: any enemy gun or tank that fires in range can be shelled for 6 s, even unseen - and gets priority." },
}
U.ById = {}
for _, u in U.List do U.ById[u.Id] = u end
function U.Cost(id, currentLevel)
	local u = U.ById[id]
	if not u or currentLevel >= u.Max then return nil end
	return u.Costs[currentLevel + 1]
end

-- unit fields read by TankCombat / Armor / Battle / SquadServer
function U.Apply(u, lv, ttype)
	lv = lv or {}
	local function L(id) return lv[id] or 0 end
	u.VisionMul = 1 + 0.12 * L("Vision")
	u.AimMul = L("Experience") >= 1 and 0.7 or 1
	-- the tank commander (TankCombat.Sense / turret scan)
	local cmd = L("Commander")
	if cmd > 0 then
		u.CmdLv = cmd
		u.CmdRound = 0.4 + 0.15 * cmd          -- all-round view, as a share of sight range
		u.CmdTankRange = 1 + 0.08 * cmd        -- spotting range against vehicles
		u.CmdSpot = 1 + 0.2 * cmd              -- how fast a seen contact is identified
	else
		u.CmdLv, u.CmdRound, u.CmdTankRange, u.CmdSpot = nil, nil, nil, nil
	end
	-- knocked-out repair time (SquadServer onDestroyed)
	u.KORepairMul = 1 - 0.15 * L("RepairCrews")
	u.AngleHull = L("Experience") >= 2
	u.BackOff = L("Experience") >= 3
	if ttype == "Light" then
		u.VisionMul *= 1 + 0.15 * L("Recon")
		u.Recon = L("Recon") > 0
		u.MechanicLv = L("Mechanic")
		u.MaxSpeed = (u.MaxSpeed or 13) * (1 + 0.08 * L("ScoutSpeed"))
		if L("Camo") > 0 then u.CamoMul = 1 + 0.2 * L("Camo") end
	elseif ttype == "Medium" then
		u.ReloadMul = 1 - 0.08 * L("Gunnery")
		u.MoveSpreadMul = 1 - 0.25 * L("Stabilizer")
		if L("APCR") > 0 then u.PenBonus = 1 + 0.12 * L("APCR") end
		u.TrackRepairMul = 1 - 0.35 * math.min(1, L("SpareTracks"))
		u.SideBonus = 4 * L("SpareTracks")
	elseif ttype == "Artillery" then
		u.ArtyRangeMul = 1 + 0.12 * L("ForwardObs")
		u.ArtyKnownExtra = 3 * L("ForwardObs")
		u.ArtySpreadMul = 1 - 0.18 * L("FireDirection")
		u.ArtyAdjust = ({ [0] = 0, 0.15, 0.25 })[math.min(L("AdjustFire"), 2)]
		u.ReloadMul = 1 - 0.08 * L("HowitzerDrill")
		u.ArtyBlastMul = 1 + 0.2 * L("HeavyHE")
		u.DugInMul = 1 - 0.12 * L("GunPits")
		if L("GunPits") > 0 then u.CamoMul = 1 + 0.2 * L("GunPits") end
		u.SoundRanging = L("SoundRanging") > 0
	elseif ttype == "SPG" or ttype == "TD" then
		if L("SPGNets") > 0 then u.CamoMul = 1 + 0.18 * L("SPGNets") end
		u.VisionMul *= 1 + 0.1 * L("Rangefinder")
		u.AimMul = (u.AimMul or 1) * (1 - 0.15 * L("Rangefinder"))
		u.AmbushBonus = 0.25 * L("AmbushShot")
		u.DugInMul = 1 - 0.12 * L("DugIn")
		u.ReloadMul = 1 - 0.07 * L("GunCrew")
		-- (a drilled crew lays the gun faster; the casemate's traverse arc is the real one and never widens)
		u.CasemateBonus = nil
		u.LayMul = 1 + 0.15 * L("GunCrew")
	elseif ttype == "Heavy" then
		u.MaxHealth = math.floor((u.MaxHealth or 100) * (1 + 0.08 * L("Plating")) + 0.5)
		u.Health = u.MaxHealth
		u.SpallMul = 1 - 0.2 * L("Spall")
		u.Power = (u.Power or 1) * (1 + 0.25 * L("HEFrag"))
		if L("Sidescrape") > 0 then u.AngleHull = true end
	end
end
-- what an upgrade does right now at level n (shown in the factory)
function U.Effect(id, n)
	if n <= 0 then return nil end
	local E = {
		PlatoonSize = function() return (n + 1) .. " tanks in your platoon" end,
		Vision = function() return "+" .. 12 * n .. "% sight range" end,
		Commander = function() return "360° view to " .. (40 + 15 * n) .. "%, tanks +" .. 8 * n .. "% range, " .. 20 * n .. "% faster spotting" end,
		Experience = function() return ({ "aim at weak spots", "+ angle the hull", "+ back off when flanked" })[math.min(n, 3)] end,
		Quartermaster = function() return "+" .. 10 * n .. "% Supplies" end,
		RepairCrews = function() return "-" .. 15 * n .. "% knocked-out repair time" end,
		Recon = function() return "+" .. 15 * n .. "% spotting, shared with the platoon" end,
		Mechanic = function() return ({ 25, 40, 55 })[math.min(n, 3)] .. "% faster repairs nearby" end,
		ScoutSpeed = function() return "+" .. 8 * n .. "% top speed" end,
		Camo = function() return "+" .. 20 * n .. "% time to spot (parked)" end,
		Gunnery = function() return "-" .. 8 * n .. "% reload" end,
		Stabilizer = function() return "-" .. 25 * n .. "% moving spread" end,
		APCR = function() return "+" .. 12 * n .. "% pen under 60 studs" end,
		SpareTracks = function() return "35% faster track fix, +" .. 4 * n .. " mm sides" end,
		Plating = function() return "+" .. 8 * n .. "% health" end,
		Spall = function() return "-" .. 20 * n .. "% module damage" end,
		HEFrag = function() return "+" .. 25 * n .. "% blast" end,
		Sidescrape = function() return "hull angled 30°" end,
		SPGNets = function() return "+" .. 18 * n .. "% time to spot (parked)" end,
		Rangefinder = function() return "+" .. 10 * n .. "% sight, " .. 15 * n .. "% tighter aim" end,
		AmbushShot = function() return "first shot +" .. 25 * n .. "%" end,
		DugIn = function() return "-" .. 12 * n .. "% damage while holding" end,
		GunCrew = function() return "-" .. 7 * n .. "% reload, +" .. 15 * n .. "% laying speed" end,
		ForwardObs = function() return "+" .. 12 * n .. "% range, plotted +" .. 3 * n .. " s" end,
		FireDirection = function() return "-" .. 18 * n .. "% scatter" end,
		AdjustFire = function() return ({ "15%", "25%" })[math.min(n, 2)] .. " closer per round" end,
		HowitzerDrill = function() return "-" .. 8 * n .. "% reload" end,
		HeavyHE = function() return "+" .. 20 * n .. "% blast" end,
		GunPits = function() return "-" .. 12 * n .. "% damage, +" .. 20 * n .. "% time to spot (parked)" end,
		SoundRanging = function() return "counter-battery on enemy guns heard firing" end,
	}
	local f = E[id]
	return f and f() or nil
end
-- repair speed-up a field mechanic of level n gives (repair clocks run this many times faster)
function U.MechanicBoost(n) return n <= 0 and 1 or 1 / (1 - ({ 0.25, 0.4, 0.55 })[math.min(n, 3)]) end
return U
