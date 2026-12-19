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
local Battle = require(game.ServerStorage.Combat.Battle)
local Armor = Battle.Armor
local Catalog = require(game.ReplicatedStorage.Squads.TankCatalog)
local TC = {}
local TRAVERSE, ELEV = math.rad(26), math.rad(7)
local GUN_MIN, GUN_MAX = math.rad(-9), math.rad(28)   -- enough depression to shoot down off a ridge
local SLOW_SPEED = 5
local HULL_FOV, SIGHT_FOV, MAX_ELEV = math.rad(60), math.rad(35), math.rad(40)
local VIEW_RANGE = 140
local SEC_FOV, SEC_RANGE = math.rad(50), 95
local SEC_WEAPONS = {
	DT        = { Burst = 5, Dmg = 40, Interval = 1.4, Spread = 1.6, Rate = 80, Fx = "MG" },
	M1919     = { Burst = 6, Dmg = 40, Interval = 1.25, Spread = 1.6, Rate = 120, Fx = "MG" },
	M1Carbine = { Burst = 1, Dmg = 55, Interval = 0.9, Spread = 1.1, Rate = 150, Fx = "Rifle" },
}
local squadsFolder = workspace:FindFirstChild("Squads")
if not squadsFolder then squadsFolder = Instance.new("Folder"); squadsFolder.Name = "Squads"; squadsFolder.Parent = workspace end

local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
local function yawOf(v: Vector3) return math.atan2(-v.X, -v.Z) end
local function hullCF(u) return CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw, 0) * CFrame.Angles(u.Pitch, 0, 0) end
TC.HullCF = hullCF
local function gunCF(u, yaw, pitch)
	return hullCF(u) * u.RingC0 * CFrame.Angles(0, yaw, 0) * u.TrunRel * CFrame.Angles(pitch, 0, 0)
end
local function solve(u, p: Vector3)
	local ring = hullCF(u) * u.RingC0
	local lp = ring:PointToObjectSpace(p)
	local yaw = math.atan2(-lp.X, -lp.Z)
	local tp = (ring * CFrame.Angles(0, yaw, 0) * u.TrunRel):PointToObjectSpace(p)
	return yaw, math.atan2(tp.Y, -tp.Z)
end
-- a contact is an enemy soldier (has Root) or an enemy vehicle (has Pos + Model in Battle.TankByModel)
-- (soldiers have a Humanoid; vehicles have Pos/Yaw and a Root part too)
local function isVehicle(c) return c.Hum == nil and c.Pos ~= nil end
local function cpos(c) if not isVehicle(c) then return c.Root.Position end return c.Pos + Vector3.new(0, (c.HullSize and c.HullSize.Y * 0.55) or 1.6, 0) end
local function gone(c) return c.Dead or c.Destroyed or (c.Root == nil and c.Pos == nil) end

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
	u.MuzzleRel = trunW:ToObjectSpace(CFrame.new(tip))
	u.CoaxRel = u.MuzzleRel * CFrame.new(0.28, -0.05, half * 1.1)
	u.EyeH = (ringW.Position.Y - root.Position.Y) + tb.Size.Y * 0.7
	local hs = m:GetAttribute("HullSize")
	if not hs then local _, s = m:GetBoundingBox(); hs = s end
	u.HullMG = CFrame.new(0.75, u.EyeH * 0.55, -hs.Z * 0.42)
	u.TurretYaw, u.GunPitch = 0, 0
	u.Side = u.Side or "Allied"
	Armor.Setup(u)
	local spec = u.Spec
	u.Gun = u.GunData or Catalog.Guns.F34
	u.Reload = u.Gun.Reload or m:GetAttribute("ReloadTime") or 8
	u.Power = u.Gun.HE or m:GetAttribute("Power") or 1
	u.Traverse = math.rad((spec and spec.Traverse) or m:GetAttribute("Traverse") or 26)
	u.Casemate = spec and spec.Casemate and math.rad(spec.Casemate) or nil
	u.MaxHealth = (spec and spec.Health) or m:GetAttribute("MaxHealthStat") or 100
	u.Health = u.Health or u.MaxHealth
	u.Known, u.SpotAcc, u.Visible = {}, {}, {}
	u.CannonReady, u.MGReady, u.HullMGReady = 0, 0, 0
	u.ScanSide, u.ScanHold = 1, 0
	u.NextSense = os.clock() + math.random() * 0.2
	u.LastTY, u.LastGP = nil, nil
	for _, sec in u.Secondaries or {} do
		sec.Yaw = sec.RestYaw or 0; sec.Known = {}; sec.Acc = {}; sec.NextFire = 0; sec.ScanDir = 1; sec.LastSet = sec.Yaw
		sec.W = SEC_WEAPONS[sec.Spec.Weapon] or SEC_WEAPONS.DT
		sec.ArcC = math.rad(sec.Spec.Arc[1]); sec.ArcH = math.rad(sec.Spec.Arc[2])
	end
	Battle.Tanks[u] = true; Battle.TankByModel[m] = u
	m:SetAttribute("Health", math.floor(u.Health + 0.5)); m:SetAttribute("MaxHealth", u.MaxHealth)
	m:SetAttribute("Side", u.Side)
