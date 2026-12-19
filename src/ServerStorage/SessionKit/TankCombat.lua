local Kit = require(script.Parent.Kit)
--[[
	TankCombat — turret, sights, spotting and weapons for every armoured vehicle (player platoon = "Allied",
	enemy armour = "Axis"; same rules for both).
	  Turret traverse / gun / reload / armour come from TankCatalog (per vehicle, historical).
	  Vision: hull/driver ±60°, gunner sight ±35° around the gun, nothing above +40°, anything within 7 studs
	  is heard. Line of sight required; spotting takes time (less for big, loud tanks; more for men inside
	  buildings) and contacts are shared with nearby friendly vehicles.
	  Against armour the gunner aims for the plate he can best penetrate (Armor.AimPoints): flat driver's
	  plates, lower plates, side and rear — or the hull centre if nothing will go through.
	  Casemate vehicles (StuG, M3 GMC) only traverse the gun a few degrees: the hull turns to bring it to bear.
	  Secondary mounts (T-28 MG turrets, LVT / M3 GMC crewmen) have their own sight, arc and target.
]]
local Battle = require(script.Parent.Battle)
local Armor = Battle.Armor
local Catalog = require(game.ReplicatedStorage.Squads.TankCatalog)
local DayNight = require(game.ReplicatedStorage.Squads:WaitForChild("DayNight"))
local ZoneMapOK, ZoneMap = pcall(require, script.Parent.ZoneMap)
-- AUTO Tactics (slice 1): target choice by kill odds and platoon focus fire; short halts (SessionKit.Tactics)
local TacOK, Tactics = pcall(require, script.Parent.Tactics)
-- weather (owner, 10 Dec 2026; Weather Events Proposal 2): one shared rule for both sides. Sight x Vis, hearing x
-- Hear, the unlit night range follows the moon (nl), flares / headlights / IR cut by fog. SessionKit.Weather.
local WxOK, Wx = pcall(require, script.Parent.Weather)
local GroundSys = require(script.Parent.Ground)   -- rays go down into crater bowls and stop at their lips (step 3, 11 Dec)
local function wxNow() return WxOK and Wx.Now() or nil end
local TC = {}
-- ---------- night ----------
-- At night a crew sees almost nothing past a few lengths: only what a flare, its own headlights, the enemy's
-- headlights or a muzzle flash lights up. Engines and tracks are heard, though, and that turns the guns.
Battle.Flares = Battle.Flares or {}        -- { Pos = start, T0 = server time, Life = s }
local FLARE_FALL, FLARE_R = 2.2, 115
local function darkness()
	local tut = ZoneMapOK and ZoneMap.Def and ZoneMap.Def.Tutorial
	return DayNight.Dark(tut)
end
TC.Darkness = darkness
local function flareLit(p: Vector3)
	local now = workspace:GetServerTimeNow()
	for i = #Battle.Flares, 1, -1 do
		local f = Battle.Flares[i]
		local age = now - f.T0
		if age > f.Life then table.remove(Battle.Flares, i)
		elseif age > 0.8 then
			local fp = f.Pos - Vector3.new(0, FLARE_FALL * age, 0)
			if (Vector3.new(fp.X, p.Y, fp.Z) - p).Magnitude < FLARE_R then return true end
		end
	end
	return false
end
TC.FlareLit = flareLit
local TRAVERSE, ELEV = math.rad(26), math.rad(7)
local GUN_MIN, GUN_MAX = math.rad(-9), math.rad(28)   -- enough depression to shoot down off a ridge
local SLOW_SPEED = 5
local HULL_FOV, SIGHT_FOV, MAX_ELEV = math.rad(60), math.rad(35), math.rad(40)
local VIEW_RANGE = 140
-- the farthest anyone sees a vehicle in this weather (enemy infantry use it too: EnemyServer.nightSees)
function TC.WeatherSight()
	local W = wxNow()
	return VIEW_RANGE * (W and W.Vis or 1)
end
local SEC_FOV, SEC_RANGE = math.rad(50), 95
local Tracers = require(game.ReplicatedStorage.Squads:WaitForChild("Tracers"))
-- the colour of this vehicle's tracers (its nation; calibre for the Soviet 12.7 / 14.5 mm)
local function tracerOf(u, cal)
	local fac = (u.Spec and u.Spec.Faction) or u.Faction
	if not fac and u.Model then fac = u.Model:GetAttribute("Faction") end
	return Tracers.Color(fac, cal)
end
local SEC_WEAPONS = {
	DT        = { Burst = 5, Dmg = 40, Interval = 1.4, Spread = 1.6, Rate = 80, Fx = "MG" },
	M1919     = { Burst = 6, Dmg = 40, Interval = 1.25, Spread = 1.6, Rate = 120, Fx = "MG" },
	-- roof guns: the .50 Browning, the MG 34 on the cupola ring, the DShK
	M2HB      = { Burst = 6, Dmg = 55, Interval = 1.35, Spread = 1.4, Rate = 110, Fx = "MG" },
	MG34      = { Burst = 7, Dmg = 40, Interval = 1.2, Spread = 1.6, Rate = 120, Fx = "MG" },
	-- the Nb.Fz.'s turret guns: the older MG 13 Dreyse, 75-round drums at ~500 rounds a minute
	MG13      = { Burst = 5, Dmg = 40, Interval = 1.5, Spread = 1.7, Rate = 75, Fx = "MG" },
	DShK      = { Burst = 5, Dmg = 55, Interval = 1.5, Spread = 1.5, Rate = 90, Fx = "MG" },
	M1Carbine = { Burst = 1, Dmg = 55, Interval = 0.9, Spread = 1.1, Rate = 150, Fx = "Rifle" },
	-- a sub-turret with a real gun (SMK's front turret): fires shells, engages armour too
	K20_45    = { Cannon = true, Gun = "K20_45", Interval = 5.5, Spread = 0.3, Rate = 30 },
	-- the M3 Lee's top turret: 37 mm M6
	M6_37     = { Cannon = true, Gun = "M6_37", Interval = 4.5, Spread = 0.3, Rate = 34 },
	-- the O-I's sub-turrets: a 47 mm Type 1 and the Type 97 tank machine gun
	Type1_47  = { Cannon = true, Gun = "Type1_47", Interval = 4.0, Spread = 0.3, Rate = 32 },
	Type97MG  = { Burst = 5, Dmg = 38, Interval = 1.4, Spread = 1.7, Rate = 90, Fx = "MG" },
	-- the Char B1's hull howitzer: 75 mm SA 35, laid by turning the whole tank
	SA35_75   = { Cannon = true, Gun = "SA35_75", Interval = 9, Spread = 0.45, Rate = 20 },
	-- the Churchill Crocodile's flame projector in place of the hull Besa: 1,800 litres of fuel in the armoured
	-- trailer, about 80 one-second bursts, out to ~110 m (~100 studs here). Burns men out of cover and
	-- buildings, sets soft vehicles alight; against armour it mostly blinds and scorches
	Crocodile = { Flame = true, Range = 100, Interval = 2.6, Rate = 40, Spread = 1.2, Dmg = 160, Splash = 5, TankDmg = 14, Fuel = 80 },
}
local squadsFolder = workspace:FindFirstChild("Squads")
if not squadsFolder then squadsFolder = Instance.new("Folder"); squadsFolder.Name = "Squads"; squadsFolder.Parent = workspace end

local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function yawOf(v: Vector3) return math.atan2(-v.X, -v.Z) end
-- a casemate / towed gun's arc each way (+ yaw = to the left of the nose), with an upgrade's extra degrees; a turret
-- is all round. Many real arcs aren't symmetric (Hetzer 5 L / 11 R, M7 15 / 30: Squads.GunLimits, 16 Dec 2026).
local function arcLR(u)
	local b = u.CasemateBonus or 0
	return (u.ArcL or u.Casemate or math.pi) + b, (u.ArcR or u.Casemate or math.pi) + b
end
-- the lay clamped into the arc, how far outside it the wanted yaw was, and the arc on the wanted side
local function clampArc(u, ty)
	local l, r = arcLR(u)
	ty = wrap(ty)
	local c = math.clamp(ty, -r, l)
	return c, math.abs(ty - c), ty >= 0 and l or r
end
TC.ArcLR = arcLR
local function hullCF(u) return CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw, 0) * CFrame.Angles(u.Pitch, 0, 0) end
TC.HullCF = hullCF
local function gunCF(u, yaw, pitch)
	return hullCF(u) * u.RingC0 * CFrame.Angles(0, yaw, 0) * u.TrunRel * CFrame.Angles(pitch, 0, 0)
end
local function solve(u, p: Vector3)
	local ring = hullCF(u) * u.RingC0
	local lp = ring:PointToObjectSpace(p)
	local yaw = math.atan2(-lp.X, -lp.Z)
	-- the gun is rarely on the turret's centre line: walk the yaw until the barrel's own line passes through
	-- the target (matters at close range, where a gun offset to one side would shoot past)
	local mx = u.MuzzleRel and u.MuzzleRel.Position.X or 0
	local tp
	for _ = 1, 3 do
		tp = (ring * CFrame.Angles(0, yaw, 0) * u.TrunRel):PointToObjectSpace(p)
		local dx = tp.X - mx
		if math.abs(dx) < 0.02 or -tp.Z < 1 then break end
		yaw += math.atan2(-dx, -tp.Z)
	end
	tp = (ring * CFrame.Angles(0, yaw, 0) * u.TrunRel):PointToObjectSpace(p)
	return yaw, math.atan2(tp.Y, -tp.Z)
end
-- a contact is an enemy soldier (has Root) or an enemy vehicle (has Pos + Model in Battle.TankByModel)
-- (soldiers have a Humanoid; vehicles have Pos/Yaw and a Root part too)
local function isVehicle(c) return c.Hum == nil and c.Pos ~= nil end
local function cpos(c) if not isVehicle(c) then return c.Root.Position end return c.Pos + Vector3.new(0, (c.HullSize and c.HullSize.Y * 0.55) or 1.6, 0) end
local function gone(c) return c.Dead or c.Destroyed or (c.Root == nil and c.Pos == nil) end

