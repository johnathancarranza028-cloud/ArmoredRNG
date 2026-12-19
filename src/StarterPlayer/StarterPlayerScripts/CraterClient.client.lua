--[[
	v2 (road and crater remodel step 2, Coder, 11 Dec 2026): sizes and depth come from the record (R, D: the
	server sizes them by calibre / bomb weight with Squads.CraterShape), the mesh from CraterMesh v2 (the front's
	palette, 6 shapes x Near/Far). Past FAR studs from the camera a crater swaps to its Far mesh. On terrain the
	ground is dug on this client (Terrain FillCylinder of air, put back when the crater goes) so the bowl is a real
	hole - before, the bowl was lowered into the terrain and the snow showed through its middle (the "white disc").
	On a road drawn by RoadRibbon, the ribbon gets a hole and the crater sits on the ribbon.
	(step 6, 11 Dec 2026) Craters made before the ribbon was up (the map's own craters arrive with the session, while
	the ribbon is still baking; or the ribbon was switched off and on) get their ribbon hole when it starts
	(RR.Changed "start") and lose it when it stops, and are set back on the surface (L.Lift). On an earth road the
	surface can lie below the road part's top, so the lift may be negative there.

	CraterClient — turns the server's crater records (Model "Crater" with R / V / Ground / Soil / Snow in this
	player's Junk folder) into smooth mesh craters (Squads.CraterMesh), sat on the ground under them and tilted
	to its slope. They punch open with the blast (a quick grow from a third of their size). If this device has
	never been able to make a crater mesh, a flat scorch stands in (no hole is cut for it).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local CM = require(SQ:WaitForChild("CraterMesh"))
local CS = require(SQ:WaitForChild("CraterShape"))
local FAR, NEAR = 160, 140         -- swap to the Far mesh past FAR studs, back inside NEAR
local RR                           -- Squads.RoadRibbon (loaded on first use; optional)
local function ribbon()
	if RR == nil then
		local m = SQ:FindFirstChild("RoadRibbon")
		RR = m and require(m) or false
	end
	return RR or nil
end
local Areas = workspace:WaitForChild("Areas")
local function areaOf(m)
	local a = m
	while a and a.Parent ~= Areas do a = a.Parent end
	return a
end
-- the map's own field colour: the crater's spoil fades into it (the meshes are baked with it at their edge)
local edgeCache = {}
local function edgeOf(area)
	if not area then return nil end
	if edgeCache[area] then return edgeCache[area] end
	local g = area:FindFirstChild("Ground")
	local b = g and g:FindFirstChild("Battlefield")
	if b and b:IsA("BasePart") then edgeCache[area] = b.Color end
	return edgeCache[area]
end
local player = Players.LocalPlayer
local MINE = "Junk_" .. player.UserId

local function piece(parent, size, cf, col, mat)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.CastShadow = false; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
-- the stand-in when this device has never made a crater mesh (CraterMesh reuses the nearest shape it has
-- made whenever it can): a flat scorch laid on the ground, no hole cut. Nested discs - scorched ground, thrown
-- soil, a burnt centre - with a ragged starburst of soil spray thrown out past them. Every layer's top sits a
-- clear 0.01 stud above the one below (no z-fighting), and nothing is heaped (the old ball-and-plank form read
-- as blobs).
local function fallback(m, at, R, ground, soil, snow, yaw, up)
	local burnt = Color3.fromRGB(20, 16, 13)
	local mat = snow and Enum.Material.Snow or Enum.Material.Ground
	local fwd = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
	fwd = (fwd - up * fwd:Dot(up)).Unit
	local base = CFrame.lookAt(at, at + fwd, up)
	local function disc(d, top, col)
		local p = piece(m, Vector3.new(0.02, d, d), base * CFrame.new(0, top - 0.01, 0) * CFrame.Angles(0, 0, math.rad(90)), col, mat)
		p.Shape = Enum.PartType.Cylinder
	end
	disc(R * 2.5, 0.02, ground:Lerp(Color3.fromRGB(30, 26, 22), snow and 0.35 or 0.45))
	disc(R * 1.85, 0.03, soil:Lerp(ground, snow and 0.25 or 0.35))
	-- the spray: flat tongues of soil thrown out unevenly (longer on the far side of the burst)
	local rng = Random.new(math.floor(yaw * 1000))
	local n = math.clamp(math.floor(R * 3 + 5), 7, 13)
	for k = 1, n do
		local a = (k + rng:NextNumber(-0.3, 0.3)) / n * math.pi * 2
		local len = R * rng:NextNumber(0.6, 1.3) * (1 + 0.35 * math.cos(a))
		local w = R * rng:NextNumber(0.16, 0.3)
		piece(m, Vector3.new(w, 0.02, len), base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.025, -(R * 0.8 + len / 2)),
			soil:Lerp(ground, rng:NextNumber(0.15, 0.45)), mat)
	end
	disc(R * 1.3, 0.04, soil:Lerp(burnt, 0.35))
	disc(R * 0.7, 0.05, burnt)
end
-- the ground under a crater - the map's Ground only (flying debris, clods and bodies right over the spot at the
-- moment it's dug must not fool it)
local GROUND_RP = RaycastParams.new(); GROUND_RP.FilterType = Enum.RaycastFilterType.Include
local function groundNormal(m, at)
	local area = m:FindFirstAncestorWhichIsA("Model") or m.Parent and m.Parent.Parent
	local g = area and area:FindFirstChild("Ground")
	local inc = { workspace.Terrain }
	if g then table.insert(inc, g) end
	GROUND_RP.FilterDescendantsInstances = inc
	local h = workspace:Raycast(at + Vector3.new(0, 1.5, 0), Vector3.new(0, -4, 0), GROUND_RP)
	if h and h.Normal.Y > 0.5 then return h.Position, h.Normal, h.Instance, h.Material end
	return at, Vector3.yAxis
end
-- dig the terrain under a bowl (this client only), keeping what was there to put back
local function digTerrain(at, up, R, D)
	local T = workspace.Terrain
	local rad = math.max(R * 0.92, 2.2)
	local depth = D + 0.6
	local ext = Vector3.new(rad + 4, 0, rad + 4)
	local region = Region3.new(at - ext - Vector3.new(0, depth + 4, 0), at + ext + Vector3.new(0, 4, 0)):ExpandToGrid(4)
	local ok, mats, occ = pcall(function() return T:ReadVoxels(region, 4) end)
	if not ok then return nil end
	local right = up:Cross(Vector3.zAxis)
	if right.Magnitude < 0.1 then right = up:Cross(Vector3.xAxis) end
	local ok2 = pcall(function() T:FillCylinder(CFrame.fromMatrix(at - up * (depth / 2 - 0.15), right.Unit, up), depth, rad, Enum.Material.Air) end)
	if not ok2 then return nil end
	-- (13 Dec 2026) Terrain is 4-stud voxels, and FillCylinder only changes voxels whose centres it covers: a field
	-- gun's crater (rad under about 2.9, D under 2) dug nothing, so the snow or grass surface lay over the bowl and
	-- showed through it as a flat white disc (Bulge snow fields). So also lower the surface under the bowl by hand:
	-- clear what lies above it and thin the voxel holding the surface, about 0.5 occupancy a stud of drop (measured on
	-- Bulge snow: occupancy 1 -> 0.8 -> 0.6 dropped the surface 0.4 a step). The bowl mesh covers the pit; the edge
	-- tapers out to rad + 1 (further, the apron's outer edge stood proud of the lowered snow). Put back by undig.
	pcall(function()
		local m2, o2 = T:ReadVoxels(region, 4)
		local minc = region.CFrame.Position - region.Size / 2
		local sz = m2.Size
		local any = false
		for i = 1, sz.X do
			for k = 1, sz.Z do
				local vx, vz = minc.X + (i - 0.5) * 4, minc.Z + (k - 0.5) * 4
				local d = math.sqrt((vx - at.X) ^ 2 + (vz - at.Z) ^ 2)
				if d <= rad + 1 then
					-- (Play check, 13 Dec 2026: under the bowl, 0.8 below its floor - the voxel surface rounds up between
					--  columns, and at 0.2 a grass disc showed through the floor of Okinawa's 1000 lb bowl; the mesh hides
					--  anything dug deeper)
					local need = d <= rad and D + 0.8 or (D + 0.2) * (1 - 0.5 * (d - rad))
					for j = sz.Y, 1, -1 do
						local o = o2[i][j][k]
						if o > 0 then
							if minc.Y + (j - 0.5) * 4 > at.Y - 0.5 then
								need -= o * 3.5; o2[i][j][k] = 0   -- (a thin top voxel: clearing it drops the surface a little)
							elseif d <= rad and 0.5 * need >= o - 0.15 and need - o * 3.5 > 0.3 then
								-- (Play check, 13 Dec 2026) deeper than this voxel can drop: clear it and thin the one
								-- below. A 1000 lb bowl on New Guinea, 2.8 deep, kept a grass floor 1.1 above its own,
								-- as only the surface voxel was thinned
								need -= o * 3.5; o2[i][j][k] = 0
							else
								o2[i][j][k] = math.max(0.15, o - 0.5 * math.max(need, 0))
								break
							end
							any = true
						end
					end
					any = true
				end
			end
		end
		if any then T:WriteVoxels(region, 4, m2, o2) end
	end)
	return { Region = region, M = mats, O = occ }
end
local function undig(d)
	if d then pcall(function() workspace.Terrain:WriteVoxels(d.Region, 4, d.M, d.O) end) end
end
-- the tint: MeshPart.Color multiplies the vertex colours, so a crater on darker ground than the map's fields is
-- shaded towards it (it can only darken a channel)
local function tint(ground, edge)
	if not (ground and edge) then return Color3.new(1, 1, 1) end
	local function ch(a, b) return math.clamp(a / math.max(b, 0.03), 0.35, 1) end
	return Color3.new(ch(ground.R, edge.R), ch(ground.G, edge.G), ch(ground.B, edge.B))
end

local GC = require(SQ:WaitForChild("GroundCut"))
local live = {}           -- crater model -> { At, R, Holes = { {slab, id} }, Mesh }
-- the flat ground under a crater: big slabs and the road / plaza overlays on them, their tops at the crater's level
local OP = OverlapParams.new(); OP.FilterType = Enum.RaycastFilterType.Exclude
local function slabsAt(m, at, half)
	OP.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("GroundCut") }
	local out = {}
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(at), Vector3.new(half * 2 + 0.2, 1.4, half * 2 + 0.2), OP) do
		if p.Anchored and GC.Flat(p) and p.Size.X >= 6 and p.Size.Z >= 6 and p.Size.Y <= 16 and p.Transparency < 1 then
			local top = p.Position.Y + p.Size.Y / 2
			if top > at.Y - 0.6 and top < at.Y + 0.35 and p:FindFirstAncestor("Ground") then table.insert(out, p) end
		end
	end
	return out
