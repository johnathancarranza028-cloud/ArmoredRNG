--[[
	Interior - what is behind the armour, and what a round does once it is through (War Thunder style).

	Every armoured vehicle gets an interior laid out from its drive arrangement (engine at the back and the
	gearbox in the nose; Soviet: both at the back; the open SPGs: engine in front): the crew in their seats, the
	engine and fuel tanks, the transmission, the turret ring and its traverse drive, the gun's breech, its
	elevating gear and the gunner's sight, and the ammunition racks (sponsons, floor bins, the turret bustle).
	Hull parts live in the hull's frame, turret parts in the turret's (they turn with it).

	A penetration then throws real fragments through that interior, each a ray that hits what it passes:
	  AP / APBC          the shot itself carries on, and a wide cone of spall comes off the back of the plate
	  APC / APCBC        the same, a little narrower (the cap holds the nose together)
	  APHE (APC-HE, APCBC-HE, APHEBC)   the shell runs on for its fuse delay (a metre or two), then the charge
	                     bursts: a sphere of fragments through the whole compartment
	  APCR               the tungsten core and a narrow cone of its own pieces
	  APDS               a thin dart: the core and very little spall
	  HEAT               the jet (long, narrow, very hot) and a little spall
	  HE through a thin plate   bursts just inside
	Each fragment can knock out a crewman (the seat is refilled by the others: Crew), damage a module (Modules),
	set off ammunition, or start a fuel fire (petrol far more readily than diesel). Spall liners (u.SpallMul)
	thin out the spall cone, not the core or a burst.

	I.Resolve(u, pos, dir, gun, r) -> { Crew = {roles}, Modules = {names}, Ammo = bool, Fire = bool, N = frags }
	(the caller applies them). Set workspace attribute XRayLog to print every penetration's fragments.
]]
local I = {}