-- (PerfLoad, 17 Dec 2026) gun-clearance floors per vehicle shape, worked out once (TC.Init)
local FLOOR_CACHE = {}
function TC.Init(u)
	local root, m = u.Root, u.Model
	local tm = root.TurretMotor
	local tb = m.Turret.TurretBase
	local gm = tb.GunMotor
	local barrel = m.Turret.Gun.Barrel
	u.RingC0 = tm.C0
	local ringW = root.CFrame * tm.C0
	local trunW = tb.CFrame * gm.C0
	u.TrunRel = ringW:ToObjectSpace(trunW)
	local fwd = root.CFrame.LookVector
	local half = 0.5 * (math.abs(barrel.CFrame.RightVector:Dot(fwd)) * barrel.Size.X + math.abs(barrel.CFrame.UpVector:Dot(fwd)) * barrel.Size.Y + math.abs(barrel.CFrame.LookVector:Dot(fwd)) * barrel.Size.Z)
	local tip = barrel.Position + fwd * half
	-- (where the gun tube is its own part and reaches further than the gun body, the muzzle is the tube's end)
	local function tipOf(p)
		local h = 0.5 * (math.abs(p.CFrame.RightVector:Dot(fwd)) * p.Size.X + math.abs(p.CFrame.UpVector:Dot(fwd)) * p.Size.Y + math.abs(p.CFrame.LookVector:Dot(fwd)) * p.Size.Z)
		return p.Position + fwd * h
	end
	for _, q in m.Turret.Gun:GetDescendants() do
		if q:IsA("BasePart") and q.Name:match("^GunTube") and not q.Name:match("^GunTube2") then
			local t = tipOf(q)
			if (t - barrel.Position):Dot(fwd) > (tip - barrel.Position):Dot(fwd) + 0.05 then tip = t end
		end
	end
	u.MuzzleRel = trunW:ToObjectSpace(CFrame.new(tip))
	-- a second gun in the main turret (the Maus's 75 beside the 128, the Nb.Fz.'s 37 above the 75, the M6A1's 37
	-- beside the 3-inch): its own muzzle (the template's GunTube2), ammunition, round in the breech and reload
	u.G2 = nil
	-- (u.Spec is only filled in by Armor.Setup further down: look the vehicle up by its id here)
	local spec0 = u.Spec or Catalog.Tanks[m:GetAttribute("TankId") or ""]
	if spec0 and spec0.Gun2 and Catalog.Guns[spec0.Gun2] then
		local t2 = m.Turret.Gun:FindFirstChild("GunTube2", true)
		local G2 = { Id = spec0.Gun2, Base = Catalog.Guns[spec0.Gun2], Ready = 0 }
		G2.Gun = G2.Base
		G2.Reload = G2.Base.Reload or 4
		G2.Power = G2.Base.HE or 0.5
		G2.Shells = Catalog.ShellsFor(spec0.Gun2, spec0.Faction)
		G2.APCRLeft = table.find(G2.Shells, "APCR") and 4 or 0
		G2.MuzzleRel = t2 and trunW:ToObjectSpace(CFrame.new(tipOf(t2))) or (u.MuzzleRel * CFrame.new(0.35, 0.1, 0.6))
		u.G2 = G2
	end
	u.CoaxRel = u.MuzzleRel * CFrame.new(0.28, -0.05, half * 1.1)
	-- a launcher rack on its own pitch joint (TankRig "RackMotor", the Calliope's): its frame on the turret ring at
	-- rest, so a rocket can leave from where the turned, tilted rack holds it (the server's model never turns)
	local rackM = tb:FindFirstChild("RackMotor")
	u.RackRel = rackM and ringW:ToObjectSpace(tb.CFrame * rackM.C0) or nil
	u.RackFollow = rackM and (tonumber(rackM:GetAttribute("Follow")) or 1) or nil
	u.RackRest = rackM and (tb.CFrame * rackM.C0) or nil
	u.EyeH = (ringW.Position.Y - root.Position.Y) + tb.Size.Y * 0.7
	local hs = m:GetAttribute("HullSize")
	if not hs then local _, s = m:GetBoundingBox(); hs = s end
	u.HullMG = CFrame.new(0.75, u.EyeH * 0.55, -hs.Z * 0.42)
	-- (no hull machine gun where something else took its place: the Crocodile's flame projector)
	if spec0 and spec0.NoHullMG then u.HullMG = nil end
	u.TurretYaw, u.GunPitch = 0, 0
	u.Side = u.Side or "Allied"
	Armor.Setup(u)
	-- the bow MG sits just behind the hull's own front plate: HullSize.Z includes a gun overhanging the nose, so
	-- -Z * 0.42 alone put the MG's muzzle in mid-air ahead of every long-gunned tank (Tiger 1.8 studs, T26E4 3.9)
	if u.HullMG and u.HullBox then u.HullMG = CFrame.new(0.75, u.EyeH * 0.55, math.max(u.HullBox.Lo.Z + 0.3, -hs.Z * 0.42)) end
	local spec = u.Spec
	u.Gun = u.GunData or Catalog.Guns.F34
	u.Reload = u.Gun.Reload or m:GetAttribute("ReloadTime") or 8
	u.Power = u.Gun.HE or m:GetAttribute("Power") or 1
	-- ammunition: the shells this gun carries; a handful of APCR per sortie
	u.BaseGun = u.Gun
	u.Shells = Catalog.ShellsFor((spec and spec.Gun) or u.Gun, spec and spec.Faction)
	u.APCRLeft = table.find(u.Shells, "APCR") and 4 or 0
	TC.SmokeInit(u)
	u.Shell = nil
	TC.UseShell(u, TC.APType(u))
	if u.G2 then u.G2.Shell = nil; TC.UseShell2(u, TC.APType2(u)) end
	u.Traverse = math.rad((spec and spec.Traverse) or m:GetAttribute("Traverse") or 26)
	u.Casemate = spec and spec.Casemate and math.rad(spec.Casemate) or nil
	u.ArcL = u.Casemate and math.rad(spec.CasemateL or spec.Casemate) or nil
	u.ArcR = u.Casemate and math.rad(spec.CasemateR or spec.Casemate) or nil
	-- elevation speed: 7 deg/s for every gun unless the catalog gives one (no sourced per-tank figures yet)
	u.ElevRate = spec and spec.ElevRate and math.rad(spec.ElevRate) or nil
	u.NightSight = spec and spec.NightSight == true or nil
	-- how far the gun may tilt and still look seated in its mount: a casemate gun's barrel pivots inside a fixed
	-- mantlet, so big angles pull it out of the hull (spec.Elev / spec.Depress override, in degrees)
	-- (every armed catalog entry has its real Elev / Depress from Squads.GunLimits since 16 Dec 2026; the per-template
	--  overrides - KV-2, KV-1 L-11 - are gone, and the nation defaults below are only a fallback for a new vehicle)
	local lim = {}
	-- a turret gun's real limits by nation (their gun mounts): German -8/+20, Soviet -5/+25 (the T-34 / KV
	-- mounts), American -10/+25 (Sherman; the Stuart's -10/+20 is close), Japanese -15/+20, French / British -10/+20.
	-- (self-propelled artillery keeps its high-angle mount; casemates their own few degrees)
	local NAT = { Germany = { 20, 8 }, USSR = { 25, 5 }, US = { 25, 10 }, Japan = { 20, 15 }, France = { 20, 10 }, UK = { 20, 10 }, Hungary = { 20, 8 } }
	if not lim[1] and spec and spec.Type ~= "Artillery" and not spec.Casemate then lim = NAT[spec.Faction or ""] or lim end
	u.GunMax = math.rad((spec and spec.Elev) or lim[1] or (u.Casemate and 12) or math.deg(GUN_MAX))
	u.GunMin = -math.rad((spec and spec.Depress) or lim[2] or (u.Casemate and 4) or -math.deg(GUN_MIN))
	u.MaxHealth = (spec and spec.Health) or m:GetAttribute("MaxHealthStat") or 100
	u.Health = u.Health or u.MaxHealth
	u.Known, u.SpotAcc, u.Visible = {}, {}, {}
	-- how hard it is to spot: a low assault gun is stealthier than a medium tank; tall SPGs barely; heavies stand out
	local ty = spec and spec.Type
	local tall = u.HullSize and u.HullSize.Y or 4
	if ty == "SPG" or ty == "TD" or ty == "Artillery" then u.StealthMul = tall < 4.2 and 1.3 or 1.1
	elseif ty == "Heavy" then u.StealthMul = 0.85
	elseif ty == "Light" then u.StealthMul = 1.1
	else u.StealthMul = 1 end
	-- assault guns hunt armour: the main gun ignores infantry
	u.TanksOnly = ty == "SPG"
	u.CannonReady, u.MGReady, u.HullMGReady = 0, 0, 0
	u.ScanSide, u.ScanHold = 1, 0
	u.NextSense = os.clock() + math.random() * 0.2
	u.LastTY, u.LastGP = nil, nil
	for _, sec in u.Secondaries or {} do
		sec.Yaw = sec.RestYaw or 0; sec.Known = {}; sec.Acc = {}; sec.NextFire = 0; sec.ScanDir = 1; sec.LastSet = sec.Yaw
		sec.W = SEC_WEAPONS[sec.Spec.Weapon] or SEC_WEAPONS.DT
		sec.ArcC = math.rad(sec.Spec.Arc[1]); sec.ArcH = math.rad(sec.Spec.Arc[2])
		-- start inside the arc (it never leaves it, so it never swings through a dead zone)
		if sec.ArcH < math.pi then
			sec.Yaw = sec.ArcC + math.clamp(wrap(sec.Yaw - sec.ArcC), -sec.ArcH, sec.ArcH); sec.LastSet = sec.Yaw
			if sec.Motor then sec.Motor.C0 = sec.C0 * CFrame.Angles(0, sec.Yaw - (sec.RestYaw or 0), 0) end
		end
	end
	-- main gun depression limits by bearing (it mustn't dip into the hull or other turrets)
	if spec and spec.PitchFloor then
		u.PitchFloor = {}
		for _, z in spec.PitchFloor do table.insert(u.PitchFloor, { math.rad(z[1]), math.rad(z[2]), math.rad(z[3]) }) end
	end
	-- and wherever the gun looks, it may not dip into its own hull: at each turret bearing the lowest pitch at
	-- which the barrel, from the trunnion out to the muzzle, clears the hull (glacis, engine deck, fenders,
	-- stowage). Measured off the model itself, so every tank gets its own. (spec.PitchFloor zones still apply.)
	if not (spec and spec.Type == "Artillery") then
		local hullParts = {}
		local turret = m:FindFirstChild("Turret")
		for _, q in m:GetDescendants() do
			if q:IsA("BasePart") and q ~= root and q.Transparency < 0.9 and not (turret and q:IsDescendantOf(turret))
				and not q:FindFirstAncestor("Secondary") and not q:FindFirstAncestor("HatchCrew") and q.Name ~= "Track" then
				table.insert(hullParts, q)
			end
		end
		-- (PerfLoad, 17 Dec 2026: the floors depend only on the vehicle's own shape, so they are worked out once per
		--  shape and reused. The key holds the tank id, the gun limits and mount, the barrel's pose and size and every
		--  hull part's name, place, turn and size relative to the hull: a tank with anything added, moved or missing
		--  gets its own rays. Before, every spawn cast them: 2-23 ms a tank, about 0.1-0.15 s for a whole front.
		--  Studio switch: workspace PerfLoadOff = true casts every time; GunLimitLog always casts, to print)
		local floorKey
		if #hullParts > 0 and u.MuzzleRel and typeof(u.Template) == "Instance" and not workspace:GetAttribute("PerfLoadOff") and not workspace:GetAttribute("GunLimitLog") then
			-- (the template the vehicle was cloned from, not the live clone's part positions: those drift by a
			--  millimetre or so between spawns once physics has run, so no two keys ever matched)
			local function v3(v) return v and string.format("%.4f,%.4f,%.4f", v.X, v.Y, v.Z) or "-" end
			local function cfs(cf)
				if not cf then return "-" end
				local t = { cf:GetComponents() }
				-- (place in hundredths, turn in thousandths, as whole numbers: never "-0", and the float noise
				--  between spawns doesn't split one shape into two keys)
				for i, x in t do t[i] = math.round(x * (i <= 3 and 100 or 1000)) + 0 end
				return table.concat(t, ",")
			end
			local gunF = turret and turret:FindFirstChild("Gun")
			local bp = gunF and require(game.ReplicatedStorage.Squads.RigPivot).BorePart(gunF)
			local tb = turret and turret:FindFirstChild("TurretBase")
			local ks = { u.Template:GetFullName(), tostring(m:GetAttribute("TankId")), string.format("%.6f,%.6f", u.GunMin, u.GunMax), cfs(CFrame.new(u.MuzzleRel.Position)), cfs(u.RingC0), cfs(u.TrunRel),
				tostring(gunF and gunF:GetAttribute("TubeRadius")), bp and (bp.Name .. v3(bp.Size)) or "-", tb and v3(tb.Size) or "-", tostring(#hullParts) }
			for _, q in hullParts do table.insert(ks, q.Name .. v3(q.Size)) end
			floorKey = table.concat(ks, "|")
		end
		local cached = floorKey and FLOOR_CACHE[floorKey]
		if cached then
			u.PitchFloor = u.PitchFloor or {}
			for _, f in cached do table.insert(u.PitchFloor, { f[1], f[2], f[3] }) end
			if #u.PitchFloor == 0 then u.PitchFloor = nil end
		elseif #hullParts > 0 and u.MuzzleRel then
			local nZones = u.PitchFloor and #u.PitchFloor or 0
			local was = {}
			for i, q in hullParts do was[i] = q.CanQuery; q.CanQuery = true end
			local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = hullParts
			local len = u.MuzzleRel.Position.Magnitude
			local hcf = root.CFrame
			u.PitchFloor = u.PitchFloor or {}
			local STEP = 15
			-- (17 Dec 2026: the tube has a thickness - rays along its underside, sides and top as well as its axis,
			--  every 5 degrees of bearing, and up to the gun's full elevation, not just level: a single centre-line
			--  ray every 7.5 degrees, stopping at 0, let the barrel through the Ka-Mi's and Ka-Chi's rear funnels, the
			--  KV-220's rear deck and the M24's travel lock, and 0.2-0.5 studs into the rear decks of the Chi-Ri, Black
			--  Prince, Comet, Cromwell, Valentine and Tiger at full depression - Builder sweep, 16 Dec)
			-- (the tube's own radius: many Barrel meshes have the mantlet or breech baked in, so their box says nothing;
			--  the thinnest side, at most 0.15 - a 75-88 mm tube is about 0.2-0.3 studs across. The side rays start a
			--  third of the way out, past the mantlet, so they don't catch the hull right beside the gun mount)
			local gunF = m.Turret.Gun
			local bp = require(game.ReplicatedStorage.Squads.RigPivot).BorePart(gunF)
			local rr = 0.12
			if bp then local s = bp.Size; rr = math.clamp(math.min(s.X, s.Y, s.Z) / 2, 0.05, 0.15) end
			local mx, my = u.MuzzleRel.Position.X, u.MuzzleRel.Position.Y
			local z1 = math.max(0.4, len * 0.33)
			-- (the tube's real profile, measured off the tube itself: rays across it at stations along the bore,
			--  re-centred on the chord each time. The smallest side of the barrel's box took in the muzzle brake and
			--  any baked-in mantlet - the Ferdinand's 0.18 against a real 0.12 cost it half a degree of depression - Tester,
			--  v2500. Three lengths: the tube's root, its middle and the muzzle (brake included), so a wider brake
			--  still clears. A `TubeRadius` attribute on Turret.Gun overrides the whole tube. Unmeasurable: the box rule)
			local segs
			local tubeR = gunF:GetAttribute("TubeRadius")
			if type(tubeR) == "number" then
				segs = { { z1, len + 0.2, math.clamp(tubeR, 0.02, 0.4) } }
			elseif bp then
				local tw = hcf * u.RingC0 * u.TrunRel
				local mrp = RaycastParams.new(); mrp.FilterType = Enum.RaycastFilterType.Include; mrp.FilterDescendantsInstances = { bp }
				local wasQ = bp.CanQuery; bp.CanQuery = true
				local function chord(p, a)
					local h1 = workspace:Raycast(p + a * 1.5, -a * 3, mrp)
					local h2 = workspace:Raycast(p - a * 1.5, a * 3, mrp)
					if h1 and h2 then return (h1.Position - h2.Position).Magnitude, (h1.Position + h2.Position) / 2 end
				end
				local function radiusAt(f)
					local p = (tw * CFrame.new(mx, my, -f * len)).Position
					local up, rt = tw.UpVector, tw.RightVector
					local w1, c1 = chord(p, up); if not w1 then return nil end
					p += up * (c1 - p):Dot(up)
					local w2, c2 = chord(p, rt); if not w2 then return nil end
					p += rt * (c2 - p):Dot(rt)
					return math.max(w2, chord(p, up) or 0) / 2
				end
				local function seg(fs, useMax)
					local got = {}
					for _, f in fs do local r = radiusAt(f); if r and r > 0.015 then table.insert(got, r) end end
					if #got < 2 then return rr end
					table.sort(got)
					return math.clamp(useMax and got[#got] or got[math.ceil(#got / 2)], 0.03, 0.25)
				end
				local zA, zB = math.max(z1, len * 0.66), math.max(z1, len * 0.9)
				segs = { { z1, zA, seg({ 0.42, 0.52, 0.62 }) }, { zA, zB, seg({ 0.7, 0.79, 0.88 }) }, { zB, len + 0.2, seg({ 0.92, 0.96, 0.99 }, true) } }
				bp.CanQuery = wasQ
			else
				segs = { { z1, len + 0.2, rr } }
			end
			-- (a length with the same radius as the next is one length)
			for i = #segs - 1, 1, -1 do
				if math.abs(segs[i][3] - segs[i + 1][3]) < 0.01 then segs[i] = { segs[i][1], segs[i + 1][2], math.max(segs[i][3], segs[i + 1][3]) }; table.remove(segs, i + 1) end
			end
			for i = #segs, 1, -1 do if segs[i][2] - segs[i][1] < 0.02 then table.remove(segs, i) end end
			for _, sg in segs do sg[3] += 0.03 end
			local SIDES = { Vector2.new(0, -1), Vector2.new(-1, 0), Vector2.new(1, 0), Vector2.new(0, 1) }
			local function rays(b, p, each)
				local t = hcf * u.RingC0 * CFrame.Angles(0, math.rad(b), 0) * u.TrunRel * CFrame.Angles(math.rad(p), 0, 0)
				local from = (t * CFrame.new(mx, my, -0.4)).Position
				if each(from, (t * CFrame.new(mx, my, -len - 0.2)).Position - from) then return true end
				for _, sg in segs do
					for _, o in SIDES do
						local a = (t * CFrame.new(mx + o.X * sg[3], my + o.Y * sg[3], -sg[1])).Position
						local c = (t * CFrame.new(mx + o.X * sg[3], my + o.Y * sg[3], -sg[2])).Position
						if each(a, c - a) then return true end
					end
				end
				return false
			end
			-- (the gun's own housing: a hull part whose box holds the trunnion, or the barrel's root just out of it at
			--  any bearing, is what the gun sits in - a turret collar or superstructure modelled in the hull, or a mesh
			--  whose box is far bigger than it looks. It can't be what the gun must clear: the Ka-Chi's collar meshes
			--  held its gun at full elevation nearly all the way round)
			local housing = {}
			local roots = { (hcf * u.RingC0 * u.TrunRel).Position }
			for b = 0, 345, 15 do table.insert(roots, (hcf * u.RingC0 * CFrame.Angles(0, math.rad(b), 0) * u.TrunRel * CFrame.new(mx, my, -0.4)).Position) end
			-- (not a whole-hull mesh, whose box takes in the turret too: the M3 Stuart's)
			local tbS = turret and turret:FindFirstChild("TurretBase") and turret.TurretBase.Size or Vector3.new(3, 3, 3)
			local big = 2 * math.max(tbS.X, tbS.Y, tbS.Z)
			for _, q in hullParts do
				local hs = q.Size / 2 + Vector3.new(0.05, 0.05, 0.05)
				if math.max(q.Size.X, q.Size.Y, q.Size.Z) > big then continue end
				for _, w in roots do
					local l = q.CFrame:PointToObjectSpace(w)
					if math.abs(l.X) <= hs.X and math.abs(l.Y) <= hs.Y and math.abs(l.Z) <= hs.Z then housing[q] = true break end
				end
			end
			if next(housing) then
				local keep = {}
				for _, q in hullParts do if not housing[q] then table.insert(keep, q) end end
				rp.FilterDescendantsInstances = keep
			end
			for b = -180, 180 - STEP, STEP do
				local floor = u.GunMin
				for p = math.deg(u.GunMin), math.deg(u.GunMax), 1 do
					local clear = true
					for _, db in { 0, STEP / 3, 2 * STEP / 3 } do
						-- (from a little out of the mantlet to just past the muzzle, along the barrel's own line)
						if rays(b + db, p, function(o, d) return workspace:Raycast(o, d, rp) ~= nil end) then clear = false break end
					end
					if clear then floor = math.rad(p); break end
					floor = math.rad(p + 1)
				end
				if floor > u.GunMin + 1e-3 then table.insert(u.PitchFloor, { math.rad(b), math.rad(b + STEP), math.min(floor + math.rad(1), u.GunMax) }) end
			end
			for i, q in hullParts do q.CanQuery = was[i] end
			if floorKey then
				local list = {}
				for i = nZones + 1, #u.PitchFloor do local f = u.PitchFloor[i]; table.insert(list, { f[1], f[2], f[3] }) end
				FLOOR_CACHE[floorKey] = list
			end
			if #u.PitchFloor == 0 then u.PitchFloor = nil end
			if workspace:GetAttribute("GunLimitLog") then
				local z = {}
				for _, f in u.PitchFloor or {} do table.insert(z, string.format("%.0f=%.0f", math.deg(f[1]), math.deg(f[3]))) end
				local hz = {}
				for q in housing do table.insert(hz, q.Name) end
				local tz = {}
				for _, sg in segs do table.insert(tz, string.format("%.2f", sg[3] - 0.03)) end
				print(string.format("[GunLimits] %s %.0f/+%.0f floors %s%s tube %s", m:GetAttribute("TankId") or "?", math.deg(u.GunMin), math.deg(u.GunMax), table.concat(z, " "), #hz > 0 and (" (housing: " .. table.concat(hz, ",") .. ")") or "", table.concat(tz, "/")))
			end
		end
	end
	Battle.Tanks[u] = true; Battle.TankByModel[m] = u
	-- the crew (Combat.Crew): who's aboard and in which seat
	Battle.Crew.Init(u)
	m:SetAttribute("Health", math.floor(u.Health + 0.5)); m:SetAttribute("MaxHealth", u.MaxHealth)
	m:SetAttribute("Side", u.Side)
end
-- ---------- ammunition ----------
local function hasShell(u, sh) return u.Shells ~= nil and table.find(u.Shells, sh) ~= nil end
-- the anti-tank round to load: whichever of the gun's AP / APHE / HEAT rounds goes through the most armour
-- (the short 75's hollow charge beats its low-velocity APHE; a long 75's PzGr 39 beats its Gr 38 Hl)
function TC.APType(u)
	local best, bp
	for _, sh in { "APHE", "AP", "HEAT" } do
		if hasShell(u, sh) then
			local g = u.BaseGun and Catalog.ShellGun(u.BaseGun, sh)
			local p = g and g.Pen or 0
			if not bp or p > bp then best, bp = sh, p end
		end
	end
	return best or "AP"
end
function TC.UseShell(u, sh)
	if not sh or u.Shell == sh or not u.BaseGun then return end
	if sh == "APCR" and (u.APCRLeft or 0) <= 0 then sh = TC.APType(u) end
	u.Shell = sh
	u.Gun = Catalog.ShellGun(u.BaseGun, sh)
	if u.Model and u.Model.Parent then u.Model:SetAttribute("Shell", sh) end
end
local function heOr(u) return hasShell(u, "HE") and "HE" or TC.APType(u) end
-- the second gun's rounds (its own breech, its own choice of shell)
function TC.APType2(u)
	local G2 = u.G2
	if not G2 then return nil end
	local best, bp
	for _, sh in { "APHE", "AP", "HEAT" } do
		if table.find(G2.Shells, sh) then
			local g = Catalog.ShellGun(G2.Base, sh)
			local p = g and g.Pen or 0
			if not bp or p > bp then best, bp = sh, p end
		end
	end
	return best or G2.Shells[1] or "AP"
end
function TC.UseShell2(u, sh)
	local G2 = u.G2
	if not G2 or not sh or G2.Shell == sh or not table.find(G2.Shells, sh) then return end
	G2.Shell = sh
	G2.Gun = Catalog.ShellGun(G2.Base, sh) or G2.Base
	if u.Model and u.Model.Parent then u.Model:SetAttribute("Shell2", sh) end
end
-- ---------- smoke ----------
-- What each vehicle had for laying its own smoke (refilled at the base camp):
--   NbK   - the German Nebelkerzenabwurfvorrichtung 39: three 90 mm smoke-candle tubes each side of the turret
--           (StuG: on the superstructure front), fired electrically from inside - Pz III / IV, Tiger, Panther D and
--           StuG III G from 1942 until mid-1943. Six candles in all: two salvos of three (the left trio, then the
--           right), each throwing three bursts that join into a wall across the threat.
--   NVW   - the Nahverteidigungswaffe in the turret roof (Panther A/G, Tiger II, Jagdpanther, Jagdtiger, 1944):
--           a breech-loaded 92 mm launcher firing single smoke grenades out to the side of the threat: three.
--   Mortar- the US 2-inch M3 smoke mortar in the turret roof of the later Shermans and the M24: single smoke
--           bombs lobbed well out in front: four.
--   BDSh  - the Soviet smoke canisters strapped to the back of the T-34 (from 1942), IS-2 and ISU-152: lit from
--           inside, they pour out a long-lasting cloud behind the tank - for breaking off under fire: two.
--   Anything else carried no smoke launcher and gets no smoke.
local SMOKE_OF = {
	PzIIIL = "NbK", PzIIIM = "NbK", PzIIIN = "NbK", PzIVF2 = "NbK", PzIVG = "NbK", Tiger = "NbK", TigerE = "NbK",
	Panther = "NbK", StuGG = "NbK", StuH42 = "NbK",
	PantherA = "NVW", PantherG = "NVW", PantherSperber = "NVW", TigerII = "NVW", Jagdpanther = "NVW", Jagdtiger = "NVW",
	M4A1_76W = "Mortar", M4A3_76W = "Mortar", M4A3E8 = "Mortar", Jumbo = "Mortar", Jumbo75 = "Mortar", M24 = "Mortar",
	Cromwell = "Mortar", ChurchillVII = "Mortar", Crocodile = "Mortar", Comet = "Mortar", BlackPrince = "Mortar",
	T34_1942 = "BDSh", T34_1943 = "BDSh", T3485 = "BDSh", IS2 = "BDSh", ISU152 = "BDSh",
}
local SMOKE_KIT = {
	NbK = { Charges = 2, Name = "smoke dischargers" },
	NVW = { Charges = 3, Name = "close-defence launcher" },
	Mortar = { Charges = 4, Name = "2-inch smoke mortar" },
	BDSh = { Charges = 2, Name = "smoke canisters" },
}
TC.SmokeOf, TC.SmokeKit = SMOKE_OF, SMOKE_KIT
function TC.SmokeInit(u)
	local id = u.Model and u.Model:GetAttribute("TankId")
	local spec = u.Spec
	u.SmokeKind = SMOKE_OF[id or ""]
	if not u.SmokeKind or (spec and spec.Static) then u.SmokeKind = nil; return end
	u.SmokeMax = SMOKE_KIT[u.SmokeKind].Charges
	u.SmokeLeft = u.SmokeLeft or u.SmokeMax
	if u.Model then u.Model:SetAttribute("SmokeKind", u.SmokeKind); u.Model:SetAttribute("SmokeLeft", u.SmokeLeft); u.Model:SetAttribute("SmokeMax", u.SmokeMax) end
end
function TC.SmokeRefill(u)
	if u.SmokeMax and (u.SmokeLeft or 0) < u.SmokeMax then
		u.SmokeLeft = u.SmokeMax
		if u.Model then u.Model:SetAttribute("SmokeLeft", u.SmokeLeft) end
	end
end
local function dirOf(y) return Vector3.new(-math.sin(y), 0, -math.cos(y)) end
-- lay smoke toward the threat (the tank's target, else the nearest enemy it knows of, else where its gun points)
function TC.Smoke(u)
	if u.Destroyed or not u.SmokeKind then return false, "no smoke" end
	if (u.SmokeLeft or 0) <= 0 then return false, "out of smoke" end
	local now = os.clock()
	if now < (u.SmokeReady or 0) then return false, "reloading" end
	local threat = u.Target
	if threat and gone(threat) then threat = nil end
	if not threat then
		local bd
		for c, t in u.Known or {} do
			if not gone(c) and now - t < 20 then
				local d = (cpos(c) - u.Pos).Magnitude
				if not bd or d < bd then threat, bd = c, d end
			end
		end
	end
	local hs = u.HullSize or Vector3.new(3, 2.5, 6)
	-- the dischargers, launcher and mortar are fixed to the turret: they throw their smoke out in front of it,
	-- wherever the turret is pointing at that moment
	local b = u.Yaw + (u.TurretYaw or 0)
	local tf = dirOf(b)
	local tfront = u.Pos + tf * (hs.Z * 0.25) + Vector3.new(0, (u.EyeH or 2.5) + 0.1, 0)
	local kind = u.SmokeKind
	local rp = TC.SightParams()
	local ex = rp.FilterDescendantsInstances; table.insert(ex, u.Model)
	local sq = workspace:FindFirstChild("Squads"); if sq then table.insert(ex, sq) end
	rp.FilterDescendantsInstances = ex
	local function ground(p)
		local h = workspace:Raycast(Vector3.new(p.X, u.Pos.Y + 18, p.Z), Vector3.new(0, -40, 0), rp)
		return h and h.Position.Y or u.Pos.Y
	end
	local clouds = {}
	-- the launch point: the turret roof, or the side of the turret the discharger trio sits on
	local top = u.Pos + Vector3.new(0, (u.EyeH or 2.5) + 0.2, 0)
	local function cloud(at, r, life, delay, grow, from)
		local gy = ground(at)
		local p = Vector3.new(at.X, gy + r * 0.45, at.Z)
		-- (the life the weather gave it goes to the client too: Battle.AddSmoke)
		local sc = Battle.AddSmoke(p, r, life, delay, grow)
		table.insert(clouds, { p, r, sc and sc.Life or life, delay, grow, gy, from or top })
	end
	if kind == "NbK" then
		-- one trio per press (left side first, then right): three candles lobbed high and far, bursting side by
		-- side into one wall across the threat
		local side = (u.SmokeLeft == u.SmokeMax) and -1 or 1
		local tw = math.max(0.8, hs.X * 0.32)
		-- (the trio sits on the turret's front corner, angled out ahead of it)
		local sideP = top + tf:Cross(Vector3.yAxis) * side * tw + tf * (hs.Z * 0.12) - Vector3.new(0, 0.4, 0)
		for k, a in { -18, 0, 18 } do cloud(u.Pos + dirOf(b + math.rad(a + side * 6)) * 18, 6.5, 30, 1.0 + (k - 1) * 0.07, 2.5, sideP) end
	elseif kind == "NVW" then
		cloud(u.Pos + tf * 12, 6.5, 26, 0.8, 2.5, tfront)
	elseif kind == "Mortar" then
		cloud(u.Pos + tf * 26, 7, 30, 1.4, 2.5, tfront)
	elseif kind == "BDSh" then
		cloud(u.Pos - dirOf(u.Yaw) * (hs.Z * 0.6), 7, 42, 0.3, 5)
	end
	u.SmokeLeft -= 1
	u.SmokeReady = now + 2
	u.Model:SetAttribute("SmokeLeft", u.SmokeLeft)
	-- where it leaves the vehicle: the turret top (dischargers, mortar, launcher, hatch) or the back deck
	local from = kind == "BDSh" and (u.Pos - dirOf(u.Yaw) * (hs.Z * 0.48) + Vector3.new(0, hs.Y * 0.7, 0))
		or tfront
	Battle.Fx("TankSmoke", u.Model, kind, kind == "NbK" and clouds[1][7] or from, clouds)
	return true, SMOKE_KIT[kind].Name
end
function TC.Remove(u)
	Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil
end

-- ---------- sensing ----------
local function sightParams()
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local A = Battle.Area()
	local list = { A:FindFirstChild("Zones") }
	-- people standing about don't block a gunner's sight
	for _, pl in game:GetService("Players"):GetPlayers() do if pl.Character then table.insert(list, pl.Character) end end
	for _, g in Battle.Glass do table.insert(list, g) end
	local bf = Kit.Map("Buildings")
	if bf then
		for _, b in bf:GetChildren() do local n = b:FindFirstChild("Nav"); if n then table.insert(list, n) end end
	end
	-- (a wreck's invisible driving boxes don't hide what's behind its real shape)
	for _, x in Battle.Colliders() do table.insert(list, x) end
	rp.FilterDescendantsInstances = list
	return rp
end
TC.SightParams = sightParams
local function hostiles(u)
	return function()
		return coroutine.wrap(function()
			if u.Side ~= "Axis" and not u.TanksOnly then for s in Battle.Soldiers do coroutine.yield(s) end end
			-- Axis tanks hunt the friendly infantry of an Advance too
			if u.Side == "Axis" and not u.TanksOnly then for s in Battle.Allies do if not s.Dead and not s.InSafe then coroutine.yield(s) end end end   -- (not our men in the base camp: Fix15)
			for o in Battle.Tanks do if o ~= u and not o.Destroyed and o.Side ~= u.Side and not o.InSafe then coroutine.yield(o) end end
		end)
	end
end
local function canSeeContact(rp, eye, c, selfModel)
	local p = cpos(c)
	-- (nobody sees through a smoke screen)
	if Battle.SmokeBlocks(eye, p) then return false end
	local hit = GroundSys.Cast(eye, p - eye, rp)
	-- nothing in the way all the way to a vehicle's centre (open truck beds, gaps between hull parts): seen
	if not hit then return isVehicle(c) end
	if isVehicle(c) then
		if Battle.UnitFromPart(hit.Instance) == c then return true end
		-- (hull down behind a crest or a wall, its turret still showing: seen - the same check both ways, so a
		--  tank whose gun can see you can be seen back)
		local top = c.Pos + Vector3.new(0, (c.HullSize and c.HullSize.Y * 0.95) or 2.6, 0)
		if Battle.SmokeBlocks(eye, top) then return false end
		local h2 = GroundSys.Cast(eye, top - eye, rp)
		if h2 and Battle.UnitFromPart(h2.Instance) == c then return true end
		return false
	end
	return Battle.SoldierFromPart(hit.Instance) == c
end
local REVEAL_TIME = 5
function TC.Sense(u, now, mates)
	local rp = sightParams()
	local ex = rp.FilterDescendantsInstances; table.insert(ex, u.Model); rp.FilterDescendantsInstances = ex
	local hull = hullCF(u)
	local eye = (hull * CFrame.new(0, u.EyeH, 0)).Position
	local turretBearing = u.Yaw + u.TurretYaw
	local engaged = (u.EngagedUntil or 0) > now
	-- no commander: nobody looking all round, and the rest of the crew pick things out more slowly
	local cmdOK = Battle.Crew.Has(u, "C")
	local mateEngaged = false
	for _, o in mates do if o ~= u and not o.Destroyed and (o.EngagedUntil or 0) > now then mateEngaged = true break end end
	u.MateEngaged = mateEngaged
	local dark = darkness()
	local night = dark > 0.5
	-- headlights (blackout-hooded, as in the war): on only while the tank is driving at night, switched off a few
	-- seconds after it halts. A parked tank sitting with its lamps on left white pools on the snow that looked
	-- like flares that never went out.
	if math.abs(u.Speed or 0) > 0.6 then u.LastMoved = now end
	local lights = night and not u.Destroyed and now - (u.LastMoved or -99) < 4
	if u.Model:GetAttribute("Lights") ~= lights then u.Model:SetAttribute("Lights", lights) end
	u.Lights = lights
	-- the commander's all-round ring (drawn by SquadClient round a selected tank)
	local cmdR = u.CmdRound or 0
	if u.Model:GetAttribute("CmdR") ~= cmdR then u.Model:SetAttribute("CmdR", cmdR) end
	local W = wxNow()
	local vis, hearK, nl = W and W.Vis or 1, W and W.Hear or 1, W and W.nl or 0
	for c in hostiles(u)() do
		if not gone(c) then
			local p = cpos(c)
			local to = p - eye
			local d = Vector3.new(to.X, 0, to.Z).Magnitude
			local visible, sightAng = false, math.pi
			local vehicle = isVehicle(c)
			local range = VIEW_RANGE * (u.VisionMul or 1)
			-- the high ground: looking down from a hill you see farther (and over the cover in between - the line of
			-- sight check does that part by itself). +2.5% per stud above the target past the first 2, up to +60%.
			-- Works both ways: an enemy gun on a ridge sees your tanks coming from farther off too.
			local above = eye.Y - p.Y
			if above > 2 then range *= 1 + math.min(0.6, (above - 2) * 0.025) end
			-- a commander with his head out of the cupola picks out vehicles farther off
			local baseRange = range
			if vehicle and u.CmdTankRange then range *= u.CmdTankRange end
			-- the weather, after every other multiplier (fog 0.45: 63 studs, about 210 m)
			range *= vis; baseRange *= vis
			if night then
				-- what can be seen in the dark: under a flare (its bowl of light shrinks with the weather: the range
				-- above), in our own headlight beams (fog throws them back), or a vehicle driving with its lights on;
				-- everything else only as far as the moon shows it
				local lit = flareLit(p)
					or (lights and d < 62 * math.max(vis, 0.5) and math.abs(wrap(yawOf(to) - u.Yaw)) < math.rad(24))
					or (vehicle and c.Lights and d < 175 * vis)
				-- unlit: 16 studs at a new moon .. 48 under a full moon on snow (HumRRO: a full moon about triples
				-- what can be seen); a man moving on snow or against a lit sky 30 .. 60. Never past the day weather range.
				-- (an infrared night sight - the Panther's Sperber - sees out to 100 studs in the dark, lit or not; fog
				-- scatters it)
				if not lit then
					local dk = vehicle and 16 * (1 + 2 * nl) or 30 * (1 + nl)
					if u.NightSight then dk = math.max(100 * math.max(vis, 0.6), dk) end
					range = math.min(dk, range)
				end
			end
			-- engines and squealing tracks carry in the dark: a moving vehicle is heard well before it is seen
			if vehicle and not u.Visible[c] then
				local spd = math.abs(c.Speed or 0)
				local hear = (spd > 6 and 95 or (spd > 0.6 and 70 or 28)) * (night and 1.3 or 0.8) * hearK
				if d < hear then
					-- (the "engine noise" call: at night, and in fog, sandstorm and snowstorm by day - the ears go first)
					if not u.Known[c] and u.Side ~= "Axis" and (night or vis <= 0.6) and now > (u.NextHeard or 0) then
						u.NextHeard = now + 8
						local rel = wrap(yawOf(to) - u.Yaw)
						local h = math.floor(-math.deg(rel) / 30 + 0.5) % 12
						Battle.Text(u.Pos + Vector3.new(0, 5, 0), string.format("%s #%d: engine noise, %d o'clock!", u.Short or "Tank", u.Index or 0, h == 0 and 12 or h), Color3.fromRGB(190, 210, 255))
					end
					u.Known[c] = now
					u.SpotAcc[c] = math.max(u.SpotAcc[c] or 0, 0.15)
				end
			end
			if d < range then
				local bearing = yawOf(to)
				local hullAng = math.abs(wrap(bearing - u.Yaw))
				sightAng = math.abs(wrap(bearing - turretBearing))
				local elev = math.atan2(to.Y, d)
				local ducked = not vehicle and c.Model:GetAttribute("Pose") == "Cover"
				local inView = sightAng < SIGHT_FOV or (not engaged and hullAng < HULL_FOV)
				-- the commander looks all round (closer in while the tank is fighting and he's buttoned up)
					or (cmdOK and u.CmdRound ~= nil and d < math.min(range, baseRange * u.CmdRound * (engaged and 0.6 or 1)))
				-- a halted tank's commander looks all round out to ~84 studs while it isn't fighting (both sides;
				-- Seregelyes fix 4, owner 5 Dec 2026: a stopped platoon notices the guns on its flanks)
					or (cmdOK and not engaged and math.abs(u.Speed or 0) < 0.5 and d < baseRange * 0.6)
				-- a man ducked in cover is still seen if there's a clear line to him and he's not far off
				-- (a man ducked in a foxhole is below its parapet: seen only close in - FoxholeAI, 15 Dec 2026)
				local deep = ducked and c.Model:GetAttribute("Fox")
				if d < (vehicle and 14 or 7) or (inView and elev < MAX_ELEV and (not ducked or d < (deep and 14 or 45))) then
					visible = canSeeContact(rp, eye, c)
				end
			end
			-- whoever fires from behind cover gives himself away: flash, dust and noise mark the spot for a few
			-- seconds, so the platoon knows where he is even without a clear line of sight
			local shotT = c.Model and c.Model:GetAttribute("ShotT")
			local revealed = shotT and workspace:GetServerTimeNow() - shotT < REVEAL_TIME
			-- muzzle flash with a clear line of sight to the shooter: he's seen (night or day, whatever the pose),
			-- out to the full view range (was 90 studs: guns at 90-140 fired unseen; Seregelyes fix 1)
			-- (weather: a flash glows through murk better than a hull shows - never under 0.6 / 0.7 of the clear range)
			if not visible and revealed and d < VIEW_RANGE * (u.VisionMul or 1) * math.max(vis, 0.6) and canSeeContact(rp, eye, c) then
				visible = true
				u.SpotAcc[c] = math.max(u.SpotAcc[c] or 0, 2)
			end
			if not visible and revealed and d < VIEW_RANGE * (u.VisionMul or 1) * 1.25 * math.max(vis, 0.7) then
				if not u.Known[c] and u.Side ~= "Axis" then TC.Callout(u, c, now, mates) end
				u.Known[c] = now
				u.SpotAcc[c] = math.max(u.SpotAcc[c] or 0, 0.4)
				if u.Side ~= "Axis" and c.Model then c.Model:SetAttribute("SpottedAt", workspace:GetServerTimeNow()); c.Model:SetAttribute("Revealed", shotT) end
			end
			if visible then
				u.SpotAcc[c] = (u.SpotAcc[c] or 0) + 0.2 * (vehicle and u.CmdSpot or 1) * (cmdOK and 1 or 0.6)
				local need
				if vehicle then
					-- (weather: the distance term over 170 x Vis - a tank at the edge of fog range takes as long to make
					--  out as one at 140 studs on a clear day)
					need = 0.25 + d / (170 * vis) + (math.abs(u.Speed) > 1 and 0.3 or 0) - (math.abs(c.Speed or 0) > 1 and 0.15 or 0)
					-- (under a settled camouflage net - SessionKit.DigIn: at least x1.4; the camo upgrades' own if higher, not both)
					local cm = c.UnderNet and math.max(c.CamoMul or 1, 1.4) or c.CamoMul
					if cm and math.abs(c.Speed or 0) < 0.5 then need *= cm end
					need *= (c.StealthMul or 1)
				else
					need = 0.35 + d / (110 * vis) + ((c.InBuilding and c.AtCover) and 0.9 or 0) + (math.abs(u.Speed) > 1 and 0.4 or 0)
				end
				if engaged and sightAng >= SIGHT_FOV * 0.5 then need *= 1.8 end
				if night and not u.NightSight then need *= 1.4 end
				if not engaged and u.Arrived and mateEngaged then need *= 0.8 end
				if u.SpotAcc[c] >= need then
					if not u.Known[c] and u.Side ~= "Axis" then
						TC.Callout(u, c, now, mates)
						-- a new enemy type met: it appears in the player's Index
						if isVehicle(c) and c.TankId and u.Squad and u.Squad.Player then require(game.ServerStorage.Profiles).Discover(u.Squad.Player, c.TankId) end
					end
					if u.Recon and c.Model then c.Model:SetAttribute("Scouted", workspace:GetServerTimeNow()) end
					u.Known[c] = now; u.Visible[c] = true
					if c.Model then c.Model:SetAttribute("SpottedAt", workspace:GetServerTimeNow()) end
				end
			else
				u.SpotAcc[c] = math.max(0, (u.SpotAcc[c] or 0) - 0.1)
				u.Visible[c] = nil
			end
		end
	end
	-- hit: the crew knows where it came from (the clang, the flash, the tracer) and turns on that gun first,
	-- seen or not - swinging the sight onto it is how it gets spotted. Same rule for both sides. (Seregelyes
	-- fix 1, owner 5 Dec 2026. Hits that did damage only: Battle.ShellHit sets LastShooter / LastHit. Turning
	-- on every bounce too pulled the guns off targets they could see - fewer shots in the test.)
	local ls = u.LastShooter
	if ls and u.LastHit and now - u.LastHit < 6 and isVehicle(ls) and not gone(ls) and ls.Side ~= u.Side then
		u.Known[ls] = now
		u.SpotAcc[ls] = math.max(u.SpotAcc[ls] or 0, 0.6)
		u.HitBy = ls
	end
	-- radio / hand signals: share fresh contacts with nearby friendly vehicles
	for _, o in mates do
		-- (a recon light tank radios everything it spots to the whole platoon, however far)
		if o ~= u and not o.Destroyed and ((o.Pos - u.Pos).Magnitude < 60 or o.Recon) then
			for c, t in o.Known do if now - t < 1.5 and not u.Known[c] then u.Known[c] = t end end
		end
	end
	-- forget stale contacts, pick a target: armour that can hurt us first, then AT men, then the rest.
	-- A target we've been on for a while without hurting it (hidden behind something we can't shoot
	-- through, or simply bouncing off it) is set aside for a while in favour of anything else we know of.
	u.Ignore = u.Ignore or {}
	local function hp(c) return (c.Hum and c.Hum.Health) or c.Health or 0 end
	local cur = u.Target
	if cur and not gone(cur) then
		local e = u.Engage
		if not e or e.C ~= cur then
			u.Engage = { C = cur, HP = hp(cur), Since = now }
		elseif hp(cur) < e.HP - 0.5 then
			e.HP = hp(cur); e.Since = now
		elseif now - e.Since > (u.Visible[cur] and 14 or 8) then
			u.Ignore[cur] = now + 20
			u.Engage = nil
		end
	else
		u.Engage = nil
	end
	local best, bs, bestI, bsI
	for c, t in u.Known do
		if gone(c) or now - t > 6 or c.InSafe then u.Known[c] = nil; u.Visible[c] = nil; u.SpotAcc[c] = nil; u.Ignore[c] = nil
		else
			local p = cpos(c)
			local d = (p - u.Pos).Magnitude
			local score
			if isVehicle(c) then
				score = -d + ((c.Spec and c.Spec.Soft) and 60 or 130) + (u.Visible[c] and 40 or -160) + (c.Target == u and 50 or 0)
					+ ((c == u.HitBy and u.LastHit and now - u.LastHit < 8) and 220 or 0)
					-- (AUTO Tactics: a target this gun can kill, platoon focus fire; at most +150, under the +220 above)
					+ ((TacOK and u.Squad and not u.Possessed) and Tactics.TargetBonus(u, c, now, mates) or 0)
			else
				score = -d + (c.Role == "AT" and 80 or 0) + (u.Visible[c] and 40 or -160)
			end
			local _, pitch = solve(u, p)
			if pitch > GUN_MAX + 0.02 or pitch < GUN_MIN - 0.02 then
				score -= 200
				if pitch > GUN_MAX and u.Visible[c] and d < 40 then u.TooHigh = p; u.TooHighT = now end
			end
			if u.Ignore[c] and now < u.Ignore[c] then
				if not bsI or score > bsI then bestI, bsI = c, score end
			elseif not bs or score > bs then best, bs = c, score end
		end
	end
	-- nothing else to shoot at: stay on the hard one
	if not best then best = bestI end
	-- a target the commander picked by hand: stay on it while it's still known (it is only accepted in line of sight)
	local ft = u.ForcedTarget
	if ft then
		if gone(ft) or not u.Known[ft] or now - u.Known[ft] > 4 then
			u.ForcedTarget = nil
			if u.Model then u.Model:SetAttribute("ForcedT", nil) end
		else best = ft end
	end
	if best ~= u.Target then u.AimFor = nil end
	u.Target = best
	TC.SenseSecondaries(u, now, rp)
end

-- ---------- callouts ----------
local function clock(u, p: Vector3)
	local rel = wrap(yawOf(p - u.Pos) - u.Yaw)
	local h = math.floor(-math.deg(rel) / 30 + 0.5) % 12
	return h == 0 and 12 or h
end
function TC.Callout(u, c, now, mates)
	if now < (u.NextCallout or 0) then return end
	local seen, n = {}, 0
	for _, o in mates do
		if not o.Destroyed and o.Known then
			for k in o.Known do if not gone(k) and not seen[k] then seen[k] = true; n += 1 end end
		end
	end
	if n >= 4 and not isVehicle(c) then return end
	if not isVehicle(c) then
		for o in Battle.Soldiers do
			if o ~= c and not o.Dead and o.Root and (o.Root.Position - c.Root.Position).Magnitude < 10 then return end
		end
	end
	u.NextCallout = now + 4
	for _, o in mates do if o ~= u and not o.Destroyed and o.Known then o.Known[c] = now end end
	local p = cpos(c)
	local what
	if isVehicle(c) then what = (c.Spec and c.Spec.Name) or "enemy tank"
	else what = c.Role == "AT" and (c.Model:GetAttribute("ATName") or "anti-tank") or "rifleman" end
	local where = (p.Y - u.Pos.Y > 4) and ", upper floor" or ""
	Battle.Text(u.Pos + Vector3.new(0, 5, 0), string.format("%s #%d: %s, %d o'clock%s!", u.Short or "Tank", u.Index or 0, what, clock(u, p), where),
		isVehicle(c) and Color3.fromRGB(255, 150, 90) or Color3.fromRGB(255, 220, 120))
end

-- ---------- weapons ----------
local function dispersed(dir: Vector3, deg: number)
	-- a round cone (not a square): most rounds land near the middle, none out in the corners
	local r = math.rad(deg) * math.sqrt(math.random())
	local a = math.random() * 2 * math.pi
	return (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(r * math.cos(a), r * math.sin(a), 0)).LookVector
end
local function shotParams(u) return Battle.ShotParams({ u.Model }) end
local function friendInWay(u, from: Vector3, to: Vector3)
	local rp = Battle.ShotParams({ u.Model })
	local list = rp.FilterDescendantsInstances
	for _, g in Battle.Glass do table.insert(list, g) end
	rp.FilterDescendantsInstances = list
	local hit = GroundSys.Cast(from, to - from, rp)
	if hit then
		local o = Battle.UnitFromPart(hit.Instance)
		if o and o ~= u and o.Side == u.Side then return true end
	end
	for o in Battle.Tanks do
		if o ~= u and not o.Destroyed and o.Side == u.Side then
			local p = o.Pos + Vector3.new(0, 1.6, 0)
			local ab = to - from
			local t = math.clamp((p - from):Dot(ab) / ab:Dot(ab), 0, 1)
			if t > 0.02 and t < 0.98 and ((from + ab * t) - p).Magnitude < 2.6 then return true end
		end
	end
	return false
end
TC.FriendInWay = friendInWay

local function spreadOf(u)
	local spd = math.abs(u.Speed)
	-- a stock gun at the halt puts nearly every round on a tank-sized target out to ~150 studs; firing on
	-- the move opens that up. Crew experience / rangefinder (AimMul) and the stabiliser (MoveSpreadMul)
	-- tighten it further.
	local spread = 0.22
	if spd > 0.5 then spread += ((u.SlowAdvance and spd <= SLOW_SPEED + 0.5) and 0.15 or (0.35 + spd * 0.07)) * (u.MoveSpreadMul or 1) end
	if (u.GunnerHurtUntil or 0) > os.clock() then spread *= 1.8 end
	-- (a damaged sight or elevating gear: Modules)
	return spread * (u.AimMul or 1) * Battle.Modules.SpreadMul(u)
end
local function shellImpact(u, hit, to, dir, dist, gun, power)
	-- (the round that was fired: a second gun's, or a shell swapped in while this one was in the air)
	local G, PW = gun or u.Gun, power or u.Power
	if hit then
		local o = Battle.UnitFromPart(hit.Instance)
		if o and o.Side == u.Side then
			Battle.Fx("Spark", hit.Position, hit.Normal, 3)        -- glanced off a friendly hull
		elseif o then
			local r = Battle.ShellHit(o, hit.Instance, hit.Position, dir, G, dist, u)
			-- the player in the gunner's seat: what his round did (the hit marker on his sight)
			if u.Possessed and u.Model and u.Model.Parent then
				local out = r and r.Outcome or "Hit"
				if o.Destroyed or (o.Health or 1) <= 0 then out = "Kill" end
				-- (7th field: what happened inside - the burst, an overpenetration - or how it died)
				local extra = (out == "Kill" and (o.DeathReason or "DESTROYED")) or (r and r.Behind == "Burst" and ((G and G.RoundName or "Shell") .. " burst inside")) or ""
				u.Model:SetAttribute("HitFx", string.format("%s|%s|%d|%d|%d|%.3f|%s", out, r and r.Plate or "", r and r.Eff or 0, r and r.PenValue or 0, r and math.floor((r.Angle or 0) + 0.5) or 0, os.clock(), extra))
			end
			-- soft targets and HE overpressure still throw shrapnel around
			if r and r.Outcome == "Pen" and o.Spec and o.Spec.Soft then Battle.Explode(hit.Position, hit.Normal, 2.0 * (0.55 + 0.45 * PW), nil, dir, 0.3) end
		else
			if u.Possessed and u.Model and u.Model.Parent then u.Model:SetAttribute("HitFx", string.format("Miss||0|0|0|%.3f", os.clock())) end
			-- the shell type sets the blast: HE wrecks men and cover, an AP slug just punches a hole
			local pw = (PW or 1) * ((G and G.Blast) or 1)
			local rad = 2.6 * (0.55 + 0.45 * pw)
			-- an HE shell's lethal radius grows with its calibre (a 75 mm round kills men in the open ~5.5 studs
			-- out, a 105 ~7.7, a 150 ~11): the blast and splinters, not just the burst at the point of impact
			if G and G.HEShell then rad = math.max(rad, (G.Cal or 75) / 75 * 5.5) end
			-- (the crater comes from the round: an HE shell's calibre, or an AP slug's small scar)
			Battle.Explode(hit.Position, hit.Normal, rad, hit.Instance, dir, pw, { Cal = (G and G.Cal) or 75, AP = not (G and G.HEShell) or nil })
		end
	else
		Battle.Fx("Explosion", to, Vector3.yAxis, 1.5)
	end
end
-- g2: fire the second gun of the main turret (u.G2) instead of the main gun
local function fireCannon(u, now, g2)
	local gun = g2 and g2.Gun or u.Gun
	local baseGun = g2 and g2.Base or u.BaseGun
	local muzRel = g2 and g2.MuzzleRel or u.MuzzleRel
	local power = g2 and g2.Power or u.Power
	local rounds = gun.Burst or 1
	local gap = gun.BurstGap or 0.16
	local reload = (g2 and g2.Reload or u.Reload) * (u.ReloadMul or 1) * (((u.GunnerHurtUntil or 0) > now) and 1.6 or 1) * Battle.Crew.ReloadMul(u)
	-- autocannons: a burst of BurstMin..BurstMax rounds; a longer burst means a longer pause after it
	if gun.BurstMin and gun.BurstMax then
		rounds = math.random(gun.BurstMin, gun.BurstMax)
		local avg = (gun.BurstMin + gun.BurstMax) / 2
		reload = reload * (0.55 + 0.45 * rounds / avg) + (rounds - 1) * gap
	end
	-- ambush shot (assault-gun upgrade): the first round after 10 s of silence hits harder
	u.AmbushReady = (u.AmbushBonus or 0) > 0 and now - (u.LastShotAt or -99) > 10
	u.LastShotAt = now
	if g2 then
		g2.Ready = now + reload
		u.Model:SetAttribute("ReloadEnd2", workspace:GetServerTimeNow() + reload)
	else
		u.CannonReady = now + reload
		u.Model:SetAttribute("ReloadEnd", workspace:GetServerTimeNow() + reload)
	end
	-- the client picks the gun report (per calibre / gun family) from these
	if u.Model:GetAttribute("GunCal") ~= gun.Cal then u.Model:SetAttribute("GunCal", gun.Cal) end
	local gname = (baseGun and baseGun.Name) or gun.Name or ""
	if u.Model:GetAttribute("GunName") ~= gname then u.Model:SetAttribute("GunName", gname) end
	for k = 1, rounds do
		task.delay((k - 1) * gap, function()
			if u.Destroyed then return end
			local g = gunCF(u, u.TurretYaw, u.GunPitch)
			local muzzle = (g * muzRel).Position
			-- the gunner lays the last fraction of a degree onto the point he picked (the turret only gets
			-- within the firing tolerance); after that only the gun's own dispersion decides
			local base = g.LookVector
			local fa = u.FireAt
			if fa and k == 1 then
				local want = (fa - muzzle).Unit
				-- point blank: the gun can't depress or slew far enough to lay exactly on a hull a few lengths
				-- away, but at that range the gunner just fires at it (a wider tolerance up close)
				local tol = (fa - muzzle).Magnitude < 25 and 12 or 2
				if want:Dot(base) > math.cos(math.rad(tol)) then base = want end
			end
			local dir = dispersed(base, spreadOf(u) * (k > 1 and 1.6 or 1))
			-- the ray starts a little back inside the gun: with the muzzle poking into (or past the face of) a
			-- tank right in front, a ray starting there began inside the target and went straight through it
			local start = muzzle - g.LookVector * 1.5
			-- (a kinetic round goes through a field wall: Battle.KineticParams, DigIn Slice 2b)
			local hit = GroundSys.Cast(start, dir * 300, Battle.KineticParams(shotParams(u), gun, g2 and g2.Shell or u.Shell))
			if workspace:GetAttribute("PBLog") and u.Target and u.Target.Pos and (u.Target.Pos - u.Pos).Magnitude < 25 then
				local ho = hit and Battle.UnitFromPart(hit.Instance)
				print(string.format("[PBLog] %s -> %s at %.1f studs: %s", u.Short or "?", u.Target.Short or "?", (u.Target.Pos - u.Pos).Magnitude, ho == u.Target and "HIT" or ("missed, hit " .. (hit and hit.Instance:GetFullName() or "nothing"))))
			end
			local to = hit and hit.Position or muzzle + dir * 300
			Battle.Fx("Cannon", u.Model, muzzle, dir, g2 and 2 or nil)
			u.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())   -- muzzle flash + dust: gives the position away
			Battle.Fx("Tracer", muzzle, to, "Shell", tracerOf(u, gun.Cal), gun.Cal)
			local lf = CFrame.Angles(0, u.Yaw, 0):VectorToObjectSpace(dir)
			local kick = math.clamp(gun.Cal / 76, 0.3, 1.6)
			u.KickT0 = os.clock(); u.KickP = 0.09 * kick * (-lf.Z); u.KickR = -0.09 * kick * lf.X; u.KickShove = Vector3.new(-dir.X, 0, -dir.Z) * 0.4 * kick
			Battle.Noise(muzzle, 110)
			local dist = (to - muzzle).Magnitude
			task.delay(dist / 400, function() shellImpact(u, hit, to, dir, dist, gun, power) end)
		end)
	end
end
-- machine-gun burst at a soldier or a soft vehicle; `fromFn` gives the muzzle each round
local function mgBurst(u, fromFn, target, kind, n, dmg, spreadDeg, fxKind)
	Battle.Noise(fromFn(), 65)
	task.spawn(function()
		local rp = shotParams(u)
		for i = 1, n or 7 do
			if u.Destroyed or not target or gone(target) then break end
			local from = fromFn()
			local aim = cpos(target) + (isVehicle(target) and Vector3.zero or Vector3.new(0, 0.2, 0))
			local dir = dispersed((aim - from).Unit, spreadDeg or (1.4 + math.min(math.abs(u.Speed), 13) * (u.SlowAdvance and 0.04 or 0.18)))
			local hit = GroundSys.Cast(from, dir * 160, rp)
			local to = hit and hit.Position or from + dir * 160
			local s = hit and Battle.SoldierFromPart(hit.Instance)
			local veh = hit and Battle.UnitFromPart(hit.Instance)
			local hk = "None"
			if workspace:GetAttribute("NestLog") then print("[MGLog]", u.Short, kind, "->", target.Model and target.Model.Name, "hit", hit and hit.Instance:GetFullName() or "nothing", "soldier", s ~= nil, "veh", veh ~= nil) end
			if veh then
				s = nil; hk = "Spark"
				-- (an armoured soft-skinned type - the Ta-Se / So-Ki on the Ke-Ni hull - only sparks)
				if veh.Side ~= u.Side and veh.Spec and veh.Spec.Soft and not veh.Spec.BulletProof and not veh.Destroyed and not veh.InSafe then
					veh.Health = math.max(0, veh.Health - 2.5); veh.Model:SetAttribute("Health", math.floor(veh.Health + 0.5))
					if veh.Health <= 0 and veh.OnDestroyed then veh.OnDestroyed(veh, u) end
				end
			elseif s and s.Side and s.Side == u.Side then hk = "None"      -- our own man in the line of fire: no friendly fire
			elseif s then Battle.DamageSoldier(s, dmg or 45, "small"); hk = "Body"
			elseif hit then
				hk = "Spark"
				if hit.Instance.Name == "Window" and hit.Instance.Transparency > 0.4 then
					Battle.Fx("Glass", hit.Instance.Position, hit.Normal); hit.Instance:Destroy(); Battle.RefreshGlass()
				end
			end
			if fxKind == "Rifle" then Battle.Fx("Rifle", from, to) else Battle.Fx("MG", from, to, hk, i == 1, kind, tracerOf(u, 7.62)) end
			task.wait(0.09)
		end
	end)
end

-- lowest pitch the main gun may take at this turret bearing (spec.PitchFloor zones)
local function pitchFloor(u, yaw)
	-- (from the gun's own depression, not the generic -9: any tank with a PitchFloor zone anywhere was held
	--  at -9 all the way round - Ka-Chi -15, Sherman -12, Valentine -15 ... - Tester, 17 Dec 2026)
	local f = u.GunMin or GUN_MIN
	for _, z in u.PitchFloor do
		local d = wrap(yaw - z[1])
		if d >= 0 and d <= z[2] - z[1] + 1e-4 then f = math.max(f, z[3]) end
	end
	return f
end
-- ---------- secondary mounts ----------
-- (turret-mounted MGs ride the turret: their frame and bearings are relative to the turret, not the hull)
local function secPivot(u, sec)
	if sec.OnTurret then
		local tb = u.Model and u.Model:FindFirstChild("Turret") and u.Model.Turret:FindFirstChild("TurretBase")
		if tb then return tb.CFrame * sec.C0 * CFrame.Angles(0, sec.Yaw - (sec.RestYaw or 0), 0) end
	end
	return hullCF(u) * sec.C0 * CFrame.Angles(0, sec.Yaw - (sec.RestYaw or 0), 0)
end
local function secRef(u, sec) return u.Yaw + (sec.OnTurret and (u.TurretYaw or 0) or 0) end
local function secMuzzle(u, sec) return secPivot(u, sec):PointToWorldSpace(sec.Muzzle) end
function TC.SenseSecondaries(u, now, rp)
	if not u.Secondaries or #u.Secondaries == 0 then return end
	local busy = {}
	if u.Target then busy[u.Target] = true end
	-- (weather: a secondary gunner sees no farther than the crew does - 140 x Vis)
	local W = wxNow()
	local vis, nl = W and W.Vis or 1, W and W.nl or 0
	-- night (bug batch 2, 10 Dec 2026): the same unlit-night rule as the crew's own eyes (TC.Sense). Unlit, a
	-- vehicle shows 16 studs at a new moon .. 48 under a full one, a man 30 .. 60. Lit = under a flare, in our
	-- own headlight beams, or a vehicle with its lights on. Flash floor: anyone who fired in the last 5 s shows
	-- by his muzzle flash out to the clear-weather view range x max(Vis, 0.6), as for the crew. (The MG gunner
	-- has no infrared sight: the Panther's Sperber is the commander's and gunner's, not the hull gunner's.)
	local night = darkness() > 0.5
	local st = workspace:GetServerTimeNow()
	local flashR = VIEW_RANGE * math.max(vis, 0.6)
	for _, sec in u.Secondaries do
		local from = secMuzzle(u, sec)
		local bestC, bestS
		local cannon = sec.W and sec.W.Cannon
		local flame = sec.W and sec.W.Flame
		local range = math.min((sec.W and sec.W.Range) or (cannon and VIEW_RANGE) or SEC_RANGE, VIEW_RANGE * vis)
		for c in hostiles(u)() do
			if not gone(c) and (cannon or flame or not isVehicle(c) or (c.Spec and c.Spec.Soft)) then
				local p = cpos(c)
				local to = p - from
				local d = to.Magnitude
				local lim = range
				local vehicle = isVehicle(c)
				if night and not (flareLit(p)
					or (u.Lights and d < 62 * math.max(vis, 0.5) and math.abs(wrap(yawOf(p - u.Pos) - u.Yaw)) < math.rad(24))
					or (vehicle and c.Lights and d < 175 * vis)) then
					lim = math.min(vehicle and 16 * (1 + 2 * nl) or 30 * (1 + nl), range)
				end
				-- (the flash floor: fired in the last 5 s - seen by the flash, night or murk)
				local shotT = c.Model and c.Model:GetAttribute("ShotT")
				if shotT and st - shotT < REVEAL_TIME then
					lim = math.max(lim, math.min((sec.W and sec.W.Range) or (cannon and VIEW_RANGE) or SEC_RANGE, flashR))
				end
				if d < lim then
					local rel = wrap(yawOf(to) - secRef(u, sec))
					local inArc = math.abs(wrap(rel - sec.ArcC)) <= sec.ArcH
					local inFov = math.abs(wrap(rel - sec.Yaw)) < SEC_FOV or d < 8
					if inArc and inFov and canSeeContact(rp, from, c) then
						sec.Acc[c] = (sec.Acc[c] or 0) + 0.2
						if sec.Acc[c] >= 0.3 + d / (140 * vis) then sec.Known[c] = now end
					else
						sec.Acc[c] = math.max(0, (sec.Acc[c] or 0) - 0.1)
					end
				end
			end
		end
		for c, t in sec.Known do
			if gone(c) or now - t > 3 or c.InSafe then sec.Known[c] = nil; sec.Acc[c] = nil
			else
				local d = (cpos(c) - from).Magnitude
				local sc = -d - (busy[c] and 35 or 0) + (c.Role == "AT" and 30 or 0) + ((cannon and isVehicle(c)) and 60 or 0)
				if not bestS or sc > bestS then bestC, bestS = c, sc end
			end
		end
		sec.Target = bestC
		if bestC then busy[bestC] = true end
	end
end
-- one burst from a flame projector: a rod of burning fuel arcs onto the target; everyone in the splash burns
-- (walls between stop it, but it pours through windows and round the edge of cover), a vehicle it lands on
-- takes a scorching, and the fuel runs out
local function secFlame(u, sec, c)
	sec.FuelLeft = (sec.FuelLeft or sec.W.Fuel or 80) - 1
	if sec.FuelLeft < 0 then return end
	local muzzle = secMuzzle(u, sec)
	local aim = isVehicle(c) and cpos(c) or c.Root.Position
	local d = aim - muzzle
	local dist = math.min(d.Magnitude, sec.W.Range)
	local dir = dispersed(d.Unit, sec.W.Spread * (math.abs(u.Speed or 0) > 1 and 2 or 1))
	local hit = GroundSys.Cast(muzzle, dir * dist, shotParams(u))
	local to = hit and hit.Position or muzzle + dir * dist
	Battle.Fx("Flame", u.Model, muzzle, to)
	Battle.Noise(muzzle, 70)
	u.Model:SetAttribute("FlameFuel", math.max(0, sec.FuelLeft))
	task.delay(math.clamp(dist / 110, 0.18, 0.7), function()
		local R = sec.W.Splash or 5
		local list = u.Side == "Allied" and Battle.Soldiers or Battle.Allies
		for s in list or {} do
			if not s.Dead and s.Root then
				local dd = (s.Root.Position - to).Magnitude
				if dd < R then Battle.DamageSoldier(s, sec.W.Dmg) elseif dd < R * 1.6 then Battle.DamageSoldier(s, sec.W.Dmg * 0.4) end
			end
		end
		local o = hit and Battle.UnitFromPart(hit.Instance)
		if o and o ~= u and o.Side ~= u.Side and not o.Destroyed then
			if o.Spec and o.Spec.Soft then Battle.DamageTank(o, to, dir, sec.W.TankDmg * 4, "Flame")
			else Battle.DamageTank(o, to, dir, sec.W.TankDmg, "Flame") end
		end
	end)
end
-- one shell from a gun sub-turret: AP(HE) at vehicles, HE at everything else
local function secCannon(u, sec, c)
	local vehicle = isVehicle(c)
	-- armour: the gun's own AP type (APHE for German/Soviet guns, plain AP for American ones); HE otherwise
	local ap = table.find(Catalog.ShellsFor(sec.W.Gun, u.Spec and u.Spec.Faction), "APHE") and "APHE" or "AP"
	local g = Catalog.ShellGun(sec.W.Gun, (vehicle and not (c.Spec and c.Spec.Soft)) and ap or "HE")
	local muzzle = secMuzzle(u, sec)
	local aim = vehicle and cpos(c) or (c.Root.Position + Vector3.new(0, 0.2, 0))
	local dir = dispersed((aim - muzzle).Unit, sec.W.Spread * (math.abs(u.Speed or 0) > 1 and 3 or 1))
	local hit = GroundSys.Cast(muzzle, dir * 300, Battle.KineticParams(shotParams(u), g, g.HEShell and "HE" or ap))
	local to = hit and hit.Position or muzzle + dir * 300
	Battle.Fx("Cannon", u.Model, muzzle, dir)
	Battle.Fx("Tracer", muzzle, to, "Shell", tracerOf(u, g.Cal), g.Cal)
	u.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())
	Battle.Noise(muzzle, 90)
	local dist = (to - muzzle).Magnitude
	task.delay(dist / 400, function()
		if hit then
			local o = Battle.UnitFromPart(hit.Instance)
			if o and o.Side == u.Side then Battle.Fx("Spark", hit.Position, hit.Normal, 3)
			elseif o then Battle.ShellHit(o, hit.Instance, hit.Position, dir, g, dist, u)
			else
				local pw = (g.HE or 0.6) * (g.Blast or 1)
				local rad = 2.6 * (0.55 + 0.45 * pw)
				if g.HEShell then rad = math.max(rad, (g.Cal or 47) / 75 * 5.5) end
				Battle.Explode(hit.Position, hit.Normal, rad, hit.Instance, dir, pw, { Cal = g.Cal or 47, AP = not g.HEShell or nil })
			end
		else
			Battle.Fx("Explosion", to, Vector3.yAxis, 1)
		end
	end)
end
local function stepSecondaries(u, dt, now)
	for _, sec in u.Secondaries or {} do
		-- a sub-turret with nobody in it (the crew ran short): it stays where it is, silent
		if sec.Index and not Battle.Crew.SecManned(u, sec.Index) then continue end
		local want
		local c = sec.Target
		if c and gone(c) then sec.Target = nil; c = nil end
		if c then
			want = wrap(yawOf(cpos(c) - secMuzzle(u, sec)) - secRef(u, sec))
		else
			-- idle: sweep the arc slowly
			want = sec.ArcC + sec.ScanDir * sec.ArcH * 0.7
			if math.abs(wrap(want - sec.Yaw)) < math.rad(3) then sec.ScanDir = -sec.ScanDir end
		end
		-- keep inside the arc, and get there the way round that stays inside it (the short way can cross the
		-- dead zone behind - through the hull or another turret)
		local off = math.clamp(wrap(want - sec.ArcC), -sec.ArcH, sec.ArcH)
		want = sec.ArcC + off
		local rate = math.rad(sec.W.Rate) * (c and 1 or 0.35)
		if sec.ArcH < math.pi then
			local cur = math.clamp(wrap(sec.Yaw - sec.ArcC), -sec.ArcH, sec.ArcH)
			sec.Yaw = sec.ArcC + cur + math.clamp(off - cur, -rate * dt, rate * dt)
		else
			sec.Yaw += math.clamp(wrap(want - sec.Yaw), -rate * dt, rate * dt)
		end
		if sec.Motor and math.abs(wrap(sec.Yaw - sec.LastSet)) > math.rad(0.7) then
			sec.LastSet = sec.Yaw
			sec.Motor.C0 = sec.C0 * CFrame.Angles(0, sec.Yaw - (sec.RestYaw or 0), 0)
		end
		if c and not u.InSafe and now > sec.NextFire and math.abs(wrap(want - sec.Yaw)) < math.rad(4) then
			sec.NextFire = now + sec.W.Interval * ((sec.W.Cannon and u.ReloadMul) or 1)
			if sec.W.Flame then secFlame(u, sec, c)
			elseif sec.W.Cannon then secCannon(u, sec, c) else mgBurst(u, function() return secMuzzle(u, sec) end, c, "Sec", sec.W.Burst, sec.W.Dmg, sec.W.Spread, sec.W.Fx) end
		end
	end
end

-- ---------- self-propelled artillery (indirect fire) ----------
-- A howitzer (gun.Indirect) lobs HE at anything its own side has spotted in the last few seconds - over
-- hills, walls and houses - between Indirect.Min and .Max studs. It fires only at the halt; the hull turns to
-- bring the gun round (casemate) and the gun goes to full elevation. The shell lands after a flight time with
-- a scatter that grows with range, and comes down on the roof. It won't fire where its own tanks are within
-- 14 studs of the target (danger close). Something in its own sights inside 110 studs gets ordinary direct
-- fire instead (the M7's HEAT at armour).
local function flatV(v) return Vector3.new(v.X, 0, v.Z) end
-- Upgrades (Arty tree) read here: ArtyRangeMul, ArtyKnownExtra (Forward Observers), ArtySpreadMul (Fire
-- Direction Centre), ArtyAdjust (Adjust Fire), ArtyBlastMul (Heavy HE), SoundRanging; reload via ReloadMul.
local function sideKnown(u, now)
	local seen = {}
	local window = 8 + (u.ArtyKnownExtra or 0)
	-- the enemy's dual-role guns (SU-76M, ISU-152 - not real artillery) lob HE only at what one of their own can
	-- actually see, and only within the gun's own view range (140 studs): no more shells on the player from guns
	-- beyond the range at which the player could see them (Seregelyes fix 3A, owner 5 Dec 2026). Real artillery
	-- (Katyusha, Wespe...) and the player's own guns keep firing on anything their side knows of.
	local seenOnly = u.Side ~= "Allied" and not (u.Spec and u.Spec.Type == "Artillery")
	for o in Battle.Tanks do
		if o.Side == u.Side and not o.Destroyed and o.Known then
			if seenOnly then
				local W = wxNow()
				local r = VIEW_RANGE * (u.VisionMul or 1) * (W and W.Vis or 1)
				for c in o.Visible or {} do
					if not gone(c) and flatV(cpos(c) - u.Pos).Magnitude < r then seen[c] = true end
				end
			else
				for c, t in o.Known do if now - t < window and not gone(c) then seen[c] = true end end
			end
		end
	end
	-- sound ranging: enemy guns plotted by their report for 6 s after they fire, seen or not
	if u.SoundRanging then
		local st = workspace:GetServerTimeNow()
		for o in Battle.Tanks do
			if o.Side ~= u.Side and not o.Destroyed and o.Model and not (o.Spec and o.Spec.Soft) then
				local shot = o.Model:GetAttribute("ShotT")
				if shot and st - shot < 6 then seen[o] = "heard" end
			end
		end
	end
	return seen
end
local function artyPick(u, now)
	local I = u.BaseGun.Indirect
	local best, bs
	local maxR = I.Max * (u.ArtyRangeMul or 1)
	local st = workspace:GetServerTimeNow()
	for c in sideKnown(u, now) do
		if c.Side ~= u.Side and not c.InSafe then
			local p = cpos(c)
			local d = flatV(p - u.Pos).Magnitude
			if d >= I.Min and d <= maxR then
				local sc
				if isVehicle(c) then
					-- dug-in guns and trucks first (HE wrecks them), then parked armour
					sc = (c.Spec and (c.Spec.Type == "AT" or c.Spec.Static)) and 6 or ((c.Spec and c.Spec.Soft) and 5 or 4)
					if math.abs(c.Speed or 0) < 0.5 then sc += 1.5 end
					-- counter-battery: a gun that has just fired goes to the top of the list
					local shot = u.SoundRanging and c.Model and c.Model:GetAttribute("ShotT")
					if shot and st - shot < 6 then sc += 2.5 end
				else
					-- men: the bigger the bunch, the better the target
					sc = 1
					for s2 in Battle.Soldiers do
						if s2 ~= c and not s2.Dead and s2.Root and (s2.Root.Position - p).Magnitude < 9 then sc += 1 end
					end
					if c.Role == "AT" or c.InBuilding then sc += 1.5 end
				end
				local close = false
				for o in Battle.Tanks do
					if o.Side == u.Side and not o.Destroyed and o.Pos and flatV(o.Pos - p).Magnitude < 14 then close = true break end
				end
				if not close then
					sc -= d / 400
					if not bs or sc > bs then best, bs = c, sc end
				end
			end
		end
	end
	return best
end
local lobOne
local function lob(u, c, now)
	local I = u.BaseGun.Indirect
	TC.UseShell(u, "HE")
	local reload = u.Reload * (u.ReloadMul or 1) * (((u.GunnerHurtUntil or 0) > now) and 1.6 or 1) * Battle.Crew.ReloadMul(u)
	u.LastShotAt = now
	u.CannonReady = now + reload
	u.Model:SetAttribute("ReloadEnd", workspace:GetServerTimeNow() + reload)
	if u.Model:GetAttribute("GunCal") ~= u.Gun.Cal then u.Model:SetAttribute("GunCal", u.Gun.Cal) end
	local gname = (u.BaseGun and u.BaseGun.Name) or u.Gun.Name or ""
	if u.Model:GetAttribute("GunName") ~= gname then u.Model:SetAttribute("GunName", gname) end
	-- rocket launchers (Indirect.Salvo) ripple the whole rack off, one rocket every SalvoGap seconds
	local n = I.Salvo or 1
	local aim0 = cpos(c)
	for k = 1, n do
		if k == 1 then lobOne(u, I, aim0, c, n) else
			task.delay((k - 1) * (I.SalvoGap or 0.2), function()
				if Kit.Alive() and not u.Destroyed and u.Model and u.Model.Parent then lobOne(u, I, aim0, c, n) end
			end)
		end
	end
	if n > 1 then TC.ReloadRockets(u, reload) end
end
-- ---- the launcher's own rockets: each one leaves its rail / tube as it's fired, the rack reloaded by hand ----
-- (the rockets modelled on the launcher - the Katyusha's sixteen RS-132s, the Panzerwerfer's ten 15 cm rounds -
--  are the ones that fly: the next one in the ripple vanishes off the rack and the flying rocket starts from where
--  it sat; the crew puts them back one by one through the reload)
local ROCKET_NAME = { "rocket", "rs%-132", "wgr" }
function TC.RocketRack(u)
	if u.RocketRack ~= nil then return u.RocketRack or nil end
	local list = {}
	if u.Model then
		for _, d in u.Model:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 then
				local nm = d.Name:lower()
				for _, w in ROCKET_NAME do
					if nm:find(w) and not nm:find("launcher") and not nm:find("rail") and not nm:find("frame") then table.insert(list, d) break end
				end
			end
		end
	end
	if #list == 0 then u.RocketRack = false return nil end
	-- fired top row first, outside in, alternating sides (the BM-13 rippled off its rails in pairs)
	local root = u.Model:FindFirstChild("Root")
	local rc = root and root.CFrame or u.Model:GetPivot()
	table.sort(list, function(a, b)
		local la, lb = rc:PointToObjectSpace(a.Position), rc:PointToObjectSpace(b.Position)
		if math.abs(la.Y - lb.Y) > 0.12 then return la.Y > lb.Y end
		if math.abs(math.abs(la.X) - math.abs(lb.X)) > 0.05 then return math.abs(la.X) > math.abs(lb.X) end
		return la.X < lb.X
	end)
	for _, p in list do p:SetAttribute("T0", p.Transparency) end
	-- (on a rack with its own pitch joint: each rocket's place on the rack, in the rack's frame at rest)
	if u.RackRest then
		u.RocketRel = {}
		for _, p in list do u.RocketRel[p] = u.RackRest:ToObjectSpace(p.CFrame) end
	end
	u.RocketRack = list
	return list
end
function TC.NextRocket(u)
	local rack = TC.RocketRack(u)
	if not rack then return nil end
	for _, p in rack do
		if p.Parent and not p:GetAttribute("Fired") then
			p:SetAttribute("Fired", true)
			return p
		end
	end
	return nil
end
function TC.ReloadRockets(u, reload)
	local rack = TC.RocketRack(u)
	if not rack then return end
	local model = u.Model
	-- (the salvo is still rippling off for its first seconds: the crew starts loading once the rack is empty)
	local n = #rack
	for k, p in rack do
		task.delay(reload * 0.35 + (k / n) * reload * 0.6, function()
			if not p.Parent or u.Destroyed or u.Model ~= model then return end
			p.Transparency = p:GetAttribute("T0") or 0
			p:SetAttribute("Fired", nil)
		end)
	end
end
function lobOne(u, I, aim0, c, n)
	local g = gunCF(u, u.TurretYaw, u.GunPitch)
	local muzzle = (g * u.MuzzleRel).Position
	-- (a rocket launcher: the next rocket on the rack is the one that goes)
	local src = (I.Salvo and I.Salvo > 1) and TC.NextRocket(u) or nil
	local launch
	if src then
		muzzle = src.Position
		-- a rack on its own pitch joint, turned and laid with the gun: the rocket leaves from where it sits on the
		-- rack now, nose first along its tube (17 Dec 2026: the Calliope fired from a level rack at the turret's
		-- rest bearing - the server's model never turns, only the clients turn it)
		local rel = u.RocketRel and u.RocketRel[src]
		if rel and u.RackRel then
			local rk = hullCF(u) * u.RingC0 * CFrame.Angles(0, u.TurretYaw, 0) * u.RackRel * CFrame.Angles(u.GunPitch * (u.RackFollow or 1), 0, 0)
			local cf = rk * rel
			local s = src.Size
			local ax = (s.X >= s.Y and s.X >= s.Z) and cf.RightVector * s.X / 2 or (s.Y >= s.Z and cf.UpVector * s.Y / 2 or cf.LookVector * s.Z / 2)
			if ax:Dot(rk.LookVector) < 0 then ax = -ax end
			muzzle = cf.Position + ax
			launch = ax.Unit
		end
	end
	local aim = aim0
	local d = flatV(aim - u.Pos).Magnitude
	-- the shell goes where the barrel points: its bearing is the gun's, its range is set by the charge
	local bearing = flatV(g.LookVector)
	if bearing.Magnitude > 0.05 then
		bearing = bearing.Unit
		aim = Vector3.new(u.Pos.X, aim.Y, u.Pos.Z) + bearing * d
	end
	-- the fall of shot: scatter grows with range; crew experience / rangefinder (AimMul) tighten it
	-- adjusting fire: each further round at the same target is walked in closer
	if u.AdjFor == c then u.AdjN = (u.AdjN or 0) + 1 / n else u.AdjFor = c; u.AdjN = 0 end
	local adj = math.max(0.4, 1 - (u.ArtyAdjust or 0) * u.AdjN)
	local r = (2 + d * (I.Spread or 0.035)) * (u.AimMul or 1) * (u.ArtySpreadMul or 1) * adj * math.sqrt(math.random())
	local a = math.random() * 2 * math.pi
	local land = Vector3.new(aim.X + math.cos(a) * r, aim.Y, aim.Z + math.sin(a) * r)
	Battle.Fx("Cannon", u.Model, muzzle, launch or g.LookVector)
	u.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())
	local kick = math.clamp(u.Gun.Cal / 76, 0.3, 1.6) / math.sqrt(n)
	u.KickT0 = os.clock(); u.KickP = 0.09 * kick; u.KickR = 0; u.KickShove = -flatV(g.LookVector) * 0.4 * kick
	Battle.Noise(muzzle, 150)
	local bm = u.ArtyBlastMul or 1
	local gun = u.Gun
	if bm ~= 1 then gun = table.clone(u.Gun); gun.HE = (gun.HE or 1) * bm; gun.Dmg = (gun.Dmg or 40) * bm end
	local flight = 1.6 + d / 140
	-- everyone sees the round go: a shell climbing out of the muzzle on a high arc and dropping onto the target,
	-- or (rocket launchers) a rocket with its motor burning and a smoke trail. (No extra streak "from the sky":
	-- the round you see arcing over IS the one that lands.)
	if I.Salvo and I.Salvo > 1 then
		Battle.Fx("SupportPlane", "Rocket", muzzle, land, flight, u.Gun.Cal or 132, src, launch)
		if src then task.defer(function() if src.Parent then src.Transparency = 1 end end) end
	else
		Battle.Fx("SupportPlane", "ArtyShell", muzzle, land, flight, u.Gun.Cal or 105)
	end
	task.delay(flight, function()
		if not Kit.Alive() then return end
		local rp = Battle.ShotParams({ u.Model })
		local hit = workspace:Raycast(land + Vector3.new(0, 60, 0), Vector3.new(0, -140, 0), rp)
		local pos = hit and hit.Position or land
		local normal = hit and hit.Normal or Vector3.yAxis
		local o = hit and Battle.UnitFromPart(hit.Instance)
		local down = Vector3.new(0, -1, 0)
		-- a direct hit comes down on the roof
		-- (LobHit: Battle.ShellHit tells the player's HUD this one came in from above - "INCOMING")
		u.LobHit = os.clock()
		if o and o.Side ~= u.Side and not o.Destroyed then pcall(Battle.ShellHit, o, hit.Instance, pos, down, gun, d, u) end
		local pw = (u.Power or 1) * ((gun and gun.Blast) or 1) * bm
		Battle.Explode(pos, normal, 2.6 * (0.55 + 0.45 * pw), (not o) and hit and hit.Instance or nil, down, pw, { Cal = (gun and gun.Cal) or 105 })
		-- vehicles close by: blast and splinters (weaker, from above the burst)
		for v in Battle.Tanks do
			if v ~= o and v.Side ~= u.Side and not v.Destroyed and v.Pos then
				local dd = flatV(v.Pos - pos).Magnitude
				local R = 7 * bm
				if dd < R and math.abs(v.Pos.Y - pos.Y) < 6 then
					local f = 1 - dd / R
					local g2 = table.clone(gun); g2.Pen = (gun.Pen or 10) * 0.6 * f; g2.Dmg = (gun.Dmg or 40) * 0.4 * f; g2.HE = (gun.HE or 1) * 0.4 * f
					local top = v.Pos + Vector3.new(0, (v.HullSize and v.HullSize.Y or 2.5) * 0.9, 0)
					pcall(Battle.ShellHit, v, nil, top, (top - (pos + Vector3.new(0, 6, 0))).Unit, g2, d, u)
				end
			end
		end
		u.LobHit = nil
	end)
end
-- returns true while it is running a fire mission (TC.Step then skips direct fire)
local function artyStep(u, dt, now)
	local s = u.Target
	-- (a rocket launcher has no direct fire: it keeps to its fire missions)
	-- dedicated artillery (Type Artillery) only shoots straight at things inside 110 studs; a dual-role gun (the
	-- SU-76M, ISU-152: tank destroyers / assault guns that could also fire indirect) fights like a tank at any
	-- range it can see, and lobs HE only when nothing is in its own sights
	local dual = not (u.Spec and u.Spec.Type == "Artillery")
	if s and not gone(s) and u.Visible[s] and (dual or (cpos(s) - u.Pos).Magnitude < 110) and not (u.BaseGun.Indirect.NoDirect and not u.G2) then u.ArtyT = nil return false end
	local c = u.ArtyT
	if c and (gone(c) or now > (u.ArtyRepick or 0)) then c = nil; u.ArtyT = nil end
	if not c and now > (u.ArtyLook or 0) then
		u.ArtyLook = now + 1
		c = artyPick(u, now)
		u.ArtyT = c; u.ArtyRepick = now + 14
		if c and u.Side == "Allied" then
			Battle.Text(cpos(c) + Vector3.new(0, 5, 0), (u.Short or "Artillery") .. " #" .. tostring(u.Index or "") .. ": fire mission!", Color3.fromRGB(255, 205, 120))
		end
	end
	if not c then return false end
	local ty = solve(u, cpos(c))
	local cty, out, side = clampArc(u, ty)
	if math.abs(wrap(ty)) > side * 0.8 then u.WantHullYaw = wrap(u.Yaw + ty) else u.WantHullYaw = nil end
	-- the howitzer only swings a little either side: until the hull has been turned to face the target it can't fire
	local inArc = out <= math.rad(1)
	ty = cty
	-- the gun is laid higher the further the target (12 deg near, up to its real maximum or 45 deg far): with the
	-- real high-angle mounts (Wespe 42, Bison 75, M7 35) it would otherwise stand near vertical for every shot
	local I = u.BaseGun and u.BaseGun.Indirect or {}
	local gmax = u.GunMax or GUN_MAX
	local minR, maxR = I.Min or 30, (I.Max or 300) * (u.ArtyRangeMul or 1)
	local f = math.clamp((flatV(cpos(c) - u.Pos).Magnitude - minR) / math.max(1, maxR - minR), 0, 1)
	local top = math.min(gmax, math.rad(45))
	local tp = math.min(gmax, math.rad(12) + f * math.max(0, top - math.rad(12)))
	local ey = wrap(ty - u.TurretYaw)
	local tr = (u.Traverse or TRAVERSE) * Battle.Modules.TraverseMul(u)
	u.TurretYaw = wrap(u.TurretYaw + math.clamp(ey, -tr * dt, tr * dt))
	local el = u.ElevRate or ELEV
	u.GunPitch += math.clamp(tp - u.GunPitch, -el * dt, el * dt)
	u.RepT = (u.RepT or 0) + dt
	if u.RepT > 0.1 then
		u.RepT = 0
		local a, b = math.floor(math.deg(u.TurretYaw) * 2 + 0.5) / 2, math.floor(math.deg(u.GunPitch) * 2 + 0.5) / 2
		if a ~= u.LastTY then u.LastTY = a; u.Model:SetAttribute("TY", a) end
		if b ~= u.LastGP then u.LastGP = b; u.Model:SetAttribute("GP", b) end
	end
	if stepSecondaries then stepSecondaries(u, dt, now) end
	u.EngagedUntil = now + 4
	if inArc and now > u.CannonReady and Battle.Modules.CanFire(u) and Battle.Crew.Has(u, "G") and math.abs(wrap(ty - u.TurretYaw)) < math.rad(2)
		and math.abs(tp - u.GunPitch) < math.rad(2) and math.abs(u.Speed or 0) < 0.5 then
		lob(u, c, now)
	end
	return true
end

-- ---------- per-frame ----------
function TC.Step(u, dt, now)
	if u.Destroyed then return end
	-- the crew: men changing seats; a fresh crew in base camp
	if u.Crew then
		Battle.Crew.Step(u, now, Battle)
		if u.InSafe and Battle.Crew.Missing(u) then
			if not u.CrewRefillAt then u.CrewRefillAt = now + 6
			elseif now > u.CrewRefillAt then
				u.CrewRefillAt = nil
				Battle.Crew.Refill(u)
				Battle.Text(u.Pos + Vector3.new(0, 4.5, 0), string.format("%s #%s: fresh crew aboard", u.Short or "Tank", tostring(u.Index or "")), Color3.fromRGB(170, 235, 150))
			end
		else
			u.CrewRefillAt = nil
		end
	end
	-- in combat (a target, firing, or just hit): the commander gets his head down and shuts the hatch (HatchCrew)
	-- (a target in sight, shooting, or hit lately - not just something heard of; and never inside the base camp)
	local combat = not u.InSafe and ((u.Target ~= nil and u.Visible and u.Visible[u.Target] ~= nil) or (u.EngagedUntil or 0) > now or now - (u.LastHit or -99) < 8)
	if u.Combat ~= combat then u.Combat = combat; u.Model:SetAttribute("Combat", combat) end
	-- internal damage: repair clocks (a field mechanic nearby speeds them up)
	Battle.Modules.Step(u, now, dt, u.RepairBoost)
	-- fire (fuel or engine): it eats at the structure and, while it burns, can take a man - the crew fight it
	-- until it's out
	if u.BurnUntil and now < u.BurnUntil then
		u.Health = math.max(0, u.Health - 4 * dt)
		u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
		if u.Crew and u.Health > 0 and math.random() < 0.045 * dt then
			local _, lost = Battle.Crew.Hit(u, "Hull", 1, u.Pos + Vector3.new(0, 5, 0), Battle)
			if lost then u.Health = 0; u.Model:SetAttribute("Health", 0); u.DeathReason = u.DeathReason or "BURNED OUT" end
		end
		if u.Health <= 0 and u.OnDestroyed then u.DeathReason = u.DeathReason or "BURNED OUT"; u.OnDestroyed(u, u.LastShooter) return end
	elseif u.BurnUntil then
		u.BurnUntil = nil
		u.Model:SetAttribute("Burning", nil)
	end
	-- shellshocked (enemy artillery): the crew can't aim or fire for a few seconds
	if u.ShockUntil then
		if now < u.ShockUntil then
			-- (the player at the gun is told why nothing happens when he pulls the trigger)
			if u.Possessed and u.PFire then u.PFire = nil; u.Model:SetAttribute("GunMsg", string.format("Crew shell-shocked - %.0f s|%.3f", u.ShockUntil - now, now)) end
			return
		end
		u.ShockUntil = nil; u.Model:SetAttribute("Shocked", nil)
	end
	-- the player has taken the gunner's seat himself (TankDriver): his aim, his trigger
	if u.Possessed then return TC.PlayerStep(u, dt, now) end
	-- self-propelled artillery: indirect fire missions on spotted targets
	if u.BaseGun and u.BaseGun.Indirect and not u.InSafe then
		-- (a rocket launcher with a gun of its own - the Calliope's 75 - still fights with the gun between salvoes)
		if artyStep(u, dt, now) or (u.BaseGun.Indirect.NoDirect and not u.G2) then return end
	end
	local s = u.Target
	if s and gone(s) then s = nil; u.Target = nil end
	local ty, tp, aimP
	if s then
		if isVehicle(s) then
			-- pick (and periodically re-pick) the plate to aim at
			if u.AimFor ~= s or now > (u.AimRefresh or 0) then
				u.AimFor = s; u.AimRefresh = now + 1.5
				local muzzle = (gunCF(u, u.TurretYaw, u.GunPitch) * u.MuzzleRel).Position
				local dd, spr = (s.Pos - u.Pos).Magnitude, spreadOf(u)
				local pts
				if s.Spec and (s.Spec.Soft or s.Spec.Type == "AT") then
					-- trucks and dug-in anti-tank guns (a thin shield and an exposed crew): high explosive
					TC.UseShell(u, heOr(u))
					pts = Armor.AimPoints(s, muzzle, u.Gun, dd, spr)
				else
					-- armour: the AP round, unless only the tungsten APCR will get through (close range, few rounds)
					TC.UseShell(u, TC.APType(u))
					pts = Armor.AimPoints(s, muzzle, u.Gun, dd, spr)
					local best = pts[1] and pts[1].PPen or 0
					if hasShell(u, "APCR") and (u.APCRLeft or 0) > 0 and best < 0.45 then
						local p2 = Armor.AimPoints(s, muzzle, Catalog.ShellGun(u.BaseGun, "APCR"), dd, spr)
						if p2[1] and p2[1].PPen > best + 0.2 then TC.UseShell(u, "APCR"); pts = p2 end
					end
				end
				local pick = pts[1]
				-- (hull-down in a crater: the gunner lays on a plate he can see over the lip - the turret, the hull top -
				--  not the lower hull behind it, G3 11 Dec 2026; no plate in sight: the best one, as before)
				if pick and GroundSys.InCrater(s.Pos.X, s.Pos.Z) then
					local sp = shotParams(u)
					for _, q in pts do
						local h = GroundSys.Cast(muzzle, (q.Pos - muzzle) * 1.02, sp)
						if h and Battle.UnitFromPart(h.Instance) == s then pick = q break end
					end
				end
				if pick then
					u.AimOff = Armor.HullCF(s):PointToObjectSpace(pick.Pos); u.AimPlate = pick.Plate
				else
					u.AimOff = Vector3.new(0, (s.HullSize and s.HullSize.Y * 0.5) or 1.5, 0); u.AimPlate = nil
				end
			end
			aimP = Armor.HullCF(s):PointToWorldSpace(u.AimOff)
		else
			aimP = s.Root.Position + Vector3.new(0, 0.2, 0)
			-- men, AT guns, men in buildings: high explosive
			if u.AimFor ~= s then u.AimFor = s; TC.UseShell(u, heOr(u)) end
		end
		ty, tp = solve(u, aimP)
	else
		tp = 0
		if u.Arrived and math.abs(u.Speed) < 0.3 and u.WatchBearing then
			local center, half = wrap(u.WatchBearing - u.Yaw), u.WatchHalf or math.rad(60)
			if u.MateEngaged then half *= 1.15 end
			ty = center + u.ScanSide * half * 0.8
			if math.abs(wrap(ty - u.TurretYaw)) < math.rad(2) then
				if u.ScanHold == 0 then u.ScanHold = now + ((u.MateEngaged and 0.5 or 1.2) + math.random() * (u.MateEngaged and 0.4 or 1)) * (1 - 0.2 * (u.CmdLv or 0))
				elseif now > u.ScanHold then u.ScanHold = 0; u.ScanSide = -u.ScanSide end
			end
		elseif u.Arrived and math.abs(u.Speed) < 0.3 then
			ty = u.ScanSide * math.rad(u.CmdLv and 20 + 10 * u.CmdLv or 20)
			if math.abs(wrap(ty - u.TurretYaw)) < math.rad(2) then
				if u.ScanHold == 0 then u.ScanHold = now + (2 + math.random() * 2) * (1 - 0.2 * (u.CmdLv or 0))
				elseif now > u.ScanHold then u.ScanHold = 0; u.ScanSide = -u.ScanSide end
			end
		else
			ty = u.MoveTurret or 0
		end
	end
	-- casemate: the gun only traverses a few degrees; ask the hull to turn
	if u.Casemate then
		-- a casemate gun sits centred in its mount; it only swings (a few degrees) to lay onto a target
		if not s then ty = 0 end
		local cty, out, side = clampArc(u, ty)
		if s and ty and math.abs(wrap(ty)) > side * 0.8 then u.WantHullYaw = wrap(u.Yaw + ty) else u.WantHullYaw = nil end
		-- target outside the gun's traverse: no firing until the hull has come round
		u.OutOfArc = s ~= nil and out > math.rad(1)
		ty = cty
	else
		u.OutOfArc = false
		-- a slow turret (hand-cranked, the Panther D's fixed drive: under 12 deg/s) that would take more than 3 s to
		-- come round onto its target: the driver swings the hull toward it too, as crews did. Parked tanks only
		-- (SquadServer / EnemyArmor turn the hull for WantHullYaw when parked). Owner 16 Dec: real turret speeds.
		local tr0 = (u.Traverse or TRAVERSE) * Battle.Modules.TraverseMul(u)
		if s and tr0 < math.rad(12) and math.abs(wrap(ty - u.TurretYaw)) > tr0 * 3 and math.abs(wrap(ty)) > math.rad(25) then u.SlowSwing = true
		elseif not s or math.abs(wrap(ty)) < math.rad(10) then u.SlowSwing = nil end
		if u.SlowSwing then u.WantHullYaw = wrap(u.Yaw + ty) elseif u.SlowHull then u.WantHullYaw = nil end
		u.SlowHull = u.SlowSwing
	end
	tp = math.clamp(tp, u.GunMin or GUN_MIN, u.GunMax or GUN_MAX)
	local ey = wrap(ty - u.TurretYaw)
	local tr = (u.Traverse or TRAVERSE) * (u.LayMul or 1) * Battle.Modules.TraverseMul(u)
	local step = math.clamp(ey, -tr * dt, tr * dt)
	if u.PitchFloor then
		-- over the hull / the sub-turrets the gun rides high enough to clear them: raise it before swinging in
		local ahead = u.TurretYaw + math.clamp(ey, -math.rad(14), math.rad(14))
		tp = math.max(tp, pitchFloor(u, u.TurretYaw), pitchFloor(u, ahead))
		if u.GunPitch < pitchFloor(u, u.TurretYaw + step * 3) - 0.003 then step = 0 end
	end
	u.TurretYaw = wrap(u.TurretYaw + step)
	local el = u.ElevRate or ELEV
	u.GunPitch += math.clamp(tp - u.GunPitch, -el * dt, el * dt)
	u.RepT = (u.RepT or 0) + dt
	if u.RepT > 0.1 then
		u.RepT = 0
		local a, b = math.floor(math.deg(u.TurretYaw) * 2 + 0.5) / 2, math.floor(math.deg(u.GunPitch) * 2 + 0.5) / 2
		if a ~= u.LastTY then u.LastTY = a; u.Model:SetAttribute("TY", a) end
		if b ~= u.LastGP then u.LastGP = b; u.Model:SetAttribute("GP", b) end
	end
	stepSecondaries(u, dt, now)
	if u.InSafe then return end            -- inside the base camp: guns stay silent
	local vehicle = s and isVehicle(s)
	-- (only shoot at what this tank can actually see: no more pounding walls at something hidden behind them)
	local areaFire = false
	-- spotted (binoculars up) but hidden behind cover: it has a cannon — try to blow through the cover.
	-- Only when what's in the way is cover (a building, wall, sandbags, crates, trees), not a hill or the ground.
	local coverFire = false
	if s and u.Visible[s] then u.CoverShots = nil end
	if false and s and not u.Visible[s] and not areaFire and u.Known[s] and now - u.Known[s] < 6 then
		local sp = s.Model and s.Model:GetAttribute("SpottedAt")
		local shots = (u.CoverShots and u.CoverShots[s]) or 0
		if shots < 6 and (u.Side == "Axis" or (sp and workspace:GetServerTimeNow() - sp < 8)) then
			if u.CoverFor ~= s or now > (u.CoverChk or 0) then
				u.CoverFor = s; u.CoverChk = now + 0.4; u.CoverOK = false
				local muzzle = (gunCF(u, u.TurretYaw, u.GunPitch) * u.MuzzleRel).Position
				local to = aimP - muzzle
				if to.Magnitude < VIEW_RANGE * (u.VisionMul or 1) then
					local hit = GroundSys.Cast(muzzle, to, shotParams(u))
					local A = Battle.Area()
					if hit and hit.Instance ~= workspace.Terrain and A and hit.Instance:IsDescendantOf(A)
						and not (A:FindFirstChild("Ground") and hit.Instance:IsDescendantOf(A.Ground))
						and not (A:FindFirstChild("Boundary") and hit.Instance:IsDescendantOf(A.Boundary))
						and (hit.Position - muzzle).Magnitude > 3 then
						u.CoverOK = true
					end
				end
			end
			if u.CoverOK then areaFire = true; coverFire = true end
		end
	end
	-- bow machine gun: the hull gunner picks his own man - the nearest soldier he can see in his arc - whatever
	-- the main gun is busy with
	if u.HullMG and now > u.HullMGReady and Battle.Crew.Has(u, "R") then
		local best, bd
		for c in u.Visible do
			if not gone(c) and (not isVehicle(c) or (c.Spec and c.Spec.Soft)) then
				local cp = cpos(c)
				local dd = (cp - u.Pos).Magnitude
				if dd < 95 and math.abs(wrap(yawOf(cp - u.Pos) - u.Yaw)) < math.rad(22) and (not bd or dd < bd) then best, bd = c, dd end
			end
		end
		if best and not friendInWay(u, (hullCF(u) * u.HullMG).Position, cpos(best)) then
			u.HullMGReady = now + 1.6
			u.EngagedUntil = now + 4
			mgBurst(u, function() return (hullCF(u) * u.HullMG).Position end, best, "Hull")
		end
	end
	if not s or not (u.Visible[s] or areaFire) then return end
	u.EngagedUntil = now + 4
	local yErr = math.abs(wrap(ty - u.TurretYaw))
	local pErr = math.abs(tp - u.GunPitch)
	-- (how far off laid the gun is: SessionKit.Tactics starts a short halt when it's nearly there)
	u.LayErr, u.LayErrT = math.max(yErr, pErr), now
	local d = (aimP - u.Pos).Magnitude
	local wantGun = vehicle or s.Role == "AT" or s.InBuilding or d > 70
	local g0 = gunCF(u, u.TurretYaw, u.GunPitch)
	local muzzleP = (g0 * u.MuzzleRel).Position
	local aimAt = muzzleP + g0.LookVector * math.max(4, d - 1)
	if friendInWay(u, muzzleP, aimAt) then
		u.FriendBlockSince = u.FriendBlockSince or now
		u.FireDir = aimAt - muzzleP
		return
	end
	u.FriendBlockSince = nil
	if areaFire then wantGun = true end
	-- the commander may see it from the cupola while the barrel is still behind a wall: check the shot line
	if u.MuzLOSFor ~= s or now > (u.MuzLOSChk or 0) then
		u.MuzLOSFor = s; u.MuzLOSChk = now + 0.35; u.MuzLOSOK = true
		local to = aimP - muzzleP
		if to.Magnitude > 6 then
			local hit = GroundSys.Cast(muzzleP, to.Unit * (to.Magnitude - 3), shotParams(u))
			if hit and hit.Instance ~= workspace.Terrain and not (s.Model and hit.Instance:IsDescendantOf(s.Model)) then
				local A = Battle.Area()
				if A and hit.Instance:IsDescendantOf(A) and not (A:FindFirstChild("Ground") and hit.Instance:IsDescendantOf(A.Ground)) then u.MuzLOSOK = false end
			end
		end
	end
	local tol = vehicle and math.rad(0.8) or math.rad(1.2)
	-- soldiers in the open and close in get the coaxial MG, not a shell
	if not vehicle and d < 70 and s.Role ~= "AT" and not s.InBuilding then wantGun = false end
	local gunner = Battle.Crew.Has(u, "G")
	local rocketsOnly = u.BaseGun and u.BaseGun.Indirect and u.BaseGun.Indirect.NoDirect
	if wantGun and gunner and u.MuzLOSOK and not u.OutOfArc and not rocketsOnly and now > u.CannonReady and Battle.Modules.CanFire(u) and yErr < tol and pErr < tol and not (u.HaltUntil and now < u.HaltUntil and math.abs(u.Speed) > 0.6) and (math.abs(u.Speed) < 2.5 or u.SlowAdvance or vehicle or s.Role == "AT" or d < 45) then
		-- blasting through cover at something hidden: HE knocks the cover down fastest
		if coverFire and not vehicle then TC.UseShell(u, heOr(u)) end
		u.FireAt = (vehicle or not areaFire) and aimP or nil
		fireCannon(u, now)
		if u.Shell == "APCR" then
			u.APCRLeft = math.max(0, (u.APCRLeft or 0) - 1)
			u.Model:SetAttribute("APCR", u.APCRLeft)
			if u.APCRLeft <= 0 then u.Shell = nil; TC.UseShell(u, TC.APType(u)) end
		end
		if u.G2 then u.NextGun = 2 end
		if coverFire then
			-- keep working at the cover for up to 6 rounds (a log wall takes a few), as long as it's still there
			u.CoverShots = u.CoverShots or {}
			u.CoverShots[s] = (u.CoverShots[s] or 0) + 1
			u.Known[s] = now
			if s.Model then s.Model:SetAttribute("SpottedAt", workspace:GetServerTimeNow()) end
		end
	elseif u.G2 and wantGun and gunner and u.MuzLOSOK and not u.OutOfArc and (now <= u.CannonReady or rocketsOnly) and now > u.G2.Ready and Battle.Modules.CanFire(u) and yErr < tol and pErr < tol and (math.abs(u.Speed) < 2.5 or u.SlowAdvance or vehicle or s.Role == "AT" or d < 45) then
		-- the turret's second gun, while the big one reloads: its best AP round at armour, HE at anything else
		local want2 = vehicle and not (s.Spec and s.Spec.Soft) and TC.APType2(u) or (table.find(u.G2.Shells, "HE") and "HE" or TC.APType2(u))
		if want2 == "APCR" then want2 = TC.APType2(u) end
		TC.UseShell2(u, want2)
		u.FireAt = (vehicle or not areaFire) and aimP or nil
		fireCannon(u, now, u.G2)
		u.NextGun = 1
	elseif gunner and not areaFire and not u.OutOfArc and now > u.MGReady and yErr < math.rad(5) and d < 120 and (not vehicle or (s.Spec and s.Spec.Soft)) then
		-- the coax sits beside the gun: its own short check that the burst isn't going into a wall
		local from = (gunCF(u, u.TurretYaw, u.GunPitch) * u.CoaxRel).Position
		local to = aimP - from
		local clear = true
		if to.Magnitude > 4 then
			local hit = GroundSys.Cast(from, to.Unit * (to.Magnitude - 1.5), shotParams(u))
			if hit and hit.Instance ~= workspace.Terrain and not (s.Model and hit.Instance:IsDescendantOf(s.Model)) then
				local A = Battle.Area()
				if A and hit.Instance:IsDescendantOf(A) and not (A:FindFirstChild("Ground") and hit.Instance:IsDescendantOf(A.Ground)) then clear = false end
			end
		end
		if clear then
			u.MGReady = now + 1.3
			mgBurst(u, function() return (gunCF(u, u.TurretYaw, u.GunPitch) * u.CoaxRel).Position end, s, "Coax")
		end
	end
end

-- ---------- the player at the gun ----------
-- u.PAim: the world point under his crosshair; u.PFire: he pulled the trigger. The turret only swings at its
-- real traverse rate (hand-cranked when the gunner's seat is empty) and the gun keeps its real elevation
-- limits; the round flies down the barrel, not to the crosshair, with the gun's real dispersion.
local function pfeed(u, msg) if u.Model then u.Model:SetAttribute("GunMsg", msg .. "|" .. string.format("%.3f", os.clock())) end end
-- ---------- the player's own indirect fire (TankDriver's artillery mode) ----------
-- He picks the spot on the overhead view; the gun is laid on its bearing at the elevation for that range (low-
-- angle fire: farther = higher, up to the gun's maximum) and the round is lobbed exactly as the AI's fire
-- missions are (same flight, scatter growing with range, adjusting fire, blast). It fires only at the halt, with
-- the spot inside the gun's range band and traverse.
local function playerLob(u, aim, now)
	local I = u.BaseGun.Indirect
	if u.Shells and table.find(u.Shells, "HE") and u.Shell ~= "HE" then TC.UseShell(u, "HE") end
	local reload = u.Reload * (u.ReloadMul or 1) * (((u.GunnerHurtUntil or 0) > now) and 1.6 or 1) * Battle.Crew.ReloadMul(u)
	u.LastShotAt = now
	u.CannonReady = now + reload
	u.Model:SetAttribute("ReloadEnd", workspace:GetServerTimeNow() + reload)
	if u.Model:GetAttribute("GunCal") ~= u.Gun.Cal then u.Model:SetAttribute("GunCal", u.Gun.Cal) end
	local n = I.Salvo or 1
	for k = 1, n do
		if k == 1 then lobOne(u, I, aim, "player", n) else
			task.delay((k - 1) * (I.SalvoGap or 0.2), function()
				if Kit.Alive() and not u.Destroyed and u.Model and u.Model.Parent then lobOne(u, I, aim, "player", n) end
			end)
		end
	end
	if n > 1 then TC.ReloadRockets(u, reload) end
end
function TC.PlayerArtyStep(u, dt, now)
	local I = u.BaseGun.Indirect
	local aim = u.PAim
	local minR, maxR = I.Min or 30, (I.Max or 300) * (u.ArtyRangeMul or 1)
	local gunner = Battle.Crew.Has(u, "G")
	local ty, d = u.TurretYaw, 0
	if aim then d = flatV(aim - u.Pos).Magnitude; ty = solve(u, aim) end
	local cty, out = clampArc(u, ty)
	local inArc = out <= math.rad(1)
	ty = cty
	local gmax = u.GunMax or GUN_MAX
	local f = math.clamp((d - minR) / math.max(1, maxR - minR), 0, 1)
	local tp = math.min(gmax, math.rad(12) + f * math.max(0, math.min(gmax, math.rad(45)) - math.rad(12)))
	local ey = wrap(ty - u.TurretYaw)
	local tr = (u.Traverse or TRAVERSE) * (gunner and 1 or 0.45) * ((u.TurretHurt and 0.5) or 1) * Battle.Modules.TraverseMul(u)
	u.TurretYaw = wrap(u.TurretYaw + math.clamp(ey, -tr * dt, tr * dt))
	local el = (u.ElevRate or ELEV) * (gunner and 1 or 0.6)
	u.GunPitch += math.clamp(tp - u.GunPitch, -el * dt, el * dt)
	u.RepT = (u.RepT or 0) + dt
	if u.RepT > 1 / 30 then
		u.RepT = 0
		local a, b = math.floor(math.deg(u.TurretYaw) * 20 + 0.5) / 20, math.floor(math.deg(u.GunPitch) * 20 + 0.5) / 20
		if a ~= u.LastTY then u.LastTY = a; u.Model:SetAttribute("TY", a) end
		if b ~= u.LastGP then u.LastGP = b; u.Model:SetAttribute("GP", b) end
	end
	if u.LastPred ~= "" then u.LastPred = ""; u.Model:SetAttribute("PenHint", "") end
	-- (the gun circle of direct fire means nothing here: the client draws the fall of shot instead)
	if u.Model:GetAttribute("GunHit") ~= nil then u.Model:SetAttribute("GunHit", nil) end
	stepSecondaries(u, dt, now)
	local laid = math.abs(wrap(ty - u.TurretYaw)) < math.rad(2) and math.abs(tp - u.GunPitch) < math.rad(2)
	u.Model:SetAttribute("ArtyLaid", laid and inArc and d >= minR and d <= maxR or nil)
	if u.PFire then
		u.PFire = nil
		if u.InSafe then pfeed(u, "Guns stay silent in the base camp")
		elseif now <= u.CannonReady then pfeed(u, string.format("Loading - %.1f s", u.CannonReady - now))
		elseif not gunner then pfeed(u, "No gunner - a crewman is changing seats")
		elseif not Battle.Modules.CanFire(u) then pfeed(u, "Gun knocked out - field repair under way")
		elseif not aim then pfeed(u, "Pick a spot on the overhead view")
		elseif d < minR then pfeed(u, string.format("Too close - the gun can't drop a round inside %d m", math.floor(minR)))
		elseif d > maxR then pfeed(u, string.format("Out of range - %d m at most", math.floor(maxR)))
		elseif not inArc then pfeed(u, "Outside the gun's traverse - turn the vehicle toward the target")
		elseif math.abs(u.Speed or 0) > 1 then pfeed(u, "Halt to fire - the gun is laid from a standing vehicle")
		elseif not laid then pfeed(u, "Laying the gun...")
		else
			u.EngagedUntil = now + 4
			playerLob(u, aim, now)
		end
	end
end

function TC.PlayerStep(u, dt, now)
	if u.PArty and u.BaseGun and u.BaseGun.Indirect then return TC.PlayerArtyStep(u, dt, now) end
	local ty, tp = u.TurretYaw, u.GunPitch
	if u.PAim and (u.PAim - u.Pos).Magnitude > 3 then ty, tp = solve(u, u.PAim) end
	if u.Casemate then ty = (clampArc(u, ty)) end
	tp = math.clamp(tp, u.GunMin or GUN_MIN, u.GunMax or GUN_MAX)
	local gunner = Battle.Crew.Has(u, "G")
	local ey = wrap(ty - u.TurretYaw)
	local tr = (u.Traverse or TRAVERSE) * (u.LayMul or 1) * (gunner and 1 or 0.45) * ((u.TurretHurt and 0.5) or 1) * Battle.Modules.TraverseMul(u)
	local step = math.clamp(ey, -tr * dt, tr * dt)
	if u.PitchFloor then
		local ahead = u.TurretYaw + math.clamp(ey, -math.rad(14), math.rad(14))
		tp = math.max(tp, pitchFloor(u, u.TurretYaw), pitchFloor(u, ahead))
		if u.GunPitch < pitchFloor(u, u.TurretYaw + step * 3) - 0.003 then step = 0 end
	end
	u.TurretYaw = wrap(u.TurretYaw + step)
	local el = (u.ElevRate or ELEV) * (gunner and 1 or 0.6)
	u.GunPitch += math.clamp(tp - u.GunPitch, -el * dt, el * dt)
	-- (the player's own sight needs the gun's true lay, not the half-degree steps the AI tanks send)
	u.RepT = (u.RepT or 0) + dt
	if u.RepT > 1 / 30 then
		u.RepT = 0
		local a, b = math.floor(math.deg(u.TurretYaw) * 20 + 0.5) / 20, math.floor(math.deg(u.GunPitch) * 20 + 0.5) / 20
		if a ~= u.LastTY then u.LastTY = a; u.Model:SetAttribute("TY", a) end
		if b ~= u.LastGP then u.LastGP = b; u.Model:SetAttribute("GP", b) end
	end
	stepSecondaries(u, dt, now)
	-- where the gun is REALLY laid: the server's own gun line, cast with the shell's own ray rules, ~12 times a
	-- second. The client draws the gun circle there - so the circle is exactly where the round goes (less its
	-- dispersion), not where the client's smoothed turret picture happens to point
	if now > (u.GunHitT or 0) then
		u.GunHitT = now + 0.08
		local g0 = gunCF(u, u.TurretYaw, u.GunPitch)
		local mz = (g0 * u.MuzzleRel).Position
		local st = mz - g0.LookVector * 1.5
		local hit = GroundSys.Cast(st, g0.LookVector * 300, shotParams(u))
		local gp = hit and hit.Position or (st + g0.LookVector * 300)
		u.Model:SetAttribute("GunHit", Vector3.new(math.floor(gp.X * 20 + 0.5) / 20, math.floor(gp.Y * 20 + 0.5) / 20, math.floor(gp.Z * 20 + 0.5) / 20))
	end
	-- penetration indicator: what the round would do to the plate under the crosshair, ~6 times a second
	if u.PAim and now > (u.PredT or 0) then
		u.PredT = now + 0.16
		local g0 = gunCF(u, u.TurretYaw, u.GunPitch)
		local muzzle = (g0 * u.MuzzleRel).Position
		local to = u.PAim - muzzle
		local txt = ""
		if to.Magnitude > 2 then
			local hit = GroundSys.Cast(muzzle - to.Unit * 1.5, to.Unit * math.min(300, to.Magnitude + 4), shotParams(u))
			local o = hit and Battle.UnitFromPart(hit.Instance)
			if o and o ~= u and o.Side ~= u.Side and not o.Destroyed and Armor.Predict then
				local ok, pr = pcall(Armor.Predict, o, hit.Instance, hit.Position, to.Unit, u.Gun, (hit.Position - muzzle).Magnitude)
				if ok and pr then
					txt = string.format("%.2f|%s|%d|%d|%d|%s|%s", pr.P, pr.Plate or "", pr.Mm or 0, pr.Eff or 0, pr.Pen or 0, tostring(math.floor((pr.Angle or 0) + 0.5)), (o.Short or (o.Model and o.Model:GetAttribute("Short")) or ""))
				end
			elseif o and o.Side == u.Side then
				txt = "F"
			end
		end
		if txt ~= u.LastPred then u.LastPred = txt; u.Model:SetAttribute("PenHint", txt) end
	end
	-- two guns in the turret: the big gun fires first, the second gun on the next pull, and so on (if the one
	-- whose turn it is is still loading and the other is ready, the other goes)
	local useG2 = false
	if u.PFire and u.G2 then
		local r1, r2 = now > u.CannonReady, now > u.G2.Ready
		if u.BaseGun and u.BaseGun.Indirect and u.BaseGun.Indirect.NoDirect then useG2 = true   -- (rockets only go in artillery mode)
		elseif u.NextGun == 2 then useG2 = r2 or not r1 else useG2 = r2 and not r1 end
		if useG2 and not r2 and not (u.BaseGun and u.BaseGun.Indirect and u.BaseGun.Indirect.NoDirect) then useG2 = false end
	end
	if u.PFire and useG2 then
		u.PFire = nil
		if u.InSafe then pfeed(u, "Guns stay silent in the base camp")
		elseif now <= u.G2.Ready then pfeed(u, string.format("Loading - %.1f s", u.G2.Ready - now))
		elseif not gunner then pfeed(u, "No gunner - a crewman is changing seats")
		elseif not Battle.Modules.CanFire(u) then pfeed(u, "Gun knocked out - field repair under way")
		else
			u.FireAt = nil
			u.EngagedUntil = now + 4
			fireCannon(u, now, u.G2)
			u.NextGun = 1
			if u.G2.Shell == "APCR" then
				u.G2.APCRLeft = math.max(0, (u.G2.APCRLeft or 0) - 1)
				u.Model:SetAttribute("APCR2", u.G2.APCRLeft)
				if u.G2.APCRLeft <= 0 then u.G2.Shell = nil; TC.UseShell2(u, TC.APType2(u)) end
			end
		end
	elseif u.PFire then
		u.PFire = nil
		if u.InSafe then pfeed(u, "Guns stay silent in the base camp")
		-- (a rocket launcher has no direct fire: its rails are laid for a fire mission or not at all)
		elseif u.BaseGun and u.BaseGun.Indirect and u.BaseGun.Indirect.NoDirect then pfeed(u, "Rocket launcher - press Q for artillery mode to fire")
		elseif now <= u.CannonReady and u.CannonReady - now > 0.25 then pfeed(u, string.format("Loading - %.1f s", u.CannonReady - now))
		elseif now <= u.CannonReady then -- still loading
		elseif not gunner then pfeed(u, "No gunner - a crewman is changing seats")
		elseif not Battle.Modules.CanFire(u) then pfeed(u, "Gun knocked out - field repair under way")
		else
			u.FireAt = nil
			u.EngagedUntil = now + 4
			fireCannon(u, now)
			if u.G2 then u.NextGun = 2 end
			if u.Shell == "APCR" then
				u.APCRLeft = math.max(0, (u.APCRLeft or 0) - 1)
				u.Model:SetAttribute("APCR", u.APCRLeft)
				if u.APCRLeft <= 0 then u.Shell = nil; TC.UseShell(u, TC.APType(u)) end
			end
		end
	end
	-- the coaxial machine gun (hold the other trigger): a short burst along the gun line
	if u.PCoax and gunner and not u.InSafe and now > u.MGReady and u.CoaxRel then
		u.MGReady = now + 0.9
		local g0 = gunCF(u, u.TurretYaw, u.GunPitch)
		local from = (g0 * u.CoaxRel).Position
		local aim = from + g0.LookVector * 100
		local hit = GroundSys.Cast(from, g0.LookVector * 140, shotParams(u))
		if hit then aim = hit.Position end
		local fake = { Root = { Position = aim }, Hum = true, Pos = nil }
		local ok = pcall(mgBurst, u, function() local g = gunCF(u, u.TurretYaw, u.GunPitch); return (g * u.CoaxRel).Position end, fake, "Coax")
		if not ok then u.PCoax = nil end
	end
end

-- watch sectors for a formation slot (world bearing + half width)
function TC.Sector(n: number, o, baseYaw: number)
	if n <= 1 then return baseYaw, math.rad(80) end
	if n == 2 then return baseYaw + (o[1] < 0 and math.rad(45) or math.rad(-45)), math.rad(60) end
	if o[1] == 0 and o[2] == 0 then return baseYaw, math.rad(65) end
	return baseYaw - math.atan2(o[1], o[2]), math.rad(65)
end

-- ---------- illumination flares ----------
-- At night both sides keep the battlefield lit: every 8 seconds two star shells pop over the fighting
-- (near the player's tanks that are out of camp), burn for ~9 s and drift down, lighting a wide circle.
-- (was every 5 s: four or five flares were burning over the same spot at once and whited out the snow)
task.spawn(function()
	-- (now: one star shell every 15-22 s, and only while the platoon is out in the field — a flare burns ~10 s,
	-- so the dark comes back between them; nothing is fired over a platoon sitting in camp)
	while Kit.Alive() do
		task.wait(15 + math.random() * 7)
		if darkness() > 0.45 then
			local pts = {}
			for o in Battle.Tanks do
				if not o.Destroyed and o.Side ~= "Axis" and not o.InSafe and o.Pos then table.insert(pts, o.Pos) end
			end
			if #pts > 0 then
				local c = pts[math.random(#pts)]
				for k = 1, 1 do
					task.delay((k - 1) * 0.7, function()
						local a = math.random() * math.pi * 2
						local r = 20 + math.random() * 55
						local pos = c + Vector3.new(math.cos(a) * r, 58 + math.random(0, 14), math.sin(a) * r)
						local life = 9 + math.random() * 2
						table.insert(Battle.Flares, { Pos = pos, T0 = workspace:GetServerTimeNow(), Life = life })
						Battle.Fx("Flare", pos, life, FLARE_FALL)
					end)
				end
			end
		end
	end
end)

return TC