end
local function remove(m)
	local L = live[m]
	if not L then return end
	live[m] = nil
	for _, h in L.Holes do GC.Fill(h[1], h[2]) end
	if L.Mesh then L.Mesh:Destroy() end
	if L.FarMesh then L.FarMesh:Destroy() end
	if L.Water then L.Water:Destroy() end
	if L.Dug then undig(L.Dug) end
	if L.RibbonHole and ribbon() then pcall(RR.Fill, L.RibbonHole) end
end
local seq = 0
local build
-- (14 Dec 2026) a crater taken out of the world without being destroyed - SessionView puts another battle's Junk
-- folder in ReplicatedStorage, the front's whole area goes to OtherFronts - lost its mesh with it but kept its cut:
-- the slab hole (outside the folder, on the map's Ground) stayed open and grey, and the terrain stayed dug. So the
-- record is watched once: out of the world, the crater goes (holes filled, terrain put back); back in, it is
-- made again
local hooked = {}
local function hookRecord(m)
	if hooked[m] then return end
	hooked[m] = true
	m.Destroying:Connect(function() hooked[m] = nil; remove(m) end)
	m.AncestryChanged:Connect(function()
		if not m.Parent then hooked[m] = nil; remove(m)
		elseif not m:IsDescendantOf(workspace) then remove(m)
		elseif not live[m] then task.spawn(build, m) end
	end)
end

function build(m)
	if live[m] or not m:GetAttribute("V") then return end
	local at0 = m.PrimaryPart or m:FindFirstChild("At")
	if not at0 then return end
	hookRecord(m)
	if not m:IsDescendantOf(workspace) then return end
	local R = m:GetAttribute("R") or 2
	-- (a record from before v2 has no depth: the old bowl was 0.4 R deep)
	local D = m:GetAttribute("D") or R * 0.45
	local ground = m:GetAttribute("Ground") or Color3.fromRGB(110, 100, 80)
	local soil = m:GetAttribute("Soil") or Color3.fromRGB(78, 62, 46)
	local snow = m:GetAttribute("Snow") == true
	local yaw = m:GetAttribute("Yaw") or 0
	local at, n, hitInst, hitMat = groundNormal(m, at0.Position)
	-- (Play check, 13 Dec 2026) With streaming, a crater's record can arrive before the ground under it: no hit,
	-- so it was laid level and undug - on Leyte's hillside a flat disc half sunk in a 29-degree slope. Wait for the
	-- ground (up to 5 s) before laying it. Also when what it hits lies well below the server's point (which is on
	-- the top surface): Okinawa has a slab buried 1.6 under a grass mound, and a crater that came before the
	-- mound's terrain was laid and cut on that slab, then buried by the mound when it streamed in
	for _ = 1, 10 do
		if hitInst and at0.Position.Y - at.Y < 0.6 then break end
		task.wait(0.5)
		if live[m] or not m.Parent then return end
		at, n, hitInst, hitMat = groundNormal(m, at0.Position)
	end
	local onTerrain = hitInst == workspace.Terrain
	if onTerrain and hitMat then
		local ok, col = pcall(function() return workspace.Terrain:GetMaterialColor(hitMat) end)
		if ok and col then ground = col end
		snow = hitMat == Enum.Material.Snow or hitMat == Enum.Material.Glacier
	end
	-- on a road drawn by the ribbon the player sees the ribbon, not the hidden part: fade into its colour
	-- (crater look pass, 11 Dec 2026: tarmac too - on Normandy the apron faded to the hidden part's brown and ended
	--  in a brown outline on the grey asphalt)
	local surfMat = onTerrain and hitMat or (hitInst and hitInst:IsA("BasePart") and hitInst.Material) or nil
	if not onTerrain and hitInst and hitInst:GetAttribute("RibbonHidden") then
		local rr = ribbon()
		local ok, col = pcall(function() return rr and rr.ColorAt and rr.ColorAt(at, math.min(R * 1.2, 3)) end)
		if ok and col then
			ground = col
			surfMat = rr.Style == "Earth" and Enum.Material.Ground or Enum.Material.Asphalt
		end
	end
	local area = areaOf(m)
	-- (the palette key: the record's Front, the player's own front when it has a palette - UKAlamein on the Tunisia
	--  map, 13 Dec 2026 - else the map's name; the edge colour stays the map's)
	local front = m:GetAttribute("Front") or (area and area.Name)
	local field = edgeOf(area)
	local edge = field or ground
	-- (on a road, a plaza or anything far from the field's colour, the mesh's outer edge fades to that ground
	--  instead: tinting a field-edged mesh towards a road's dust turned it pink, seen 11 Dec 2026. Rounded, so
	--  a map's few road colours make a few mesh sets, not one per crater)
	-- (and whenever the tint would cut one channel much more than the others: Kursk's road dust (122,100,70) is
	--  only 0.149 from its field (116,132,70) but the tint was (1, 0.76, 1) - a pink-violet bowl, Play 11 Dec 2026)
	local t0 = field and tint(ground, field)
	local skew = t0 and (math.max(t0.R, t0.G, t0.B) - math.min(t0.R, t0.G, t0.B)) or 0
	if field and (skew > 0.1 or math.abs(ground.R - field.R) + math.abs(ground.G - field.G) + math.abs(ground.B - field.B) > 0.15) then
		local function q(x) return math.floor(x * 32 + 0.5) / 32 end
		edge = Color3.new(q(ground.R), q(ground.G), q(ground.B))
	end
	-- a big new crater swallows the older, smaller ones it lands on
	for o, L in live do
		if (L.At - at).Magnitude < R * 0.9 and L.R <= R * 1.05 then remove(o) end
	end
	if live[m] or not m:IsDescendantOf(workspace) then return end
	local L = { At = at, R = R, Holes = {} }
	live[m] = L
	-- the mesh first (it may take a moment to make): no hole is cut for a crater that has no mesh to fill it
	local variant = m:GetAttribute("V")
	-- (crater look pass) Deep: a bomb crater shows the subsoil; Tight: the ground is another material than the
	-- crater's own (grass, tarmac), so its fade into the ground's colour stays at the edge's finger tips
	local ownPal = CS.PaletteFor(front)
	local own = ownPal.Mat and Enum.Material[ownPal.Mat] or (ownPal.Snow and Enum.Material.Snow or Enum.Material.Ground)
	local opts = { Deep = R >= (CS.DEEP_R or 2.4), Tight = surfMat ~= nil and surfMat ~= own and surfMat ~= Enum.Material.Mud }
	local mp, cy = CM.Get(variant, "Near", front, edge, opts)
	if live[m] ~= L then if mp then mp:Destroy() end return end
	if not mp then
		local f = Instance.new("Model"); f.Name = "CraterParts"; f.Parent = m
		fallback(f, at, R, ground, soil, snow, yaw, n.Unit)
		L.Mesh = f
		return
	end
	mp.Color = tint(ground, edge)
	local up = n.Unit
	-- dig: cut the ground away over the bowl - slabs on flat ground (GroundCut), terrain with air
	local half = CM.HOLE * R
	local dug = false
	local lift = 0
	if n.Y > 0.995 and not onTerrain then
		for _, slab in slabsAt(m, at, half) do
			local id = GC.Hole(slab, at, half)
			if id then table.insert(L.Holes, { slab, id }); dug = true end
		end
		-- terrain lying under the slab, inside the bowl's depth, is dug too (crater look pass, 11 Dec 2026: Kursk's
		-- fields have a terrain sheet of LeafyGrass about 0.4-0.6 under the slab and stubble patches; a 250 kg bowl,
		-- 3.6 deep, cut the slabs but not the terrain, so a green disc of grass filled it half way down)
		if dug then
			local TP = RaycastParams.new(); TP.FilterType = Enum.RaycastFilterType.Include
			TP.FilterDescendantsInstances = { workspace.Terrain }
			local th = workspace:Raycast(at + Vector3.new(0, 0.1, 0), Vector3.new(0, -(D + 0.2), 0), TP)   -- (only terrain the bowl would show)
			if th then L.Dug = digTerrain(at, up, R, D) end
		end
		-- a road drawn as a ribbon: hole in the ribbon too, and the crater sits on its surface
		local rr = ribbon()
		if dug and rr and rr.Active then
			local ok, hole, h = pcall(rr.Hole, at, R * 1.25)
			if ok and hole then L.RibbonHole = hole; lift = h or 0 end
		end
	elseif onTerrain then
		L.Dug = digTerrain(at, up, R, D)
		dug = L.Dug ~= nil
		-- (Play check, 13 Dec 2026) Terrain is 4-stud voxels: on a slope or a mound the thinned surface hardly
		-- drops (Leyte's hillside 105 mm crater: 0.07 of 0.61), so the grass lay over the bowl and only its lip
		-- showed, a dark ring round a green disc. Look again: if the ground still covers the bowl, put it back
		-- and lay the shallow crater on top, as on a sloping part
		if dug then
			task.wait()
			if live[m] ~= L then mp:Destroy() return end
			local TP = RaycastParams.new(); TP.FilterType = Enum.RaycastFilterType.Include
			TP.FilterDescendantsInstances = { workspace.Terrain }
			local th = workspace:Raycast(at + up * 0.4, -up * (D + 0.4), TP)
			local got = th and -(th.Position - at):Dot(up)
			if got and got < 0.5 * D then
				undig(L.Dug); L.Dug = nil; dug = false
			elseif got and got < D - 0.1 then
				-- (a small crater: the voxels reach part way, and a disc of ground showed in its floor (Luzon,
				--  Iwo Jima, Okinawa field craters, 0.3-0.5 short). Lay the bowl as deep as the ground went)
				D = got - 0.1
			end
		end
		-- (Play check, 13 Dec 2026) a ground slab buried under the terrain, inside the bowl's depth, showed
		-- through its floor as a green disc (Okinawa: a slab 1.6 under a mound): cut it too
		if dug then
			OP.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("GroundCut") }
			for _, p in workspace:GetPartBoundsInBox(CFrame.new(at - Vector3.new(0, D / 2, 0)), Vector3.new(half * 2 + 0.2, D, half * 2 + 0.2), OP) do
				local top = p.Position.Y + p.Size.Y / 2
				if p.Anchored and GC.Flat(p) and p.Size.X >= 6 and p.Size.Z >= 6 and p.Size.Y <= 16 and p.Transparency < 1
					and top > at.Y - D and top < at.Y - 0.3 and p:FindFirstAncestor("Ground") then
					local id = GC.Hole(p, at, half)
					if id then table.insert(L.Holes, { p, id }) end
				end
			end
		end
	end
	local ys = D / CM.MESH_D
	local unit = mp.Size
	-- not dug (a sloping part): a shallow crater laid on top, its floor on the ground
	if not dug then
		ys = math.min(D, 0.15 * R) / CM.MESH_D
		lift = -(cy * ys - unit.Y * ys / 2)
	end
	seq += 1
	local jitter = 0.006 + (seq % 4) * 0.003      -- (overlapping aprons never share a height)
	local xdir = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	xdir = xdir - up * xdir:Dot(up)
	if xdir.Magnitude < 0.05 then xdir = up:Cross(Vector3.zAxis) end
	local base = CFrame.fromMatrix(at, xdir.Unit, up)
	L.Base, L.Ys, L.Lift, L.Jit, L.Front, L.Edge, L.V, L.Tint, L.Opts = base, ys, lift, jitter, front, edge, variant, mp.Color, opts
	-- (a mesh baked to content keeps its EditableMesh origin as the part's origin - it is NOT re-centred on its
	--  bounding box, measured 11 Dec 2026 - so the crater's ground point, unit (0, 0, 0), sits at the part's
	--  CFrame. Placing it by the box centre sank every content crater by its centre's depth, 0.2-0.4 studs on
	--  a 150 mm shell: the field covered the rim and the square cut showed. pcy is kept for the not-dug lift.)
	local function placeMesh(part, pcy, s)
		local u = part:GetAttribute("U") or part.Size
		if not part:GetAttribute("U") then part:SetAttribute("U", u) end
		part.Size = Vector3.new(u.X * R, u.Y * ys, u.Z * R) * s
		part.CFrame = base * CFrame.new(0, L.Lift * s + jitter, 0)
	end
	L.PlaceMesh = placeMesh
	L.CY = cy
	local function place(s) placeMesh(mp, cy, s) end
	place(0.3)
	mp.Parent = m
	L.Mesh = mp
	-- (Tarawa, 13 Dec 2026) a crater dug down to the water table holds seawater: on a front whose palette has Water,
	-- a crater at its depth cap (WaterAt, CraterShape CoralSand DMax) gets one flat, still disc 0.35 up from the floor,
	-- as wide as the bowl is at that height (from CS.profile, the mesh's own shape; 0.96 of it so the wall closes
	-- over its edge). One part, no collision or queries; it goes with the crater
	local pal = CS.PaletteFor(front)
	if dug and pal.Water and D >= (pal.WaterAt or math.huge) - 0.01 then
		local lvl = 0.35
		local rw = 0.05
		while rw < 1 and CS.profile(rw) * D < -D + lvl do rw += 0.01 end
		local w = piece(m, Vector3.new(0.04, rw * R * 1.92, rw * R * 1.92), base * CFrame.new(0, L.Lift - D + lvl + jitter, 0) * CFrame.Angles(0, 0, math.rad(90)), pal.Water, Enum.Material.SmoothPlastic)
		w.Name = "CraterWater"; w.Shape = Enum.PartType.Cylinder; w.Reflectance = 0.06; w.Transparency = 0.05   -- (Glass showed the sky: a bright blue pool)
		w.Parent = nil
		L.Water = w
		task.delay(0.35, function() if live[m] == L then w.Parent = m end end)
	end
	-- the blast punches it open
	local t0 = os.clock()
	local con
	con = RunService.RenderStepped:Connect(function()
		local t = math.min(1, (os.clock() - t0) / 0.3)
		place(0.3 + 0.7 * (1 - (1 - t) ^ 3))
		-- (Play check, 13 Dec 2026: swapped out for the Far mesh mid-animation, the Near mesh used to stop at its
		--  half-grown size and come back that way - a crater half the size of its ground cut, the cut's square corners
		--  showing round it and the water disc hidden under the shallow bowl. Unparented now: finish at full size)
		if not mp.Parent then place(1) end
		if t >= 1 or not mp.Parent then con:Disconnect() end
	end)