end
function TC.Remove(u)
	Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil
end

-- ---------- sensing ----------
local function sightParams()
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local A = Battle.Area()
	local list = { A:FindFirstChild("Zones") }
	for _, g in Battle.Glass do table.insert(list, g) end
	if A:FindFirstChild("Buildings") then
		for _, b in A.Buildings:GetChildren() do local n = b:FindFirstChild("Nav"); if n then table.insert(list, n) end end
	end
	rp.FilterDescendantsInstances = list
	return rp
end
TC.SightParams = sightParams
local function hostiles(u)
	return function()
		return coroutine.wrap(function()
			if u.Side ~= "Axis" then for s in Battle.Soldiers do coroutine.yield(s) end end
			for o in Battle.Tanks do if o ~= u and not o.Destroyed and o.Side ~= u.Side and not o.InSafe then coroutine.yield(o) end end
		end)
	end
end
local function canSeeContact(rp, eye, c, selfModel)
	local p = cpos(c)
	local hit = workspace:Raycast(eye, p - eye, rp)
	if not hit then return false end
	if isVehicle(c) then return Battle.UnitFromPart(hit.Instance) == c end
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
	local mateEngaged = false
	for _, o in mates do if o ~= u and not o.Destroyed and (o.EngagedUntil or 0) > now then mateEngaged = true break end end
	u.MateEngaged = mateEngaged
	for c in hostiles(u)() do
		if not gone(c) then
			local p = cpos(c)
			local to = p - eye
			local d = Vector3.new(to.X, 0, to.Z).Magnitude
			local visible, sightAng = false, math.pi
			local vehicle = isVehicle(c)
			if d < VIEW_RANGE * (u.VisionMul or 1) then
				local bearing = yawOf(to)
				local hullAng = math.abs(wrap(bearing - u.Yaw))
				sightAng = math.abs(wrap(bearing - turretBearing))
				local elev = math.atan2(to.Y, d)
				local ducked = not vehicle and c.Model:GetAttribute("Pose") == "Cover"
				local inView = sightAng < SIGHT_FOV or (not engaged and hullAng < HULL_FOV)
				if d < (vehicle and 14 or 7) or (not ducked and inView and elev < MAX_ELEV) then
					visible = canSeeContact(rp, eye, c)
				end
			end
			-- whoever fires from behind cover gives himself away: flash, dust and noise mark the spot for a few
			-- seconds, so the platoon knows where he is even without a clear line of sight
			local shotT = c.Model and c.Model:GetAttribute("ShotT")
			if not visible and shotT and workspace:GetServerTimeNow() - shotT < REVEAL_TIME and d < VIEW_RANGE * (u.VisionMul or 1) * 1.25 then
				if not u.Known[c] and u.Side ~= "Axis" then TC.Callout(u, c, now, mates) end
				u.Known[c] = now
				u.SpotAcc[c] = math.max(u.SpotAcc[c] or 0, 0.4)
				if u.Side ~= "Axis" and c.Model then c.Model:SetAttribute("SpottedAt", workspace:GetServerTimeNow()); c.Model:SetAttribute("Revealed", shotT) end
			end
			if visible then
				u.SpotAcc[c] = (u.SpotAcc[c] or 0) + 0.2
				local need
				if vehicle then
					need = 0.25 + d / 170 + (math.abs(u.Speed) > 1 and 0.3 or 0) - (math.abs(c.Speed or 0) > 1 and 0.15 or 0)
					if c.CamoMul and math.abs(c.Speed or 0) < 0.5 then need *= c.CamoMul end
				else
					need = 0.35 + d / 110 + ((c.InBuilding and c.AtCover) and 0.9 or 0) + (math.abs(u.Speed) > 1 and 0.4 or 0)
				end
				if engaged and sightAng >= SIGHT_FOV * 0.5 then need *= 1.8 end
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
	-- radio / hand signals: share fresh contacts with nearby friendly vehicles
	for _, o in mates do
		-- (a recon light tank radios everything it spots to the whole platoon, however far)
		if o ~= u and not o.Destroyed and ((o.Pos - u.Pos).Magnitude < 60 or o.Recon) then
			for c, t in o.Known do if now - t < 1.5 and not u.Known[c] then u.Known[c] = t end end
		end
	end
	-- forget stale contacts, pick a target: armour that can hurt us first, then AT men, then the rest
	local best, bs
	for c, t in u.Known do
		if gone(c) or now - t > 6 or c.InSafe then u.Known[c] = nil; u.Visible[c] = nil; u.SpotAcc[c] = nil
		else
			local p = cpos(c)
			local d = (p - u.Pos).Magnitude
			local score
			if isVehicle(c) then
				score = -d + ((c.Spec and c.Spec.Soft) and 60 or 130) + (u.Visible[c] and 40 or 0) + (c.Target == u and 50 or 0)
			else
				score = -d + (c.Role == "AT" and 80 or 0) + (u.Visible[c] and 40 or 0)
			end
			local _, pitch = solve(u, p)
			if pitch > GUN_MAX + 0.02 or pitch < GUN_MIN - 0.02 then
				score -= 200
				if pitch > GUN_MAX and u.Visible[c] and d < 40 then u.TooHigh = p; u.TooHighT = now end
			end
			if not bs or score > bs then best, bs = c, score end
		end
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
	local r = math.rad(deg)
	return (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles((math.random() - 0.5) * 2 * r, (math.random() - 0.5) * 2 * r, 0)).LookVector
