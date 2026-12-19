--[[
	RoadRibbon (client) - draws a front's roads, sunken lanes and field openings as smooth meshes (road and crater
	remodel step 2, Coder, 11 Dec 2026; Normandy pilot). Started by StarterPlayerScripts.GroundRemodel.
	The road parts stay as they are on the server (collision, raycasts, AI routes, zones, speed): this client only
	hides them (LocalTransparencyModifier, attribute RibbonHidden for GroundCut) and draws over them:
	  * roads: a crowned surface (about 0.07 high in the middle, flat where roads meet), two pairs of wandering
	    wheel tracks, dust on the crown, tar patches and the odd pothole, crumbling damp edges; and a soft verge each
	    side: a gravel lip, a shallow ditch, a grass lip and back to the field (left out where roads meet, at lane
	    mouths and at field openings);
	  * sunken lanes (Tools.SunkenLanes): a mud floor with two ruts and grass up the middle, and earth walls with
	    roots and moss along the top, the walls left open where a field opening comes down into the lane;
	  * field openings: a patch of trodden earth through the gap, with track marks, in place of the flat Worn and
	    Rut strips (those are hidden while the ribbons are up).
	Every mesh is built as an EditableMesh, baked into DataModel content and the editable destroyed at once (as
	PerfLOD.ShadowProxy and CraterMesh do): no editable budget is held. Roads are drawn in pieces of up to SEG studs.
	A piece that can't be made leaves its road part showing.
	Data: Squads.RoadRibbonData (baked in Edit by ServerStorage.Tools.RoadRibbonBake).
	RR.Start(front) / RR.Stop() / RR.Active
	RR.Hole(at, radius) -> hole, lift   a crater on a ribbon: the pieces there are redrawn with a hole; lift is how
	                                    far the surface is above the road part's top there
	RR.Fill(hole)
	RR.Palettes: the colours, per front (Default used when a front has none). VFX Artist: tune here.
	Style "Earth" (step 6, Coder, 11 Dec 2026; Kursk, July 1943 - plan H1/H3): an unpaved road of black earth (chernozem)
	instead of the crowned tarmac: a worn band with no kerb that sinks a little to its edges, deep dry ruts from three
	wandering wheel lanes (lorries either side, tanks in the middle), grey-brown dust on every high spot, churned
	stretches and junctions, potholes, grass tufts between the ruts where a lane is little used; an earth shoulder with
	tyre cuts (Ground) and a trampled grass verge (Grass) fading into the steppe. In RAIN/STORM (RR.SetWet, driven by
	GroundRemodel) the earth darkens and muddy water rises in the ruts and potholes (RoadPuddle meshes, a flat water
	level per piece: where the surface dips under it a puddle shows); it dries over a few minutes.
	RR.Changed (BindableEvent): fires "start" once a front's pieces exist (before they are drawn) and "stop":
	CraterClient holes the ribbon for craters that were there first.
Bake order (Coder, 13 Dec 2026): a road at a time, the road nearest the player's view first (camera focus or camera
while over this front, else the player's tanks there, else the camp from Squads.Maps), each road from its near end; a road's old part and the RoadDetail on it are hidden as soon as that
road's pieces are done. Lanes, gates and detail off the roads still switch when the whole front is done.
]]
local RR = { Active = false, Front = nil }
-- RR.Stats (reset by every RR.Start; GroundRemodel prints them in Studio). Ms: the time inside the bakes of the meshes
-- made or failed after an editable was had, waits included, as before. Split (Coder, 13 Dec 2026, as
-- PerfLOD.ShadowProxy's BakeCpuMs): CpuMs / CpuMaxMs the bakes' own Lua (no yield in it); WaitMs the two async calls
-- (content, MeshPart); Retries / RetryMs the refused CreateEditableMesh tries (each is one engine "Failed to create
-- empty EditableMesh" line) and the waits after them; BudgetFails the meshes given up for the budget (all 8 tries
-- refused, or the content refused for storage); LockMs the time queued for the one-bake-at-a-time lock; BuildCpuMs
-- the pieces' own Lua outside the bakes (grids, parenting); RoadsDone, and from RR.Start: FirstMs the first road
-- switched to its ribbon, NearMs every road within NEAR studs of the player's view switched, AllMs the front drawn.
-- (13 Dec 2026, second pass) Order: per road, in the order drawn, { road, ms done, view x, view z, view source,
-- distance from the view, pieces }; OrderText "road:s+source" for each, Views each change of view point
-- (source letters: f camera focus, c camera, t the player's tanks, p the camp, m the middle of the roads), View0
-- the first. RR.Start also writes AllMs, NearMs, FirstMs, View0, Order, Views, Retries and BudgetFails as attributes
-- of the RoadRibbon folder, so a command bar (which gets its own copy of this module) can read them.
local function newStats()
	return { Made = 0, Failed = 0, Tris = 0, Ms = 0, CpuMs = 0, CpuMaxMs = 0, WaitMs = 0, Retries = 0, RetryMs = 0,
		BudgetFails = 0, LockMs = 0, BuildCpuMs = 0, RoadsDone = 0, FirstMs = -1, NearMs = -1, AllMs = -1,
		Order = {}, OrderText = "", Views = "", View0 = "" }
end
RR.Stats = newStats()
local AssetService = game:GetService("AssetService")
local okD, DATA = pcall(require, script.Parent:WaitForChild("RoadRibbonData", 10))
if not okD then DATA = {} end

local SEG = 24            -- a road piece's length
local ROW = 2.4           -- rows along a road
local COL = 0.9           -- columns across a road (about)
local CROWN = 0.07        -- the crown's height above the road part's top
local TAPER = 4           -- the crown and tracks fade out this close to another road
local VERGE = { 0, 0.45, 1.2, 1.85, 2.55, 3.2 }       -- verge columns out from the road edge (heights: vergePoint)

RR.Palettes = {
	Default = {
		Tar = Color3.fromRGB(98, 90, 76),          -- the road: tar and chippings under dust
		Dust = Color3.fromRGB(128, 116, 92),       -- dust on the crown
		Track = Color3.fromRGB(56, 52, 47),        -- polished wheel tracks
		Patch = Color3.fromRGB(62, 60, 56),        -- tar patches
		Pothole = Color3.fromRGB(62, 52, 40),
		Edge = Color3.fromRGB(86, 74, 54),         -- the damp crumbling edge
		Gravel = Color3.fromRGB(132, 120, 98),
		Ditch = Color3.fromRGB(70, 82, 46),
		Lip = Color3.fromRGB(96, 122, 58),
		Camp = Color3.fromRGB(110, 94, 70),        -- camp roads: earth
		LaneMud = Color3.fromRGB(88, 72, 52),
		LaneWet = Color3.fromRGB(58, 48, 36),
		LaneGrass = Color3.fromRGB(86, 104, 52),
		Wall = Color3.fromRGB(104, 84, 60),
		WallDark = Color3.fromRGB(66, 54, 40),
		Root = Color3.fromRGB(54, 42, 32),
		Moss = Color3.fromRGB(74, 92, 46),
		Gate = Color3.fromRGB(100, 84, 60),
		GateTrack = Color3.fromRGB(74, 62, 46),
		TarMaterial = Enum.Material.Asphalt,
	},
}
RR.Palettes.Normandy = RR.Palettes.Default     -- Normandy: Calvados loam under the tar (remodel plan H3)
-- Kursk, July 1943: black earth (chernozem) roads, grey-brown dust when dry, puddles after storms (plan H1, H3)
RR.Palettes.Kursk = setmetatable({
	Style = "Earth",
	-- (Ground material's texture darkens a vertex colour by about a third: these are brighter than the earth looks)
	Earth = Color3.fromRGB(138, 117, 92),      -- the packed band: black earth worn grey-brown
	Dust = Color3.fromRGB(184, 165, 134),      -- dry grey-brown dust on the high spots and the ridges
	Rut = Color3.fromRGB(72, 61, 51),          -- rut floors: compacted, the black earth showing
	Tread = Color3.fromRGB(106, 94, 80),       -- broad tank-track bands
	Churn = Color3.fromRGB(74, 64, 54),        -- freshly churned black earth (junctions, ploughed-up stretches)
	Tuft = Color3.fromRGB(112, 122, 66),       -- grass surviving between little-used ruts
	Shoulder = Color3.fromRGB(158, 140, 108),  -- the dusty trampled shoulder
	Scuff = Color3.fromRGB(126, 132, 76),      -- trampled, dust-coated grass
	Puddle = Color3.fromRGB(70, 62, 52),       -- muddy water
	Camp = Color3.fromRGB(110, 96, 78),
	Edge = Color3.fromRGB(120, 106, 88),
}, { __index = RR.Palettes.Default })
RR.Changed = Instance.new("BindableEvent")
RR.Wet = 0
local EARTH = false       -- this front's roads are earth (set in Start)
local VERGE_T = VERGE
local VERGE_E = { 0, 0.7, 1.6, 2.4, 3.1, 3.7 }   -- (Tools.RoadRibbonBake.CutTerrain keeps the terrain under 3.7)

local folder
local pieces = {}         -- every drawn piece: { Box = {x0, x1, z0, z1}, Build = fn(holes) -> parts, Parts, Holes, Road }
local roadOk = {}         -- road index -> false if any of its pieces failed
local hidden = {}         -- part -> { what was changed }
local conns = {}
local holeId = 0
local D, PAL

local function nz(x, z, f, s) return math.noise(x / f, z / f, s) end
local function smooth(a, b, x) local t = math.clamp((x - a) / (b - a), 0, 1) return t * t * (3 - 2 * t) end
local function mix(a, b, t) return a:Lerp(b, math.clamp(t, 0, 1)) end

-- one mesh from world-space vertices: V {Vector3}, C {Color3}, T {{i,j,k}}, want: the side the faces show to
-- (a Vector3, or nil for up); returns a MeshPart placed in the world, or nil + why
local function bakeRaw(V, C, T, want, mat, name)
	if #T == 0 then return nil, "empty" end
	local S = RR.Stats
	local t0 = os.clock()
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	local used = {}
	for _, t in T do used[t[1]] = true; used[t[2]] = true; used[t[3]] = true end
	for i in used do lo = lo:Min(V[i]); hi = hi:Max(V[i]) end
	local ctr = (lo + hi) / 2
	local cpu = os.clock() - t0
	-- (the editable-mesh budget shrinks when the device is short of memory, and the crater meshes being made at the
	--  same moment use it too: wait a little and try again before giving the piece up - Play on Kursk, 11 Dec 2026)
	local em
	for try = 1, 8 do
		local okE, e = pcall(function() return AssetService:CreateEditableMesh() end)
		if okE and e then em = e break end
		S.Retries += 1
		local tw = os.clock()
		task.wait(0.15 * try)
		S.RetryMs += (os.clock() - tw) * 1000
	end
	if not em then S.BudgetFails += 1; S.CpuMs += cpu * 1000; return nil, "budget" end
	local c1, wS, wE = os.clock(), nil, nil
	local ok, part = pcall(function()
		want = want or Vector3.yAxis
		local acc, vid, cid = {}, {}, {}
		for i in used do vid[i] = em:AddVertex(V[i] - ctr); cid[i] = em:AddColor(C[i], 1) end
		local tris = {}
		for _, t in T do
			local a, b, c = t[1], t[2], t[3]
			local n = (V[b] - V[a]):Cross(V[c] - V[a])
			if n:Dot(t[4] or want) < 0 then b, c = c, b; n = -n end
			if n.Magnitude > 1e-9 then
				table.insert(tris, { a, b, c })
				for _, v in { a, b, c } do acc[v] = (acc[v] or Vector3.zero) + n end
			end
		end
		local nid = {}
		for i, n in acc do nid[i] = em:AddNormal(n.Magnitude > 0 and n.Unit or want) end
		for _, t in tris do
			local f = em:AddTriangle(vid[t[1]], vid[t[2]], vid[t[3]])
			em:SetFaceNormals(f, { nid[t[1]], nid[t[2]], nid[t[3]] })
			em:SetFaceColors(f, { cid[t[1]], cid[t[2]], cid[t[3]] })
		end
		S.Tris += #tris
		wS = os.clock()
		local okC, res, dmc = pcall(function() return AssetService:CreateDataModelContentAsync(Content.fromObject(em)) end)
		if not (okC and res == Enum.CreateContentResult.Success) then
			if okC and res == Enum.CreateContentResult.StorageLimitExceeded then S.BudgetFails += 1 end
			error("content: " .. tostring(okC and res or res), 0)
		end
		local p = AssetService:CreateMeshPartAsync(dmc, { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })
		wE = os.clock()
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = mat; p.Color = Color3.new(1, 1, 1); p.Name = name
		p.Size = hi - lo
		p.CFrame = CFrame.new(ctr)
		return p
	end)
	pcall(em.Destroy, em)
	local now = os.clock()
	if wS then
		cpu += (wS - c1) + (wE and (now - wE) or 0)
		S.WaitMs += ((wE or now) - wS) * 1000
	else
		cpu += now - c1
	end
	S.CpuMs += cpu * 1000; S.CpuMaxMs = math.max(S.CpuMaxMs, cpu * 1000)
	S.Ms += (now - t0) * 1000
	if not ok then S.Failed += 1; return nil, tostring(part) end
	S.Made += 1
	return part
end

-- one bake at a time: the start-up draw and the crater holes' redraws used to make dozens of editables at
-- once and ran out of editable-mesh budget (Play on Kursk, 11 Dec 2026)
local baking = false
local inBake = setmetatable({}, { __mode = "k" })   -- thread -> seconds it spent in bake (queue included)
local function bake(...)
	local tq = os.clock()
	while baking do task.wait() end
	RR.Stats.LockMs += (os.clock() - tq) * 1000
	baking = true
	local ok, a, b = pcall(bakeRaw, ...)
	baking = false
	local th = coroutine.running()
	inBake[th] = (inBake[th] or 0) + (os.clock() - tq)
	if not ok then return nil, tostring(a) end
	return a, b
end

-- ---------------------------------------------------------------- roads
local roads = {}          -- { c, A (along), B (across), hl, hw, top, kind, nb = {neighbour indices} }
local lanes, sides, gates = {}, {}, {}

local function rectDist(r, x, z)
	local dx, dz = x - r.cx, z - r.cz
	local la, lb = dx * r.A.X + dz * r.A.Z, dx * r.B.X + dz * r.B.Z
	local qa, qb = math.max(math.abs(la) - r.hl, 0), math.max(math.abs(lb) - r.hw, 0)
	return math.sqrt(qa * qa + qb * qb), la, lb
end
local function inRect(r, x, z, m)
	local dx, dz = x - r.cx, z - r.cz
	return math.abs(dx * r.A.X + dz * r.A.Z) < r.hl + m and math.abs(dx * r.B.X + dz * r.B.Z) < r.hw + m
end
-- inside a lane's cut (or a side ramp's), with a margin
local function inLane(x, z, m)
	for _, l in lanes do
		local dx, dz = x - l.ax, z - l.az
		local t = dx * l.u.X + dz * l.u.Z
		local s = dx * l.n.X + dz * l.n.Z
		if t > -m and t < l.len + m and math.abs(s) < l.half + m then return true end
	end
	for _, s in sides do
		local dx, dz = x - s.x0, z - s.z0
		local t = dx * s.u.X + dz * s.u.Z
		local q = dx * s.n.X + dz * s.n.Z
		if t > -m and t < s.len + m and math.abs(q) < s.half + m then return true end
	end
	return false
end
local function inGate(x, z, m)
	for _, g in gates do
		local dx, dz = x - g.x, z - g.z
		local a, c = dx * g.d.X + dz * g.d.Z, dx * g.n.X + dz * g.n.Z
		if (a / (g.ra + m)) ^ 2 + (c / (g.rc + m)) ^ 2 < 1 then return true end
	end
	return false
end
local function holed(holes, x, z)
	for _, h in holes do
		if (x - h.At.X) ^ 2 + (z - h.At.Z) ^ 2 < h.R * h.R then return true end
	end
	return false
end
-- one quad of a surface (v1..v4 in order round it). Where a crater's hole crosses it, the quad is cut into small
-- pieces and only those inside the hole are left out, so the hole's edge follows the crater. (Leaving whole
-- 2.4-stud quads in or out by their middle showed a sliver of road over the bowl of a 75 mm crater and bare
-- field past its apron - seen in Play, 11 Dec 2026.)
local SUB_U, SUB_W = 8, 5
local function quad(V, C, T, v1, v2, v3, v4, holes)
	local p1, p2, p3, p4 = V[v1], V[v2], V[v3], V[v4]
	local m = (p1 + p3) / 2
	local reach = math.max((p1 - p3).Magnitude, (p2 - p4).Magnitude) / 2
	local near = false
	for _, h in holes do
		local d = math.sqrt((m.X - h.At.X) ^ 2 + (m.Z - h.At.Z) ^ 2)
		if d + reach < h.R then return end          -- wholly inside a hole
		if d < h.R + reach then near = true end
	end
	if not near then
		table.insert(T, { v1, v2, v3 }); table.insert(T, { v1, v3, v4 })
		return
	end
	local c1, c2, c3, c4 = C[v1], C[v2], C[v3], C[v4]
	local g = {}
	for a = 0, SUB_U do
		g[a] = {}
		local u = a / SUB_U
		local pa, pb, ca, cb = p1:Lerp(p2, u), p4:Lerp(p3, u), c1:Lerp(c2, u), c4:Lerp(c3, u)
		for b = 0, SUB_W do
			local w = b / SUB_W
			table.insert(V, pa:Lerp(pb, w)); table.insert(C, ca:Lerp(cb, w))
			g[a][b] = #V
		end
	end
	for a = 0, SUB_U - 1 do
		for b = 0, SUB_W - 1 do
			local q1, q2, q3, q4 = g[a][b], g[a + 1][b], g[a + 1][b + 1], g[a][b + 1]
			local mm = (V[q1] + V[q3]) / 2
			if not holed(holes, mm.X, mm.Z) then
				table.insert(T, { q1, q2, q3 }); table.insert(T, { q1, q3, q4 })
			end
		end
	end
end

-- the road surface's height above the part's top, and its colour, at world x, z (lat: across the road, -hw..hw)
local function roadPoint(r, x, z, lat, fj)
	local hw = r.hw
	local e = math.abs(lat) / hw
	local crown = CROWN * (1 - e * e) * fj
	-- wheel tracks: two pairs, wandering
	local w = nz(x, z, 37, r.seed) * 0.35
	local tr = 0
	for _, c in { -0.62, -0.22, 0.22, 0.62 } do
		local d = (lat / hw - c) * hw + w
		tr = math.max(tr, math.exp(-(d / 0.55) ^ 2))
	end
	tr *= fj
	local h = crown - 0.02 * tr
	local col = PAL.Tar
	col = mix(col, PAL.Dust, 0.55 * (1 - e) * (0.6 + 0.4 * nz(x, z, 9, 3)) * (1 - tr))
	col = mix(col, PAL.Track, 0.8 * tr)
	-- tar patches (big slow noise), potholes (rare small spots, dipped)
	local p = nz(x, z, 14, 11)
	if p > 0.28 then col = mix(col, PAL.Patch, smooth(0.28, 0.36, p) * 0.8) end
	local ph = nz(x, z, 2.6, 17)
	if ph > 0.42 and e < 0.85 then
		local k = smooth(0.42, 0.55, ph)
		col = mix(col, PAL.Pothole, k); h -= 0.03 * k
	end
	-- the crumbling damp edge
	local ed = smooth(0.82 + 0.08 * nz(x, z, 3, 5), 1, e)
	col = mix(col, PAL.Edge, ed * 0.85)
	h -= 0.012 * ed
	if r.kind == 2 then col = mix(PAL.Camp, col, 0.25) end
	col = mix(col, Color3.new(0, 0, 0), 0.04 * (nz(x, z, 1.3, 23) + 0.5))
	return h, col
end
-- an earth road's surface (Style "Earth"): height above the part's top and colour. Everything that has to meet a
-- neighbouring road (base height, churn, dust, potholes) is a function of world x, z only, and the edge dip and the
-- ruts fade out near other roads (fj), so two roads join with no step.
local EDGE_DIP = 0.045
local PUDDLE = -0.07      -- the water level in a soaked earth road, below the part's top (ruts reach about -0.1)
local function earthPoint(r, x, z, lat, fj)
	local hw = r.hw
	local e = math.min(1, math.abs(lat) / hw)
	local along = x * r.A.X + z * r.A.Z
	local s = r.seed
	local rut, ridge, tank, use = 0, 0, 0, 0
	if hw >= 2.5 then
		for k, c in { -0.45, 0, 0.45 } do
			-- does this lane carry traffic here? (lanes come and go along the road: wandering wheel tracks)
			local wear = smooth(-0.35, 0.15, nz(along, s * 7 + k * 3.1, 55, 101 + k))
			if k == 2 then wear = math.max(wear, 0.4) end
			local cc = c * hw + nz(along, k * 13 + s, 31, 107) * 0.22 * hw
			if k == 2 then
				-- tanks: two broad, flat-bottomed track bands about 3.3 studs apart (T-34 track centres 2.45 m)
				for _, g in { -1.65, 1.65 } do
					local d = lat - (cc + g)
					tank = math.max(tank, math.exp(-(d / 0.55) ^ 4) * wear)
					ridge = math.max(ridge, math.exp(-((math.abs(d) - 0.8) / 0.3) ^ 2) * wear * 0.6)
				end
			else
				-- lorries and carts: two narrow deep ruts 1.9 apart (1.4 m track)
				for _, g in { -0.95, 0.95 } do
					local d = lat - (cc + g)
					rut = math.max(rut, math.exp(-(d / 0.42) ^ 2) * wear)
					ridge = math.max(ridge, math.exp(-((math.abs(d) - 0.65) / 0.3) ^ 2) * wear)
				end
			end
			use = math.max(use, wear * math.exp(-((lat - cc) / 1.4) ^ 2))
		end
	else
		use = 0.5
	end
	local ch = math.clamp((1 - fj) * 0.8 + smooth(0.3, 0.55, nz(x, z, 45, 113)), 0, 1)   -- churned: junctions, ploughed-up stretches
	if r.kind == 2 then ch = math.max(ch, 0.65) end
	-- (where two roads meet, both surfaces come to the same plain height along the seam: their grids sample the
	--  bumps at different points, and a bump on one side showed a crack and the skirt under it - Edit, 11 Dec)
	local seam = smooth(0, 0.35, fj)
	local h = -0.012 - EDGE_DIP * smooth(0.55, 1, e) * fj
	h += (-0.08 * rut - 0.045 * tank + 0.025 * ridge) * fj
	h += ch * (0.03 * nz(x, z, 1.4, 117) + 0.015 * nz(x, z, 0.7, 119)) * seam
	local col = PAL.Earth
	-- potholes
	local ph = nz(x, z, 3.1, 17)
	local kp = 0
	if ph > 0.4 and e < 0.85 then kp = smooth(0.4, 0.55, ph) * seam; h -= 0.05 * kp end
	-- grass tufts between ruts where the lane is little used
	local tuft = (1 - use) * smooth(0.12, 0.42, nz(x, z, 1.7, 123)) * (1 - e) * fj * (1 - ch)
	h += 0.01 * tuft
	h = math.max(h, -0.15)        -- (never down to the field slab under the road, at 0.2 below its top)
	-- colour: dust on the high spots, dark compacted ruts, track bands, churned black earth
	-- (15 Dec: the tank bands' dip counts only half towards the dust, and their tread colour is lighter: two dark
	--  bands with a pale crown between read as two roads with grass between from above at night - owner's Kursk shot)
	local dust = math.clamp(0.3 + 9 * (h + 0.02 + 0.0225 * tank * fj), 0, 0.85) * (0.75 + 0.25 * nz(x, z, 6, 125))
	col = mix(col, PAL.Dust, dust)
	-- broad drifts of pale dust and darker, damper stretches (so a long road isn't one even grey)
	local tone = nz(x, z, 19, 151) + 0.5 * nz(x, z, 7, 153)
	if tone > 0 then col = mix(col, PAL.Dust, 0.45 * smooth(0, 0.5, tone)) else col = mix(col, PAL.Churn, 0.35 * smooth(0, 0.5, -tone)) end
	col = mix(col, PAL.Rut, 0.8 * rut * fj)
	col = mix(col, PAL.Tread, 0.35 * tank * fj)
	col = mix(col, PAL.Churn, 0.75 * ch * smooth(-0.25, 0.3, nz(x, z, 2.2, 121)))
	col = mix(col, PAL.Rut, 0.7 * kp)
	col = mix(col, PAL.Tuft, 0.85 * tuft)
	if r.kind == 2 then col = mix(PAL.Camp, col, 0.45) end
	col = mix(col, PAL.Shoulder, smooth(0.8, 1, e) * 0.55 * fj)
	col = mix(col, Color3.new(0, 0, 0), 0.05 * (nz(x, z, 1.1, 23) + 0.5))
	return h, col
end
local function surfPoint(r, x, z, lat, fj)
	if EARTH then return earthPoint(r, x, z, lat, fj) end
	return roadPoint(r, x, z, lat, fj)
end
-- an earth road's shoulder and verge, k = 2..6 (k 1 is the road's own edge): height above the FIELD, colour, and
-- how far to push the column out (a ragged edge)
local function earthVerge(r, x, z, k, along, side)
	local w = nz(x, z, 6, 31)
	local cut = smooth(0.2, 0.45, nz(along, side * 17 + r.seed, 23, 131))     -- a wheel that ran off the road
	if k == 2 then return 0.11 - 0.035 * cut, mix(mix(PAL.Shoulder, PAL.Dust, 0.3 + 0.25 * w), PAL.Rut, 0.55 * cut), 0.3 * w end
	-- (where the earth gives way to grass: it wanders 1 to 2.4 studs out)
	if k == 3 then return 0.09 - 0.02 * cut, mix(mix(PAL.Shoulder, PAL.Scuff, 0.4 + 0.25 * w), PAL.Rut, 0.3 * cut), 0.85 * nz(x, z, 5, 133) end
	if k == 4 then return 0.08, mix(PAL.Scuff, D.Field, 0.3 + 0.2 * w), 0.4 * nz(x, z, 5, 133) end
	if k == 5 then return 0.09 + 0.02 * w, mix(PAL.Scuff, D.Field, 0.72), 0 end
	return 0.07, D.Field, 0
end
-- the verge: k (0..#VERGE) columns out from the road edge; returns the height above the FIELD and the colour
local function vergePoint(r, x, z, k)
	local top = r.top - D.Top
	local w = nz(x, z, 6, 31)
	if k == 1 then return top, PAL.Gravel end
	if k == 2 then return top - 0.1, mix(PAL.Gravel, PAL.Lip, 0.35 + 0.2 * w) end
	-- (everything stays 0.07+ above the field: the hedges' ditch strips lie at +0.06)
	if k == 3 then return 0.1, mix(PAL.Ditch, PAL.Lip, 0.3 + 0.25 * w) end
	if k == 4 then return 0.08, mix(PAL.Ditch, PAL.Edge, 0.25 + 0.2 * w) end
	if k == 5 then return 0.17 + 0.04 * w, mix(PAL.Lip, D.Field, 0.25) end
	return 0.07, D.Field
end

local function roadPiece(i, s0, s1)
	local r = roads[i]
	local function build(holes)
		-- (earth: a little finer across, for ruts about 0.9 studs wide. A 1.6 x 0.5 grid made 290,000 triangles on
		--  Kursk and ran the client out of editable-mesh budget in Play - 95 s of baking, 120 failed tries, crater
		--  meshes missing - so it is 2.4 x 0.75: about 100,000, Normandy's size)
		local nr = math.max(1, math.ceil((s1 - s0) / ROW))
		local nc = math.max(4, math.ceil(2 * r.hw / (EARTH and 0.75 or COL)))
		local V, C, T = {}, {}, {}
		local grid = {}
		local hv = {}
		local function fjAt(x, z)
			local d = TAPER
			for _, j in r.nb do d = math.min(d, (rectDist(roads[j], x, z))) end
			return smooth(0, TAPER, d)
		end
		-- the rows along the piece. Earth: also a row exactly where each neighbouring road (and its verge band)
		-- begins and ends, so this road's verge runs right up to the neighbour instead of stopping a row short
		-- (that left a notch of bare field and a bare skirt at every junction corner - Edit, 11 Dec 2026)
		local sl = {}
		for a = 0, nr do sl[a] = s0 + (s1 - s0) * a / nr end
		if EARTH then
			local list = {}
			for a = 0, nr do table.insert(list, sl[a]) end
			for _, j in r.nb do
				local q = roads[j]
				for _, m in { 0, VERGE[#VERGE] } do
					local lo, hi = 1e9, -1e9
					for _, sa in { -1, 1 } do
						for _, sb in { -1, 1 } do
							local cp = q.c + q.A * (sa * (q.hl + m)) + q.B * (sb * (q.hw + m))
							local t = (cp - r.c):Dot(r.A)
							lo = math.min(lo, t); hi = math.max(hi, t)
						end
					end
					for _, t in { lo, hi } do if t > s0 + 0.05 and t < s1 - 0.05 then table.insert(list, t) end end
				end
			end
			table.sort(list)
			table.clear(sl)
			local n = -1
			for _, t in list do
				if n < 0 or t - sl[n] > 0.05 then n += 1; sl[n] = t end
			end
			sl[n] = s1
			nr = n
		end
		for a = 0, nr do
			local s = sl[a]
			grid[a] = {}; hv[a] = {}
			for b = 0, nc do
				local lat = -r.hw + 2 * r.hw * b / nc
				local p = r.c + r.A * s + r.B * lat
				local h, col = surfPoint(r, p.X, p.Z, lat, fjAt(p.X, p.Z))
				table.insert(V, Vector3.new(p.X, r.top + 0.012 + h, p.Z)); table.insert(C, col)
				grid[a][b] = #V; hv[a][b] = h
			end
		end
		for a = 0, nr - 1 do
			for b = 0, nc - 1 do
				quad(V, C, T, grid[a][b], grid[a + 1][b], grid[a + 1][b + 1], grid[a][b + 1], holes)
			end
		end
		-- a skirt down to the field along the edges (and the road's own ends), so no slit shows under the
		-- surface where there is no verge (lane mouths, field openings)
		local function skirt(list, outward)
			for k = 1, #list - 1 do
				-- (its own copies of the top edge, so the surface's normals stay up)
				-- (earth: the skirt takes the edge's own colour - a dark band showed where a step was left)
				local c1, c2 = PAL.Edge, PAL.Edge
				if EARTH then c1, c2 = C[list[k]], C[list[k + 1]] end
				table.insert(V, V[list[k]]); table.insert(C, c1)
				local i1 = #V
				table.insert(V, V[list[k + 1]]); table.insert(C, c2)
				local i2 = #V
				table.insert(V, Vector3.new(V[i1].X, D.Top - 0.06, V[i1].Z)); table.insert(C, c1)
				local j1 = #V
				table.insert(V, Vector3.new(V[i2].X, D.Top - 0.06, V[i2].Z)); table.insert(C, c2)
				local j2 = #V
				table.insert(T, { i1, i2, j2, outward }); table.insert(T, { i1, j2, j1, outward })
			end
		end
		local e0, e1 = {}, {}
		for a = 0, nr do table.insert(e0, grid[a][0]); table.insert(e1, grid[a][nc]) end
		skirt(e0, -r.B); skirt(e1, r.B)
		if s0 <= -r.hl + 0.01 then local l = {} for b = 0, nc do table.insert(l, grid[0][b]) end skirt(l, -r.A) end
		if s1 >= r.hl - 0.01 then local l = {} for b = 0, nc do table.insert(l, grid[nr][b]) end skirt(l, r.A) end
		local out = {}
		local surf, why = bake(V, C, T, nil, (r.kind == 2 or EARTH) and Enum.Material.Ground or PAL.TarMaterial, "RoadSurface")
		if not surf then return nil, why end
		table.insert(out, surf)
		-- earth: muddy water in the ruts and potholes after rain - one flat level per piece, laid over every cell
		-- that dips under it (where the surface is higher the water is hidden under it, so the puddles take the
		-- ruts' own shapes); shown and raised by RR.SetWet
		if EARTH then
			local WV, WC, WT = {}, {}, {}
			local lvl = r.top + 0.012 + PUDDLE
			for a = 0, nr - 1 do
				for b = 0, nc - 1 do
					local lo = math.min(hv[a][b], hv[a + 1][b], hv[a + 1][b + 1], hv[a][b + 1])
					local m = (V[grid[a][b]] + V[grid[a + 1][b + 1]]) / 2
					-- (the ruts run unbroken, so water in all of them drew long dark stripes across the road in a
					--  storm, Play 11 Dec 2026: only stretches of them hold water, a few studs long; potholes always do)
					local wetHere = lo < PUDDLE - 0.02 or nz(m.X, m.Z, 4, 141) > 0.12
					if lo < PUDDLE + 0.008 and wetHere and not holed(holes, m.X, m.Z) then
						local q = {}
						for _, ab in { { a, b }, { a + 1, b }, { a + 1, b + 1 }, { a, b + 1 } } do
							local v = V[grid[ab[1]][ab[2]]]
							table.insert(WV, Vector3.new(v.X, lvl, v.Z))
							table.insert(WC, mix(PAL.Puddle, PAL.Rut, 0.3 + 0.3 * nz(v.X, v.Z, 2, 143)))
							table.insert(q, #WV)
						end
						table.insert(WT, { q[1], q[2], q[3] }); table.insert(WT, { q[1], q[3], q[4] })
					end
				end
			end
			if #WT > 0 then
				local pud = bake(WV, WC, WT, nil, Enum.Material.SmoothPlastic, "RoadPuddle")
				if pud then
					pud.Reflectance = 0.12
					pud:SetAttribute("BaseY", pud.Position.Y)
					table.insert(out, pud)
				end
			end
		end
		-- the verges, each side (earth: the shoulder, columns 1-3, is earth; the rest grass)
		local V2, C2, T2 = {}, {}, {}
		local T3 = {}
		for _, side in { -1, 1 } do
			local g = {}
			for a = 0, nr do
				local s = sl[a]
				g[a] = {}
				for k = 1, #VERGE do
					local p = r.c + r.A * s + r.B * (side * (r.hw + VERGE[k]))
					local h, col
					if EARTH then
						if k == 1 then
							-- the road's own edge point, so surface and shoulder meet exactly
							local eh, ec = earthPoint(r, p.X, p.Z, side * r.hw, fjAt(p.X, p.Z))
							h, col = r.top + 0.012 + eh - D.Top, ec
						else
							local push
							h, col, push = earthVerge(r, p.X, p.Z, k, s, side)
							p += r.B * (side * push)
						end
					else
						h, col = vergePoint(r, p.X, p.Z, k)
						if k == 1 then h = r.top - D.Top end
					end
					table.insert(V2, Vector3.new(p.X, D.Top + h, p.Z)); table.insert(C2, col)
					-- left out: on another road or in its verge (the lower-numbered road draws that), in a lane's
					-- mouth, a field opening, or a crater
					local skip = holed(holes, p.X, p.Z) or inLane(p.X, p.Z, 0.6) or inGate(p.X, p.Z, 0.5)
					if not skip then
						-- (earth: a point on a neighbour's very edge is kept, see the rows above)
						local m0, m1 = 0.05, VERGE[#VERGE]
						if EARTH then m0, m1 = -0.03, VERGE[#VERGE] - 0.03 end
						for _, j in r.nb do
							if inRect(roads[j], p.X, p.Z, m0) or (j < i and inRect(roads[j], p.X, p.Z, m1)) then skip = true break end
						end
					end
					g[a][k] = { #V2, skip }
				end
			end
			for a = 0, nr - 1 do
				for k = 1, #VERGE - 1 do
					local q = { g[a][k], g[a + 1][k], g[a + 1][k + 1], g[a][k + 1] }
					if not (q[1][2] or q[2][2] or q[3][2] or q[4][2]) then
						local TT = (EARTH and k <= 2) and T3 or T2
						table.insert(TT, { q[1][1], q[2][1], q[3][1] }); table.insert(TT, { q[1][1], q[3][1], q[4][1] })
					end
				end
			end
		end
		if #T3 > 0 then
			local sh = bake(V2, C2, T3, nil, Enum.Material.Ground, "RoadShoulder")
			if sh then table.insert(out, sh) end
		end
		if #T2 > 0 then
			local verge = bake(V2, C2, T2, nil, Enum.Material.Grass, "RoadVerge")
			if verge then table.insert(out, verge) end
		end
		return out
	end
	local p0, p1 = r.c + r.A * s0, r.c + r.A * s1
	local ext = r.hw + VERGE[#VERGE]
	local x0 = math.min(p0.X, p1.X) - ext * math.abs(r.B.X) - 0.5
	local x1 = math.max(p0.X, p1.X) + ext * math.abs(r.B.X) + 0.5
	local z0 = math.min(p0.Z, p1.Z) - ext * math.abs(r.B.Z) - 0.5
	local z1 = math.max(p0.Z, p1.Z) + ext * math.abs(r.B.Z) + 0.5
	return { Box = { x0, x1, z0, z1 }, Build = build, Holes = {}, Road = i }
end

-- ---------------------------------------------------------------- sunken lanes
-- the lane floor's height at t along it (ramps up to the fields at the ends)
local function laneFloor(l, t)
	if t < l.ramp then return l.ga + (l.f - l.ga) * (t / l.ramp) end
	if t > l.len - l.ramp then return l.gb + (l.f - l.gb) * ((l.len - t) / l.ramp) end
	return l.f
end
local function lanePiece(l)
	local function build(holes)
		local out = {}
		local nr = math.ceil(l.len / 2)
		local lats = { -1, -0.82, -0.6, -0.42, -0.28, -0.12, 0, 0.12, 0.28, 0.42, 0.6, 0.82, 1 }
		local V, C, T = {}, {}, {}
		local grid = {}
		for a = 0, nr do
			local t = l.len * a / nr
			grid[a] = {}
			local fy = laneFloor(l, t)
			for b, q in lats do
				local s = q * (l.half - 0.04)
				local p = Vector3.new(l.ax, 0, l.az) + l.u * t + l.n * s
				local w = nz(p.X, p.Z, 11, 41) * 0.45 + nz(p.X, p.Z, 3.5, 45) * 0.12
				local rut = math.max(math.exp(-((s - 1.15 + w) / 0.5) ^ 2), math.exp(-((s + 1.15 + w) / 0.5) ^ 2))
				local mid = math.exp(-((s + w) / 0.6) ^ 2)
				local wet = smooth(0.15, 0.4, nz(p.X, p.Z, 5, 43)) * rut
				local h = 0.03 - 0.07 * rut + 0.05 * mid + 0.03 * smooth(0.75, 1, math.abs(q))
				local col = mix(PAL.LaneMud, PAL.LaneGrass, mid * (0.8 + 0.3 * nz(p.X, p.Z, 3, 47)))
				col = mix(col, PAL.LaneWet, 0.7 * rut + 0.3 * wet)
				col = mix(col, PAL.Moss, 0.5 * smooth(0.8, 1, math.abs(q)))
				table.insert(V, Vector3.new(p.X, fy + h, p.Z)); table.insert(C, col)
				grid[a][b] = #V
			end
		end
		for a = 0, nr - 1 do
			for b = 1, #lats - 1 do
				quad(V, C, T, grid[a][b], grid[a + 1][b], grid[a + 1][b + 1], grid[a][b + 1], holes)
			end
		end
		local floor, why = bake(V, C, T, nil, Enum.Material.Ground, "LaneFloor")
		if not floor then return nil, why end
		table.insert(out, floor)
		-- the walls: earth from the floor up to the field, bulging, roots, moss along the top; open where a field
		-- opening comes down into the lane
		for _, side in { -1, 1 } do
			local W, WC, WT = {}, {}, {}
			local g = {}
			local ups = { 0, 0.3, 0.55, 0.8, 1 }
			for a = 0, nr do
				local t = l.len * a / nr
				local fy = laneFloor(l, t)
				local gy = t < l.len / 2 and l.ga or l.gb
				local top = math.max(gy, D.Top) + 0.05
				g[a] = {}
				local open = false
				for _, o in l.openings do if o.side == side and math.abs(t - o.t) < o.half + 0.2 then open = true end end
				for b, k in ups do
					local base = Vector3.new(l.ax, 0, l.az) + l.u * t
					local bulge = math.sin(k * math.pi) * (0.12 + 0.14 * (nz(base.X, base.Z, 4, 53) + 0.5))
					if k == 1 then bulge = -0.25 end      -- the field's grass lip over the top (just above the field)
					local s = side * (l.half - 0.035 - bulge)
					local p = base + l.n * s
					local y = fy + (top - fy) * k
					if k == 0 then y = fy + 0.02 end
					local rt = smooth(0.25, 0.45, nz(p.X * 3, y * 3, 2, 59))
					local col = mix(PAL.WallDark, PAL.Wall, k)
					col = mix(col, PAL.Root, rt * 0.8)
					col = mix(col, PAL.Moss, smooth(0.7, 1, k) + 0.3 * smooth(0.2, 0.5, nz(p.X, p.Z, 3, 61)))
					-- (the lip tucks just under the field's edge: the field's own grass meets the wall, no seam)
					if k == 1 then col = mix(PAL.Moss, D.Field, 0.8); y = top - 0.09 end
					table.insert(W, Vector3.new(p.X, y, p.Z)); table.insert(WC, col)
					g[a][b] = { #W, open or top - fy < 0.08 }
				end
			end
			for a = 0, nr - 1 do
				for b = 1, #ups - 1 do
					local q = { g[a][b], g[a + 1][b], g[a + 1][b + 1], g[a][b + 1] }
					local m = (W[q[1][1]] + W[q[3][1]]) / 2
					if not (q[1][2] or q[2][2] or holed(holes, m.X, m.Z)) then
						table.insert(WT, { q[1][1], q[2][1], q[3][1] }); table.insert(WT, { q[1][1], q[3][1], q[4][1] })
					end
				end
			end
			-- the faces show into the lane, and up on the grass lip (want: inwards and a little up)
			local wall = bake(W, WC, WT, -l.n * side + Vector3.new(0, 0.3, 0), Enum.Material.Ground, "LaneWall")
			if wall then table.insert(out, wall) end
		end
		return out
	end
	local xs = { l.ax, l.ax + l.u.X * l.len }
	local zs = { l.az, l.az + l.u.Z * l.len }
	return { Box = { math.min(xs[1], xs[2]) - 5, math.max(xs[1], xs[2]) + 5, math.min(zs[1], zs[2]) - 5, math.max(zs[1], zs[2]) + 5 }, Build = build, Holes = {} }
end
-- a field opening's ramp down into a lane: floor and walls
local function sidePiece(s)
	local function build(holes)
		local out = {}
		local nr = math.ceil(s.len / 1)
		local lats = { -1, -0.6, -0.25, 0, 0.25, 0.6, 1 }
		local V, C, T, grid = {}, {}, {}, {}
		local function fy(t) return s.f + (s.g - s.f) * smooth(0, 1, (t - 0.3) / (s.len - 0.3)) end
		for a = 0, nr do
			local t = s.len * a / nr
			grid[a] = {}
			for b, q in lats do
				local p = Vector3.new(s.x0, 0, s.z0) + s.u * t + s.n * q * (s.half - 0.04)
				local tr = math.exp(-((math.abs(q) * s.half - 1.3) / 0.45) ^ 2)
				local col = mix(PAL.Gate, PAL.GateTrack, 0.7 * tr)
				col = mix(col, PAL.Moss, 0.5 * smooth(0.8, 1, math.abs(q)))
				table.insert(V, Vector3.new(p.X, fy(t) + 0.03 - 0.04 * tr, p.Z)); table.insert(C, col)
				grid[a][b] = #V
			end
		end
		for a = 0, nr - 1 do for b = 1, #lats - 1 do
			quad(V, C, T, grid[a][b], grid[a + 1][b], grid[a + 1][b + 1], grid[a][b + 1], holes)
		end end
		local fl, why = bake(V, C, T, nil, Enum.Material.Ground, "LaneFloor")
		if not fl then return nil, why end
		table.insert(out, fl)
		for _, side in { -1, 1 } do
			local W, WC, WT, g = {}, {}, {}, {}
			for a = 0, nr do
				local t = s.len * a / nr
				local f = fy(t)
				local top = math.max(s.g, D.Top) + 0.05
				g[a] = {}
				for b, k in { 0, 0.5, 1 } do
					local p = Vector3.new(s.x0, 0, s.z0) + s.u * t + s.n * side * (s.half - 0.035 - math.sin(k * math.pi) * 0.12)
					table.insert(W, Vector3.new(p.X, f + (top - f) * k + (k == 0 and 0.02 or 0), p.Z))
					table.insert(WC, mix(PAL.WallDark, PAL.Moss, k))
					g[a][b] = { #W, top - f < 0.08 }
				end
			end
			for a = 0, nr - 1 do for b = 1, 2 do
				local q = { g[a][b], g[a + 1][b], g[a + 1][b + 1], g[a][b + 1] }
				if not (q[1][2] and q[2][2]) then
					table.insert(WT, { q[1][1], q[2][1], q[3][1] }); table.insert(WT, { q[1][1], q[3][1], q[4][1] })
				end
			end end
			local wall = bake(W, WC, WT, -s.n * side, Enum.Material.Ground, "LaneWall")
			if wall then table.insert(out, wall) end
		end
		return out
	end
	local ex = s.half + 1
	return { Box = { math.min(s.x0, s.x1) - ex, math.max(s.x0, s.x1) + ex, math.min(s.z0, s.z1) - ex, math.max(s.z0, s.z1) + ex }, Build = build, Holes = {} }
end

-- ---------------------------------------------------------------- field openings
local function gatePiece(g)
	local function build(holes)
		local NA, NR = 22, 6
		local V, C, T = {}, {}, {}
		local c = Vector3.new(g.x, g.y + 0.03, g.z)
		table.insert(V, c + Vector3.new(0, 0.006, 0)); table.insert(C, PAL.Gate)
		local rings = {}
		for i = 1, NR do
			local f = i / NR
			rings[i] = {}
			for j = 0, NA - 1 do
				local ang = j / NA * math.pi * 2
				local ca, sa = math.cos(ang), math.sin(ang)
				-- ragged edge: wheel ruts pushing out across the hedge line (along g.n), trodden less at the sides
				local rag = 1 + 0.22 * nz(g.x + ca * 3, g.z + sa * 3, 1.7, 71)
				-- (never wider than the gap: a flat apron running into the sloped bank ends showed through them -
				--  Play, 11 Dec 2026; the gaps are 6.5 wide, FieldGaps GAP_HALF 3.25. So the ragged edge is only
				--  along the ruts; across, a slight wobble that stays inside the gap)
				local pa = ca * g.ra * f * (1 + 0.03 * nz(g.x + ca * 3, g.z + sa * 3, 1.7, 77))
				local pc = sa * g.rc * f * rag
				local p = c + g.d * pa + g.n * pc
				local tr = math.max(math.exp(-((pa - 1.3) / 0.45) ^ 2), math.exp(-((pa + 1.3) / 0.45) ^ 2)) * (1 - f * 0.6)
				local col = mix(PAL.Gate, PAL.GateTrack, 0.75 * tr)
				col = mix(col, mix(PAL.Lip, D.Field, 0.5), smooth(0.55, 1, f) * (0.7 + 0.3 * nz(p.X, p.Z, 1.2, 73)))
				local y = c.Y + 0.006 * (1 - f) - 0.015 * tr
				if i == NR then y = c.Y - 0.012 end
				table.insert(V, Vector3.new(p.X, y, p.Z)); table.insert(C, col)
				rings[i][j] = #V
			end
		end
		for j = 0, NA - 1 do
			local j2 = (j + 1) % NA
			table.insert(T, { 1, rings[1][j], rings[1][j2] })
			for i = 1, NR - 1 do
				quad(V, C, T, rings[i][j], rings[i][j2], rings[i + 1][j2], rings[i + 1][j], holes)
			end
		end
		local p, why = bake(V, C, T, nil, Enum.Material.Ground, "GateApron")
		if not p then return nil, why end
		return { p }
	end
	local e = math.max(g.ra, g.rc) * 1.3
	return { Box = { g.x - e, g.x + e, g.z - e, g.z + e }, Build = build, Holes = {} }
end

-- ---------------------------------------------------------------- hiding what the ribbons replace
local function hide(p, how)
	if hidden[p] or not p:IsA("BasePart") then return end
	hidden[p] = how
	if how == "ribbon" then p:SetAttribute("RibbonHidden", true) end
	p.LocalTransparencyModifier = 1
end
-- (bake order, Coder, 13 Dec 2026, Performance fix 1: a road's old part and the RoadDetail on and beside it are
--  hidden as soon as that road's own pieces are all drawn. They used to wait for the last piece of the whole front
--  (about 16 s on Kursk) while the new pieces appeared over them one by one, and the flat part showed through the
--  earth ruts until then. A road with a piece that failed keeps its old part, and the detail on it stays too.)
local roadDone = {}       -- road index -> true once its pieces are all drawn
local waiting = {}        -- road index -> { [old part] = true }: parts waiting for that road
local late = {}           -- [old part] = true: parts that wait for the whole front (lanes, gates, detail off the roads)
local under = setmetatable({}, { __mode = "k" })   -- detail part -> the indices of the roads it lies on or beside
local function ready(i) return roadDone[i] and roadOk[i] end
local function waitFor(i, p)
	local w = waiting[i]
	if not w then w = {}; waiting[i] = w end
	w[p] = true
end
-- the roads a detail part lies on or beside: its footprint seen from above against each road's outline widened by
-- the verge (separating axes: the road's two, and the normals of the part's three axes as seen from above)
local function roadsUnder(p)
	local got = under[p]
	if got then return got end
	got = {}
	local cf, h = p.CFrame, p.Size / 2
	local ax, hs = { cf.RightVector, cf.UpVector, cf.LookVector }, { h.X, h.Y, h.Z }
	local ns = {}
	for _, a in ax do
		local d = Vector3.new(a.X, 0, a.Z)
		if d.Magnitude > 0.05 then table.insert(ns, Vector3.new(-d.Z, 0, d.X).Unit) end
	end
	local m = VERGE[#VERGE] + 0.5
	local px, pz, reach = cf.Position.X, cf.Position.Z, h.Magnitude
	for i, r in roads do
		local dx, dz = px - r.cx, pz - r.cz
		if dx * dx + dz * dz < (r.hl + r.hw + 2 * m + reach) ^ 2 then
			local apart = false
			for k = 1, 2 + #ns do
				local n = k == 1 and r.A or k == 2 and r.B or ns[k - 2]
				local rp = math.abs(ax[1]:Dot(n)) * hs[1] + math.abs(ax[2]:Dot(n)) * hs[2] + math.abs(ax[3]:Dot(n)) * hs[3]
				local rr = math.abs(r.A:Dot(n)) * (r.hl + m) + math.abs(r.B:Dot(n)) * (r.hw + m)
				if math.abs(dx * n.X + dz * n.Z) > rp + rr then apart = true break end
			end
			if not apart then table.insert(got, i) end
		end
	end
	under[p] = got
	return got
end
local function consider(p)
	if hidden[p] or not p:IsA("BasePart") then return end
	local n = p.Name
	if n == "Road" or n == "RoadLink" or n == "CampRoad" then
		-- (the road whose centre this is; the data is rounded to 0.01)
		local i
		for j, r in roads do
			if math.abs(r.cx - p.Position.X) < 0.02 and math.abs(r.cz - p.Position.Z) < 0.02 then i = j break end
		end
		if not i then return end
		if ready(i) then hide(p, "ribbon") elseif not roadDone[i] then waitFor(i, p) end
	elseif (n == "Rut" or n == "Verge" or n == "Puddle" or (EARTH and (n == "PuddleRim" or n == "Ditch"))) and p:FindFirstAncestor("RoadDetail") then
		local rs = roadsUnder(p)
		if #rs == 0 then
			if RR.RoadsOk then hide(p, "detail") else late[p] = true end
			return
		end
		for _, i in rs do
			if not ready(i) then
				if not roadDone[i] then waitFor(i, p) end
				return
			end
		end
		hide(p, "detail")
	elseif n == "SunkenLane" and p:GetAttribute("Lane") and not p:GetAttribute("Unsunk") then
		if RR.LanesOk then hide(p, "ribbon") elseif RR.LanesOk == nil then late[p] = true end
	elseif (n == "Worn" or n == "Rut") and p:FindFirstAncestor("FieldGaps") and p.Size.Y < 0.15 then
		if RR.GatesOk then hide(p, "detail") elseif RR.GatesOk == nil then late[p] = true end
	end
end
-- a road's pieces are all drawn: switch it and what waited for it
local function roadFinished(i)
	roadDone[i] = true
	local w = waiting[i]
	waiting[i] = nil
	if w and roadOk[i] then for p in w do if p.Parent then consider(p) end end end
end
-- the bake order: nearest the player's view first (the camera's focus, else the camera, while either is on this
-- front's roads), else the camp; looked at again before each road, so it follows the player as he moves
local NEAR = 150          -- RR.Stats.NearMs: every road this close to the view at the start is switched
local function boxDist(b, f)
	local dx = math.max(b[1] - f.X, 0, f.X - b[2])
	local dz = math.max(b[3] - f.Z, 0, f.Z - b[4])
	return math.sqrt(dx * dx + dz * dz)
end
-- (second pass, 13 Dec 2026: in the first Play the roads nearest the camp were drawn last. The place streams
--  (StreamingEnabled): at join the player spawns at Leningrad, 3,000 studs away, so the camera is not over this
--  front and Zones.CampAssembly has not streamed in; the order fell back to the middle of the roads (Kursk:
--  3000, -141, the enemy side) and the camp roads came last. The camp now comes from the front's map data
--  (Squads.Maps[front].Zones[1], the camp on every front), which is always there.)
local Players = game:GetService("Players")
local campCache = {}
local function campOf(area, front)
	local z = area:FindFirstChild("Zones")
	local c = z and z:FindFirstChild("CampAssembly")
	if c and c:IsA("BasePart") then return c.Position end
	if campCache[front] == nil then
		campCache[front] = false
		local maps = script.Parent:FindFirstChild("Maps")
		local m = maps and maps:FindFirstChild(front)
		local ok, MD = pcall(function() return m and require(m) end)
		local z1 = ok and type(MD) == "table" and MD.Zones and MD.Zones[1]
		if z1 then campCache[front] = Vector3.new(z1.x, z1.y or 0, z1.z) end
	end
	return campCache[front] or nil
end
local function focusOf(area, bounds, front)
	local function on(q) return q and q.X > bounds[1] and q.X < bounds[2] and q.Z > bounds[3] and q.Z < bounds[4] end
	local cam = workspace.CurrentCamera
	if cam then
		if on(cam.Focus.Position) then return cam.Focus.Position, "f" end
		if on(cam.CFrame.Position) then return cam.CFrame.Position, "c" end
	end
	-- the player's own tanks on this front (a tank streamed out has no PrimaryPart and is left out)
	local sq = workspace:FindFirstChild("Squads")
	local lp = Players.LocalPlayer
	local mine = sq and lp and sq:FindFirstChild(lp.Name)
	if mine then
		local sum, n = Vector3.zero, 0
		for _, m in mine:GetChildren() do
			local pp = m:IsA("Model") and m.PrimaryPart
			if pp and on(pp.Position) then sum += pp.Position; n += 1 end
		end
		if n > 0 then return sum / n, "t" end
	end
	local c = campOf(area, front)
	if c then return c, "p" end
	return Vector3.new((bounds[1] + bounds[2]) / 2, 0, (bounds[3] + bounds[4]) / 2), "m"
end

-- wet earth (0 dry .. 1 soaked): the earth darkens (MeshPart.Color multiplies the vertex colours), the grass a
-- little; the water shows in the ruts from about 0.15 and rises 0.025 as it soaks
local function wetOne(q, w)
	local n = q.Name
	if n == "RoadPuddle" then
		local k = smooth(0.15, 0.6, w)
		q.Transparency = 1 - 0.88 * k
		local y = q:GetAttribute("BaseY")
		if y then q.Position = Vector3.new(q.Position.X, y - 0.025 * (1 - smooth(0.3, 1, w)), q.Position.Z) end
	elseif n == "RoadSurface" or n == "RoadShoulder" then
		q.Color = Color3.new(1, 1, 1):Lerp(Color3.new(0.6, 0.57, 0.55), smooth(0, 0.5, w))
	elseif n == "RoadVerge" then
		q.Color = Color3.new(1, 1, 1):Lerp(Color3.new(0.86, 0.88, 0.86), smooth(0, 0.5, w))
	end
end
-- (a piece being drawn when a crater holes it is drawn again once, after: no second draw at the same time)
-- (gen: bumped by every RR.Start / RR.Stop. A piece bakes asynchronously; when the player changed front while it
--  baked, the front's data (D, PAL, EARTH, the folder) had already gone or been swapped for the next front's, so
--  the build indexed a nil D ("attempt to index nil with 'Top'", Kursk -> Vienna, 12 Dec 2026) or drew the old
--  front's piece with the new front's data into the new folder. Such a piece is now dropped.)
local gen = 0
local function draw(pc)
	if pc.Drawing then pc.Dirty = true; return true end
	pc.Drawing = true
	local g = gen
	local parts, why
	repeat
		pc.Dirty = nil
		local ok, a, b = pcall(pc.Build, pc.Holes)
		if gen ~= g then
			if ok and type(a) == "table" then for _, q in a do pcall(function() q:Destroy() end) end end
			pc.Drawing = nil
			return false, "stopped"
		end
		if not ok then pc.Drawing = nil; error(a, 0) end
		parts, why = a, b
		if parts then
			for _, q in pc.Parts or {} do q:Destroy() end
			pc.Parts = parts
			for _, q in parts do
				if EARTH then wetOne(q, RR.Wet) end
				q.Parent = folder
			end
		end
	until not (parts and pc.Dirty)
	pc.Drawing = nil
	if not parts then return false, why end
	return true
end
function RR.SetWet(w)
	RR.Wet = math.clamp(w, 0, 1)
	if not (folder and EARTH) then return end
	for _, q in folder:GetChildren() do wetOne(q, RR.Wet) end
end

function RR.Start(front)
	if RR.Active then RR.Stop() end
	gen += 1
	D = DATA[front]
	if not D then return false, "no ribbon data for " .. tostring(front) end
	local area = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(front)
	if not area then return false, "no area" end
	PAL = RR.Palettes[front] or RR.Palettes.Default
	RR.Style = D.Style or PAL.Style
	EARTH = RR.Style == "Earth"
	VERGE = EARTH and VERGE_E or VERGE_T
	RR.Front = front
	RR.Stats = newStats()
	folder = Instance.new("Folder"); folder.Name = "RoadRibbon"; folder.Parent = workspace
	table.clear(roads); table.clear(lanes); table.clear(sides); table.clear(gates); table.clear(pieces); table.clear(roadOk)
	table.clear(roadDone); table.clear(waiting); table.clear(late); table.clear(under)
	RR.RoadsOk, RR.LanesOk, RR.GatesOk = nil, nil, nil
	for i, e in D.Roads do
		local rx = Vector3.new(e[3], 0, e[4]).Unit
		local bz = Vector3.new(-rx.Z, 0, rx.X)
		local A, B, hl, hw = rx, bz, e[5], e[6]
		if e[6] > e[5] then A, B, hl, hw = bz, rx, e[6], e[5] end
		roads[i] = { c = Vector3.new(e[1], 0, e[2]), cx = e[1], cz = e[2], A = A, B = B, hl = hl, hw = hw, top = e[7], kind = e[8], nb = {}, seed = i * 1.37 }
	end
	for i, r in roads do
		for j, q in roads do
			if i ~= j then
				local reach = r.hl + r.hw + q.hl + q.hw + VERGE[#VERGE] + TAPER
				if (r.c - q.c).Magnitude < reach then
					-- (a cheap test first, then r's outline, every 2 studs, against q)
					local near = false
					local na, nb2 = math.ceil(r.hl), math.ceil(r.hw)
					for a = -na, na do
						for _, sb in { -1, 1 } do
							local p = r.c + r.A * (math.clamp(a * 2, -r.hl, r.hl)) + r.B * (sb * r.hw)
							if rectDist(q, p.X, p.Z) < VERGE[#VERGE] + TAPER then near = true break end
						end
						if near then break end
					end
					if not near then
						for b = -nb2, nb2 do
							for _, sa in { -1, 1 } do
								local p = r.c + r.A * (sa * r.hl) + r.B * math.clamp(b * 2, -r.hw, r.hw)
								if rectDist(q, p.X, p.Z) < VERGE[#VERGE] + TAPER then near = true end
							end
						end
					end
					if near then table.insert(r.nb, j) end
				end
			end
		end
	end
	for _, e in D.Lanes or {} do
		local a, b = Vector3.new(e[1], 0, e[2]), Vector3.new(e[3], 0, e[4])
		local u = (b - a).Unit
		table.insert(lanes, { ax = e[1], az = e[2], u = u, n = Vector3.new(-u.Z, 0, u.X), len = (b - a).Magnitude, f = e[5], ga = e[6], gb = e[7], half = e[8], ramp = e[9], openings = {} })
	end
	for _, e in D.Sides or {} do
		local a, b = Vector3.new(e[1], 0, e[2]), Vector3.new(e[3], 0, e[4])
		local u = (b - a).Unit
		local s = { x0 = e[1], z0 = e[2], x1 = e[3], z1 = e[4], u = u, n = Vector3.new(-u.Z, 0, u.X), len = (b - a).Magnitude, f = e[5], g = e[6], half = e[7] }
		table.insert(sides, s)
		-- which lane wall it opens
		for _, l in lanes do
			local dx, dz = e[1] - l.ax, e[2] - l.az
			local t, q = dx * l.u.X + dz * l.u.Z, dx * l.n.X + dz * l.n.Z
			if t > 0 and t < l.len and math.abs(q) < l.half + 1 then table.insert(l.openings, { t = t, side = q >= 0 and 1 or -1, half = s.half }) end
		end
	end
	for _, e in D.Gates or {} do
		if e[6] > D.Top - 0.5 then
			local d = Vector3.new(e[3], 0, e[4]).Unit
			table.insert(gates, { x = e[1], z = e[2], d = d, n = Vector3.new(-d.Z, 0, d.X), side = e[5], y = e[6], ra = 3.0, rc = 7.5 })
		end
	end
	-- the pieces: a road's pieces are drawn together (a group); a lane, side ramp or gate is a group of its own
	local S = RR.Stats
	local groups = {}
	for i, r in roads do
		local n = math.max(1, math.ceil(2 * r.hl / SEG))
		local g = { Road = i, Pcs = {} }
		for k = 0, n - 1 do
			local pc = roadPiece(i, -r.hl + 2 * r.hl * k / n, -r.hl + 2 * r.hl * (k + 1) / n)
			table.insert(pieces, pc); table.insert(g.Pcs, pc)
		end
		roadOk[i] = true
		table.insert(groups, g)
	end
	local nRoad = #pieces
	for _, l in lanes do local pc = lanePiece(l); pc.Kind = "Lane"; table.insert(pieces, pc); table.insert(groups, { Pcs = { pc } }) end
	for _, s in sides do local pc = sidePiece(s); pc.Kind = "Lane"; table.insert(pieces, pc); table.insert(groups, { Pcs = { pc } }) end
	for _, g in gates do local pc = gatePiece(g); pc.Kind = "Gate"; table.insert(pieces, pc); table.insert(groups, { Pcs = { pc } }) end
	RR.Active = true
	-- (craters already on the map hole the pieces now, before they are drawn)
	pcall(function() RR.Changed:Fire("start") end)
	local myFolder = folder
	local lanesOk, gatesOk = true, true
	local tStart = os.clock()
	-- the ground this front's roads cover, with a margin: the player's view counts while it is in there
	local bx0, bx1, bz0, bz1 = math.huge, -math.huge, math.huge, -math.huge
	for _, r in roads do
		local e = r.hl + r.hw
		bx0 = math.min(bx0, r.cx - e); bx1 = math.max(bx1, r.cx + e)
		bz0 = math.min(bz0, r.cz - e); bz1 = math.max(bz1, r.cz + e)
	end
	local bounds = { bx0 - 150, bx1 + 150, bz0 - 150, bz1 + 150 }
	-- the old parts are sorted now (each waits for its road) and as they stream in
	for _, p in area:GetDescendants() do consider(p) end
	table.insert(conns, area.DescendantAdded:Connect(consider))
	local f0, src0 = focusOf(area, bounds, front)
	S.View0 = src0
	local views, lastSrc = {}, nil
	local near, nearLeft = {}, 0
	for i, r in roads do if rectDist(r, f0.X, f0.Z) < NEAR then near[i] = true; nearLeft += 1 end end
	if nearLeft == 0 then S.NearMs = 0 end
	local th = coroutine.running()
	local t0 = os.clock()
	while #groups > 0 do
		local f, src = focusOf(area, bounds, front)
		if src ~= lastSrc then
			lastSrc = src
			table.insert(views, string.format("%s(%.0f,%.0f)@%.1f", src, f.X, f.Z, os.clock() - tStart))
		end
		local bi, bd = 1, math.huge
		for k, g in groups do
			local d = g.Road and rectDist(roads[g.Road], f.X, f.Z) or boxDist(g.Pcs[1].Box, f)
			if d < bd then bi, bd = k, d end
		end
		local g = table.remove(groups, bi)
		if #g.Pcs > 1 then
			local dk = {}
			for _, pc in g.Pcs do dk[pc] = boxDist(pc.Box, f) end
			table.sort(g.Pcs, function(a, b) return dk[a] < dk[b] end)
		end
		for _, pc in g.Pcs do
			if folder ~= myFolder then return false, "stopped" end
			local w0, b0 = os.clock(), inBake[th] or 0
			local ok, why = draw(pc)
			if folder ~= myFolder then return false, "stopped" end
			S.BuildCpuMs += math.max(0, os.clock() - w0 - ((inBake[th] or 0) - b0)) * 1000
			if not ok then
				if pc.Road then roadOk[pc.Road] = false
				elseif pc.Kind == "Lane" then lanesOk = false
				else gatesOk = false end
				if not RR.Warned then RR.Warned = true; warn("[RoadRibbon] a ribbon piece was not made (" .. tostring(why) .. "): its road keeps the old look") end
			end
			if os.clock() - t0 > 0.008 then task.wait(); t0 = os.clock() end
		end
		if g.Road then
			roadFinished(g.Road)
			S.RoadsDone += 1
			table.insert(S.Order, { g.Road, (os.clock() - tStart) * 1000, f.X, f.Z, src, bd, #g.Pcs })
			if S.FirstMs < 0 then S.FirstMs = (os.clock() - tStart) * 1000 end
			if near[g.Road] then
				nearLeft -= 1
				if nearLeft == 0 then S.NearMs = (os.clock() - tStart) * 1000 end
			end
		end
	end
	if folder ~= myFolder then return false, "stopped" end
	S.AllMs = (os.clock() - tStart) * 1000
	RR.RoadsOk, RR.LanesOk, RR.GatesOk = true, lanesOk, gatesOk
	local ot = {}
	for _, o in S.Order do table.insert(ot, string.format("%d:%.1f%s", o[1], o[2] / 1000, o[5])) end
	S.OrderText, S.Views = table.concat(ot, " "), table.concat(views, " ")
	pcall(function()
		for k, v in { AllMs = S.AllMs, NearMs = S.NearMs, FirstMs = S.FirstMs, View0 = S.View0, Order = S.OrderText,
			Views = S.Views, Retries = S.Retries, BudgetFails = S.BudgetFails } do
			myFolder:SetAttribute(k, v)
		end
	end)
	-- the lanes, the gates and the detail off the roads switch now, with the whole front
	local rest = late
	late = {}
	for p in rest do if p.Parent then consider(p) end end
	return true, string.format("%d pieces (%d roads), %d meshes, %d tris, %.0f ms baking (lua %.0f, max %.1f; async wait %.0f; budget retries %d, %.0f ms waiting; budget fails %d; lock wait %.0f; build lua %.0f); near roads (view %s) switched at %.0f ms, first %.0f ms, all %.0f ms",
		#pieces, nRoad, S.Made, S.Tris, S.Ms, S.CpuMs, S.CpuMaxMs, S.WaitMs, S.Retries, S.RetryMs, S.BudgetFails, S.LockMs, S.BuildCpuMs, S.View0, S.NearMs, S.FirstMs, S.AllMs)
end

function RR.Stop()
	RR.Active = false
	gen += 1
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	for p, how in hidden do
		if p.Parent then
			if how == "ribbon" then p:SetAttribute("RibbonHidden", nil) end
			p.LocalTransparencyModifier = 0
		end
	end
	table.clear(hidden)
	if folder then folder:Destroy(); folder = nil end
	table.clear(pieces)
	table.clear(roadDone); table.clear(waiting); table.clear(late); table.clear(under)
	RR.RoadsOk, RR.LanesOk, RR.GatesOk = nil, nil, nil
	pcall(function() RR.Changed:Fire("stop") end)
end

-- the surface height above the road part's top at p (0 off the roads)
local function liftAt(p)
	for _, r in roads do
		local d, la, lb = rectDist(r, p.X, p.Z)
		if d == 0 then
			local fj = TAPER
			for _, j in r.nb do fj = math.min(fj, (rectDist(roads[j], p.X, p.Z))) end
			local h = surfPoint(r, p.X, p.Z, lb, smooth(0, TAPER, fj))
			if EARTH then return h + 0.012 end
			return math.max(0, h + 0.012)
		end
	end
	return 0
end
function RR.Hole(at, radius)
	if not RR.Active then return nil end
	holeId += 1
	local h = { Id = holeId, At = at, R = radius, Pieces = {} }
	for _, pc in pieces do
		local b = pc.Box
		if at.X + radius > b[1] and at.X - radius < b[2] and at.Z + radius > b[3] and at.Z - radius < b[4] then
			table.insert(pc.Holes, h)
			table.insert(h.Pieces, pc)
		end
	end
	if #h.Pieces == 0 then return nil end
	-- (a piece not drawn yet takes the hole when Start draws it)
	for _, pc in h.Pieces do if pc.Parts or pc.Drawing then task.spawn(draw, pc) end end
	if EARTH then
		-- (the rutted earth is uneven: sit the crater on the highest of the surface round its rim, so no ridge
		--  pokes up through its apron; off the road the surface counts as the part's top)
		local best = liftAt(at)
		for k = 0, 7 do
			local a = k / 8 * math.pi * 2
			local q = at + Vector3.new(math.cos(a), 0, math.sin(a)) * radius
			local l = liftAt(q)
			best = math.max(best, l)
		end
		return h, math.clamp(best, -0.1, 0.06)
	end
	return h, liftAt(at)
end
-- the ribbon's own colour round a crater (the mean over its centre and a ring at radius), nil off the ribbon: a
-- crater on an earth road fades its apron into this, not into the hidden road part's flat colour (Play, 11 Dec 2026:
-- the apron sat on the dust as a dark, hard-edged sheet)
function RR.ColorAt(at, radius)
	if not RR.Active then return nil end
	local r0, g0, b0, n = 0, 0, 0, 0
	for k = 0, 8 do
		local q = at
		if k > 0 then local a = k / 8 * math.pi * 2; q = at + Vector3.new(math.cos(a), 0, math.sin(a)) * radius end
		for _, r in roads do
			local d, _, lb = rectDist(r, q.X, q.Z)
			if d == 0 then
				local fj = TAPER
				for _, j in r.nb do fj = math.min(fj, (rectDist(roads[j], q.X, q.Z))) end
				local _, col = surfPoint(r, q.X, q.Z, lb, smooth(0, TAPER, fj))
				r0 += col.R; g0 += col.G; b0 += col.B; n += 1
				break
			end
		end
	end
	if n < 5 then return nil end
	return Color3.new(r0 / n, g0 / n, b0 / n)
end
function RR.Fill(h)
	if not h then return end
	for _, pc in h.Pieces do
		local i = table.find(pc.Holes, h)
		if i then table.remove(pc.Holes, i); if RR.Active then task.spawn(draw, pc) end end
	end
end

return RR
