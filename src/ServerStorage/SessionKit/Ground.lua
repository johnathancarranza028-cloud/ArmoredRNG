--[[
	Ground (session) - what the ground does to a tank: road and crater remodel step 3 (Coder, 11 Dec 2026).
	Owner-approved rules, the same for both sides (Design Decisions 11 Dec "Road and crater remodel"):
	  G1  craters you drive through: the server keeps a grid of this battle's craters (Destruction.D.Crater calls
	      G.AddCrater) and every ground probe adds the crater's bowl / lip profile (Squads.CraterShape, the same
	      profile the client mesh is built from). The ground slab and the terrain are never cut on the server, so
	      before this the server felt flat ground over every client-cut hole (bug C2, the floating hull).
	  G2  a tank inside the bowl of a crater deeper than CRAWL_DEPTH (150 mm and up) crawls at CRAWL x top speed.
	  G5  a road part under the tracks: x ROAD_MUL. Fields x1.
	  G6  soft ground (mud, snow, sand; any unpaved ground in RAIN / STORM / SNOWSTORM; the thaw / snow / ash
	      fronts): x SOFT[Flotation] (TankCatalog Flotation, Squads.Flotation). Never 0: nothing gets stuck.
	  Rays: G.Cast(origin, dir, params) is workspace:Raycast with the crater bowls cut into the ground and their
	      lips raised: a shell or a sight line goes down into a bowl and can hit a tank in it, and a lip shields
	      what is below it (TankCombat's sight and shots use it; no invisible immunity, no invisible wall).
	API
	  G.Probe(x, z, top, len, params, blur?) -> pos?, hit?   downward ray from `top`, crater profile added
	      (blur: average the profile over a 2.2-stud cross, for the hull's centre height)
	  G.Dip(x, z, y) -> studs                 the crater profile at a point on ground at height y (0 = none)
	  G.InCrater(x, z) -> rec?                inside a crater's bowl
	  G.Mul(u) -> number                      crater / road / soft multiplier for a unit's top speed (cached 0.25 s)
	  G.SurfaceMul(u, hit) -> number, kind    road / soft / firm for a ground ray hit
	  G.RouteCosts(costs) -> costs            path-finder: unpaved field materials cost ROAD_MUL (roads preferred), and
                                          a crater bowl you'd crawl through costs BOWL_COST (CraterUse's CraterBowl
                                          boxes: tanks go round when a short detour exists, owner 11 Dec 2026)
	  G.Cast(origin, dir, params) -> hit?     see Rays
	  G.Stats                                 counters for tests
  G.OnCrater(fn)                          fn(rec) when a crater joins the grid, fn(rec, true) when it leaves
                                          (SessionKit.CraterUse: cover, hull-down and road blocks, G3/G4/G8)
  G.Each() -> iterator over rec           the live craters (rec: X Y Z R D Lip Kg Inst Mat M)
  G.DipAt(x, z, y, blur) -> studs         the profile at a point (blur: the hull's centre average)
  G.SmallDip(x, z, y) -> studs, R         the profile of SMALL craters only (shell holes narrower than a track
                                          gauge), for HullRide's track jolt; every unit gets it as u.RideDip
  G.Version                               bumped whenever a crater joins or leaves
  Dug tank pits (DigIn's DugPit_Soviet, 14 Dec 2026): an oriented box cut into the ground - inside its walls the
  floor lies D below the old ground and a ramp climbs back to it at the rear. As with the craters, the server never
  cuts the slab or the terrain (each client does: SupportClient.DigInPlace.DigInHoles), so probes, rays, the
  drivers' wall check and the parking check add this profile to the ground they meet.
  G.AddPit(id, cf, o) -> rec              cf: ground-level frame at the pit's origin, front = -Z; o = { HX = half the
                                          inside width, HW = half the width over the walls, ZF = the front wall's
                                          outer face, Z0 = its inner face, RZ = the ramp's foot, Z1 = the ramp's top
                                          (ground level), D = depth } (all local z, front negative)
  G.RemovePit(id)                         the ground is whole again
                                          (o.Narrow - a foxhole, DigIn Slice 2: only rays feel it (G.Cast: shots from
                                          above reach the man in it); drivers, probes, the wall check and parking
                                          don't - a hull bridges a 1.5-stud hole, and tanks drive over the arc)
  G.InPit(x, z, grow) -> rec?             inside a pit's box (walls included, grown by `grow`)
  G.InHollow(x, z) -> rec?                in a crater's bowl or a pit (G.UnderBowl takes either)
  G.Bridge(np, yaw, ok) -> y?             a crack narrower than a hull: the mean height of good ground either side
]]
local Kit = require(script.Parent.Kit)
local ZoneMap = require(script.Parent.ZoneMap)
local Weather = require(script.Parent.Weather)
local RS = game:GetService("ReplicatedStorage")
local CS = require(RS.Squads.CraterShape)
local Cat = require(RS.Squads.TankCatalog)
local Flot = require(RS.Squads.Flotation)

local G = {}
G.ROAD_MUL = 1.25
G.SOFT = { Good = 0.85, Poor = 0.75 }
G.CRAWL = 0.4
G.CRAWL_DEPTH = 1.0
G.BOWL_COST = 4        -- path-finder cost a stud of a CraterBowl box (CraterUse): the crawl is x2.5 the time, plus the pitch
G.Stats = { Craters = 0, Casts = 0, CraterCasts = 0, CastT = 0, Probes = 0, ProbeT = 0, Muls = 0, MulT = 0 }
local TIMING = game:GetService("RunService"):IsStudio()   -- (cost counters for tests; Studio only)

-- ---------- the map's ground ----------
local GROUND
local function refreshGround() GROUND = Kit.Map("Ground") end
refreshGround()
local groundCache = setmetatable({}, { __mode = "k" })
local function isGround(inst)
	if not inst then return false end
	if inst == workspace.Terrain then return true end
	local c = groundCache[inst]
	if c == nil then c = GROUND ~= nil and inst:IsDescendantOf(GROUND); groundCache[inst] = c end
	return c
end
G.IsGround = isGround
local downRp = RaycastParams.new(); downRp.FilterType = Enum.RaycastFilterType.Include
local function refreshDown() downRp.FilterDescendantsInstances = GROUND and { workspace.Terrain, GROUND } or { workspace.Terrain } end
refreshDown()

-- ---------- the crater grid ----------
local CELL = 16
local grid = {}          -- cell key -> { rec, ... }
local active = {}        -- rec -> true
local nActive = 0
local topY = -math.huge  -- the highest lip crest of any crater (a ray above it never meets one)
local pitsL, nPits, pitTop = {}, 0, -math.huge   -- dug tank pits (below): id -> rec, how many, the highest ground
local listeners = {}
G.Version = 0
function G.OnCrater(fn) table.insert(listeners, fn) end
local function tell(rec, gone)
	G.Version += 1
	for _, fn in listeners do task.spawn(fn, rec, gone) end
end
function G.Each() return next, active end
local function key(cx, cz) return (cx + 32768) * 65536 + (cz + 32768) end
local function cellsOf(rec, fn)
	local x0, x1 = math.floor((rec.X - rec.Ext) / CELL), math.floor((rec.X + rec.Ext) / CELL)
	local z0, z1 = math.floor((rec.Z - rec.Ext) / CELL), math.floor((rec.Z + rec.Ext) / CELL)
	for cx = x0, x1 do for cz = z0, z1 do fn(key(cx, cz)) end end
end
local function removeRec(rec)
	if not active[rec] then return end
	active[rec] = nil; nActive -= 1
	cellsOf(rec, function(k)
		local l = grid[k]
		if l then
			local i = table.find(l, rec)
			if i then table.remove(l, i) end
			if #l == 0 then grid[k] = nil end
		end
	end)
	if rec.Conn then rec.Conn:Disconnect() end
	tell(rec, true)
end
function G.Clear()
	table.clear(pitsL); nPits = 0; pitTop = -math.huge
	local was = {}
	for rec in active do if rec.Conn then rec.Conn:Disconnect() end; table.insert(was, rec) end
	table.clear(grid); table.clear(active); nActive = 0; topY = -math.huge
	for _, rec in was do tell(rec, true) end
end
-- a crater record from Destruction.D.Crater (Model "Crater": pivot = the burst on the old ground, R, D)
function G.AddCrater(m)
	if not (m and m.Parent) then return end
	local R = m:GetAttribute("R")
	if not R or R < 0.3 then return end
	local D = m:GetAttribute("D") or R * 0.6
	local at = m:GetPivot().Position
	-- (the lip has died away by about 1.75 R: CraterShape.profile's rim term is under 2% of the lip there)
	local rec = { X = at.X, Y = at.Y, Z = at.Z, R = R, D = D, Lip = D * CS.LIP, Ext = R * 1.75, M = m, Kg = m:GetAttribute("Kg") }
	local down = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -5, 0), downRp)
	rec.Inst = down and down.Instance or workspace.Terrain
	rec.Mat = down and down.Material or Enum.Material.Ground
	active[rec] = true; nActive += 1
	cellsOf(rec, function(k) local l = grid[k]; if not l then l = {}; grid[k] = l end; table.insert(l, rec) end)
	topY = math.max(topY, rec.Y + rec.Lip + 0.05)
	rec.Conn = m.Destroying:Connect(function() removeRec(rec) end)
	G.Stats.Craters = nActive
	tell(rec)
	return rec