end
local function shotParams(u) return Battle.ShotParams({ u.Model }) end
local function friendInWay(u, from: Vector3, to: Vector3)
	local rp = Battle.ShotParams({ u.Model })
	local list = rp.FilterDescendantsInstances
	for _, g in Battle.Glass do table.insert(list, g) end
	rp.FilterDescendantsInstances = list
	local hit = workspace:Raycast(from, to - from, rp)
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
	local spread = 0.35
	if spd > 0.5 then spread += ((u.SlowAdvance and spd <= SLOW_SPEED + 0.5) and 0.25 or (0.6 + spd * 0.15)) * (u.MoveSpreadMul or 1) end
	if (u.GunnerHurtUntil or 0) > os.clock() then spread *= 1.8 end
	return spread
end
local function shellImpact(u, hit, to, dir, dist)
	if hit then
		local o = Battle.UnitFromPart(hit.Instance)
		if o and o.Side == u.Side then
			Battle.Fx("Spark", hit.Position, hit.Normal, 3)        -- glanced off a friendly hull
		elseif o then
			local r = Battle.ShellHit(o, hit.Instance, hit.Position, dir, u.Gun, dist, u)
			-- soft targets and HE overpressure still throw shrapnel around
			if r and r.Outcome == "Pen" and o.Spec and o.Spec.Soft then Battle.Explode(hit.Position, hit.Normal, 2.0 * (0.55 + 0.45 * u.Power), nil, dir, 0.3) end
		else
			local pw = u.Power or 1
			Battle.Explode(hit.Position, hit.Normal, 2.6 * (0.55 + 0.45 * pw), hit.Instance, dir, pw)
		end
	else
		Battle.Fx("Explosion", to, Vector3.yAxis, 1.5)
	end