end

-- Near / Far: a few times a second, swap each crater's mesh by its distance from the camera
task.spawn(function()
	while true do
		task.wait(0.4)
		local cam = workspace.CurrentCamera
		if cam then
			local cp = cam.CFrame.Position
			for m, L in live do
				if L.PlaceMesh and L.Mesh and L.Mesh:IsA("MeshPart") then
					local d = (L.At - cp).Magnitude
					if d > FAR and not L.IsFar then
						L.IsFar = true
						if not L.FarMesh and not L.FarPending then
							L.FarPending = true
							task.spawn(function()
								local fm, fcy = CM.Get(L.V, "Far", L.Front, L.Edge, L.Opts)
								L.FarPending = nil
								if not fm then return end
								if live[m] ~= L then fm:Destroy() return end
								fm.Color = L.Tint
								L.PlaceMesh(fm, fcy, 1)
								L.FarMesh = fm
								if L.IsFar then fm.Parent = m; L.Mesh.Parent = nil end
							end)
						elseif L.FarMesh then
							L.FarMesh.Parent = m; L.Mesh.Parent = nil
						end
					elseif d < NEAR and L.IsFar then
						L.IsFar = false
						L.PlaceMesh(L.Mesh, L.CY, 1)   -- (always back at full size)
						L.Mesh.Parent = m
						if L.FarMesh then L.FarMesh.Parent = nil end
					end
				end
			end
		end
	end
end)