local REAR_DRIVE = { "^T34", "^T3485", "^KV", "^IS", "^BT", "^T26", "^T28", "^T35", "^T50", "^T60", "^T70", "^SU", "^ISU", "^SMK", "^T44" }
local FRONT_ENGINE = { "^SU76", "^Hetzer", "^Marder", "^Wespe", "^M7", "^Nashorn", "^Hummel", "^StuH" }
-- diesel engines (Soviet V-2, the M4A2's GM twin diesel, the Japanese Mitsubishi diesels, the Matilda's and
-- later Valentines' AEC / GMC diesels): their fuel catches far less readily than petrol
local DIESEL = { "^T34", "^T3485", "^KV", "^IS", "^T50", "^SU1", "^ISU", "^M4A2", "^Chi", "^HaGo", "^KeNi", "^KaMi", "^KaChi", "^Type89", "^Matilda", "^Valentine", "^BT7M" }
local function idMatch(id, list) for _, p in list do if id:find(p) then return true end end return false end

local function box(n, k, f, a, b, extra)
	local e = { N = n, K = k, F = f, A = a, B = b }
	if extra then for x, y in extra do e[x] = y end end
	return e
end
local V = Vector3.new
-- mirror a box left-right
local function mir(e, n)
	local c = table.clone(e)
	c.N = n or e.N
	c.A = V(-e.B.X, e.A.Y, e.A.Z); c.B = V(-e.A.X, e.B.Y, e.B.Z)
	return c
end

-- the frames: the hull (normalised: x -1..1 across, y 0 belly .. 1 hull roof, z -1 nose .. 1 tail) and the
-- turret (x, y, z each -1..1 of the turret base's box; -z the front)
local function frames(u)
	local m = u.Model
	local hs = (m and m:GetAttribute("HullSize")) or u.HullSize or V(3.4, 3.2, 8)
	local root = u.Root
	local hcf = (root and root:IsA("BasePart")) and root.CFrame or (CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw or 0, 0))
	local tb = m and m:FindFirstChild("Turret") and m.Turret:FindFirstChild("TurretBase")
	local cache = u._IntFrames
	if not cache then
		cache = {}
		-- (the hull frame is the hull itself: the box round every part outside the turret, root-local. HullSize is
		--  the whole model's box, gun overhang included, and the root isn't the hull's middle, so the frame ran
		--  from in front of the nose and a casemate's crew boxes landed in the engine bay: front-plate hits on the
		--  Jagdpanther and StuG G listed Engine - Tester, v2500. Height stays HullSize's)
		if m and root and root:IsA("BasePart") then
			local lo, hi
			local turret = m:FindFirstChild("Turret")
			for _, q in m:GetDescendants() do
				if q:IsA("BasePart") and q ~= root and q.Transparency < 0.9 and not (turret and q:IsDescendantOf(turret))
					and not q:FindFirstAncestor("HatchCrew") and not (q.Parent and q.Parent:FindFirstChildOfClass("Humanoid")) then
					local cf, s = root.CFrame:ToObjectSpace(q.CFrame), q.Size / 2
					for _, c in { V(1, 1, 1), V(-1, 1, 1), V(1, -1, 1), V(1, 1, -1), V(-1, -1, 1), V(-1, 1, -1), V(1, -1, -1), V(-1, -1, -1) } do
						local p = cf * (s * c)
						lo = lo and lo:Min(p) or p; hi = hi and hi:Max(p) or p
					end
				end
			end
			if lo and hi.Z - lo.Z > hs.Z * 0.45 and hi.Z - lo.Z < hs.Z * 1.05 and hi.X - lo.X > hs.X * 0.5 then
				cache.Off = CFrame.new((lo.X + hi.X) / 2, 0, (lo.Z + hi.Z) / 2)
				cache.HS = V(math.min(hi.X - lo.X, hs.X * 1.05), hs.Y, hi.Z - lo.Z)
			end
		end
		if cache.Off then hcf = hcf * cache.Off; hs = cache.HS end
		-- the hull roof: the bottom of the turret (where its ring sits), else most of the way up
		local yt = hs.Y * 0.62
		local rz = 0
		local RP = require(game.ReplicatedStorage.Squads.RigPivot)
		local cid = (m and m:GetAttribute("TankId")) or u.TankId
		local trun = RP.IsCasemate(cid) and m and m:FindFirstChild("Turret") and RP.Trunnion(m.Turret:FindFirstChild("Gun"))
		if trun then
			-- a casemate (17 Dec 2026): its TurretBase is only a small marker at the gun, so the frame is the
			-- fighting compartment - the roof a little over the gun mount, the mount at the trunnion
			local l = hcf:PointToObjectSpace(trun)
			yt = math.clamp(l.Y + 0.55, hs.Y * 0.35, hs.Y * 0.95)
			rz = math.clamp(l.Z / (hs.Z / 2), -0.8, 0.8)
			cache.Casemate = true
		elseif tb then
			local l = hcf:PointToObjectSpace(tb.Position)
			yt = math.clamp(l.Y - tb.Size.Y * 0.35, hs.Y * 0.35, hs.Y * 0.8)
			-- (a casemate's "ring" is its gun mount at the trunnion, not Turret.RingCentre: the StuG G's sits on the
			--  engine deck - RigPivot, the rule the battle rig uses, 17 Dec 2026)
			local rc = require(game.ReplicatedStorage.Squads.RigPivot).CasemateLocal(m, hcf) or m.Turret:GetAttribute("RingCentre")
			rz = math.clamp(((rc and rc.Z) or l.Z) / (hs.Z / 2), -0.8, 0.8)
		end
		cache.YB = hs.Y * 0.16
		cache.YT = yt
		cache.RZ = rz
		u._IntFrames = cache
		return hcf, hs, tb, cache
	end
	if cache.Off then hcf = hcf * cache.Off; hs = cache.HS end
	return hcf, hs, tb, cache
end

function I.Layout(u)
	if u._IntLayout then return u._IntLayout end
	local m = u.Model
	local id = tostring((m and m:GetAttribute("TankId")) or u.TankId or "")
	local _, _, tb, fr = frames(u)
	local L = {}
	local function add(e) table.insert(L, e) end
	local rear = idMatch(id, REAR_DRIVE)
	local fronteng = idMatch(id, FRONT_ENGINE)
	local rz = fr.RZ
	if fronteng then
		add(box("Engine", "Module", "H", V(-0.62, 0.05, -0.97), V(0.62, 0.85, -0.45)))
		add(box("Driver", "Crew", "H", V(-0.6, 0.05, -0.45), V(-0.12, 0.9, -0.15), { R = "D" }))
		add(box("Radio operator", "Crew", "H", V(0.12, 0.05, -0.45), V(0.6, 0.9, -0.15), { R = "R" }))
		local am = box("Ammo racks", "Ammo", "H", V(-0.97, 0.2, -0.05), V(-0.6, 0.95, 0.8))
		add(am); add(mir(am))
		add(box("Fuel tank", "Fuel", "H", V(-0.45, 0, 0.6), V(0.45, 0.3, 0.97)))
	elseif rear then
		add(box("Engine", "Module", "H", V(-0.62, 0.05, 0.3), V(0.62, 0.85, 0.78)))
		add(box("Transmission", "Module", "H", V(-0.7, 0, 0.78), V(0.7, 0.62, 1)))
		add(box("Driver", "Crew", "H", V(-0.6, 0.05, -0.88), V(-0.12, 0.9, -0.5), { R = "D" }))
		add(box("Radio operator", "Crew", "H", V(0.12, 0.05, -0.88), V(0.6, 0.9, -0.5), { R = "R" }))
		-- (the T-34s and KVs: fuel tanks along the sides of the fighting compartment, the rounds in floor bins)
		local fu = box("Fuel tank", "Fuel", "H", V(-0.98, 0.25, -0.25), V(-0.62, 0.95, 0.3))
		add(fu); add(mir(fu))
		add(box("Ammo bins", "Ammo", "H", V(-0.5, 0, -0.45), V(0.5, 0.22, 0.3)))
	else
		add(box("Engine", "Module", "H", V(-0.62, 0.05, 0.42), V(0.62, 0.85, 0.97)))
		add(box("Transmission", "Module", "H", V(-0.7, 0, -1), V(0.7, 0.55, -0.72)))
		add(box("Driver", "Crew", "H", V(-0.6, 0.05, -0.72), V(-0.12, 0.9, -0.38), { R = "D" }))
		add(box("Radio operator", "Crew", "H", V(0.12, 0.05, -0.72), V(0.6, 0.9, -0.38), { R = "R" }))
		-- (the gearbox between the driver and the radio operator - Tiger, Panther, Pz IV, Sherman: a shot down the
		--  middle of the front plate went between the two seats and on to the engine without touching anything -
		--  Tester, v2503)
		add(box("Gearbox", "Module", "H", V(-0.12, 0, -0.72), V(0.12, 0.62, -0.38), { Mod = "Transmission" }))
		local am = box("Ammo racks", "Ammo", "H", V(-0.98, 0.3, -0.35), V(-0.62, 0.95, 0.3))
		add(am); add(mir(am))
		add(box("Ammo bins", "Ammo", "H", V(-0.45, 0, -0.3), V(0.45, 0.2, 0.3)))
		local fu = box("Fuel tank", "Fuel", "H", V(-0.95, 0.1, 0.42), V(-0.64, 0.85, 0.9))
		add(fu); add(mir(fu))
	end
	-- sub-turret gunners (T-28, T-35, SMK, M3 Lee...): in the hull's front corners
	for k = 1, 6 do
		if u.Crew and u.Crew.Seats then
			for _, s in u.Crew.Seats do
				if s.Role == ("S" .. k) then
					local x0 = (k % 2 == 1) and -0.98 or 0.55
					add(box("Turret gunner", "Crew", "H", V(x0, 0.45, -0.95), V(x0 + 0.43, 1.05, -0.5), { R = s.Role }))
				end
			end
		end
	end
	if tb and not fr.Casemate then
		-- (the turret crew sit in the basket, down in the hull: their boxes reach from the turret down to a
		--  quarter of the way up the hull, not just to the bottom of the turret base - a front-plate shot under
		--  the turret found no crew and went on to the engine - Tester, v2503)
		local fl = -1
		do
			local hcf, hs = frames(u)
			local ty = hcf:PointToObjectSpace(tb.Position).Y
			local floorY = fr.YB + (fr.YT - fr.YB) * 0.25
			if tb.Size.Y > 0.2 then fl = -math.clamp((ty - floorY) / (tb.Size.Y / 2), 1, 6) end
		end
		-- the turret ring and its race in the hull roof
		add(box("Turret ring", "Module", "H", V(-0.55, 0.82, rz - 0.3), V(0.55, 1.04, rz + 0.3), { Mod = "Traverse" }))
		add(box("Breech", "Module", "T", V(-0.22, -0.45, -0.5), V(0.22, 0.2, -0.02)))
		add(box("Elevation", "Module", "T", V(-0.48, -0.6, -0.7), V(-0.22, -0.05, -0.35)))
		add(box("Gunner's sight", "Module", "T", V(-0.62, -0.15, -1), V(-0.3, 0.35, -0.72), { Mod = "Optics" }))
		-- (the traverse drive sits at the bottom of the basket, in its middle, under the gun - v2503)
		add(box("Traverse drive", "Module", "T", V(-0.3, fl, -0.35), V(0.3, fl + 0.9, 0.35), { Mod = "Traverse" }))
		add(box("Gunner", "Crew", "T", V(-0.78, fl, -0.55), V(-0.28, 0.25, 0), { R = "G" }))
		add(box("Commander", "Crew", "T", V(-0.75, fl, 0), V(-0.2, 0.8, 0.55), { R = "C" }))
		add(box("Loader", "Crew", "T", V(0.0, fl, -0.4), V(0.78, 0.25, 0.3), { R = "L" }))
		add(box("Turret rack", "Ammo", "T", V(-0.75, -0.5, 0.62), V(0.75, 0.4, 0.99)))
	else
		-- a casemate: the gun and its crew in the fighting compartment, laid out from the gun mount back (the
		-- boxes were drawn for a mount at z -0.6; `s` moves them to where this vehicle's trunnion is - 17 Dec 2026:
		-- the casemates took the turret branch and scaled their crew to the 0.4-stud TurretBase marker, so a
		-- penetration of the front plate almost never found a crewman)
		local s = fr.Casemate and math.clamp(rz + 0.6, -0.3, 0.75) or 0
		local function at(n, k, a, b, x) add(box(n, k, "H", a + V(0, 0, s), b + V(0, 0, s), x)) end
		if fr.Casemate then at("Gun mount", "Module", V(-0.3, 0.6, -0.72), V(0.3, 1, -0.52), { Mod = "Traverse" }) end
		at("Breech", "Module", V(-0.2, 0.45, -0.55), V(0.2, 0.85, -0.3))
		at("Elevation", "Module", V(-0.45, 0.4, -0.6), V(-0.2, 0.75, -0.35))
		at("Gunner's sight", "Module", V(-0.5, 0.75, -0.75), V(-0.25, 1, -0.55), { Mod = "Optics" })
		at("Gunner", "Crew", V(-0.6, 0.1, -0.38), V(-0.12, 0.95, 0.02), { R = "G" })
		at("Loader", "Crew", V(0.12, 0.1, -0.32), V(0.6, 0.9, 0.08), { R = "L" })
		at("Commander", "Crew", V(-0.4, 0.2, 0.02), V(0.1, 1, 0.38), { R = "C" })
		if fr.Casemate then
			-- (the fighting compartment and the engine bay don't share space: a casemate up front ends at the engine
			--  bulkhead; one at the back (the Ferdinand's, behind its mid-mounted engines) puts the engine and its
			--  fuel ahead of it - 17 Dec 2026)
			local c0, c1 = math.huge, -math.huge
			local comp = {}
			for _, e in L do if e.F == "H" and (e.N == "Gun mount" or e.N == "Breech" or e.N == "Elevation" or e.N == "Gunner's sight" or e.N == "Gunner" or e.N == "Loader" or e.N == "Commander") then table.insert(comp, e); c0 = math.min(c0, e.A.Z); c1 = math.max(c1, e.B.Z) end end
			for _, e in L do
				if e.N == "Engine" and e.A.Z < c1 and e.B.Z > c0 then
					if rz > 0 then
						local z1 = c0 - 0.02
						local z0 = math.max(-0.35, z1 - (e.B.Z - e.A.Z))
						local dz = z1 - e.B.Z
						e.A = V(e.A.X, e.A.Y, z0); e.B = V(e.B.X, e.B.Y, z1)
						for _, f in L do if f.K == "Fuel" and f.A.Z < c1 and f.B.Z > c0 then f.A = V(f.A.X, f.A.Y, math.max(z0, f.A.Z + dz)); f.B = V(f.B.X, f.B.Y, math.max(z0 + 0.1, f.B.Z + dz)) end end
					else
						local zEnd = e.A.Z - 0.02
						for _, c in comp do
							if c.B.Z > zEnd then c.B = V(c.B.X, c.B.Y, zEnd) end
							if c.A.Z > c.B.Z - 0.12 then c.A = V(c.A.X, c.A.Y, c.B.Z - 0.12) end
						end
					end
				end
			end
		end
	end
	u._IntLayout = L
	u._Diesel = idMatch(id, DIESEL)
	return L
end

-- ray (o -> o + v, t in 0..1) against an axis-aligned box: entry t, or nil
local function slab(o, v, a, b)
	local t0, t1 = 0, 1
	for _, ax in { "X", "Y", "Z" } do
		local oo, vv, lo, hi = o[ax], v[ax], a[ax], b[ax]
		if math.abs(vv) < 1e-6 then
			if oo < lo or oo > hi then return nil end
		else
			local ta, tb = (lo - oo) / vv, (hi - oo) / vv
			if ta > tb then ta, tb = tb, ta end
			if ta > t0 then t0 = ta end
			if tb < t1 then t1 = tb end
			if t0 > t1 then return nil end
		end
	end
	return t0
end

-- the families' fragments: cone (degrees), how many (+1 per `per` mm of calibre), reach (x hull length), energy
local SPALL = {
	AP = { Cone = 24, N = 7, Per = 18, Reach = 0.45, E = 0.5 },
	APBC = { Cone = 24, N = 7, Per = 18, Reach = 0.45, E = 0.5 },
	APC = { Cone = 20, N = 6, Per = 18, Reach = 0.45, E = 0.5 },
	APCBC = { Cone = 20, N = 6, Per = 18, Reach = 0.45, E = 0.5 },
	APHE = { Cone = 22, N = 4, Per = 30, Reach = 0.35, E = 0.45 },
	APCR = { Cone = 13, N = 4, Per = 40, Reach = 0.35, E = 0.4 },
	APDS = { Cone = 8, N = 2, Per = 60, Reach = 0.3, E = 0.4 },
	HEAT = { Cone = 15, N = 4, Per = 40, Reach = 0.3, E = 0.45 },
}
local function inCone(d, deg)
	-- a random direction within `deg` of d (uniform over the cap)
	local ca = math.cos(math.rad(deg))
	local z = ca + (1 - ca) * math.random()
	local phi = math.random() * math.pi * 2
	local s = math.sqrt(1 - z * z)
	local up = math.abs(d.Y) < 0.95 and Vector3.yAxis or Vector3.xAxis
	local x = d:Cross(up).Unit
	local y = d:Cross(x).Unit
	return (d * z + x * (s * math.cos(phi)) + y * (s * math.sin(phi))).Unit
end
local function sphereDir(bias)
	local v = Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1)
	if v.Magnitude < 1e-3 then v = Vector3.xAxis end
	v = v.Unit
	if bias then v = (v + bias * 0.55).Unit end
	return v
end

function I.Resolve(u, pos: Vector3, dir: Vector3, gun, r)
	local L = I.Layout(u)
	local hcf, hs, tb, fr = frames(u)
	local fam = gun.Family or gun.Shell or "AP"
	if gun.HEAT then fam = "HEAT" end
	local cal = gun.Cal or 50
	local margin = math.max(0, (r and r.PenValue or gun.Pen or 50) - (r and r.Eff or 0))
	local filler = gun.Filler or 0
	local frags = {}
	local len = hs.Z
	local function frag(o, v, reach, e, core) table.insert(frags, { O = o, V = v * reach, E = e, Core = core }) end
	local burstAt
	if fam == "HE" or gun.HEShell then
		-- an HE shell through a thin plate bursts just inside it
		burstAt = pos + dir * 0.4
	else
		-- the round itself carries on: as far as what's left of its penetration takes it
		local reach = math.clamp(margin / 45, 0.3, 1.1) * len
		if filler > 0 and not (r and r.NoFuse) then
			-- APHE: the fuse delay (~1.2 m on the German APCBC-HE, a little more on the big Soviet rounds),
			-- then it bursts where it has got to
			local fuse = math.clamp(1.4 + cal / 70, 1.6, 3.4)
			reach = math.min(reach, fuse)
			burstAt = pos + dir * reach
		end
		frag(pos, dir, reach, fam == "HEAT" and 1.15 or 1, true)
		local sp = SPALL[fam] or SPALL.AP
		local n = math.floor((sp.N + cal / sp.Per) * (u.SpallMul or 1) + math.random())
		for _ = 1, n do frag(pos, inCone(dir, sp.Cone), sp.Reach * len * (0.6 + math.random() * 0.4), sp.E, false) end
	end
	if burstAt then
		-- the burst: a sphere of fragments (thrown forward a little, the way the shell was going), more and
		-- further-reaching the bigger the charge
		local n = math.clamp(math.floor(8 + filler / 6), 10, 46)
		local reach = math.clamp(0.28 + filler / 450, 0.3, 0.75) * len
		for _ = 1, n do frag(burstAt, sphereDir(dir), reach * (0.55 + math.random() * 0.45), 0.7, false) end
	end
	-- trace every fragment through the interior boxes, in order along its path
	local tcf, ts = tb and tb.CFrame, tb and tb.Size / 2
	local hx, hz = hs.X / 2, hs.Z / 2
	local hy = math.max(0.5, fr.YT - fr.YB)
	local function toH(p) local l = hcf:PointToObjectSpace(p); return V(l.X / hx, (l.Y - fr.YB) / hy, l.Z / hz) end
	local function toHv(v) local l = hcf:VectorToObjectSpace(v); return V(l.X / hx, l.Y / hy, l.Z / hz) end
	local function toT(p) local l = tcf:PointToObjectSpace(p); return V(l.X / ts.X, l.Y / ts.Y, l.Z / ts.Z) end
	local function toTv(v) local l = tcf:VectorToObjectSpace(v); return V(l.X / ts.X, l.Y / ts.Y, l.Z / ts.Z) end
	local out = { Crew = {}, Modules = {}, Ammo = false, Fire = false, N = #frags, Hits = {} }
	local crewSet, modSet = {}, {}
	local manned = {}
	if u.Crew then for _, s in u.Crew.Seats do if s.Man then manned[s.Role] = true end end end
	local diesel = u._Diesel
	for _, f in frags do
		local ho, hv = toH(f.O), toHv(f.V)
		local to, tv
		if tb then to, tv = toT(f.O), toTv(f.V) end
		local hits = {}
		for _, b in L do
			local t
			if b.F == "H" then t = slab(ho, hv, b.A, b.B) elseif tb then t = slab(to, tv, b.A, b.B) end
			if t then table.insert(hits, { T = t, B = b }) end
		end
		table.sort(hits, function(a, c) return a.T < c.T end)
		local e = f.E
		for _, h in hits do
			if e <= 0.05 then break end
			local b = h.B
			if b.K == "Crew" then
				if manned[b.R] then
					local p = f.Core and 0.95 or math.clamp(e * 1.25, 0.2, 0.85)
					if math.random() < p and not crewSet[b.R] then crewSet[b.R] = true; table.insert(out.Crew, b.R); table.insert(out.Hits, b.N) end
				end
				e -= f.Core and 0.2 or 0.35
			elseif b.K == "Module" then
				local mod = b.Mod or b.N
				local p = f.Core and 0.9 or math.clamp(e * 1.1, 0.15, 0.8)
				if math.random() < p and not modSet[mod] then modSet[mod] = true; table.insert(out.Modules, mod); table.insert(out.Hits, b.N) end
				e -= f.Core and 0.35 or 0.5
			elseif b.K == "Ammo" then
				-- a hot fragment or the shot itself into the stowed rounds: propellant catches, or the shells go
				-- (most rounds that reach the racks don't set them off: a fragment through a cartridge case starts
				-- a fire in the propellant only sometimes; the shot itself, or a burst among them, far more often)
				local p = f.Core and 0.15 or e * 0.035
				if math.random() < p then out.Ammo = true; table.insert(out.Hits, b.N) end
				e -= 0.45
			elseif b.K == "Fuel" then
				local p = (f.Core and 0.38 or e * 0.28) * (diesel and 0.4 or 1)
				if math.random() < p and not out.Fire then out.Fire = true; table.insert(out.Hits, b.N) end
				e -= 0.45
			end
		end
	end
	if workspace:GetAttribute("XRayLog") then
		print(string.format("[XRay] %s %s fam=%s margin=%d frags=%d -> crew {%s} modules {%s}%s%s", tostring(u.Short or u.TankId), r and r.Plate or "?", fam, margin, #frags,
			table.concat(out.Crew, ","), table.concat(out.Modules, ","), out.Ammo and " AMMO" or "", out.Fire and " FIRE" or ""))
	end
	return out
end
return I