end
local function fireCannon(u, now)
	local rounds = u.Gun.Burst or 1
	local reload = u.Reload * (u.ReloadMul or 1) * (((u.GunnerHurtUntil or 0) > now) and 1.6 or 1)
	u.CannonReady = now + reload
	u.Model:SetAttribute("ReloadEnd", workspace:GetServerTimeNow() + reload)
	for k = 1, rounds do
		task.delay((k - 1) * 0.16, function()
			if u.Destroyed then return end
			local g = gunCF(u, u.TurretYaw, u.GunPitch)
			local muzzle = (g * u.MuzzleRel).Position
			local dir = dispersed(g.LookVector, spreadOf(u) * (k > 1 and 1.6 or 1))
			local hit = workspace:Raycast(muzzle, dir * 300, shotParams(u))
			local to = hit and hit.Position or muzzle + dir * 300
			Battle.Fx("Cannon", u.Model, muzzle, dir)
			u.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())   -- muzzle flash + dust: gives the position away
			Battle.Fx("Tracer", muzzle, to, "Shell")
			local lf = CFrame.Angles(0, u.Yaw, 0):VectorToObjectSpace(dir)
			local kick = math.clamp(u.Gun.Cal / 76, 0.3, 1.6)
			u.KickT0 = os.clock(); u.KickP = 0.075 * kick * (-lf.Z); u.KickR = -0.075 * kick * lf.X; u.KickShove = Vector3.new(-dir.X, 0, -dir.Z) * 0.35 * kick
			Battle.Noise(muzzle, 110)
			local dist = (to - muzzle).Magnitude
			task.delay(dist / 400, function() shellImpact(u, hit, to, dir, dist) end)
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
			local hit = workspace:Raycast(from, dir * 160, rp)
			local to = hit and hit.Position or from + dir * 160
			local s = hit and Battle.SoldierFromPart(hit.Instance)
			local veh = hit and Battle.UnitFromPart(hit.Instance)
			local hk = "None"
			if veh then
				s = nil; hk = "Spark"
				if veh.Side ~= u.Side and veh.Spec and veh.Spec.Soft and not veh.Destroyed then
					veh.Health = math.max(0, veh.Health - 2.5); veh.Model:SetAttribute("Health", math.floor(veh.Health + 0.5))
					if veh.Health <= 0 and veh.OnDestroyed then veh.OnDestroyed(veh, u) end
				end
			elseif s then Battle.DamageSoldier(s, dmg or 45); hk = "Body"
			elseif hit then
				hk = "Spark"
				if hit.Instance.Name == "Window" and hit.Instance.Transparency > 0.4 then
					Battle.Fx("Glass", hit.Instance.Position, hit.Normal); hit.Instance:Destroy(); Battle.RefreshGlass()
				end
			end
			if fxKind == "Rifle" then Battle.Fx("Rifle", from, to) else Battle.Fx("MG", from, to, hk, i == 1, kind) end
			task.wait(0.09)
		end
	end)
end