-- the ribbon came up after these craters were made (or went away): hole it / forget the hole, and re-seat them
task.spawn(function()
	local rr = ribbon()
	if not (rr and rr.Changed) then return end
	rr.Changed.Event:Connect(function(what)
		-- (an earth ribbon: a crater already on one of its roads is made again, so its apron takes the ribbon's
		--  colour and it gets its hole and seat the usual way; these are the map's few road craters at join)
		-- (crater look pass: tarmac ribbons too, as their aprons now take the ribbon's colour as well)
		if what == "start" and rr.ColorAt then
			local redo = {}
			for m, L in live do
				if L.PlaceMesh and #L.Holes > 0 and not L.RibbonHole and rr.ColorAt(L.At, 0.5) then table.insert(redo, m) end
			end
			for _, m in redo do remove(m); task.spawn(build, m) end
		end
		for m, L in live do
			if L.PlaceMesh and #L.Holes > 0 then
				local was = L.Lift
				if what == "start" and not L.RibbonHole then
					local ok, hole, h = pcall(rr.Hole, L.At, L.R * 1.25)
					if ok and hole then L.RibbonHole = hole; L.Lift = h or 0 end
				elseif what == "stop" and L.RibbonHole then
					L.RibbonHole = nil; L.Lift = 0
				end
				if L.Lift ~= was then
					if L.Mesh and L.Mesh:IsA("MeshPart") then L.PlaceMesh(L.Mesh, L.CY, 1) end
					if L.FarMesh then L.PlaceMesh(L.FarMesh, nil, 1) end
				end
			end
		end
	end)
end)

local watched = setmetatable({}, { __mode = "k" })
local function watch(f)
	if watched[f] then return end
	watched[f] = true
	for _, m in f:GetChildren() do if m.Name == "Crater" then task.spawn(build, m) end end
	f.ChildAdded:Connect(function(m)
		if m.Name ~= "Crater" then return end
		-- (the record's parts stream in with it)
		task.defer(function() if not m.PrimaryPart then m:GetPropertyChangedSignal("PrimaryPart"):Wait() end build(m) end)
	end)
end
-- this player's battle junk folder: Junk_<id>, renamed to plain "Junk" by SessionView (other players' are
-- taken out of the world, so any Junk folder still in it is ours)
local function mine(c) return c:IsA("Folder") and (c.Name == MINE or c.Name == "Junk") end
local function scan(a)
	for _, c in a:GetChildren() do if mine(c) then watch(c) end end
	a.ChildAdded:Connect(function(c)
		if mine(c) then watch(c) return end
		if c:IsA("Folder") and c.Name:sub(1, 5) == "Junk_" then
			c:GetPropertyChangedSignal("Name"):Connect(function() if mine(c) then watch(c) end end)
		end
	end)
end
local areas = workspace:WaitForChild("Areas")
for _, a in areas:GetChildren() do scan(a) end
areas.ChildAdded:Connect(scan)
scan(workspace)
