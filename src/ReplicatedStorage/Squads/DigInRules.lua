--[[
	DigInRules - where a dig-in may go (Dig-in Defences slice 1, Coder 14 Dec 2026; the Dig-in Defences note).
	Shared by the placing client (SupportClient.DigInPlace: the ghost's green / red and the reason) and the session
	server (SessionKit.DigIn, which decides). The server adds what only it knows: counts, sapper teams, cooldown,
	Manpower and shell holes.
	  R.Types / R.ById             the kinds (Support.DigInTypes)
	  R.Template(t) -> Model?      the look-alike to measure (server: DigInTemplates; client: Squads.DigInModels)
	  R.Check(t, p, hit, yaw, o) -> ok, why
	      p, hit    the ground spot and the ray hit on it;  yaw  the facing (front = the template's -Z)
	      o.ZoneMap the ZoneMap to ask;  o.Ray RaycastParams for the ground;  o.Overlap OverlapParams for the room
	      check;  o.Area the area folder (TankNoGo / RouteCost volumes);  o.Sites { {Pos, R, Pit, Done, Dug, Yaw} } already
      out;  o.Over the finished pit a net is put over (R.Snap);  o.Craters { {X, Z, R} } shell holes near (a pit
      may not touch one: its bowl and apron cut into the banks and the hole - Play 14 Dec)
  R.Snap(t, p, yaw, sites) -> p, yaw, over   a net put on a finished pit goes over it, on its centre and facing
                               (NET_SNAP studs); a dug pit faces along its ground's square (see R.SnapYaw)
  R.NeedsHole(t)               the dug pit: cut into the ground (DugPit_Soviet NeedsHole)
  R.Hole(t) -> centre, size    the hole's box in the site's frame (its top face at ground level)
  R.SnapYaw(t, hit, yaw)       a dug pit's facing, turned to the nearest quarter of the ground slab's own square (world
                               axes on terrain): each client cuts its hole as three squares (Squads.GroundCut), and
                               they are square to the slab
  R.Diggable(inst, yaw)        can that ground be cut for a pit facing yaw: terrain, or a flat block slab square to it
  R.Holes(t) -> { {C, HX, HZ} } the small holes of a work with a HoleCuts folder (the foxholes, Slice 2): each hole's
                               centre at ground level and half sizes along the site's X and Z. Foxholes on a slab
                               face along its square (R.SnapYaw), on terrain any way
  R.Season(area, mat) / R.Skin(model, season)   Squads.DigInSkins by area (one table, DigInSkins.ByArea): Desert
                               turns DesertRock on rock ground; Summer is the templates' own look (nothing done)
  Slice 2 (14 Dec 2026): Foxholes - every hole's ground must be diggable and level, and no shell hole under the arc;
  Wall - a tank's width (LANE_END) clear of anything solid and of no-go volumes past both ends, so it never closes a
  gap a tank could use (the owner's rule: a wall never blocks a lane; tanks crush it besides).
  Slice 2b (14 Dec 2026): foxholes with a hole on bare terrain also need the ground R.APRON past the holes to be no
  lower than R.APRON_DROP under the site (the server's skin lies flat there); Limestone counts as rock (ROCK).
	Rules (owner-approved note, section 2.6): in ground you hold, never the base camp; flat enough (pit Normal.Y >= 0.94,
	net 0.8) and level across the footprint; not on a road or bridge; not inside a TankNoGo / RouteCost / KeepOut /
	NoBuild volume; 12 studs or more from a flag; room for it (and, for a pit, a clear way in from behind); not on
	top of another dig-in.
]]
local CS = game:GetService("CollectionService")
local S = require(script.Parent:WaitForChild("Support"))
local Skins = require(script.Parent:WaitForChild("DigInSkins"))
local R = {}
-- (foxholes on bare terrain: how far past the holes the server's skin can reach - a 2-stud pad, up to a 4-stud
--  voxel, then SessionKit.DigIn's SKIN_MARGIN 4.5 - and how far the ground there may fall below the site)
R.APRON, R.APRON_DROP = 8.5, 0.35
R.Types = S.DigInTypes
R.ById = {}
for _, t in R.Types do R.ById[t.Id] = t end
R.FLAG_CLEAR = 12
R.PIT_RAMP = 13.5          -- (SquadServer pits(): the ramp head, where a tank lines up to drive in)
local ROAD = { Road = true, RoadLink = true, CampRoad = true, CrossStreet = true, Avenue = true, Embankment_Road = true,
	Runway = true, RunwayCap = true, BridgeDeck = true, Lane = true, SunkenLane = true, LaneFloor = true }
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

function R.Template(t)
	local src = game:GetService("RunService"):IsServer() and game:GetService("ServerStorage"):FindFirstChild("DigInTemplates")
		or script.Parent:FindFirstChild("DigInModels")
	return src and src:FindFirstChild(t.Template)
end
-- footprint box (local centre, size) and the disc it takes on the ground (for spacing): half its length plus
-- LANE, so two works side by side always leave a hull's way between their banks (at 0.42 of the length two
-- pits 18 studs apart shut the gap and a T-34 wedged on the banks between them, Play 14 Dec)
R.LANE = 3.5
R.LANE_END = 7.5          -- (a wall: clear ground past each end, a T-34's width and a bit)
function R.Footprint(t)
	local m = R.Template(t)
	local fp = m and m:GetAttribute("Footprint") or Vector3.new(16, 0, 18)
	local fc = m and m:GetAttribute("FootprintCentre") or Vector3.zero
	return fc, fp, math.max(fp.X, fp.Z) * 0.5 + R.LANE
end
-- the map's own ground: Terrain, or a part in an area's Ground folder (fields, Battlefield cuts, camp pockets).
-- Roofs, bunkers, rocks, earthworks, sandbags and wrecks are not ground: a dig-in on a big flat roof or rock passed
-- every other check (v2339 review, 14 Dec)
function R.IsGround(inst)
	if not inst then return false end
	if inst == workspace.Terrain then return true end
	if inst:GetAttribute("Ground") or inst:HasTag("Ground") then return true end
	local f = inst.Parent
	while f and f ~= workspace do
		if f.Name == "Ground" or f.Name == "GroundCut" then return true end
		f = f.Parent
	end
	return false
end
-- ---------- the dug pit ----------
R.NET_SNAP = 4
function R.NeedsHole(t)
	local m = t and R.Template(t)
	return m ~= nil and m:GetAttribute("NeedsHole") == true
end
function R.Hole(t)
	local m = R.Template(t)
	local c = m and m:GetAttribute("HoleOffset") or Vector3.new(0, -1.25, 2.65)
	local s = m and m:GetAttribute("HoleSize") or Vector3.new(7.2, 2.5, 16.9)
	return c, s
end
local QUARTER = math.pi / 2
local function yawOfPart(q) local v = q.CFrame.LookVector; return math.atan2(-v.X, -v.Z) end
local function square(yaw, ref)
	return ref + math.floor((yaw - ref) / QUARTER + 0.5) * QUARTER
end
-- ---------- small holes (the foxholes: a HoleCuts folder) ----------
local holeCache = setmetatable({}, { __mode = "k" })
function R.Holes(t)
	local m = t and R.Template(t)
	if not m then return {} end
	if holeCache[m] then return holeCache[m] end
	local out = {}
	local f = m:FindFirstChild("HoleCuts")
	local piv = m:GetPivot()
	if f then
		local list = f:GetChildren()
		table.sort(list, function(a, b) return a.Name < b.Name end)
		for _, p in list do
			if p:IsA("BasePart") then
				local cf = piv:ToObjectSpace(p.CFrame)
				local s = p.Size / 2
				local function ext(ax) return math.abs(cf.RightVector:Dot(ax)) * s.X + math.abs(cf.UpVector:Dot(ax)) * s.Y + math.abs(cf.LookVector:Dot(ax)) * s.Z end
				table.insert(out, { C = Vector3.new(cf.X, 0, cf.Z), HX = ext(Vector3.xAxis), HZ = ext(Vector3.zAxis), Name = p.Name })
			end
		end
	end
	holeCache[m] = out
	return out
end
function R.SnapYaw(t, hit, yaw)
	-- (foxholes: square to a slab only - each client cuts the slab in squares along its own axes; terrain any way)
	if not R.NeedsHole(t) then
		if #R.Holes(t) == 0 then return yaw end
		local inst = hit and hit.Instance
		if not (inst and inst ~= workspace.Terrain and inst:IsA("BasePart")) then return yaw end
	end
	local inst = hit and hit.Instance
	local ref = (inst and inst ~= workspace.Terrain and inst:IsA("BasePart")) and yawOfPart(inst) or 0
	return square(yaw, ref)
end
function R.Diggable(inst, yaw)
	if inst == workspace.Terrain then return true end
	if not (inst and inst:IsA("Part") and inst.Shape == Enum.PartType.Block) then return false end
	if math.abs(inst.CFrame.UpVector.Y) < 0.999 or inst.Size.Y > 16 or inst.Size.X < 6 or inst.Size.Z < 6 then return false end
	local d = yaw - yawOfPart(inst)
	return math.abs(d - math.floor(d / QUARTER + 0.5) * QUARTER) < math.rad(0.6)
end
function R.Snap(t, p, yaw, sites)
	if t.Kind == "Net" then
		local best, bd
		for _, s in sites or {} do
			if s.Pit and s.Done then
				local d = Vector3.new(s.Pos.X - p.X, 0, s.Pos.Z - p.Z).Magnitude
				if d < R.NET_SNAP and (not bd or d < bd) then best, bd = s, d end
			end
		end
		if best then return best.Pos, best.Yaw, best end
	end
	return p, yaw, nil
end

function R.IsRoad(inst)
	if not inst or inst == workspace.Terrain then return false end
	local n = inst.Name
	return ROAD[n] == true or inst:GetAttribute("Road") ~= nil or n:find("Bridge") ~= nil
end

-- the no-build volumes of the area (cached a few seconds: they don't move)
local volCache, volArea, volT = {}, nil, 0
local function volumes(area)
	if area == volArea and os.clock() - volT < 5 then return volCache end
	volArea, volT, volCache = area, os.clock(), {}
	local function add(p) if p:IsA("BasePart") then table.insert(volCache, p) end end
	if area then
		local ng = area:FindFirstChild("TankNoGo")
		if ng then for _, p in ng:GetDescendants() do add(p) end end
		local rc = area:FindFirstChild("RouteCost")
		if rc then
			for _, p in rc:GetDescendants() do
				-- (open ground the route only pays to cross is fine to dig in: "Exposed" is exactly where cover is wanted)
				local pm = p:IsA("BasePart") and p:FindFirstChildOfClass("PathfindingModifier")
				if p:IsA("BasePart") and not (pm and pm.Label == "Exposed") then add(p) end
			end
		end
	end
	for _, f in workspace:GetChildren() do
		if f.Name:sub(1, 8) == "KeepOut_" then for _, p in f:GetChildren() do add(p) end end
	end
	for _, p in CS:GetTagged("NoBuild") do add(p) end
	return volCache
end
local function inVolume(list, q)
	for _, v in list do
		if v.Parent then
			local l = v.CFrame:PointToObjectSpace(q)
			local s = v.Size / 2
			if v:IsA("Part") and v.Shape == Enum.PartType.Cylinder then
				-- (KeepOut discs: a cylinder lying on its side, axis = X)
				if Vector2.new(l.Y, l.Z).Magnitude <= s.Y and math.abs(l.X) <= s.X + 6 then return v end
			elseif math.abs(l.X) <= s.X and math.abs(l.Z) <= s.Z and math.abs(l.Y) <= s.Y + 6 then
				return v
			end
		end
	end
	return nil
end

-- something a dig-in can't be built through: any collidable part, the invisible collision boxes of wrecks
-- (Hull, Blocker), rails and walls included - but not the invisible route-cost / no-go volumes, checked above.
-- (Transparency < 1 alone let a pit go down on a Tiger wreck and a T-34 dressing wreck, Play 14 Dec)
local function solid(q)
	if not q.CanCollide then return false end
	if q.Transparency < 1 then return true end
	local f = q.Parent
	while f and f ~= workspace do
		local n = f.Name
		if n == "RouteCost" or n == "TankNoGo" or n:sub(1, 8) == "KeepOut_" then return false end
		f = f.Parent
	end
	return true
end
-- standing crops: walk-through dressing slabs over the field (Kursk Dressing.Wheat, 0.5 thick, ~0.35 over the
-- ground). The ground rays look through them (RespectCanCollide), so a site could go down inside a wheat field and
-- its holes and parapets sat under the crop slab - Animator, 15 Dec. Not there (a net may go over them).
local CROP = { Wheat = true }
-- (the area's Dressing folder is per battle in play: Dressing_<uid>)
local function crop(q) return CROP[q.Name] == true and not q.CanCollide and q.Parent ~= nil and q.Parent.Name:sub(1, 8) == "Dressing" end
R.IsCrop = crop
-- a tank in the way of a pit (ours and the enemy's are non-collide rigs: their Hull part)
local function tankIn(cf, box)
	local l = {}
	for _, f in workspace:GetChildren() do
		if f.Name == "Squads" or f.Name:sub(1, 8) == "Enemies_" then table.insert(l, f) end
	end
	local up = OverlapParams.new()
	up.FilterType = Enum.RaycastFilterType.Include
	up.FilterDescendantsInstances = l
	up.RespectCanCollide = false
	for _, q in workspace:GetPartBoundsInBox(cf, box, up) do
		if q.Name == "Hull" then return true end
	end
	return false
end
function R.Check(t, p, hit, yaw, o)
	local ZM = o.ZoneMap
	local z = ZM.ZoneAt(p)
	if z <= 0 then return false, "off the map" end
	local zd = ZM.Data.Zones[z]
	if zd.home then return false, "not in the base camp" end
	if ZM.Owner(z) ~= "Allied" then return false, "only in ground you hold" end
	-- (a net over a pit: the cursor is on the pit's own banks - the pit passed these)
	local gh = not o.Over and hit or nil
	if gh and not R.IsGround(gh.Instance) then return false, "only on open ground" end
	if gh and gh.Normal.Y < (t.MinNormal or 0.9) then return false, "too steep" end
	if gh and R.IsRoad(gh.Instance) then return false, "not on a road or bridge" end
	for i = 1, ZM.Count do
		if flat(ZM.FlagPos(i) - p).Magnitude < R.FLAG_CLEAR then return false, "too close to the flag" end
	end
	local cf = CFrame.new(p) * CFrame.Angles(0, yaw, 0)
	local fc, fp, r = R.Footprint(t)
	-- spacing from what's already out (a net over a finished pit sits on it: o.Over)
	for _, s in o.Sites or {} do
		if s ~= o.Over and flat(s.Pos - p).Magnitude < s.R + r then
			return false, (o.Over and "that pit already has a net" or "too close to another dig-in")
		end
	end
	-- (the pit under it passed the ground and room checks; its own banks would fail them)
	if o.Over then return true, "over your tank pit" end
	-- a pit (or a foxhole arc) clear of shell holes: none whose bowl or apron (1.2 R) reaches its footprint
	if t.Kind == "Pit" or t.Kind == "Foxholes" then
		for _, c in o.Craters or {} do
			local l = cf:PointToObjectSpace(Vector3.new(c.X, p.Y, c.Z))
			local g = (c.R or 1) * 1.2
			if math.abs(l.X - fc.X) < fp.X / 2 + g and math.abs(l.Z - fc.Z) < fp.Z / 2 + g then return false, "there's a shell hole in the way" end
		end
	end
	-- a dug pit: the ground over the whole hole must be terrain or flat slabs square to it (what a client can cut)
	if R.NeedsHole(t) then
		local hc, hs = R.Hole(t)
		for _, ax in { -0.92, 0, 0.92 } do
			for k = 0, 4 do
				local q = cf * Vector3.new(hc.X + ax * hs.X / 2, 0, hc.Z - hs.Z / 2 * 0.95 + k / 4 * hs.Z * 0.95)
				local h = workspace:Raycast(q + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), o.Ray)
				if not h or math.abs(h.Position.Y - p.Y) > 1.1 then return false, "the ground isn't level enough" end
				if not R.Diggable(h.Instance, yaw) then return false, "this ground can't be dug - try the built-up pit" end
			end
		end
	end
	-- foxholes: every hole's ground can be cut (terrain, or a flat slab square to the arc) and is level
	local holes, bareBox = R.Holes(t), nil
	for _, ho in holes do
		for _, ax in { -0.8, 0, 0.8 } do
			local q = cf * (ho.C + Vector3.new(ax * ho.HX, 0, 0))
			local h = workspace:Raycast(q + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), o.Ray)
			if not h or math.abs(h.Position.Y - p.Y) > 1.1 then return false, "the ground isn't level enough" end
			if not R.Diggable(h.Instance, yaw) then return false, "this ground can't be dug" end
			if R.IsRoad(h.Instance) then return false, "not on a road or bridge" end
			if h.Instance == workspace.Terrain then bareBox = true end
		end
	end
	-- (Slice 2b) foxholes on bare terrain: the server lays a flat skin over the cut out to R.APRON past the holes
	-- (SessionKit.DigIn skinOn), so the ground there may not fall away under it - a site on a dune's shoulder
	-- showed the skin as a flat plate with a 2-3 stud ledge on the low side, Tunisia Play 14 Dec. Higher ground is
	-- fine: it just covers the skin's edge.
	if bareBox then
		local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
		for _, ho in holes do
			x0, x1 = math.min(x0, ho.C.X - ho.HX), math.max(x1, ho.C.X + ho.HX)
			z0, z1 = math.min(z0, ho.C.Z - ho.HZ), math.max(z1, ho.C.Z + ho.HZ)
		end
		x0, x1, z0, z1 = x0 - R.APRON, x1 + R.APRON, z0 - R.APRON, z1 + R.APRON
		local nx, nz = math.max(2, math.ceil((x1 - x0) / 4)), math.max(2, math.ceil((z1 - z0) / 4))
		for i = 0, nx do
			for k = 0, nz do
				local q = cf * Vector3.new(x0 + (x1 - x0) * i / nx, 0, z0 + (z1 - z0) * k / nz)
				local h = workspace:Raycast(q + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), o.Ray)
				if not h or h.Position.Y < p.Y - R.APRON_DROP then return false, "the ground falls away here - foxholes need flatter ground round them" end
			end
		end
	end
	-- the footprint: level ground all over it, no road, no no-go volume
	local vols = volumes(o.Area)
	local hx, hz = fp.X / 2 * 0.9, fp.Z / 2 * 0.9
	local tol = t.Kind == "Net" and 2.2 or 1.1
	for _, a in { { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 }, { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } } do
		local q = cf * Vector3.new(fc.X + a[1] * hx, 0, fc.Z + a[2] * hz)
		if inVolume(vols, q) then return false, "in a no-go area (cover, bank or gun position)" end
		if a[1] ~= 0 or a[2] ~= 0 then
			local h = workspace:Raycast(q + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), o.Ray)
			if not h or math.abs(h.Position.Y - p.Y) > tol then return false, "the ground isn't level enough" end
			if not R.IsGround(h.Instance) then return false, "only on open ground" end
			if t.Kind ~= "Net" and R.IsRoad(h.Instance) then return false, "not on a road or bridge" end
		end
	end
	-- room: nothing solid standing in the footprint (a tank parked there is fine for a net: it goes over it)
	local box = Vector3.new(fp.X * 0.92, 2.6, fp.Z * 0.92)
	local boxCF = cf * CFrame.new(fc.X, 0.45 + box.Y / 2, fc.Z)
	for _, q in workspace:GetPartBoundsInBox(boxCF, box, o.Overlap) do
		if solid(q) then return false, "no room here" end
	end
	if t.Kind ~= "Net" then
		-- (a low box of its own, ground level to 1.5 up: the crop slabs sit only 0.25 to 0.6 over the ground)
		for _, q in workspace:GetPartBoundsInBox(cf * CFrame.new(fc.X, 0.6, fc.Z), Vector3.new(fp.X, 1.8, fp.Z), o.Overlap) do
			if crop(q) then return false, "not in standing crops" end
		end
	end
	if (t.Kind == "Pit" or t.Kind == "Wall") and tankIn(boxCF, box) then return false, "a tank is in the way" end
	-- a wall: a tank's way past both ends (it may never close a gap)
	if t.Kind == "Wall" then
		local m = R.Template(t)
		local half = (m and m:GetAttribute("Length") or 8) / 2 + 1.2
		for _, sd in { -1, 1 } do
			local c = cf * CFrame.new(sd * (half + R.LANE_END / 2), 0.45 + 1.3, -0.6)
			for _, q in workspace:GetPartBoundsInBox(c, Vector3.new(R.LANE_END, 2.6, 3), o.Overlap) do
				if solid(q) then return false, "leave a tank's way past both ends" end
			end
			if inVolume(vols, c.Position) then return false, "leave a tank's way past both ends" end
		end
	end
	-- a pit's way in: open, level ground behind it out to the ramp head
	if t.Kind == "Pit" then
		local m = R.Template(t)
		local so = m and m:GetAttribute("SpotOffset") or Vector3.zero
		local back = fc.Z + fp.Z / 2
		local head = so.Z + R.PIT_RAMP + 3
		if head > back then
			local lane = Vector3.new(7, 2.6, head - back)
			for _, q in workspace:GetPartBoundsInBox(cf * CFrame.new(0, 0.45 + lane.Y / 2, (back + head) / 2), lane, o.Overlap) do
				if solid(q) then return false, "the way in behind it is blocked" end
			end
			local a = cf * Vector3.new(0, 0, head - 2)
			local h = workspace:Raycast(a + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), o.Ray)
			if not h or math.abs(h.Position.Y - p.Y) > 1.5 then return false, "no level way in behind it" end
			if inVolume(vols, a) then return false, "the way in behind it is a no-go area" end
		end
	end
	return true, (zd.name or "")
end

-- ---------- season skins (Squads.DigInSkins; Slice 2) ----------
local ROCK = { [Enum.Material.Rock] = true, [Enum.Material.Slate] = true, [Enum.Material.Basalt] = true, [Enum.Material.Sandstone] = true, [Enum.Material.Limestone] = true }
function R.Season(area, mat)
	local s = Skins.ByArea[area or ""] or Skins.Default
	if s == "Desert" and mat and ROCK[mat] then s = "DesertRock" end
	return s
end
local colours = {}
function R.Skin(model, season)
	local sk = season and season ~= "Summer" and Skins.Skins[season]
	if not sk then return end
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			local role = p:GetAttribute("Role")
			local l = role and sk[role]
			if l then
				if l.Hide then
					p.Transparency = 1; p.CanCollide = false; p.CanQuery = false
				elseif not (p:IsA("MeshPart") and p:FindFirstChildOfClass("SurfaceAppearance")) then
					if l.C then
						local c = colours[l]
						if not c then c = Color3.fromRGB(l.C[1], l.C[2], l.C[3]); colours[l] = c end
						p.Color = c
					end
					if l.M then local ok, mt = pcall(function() return Enum.Material[l.M] end); if ok and mt then p.Material = mt end end
					if l.V ~= nil then p.MaterialVariant = l.V end
				end
			end
		end
	end
end
return R