-- ---------- secondary mounts ----------
local function secPivot(u, sec) return hullCF(u) * sec.C0 * CFrame.Angles(0, sec.Yaw - (sec.RestYaw or 0), 0) end
local function secMuzzle(u, sec) return secPivot(u, sec):PointToWorldSpace(sec.Muzzle) end
function TC.SenseSecondaries(u, now, rp)
	if not u.Secondaries or #u.Secondaries == 0 then return end
	local busy = {}
	if u.Target then busy[u.Target] = true end
	for _, sec in u.Secondaries do
		local from = secMuzzle(u, sec)
		local bestC, bestS
		for c in hostiles(u)() do
			if not gone(c) and (not isVehicle(c) or (c.Spec and c.Spec.Soft)) then
				local p = cpos(c)
				local to = p - from
				local d = to.Magnitude
				if d < SEC_RANGE then
					local rel = wrap(yawOf(to) - u.Yaw)
					local inArc = math.abs(wrap(rel - sec.ArcC)) <= sec.ArcH
					local inFov = math.abs(wrap(rel - sec.Yaw)) < SEC_FOV or d < 8
					if inArc and inFov and canSeeContact(rp, from, c) then
						sec.Acc[c] = (sec.Acc[c] or 0) + 0.2
						if sec.Acc[c] >= 0.3 + d / 140 then sec.Known[c] = now end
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
				local sc = -d - (busy[c] and 35 or 0) + (c.Role == "AT" and 30 or 0)
				if not bestS or sc > bestS then bestC, bestS = c, sc end
			end
		end
		sec.Target = bestC
		if bestC then busy[bestC] = true end
	end
end
local function stepSecondaries(u, dt, now)
	for _, sec in u.Secondaries or {} do
		local want
		local c = sec.Target
		if c and gone(c) then sec.Target = nil; c = nil end
		if c then
			want = wrap(yawOf(cpos(c) - secMuzzle(u, sec)) - u.Yaw)
		else
			-- idle: sweep the arc slowly
			want = sec.ArcC + sec.ScanDir * sec.ArcH * 0.7
			if math.abs(wrap(want - sec.Yaw)) < math.rad(3) then sec.ScanDir = -sec.ScanDir end
		end
		-- keep inside the arc
		local off = wrap(want - sec.ArcC)
		want = sec.ArcC + math.clamp(off, -sec.ArcH, sec.ArcH)
		local rate = math.rad(sec.W.Rate) * (c and 1 or 0.35)
		sec.Yaw += math.clamp(wrap(want - sec.Yaw), -rate * dt, rate * dt)
		if math.abs(wrap(sec.Yaw - sec.LastSet)) > math.rad(0.7) then
			sec.LastSet = sec.Yaw
			sec.Motor.C0 = sec.C0 * CFrame.Angles(0, sec.Yaw - (sec.RestYaw or 0), 0)
		end
		if c and not u.InSafe and now > sec.NextFire and math.abs(wrap(want - sec.Yaw)) < math.rad(4) then
			sec.NextFire = now + sec.W.Interval
			mgBurst(u, function() return secMuzzle(u, sec) end, c, "Sec", sec.W.Burst, sec.W.Dmg, sec.W.Spread, sec.W.Fx)
		end
	end
end