end
local function listAt(x, z) return grid[key(math.floor(x / CELL), math.floor(z / CELL))] end

-- ---------- dug tank pits ----------
local function recountPits()
	nPits, pitTop = 0, -math.huge
	for _, rec in pitsL do nPits += 1; pitTop = math.max(pitTop, rec.Y + 0.05) end
end
function G.RemovePit(id)
	if pitsL[id] then pitsL[id] = nil; recountPits(); G.Version += 1 end
end
function G.AddPit(id, cf, o)
	local rec = { Id = id, CF = cf, Y = cf.Position.Y, HX = o.HX, HW = o.HW or o.HX, ZF = o.ZF or o.Z0, Z0 = o.Z0, RZ = o.RZ, Z1 = o.Z1, D = o.D, Pit = true, Narrow = o.Narrow == true or nil }
	local c = cf * Vector3.new(0, 0, (rec.ZF + rec.Z1) / 2)
	rec.X, rec.Z = c.X, c.Z
	rec.Ext = math.sqrt(rec.HW * rec.HW + ((rec.Z1 - rec.ZF) / 2) ^ 2) + 0.5
	-- (what a ray that meets the pit's floor or walls reports it hit: the ground it was dug in, as for a crater)
	local down = workspace:Raycast(cf.Position + Vector3.new(0, 2, 0), Vector3.new(0, -5, 0), downRp)
	rec.Inst = down and down.Instance or workspace.Terrain
	rec.Mat = down and down.Material or Enum.Material.Ground
	pitsL[id] = rec
	recountPits(); G.Version += 1
	return rec
end
-- the pit's profile at (x, z): 0 outside its inside, -D on the floor, the ramp's slope between RZ and Z1
local function pitH(rec, x, z)
	local l = rec.CF:PointToObjectSpace(Vector3.new(x, rec.Y, z))
	if math.abs(l.X) >= rec.HX or l.Z <= rec.Z0 or l.Z >= rec.Z1 then return 0 end
	if l.Z <= rec.RZ then return -rec.D end
	return -rec.D * (rec.Z1 - l.Z) / (rec.Z1 - rec.RZ)
end
-- (only for ground near the pit's own level: not a bridge deck over it or a cellar under it)
local function pitDip(x, z, y)
	if nPits == 0 then return 0 end
	local lo = 0
	for _, rec in pitsL do
		local dx, dz = x - rec.X, z - rec.Z
		if not rec.Narrow and dx * dx + dz * dz < rec.Ext * rec.Ext and (not y or math.abs(y - rec.Y) < 2.5) then
			local h = pitH(rec, x, z)
			if h < lo then lo = h end
		end
	end
	return lo
end
local function pitBlur(x, z, y)
	if nPits == 0 then return 0 end
	local s = pitDip(x, z, y)
	for _, o in { { 2.2, 0 }, { -2.2, 0 }, { 0, 2.2 }, { 0, -2.2 } } do s += pitDip(x + o[1], z + o[2], y) end
	return s / 5
end
function G.InPit(x, z, grow, narrowToo)
	if nPits == 0 then return nil end
	local e = grow or 0
	for _, rec in pitsL do
		if rec.Narrow and not narrowToo then continue end
		local l = rec.CF:PointToObjectSpace(Vector3.new(x, rec.Y, z))
		if math.abs(l.X) < rec.HW + e and l.Z > rec.ZF - e and l.Z < rec.Z1 + e then return rec end
	end
	return nil
end

-- the crater profile at (x, z) for ground at height y: a bowl cuts through an older lip; lips don't add up
local function dipIn(l, x, z, y)
	local lo, hi, base = 0, 0, nil
	for _, rec in l do
		local dx, dz = x - rec.X, z - rec.Z
		local d2 = dx * dx + dz * dz
		-- (only the surface the crater was dug in: not a bridge deck above it or a cellar below)
		if d2 < rec.Ext * rec.Ext and math.abs(y - rec.Y) < 1.5 + rec.R * 0.3 then
			local h = CS.heightAt(math.sqrt(d2), rec.R, rec.D)
			if h < lo then lo = h; base = rec elseif h > hi then hi = h; base = base or rec end
		end
	end
	return (lo < 0 and lo or hi), base
end
function G.Dip(x, z, y)
	local l = listAt(x, z)
	if not l then return pitDip(x, z, y) end
	return (dipIn(l, x, z, y)) + pitDip(x, z, y)
end
local BLUR = 2.2
local function dipBlur(l, x, z, y)
	local s = dipIn(l, x, z, y)
	for _, o in { { BLUR, 0 }, { -BLUR, 0 }, { 0, BLUR }, { 0, -BLUR } } do
		local l2 = listAt(x + o[1], z + o[2])
		if l2 then s += (dipIn(l2, x + o[1], z + o[2], y)) end
	end
	return s / 5
end
function G.DipAt(x, z, y, blur)
	local pd = nPits > 0 and (blur and pitBlur(x, z, y) or pitDip(x, z, y)) or 0
	local l = listAt(x, z)
	if not l then return pd end
	return (blur and dipBlur(l, x, z, y) or (dipIn(l, x, z, y))) + pd
end
-- small craters for the ride's track jolt (owner, 12 Dec 2026: "a small nose-down tilt and bump as a track rolls
-- through a small crater"). A 75-150 mm shell hole (R 0.9-1.8) is narrower than a tank's track gauge and shorter
-- than its ground contact, so the hull's own springs bridge it and barely move (150 mm: pitch 2.5 deg at most). Only
-- craters under SMALL_R1 count, fading out from SMALL_R0: a bomb crater (R 2.8 and up) the hull really sinks into
-- keeps the plain ride. Returns the profile height (studs, - in the bowl, + on the lip) and that crater's R.
G.SMALL_R0, G.SMALL_R1 = 2.0, 2.6
function G.SmallDip(x, z, y)
	local l = listAt(x, z)
	if not l then return 0, 0 end
	local lo, hi, rlo, rhi = 0, 0, 0, 0
	for _, rec in l do
		if rec.R < G.SMALL_R1 then
			local dx, dz = x - rec.X, z - rec.Z
			local d2 = dx * dx + dz * dz
			if d2 < rec.Ext * rec.Ext and math.abs(y - rec.Y) < 1.5 + rec.R * 0.3 then
				local w = math.clamp((G.SMALL_R1 - rec.R) / (G.SMALL_R1 - G.SMALL_R0), 0, 1)
				local h = CS.heightAt(math.sqrt(d2), rec.R, rec.D) * w
				if h < lo then lo, rlo = h, rec.R elseif h > hi then hi, rhi = h, rec.R end
			end
		end
	end
	if lo < 0 then return lo, rlo end
	return hi, rhi
end
-- inside a crater's bowl (its old ground cut away): the rec, else nil
function G.InCrater(x, z, minD)
	local l = listAt(x, z)
	if not l then return nil end
	for _, rec in l do
		local dx, dz = x - rec.X, z - rec.Z
		if rec.D >= (minD or 0) and dx * dx + dz * dz < (rec.R * CS.BOWL_EDGE) ^ 2 then return rec end
	end
	return nil
end

-- a hull-sized box down in a bowl (rec = G.InCrater) meets part q: is q only the old ground the crater was dug
-- out of (its top no higher than the old ground)? Then it isn't in the way (SquadServer.isOpen, EnemyArmor.open, G3)
function G.InHollow(x, z)
	return G.InCrater(x, z) or G.InPit(x, z)
end
function G.UnderBowl(q, rec)
	if not rec then return false end
	if q == workspace.Terrain then return true end
	local cf, s = q.CFrame, q.Size
	local top = cf.Position.Y + (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
	return top <= rec.Y + 0.35
end

-- a box sweep met the uncut old ground at the face of a crater (a hull down in the bowl, sweeping into the slab
-- or the terrain that is dug away on every client): not a wall (WallCheck)
function G.CraterGroundHit(r)
	if (nActive == 0 and nPits == 0) or not r or not isGround(r.Instance) then return false end
	local p = r.Position
	-- (and at a dug pit's walls and ramp: the old ground there is cut away on every client)
	local pk = nPits > 0 and G.InPit(p.X, p.Z, 1)
	if pk and p.Y < pk.Y + 0.3 and p.Y > pk.Y - pk.D - 2 then return true end
	if nActive == 0 then return false end
	local l = listAt(p.X, p.Z)
	if not l then return false end
	for _, rec in l do
		local dx, dz = p.X - rec.X, p.Z - rec.Z
		if dx * dx + dz * dz < (rec.R * 1.1) ^ 2 and p.Y < rec.Y + 0.3 and p.Y > rec.Y - rec.D - 2 then return true end
	end
	return false
end

-- a downward ground probe with the craters in it. When the hull is down in a bowl the probe would start inside
-- the uncut ground slab (and a ray never hits a part it starts in), so it starts just above the old ground.
local probe
function G.Probe(x, z, top, len, params, blur)
	if not TIMING then return probe(x, z, top, len, params, blur) end
	local t0 = os.clock()
	local p, h = probe(x, z, top, len, params, blur)
	G.Stats.Probes += 1; G.Stats.ProbeT += os.clock() - t0
	return p, h
end
function probe(x, z, top, len, params, blur)
	if nActive == 0 and nPits == 0 then
		local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -len, 0), params)
		return hit and hit.Position, hit
	end
	local l = nActive > 0 and listAt(x, z) or nil
	local start = top
	if l then
		for _, rec in l do
			local dx, dz = x - rec.X, z - rec.Z
			if dx * dx + dz * dz < rec.Ext * rec.Ext and rec.Y + 1.2 > start and rec.Y - rec.D - 1.5 < top then start = rec.Y + 1.2 end
		end
	end
	-- (a hull down in a dug pit: the same, the probe starts above the old ground it was cut from)
	local pk = nPits > 0 and G.InPit(x, z, 0.5)
	if pk and pk.Y + 1.2 > start and pk.Y - pk.D - 1.5 < top then start = pk.Y + 1.2 end
	if not pk and nPits > 0 then
		local pc = G.InPit(x, z, 3)
		if pc and pc.Y + 1.2 > start and pc.Y - 6 < top then start = pc.Y + 1.2 end
	end
	local hit = workspace:Raycast(Vector3.new(x, start, z), Vector3.new(0, -(len + start - top), 0), params)
	if not hit then return nil, nil end
	local p = hit.Position
	if (l or nPits > 0) and isGround(hit.Instance) then
		local dh = 0
		-- (Slice 2b, 14 Dec 2026: the server now really cuts a dug pit's terrain - TerrainCarve - and 4-stud voxels
		--  go deeper than the pit's floor and up to 2.4 past its walls, under the banks. Ground that is lower than
		--  the field in and round a pit counts as the field, and the pit's own profile is added to it as on a slab:
		--  a tank in a pit on Tunisia's sand sat 3.5 down, the carved floor plus the profile, Play 14 Dec)
		if pk and p.Y < pk.Y - 0.3 then p = Vector3.new(p.X, pk.Y, p.Z) end
		if not pk and nPits > 0 then
			local pc = G.InPit(x, z, 3)
			if pc and p.Y < pc.Y - 0.3 and p.Y > pc.Y - 6 then p = Vector3.new(p.X, pc.Y, p.Z) end
		end
		if l then dh = blur and dipBlur(l, x, z, p.Y) or (dipIn(l, x, z, p.Y)) end
		if pk then dh += blur and pitBlur(x, z, p.Y) or pitDip(x, z, p.Y) end
		if dh ~= 0 then p = Vector3.new(p.X, p.Y + dh, p.Z) end
	end
	return p, hit
end

-- ---------- surface: road, soft, firm ----------
local ROAD = { Road = true, RoadLink = true, CampRoad = true, CrossStreet = true, Avenue = true, Embankment_Road = true,
	Runway = true, RunwayCap = true, BridgeDeck = true, Lane = true, SunkenLane = true, LaneFloor = true,
	-- (Fix15, 15 Dec 2026: the road pieces some maps name differently)
	DirtRoad = true, NorthBank_Road = true, RoadGround = true }
G.ROAD_NAMES = ROAD
local M = Enum.Material
local PAVED = { [M.Asphalt] = true, [M.Concrete] = true, [M.Pavement] = true, [M.Cobblestone] = true, [M.Brick] = true,
	[M.Slate] = true, [M.Granite] = true, [M.Rock] = true, [M.Basalt] = true, [M.Limestone] = true, [M.WoodPlanks] = true,
	[M.Wood] = true, [M.Metal] = true, [M.DiamondPlate] = true, [M.CorrodedMetal] = true, [M.Ice] = true, [M.Glacier] = true,
	[M.SmoothPlastic] = true, [M.Plastic] = true, [M.Marble] = true, [M.Sandstone] = true, [M.CrackedLava] = true }
local SOFT_MAT = { [M.Mud] = true, [M.Snow] = true, [M.Sand] = true, [M.Salt] = true }
-- fronts whose open ground is soft all battle (Historian H1/H3): the thaw at Lake Velence ("sank up to their
-- turrets in the mud", R8), Buna's swamp tracks (R15), Iwo Jima's ash (R22), deep snow off the roads at Moscow,
-- Bastogne and the Bulge (plan 2d table), the Reichswald's February thaw, and Tunisia in February 1943 (Kasserine:
-- "fog, rain and mud", "a churned-up dirt road", Historian H1/H3 [R7]; the UK El Alamein front on the same map,
-- October 1942, stays firm desert - it has its own front id, UKAlamein)
G.SOFT_FRONT = { Vienna = true, NewGuinea = true, JBuna = true, JIwoJima = true, Moscow = true, Bastogne = true, Bulge = true,
	UKReichswald = true, Tunisia = true }
local WET = { RAIN = true, STORM = true, SNOWSTORM = true }
local function softFront()
	local ok, id = pcall(Weather.Front)
	-- (the front's own id decides: UKAlamein is fought on the Tunisia map and must not fall back to the map's name)
	if ok and id then return G.SOFT_FRONT[id] or false end
	return G.SOFT_FRONT[ZoneMap.Campaign or ZoneMap.Area or Kit.Area or ""] or false
end
function G.FlotationOf(u)
	local f = u.Flot
	if f then return f end
	local id = u.TankId or (u.Model and u.Model:GetAttribute("TankId"))
	local t = (u.Spec and u.Spec.Flotation) or (id and Cat.Tanks[id] and Cat.Tanks[id].Flotation)
	f = t or Flot.Of(id)
	u.Flot = f
	return f
end
function G.SurfaceMul(u, hit)
	if not hit then return 1, "none" end
	local inst = hit.Instance
	if inst and inst ~= workspace.Terrain and (ROAD[inst.Name] or inst:GetAttribute("Road")) then return G.ROAD_MUL, "road" end
	local mat = hit.Material
	if PAVED[mat] then return 1, "firm" end
	local soft = SOFT_MAT[mat]
	if not soft then
		local w = Weather.Now()
		soft = (w and WET[w.Class]) or softFront()
	end
	if soft then return G.SOFT[G.FlotationOf(u)] or G.SOFT.Poor, "soft" end
	return 1, "firm"
end
-- a crack narrower than a hull is no ledge (v2520 batch): where a slab's edge meets terrain that dips under it there
-- can be a seam a fraction of a stud wide and studs deep (Tunisia's camp edge, Kursk's camp, the far edge of the
-- Expansion2 slabs), and a driver's one probe under the hull's middle fell into it. When that probe refuses a move,
-- the driver asks here: ok(p) -> good ground at p (its own step, drop and no-go rules) or nil. If there is good ground
-- 0.8-1.6 studs on both sides of np, along the hull (yaw) or across it, the hull spans the crack: returns the mean
-- height of the two. A real ledge, bank or hole has no good ground beyond it: nil. (SquadServer and EnemyArmor)
-- (Studio A/B: workspace attribute BridgeOff = true turns it off)
function G.Bridge(np, yaw, ok)
	if workspace:GetAttribute("BridgeOff") then return nil end
	local look = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
	for _, ax in { look, look:Cross(Vector3.yAxis) } do
		local a, b
		for _, k in { 0.8, 1.6 } do a = a or ok(np + ax * k); b = b or ok(np - ax * k) end
		if a and b then return (a.Y + b.Y) / 2 end
	end
	return nil
end

-- the top-speed multiplier for a unit where it is now (both sides; cached a quarter second)
local mul
function G.Mul(u)
	if not TIMING then return mul(u) end
	local t0 = os.clock()
	local m = mul(u)
	G.Stats.Muls += 1; G.Stats.MulT += os.clock() - t0
	return m
end
function mul(u)
	-- (the ride's small-crater jolt reads this session's grid through the unit: HullRide is shared by every session)
	if u.RideDip ~= G.SmallDip then u.RideDip = G.SmallDip end
	local now = os.clock()
	if u.GMulT and now < u.GMulT then return u.GMul end
	u.GMulT = now + 0.25
	local p = u.Pos
	local m, kind = 1, "none"
	u.GMat = nil
	if p then
		local rec = G.InCrater(p.X, p.Z, G.CRAWL_DEPTH)
		if rec and math.abs(p.Y - rec.Y) < rec.D + 2 then
			m, kind = G.CRAWL, "crater"
		else
			local hit = workspace:Raycast(Vector3.new(p.X, p.Y + 2.5, p.Z), Vector3.new(0, -6, 0), downRp)
			m, kind = G.SurfaceMul(u, hit)
			u.GMat = hit and hit.Material   -- (the turn on the spot tells sand from mud: G.SteerGround)
		end
	end
	u.GMul, u.GKind = m, kind
	if u.Model and u.Model:GetAttribute("Ground") ~= kind then u.Model:SetAttribute("Ground", kind) end
	return m
end
-- the ground for a turn on the spot (SteerKinds): "firm" (road, hard, dry field), "sand" or "mud" (mud, snow, a
-- wet or soft front) - from the same quarter-second sample as G.Mul
function G.SteerGround(u)
	G.Mul(u)
	if u.GKind ~= "soft" then return "firm" end
	return (u.GMat == M.Sand or u.GMat == M.Salt) and "sand" or "mud"
end
-- the mean multiplier along a route's sample points (AutoRoute's timings): road, soft and crater cells as driven.
-- (time-weighted: the mean of 1/mul, so a crawl through a crater costs what it really costs)
function G.RouteMul(u, pts)
	if not pts or #pts == 0 then return 1 end
	local inv = 0
	for _, p in pts do
		local m
		local rec = G.InCrater(p.X, p.Z, G.CRAWL_DEPTH)
		if rec and math.abs(p.Y - rec.Y) < rec.D + 2 then m = G.CRAWL
		else m = G.SurfaceMul(u, workspace:Raycast(p + Vector3.new(0, 2.5, 0), Vector3.new(0, -6, 0), downRp)) end
		inv += 1 / m
	end
	return #pts / inv
end
-- path-finder costs: open unpaved ground costs ROAD_MUL a stud against 1 for the rest, so a route along a road
-- is preferred by the same factor the road is faster (materials of parts and terrain alike)
local FIELD_MATS = { "Grass", "LeafyGrass", "Snow", "Sand", "Salt" }
function G.RouteCosts(costs)
	for _, n in FIELD_MATS do if costs[n] == nil then costs[n] = G.ROAD_MUL end end
	if costs.CraterBowl == nil then costs.CraterBowl = G.BOWL_COST end
	return costs
end

-- ---------- rays through craters ----------
local function noGroundParams(params)
	local p = RaycastParams.new()
	p.CollisionGroup = params.CollisionGroup
	p.RespectCanCollide = params.RespectCanCollide
	p.IgnoreWater = params.IgnoreWater
	p.FilterType = params.FilterType
	local list = params.FilterDescendantsInstances
	if params.FilterType == Enum.RaycastFilterType.Exclude then
		list = table.clone(list)
		table.insert(list, workspace.Terrain)
		if GROUND then table.insert(list, GROUND) end
	else
		local keep = {}
		for _, i in list do if i ~= workspace.Terrain and i ~= GROUND then table.insert(keep, i) end end
		list = keep
	end
	p.FilterDescendantsInstances = list
	return p
end
-- the true ground height at (x, z) inside crater spans: old ground + the profile of the craters there
local function surfAt(x, z, rec0)
	if rec0.Pit then return rec0.Y + pitH(rec0, x, z) end
	local l = listAt(x, z)
	if not l then return rec0.Y end
	local dh, base = dipIn(l, x, z, rec0.Y)
	return (base and base.Y or rec0.Y) + dh
end
local function result(pos, normal, inst, mat, dist)
	return { Position = pos, Normal = normal, Instance = inst, Material = mat, Distance = dist, Crater = true }
end
local function offset(h, t)
	if t <= 0 then return h end
	return { Position = h.Position, Normal = h.Normal, Instance = h.Instance, Material = h.Material, Distance = h.Distance + t }
end
local cast
function G.Cast(o, d, params)
	if not TIMING then return cast(o, d, params) end
	local t0 = os.clock()
	local h = cast(o, d, params)
	G.Stats.Casts += 1; G.Stats.CastT += os.clock() - t0
	return h
end
function cast(o, d, params)
	if nActive == 0 and nPits == 0 then return workspace:Raycast(o, d, params) end
	local len = d.Magnitude
	if len < 1e-4 then return workspace:Raycast(o, d, params) end
	-- (a ray that stays above every crater's lip crest and every pit's ground never meets one)
	local top = math.max(topY, pitTop)
	if o.Y > top and o.Y + d.Y > top then return workspace:Raycast(o, d, params) end
	local u = d / len
	local fl = math.sqrt(u.X * u.X + u.Z * u.Z)
	local spans = {}
	-- dug pits: where the ray's track crosses the inside of the box (slab method in the pit's frame)
	for _, rec in pitsL do
		if math.min(o.Y, o.Y + d.Y) < rec.Y + 0.05 then
			local lo = rec.CF:PointToObjectSpace(o)
			local ld = rec.CF:VectorToObjectSpace(u)
			local t0, t1 = 0, len
			for _, ax in { { lo.X, ld.X, -rec.HX, rec.HX }, { lo.Z, ld.Z, rec.Z0, rec.Z1 } } do
				local p0, dv, a, b = ax[1], ax[2], ax[3], ax[4]
				if math.abs(dv) < 1e-6 then
					if p0 <= a or p0 >= b then t0 = len + 1 end
				else
					local ta, tb = (a - p0) / dv, (b - p0) / dv
					if ta > tb then ta, tb = tb, ta end
					t0, t1 = math.max(t0, ta), math.min(t1, tb)
				end
			end
			if t0 < t1 then table.insert(spans, { t0, t1, rec }) end
		end
	end
	for rec in active do
		-- (height: the part of the ray inside the crater's circle can only go below its lip if one end is)
		if math.min(o.Y, o.Y + d.Y) < rec.Y + rec.Lip + 0.05 then
			local ox, oz = o.X - rec.X, o.Z - rec.Z
			local t0, t1
			if fl < 1e-4 then
				if ox * ox + oz * oz < rec.Ext * rec.Ext then t0, t1 = 0, len end
			else
				-- |o + u t|^2 = Ext^2 in the flat plane (t along the 3D ray)
				local a = fl * fl
				local b = 2 * (ox * u.X + oz * u.Z)
				local c = ox * ox + oz * oz - rec.Ext * rec.Ext
				local disc = b * b - 4 * a * c
				if disc > 0 then
					local s = math.sqrt(disc)
					t0, t1 = (-b - s) / (2 * a), (-b + s) / (2 * a)
				end
			end
			if t0 and t1 > 0 and t0 < len then table.insert(spans, { math.max(t0, 0), math.min(t1, len), rec }) end
		end
	end
	if #spans == 0 then return workspace:Raycast(o, d, params) end
	G.Stats.CraterCasts += 1
	table.sort(spans, function(p, q) return p[1] < q[1] end)
	-- merge overlapping spans (of the same kind: a pit's span keeps its own profile)
	local merged = { spans[1] }
	for i = 2, #spans do
		local last = merged[#merged]
		if spans[i][1] <= last[2] and (spans[i][3].Pit == true) == (last[3].Pit == true) and not spans[i][3].Pit then last[2] = math.max(last[2], spans[i][2]) else table.insert(merged, spans[i]) end
	end
	local ng
	local t = 0
	for _, sp in merged do
		local a, b, rec = sp[1], sp[2], sp[3]
		-- the open stretch before the crater: an ordinary ray
		if a > t + 1e-3 then
			local h = workspace:Raycast(o + u * t, u * (a - t), params)
			if h then return offset(h, t) end
		end
		-- over the crater: things (tanks, soldiers, props) by a ray that ignores the uncut ground, and the ground
		-- itself as the bowl and lip profile, marched
		ng = ng or noGroundParams(params)
		local hObj = workspace:Raycast(o + u * a, u * (b - a), ng)
		local tEnd = hObj and (a + hObj.Distance) or b
		local step = rec.Pit and 0.25 or math.clamp(rec.R / 10, 0.12, 0.4)
		local prev = a
		local tt = a
		local tHit
		while tt <= tEnd do
			local p = o + u * tt
			if p.Y < surfAt(p.X, p.Z, rec) then
				-- (refine between the last point above and this one)
				local lo, hi = prev, tt
				if tt > a then
					for _ = 1, 5 do
						local mid = (lo + hi) / 2
						local q = o + u * mid
						if q.Y < surfAt(q.X, q.Z, rec) then hi = mid else lo = mid end
					end
				end
				tHit = hi
				break
			end
			prev = tt
			if tt >= tEnd then break end
			tt = math.min(tt + step, tEnd)
		end
		if tHit then
			local p = o + u * tHit
			-- the surface normal from the profile's slope
			local e = 0.15
			local hx = surfAt(p.X + e, p.Z, rec) - surfAt(p.X - e, p.Z, rec)
			local hz = surfAt(p.X, p.Z + e, rec) - surfAt(p.X, p.Z - e, rec)
			local n = Vector3.new(-hx / (2 * e), 1, -hz / (2 * e)).Unit
			return result(Vector3.new(p.X, surfAt(p.X, p.Z, rec), p.Z), n, rec.Inst, rec.Mat, tHit)
		end
		if hObj then return offset(hObj, a) end
		t = b
	end
	if t >= len - 1e-3 then return nil end
	local h = workspace:Raycast(o + u * t, u * (len - t), params)
	return h and offset(h, t) or nil
end

Kit.Bind(ZoneMap.Changed, function() G.Clear(); refreshGround(); refreshDown(); table.clear(groundCache) end)

-- Studio testing only: ServerStorage.Sessions.S_<id>.GroundTest:Invoke(action, ...)
--   ("Units")                    every vehicle: side, position, speed, ground kind and multiplier, flotation, ride
--   ("Crater", x, z, round)      a crater at the ground under (x, z); round = mm calibre or "250kg" style string
--   ("Place", name, x, z, yaw)   put a vehicle there, stopped (yaw in degrees)
--   ("Drive", name, secs, thr)   drive one of our tanks straight ahead at throttle thr for secs (blocking);
--                                returns the speed, ground and height samples
--   ("Goto", name, x, z)         send an enemy vehicle (EnemyArmor) straight to (x, z)
--   ("Cast", ox, oy, oz, tx, ty, tz)  G.Cast with shot params: what a shell from o towards t hits
--   ("God", on)                  our side can't be damaged while testing (the admin Kit.GodMode); ("God", false) ends it.
--                                Studio only, this session only (13 Dec 2026: ride tests were cut short by enemy fire)
if game:GetService("RunService"):IsStudio() then
	local bf = Instance.new("BindableFunction"); bf.Name = "GroundTest"; bf.Parent = Kit.Folder
	local function unitNamed(Battle, name)
		for u in Battle.Tanks do if u.Model and u.Model.Name == name and not u.Destroyed then return u end end
	end
	bf.OnInvoke = function(action, a, b, c, d, e, f)
		local Battle = require(script.Parent.Battle)
		if action == "God" then
			Kit.GodMode = (a ~= false) or nil
			return "god mode " .. tostring(Kit.GodMode == true)
		end
		if action == "Units" then
			local out = { string.format("craters %d casts %d craterCasts %d", nActive, G.Stats.Casts, G.Stats.CraterCasts) }
			for u in Battle.Tanks do
				if u.Model and u.Pos and not u.Destroyed then
					G.Mul(u)
					table.insert(out, string.format("%s %s pos(%.1f,%.2f,%.1f) spd %.2f %s x%.2f %s pitch %.1f lift %.2f", u.Model.Name, tostring(u.Side),
						u.Pos.X, u.Pos.Y, u.Pos.Z, u.Speed or 0, tostring(u.GKind), u.GMul or 1, G.FlotationOf(u), math.deg(u.Pitch or 0), u.Ride and u.Ride.Y or 0))
				end
			end
			return table.concat(out, "\n")
		elseif action == "Crater" then
			local D = require(script.Parent.Destruction)
			local h = workspace:Raycast(Vector3.new(a, 200, b), Vector3.new(0, -400, 0), downRp)
			if not h then return "no ground" end
			local round = type(c) == "string" and { Kg = tonumber(c:match("%d+")) } or { Cal = c or 150 }
			D.CraterAt(h.Position, Vector3.yAxis, 3, h.Instance, round, Vector3.new(1, -1, 0).Unit)
			local l = listAt(a, b)
			local best
			for _, rec in l or {} do if not best or (Vector3.new(rec.X, 0, rec.Z) - Vector3.new(a, 0, b)).Magnitude < (Vector3.new(best.X, 0, best.Z) - Vector3.new(a, 0, b)).Magnitude then best = rec end end
			return best and string.format("crater at (%.1f,%.2f,%.1f) R %.2f D %.2f on %s", best.X, best.Y, best.Z, best.R, best.D, best.Inst and best.Inst.Name or "?") or "no crater"
		elseif action == "Place" then
			local u = unitNamed(Battle, a)
			if not u then return "no unit " .. tostring(a) end
			local h = workspace:Raycast(Vector3.new(b, u.Pos.Y + 30, c), Vector3.new(0, -60, 0), downRp)
			u.Pos = Vector3.new(b, h and h.Position.Y or u.Pos.Y, c)
			u.Yaw = math.rad(d or 0); u.Speed = 0; u.Ride = nil; u.Path = nil; u.Arrived = true; u.Final = nil
			if u.Model then u.Model:PivotTo(CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw, 0)) end
			return string.format("%s at (%.1f,%.2f,%.1f)", a, u.Pos.X, u.Pos.Y, u.Pos.Z)
		elseif action == "Drive" then
			local u = unitNamed(Battle, a)
			if not u then return "no unit " .. tostring(a) end
			local secs, thr = b or 4, c or 1
			local out = {}
			local t0 = os.clock()
			u.Possessed = true
			local nextS = 0
			while os.clock() - t0 < secs do
				u.PThrottle = thr; u.PSteer = 0; u.PInputT = os.clock()
				if os.clock() - t0 >= nextS then
					nextS += 0.25
					table.insert(out, string.format("t%.2f (%.1f,%.2f,%.1f) v%.2f %s x%.2f p%.1f l%.2f", os.clock() - t0, u.Pos.X, u.Pos.Y, u.Pos.Z, u.Speed or 0, tostring(u.GKind), u.GMul or 1, math.deg(u.Pitch or 0), u.Ride and u.Ride.Y or 0))
				end
				task.wait()
			end
			u.PThrottle = 0; u.Possessed = nil
			return table.concat(out, "\n")
		elseif action == "Goto" then
			local u = unitNamed(Battle, a)
			if not u then return "no unit " .. tostring(a) end
			local p = Vector3.new(b, u.Pos.Y, c)
			u.Path = { p }; u.Goal = p; u.Arrived = false
			return "going"
		elseif action == "Cast" then
			local o, t = Vector3.new(a, b, c), Vector3.new(d, e, f)
			local h = G.Cast(o, t - o, Battle.ShotParams({}))
			if not h then return "nil" end
			local un = Battle.UnitFromPart(h.Instance)
			return string.format("hit %s (%s) at (%.2f,%.2f,%.2f) crater %s", h.Instance and h.Instance:GetFullName() or "?", un and un.Model and un.Model.Name or "-", h.Position.X, h.Position.Y, h.Position.Z, tostring(type(h) == "table" and h.Crater == true))
		elseif action == "Bench" then
			-- the probe against a plain ray, with the session's own driving params, n times over the map
			local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { workspace:FindFirstChild("Squads") or workspace.Terrain }
			local n, cx, cz = a or 20000, b or 0, c or 0
			local t0 = os.clock()
			for i = 1, n do workspace:Raycast(Vector3.new(cx + i % 200, 6.3, cz + i % 150), Vector3.new(0, -8, 0), rp) end
			local t1 = os.clock()
			for i = 1, n do probe(cx + i % 200, cz + i % 150, 6.3, 8, rp, true) end
			local t2 = os.clock()
			return string.format("plain %.2f us, probe %.2f us (craters %d)", (t1 - t0) / n * 1e6, (t2 - t1) / n * 1e6, nActive)
		elseif action == "Stats" then
			local s = G.Stats
			local r = string.format("craters %d casts %d craterCasts %d castMs %.2f probes %d probeMs %.2f muls %d mulMs %.2f", nActive, s.Casts, s.CraterCasts, s.CastT * 1000, s.Probes, s.ProbeT * 1000, s.Muls, s.MulT * 1000)
			if a == "reset" then s.Casts, s.CraterCasts, s.CastT, s.Probes, s.ProbeT, s.Muls, s.MulT = 0, 0, 0, 0, 0, 0, 0 end
			return r
		end
		return "Units | Crater x z round | Place name x z yaw | Drive name secs thr | Goto name x z | Cast ox oy oz tx ty tz"
	end
end
return G
