--[[
	DamageFX — what a damaged tank looks like while it waits for a repair (any tank: yours, others', enemies).
	Driven by the server's module attributes on the tank model (Combat/Modules): Mod_Track (+ TrackSide L/R),
	Mod_Engine, Mod_Barrel. Everything here is local and goes away the moment the repair finishes.
	  Track  : that side's track is thrown — the run of links lies spilled on the ground off the front of the
	           tank, the track mesh on that side is gone, leaving the bare road wheels
	  Engine : thick black smoke pouring off the engine deck at the back
	  Barrel : the muzzle is burst open — the end of the barrel peeled back in split petals, still smoking
]]
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local squads = workspace:WaitForChild("Squads")
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local fx = Instance.new("Folder"); fx.Name = "DamageFX"; fx.Parent = workspace
local state = {}   -- model -> { Track = {...}, Engine = emitter, Barrel = {...} }

local function rng(a, b) return a + math.random() * (b - a) end
local function part(props)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in props do p[k] = v end
	p.Parent = fx
	return p
end
local function hullInfo(m)
	local root = m:FindFirstChild("Root")
	if not root then return end
	local tracks = {}
	for _, t in m:GetChildren() do if t.Name == "Track" and t:IsA("BasePart") then table.insert(tracks, t) end end
	local _, size = m:GetBoundingBox()
	return root, tracks, size
end

-- ---------- thrown track ----------
-- The broken side's track is rebuilt as a chain of links shaped exactly like it (round the tank's own wheels, in
-- the tank's own track texture); the real mesh on that side is hidden behind it. Then it parts at the end the
-- shell struck: sparks and a crack of steel, the hull jolts toward the dead side, and the run peels off over the
-- sprocket / idler and unrolls link by link onto the ground, leaving bare road wheels. On repair it rolls back up.
local TRACK_TEX = "rbxassetid://9338531259"
-- the same modelled links TankFX runs (ReplicatedStorage.Squads.TrackLinkMeshes), picked the same way: the
-- template's TrackStyle, else its suspension's family
local LinkMeshes = game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("TrackLinkMeshes", 10)
local STYLE = { Christie = "T34", Interleaved = "Twin", VVSS = "Rubber", HVSS = "Rubber" }
local MESH_SET = { T34 = { "T34A", "T34B" }, Twin = { "Twin" }, Rubber = { "Rubber" }, Plate = { "Plate" },
	Butterfly = { "ButterflyPad" }, Cleat = { "Cleat" } }
local function meshLink(m, k, W, T, P)
	if not LinkMeshes then return nil end
	local style = m:GetAttribute("TrackStyle") or STYLE[m:GetAttribute("Susp") or ""] or "Plate"
	local set = MESH_SET[style]
	local src = set and LinkMeshes:FindFirstChild(set[(k - 1) % #set + 1])
	if not src then return nil end
	local k3 = math.min(T / 0.16, P * 2.2)
	if style == "Butterfly" then k3 = P * 0.9 end
	local q = src:Clone()
	q.Name = "Link"; q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.CastShadow = true
	q.Size = Vector3.new(W * src:GetAttribute("NX"), k3 * src:GetAttribute("NY"), P * src:GetAttribute("NZ"))
	q.Material = Enum.Material.Metal
	q.Color = style == "Rubber" and Color3.fromRGB(34, 33, 32) or (style == "Butterfly" and Color3.fromRGB(84, 76, 66) or Color3.fromRGB(52, 49, 45))
	q.Parent = fx
	return q, CFrame.new(0, k3 * src:GetAttribute("CY"), 0)
end
local CLANG = { "rbxassetid://133529119213142", "rbxassetid://9118168612", "rbxassetid://9118168962" }
local function sideOutline(m, root, tr, sx, size)
	local rc = root.CFrame
	-- the recorded shape of this model's own track (TrackProfile), when it has one
	if tr and tr:GetAttribute("ProfTop") then
		local T, B = {}, {}
		for _, v in tr:GetAttribute("ProfTop"):split(",") do table.insert(T, tonumber(v)) end
		for _, v in tr:GetAttribute("ProfBot"):split(",") do table.insert(B, tonumber(v)) end
		local z0, st = tr:GetAttribute("ProfZ0"), tr:GetAttribute("ProfStep")
		local width = math.max(tr:GetAttribute("ProfW") * 0.94, 0.4)
		local THK = math.clamp(width * 0.15, 0.1, 0.16)
		local pts = {}
		for k = 1, #T, 2 do
			local t, b = T[k] - THK / 2, B[k] + THK / 2
			if t < b then b = (t + b) / 2 end
			table.insert(pts, Vector2.new(z0 + (k - 1) * st, b))
		end
		local k = #T - ((#T - 1) % 2)
		while k >= 1 do
			local t, b = T[k] - THK / 2, B[k] + THK / 2
			if t < b then t = (t + b) / 2 end
			table.insert(pts, Vector2.new(z0 + (k - 1) * st, t)); k -= 2
		end
		local poly = {}
		for _, p in pts do if #poly == 0 or (p - poly[#poly]).Magnitude > 0.01 then table.insert(poly, p) end end
		if #poly >= 4 then
			local cum, P = { 0 }, 0
			for q = 1, #poly do P += (poly[q % #poly + 1] - poly[q]).Magnitude; cum[q + 1] = P end
			local lowY = math.huge
			for _, p in poly do lowY = math.min(lowY, p.Y) end
			return { X = tr:GetAttribute("ProfX"), W = width, Thk = THK, Poly = poly, Cum = cum, P = P, LowY = lowY }
		end
	end
	local circ, xs, n = {}, 0, 0
	for _, mo in m:GetDescendants() do
		if mo:IsA("Motor6D") and mo.Name == "WheelMotor" and mo.Part1 then
			local c = rc:PointToObjectSpace(mo.Part1.Position)
			if math.sign(c.X) == sx then
				local r = mo:GetAttribute("R") or 0.5
				if not tr or math.abs(c.Z - rc:PointToObjectSpace(tr.Position).Z) <= tr.Size.Z / 2 + 0.25 then
					table.insert(circ, { c.Z, c.Y, r }); xs += c.X; n += 1
				end
			end
		end
	end
	local box = tr and { rc:PointToObjectSpace(tr.Position), tr.Size }
	local zmin, zmax = math.huge, -math.huge
	for _, c in circ do zmin = math.min(zmin, c[1] - c[3]); zmax = math.max(zmax, c[1] + c[3]) end
	if box and (#circ < 2 or (zmax - zmin) < box[2].Z * 0.75) then
		local r = box[2].Y * 0.45
		table.insert(circ, { box[1].Z - box[2].Z / 2 + r, box[1].Y - box[2].Y / 2 + r, r })
		table.insert(circ, { box[1].Z + box[2].Z / 2 - r, box[1].Y - box[2].Y / 2 + r, r })
		table.insert(circ, { box[1].Z, box[1].Y - box[2].Y / 2 + r, r })
	end
	if #circ < 2 then return nil end
	local cx = box and box[1].X or (n > 0 and xs / n or sx * size.X * 0.4)
	local width = box and math.max(box[2].X * 0.88, 0.45) or 0.6
	local THK = math.clamp(width * 0.15, 0.1, 0.16)
	local pts = {}
	for _, c in circ do
		for k = 0, 19 do
			local a3 = k / 20 * math.pi * 2
			table.insert(pts, Vector2.new(c[1] + math.cos(a3) * (c[3] + THK / 2), c[2] + math.sin(a3) * (c[3] + THK / 2)))
		end
	end
	if box then
		local z0, z1 = box[1].Z - box[2].Z / 2 + THK / 2, box[1].Z + box[2].Z / 2 - THK / 2
		local y0, y1 = box[1].Y - box[2].Y / 2 + THK / 2, box[1].Y + box[2].Y / 2 - THK / 2
		for i, p in pts do pts[i] = Vector2.new(math.clamp(p.X, z0, z1), math.clamp(p.Y, y0, y1)) end
	end
	-- convex hull (monotone chain)
	table.sort(pts, function(p, q) return p.X < q.X or (p.X == q.X and p.Y < q.Y) end)
	local function cross(o, a2, b2) return (a2.X - o.X) * (b2.Y - o.Y) - (a2.Y - o.Y) * (b2.X - o.X) end
	local lo, up = {}, {}
	for _, p in pts do while #lo >= 2 and cross(lo[#lo - 1], lo[#lo], p) <= 0 do table.remove(lo) end; table.insert(lo, p) end
	for i = #pts, 1, -1 do local p = pts[i]; while #up >= 2 and cross(up[#up - 1], up[#up], p) <= 0 do table.remove(up) end; table.insert(up, p) end
	table.remove(lo); table.remove(up)
	for _, p in up do table.insert(lo, p) end
	local poly = lo
	-- orient: the bottom run moves toward +Z (rear) as the parameter grows
	local lowI, lowY = 1, math.huge
	for i, p in poly do if p.Y < lowY then lowY, lowI = p.Y, i end end
	if poly[lowI % #poly + 1].X < poly[lowI].X then
		local rev = {}; for i = #poly, 1, -1 do table.insert(rev, poly[i]) end; poly = rev
	end
	local cum, P = { 0 }, 0
	for i = 1, #poly do P += (poly[i % #poly + 1] - poly[i]).Magnitude; cum[i + 1] = P end
	return { X = cx, W = width, Thk = THK, Poly = poly, Cum = cum, P = P, LowY = lowY }
end
local function along(o, s)
	s = s % o.P
	for i = 1, #o.Poly do
		if s < o.Cum[i + 1] then
			local p, q = o.Poly[i], o.Poly[i % #o.Poly + 1]
			local seg = o.Cum[i + 1] - o.Cum[i]
			return p:Lerp(q, seg > 0 and (s - o.Cum[i]) / seg or 0), (q - p).Unit
		end
	end
	return o.Poly[1], (o.Poly[2] - o.Poly[1]).Unit
end
local function linkCF(o, rc, s)
	local pt, d = along(o, s)
	local p = Vector3.new(o.X, pt.Y, pt.X)
	return rc * CFrame.lookAt(p, p + Vector3.new(0, d.Y, d.X), Vector3.new(0, -d.X, d.Y))
end
local function snapSound(pos)
	local a = part({ Size = Vector3.one * 0.1, Transparency = 1, CFrame = CFrame.new(pos) })
	for i, id in CLANG do
		local snd = Instance.new("Sound"); snd.SoundId = id; snd.Volume = i == 1 and 1.2 or 0.7
		snd.PlaybackSpeed = (i == 1 and 0.75 or 0.9) + math.random() * 0.1
		snd.RollOffMode = Enum.RollOffMode.Linear; snd.RollOffMinDistance = 10; snd.RollOffMaxDistance = 220
		snd.Parent = a; snd:Play()
	end
	Debris:AddItem(a, 4)
end
local function breakTrack(m, side, endHit)
	local root, tracks, size = hullInfo(m)
	if not root then return end
	local sx = side == "L" and -1 or 1
	local rc = root.CFrame
	local tr
	for _, t in tracks do if math.sign(rc:PointToObjectSpace(t.Position).X) == sx then tr = t end end
	local o = sideOutline(m, root, tr, sx, size)
	if not o then return end
	-- hide the real track on that side (whatever it's called): long, narrow, low parts lying in the run, not wheels
	local wheels = {}
	for _, mo in m:GetDescendants() do if mo:IsA("Motor6D") and mo.Name == "WheelMotor" and mo.Part1 then wheels[mo.Part1] = true end end
	local hidden, tex = {}, nil
	local count, mainTex, mainN = {}, nil, 0
	for _, p in m:GetDescendants() do
		if p:IsA("MeshPart") then
			local sa = p:FindFirstChildOfClass("SurfaceAppearance")
			local id = (p:GetAttribute("Tex")) or (p.TextureID ~= "" and p.TextureID) or nil
			if id then count[id] = (count[id] or 0) + 1; if count[id] > mainN then mainN, mainTex = count[id], id end end
		end
	end
	local tagged, wide = {}, {}
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("TrackMesh") and not wheels[p] and not p:FindFirstAncestor("TrackLinks") then
			local c = rc:PointToObjectSpace(p.Position)
			local R = rc:ToObjectSpace(p.CFrame).Rotation
			local ex = math.abs(R.RightVector.X) * p.Size.X + math.abs(R.UpVector.X) * p.Size.Y + math.abs(R.LookVector.X) * p.Size.Z
			local ez = math.abs(R.RightVector.Z) * p.Size.X + math.abs(R.UpVector.Z) * p.Size.Y + math.abs(R.LookVector.Z) * p.Size.Z
			-- (a mesh spanning the whole hull holds BOTH tracks - or the road wheels: never hide it as "this side")
			if ex >= o.W * 4 then table.insert(wide, { P = p, Z = ez })
			elseif c.X - ex / 2 <= o.X + o.W / 2 and c.X + ex / 2 >= o.X - o.W / 2 then table.insert(tagged, p) end
		end
	end
	-- one-piece running gear: only the longest wide mesh is the track (the shorter ones inside it are the road
	-- wheels and bogies, and they stay). Hiding it takes the good side's track too, so that side is rebuilt as a
	-- chain of links below.
	local rebuildOther = false
	if #tagged == 0 and #wide > 0 then
		table.sort(wide, function(a, b) return a.Z > b.Z end)
		table.insert(tagged, wide[1].P)
		rebuildOther = true
	end
	for _, p in tagged do
		p.LocalTransparencyModifier = 1; table.insert(hidden, p)
		local id = p:GetAttribute("Tex") or (p:IsA("MeshPart") and p.TextureID ~= "" and p.TextureID) or nil
		if id and not tex then tex = id end
	end
	for _, p in (#tagged > 0 and {} or m:GetDescendants()) do
		if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "Track" and not wheels[p] and p ~= root and not p:FindFirstAncestor("TrackLinks") then
			local c = rc:PointToObjectSpace(p.Position)
			local R = rc:ToObjectSpace(p.CFrame).Rotation
			local sz = p.Size
			local ex = math.abs(R.RightVector.X) * sz.X + math.abs(R.UpVector.X) * sz.Y + math.abs(R.LookVector.X) * sz.Z
			local ez = math.abs(R.RightVector.Z) * sz.X + math.abs(R.UpVector.Z) * sz.Y + math.abs(R.LookVector.Z) * sz.Z
			local ey = math.abs(R.RightVector.Y) * sz.X + math.abs(R.UpVector.Y) * sz.Y + math.abs(R.LookVector.Y) * sz.Z
			local named = p.Name:lower():find("track") ~= nil
			if (named and math.sign(c.X) == sx and math.abs(c.X) > size.X * 0.2)
				or (math.abs(c.X - o.X) < o.W and ex < o.W * 1.8 and ez > o.P * 0.3 and c.Y - ey / 2 < o.LowY + 0.5) then
				p.LocalTransparencyModifier = 1; table.insert(hidden, p)
				if p:IsA("MeshPart") and not tex then
					local sa = p:FindFirstChildOfClass("SurfaceAppearance")
					local id = (p:GetAttribute("Tex")) or (p.TextureID ~= "" and p.TextureID) or nil
					if id and (id ~= mainTex or named) then tex = id end
				end
			end
		end
	end
	tex = tex or TRACK_TEX
	-- the links: the tank's own modelled links when there are meshes for it (fine pitch, like the running track),
	-- else few, coarse plates
	local useMesh = LinkMeshes ~= nil and #LinkMeshes:GetChildren() > 0
	local pitch = useMesh and math.clamp(o.W * 0.24, 0.14, 0.26) or math.clamp(o.W * 0.5, 0.3, 0.55)
	if useMesh and m:GetAttribute("TrackStyle") == "Butterfly" then pitch = math.clamp(o.W * 0.6, 0.26, 0.36) end
	local n = math.max(12, math.floor(o.P / pitch)); pitch = o.P / n
	local links = {}
	local made = {}
	local steel = Color3.fromRGB(78, 72, 64)
	for k = 1, n do
		local s0 = (k - 1) * pitch
		local cf = linkCF(o, rc, s0)
		local ml, moff = nil, nil
		if useMesh then ml, moff = meshLink(m, k, o.W, o.Thk, pitch) end
		if ml then
			ml.CFrame = cf * moff
			table.insert(links, { L = ml, Off = moff, S = s0, Home = cf, HomeL = rc:ToObjectSpace(cf) })
			table.insert(made, ml)
		else
			local l = part({ Name = "Link", Size = Vector3.new(o.W, o.Thk, pitch * 0.92), CFrame = cf, Color = steel, Material = Enum.Material.SmoothPlastic })
			l.CastShadow = false
			for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
				local t = Instance.new("Texture"); t.Texture = tex; t.Face = face
				t.StudsPerTileU = o.W; t.StudsPerTileV = pitch * 4; t.OffsetStudsV = ((k - 1) % 4) * pitch
				t.Color3 = Color3.fromRGB(235, 228, 218); t.Parent = l
			end
			local g = part({ Name = "Cleat", Size = Vector3.new(o.W * 0.94, o.Thk * 0.6, pitch * 0.3), CFrame = cf * CFrame.new(0, o.Thk * 0.62, 0), Color = Color3.fromRGB(40, 38, 35), Material = Enum.Material.Metal })
			g.CastShadow = false
			table.insert(links, { L = l, G = g, S = s0, Home = cf, HomeL = rc:ToObjectSpace(cf) })
			table.insert(made, l); table.insert(made, g)
		end
	end
	-- where it parts: the bottom of the front run (F) or the rear (R)
	local front = (endHit or (math.random() < 0.6 and "F" or "R")) == "F"
	local bestS, bestZ = 0, front and math.huge or -math.huge
	for k = 0, 199 do
		local s0 = o.P * k / 200
		local pt = along(o, s0)
		if pt.Y < o.LowY + 0.12 and ((front and pt.X < bestZ) or (not front and pt.X > bestZ)) then bestZ, bestS = pt.X, s0 end
	end
	local bp = along(o, bestS)
	local breakW = rc:PointToWorldSpace(Vector3.new(o.X, bp.Y, bp.X))
	local outDir = rc:VectorToWorldSpace(Vector3.new(0, 0, front and -1 or 1))
	local sideDir = rc:VectorToWorldSpace(Vector3.new(sx, 0, 0))
	-- the bottom run (lying under the wheels) stays; the rest peels off over the end and lays out on the ground
	local bottomLen = 0
	for k = 0, 199 do local pt = along(o, o.P * k / 200); if pt.Y < o.LowY + 0.12 then bottomLen += o.P / 200 end end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = { squads, fx }
	local spill = o.P - bottomLen
	-- it can't lie out longer than about the tank: the rest bunches up in shallow S-folds
	local Lmax = size.Z * 0.85
	local squeeze = math.min(1, Lmax / math.max(spill, 0.1))
	for _, e in links do
		local d = front and (bestS - e.S) % o.P or (e.S - bestS) % o.P
		e.D = d
		if d < spill then
			-- laid out straight off the end, curling a little away from the hull, each one lying at its own angle
			local dd = d * squeeze
			local curl = math.min(1.0, 0.02 * dd * dd) + math.sin(d * 1.4) * 0.35 * (1 - squeeze)
			local gp = breakW + outDir * (dd + pitch * 0.5) + sideDir * curl
			local hit = workspace:Raycast(gp + Vector3.new(0, 4, 0), Vector3.new(0, -12, 0), rp)
			local gy = hit and hit.Position.Y or breakW.Y - o.Thk
			local look = (outDir + sideDir * (0.04 * dd + math.cos(d * 1.4) * 0.5 * (1 - squeeze))).Unit
			-- (grousers down, the way a run lies when the tank rolls off it; links stacked where it bunches)
			local lift = o.Thk * (0.5 + (1 - squeeze) * 0.6 * (math.sin(d * 2.8) * 0.5 + 0.5))
			-- (lying ON the ground's slope, not level across it: Fix15, 15 Dec 2026)
			local n = (hit and hit.Normal.Y > 0.3) and hit.Normal or Vector3.yAxis
			local lk = look - n * look:Dot(n)
			lk = lk.Magnitude > 0.01 and lk.Unit or look
			local gpos = Vector3.new(gp.X, gy, gp.Z) + n * lift
			e.Ground = CFrame.lookAt(gpos, gpos + lk, n)
				* CFrame.Angles(math.rad(math.random(-5, 5)), math.rad(math.random(-7, 7)), math.pi + math.rad(math.random(-6, 6)))
		end
	end
	-- the run that stays under the wheels lies FLAT on the ground, unrolled from the break (owner bug, 15 Dec 2026:
	-- its end curled up - every outline point within 0.12 studs of the lowest counts as "bottom", so the last links
	-- of the run sat on the track's own curve round the sprocket / idler, tilted up it). Each link is put on the
	-- ground under its spot and turned to the slope there (FlatL: its place in the hull's frame; lay: on the ground)
	local dirZ = front and 1 or -1
	for _, e in links do
		if not e.Ground then
			local fp = Vector3.new(o.X, o.LowY, bp.X + dirZ * (o.P - e.D))
			e.FlatL = CFrame.lookAt(fp, fp + Vector3.new(0, 0, 1), Vector3.new(0, -1, 0))
		end
	end
	local rpLay = RaycastParams.new(); rpLay.FilterType = Enum.RaycastFilterType.Exclude
	rpLay.FilterDescendantsInstances = { squads, fx, m }
	local function lay(e, r)
		local cf = r * e.FlatL
		local up = r.UpVector
		local hit = workspace:Raycast(cf.Position + up * 0.8, -up * 2.2, rpLay)
		if hit and hit.Normal:Dot(up) > 0.5 then
			local n = hit.Normal
			local pos = hit.Position + n * (o.Thk * 0.5)
			-- (never up into the wheels: a bump under the hull leaves the link at the run's own height)
			if (pos - cf.Position):Dot(up) <= o.Thk * 0.5 then
				local f = cf.LookVector - n * cf.LookVector:Dot(n)
				if f.Magnitude > 0.01 then cf = CFrame.lookAt(pos, pos + f.Unit, -n) end
			end
		end
		return cf
	end
	local function place(e, cf)
		e.LayCF = cf
		if e.Off then e.L.CFrame = cf * e.Off else e.L.CFrame = cf; if e.G then e.G.CFrame = cf * CFrame.new(0, o.Thk * 0.62, 0) end end
	end
	for _, e in links do if e.FlatL then place(e, lay(e, rc)) end end
	-- the moment it parts
	snapSound(breakW)
	local spark = part({ Size = Vector3.one * 0.1, Transparency = 1, CFrame = CFrame.new(breakW) })
	local e1 = Instance.new("ParticleEmitter"); e1.Texture = TEX_SPARK; e1.LightEmission = 1; e1.Color = ColorSequence.new(Color3.fromRGB(255, 220, 150), Color3.fromRGB(255, 120, 40))
	e1.Size = NumberSequence.new(0.18, 0); e1.Lifetime = NumberRange.new(0.25, 0.6); e1.Speed = NumberRange.new(8, 22); e1.SpreadAngle = Vector2.new(80, 80)
	e1.Acceleration = Vector3.new(0, -40, 0); e1.Enabled = false; e1.Parent = spark; e1:Emit(45)
	local e2 = Instance.new("ParticleEmitter"); e2.Texture = TEX_SMOKE; e2.Color = ColorSequence.new(Color3.fromRGB(120, 110, 96))
	e2.Size = NumberSequence.new(0.6, 3); e2.Transparency = NumberSequence.new(0.4, 1); e2.Lifetime = NumberRange.new(0.8, 1.6); e2.Speed = NumberRange.new(2, 5)
	e2.SpreadAngle = Vector2.new(60, 60); e2.Enabled = false; e2.Parent = spark; e2:Emit(10)
	Debris:AddItem(spark, 2)
	-- two shed shoes thrown clear, tumbling and bouncing
	local flying = {}
	for _ = 1, 2 do
		local f = meshLink(m, math.random(1, 2), o.W, o.Thk, pitch)
		if f then f.CFrame = CFrame.new(breakW) else
			f = part({ Name = "Link", Size = Vector3.new(o.W * 0.9, o.Thk, pitch * 0.9), CFrame = CFrame.new(breakW), Color = steel, Material = Enum.Material.SmoothPlastic })
		end
		table.insert(made, f)
		table.insert(flying, { P = f, V = outDir * rng(6, 11) + sideDir * rng(2, 6) + Vector3.new(0, rng(8, 13), 0), W = Vector3.new(rng(-12, 12), rng(-12, 12), rng(-12, 12)), T = 0, Pos = breakW })
	end
	-- the good side, when its track went with the shared mesh: a still run of links in its place, riding on the
	-- hull (and hidden whenever TankFX's own moving chain is showing that side)
	local other = {}
	local oo
	if rebuildOther then
		local tr2
		for _, t in tracks do if math.sign(rc:PointToObjectSpace(t.Position).X) == -sx then tr2 = t end end
		oo = sideOutline(m, root, tr2, -sx, size)
		if oo then
			local p2 = math.clamp(oo.W * 0.5, 0.3, 0.55)
			local n2 = math.max(12, math.floor(oo.P / p2)); p2 = oo.P / n2
			for k = 1, n2 do
				local s0 = (k - 1) * p2
				local cf = linkCF(oo, rc, s0)
				local l = part({ Name = "Link", Size = Vector3.new(oo.W, oo.Thk, p2 * 0.92), CFrame = cf, Color = steel, Material = Enum.Material.SmoothPlastic })
				l.CastShadow = false
				for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
					local t = Instance.new("Texture"); t.Texture = tex; t.Face = face
					t.StudsPerTileU = oo.W; t.StudsPerTileV = p2 * 4; t.OffsetStudsV = ((k - 1) % 4) * p2
					t.Color3 = Color3.fromRGB(235, 228, 218); t.Parent = l
				end
				table.insert(other, { L = l, S = s0 }); table.insert(made, l)
			end
		end
	end
	-- the hull jolts toward the dead side (a local nudge only: it's sitting still, immobilised, while it lasts)
	local piv0 = m:GetPivot()
	local st = { Parts = made, Hidden = hidden, Links = links, O = o, Conn = nil, Root = root, Model = m }
	-- (told locally to TankFX, so its own moving chain on this side stays hidden as long as this thrown one is
	--  showing - on a wreck too)
	m:SetAttribute("TrackThrownSide", sx)
	-- the run that stays under the wheels rides with the hull, not with the spot where the track broke: a tank that
	-- is nudged, settles on a slope, is shoved by another, or (Christie) drives on its wheels kept leaving those
	-- links floating in the air where it had been
	-- (laid again on the ground only when the hull has moved: a still hull costs nothing a frame)
	local lastR = rc
	st.RideConn = RunService.Heartbeat:Connect(function()
		if not root.Parent or st.Conn then return end
		local r = root.CFrame
		if (r.Position - lastR.Position).Magnitude < 0.02 and r.LookVector:Dot(lastR.LookVector) > 0.99999 and r.UpVector:Dot(lastR.UpVector) > 0.99999 then return end
		lastR = r
		for _, e in links do
			if e.FlatL and e.L.Parent then place(e, lay(e, r)) end
		end
	end)
	if #other > 0 then
		local lastCF
		st.KeepConn = RunService.Heartbeat:Connect(function()
			if not root.Parent then return end
			local r = root.CFrame
			-- (TankFX's chain on that side, when it's built, is the one to show)
			local tl = m:FindFirstChild("TrackLinks")
			local fxShows = false
			if tl then for _, l in tl:GetChildren() do if l.LocalTransparencyModifier < 1 and math.sign(r:PointToObjectSpace(l.Position).X) == -sx then fxShows = true break end end end
			for _, e in other do e.L.LocalTransparencyModifier = fxShows and 1 or 0 end
			if fxShows then return end
			lastCF = r
			for _, e in other do e.L.CFrame = linkCF(oo, r, e.S) end
		end)
	end
	local t = 0
	-- (slower and in stages, so it reads: the run goes slack and sags for a moment, then peels off over the end
	-- link by link in a rolling wave, each link swinging out in an arc and settling)
	local DUR = 0.7
	local SLACK = 0.28
	local STAGGER = 0.1
	local done = false
	st.Conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		-- jolt: a quick slew and dip toward the broken side, settling back
		if t < 0.5 and m.Parent then
			local k = math.sin(math.clamp(t / 0.5, 0, 1) * math.pi) * (1 - t / 0.5)
			pcall(function() m:PivotTo(piv0 * CFrame.new(sx * 0.12 * k, -0.05 * k, 0) * CFrame.Angles(0, -sx * math.rad(3.5) * k, sx * math.rad(2) * k)) end)
		elseif not st.Jolted then
			st.Jolted = true; pcall(function() m:PivotTo(piv0) end)
		end
		for _, f in flying do
			if f.P.Parent then
				f.T += dt; f.V += Vector3.new(0, -60 * dt, 0); f.Pos += f.V * dt
				local hit = workspace:Raycast(f.Pos + Vector3.new(0, 1, 0), Vector3.new(0, -1.2, 0), rp)
				if hit and f.V.Y < 0 then f.Pos = Vector3.new(f.Pos.X, hit.Position.Y + o.Thk, f.Pos.Z); f.V = Vector3.new(f.V.X * 0.45, -f.V.Y * 0.3, f.V.Z * 0.45); f.W *= 0.5 end
				f.P.CFrame = CFrame.new(f.Pos) * CFrame.Angles(f.W.X * f.T, f.W.Y * f.T, f.W.Z * f.T)
			end
		end
		-- the run peels off in a wave from the break: each link lifts over the end and drops into place
		local all = true
		-- the slack: the freed run sags a little, most near the break
		local sag = math.sin(math.clamp(t / SLACK, 0, 1) * math.pi * 0.5) * 0.18
		for _, e in links do
			if e.Ground then
				local k = math.clamp((t - SLACK - e.D * STAGGER) / DUR, 0, 1)
				if k < 1 then all = false end
				local near = math.max(0, 1 - e.D / 6)
				local cf
				if k <= 0 then
					cf = root.CFrame * e.HomeL - Vector3.new(0, sag * (0.4 + near), 0)
				else
					-- each link travels a smooth curve: up and over the end of the run where it parted, then down to
					-- its place on the ground - turning steadily as it goes, and settling with a small bounce
					local ek = k * k * (3 - 2 * k)
					local from = root.CFrame * e.HomeL - Vector3.new(0, sag * (0.4 + near), 0)
					local ctrl = (from.Position + e.Ground.Position) / 2 + Vector3.new(0, 0.35 + 0.02 * e.D, 0)
					local a = from.Position:Lerp(ctrl, ek)
					local b = ctrl:Lerp(e.Ground.Position, ek)
					local pos = a:Lerp(b, ek)
					local settle = math.sin(math.clamp((k - 0.82) / 0.18, 0, 1) * math.pi) * 0.035
					cf = from.Rotation:Lerp(e.Ground.Rotation, ek) + pos + Vector3.new(0, settle, 0)
				end
				if e.Off then e.L.CFrame = cf * e.Off else e.L.CFrame = cf; e.G.CFrame = cf * CFrame.new(0, o.Thk * 0.62, 0) end
			end
		end
		if all and t > 1.6 then done = true; st.Conn:Disconnect(); st.Conn = nil; lastR = CFrame.new() end   -- (RideConn: lay again now)
	end)
	return st
end
local function fixTrack(st)
	if st.Conn then st.Conn:Disconnect(); st.Conn = nil end
	if st.KeepConn then st.KeepConn:Disconnect(); st.KeepConn = nil end
	if st.RideConn then st.RideConn:Disconnect(); st.RideConn = nil end
	if st.Model then st.Model:SetAttribute("TrackThrownSide", nil) end
	-- rolled back up: the spilled links run back along the ground and up over the wheels, then the real track returns
	local links = st.Links or {}
	local o = st.O
	local t = 0
	local conn
	local maxD = 0
	for _, e in links do if e.Ground and e.D > maxD then maxD = e.D end end
	conn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		local all = true
		for _, e in links do
			if e.Ground and e.L.Parent then
				local k = math.clamp((t - (maxD - e.D) * 0.05) / 0.35, 0, 1)
				if k < 1 then all = false end
				local ek = k * k * (3 - 2 * k)
				-- (back onto the hull where it is NOW: rolling up to where the tank stood when it broke left a loop of
				--  track hanging in the air)
				local home = (st.Root and st.Root.Parent and e.HomeL) and st.Root.CFrame * e.HomeL or e.Home
				local cf = e.Ground:Lerp(home, ek) + Vector3.new(0, math.sin(k * math.pi) * 0.4, 0)
				if e.Off then e.L.CFrame = cf * e.Off else e.L.CFrame = cf; e.G.CFrame = cf * CFrame.new(0, (o and o.Thk or 0.12) * 0.62, 0) end
			elseif e.LayCF and e.L.Parent and st.Root and st.Root.Parent then
				-- (the flat run under the wheels draws back up onto them as the track tightens: Fix15)
				local k = math.clamp(t / 0.35, 0, 1)
				local cf = e.LayCF:Lerp(st.Root.CFrame * e.HomeL, k * k * (3 - 2 * k))
				if e.Off then e.L.CFrame = cf * e.Off else e.L.CFrame = cf; if e.G then e.G.CFrame = cf * CFrame.new(0, (o and o.Thk or 0.12) * 0.62, 0) end end
			end
		end
		if all or t > 4 then
			conn:Disconnect()
			for _, p in st.Parts do p:Destroy() end
			for _, p in st.Hidden do if p.Parent then p.LocalTransparencyModifier = 0 end end
		end
	end)
end

-- ---------- engine smoke ----------
local function engineSmoke(m)
	local root, _, size = hullInfo(m)
	if not root then return end
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, size.Y * 0.55, size.Z * 0.38)    -- engine deck, back of the hull (front = -Z)
	att.Parent = root
	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(18, 17, 16), Color3.fromRGB(48, 45, 42))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.4), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(3, 5); e.Rate = 28; e.Speed = NumberRange.new(2, 4); e.SpreadAngle = Vector2.new(25, 25)
	e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0.6, 3, 0); e.Drag = 0.6
	e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-25, 25); e.LightInfluence = 0.5
	e.Parent = att
	return att
end

-- ---------- fire (a fuel tank or the engine alight: the crew are fighting it) ----------
local function tankFire(m)
	local root, _, size = hullInfo(m)
	if not root then return end
	local att = Instance.new("Attachment")
	att.Position = Vector3.new(0, size.Y * 0.5, size.Z * 0.3)
	att.Parent = root
	local f = Instance.new("Fire"); f.Size = math.clamp(size.X * 0.9, 2.5, 6); f.Heat = 9
	f.Color = Color3.fromRGB(255, 120, 40); f.SecondaryColor = Color3.fromRGB(255, 200, 90); f.Parent = att
	local e = Instance.new("ParticleEmitter")
	e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(22, 20, 18), Color3.fromRGB(60, 56, 50))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 8) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(3.5, 6); e.Rate = 30; e.Speed = NumberRange.new(3, 5); e.SpreadAngle = Vector2.new(20, 20)
	e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0.6, 3.5, 0); e.Drag = 0.6
	e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-25, 25); e.LightInfluence = 0.4
	e.Parent = att
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 140, 60); l.Range = 14; l.Brightness = 2.2; l.Shadows = false; l.Parent = att
	return att
end

-- ---------- burst barrel ----------
-- The gun's real geometry is measured, not guessed from the "Barrel" part's box: many imported guns have the
-- mantlet, the breech or the whole cradle baked into that mesh. The bore axis comes from the gun motor
-- (the trunnion frame looks down the barrel), the muzzle is the farthest gun geometry along that axis,
-- and the tube's real thickness there is found by ray-probing the mesh from the side.
local function gunParts(gun)
	local list = {}
	for _, q in gun:GetDescendants() do
		if q:IsA("BasePart") and q.Transparency < 0.95 and q.Name ~= "Mantlet" then table.insert(list, q) end
	end
	return list
end
local CORNERS = {}
for _, x in { -1, 1 } do for _, y in { -1, 1 } do for _, z in { -1, 1 } do table.insert(CORNERS, Vector3.new(x, y, z)) end end end
-- outer radius of the tube at point c on the axis (nil if nothing there)
local function probeRadius(parts, c, fwd, up)
	local side = fwd:Cross(up).Unit
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
	local rs = {}
	for k = 0, 7 do
		local a = k * math.pi / 4
		local d = up * math.cos(a) + side * math.sin(a)
		local h = workspace:Raycast(c + d * 1.5, -d * 1.5, rp)
		if h then table.insert(rs, (h.Position - c).Magnitude) end
	end
	if #rs < 3 then return nil end
	table.sort(rs)
	return rs[math.ceil(#rs / 2)]   -- median: a sight or a lug on one side doesn't fatten the tube
end
local function splitBarrel(m)
	local tur = m:FindFirstChild("Turret")
	local gun = tur and tur:FindFirstChild("Gun")
	local b = gun and gun:FindFirstChild("Barrel")
	if not b then return end
	local tb = tur:FindFirstChild("TurretBase")
	local root = m:FindFirstChild("Root")
	-- bore axis + trunnion: the gun motor's frame on the barrel looks straight down the bore
	local gm = tb and tb:FindFirstChild("GunMotor")
	local trun, fwd, up
	if gm and gm:IsA("Motor6D") and gm.Part1 == b then
		local f = b.CFrame * gm.C1
		trun, fwd, up = f.Position, f.LookVector, f.UpVector
	else
		local man = gun:FindFirstChild("Mantlet")
		local rcf = root and root.CFrame or m:GetPivot()
		trun = man and man.Position or b.Position
		fwd, up = rcf.LookVector, rcf.UpVector
	end
	local parts = gunParts(gun)
	-- the muzzle: the farthest point of any gun part along the bore
	local L = 0
	for _, q in parts do
		local h = q.Size / 2
		for _, c in CORNERS do L = math.max(L, (q.CFrame:PointToWorldSpace(h * c) - trun):Dot(fwd)) end
	end
	if L < 0.2 then return end
	-- let the probes see the (normally unqueryable) gun parts for a moment
	local q0 = {}
	for _, q in parts do q0[q] = q.CanQuery; q.CanQuery = true end
	-- look down the bore from in front: the frontmost geometry is the muzzle face; its centre is the bore
	-- axis (which needn't pass through the trunnion marker) and its area gives the tube's thickness
	local side0 = fwd:Cross(up).Unit
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
	local O = trun + fwd * (L + 0.5)
	local step, span = 0.025, 0.7
	local hits, dmin = {}, math.huge
	for x = -span, span, step do
		for y = -span, span, step do
			local h = workspace:Raycast(O + side0 * x + up * y, -fwd * (L + 0.5), rp)
			if h then
				local d = (O - h.Position):Dot(fwd)
				table.insert(hits, { x, y, d }); if d < dmin then dmin = d end
			end
		end
	end
	local tip0, r
	if #hits > 0 then
		local band = math.max(0.08, L * 0.035)
		local sx, sy, cnt = 0, 0, 0
		for _, h in hits do if h[3] < dmin + band then sx += h[1]; sy += h[2]; cnt += 1 end end
		local cx, cy = sx / cnt, sy / cnt
		tip0 = O + side0 * cx + up * cy - fwd * dmin
		r = math.sqrt(cnt * step * step / math.pi)
		-- a lone sliver (a sight blade) can't be the muzzle: fall back to the side probe
		if cnt < 3 then r = nil end
	end
	tip0 = tip0 or (trun + fwd * L)
	-- the bore line, back to the trunnion's depth: that's where the tube bends from
	local Lb = (tip0 - trun):Dot(fwd)
	local pivot = tip0 - fwd * Lb
	r = r or probeRadius(parts, tip0 - fwd * math.min(0.06, Lb * 0.03), fwd, up)
	local rk = probeRadius(parts, pivot + fwd * Lb * 0.55, fwd, up)
	for q, v in q0 do q.CanQuery = v end
	r = math.clamp(r or 0.07, 0.03, 0.35)
	rk = math.clamp(rk or r, r, r * 1.6)
	trun, L = pivot, Lb
	local made = {}

	-- 1. the tube is wrenched down about the trunnion: the real gun parts are hidden and copies take their
	--    place, depressed a few degrees (and knocked a touch sideways)
	local droop = math.rad(math.random(5, 9))
	local yaw = math.rad(math.random(-3, 3))
	local side = fwd:Cross(up).Unit
	local bend = CFrame.fromAxisAngle(side, -droop) * CFrame.fromAxisAngle(up, yaw)
	local xf = CFrame.new(trun) * bend * CFrame.new(-trun)
	local hiddenParts = {}
	for _, q in parts do
		-- the barrel itself, and anything that sits out along the tube (muzzle brake, jacket, sleeve)
		if q == b or (q.Position - trun):Dot(fwd) > L * 0.3 then
			local bent = q:Clone()
			for _, c in bent:GetChildren() do if not (c:IsA("SurfaceAppearance") or c:IsA("SpecialMesh") or c:IsA("Decal") or c:IsA("Texture")) then c:Destroy() end end
			bent.Name = q == b and "BentBarrel" or "BentGunPart"; bent.Anchored = false; bent.Massless = true; bent.CanCollide = false; bent.CanQuery = false; bent.CanTouch = false
			bent.CFrame = xf * q.CFrame
			bent.LocalTransparencyModifier = 0
			bent.Parent = fx
			local wb = Instance.new("WeldConstraint"); wb.Part0 = b; wb.Part1 = bent; wb.Parent = bent
			q.LocalTransparencyModifier = 1
			table.insert(hiddenParts, q)
			table.insert(made, bent)
		end
	end
	local bfwd = bend:VectorToWorldSpace(fwd)
	local tip = trun + bfwd * L
	-- a crumpled ring where the tube buckled, halfway out
	local kink = trun + bfwd * L * 0.55
	local collar = part({ Name = "Kink", Shape = Enum.PartType.Cylinder, Size = Vector3.new(rk * 0.7, rk * 2.25, rk * 2.25),
		CFrame = CFrame.lookAt(kink, kink + bfwd) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(math.rad(math.random(-8, 8)), 0, 0),
		Color = b.Color:Lerp(Color3.fromRGB(30, 28, 26), 0.6), Material = Enum.Material.Metal, Anchored = false, Massless = true })
	local wc = Instance.new("WeldConstraint"); wc.Part0 = b; wc.Part1 = collar; wc.Parent = collar
	table.insert(made, collar)

	-- 2. the muzzle burst open: five petals torn round the tube's real circumference, each curling back in
	--    two bends, scorched on the inside; a ragged black hole in the middle
	local base = CFrame.lookAt(tip, tip + bfwd)
	-- the torn steel takes the gun's own paint, darkened by the blast
	local metal = b.Color:Lerp(Color3.fromRGB(40, 38, 35), 0.5)
	local n = 5
	local thick = math.max(0.012, r * 0.18)
	local pw = 2 * math.pi * r / n * 1.05
	local pl = r * rng(1.4, 1.9)
	for k = 0, n - 1 do
		local a = k * (360 / n) + math.random(-10, 10)
		local peel = 35 + math.random(0, 25)
		local hinge = base * CFrame.Angles(0, 0, math.rad(a)) * CFrame.new(0, r - thick / 2, -thick)
		local c1 = hinge * CFrame.Angles(math.rad(peel), 0, 0) * CFrame.new(0, 0, -pl * 0.25)
		local p1 = part({ Name = "Petal", Size = Vector3.new(pw, thick, pl * 0.5), CFrame = c1, Color = metal, Material = Enum.Material.Metal, Anchored = false, Massless = true })
		local c2 = hinge * CFrame.Angles(math.rad(peel), 0, 0) * CFrame.new(0, 0, -pl * 0.5) * CFrame.Angles(math.rad(25 + math.random(0, 25)), 0, math.rad(math.random(-10, 10))) * CFrame.new(0, 0, -pl * 0.22)
		local p2 = part({ Name = "Petal", Size = Vector3.new(pw * 0.62, thick, pl * 0.44), CFrame = c2, Color = metal:Lerp(Color3.new(0, 0, 0), 0.2), Material = Enum.Material.Metal, Anchored = false, Massless = true })
		local s1 = part({ Name = "Scorch", Size = Vector3.new(pw * 0.55, thick * 0.3, pl * 0.35), CFrame = c1 * CFrame.new(0, -thick * 0.5, pl * 0.06), Color = Color3.fromRGB(38, 32, 27), Transparency = 0.3, Material = Enum.Material.SmoothPlastic, Anchored = false, Massless = true })
		for _, p in { p1, p2, s1 } do
			local w = Instance.new("WeldConstraint"); w.Part0 = b; w.Part1 = p; w.Parent = p
			table.insert(made, p)
		end
	end
	local hole = part({ Name = "Bore", Shape = Enum.PartType.Cylinder, Size = Vector3.new(r * 0.5, r * 1.6, r * 1.6),
		CFrame = CFrame.lookAt(tip - bfwd * r * 0.2, tip + bfwd) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(12, 11, 10), Material = Enum.Material.SmoothPlastic, Anchored = false, Massless = true })
	local wh = Instance.new("WeldConstraint"); wh.Part0 = b; wh.Part1 = hole; wh.Parent = hole
	table.insert(made, hole)
	local att = Instance.new("Attachment"); att.Parent = b; att.WorldCFrame = CFrame.lookAt(tip, tip + bfwd)
	local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(70, 66, 62))
	e.Size = NumberSequence.new(math.max(0.15, r * 1.5), math.max(0.8, r * 8)); e.Transparency = NumberSequence.new(0.4, 1); e.Lifetime = NumberRange.new(1.2, 2)
	e.Rate = 6; e.Speed = NumberRange.new(0.3, 0.8); e.Acceleration = Vector3.new(0, 1.5, 0); e.Parent = att
	return { Parts = made, Att = att, Hidden = hiddenParts, R = r, L = L }
end

local function refresh(m)
	local st = state[m]
	if not st then st = {}; state[m] = st end
	local dead = m:GetAttribute("Destroyed")
	-- track
	-- (a wreck keeps its thrown track lying where it fell: it used to roll back up the moment the tank died)
	local tr = m:GetAttribute("Mod_Track") ~= nil or (dead and st.Track ~= nil)
	if tr and not st.Track and not dead then st.Track = breakTrack(m, m:GetAttribute("TrackSide") or "L", m:GetAttribute("TrackEnd"))
	elseif not tr and st.Track then fixTrack(st.Track); st.Track = nil end
	-- engine
	local en = m:GetAttribute("Mod_Engine") ~= nil and not dead
	if en and not st.Engine then st.Engine = engineSmoke(m)
	elseif not en and st.Engine then st.Engine:Destroy(); st.Engine = nil end
	-- fire
	local fi = m:GetAttribute("Burning") ~= nil and not dead
	if fi and not st.Fire then st.Fire = tankFire(m)
	elseif not fi and st.Fire then st.Fire:Destroy(); st.Fire = nil end
	-- barrel (stays split on the wreck)
	local br = m:GetAttribute("Mod_Barrel") ~= nil
	if br and not st.Barrel then st.Barrel = splitBarrel(m)
	elseif not br and st.Barrel and not dead then
		for _, p in st.Barrel.Parts do p:Destroy() end; st.Barrel.Att:Destroy()
		for _, q in st.Barrel.Hidden or {} do if q.Parent then q.LocalTransparencyModifier = 0 end end
		st.Barrel = nil
	end
end
local function watch(m)
	if not m:IsA("Model") or not m:FindFirstChild("Root") then return end
	for _, a in { "Mod_Track", "Mod_Engine", "Mod_Barrel", "Burning", "Destroyed" } do
		m:GetAttributeChangedSignal(a):Connect(function() refresh(m) end)
	end
	m.Destroying:Connect(function()
		local st = state[m]
		if st and st.Track then
			if st.Track.Conn then st.Track.Conn:Disconnect() end
			if st.Track.KeepConn then st.Track.KeepConn:Disconnect() end
			if st.Track.RideConn then st.Track.RideConn:Disconnect() end
			for _, p in st.Track.Parts do p:Destroy() end
		end
		if st and st.Barrel then for _, p in st.Barrel.Parts do p:Destroy() end end
		state[m] = nil
	end)
	refresh(m)
end
local function watchFolder(f)
	for _, m in f:GetChildren() do task.defer(watch, m) end
	f.ChildAdded:Connect(function(m) task.defer(watch, m) end)
end
for _, f in squads:GetChildren() do watchFolder(f) end
squads.ChildAdded:Connect(watchFolder)