-- ---------- per-frame ----------
function TC.Step(u, dt, now)
	if u.Destroyed then return end
	-- internal damage: repair clocks (a field mechanic nearby speeds them up)
	Battle.Modules.Step(u, now, dt, u.RepairBoost)
	-- engine fire
	if u.BurnUntil and now < u.BurnUntil then
		u.Health = math.max(0, u.Health - 4 * dt)
		u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
		if u.Health <= 0 and u.OnDestroyed then u.OnDestroyed(u, u.LastShooter) return end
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
				local pts = Armor.AimPoints(s, muzzle, u.Gun, (s.Pos - u.Pos).Magnitude, spreadOf(u) * (u.AimMul or 1))
				local pick = pts[1]
				if pick then
					u.AimOff = Armor.HullCF(s):PointToObjectSpace(pick.Pos); u.AimPlate = pick.Plate
				else
					u.AimOff = Vector3.new(0, (s.HullSize and s.HullSize.Y * 0.5) or 1.5, 0); u.AimPlate = nil
				end
			end
			aimP = Armor.HullCF(s):PointToWorldSpace(u.AimOff)
		else
			aimP = s.Root.Position + Vector3.new(0, 0.2, 0)
		end
		ty, tp = solve(u, aimP)
	else
		tp = 0
		if u.Arrived and math.abs(u.Speed) < 0.3 and u.WatchBearing then
			local center, half = wrap(u.WatchBearing - u.Yaw), u.WatchHalf or math.rad(60)
			if u.MateEngaged then half *= 1.15 end
			ty = center + u.ScanSide * half * 0.8
			if math.abs(wrap(ty - u.TurretYaw)) < math.rad(2) then
				if u.ScanHold == 0 then u.ScanHold = now + (u.MateEngaged and 0.5 or 1.2) + math.random() * (u.MateEngaged and 0.4 or 1)
				elseif now > u.ScanHold then u.ScanHold = 0; u.ScanSide = -u.ScanSide end
			end
		elseif u.Arrived and math.abs(u.Speed) < 0.3 then
			ty = u.ScanSide * math.rad(20)
			if math.abs(wrap(ty - u.TurretYaw)) < math.rad(2) then
				if u.ScanHold == 0 then u.ScanHold = now + 2 + math.random() * 2
				elseif now > u.ScanHold then u.ScanHold = 0; u.ScanSide = -u.ScanSide end
			end
		else
			ty = u.MoveTurret or 0
		end
	end
	-- casemate: the gun only traverses a few degrees; ask the hull to turn
	if u.Casemate then
		if s and ty and math.abs(wrap(ty)) > u.Casemate * 0.8 then u.WantHullYaw = wrap(u.Yaw + ty) else u.WantHullYaw = nil end
		ty = math.clamp(wrap(ty), -u.Casemate, u.Casemate)
	end
	tp = math.clamp(tp, GUN_MIN, GUN_MAX)
	local ey = wrap(ty - u.TurretYaw)
	local tr = u.Traverse or TRAVERSE
	u.TurretYaw = wrap(u.TurretYaw + math.clamp(ey, -tr * dt, tr * dt))
	u.GunPitch += math.clamp(tp - u.GunPitch, -ELEV * dt, ELEV * dt)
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
	local areaFire = s and not vehicle and not u.Visible[s] and s.InBuilding and u.Known[s] and now - u.Known[s] < 6
	if not s or not (u.Visible[s] or areaFire) then return end
	u.EngagedUntil = now + 4
	local yErr = math.abs(wrap(ty - u.TurretYaw))
	local pErr = math.abs(tp - u.GunPitch)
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
	local tol = vehicle and math.rad(0.8) or math.rad(1.2)
	if wantGun and now > u.CannonReady and Battle.Modules.CanFire(u) and yErr < tol and pErr < tol and (math.abs(u.Speed) < 2.5 or u.SlowAdvance or vehicle or s.Role == "AT" or d < 45) then
		fireCannon(u, now)
	elseif not areaFire and now > u.MGReady and yErr < math.rad(3) and d < 110 and (not vehicle or (s.Spec and s.Spec.Soft)) then
		u.MGReady = now + 1.6
		mgBurst(u, function() return (gunCF(u, u.TurretYaw, u.GunPitch) * u.CoaxRel).Position end, s, "Coax")
	end
	-- bow machine gun covers a narrow arc ahead of the hull
	local hullAng = math.abs(wrap(yawOf(cpos(s) - u.Pos) - u.Yaw))
	if not areaFire and (not vehicle or (s.Spec and s.Spec.Soft)) and now > u.HullMGReady and hullAng < math.rad(12) and d < 90 and not friendInWay(u, (hullCF(u) * u.HullMG).Position, cpos(s)) then
		u.HullMGReady = now + 2.0
		mgBurst(u, function() return (hullCF(u) * u.HullMG).Position end, s, "Hull")
	end
end

-- watch sectors for a formation slot (world bearing + half width)
function TC.Sector(n: number, o, baseYaw: number)
	if n <= 1 then return baseYaw, math.rad(80) end
	if n == 2 then return baseYaw + (o[1] < 0 and math.rad(45) or math.rad(-45)), math.rad(60) end
	if o[1] == 0 and o[2] == 0 then return baseYaw, math.rad(65) end
	return baseYaw - math.atan2(o[1], o[2]), math.rad(65)
end

return TC
