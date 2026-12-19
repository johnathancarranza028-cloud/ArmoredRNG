--[[
	ARVBuilder — builds each nation's armoured recovery vehicle from one of its tank hulls (turret off,
	recovery gear on). Output: ServerStorage.VehicleTemplates.ARV_<nation>, rigged by EnemyArmor as a soft unit.
	  Germany  Bergepanther  (Panther hull: open wooden superstructure, derrick crane, big rear spade)
	  US       M32 TRV       (Sherman hull: fixed welded turret, tubular A-frame laid back over it, mortar, .50 cal)
	  USSR     T-34-T        (T-34 hull: deck plate, tarp-covered stowage box, light jib crane)
	  Japan    Se-Ri         (Chi-Ha hull: small box cab, jib crane)
	The crane boom is a Model named "Boom" pivoting at its foot (attribute PivotLocal) so the server can swing it
	down over a wreck while it works.
]]
local B = {}
local SPECS = {
	Germany = { Hull = "Panther_Small", Name = "Bergepanther", Style = "Berge", Col = Color3.fromRGB(176, 156, 104),
		Patch = { 0.32, 0.27, 0.08, 0.12 }, Solid = Color3.fromRGB(80, 78, 54) },
	US = { Hull = "M4S_Small", Name = "M32 TRV", Style = "M32", Col = Color3.fromRGB(86, 92, 60),
		Patch = { 0.62, 0.16, 0.1, 0.2 }, Strip = { 0.19, 0.735, 0.18, 0.045 }, Solid = Color3.fromRGB(88, 86, 70) },
	USSR = { Hull = "T34_Small", Name = "T-34-T", Style = "T34T", Col = Color3.fromRGB(74, 90, 56),
		Patch = { 0.705, 0.715, 0.055, 0.075 }, Solid = Color3.fromRGB(70, 78, 56) },
	Japan = { Hull = "ChiHa_Small", Name = "Se-Ri", Style = "SeRi", Col = Color3.fromRGB(122, 112, 78),
		Patch = { 0.122, 0.47, 0.04, 0.14 }, Solid = Color3.fromRGB(74, 58, 42) },
}
B.Specs = SPECS

local function mk(parent, name, size, cf, col, mat, shape)
	local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.Metal
	p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
local function cyl(parent, name, len, dia, cf, col, mat)
	-- cylinder along the frame's Z axis
	return mk(parent, name, Vector3.new(len, dia, dia), cf * CFrame.Angles(0, math.rad(90), 0), col, mat, Enum.PartType.Cylinder)
end
local function beam(parent, name, a: Vector3, b: Vector3, w: number, col, mat)
	local d = (b - a)
	return mk(parent, name, Vector3.new(w, w, d.Magnitude), CFrame.lookAt((a + b) / 2, b), col, mat)
end

function B.Build(nation: string)
	local sp = SPECS[nation]; assert(sp, "no ARV for " .. tostring(nation))
	local src = game.ServerStorage.TankTemplates:FindFirstChild(sp.Hull); assert(src, "no hull " .. sp.Hull)
	local m = src:Clone()
	m.Name = "ARV_" .. nation
	local root = m:FindFirstChild("Root")
	local R = root.CFrame
	-- where the turret sat and how high the deck is
	local tur = m:FindFirstChild("Turret")
	local tb = tur and tur:FindFirstChild("TurretBase", true)
	local ring = tb and R:PointToObjectSpace(tb.Position) or Vector3.new(0, 2.2, -0.8)
	local deckY = tb and (ring.Y - tb.Size.Y / 2) or 2.0
	local ringR = tb and math.max(tb.Size.X, tb.Size.Z) / 2 or 1.2
	-- hull colour (the most common colour among the hull's bigger parts)
	local tally, hullCol, best = {}, Color3.fromRGB(90, 96, 70), 0
	for _, p in m:GetDescendants() do
		local isP = p:IsA("BasePart")
		local textured = isP and p:IsA("MeshPart") and p.TextureID ~= ""
		local pale = isP and p.Color.R > 0.8 and p.Color.G > 0.8 and p.Color.B > 0.8
		if isP and p.Transparency < 1 and p.Name ~= "Track" and p.Size.Magnitude > 2 and not textured and not pale and not (tur and p:IsDescendantOf(tur)) then
			local k = string.format("%d,%d,%d", p.Color.R * 255 // 8, p.Color.G * 255 // 8, p.Color.B * 255 // 8)
			tally[k] = (tally[k] or 0) + p.Size.Magnitude
			if tally[k] > best then best = tally[k]; hullCol = p.Color end
		end
	end
	if best == 0 then hullCol = sp.Col end
	if tur then tur:Destroy() end
	-- drop thin aerials etc. that stood on the turret's position
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p ~= root and math.max(p.Size.X, p.Size.Z) < 0.15 and p.Size.Y > 1.5 then p:Destroy() end
	end
	local sec = m:FindFirstChild("Secondary"); if sec then sec:Destroy() end
	-- hull extents (front = -Z)
	local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p ~= root and p.Transparency < 1 then
			local c = R:ToObjectSpace(p.CFrame)
			for _, s in { Vector3.new(1,1,1), Vector3.new(-1,1,1), Vector3.new(1,-1,1), Vector3.new(1,1,-1), Vector3.new(-1,-1,1), Vector3.new(-1,1,-1), Vector3.new(1,-1,-1), Vector3.new(-1,-1,-1) } do
				local q = c:PointToWorldSpace(p.Size / 2 * s)
				mn = mn:Min(q); mx = mx:Max(q)
			end
		end
	end
	-- the deck under a point: the top of the highest hull part whose footprint covers it
	local function deckAt(x, z)
		local top = nil
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p ~= root and p.Transparency < 1 and p.Name ~= "Track" and p.Size.X > 0.3 and p.Size.Z > 0.3 then
				local c = R:ToObjectSpace(p.CFrame)
				local a, b = Vector3.one * 1e9, -Vector3.one * 1e9
				for _, sg in { Vector3.new(1,1,1), Vector3.new(-1,1,1), Vector3.new(1,-1,1), Vector3.new(1,1,-1), Vector3.new(-1,-1,1), Vector3.new(-1,1,-1), Vector3.new(1,-1,-1), Vector3.new(-1,-1,-1) } do
					local q = c:PointToWorldSpace(p.Size / 2 * sg); a = a:Min(q); b = b:Max(q)
				end
				if x >= a.X and x <= b.X and z >= a.Z and z <= b.Z and b.Y < 4.2 and (not top or b.Y > top) then top = b.Y end
			end
		end
		return top
	end
	deckY = deckAt(ring.X, ring.Z) or deckY
	-- the real hull surface under a point (deckAt's bounding boxes sit above sloped plates and dished engine decks,
	-- so gear placed by them floated): the clone is put in the workspace while it's built so the hull can be ray-cast
	local hullParts = {}
	for _, p in m:GetDescendants() do if p:IsA("BasePart") and p ~= root and p.Transparency < 1 and p.Name ~= "Track" then table.insert(hullParts, p) end end
	m.Parent = workspace
	local rpS = RaycastParams.new(); rpS.FilterType = Enum.RaycastFilterType.Include; rpS.FilterDescendantsInstances = hullParts
	local function surf(x, z, fallback)
		local h = workspace:Raycast(R * Vector3.new(x, 8, z), R.UpVector * -14, rpS)
		return h and R:PointToObjectSpace(h.Position).Y or fallback or deckY
	end
	-- the rear plate's face behind a point (ray-cast forward from behind the hull)
	local function backAt(x, y)
		local h = workspace:Raycast(R * Vector3.new(x, y, 12), R.LookVector * 14, rpS)
		return h and R:PointToObjectSpace(h.Position).Z or nil
	end
	local halfW = math.min(-mn.X, mx.X)
	local front, rear = mn.Z, mx.Z
	local L = function(x, y, z) return R * CFrame.new(x, y, z) end
	local gear = Instance.new("Model"); gear.Name = "Recovery"; gear.Parent = m
	local dark = hullCol:Lerp(Color3.new(0, 0, 0), 0.35)
	local steel = Color3.fromRGB(72, 72, 68)
	local black = Color3.fromRGB(34, 34, 32)
	local wood = Color3.fromRGB(122, 94, 62)
	local tarp = hullCol:Lerp(Color3.fromRGB(116, 108, 82), 0.6)
	local rope = Color3.fromRGB(150, 128, 88)
	local rng = Random.new(#nation * 31)
	local M = Enum.Material
	local function W(x, y, z) return (R * CFrame.new(x, y, z)).Position end
	local UP = R.UpVector
	-- a cylinder between two world points
	local function rod(parent, name, p, q, dia, col, mat)
		local d = q - p
		return mk(parent, name, Vector3.new(d.Magnitude, dia, dia), CFrame.lookAt((p + q) / 2, q) * CFrame.Angles(0, math.rad(90), 0), col, mat or M.Metal, Enum.PartType.Cylinder)
	end
	-- a disc lying across `axis` (unit, world), centred at c
	local function disc(parent, name, c, axis, dia, thick, col, mat)
		return rod(parent, name, c - axis * thick / 2, c + axis * thick / 2, dia, col, mat)
	end
	-- a lattice truss from p to q: two chords and zig-zag lacing between them (side = the chords' spread)
	local function truss(parent, p, q, side, depth, w, col)
		side = side.Unit
		local d1, d2 = side * depth / 2, -side * depth / 2
		rod(parent, "Chord", p + d1, q + d1, w, col)
		rod(parent, "Chord", p + d2, q + d2, w, col)
		local n = math.max(3, math.floor((q - p).Magnitude / (depth * 1.1)))
		for k = 0, n - 1 do
			local t0, t1 = k / n, (k + 1) / n
			local a1 = p:Lerp(q, t0) + (k % 2 == 0 and d1 or d2)
			local b1 = p:Lerp(q, t1) + (k % 2 == 0 and d2 or d1)
			rod(parent, "Lacing", a1, b1, w * 0.55, col)
		end
		rod(parent, "EndPlate", p + d1, p + d2, w * 1.2, col)
		rod(parent, "EndPlate", q + d1, q + d2, w * 1.2, col)
	end
	-- a pulley: wheel, groove, hub, cheek plates either side
	local function sheave(parent, c, axis, dia, col)
		local wheel = disc(parent, "Sheave", c, axis, dia, 0.14, col)
		disc(parent, "Groove", c, axis, dia * 0.8, 0.16, black)
		disc(parent, "Hub", c, axis, dia * 0.32, 0.3, steel)
		for _, s2 in { -1, 1 } do
			local cp = c + axis * s2 * 0.12
			mk(parent, "Cheek", Vector3.new(0.04, dia * 0.9, dia * 0.75), CFrame.lookAt(cp, cp + axis), col:Lerp(Color3.new(0, 0, 0), 0.15))
		end
		return wheel
	end
	-- a hook block: two cheek plates with a pulley between, a swivel, a curved hook with a safety latch
	local function hook(parent, top, facing)
		local f = facing.Unit
		local rt = UP:Cross(f).Unit
		local blk = top - UP * 0.25
		for _, s2 in { -1, 1 } do mk(parent, "BlockCheek", Vector3.new(0.05, 0.42, 0.32), CFrame.fromMatrix(blk + rt * s2 * 0.08, rt, UP), Color3.fromRGB(78, 74, 62)) end
		disc(parent, "BlockSheave", blk + UP * 0.05, rt, 0.24, 0.1, steel)
		disc(parent, "Bolt", blk - UP * 0.12, rt, 0.06, 0.24, black)
		local sw = blk - UP * 0.3
		rod(parent, "Swivel", blk - UP * 0.2, sw, 0.1, steel)
		-- the hook: a curve of short segments, open towards `facing`
		local centre = sw - UP * 0.24
		local r = 0.17
		local prev
		for k = 0, 7 do
			local ang = math.rad(-90 + k * 33)     -- from the shank down round the bowl and up the point
			local pnt = centre + (rt * 0) + (f * math.cos(ang) * r) + (UP * math.sin(ang) * r)
			if k == 0 then pnt = sw end
			if prev then rod(parent, "Hook", prev, pnt, k < 5 and 0.08 or 0.06, black) end
			prev = pnt
		end
		rod(parent, "Latch", sw - UP * 0.04, centre + f * r * 0.9 + UP * 0.1, 0.025, Color3.fromRGB(78, 74, 62))
		return centre
	end
	-- a coil of wire rope (a few loops of short segments)
	local function coil(parent, c, axis, r, wire, loops)
		axis = axis.Unit
		local u = axis:Cross(math.abs(axis.Y) < 0.9 and UP or R.RightVector).Unit
		local v = axis:Cross(u).Unit
		for l = 0, loops - 1 do
			local cc = c + axis * (l - (loops - 1) / 2) * wire * 1.05
			local rr = r - (l % 2) * wire * 0.4
			local prev
			for k = 0, 12 do
				local ang = k / 12 * math.pi * 2
				local pnt = cc + u * math.cos(ang) * rr + v * math.sin(ang) * rr
				if prev then rod(parent, "Coil", prev, pnt, wire, Color3.fromRGB(42, 40, 36)) end
				prev = pnt
			end
		end
	end
	-- a steel toolbox: body, lid seam, hinges, two latches and a handle
	local function toolbox(parent, cf, sz, col)
		mk(parent, "Toolbox", sz, cf, col)
		mk(parent, "Lid", Vector3.new(sz.X * 1.02, 0.04, sz.Z * 1.02), cf * CFrame.new(0, sz.Y / 2 - 0.08, 0), col:Lerp(Color3.new(0, 0, 0), 0.25))
		for _, s2 in { -0.3, 0.3 } do
			mk(parent, "Latch", Vector3.new(0.08, 0.14, 0.03), cf * CFrame.new(s2 * sz.X, sz.Y / 2 - 0.18, -sz.Z / 2 - 0.02), black)
		end
		mk(parent, "Handle", Vector3.new(sz.X * 0.3, 0.04, 0.04), cf * CFrame.new(0, 0, -sz.Z / 2 - 0.06), black)
	end
	-- a jerrycan: body, the pressed X, three handles, the spout
	local function jerrycan(parent, cf, col)
		local s2 = Vector3.new(0.18, 0.5, 0.36)
		mk(parent, "Jerrycan", s2, cf, col)
		for _, sx in { -1, 1 } do
			for _, rot in { 0.62, -0.62 } do mk(parent, "Pressing", Vector3.new(0.02, 0.04, 0.4), cf * CFrame.new(sx * 0.095, 0, 0) * CFrame.Angles(rot, 0, 0), col:Lerp(Color3.new(1, 1, 1), 0.08)) end
		end
		for k = -1, 1 do mk(parent, "CanHandle", Vector3.new(0.04, 0.06, 0.05), cf * CFrame.new(0, 0.27, k * 0.09), black) end
		mk(parent, "Spout", Vector3.new(0.06, 0.06, 0.06), cf * CFrame.new(0, 0.26, 0.15), black)
	end
	-- spare track links: a row of shoes with their grousers and pins
	local function trackLinks(parent, cf, n, along, wid)
		wid = wid or 0.75
		for k = 0, n - 1 do
			local c = cf * CFrame.new(0, 0, (k - (n - 1) / 2) * along)
			mk(parent, "Link", Vector3.new(wid, 0.06, along * 0.9), c, Color3.fromRGB(58, 56, 52), M.Metal)
			mk(parent, "Grouser", Vector3.new(wid, 0.06, 0.05), c * CFrame.new(0, 0.05, 0), Color3.fromRGB(50, 48, 45), M.Metal)
			mk(parent, "Pin", Vector3.new(wid + 0.07, 0.04, 0.04), c * CFrame.new(0, -0.02, along * 0.45), black)
		end
	end
	-- a tarp over a load: lumpy fabric, roped down
	local function tarpLoad(parent, cf, sz)
		mk(parent, "Tarp", sz, cf, tarp, M.Fabric)
		for k = 1, 4 do
			mk(parent, "TarpLump", Vector3.new(sz.X * rng:NextNumber(0.25, 0.45), sz.Y * rng:NextNumber(0.4, 0.7), sz.Z * rng:NextNumber(0.2, 0.4)),
				cf * CFrame.new(rng:NextNumber(-0.25, 0.25) * sz.X, sz.Y * 0.35, rng:NextNumber(-0.3, 0.3) * sz.Z) * CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0), tarp:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.12)), M.Fabric)
		end
		for _, z in { -0.32, 0.05, 0.36 } do
			mk(parent, "Rope", Vector3.new(sz.X * 1.04, sz.Y * 1.22, 0.05), cf * CFrame.new(0, 0.02, z * sz.Z), rope, M.Fabric).Transparency = 0
		end
	end
	-- the tow gear every recovery vehicle carries: coiled wire ropes on the sides, an A-frame tow bar with an eye,
	-- shackles on the rear plate
	local function towGear(noSideCoils)
		for _, sx in (noSideCoils and {} or { -1, 1 }) do
			local z = (front + rear) / 2 + 0.5
			coil(gear, W(sx * (halfW + 0.12), deckY - 0.6, z), R.RightVector, 0.45, 0.07, 3)
			coil(gear, W(sx * (halfW + 0.12), deckY - 0.6, z - 1.15), R.RightVector, 0.42, 0.07, 3)
		end
		local eye = W(0, 0.75, rear + 1.05)
		for _, sx in { -1, 1 } do rod(gear, "TowBar", W(sx * 0.55, 0.95, rear + 0.08), eye, 0.13, steel) end
		rod(gear, "TowBarCross", W(-0.32, 0.88, rear + 0.5), W(0.32, 0.88, rear + 0.5), 0.09, steel)
		disc(gear, "TowEye", eye, R.RightVector, 0.34, 0.08, steel)
		for _, sx in { -1, 1 } do
			local sh = W(sx * halfW * 0.6, 1.05, rear + 0.08)
			rod(gear, "Shackle", sh, sh - UP * 0.24, 0.07, Color3.fromRGB(78, 74, 62))
			rod(gear, "ShacklePin", sh - R.RightVector * 0.1, sh + R.RightVector * 0.1, 0.05, black)
		end
	end
	-- a winch: a flanged drum wound with wire, on two side frames, with its gearbox
	local function winch(c, width, dia)
		local ax = R.RightVector
		rod(gear, "WinchDrum", c - ax * width / 2, c + ax * width / 2, dia, black)
		for k = -3, 3 do disc(gear, "Wrap", c + ax * (k * width / 8), ax, dia * 1.08, 0.06, Color3.fromRGB(46, 44, 40)) end
		for _, s2 in { -1, 1 } do
			disc(gear, "Flange", c + ax * s2 * width / 2, ax, dia * 1.45, 0.06, steel)
			mk(gear, "WinchFrame", Vector3.new(0.08, dia * 1.5, dia * 1.3), CFrame.fromMatrix(c + ax * s2 * (width / 2 + 0.08) - UP * dia * 0.15, R.LookVector, UP), dark)
		end
		mk(gear, "Gearbox", Vector3.new(0.4, dia * 0.9, dia * 0.8), CFrame.fromMatrix(c + ax * (width / 2 + 0.32), ax, UP), dark)
	end
	-- the crane boom (Model "Boom", pivots at its foot): two truss legs to an apex sheave, the cable reeved
	-- down to a hook block. Built pointing forward-up (len > 0) or laid back over the deck (len < 0).
	local boom = Instance.new("Model"); boom.Name = "Boom"; boom.Parent = gear
	local function addBoom(footZ, footY, footHalf, len, rise, w, legDepth)
		local foot = Vector3.new(0, footY, footZ)
		local apex = foot + Vector3.new(0, rise, -len)
		local ap = W(apex.X, apex.Y, apex.Z)
		for _, sx in { -1, 1 } do
			local f0 = W(sx * footHalf, footY, footZ)
			truss(boom, f0, ap + R.RightVector * sx * 0.12, R.LookVector:Cross(UP) * 0 + (UP:Cross((ap - f0).Unit)).Unit, legDepth or 0.32, w, steel)
			-- the foot hinge
			disc(boom, "Hinge", f0, R.RightVector, 0.3, 0.22, dark)
		end
		-- cross members tying the legs
		for _, t in { 0.3, 0.62 } do
			local y, z = footY + rise * t, footZ - len * t
			rod(boom, "Tie", W(-footHalf * (1 - t) - 0.12 * t, y, z), W(footHalf * (1 - t) + 0.12 * t, y, z), w * 0.8, steel)
		end
		local wheel = sheave(boom, ap, R.RightVector, 0.6, dark)
		-- the cable: two falls down to the hook block
		local hookTop = ap - UP * math.min(rise * 0.7, 2.3)
		for _, s2 in { -0.07, 0.07 } do rod(boom, "Cable", ap + R.RightVector * s2 - UP * 0.25, hookTop + R.RightVector * s2, 0.045, black) end
		hook(boom, hookTop, len >= 0 and -R.LookVector or R.LookVector)
		-- the hauling line back to the winch
		boom:SetAttribute("PivotLocal", foot)
		boom.PrimaryPart = wheel
		return ap
	end
	local deckLen = math.min(rear - ring.Z, 4.4)
	-- the old turret ring, plated over and bolted down (the M32's fixed turret sits on it instead)
	if sp.Style == "Berge" then disc(gear, "RingCover", W(ring.X, deckY + 0.05, ring.Z), UP, ringR * 2, 0.1, hullCol)
	for k = 0, 11 do
		local an = k / 12 * math.pi * 2
		disc(gear, "RingBolt", W(ring.X + math.cos(an) * ringR * 0.88, deckY + 0.11, ring.Z + math.sin(an) * ringR * 0.88), UP, 0.08, 0.05, dark)
	end end
	-- ===== skin: new plates wear the hull's own texture =====
	-- The hull's texture atlas (the map most of its meshes use) goes on every face of the flat plates as a
	-- Texture, scaled and offset so the face shows only a plain painted patch of it (the spec's Patch: atlas
	-- u0, v0, du, dv, measured off the image), never stretched more one way than the other, in the hull's Plastic
	-- material: the new steel reads as the same paint, camouflage, grime and rust as the hull it's welded to.
	-- Round parts can't carry a Texture cleanly: they take the patch's colour as it reads lit in game (Solid).
	local atlas
	do
		local tally, best = {}, 0
		for _, p in m:GetDescendants() do
			if p:IsA("MeshPart") and not p:IsDescendantOf(gear) then
				local sa = p:FindFirstChildOfClass("SurfaceAppearance")
				local id = (sa and sa.ColorMap ~= "" and sa.ColorMap) or (p.TextureID ~= "" and p.TextureID) or nil
				if id then
					tally[id] = (tally[id] or 0) + 1
					if tally[id] > best then best = tally[id]; atlas = id end
				end
			end
		end
	end
	local SOLID = sp.Solid or hullCol
	local SEAM = SOLID:Lerp(Color3.new(0, 0, 0), 0.3)
	local function skin(p, tint)
		if not (atlas and sp.Patch) then return end
		if p:FindFirstChild("HullSkin") then return end
		local s = p.Size
		for _, face in Enum.NormalId:GetEnumItems() do
			local w, h
			if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then w, h = s.X, s.Z
			elseif face == Enum.NormalId.Front or face == Enum.NormalId.Back then w, h = s.X, s.Y
			else w, h = s.Z, s.Y end
			-- (a long, low face takes the strip patch where the spec has one)
			local r = (sp.Strip and w > 2.6 * h) and sp.Strip or sp.Patch
			local k = math.min(r[3] / w, r[4] / h)
			local t = Instance.new("Texture"); t.Name = "HullSkin"; t.Texture = atlas; t.Face = face
			t.StudsPerTileU = 1 / k; t.StudsPerTileV = 1 / k
			t.OffsetStudsU = r[1] * t.StudsPerTileU; t.OffsetStudsV = r[2] * t.StudsPerTileV
			if tint then t.Color3 = tint end
			t.Parent = p
		end
		p.Material = M.Plastic; p.Color = tint and SOLID:Lerp(Color3.new(0, 0, 0), 1 - tint.R) or SOLID
	end
	-- every painted part takes the skin: the named plates, and anything in the hull paint or its darker seam
	-- tone, round parts too (a Texture on a cylinder wraps its curved side and caps); the seam tone is the same
	-- texture tinted down. Tiny bits (bolts, pins) stay plain paint - a texture on them is invisible and costs.
	local function near(a, b, tol) return math.abs(a.R - b.R) + math.abs(a.G - b.G) + math.abs(a.B - b.B) < tol end
	local function skinAll(names)
		for _, p in gear:GetDescendants() do
			if p:IsA("BasePart") then
				local big = math.max(p.Size.X, p.Size.Y, p.Size.Z) >= 0.2
				if names[p.Name] then skin(p)
				elseif big and near(p.Color, SOLID, 0.12) then skin(p)
				elseif big and near(p.Color, SEAM, 0.08) then skin(p, Color3.new(0.72, 0.72, 0.72))
				elseif p.Color == SOLID or p.Color == SEAM then p.Material = M.Plastic end
			end
		end
	end
	-- a wedge (a WedgePart's slope faces its -Z, its tall back face +Z)
	local function wedgeP(parent, name, size, cf, col)
		local w = Instance.new("WedgePart"); w.Name = name; w.Size = size; w.CFrame = cf; w.Color = col; w.Material = M.Metal
		w.Anchored = true; w.CanCollide = false; w.CanTouch = false; w.Parent = parent
		return w
	end
	-- the lowest / highest point of the hull under a rectangle (so a part set on it never floats)
	local function lowUnder(x0, x1, z0, z1)
		local lo = math.huge
		for _, x in { x0, (x0 + x1) / 2, x1 } do for _, z in { z0, (z0 + z1) / 2, z1 } do lo = math.min(lo, surf(x, z)) end end
		return lo
	end
	local function highUnder(x0, x1, z0, z1)
		local hi = -math.huge
		for _, x in { x0, (x0 + x1) / 2, x1 } do for _, z in { z0, (z0 + z1) / 2, z1 } do hi = math.max(hi, surf(x, z)) end end
		return hi
	end
	-- spare track links laid flat on the glacis at (x, zc), on its measured slope
	local function glacisLinks(x, zc, n, wid)
		local slope = (surf(x, zc + 0.3) - surf(x, zc - 0.3)) / 0.6
		local cf = R * CFrame.new(x, surf(x, zc), zc) * CFrame.Angles(-math.atan(slope), 0, 0) * CFrame.new(0, 0.035, 0)
		trackLinks(gear, cf, n, 0.3, wid)
	end
	-- a tubular jib for the crane (Model "Boom"), built in its travel position: foot hinge, tube, a head with the
	-- sheave, the hook block on two falls (Model "Hang": Recovery keeps it hanging as the jib swings) and the hoist
	-- line back to `fair` (Recovery re-runs it each step; from frontFair once the jib is up). Root-local points.
	local function tubeJib(foot, apex, dia, fair, swing, col, frontFair, drop)
		local f0, a0 = W(foot.X, foot.Y, foot.Z), W(apex.X, apex.Y, apex.Z)
		local d = (a0 - f0).Unit
		disc(boom, "Hinge", f0, R.RightVector, dia * 1.5, dia * 1.6, SEAM)
		rod(boom, "HingePin", f0 - R.RightVector * dia * 1.1, f0 + R.RightVector * dia * 1.1, dia * 0.4, black)
		rod(boom, "Jib", f0, a0, dia, col)
		rod(boom, "JibCollar", f0 + d * 0.12, f0 + d * 0.22, dia * 1.2, SEAM)
		rod(boom, "JibCollar", a0 - d * 0.22, a0 - d * 0.12, dia * 1.2, SEAM)
		local head = a0 + d * 0.1
		for _, s2 in { -1, 1 } do
			local hp = head + R.RightVector * s2 * 0.08
			mk(boom, "HeadCheek", Vector3.new(0.03, 0.36, 0.42), CFrame.lookAt(hp, hp + d), SEAM)
		end
		local wheel = disc(boom, "Sheave", head, R.RightVector, 0.34, 0.1, steel)
		disc(boom, "Groove", head, R.RightVector, 0.27, 0.12, black)
		rod(boom, "SheavePin", head - R.RightVector * 0.12, head + R.RightVector * 0.12, 0.05, black)
		local hang = Instance.new("Model"); hang.Name = "Hang"; hang.Parent = boom
		hang:SetAttribute("HangLocal", R:PointToObjectSpace(head))
		local hookTop = head - UP * (drop or 0.42)
		for _, s2 in { -0.05, 0.05 } do rod(hang, "Cable", head + R.RightVector * s2 - UP * 0.15, hookTop + R.RightVector * s2, 0.035, black) end
		hook(hang, hookTop, d:Cross(UP).Magnitude > 0.01 and Vector3.new(d.X, 0, d.Z).Unit or R.LookVector)
		local to = R:PointToObjectSpace(head - UP * 0.17)
		local line = rod(boom, "HoistLine", W(fair.X, fair.Y, fair.Z), W(to.X, to.Y, to.Z), 0.035, black)
		line:SetAttribute("From", fair); line:SetAttribute("To", to)
		if frontFair then line:SetAttribute("FromFront", frontFair) end
		boom:SetAttribute("PivotLocal", foot); boom:SetAttribute("SwingDeg", swing)
		boom.PrimaryPart = wheel
		return head
	end
	-- heavy tow cables along the hull's top edges, each with a thimble eye at both ends, on clips
	local function sideCables(y, z0, z1, x)
		for _, sx in { -1, 1 } do
			local a, b = W(sx * x, y, z0), W(sx * x, y, z1)
			rod(gear, "TowCable", a, b, 0.07, Color3.fromRGB(58, 56, 52))
			for _, e in { a, b } do disc(gear, "CableEye", e, R.LookVector, 0.2, 0.05, Color3.fromRGB(58, 56, 52)) end
			for k = 1, 3 do
				local c = a:Lerp(b, k / 4)
				mk(gear, "CableClip", Vector3.new(0.05, 0.12, 0.06), CFrame.fromMatrix(c - R.RightVector * sx * 0.02, R.RightVector, UP), black)
			end
		end
	end
	-- the towing A-frame on the rear plate (face at z = rp), its eye, and a shackle each side
	local function towBar(rp, y)
		local eye = W(0, y - 0.2, rp + 1.0)
		for _, sx in { -1, 1 } do rod(gear, "TowBar", W(sx * 0.55, y, rp + 0.05), eye, 0.13, steel) end
		rod(gear, "TowBarCross", W(-0.32, y - 0.07, rp + 0.45), W(0.32, y - 0.07, rp + 0.45), 0.09, steel)
		disc(gear, "TowEye", eye, R.RightVector, 0.34, 0.08, steel)
		for _, sx in { -1, 1 } do
			local sh = W(sx * halfW * 0.55, y + 0.1, rp + 0.05)
			rod(gear, "Shackle", sh, sh - UP * 0.24, 0.07, Color3.fromRGB(78, 74, 62))
			rod(gear, "ShacklePin", sh - R.RightVector * 0.1, sh + R.RightVector * 0.1, 0.05, black)
		end
	end
	if sp.Style == "Berge" then
		-- Bergepanther (Sd.Kfz. 179): the turretless Panther hull with an open box over the fighting compartment -
		-- armour plate below, timber boards above - holding the 40-tonne winch; a 2 cm KwK 38 on a pedestal at
		-- the front of the box and an MG 42 on the side rail; the big earth spade at the back on arms pivoting on
		-- the hull sides (a Model "Spade": Recovery digs it in while the winch works); the light 1.5 t jib crane,
		-- stowed along the left rail; timber baulks on the engine deck, spare track on the glacis, the tow bar.
		local plate, seam = SOLID, SEAM
		local bw, bh, ph = 3.1, 0.42, 0.42
		local z0, z1 = ring.Z - 1.85, ring.Z + 1.7
		local base = lowUnder(-bw / 2, bw / 2, z0, z1) - 0.02
		local topY = base + bh + ph
		local cz = (z0 + z1) / 2
		local bl = z1 - z0
		for _, sx in { -1, 1 } do
			mk(gear, "BoxSide", Vector3.new(0.08, bh, bl), R * CFrame.new(sx * bw / 2, base + bh / 2, cz) * CFrame.Angles(0, 0, sx * math.rad(-5)), plate)
			for k = 0, 2 do
				mk(gear, "Plank", Vector3.new(0.07, 0.13, bl * 0.99), L(sx * (bw / 2 - 0.02), base + bh + 0.075 + k * 0.14, cz), wood:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.18)), M.WoodPlanks)
			end
			for _, z in { z0, z0 + bl / 3, z0 + bl * 2 / 3, z1 } do mk(gear, "Post", Vector3.new(0.09, bh + ph + 0.04, 0.09), L(sx * (bw / 2 - 0.05), base + (bh + ph) / 2, z), seam) end
			rod(gear, "TopRail", W(sx * (bw / 2 - 0.05), topY + 0.02, z0), W(sx * (bw / 2 - 0.05), topY + 0.02, z1), 0.05, seam)
		end
		mk(gear, "BoxFront", Vector3.new(bw, bh, 0.08), R * CFrame.new(0, base + bh / 2, z0) * CFrame.Angles(math.rad(-12), 0, 0), plate)
		for k = 0, 2 do mk(gear, "Plank", Vector3.new(bw * 0.98, 0.13, 0.07), L(0, base + bh + 0.075 + k * 0.14, z0 - 0.02), wood:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.18)), M.WoodPlanks) end
		mk(gear, "BoxRear", Vector3.new(bw, bh * 0.8, 0.08), L(0, base + bh * 0.4, z1), plate)
		rod(gear, "TopRail", W(-bw / 2, topY + 0.02, z0), W(bw / 2, topY + 0.02, z0), 0.05, seam)
		local wc = W(0, base + 0.36, ring.Z + 0.35)
		winch(wc, 1.7, 0.56)
		local rp = backAt(0, base - 0.4) or rear
		local deckR = surf(0, rp - 0.4)
		mk(gear, "RearFairlead", Vector3.new(0.5, 0.22, 0.18), L(0, deckR + 0.1, rp - 0.15), seam)
		rod(gear, "WinchRope", wc + UP * 0.3, W(0, deckR + 0.2, rp - 0.2), 0.05, black)
		tarpLoad(gear, L(0.55, base + 0.3, z1 - 0.55), Vector3.new(1.2, 0.5, 0.75))
		for k = 0, 3 do jerrycan(gear, L(-bw / 2 + 0.3 + k * 0.21, base + 0.26, z0 + 0.4), Color3.fromRGB(64, 70, 52)) end
		toolbox(gear, L(0.7, base + 0.2, z0 + 0.45), Vector3.new(0.8, 0.38, 0.42), seam)
		local gp = W(-0.35, base, z0 + 0.55)
		rod(gear, "GunPedestal", gp, gp + UP * 0.78, 0.14, seam)
		local gy = base + 0.95
		mk(gear, "GunCradle", Vector3.new(0.16, 0.16, 0.6), L(-0.35, gy, z0 + 0.45), black)
		mk(gear, "GunShield", Vector3.new(0.55, 0.34, 0.03), L(-0.35, gy + 0.05, z0 + 0.12), plate)
		rod(gear, "GunBarrel", W(-0.35, gy, z0 + 0.15), W(-0.35, gy, z0 - 1.25), 0.06, black)
		rod(gear, "GunFlash", W(-0.35, gy, z0 - 1.25), W(-0.35, gy, z0 - 1.37), 0.09, black)
		mk(gear, "GunMagazine", Vector3.new(0.06, 0.24, 0.12), L(-0.25, gy - 0.12, z0 + 0.5), Color3.fromRGB(44, 44, 42))
		local mgp = W(bw / 2 - 0.05, topY + 0.05, ring.Z + 0.9)
		rod(gear, "MGPintle", mgp - UP * 0.05, mgp + UP * 0.12, 0.04, black)
		local mgDir = (R.LookVector + R.RightVector * 0.6).Unit
		local mgc = mgp + UP * 0.16
		rod(gear, "MG42", mgc - mgDir * 0.35, mgc + mgDir * 0.25, 0.08, black)
		rod(gear, "MG42Jacket", mgc + mgDir * 0.25, mgc + mgDir * 0.6, 0.06, black)
		rod(gear, "MG42Barrel", mgc + mgDir * 0.6, mgc + mgDir * 0.72, 0.035, black)
		mk(gear, "MG42Belt", Vector3.new(0.12, 0.1, 0.1), CFrame.lookAt(mgc + mgDir:Cross(UP) * 0.09, mgc + mgDir:Cross(UP) * 0.09 + mgDir), Color3.fromRGB(60, 62, 46))
		local fx = -bw / 2 + 0.22
		local foot = Vector3.new(fx, topY + 0.12, z0 + 0.3)
		mk(gear, "JibStep", Vector3.new(0.3, 0.12, 0.34), L(fx, topY - 0.05, z0 + 0.3), seam)
		local hwz = z0 + 0.7
		disc(gear, "HandWinch", W(fx + 0.3, topY - 0.15, hwz), R.RightVector, 0.24, 0.2, black)
		mk(gear, "HandWinchFrame", Vector3.new(0.3, 0.3, 0.06), L(fx + 0.3, topY - 0.2, hwz), seam)
		local jApex = Vector3.new(fx, topY + 0.32, z1 - 0.45)
		tubeJib(foot, jApex, 0.14, Vector3.new(fx + 0.3, topY - 0.05, hwz), -115, plate:Lerp(Color3.new(0, 0, 0), 0.06), nil, 0.1)
		local rz = z1 - 0.75
		local jy = foot.Y + (jApex.Y - foot.Y) * (rz - foot.Z) / (jApex.Z - foot.Z) - 0.075
		mk(gear, "JibRest", Vector3.new(0.18, jy - (topY - 0.1), 0.1), L(fx, (jy + topY - 0.1) / 2, rz), seam)
		for _, sx in { -1, 1 } do
			local zA, zB = z1 + 0.35, rp - 0.55
			local x = sx * 1.05
			local y = highUnder(x - 0.15, x + 0.15, zA, zB) + 0.15
			mk(gear, "Baulk", Vector3.new(0.3, 0.3, zB - zA), L(x, y, (zA + zB) / 2), Color3.fromRGB(112, 86, 58), M.Wood)
			for _, z in { zA + 0.3, zB - 0.3 } do mk(gear, "Strap", Vector3.new(0.34, 0.33, 0.05), L(x, y, z), black, M.Fabric) end
		end
		-- the earth spade on two long arms that pivot on brackets outside the hull sides, above the tracks. Built
		-- in its lowered pose - blade upright, teeth in the ground just behind the tracks - then swung up for
		-- travel; Recovery swings it back down (SwingDeg) while the winch works.
		local spade = Instance.new("Model"); spade.Name = "Spade"; spade.Parent = gear
		local tEnd, tTop = rp, 0
		for _, t in m:GetChildren() do
			if t.Name == "Track" and t:IsA("BasePart") then
				local c = R:PointToObjectSpace(t.Position)
				tEnd = math.max(tEnd, c.Z + t.Size.Z / 2); tTop = math.max(tTop, c.Y + t.Size.Y / 2)
			end
		end
		local pz, py = tEnd - 2.2, tTop + 0.18
		local ax = halfW + 0.1
		local SW = 50
		local pivotCF = R * CFrame.new(0, py, pz)
		local up = pivotCF * CFrame.Angles(math.rad(-SW), 0, 0)
		-- (the blade raked back 25 degrees when down, so it stands near upright, top forward, when swung up)
		local bc = up * CFrame.new(0, -1.75, 2.75) * CFrame.Angles(math.rad(25), 0, 0)
		local bwid = ax * 2 - 0.12
		mk(spade, "Spade", Vector3.new(bwid, 1.2, 0.14), bc, plate)
		for k = -3, 3 do mk(spade, "SpadeRib", Vector3.new(0.08, 1.15, 0.2), bc * CFrame.new(k * bwid / 7, 0, -0.1), seam) end
		mk(spade, "SpadeEdge", Vector3.new(bwid, 0.1, 0.22), bc * CFrame.new(0, -0.6, 0), seam)
		for k = -5, 5 do wedgeP(spade, "SpadeTooth", Vector3.new(0.16, 0.24, 0.12), bc * CFrame.new(k * bwid / 11.5, -0.75, 0) * CFrame.Angles(math.rad(180), 0, 0), black) end
		for _, sx in { -1, 1 } do
			local a2 = (up * CFrame.new(sx * ax, 0, 0)).Position
			local b2 = (bc * CFrame.new(sx * (bwid / 2 - 0.02), 0.4, -0.12)).Position
			rod(spade, "SpadeArm", a2, b2, 0.16, plate:Lerp(Color3.new(0, 0, 0), 0.08))
			-- the pivot: a boss on a bracket bridging from the hull side out over the track
			local inner = halfW - 0.45
			mk(gear, "SpadeBracket", Vector3.new(ax - inner + 0.05, 0.3, 0.36), L(sx * (ax + inner) / 2, py, pz), seam)
			disc(gear, "SpadePivot", W(sx * (ax + 0.1), py, pz), R.RightVector, 0.34, 0.08, seam)
		end
		rod(spade, "SpadeTube", (bc * CFrame.new(-bwid / 2, 0.45, -0.14)).Position, (bc * CFrame.new(bwid / 2, 0.45, -0.14)).Position, 0.16, seam)
		spade:SetAttribute("PivotLocal", Vector3.new(0, py, pz))
		spade:SetAttribute("SwingDeg", SW)
		for _, sx in { -1, 1 } do glacisLinks(sx * 0.62, front + 1.1, 4, 0.66) end
		local ry0 = 0.75
		local rpl = backAt(0, ry0) or rp
		mk(gear, "TowCoupling", Vector3.new(0.5, 0.36, 0.22), L(0, ry0, rpl + 0.1), seam)
		rod(gear, "CouplingPin", W(0, ry0 + 0.25, rpl + 0.32), W(0, ry0 - 0.25, rpl + 0.32), 0.07, black)
		disc(gear, "CouplingJaw", W(0, ry0, rpl + 0.3), UP, 0.3, 0.14, steel)
		local rc = gear:FindFirstChild("RingCover"); if rc then rc.Color = seam; rc.Material = M.Plastic end
		for _, b in gear:GetChildren() do if b.Name == "RingBolt" then b.Color = black end end
		skinAll({ BoxSide = 1, BoxFront = 1, BoxRear = 1, GunShield = 1, Spade = 1, SpadeEdge = 1, RearFairlead = 1, HeadCheek = 1, HandWinchFrame = 1, JibStep = 1, JibRest = 1 })
	elseif sp.Style == "M32" then
		-- M32 TRV (see the "M32 TRV Model Reference" design sheet). Fixed welded turret on the old ring: sloped
		-- front plate, sides leaning in, commander's hatch on a low ring mount with the .50 cal, the operator's split
		-- hatch, two periscope guards and the 81 mm smoke mortar on the front left. The A-frame boom is two heavy
		-- steel TUBES (not a lattice) hinged on brackets at the front hull corners and laid back over the turret for
		-- travel, its head resting on a saddle on the engine deck, the hook block hanging past the rear plate. The
		-- hoist line runs back to a fairlead on the turret rear (the 60,000 lb winch is inside).
		local cx, th = ring.X, 0.78
		-- (the turret sits on the LOWEST point of the deck under its footprint, so no corner hangs in the air)
		local deckY = math.min(surf(cx - 1.25, ring.Z - 1.5), surf(cx + 1.25, ring.Z - 1.5), surf(cx - 1.25, ring.Z + 1.35), surf(cx + 1.25, ring.Z + 1.35))
		local top = deckY + th
		local rearZ, frontTopZ, frontBotZ = ring.Z + 1.4, ring.Z - 1.05, ring.Z - 1.55
		local halfTop, halfBot = 1.15, 1.33
		local L0 = rearZ - frontTopZ
		-- (olive drab matched by eye to the weathered Sherman hull texture: the flat catalog colour read as bright
		--  plastic green next to it)
		-- (the plain painted plate in the hull texture, as it reads lit in game: its raw mean, 70/66/52, rendered
		--  far darker on solid parts than the textured hull beside them)
		local plate = Color3.fromRGB(88, 86, 70)
		local seam = plate:Lerp(Color3.new(0, 0, 0), 0.3)
		local boomCol = plate:Lerp(Color3.new(0, 0, 0), 0.06)
		local function wedge(name, size, cf, col)
			local w = Instance.new("WedgePart"); w.Name = name; w.Size = size; w.CFrame = cf; w.Color = col; w.Material = M.Metal
			w.Anchored = true; w.CanCollide = false; w.CanTouch = false; w.Parent = gear
			return w
		end
		local function cwedge(name, size, cf, col)
			local w = Instance.new("CornerWedgePart"); w.Name = name; w.Size = size; w.CFrame = cf; w.Color = col; w.Material = M.Metal
			w.Anchored = true; w.CanCollide = false; w.CanTouch = false; w.Parent = gear
			return w
		end
		-- body, front glacis plate, the two leaning side plates, and the front corners where they meet
		mk(gear, "FixedTurret", Vector3.new(halfTop * 2, th, L0), L(cx, deckY + th / 2, (rearZ + frontTopZ) / 2), plate)
		wedge("TurretFront", Vector3.new(halfTop * 2, th, frontTopZ - frontBotZ), R * CFrame.new(cx, deckY + th / 2, (frontTopZ + frontBotZ) / 2), plate)
		for _, sx in { -1, 1 } do
			wedge("TurretSide", Vector3.new(L0, th, halfBot - halfTop), R * CFrame.new(cx + sx * (halfTop + halfBot) / 2, deckY + th / 2, (rearZ + frontTopZ) / 2) * CFrame.Angles(0, -sx * math.pi / 2, 0), plate)
			-- (a CornerWedge's peak is its local +X/-Z corner: turned to sit at the inner back corner of each piece)
			local cs = sx == 1 and Vector3.new(halfBot - halfTop, th, frontTopZ - frontBotZ) or Vector3.new(frontTopZ - frontBotZ, th, halfBot - halfTop)
			cwedge("TurretCorner", cs, R * CFrame.new(cx + sx * (halfTop + halfBot) / 2, deckY + th / 2, (frontTopZ + frontBotZ) / 2) * CFrame.Angles(0, sx == 1 and math.pi or -math.pi / 2, 0), plate)
		end
		-- roof plate (a shade darker, set on top), weld beads round the top edges, lifting eyes
		mk(gear, "TurretRoof", Vector3.new(halfTop * 2 - 0.08, 0.04, L0 - 0.08), L(cx, top + 0.02, (rearZ + frontTopZ) / 2), plate:Lerp(Color3.new(0, 0, 0), 0.06))
		rod(gear, "WeldBead", W(cx - halfTop, top + 0.005, frontTopZ), W(cx + halfTop, top + 0.005, frontTopZ), 0.035, seam)
		rod(gear, "WeldBead", W(cx - halfTop, top + 0.005, rearZ), W(cx + halfTop, top + 0.005, rearZ), 0.035, seam)
		for _, sx in { -1, 1 } do rod(gear, "WeldBead", W(cx + sx * halfTop, top + 0.005, frontTopZ), W(cx + sx * halfTop, top + 0.005, rearZ), 0.035, seam) end
		for _, sx in { -1, 1 } do
			disc(gear, "LiftEye", W(cx + sx * (halfTop - 0.12), top + 0.1, rearZ - 0.2), R.LookVector, 0.16, 0.04, seam)
		end
		-- pistol ports on the side plates and the rear plate's stowage rail
		for _, sx in { -1, 1 } do disc(gear, "PistolPort", W(cx + sx * (halfTop + 0.1), deckY + th * 0.48, ring.Z + 0.35), R.RightVector, 0.24, 0.05, seam) end
		for _, sx in { -1, 1 } do rod(gear, "RailPost", W(cx + sx * 0.7, deckY + 0.2, rearZ), W(cx + sx * 0.7, deckY + 0.2, rearZ + 0.1), 0.04, seam) end
		rod(gear, "StowRail", W(cx - 0.78, deckY + 0.2, rearZ + 0.1), W(cx + 0.78, deckY + 0.2, rearZ + 0.1), 0.04, seam)
		-- commander's hatch: collar, lid, hinge; the low ring mount on three posts
		local hc = W(cx + 0.3, top, ring.Z + 0.55)
		disc(gear, "HatchCollar", hc + UP * 0.045, UP, 0.84, 0.05, seam)
		disc(gear, "Hatch", hc + UP * 0.085, UP, 0.74, 0.04, plate)
		rod(gear, "HatchHinge", hc + UP * 0.1 + R.LookVector * -0.34 + R.RightVector * -0.18, hc + UP * 0.1 + R.LookVector * -0.34 + R.RightVector * 0.18, 0.05, seam)
		rod(gear, "HatchGrip", hc + UP * 0.12 + R.LookVector * 0.2 - R.RightVector * 0.08, hc + UP * 0.12 + R.LookVector * 0.2 + R.RightVector * 0.08, 0.03, black)
		local ringPts = {}
		for k = 0, 20 do
			local an = k / 20 * math.pi * 2
			ringPts[k] = hc + UP * 0.13 + R.RightVector * math.cos(an) * 0.5 + R.LookVector * math.sin(an) * 0.5
			if k > 0 then rod(gear, "RingMount", ringPts[k - 1], ringPts[k], 0.05, steel) end
		end
		for k = 0, 2 do
			local an = k / 3 * math.pi * 2 + 0.5
			local p0 = hc + R.RightVector * math.cos(an) * 0.5 + R.LookVector * math.sin(an) * 0.5
			rod(gear, "RingPost", p0, p0 + UP * 0.13, 0.05, steel)
		end
		-- the .50 cal M2 on its carriage at the back of the ring, barrel forward between the boom legs
		local mgX, mgY = cx - 0.01, top + 0.3
		local mgBack = ring.Z + 0.95
		local mp = W(mgX, top + 0.13, ring.Z + 0.55 + math.sqrt(0.25 - (mgX - (cx + 0.3)) ^ 2))
		rod(gear, "MGCarriage", mp, W(mgX, mgY - 0.07, mgBack - 0.1), 0.06, steel)
		mk(gear, "MGCradle", Vector3.new(0.1, 0.05, 0.3), L(mgX, mgY - 0.08, mgBack - 0.12), steel)
		mk(gear, "MGReceiver", Vector3.new(0.12, 0.13, 0.55), L(mgX, mgY, mgBack - 0.275), black)
		mk(gear, "MGCover", Vector3.new(0.1, 0.03, 0.3), L(mgX, mgY + 0.075, mgBack - 0.35), Color3.fromRGB(44, 44, 42))
		rod(gear, "MGJacket", W(mgX, mgY, mgBack - 0.55), W(mgX, mgY, mgBack - 0.85), 0.075, black)
		rod(gear, "MGBarrel", W(mgX, mgY, mgBack - 0.85), W(mgX, mgY, mgBack - 1.6), 0.045, black)
		rod(gear, "MGMuzzle", W(mgX, mgY, mgBack - 1.6), W(mgX, mgY, mgBack - 1.66), 0.065, black)
		for _, sx in { -1, 1 } do rod(gear, "MGGrip", W(mgX + sx * 0.05, mgY, mgBack), W(mgX + sx * 0.05, mgY, mgBack + 0.1), 0.035, black) end
		mk(gear, "MGAmmoCan", Vector3.new(0.1, 0.15, 0.22), L(mgX - 0.12, mgY - 0.03, mgBack - 0.3), Color3.fromRGB(70, 76, 52))
		-- operator's hatch: two doors with hinges and a grab handle
		for _, sz in { -1, 1 } do
			mk(gear, "HatchDoor", Vector3.new(0.6, 0.035, 0.33), L(cx - 0.5, top + 0.06, ring.Z + 0.5 + sz * 0.17), plate:Lerp(Color3.new(0, 0, 0), 0.03))
			rod(gear, "DoorHinge", W(cx - 0.72, top + 0.085, ring.Z + 0.5 + sz * 0.31), W(cx - 0.28, top + 0.085, ring.Z + 0.5 + sz * 0.31), 0.04, seam)
		end
		rod(gear, "DoorGrip", W(cx - 0.6, top + 0.1, ring.Z + 0.5), W(cx - 0.4, top + 0.1, ring.Z + 0.5), 0.03, black)
		-- periscope guards (M6) at the front of the roof
		for _, px in { cx - 0.42, cx + 0.48 } do
			local pc = L(px, top + 0.08, frontTopZ + 0.22)
			mk(gear, "Periscope", Vector3.new(0.22, 0.12, 0.14), pc, seam)
			mk(gear, "PeriscopeGlass", Vector3.new(0.17, 0.06, 0.01), pc * CFrame.new(0, 0.01, -0.075), Color3.fromRGB(28, 34, 38), M.Glass)
			for _, sx in { -1, 1 } do rod(gear, "PeriGuard", (pc * CFrame.new(sx * 0.15, -0.06, -0.12)).Position, (pc * CFrame.new(sx * 0.15, 0.1, -0.12)).Position, 0.025, seam) end
			rod(gear, "PeriGuard", (pc * CFrame.new(-0.15, 0.1, -0.12)).Position, (pc * CFrame.new(0.15, 0.1, -0.12)).Position, 0.025, seam)
		end
		-- the 81 mm M1 mortar (smoke): base bracket on the roof's front left, tube fixed forward at 45 degrees
		local mb = W(cx - 0.71, top, frontTopZ + 0.1)
		mk(gear, "MortarMount", Vector3.new(0.3, 0.1, 0.28), CFrame.fromMatrix(mb + UP * 0.05, R.RightVector, UP), seam)
		local tb0 = mb + UP * 0.14
		local tdirF = (R.LookVector + UP).Unit   -- (forward and up: the root's LookVector is the hull's front)
		rod(gear, "MortarBreech", tb0 - tdirF * 0.06, tb0 + tdirF * 0.12, 0.17, black)
		rod(gear, "Mortar", tb0, tb0 + tdirF * 1.1, 0.12, black)
		rod(gear, "MortarMuzzle", tb0 + tdirF * 1.06, tb0 + tdirF * 1.12, 0.15, black)
		rod(gear, "MortarElev", mb + UP * 0.08 + R.LookVector * 0.12, tb0 + tdirF * 0.45, 0.04, steel)
		-- smoke-round ammunition box and jerrycans on the rear deck
		local ab = L(1.2, surf(1.2, rear - 1.65) + 0.12, rear - 1.65)
		mk(gear, "MortarAmmo", Vector3.new(0.5, 0.24, 0.4), ab, Color3.fromRGB(70, 76, 52))
		mk(gear, "Lid", Vector3.new(0.52, 0.03, 0.42), ab * CFrame.new(0, 0.12, 0), Color3.fromRGB(56, 62, 42))
		mk(gear, "Handle", Vector3.new(0.16, 0.03, 0.03), ab * CFrame.new(0, 0.15, 0), black)
		for k = 0, 2 do local jx = -1.35 + k * 0.22; jerrycan(gear, L(jx, surf(jx, rear - 1.6) + 0.25, rear - 1.6), Color3.fromRGB(70, 78, 52)) end
		-- spare track links laid flat on the glacis (slope measured off the hull): a row of three left of the bow MG,
		-- two between it and the bow fairlead
		for _, row in { { -0.95, front + 0.77, 3 }, { 0.15, front + 0.62, 2 } } do
			local x, zc = row[1], row[2]
			local slope = (surf(x, zc + 0.3) - surf(x, zc - 0.3)) / 0.6
			local cf = R * CFrame.new(x, surf(x, zc), zc) * CFrame.Angles(-math.atan(slope), 0, 0) * CFrame.new(0, 0.035, 0)
			trackLinks(gear, cf, row[3], 0.3, 0.64)
		end
		-- ===== the A-frame boom =====
		-- (feet on the front deck just behind the glacis: on the slope itself the brackets had to be two studs tall)
		local footZ, footY, footX = front + 1.72, deckY + 0.93, 1.45
		local apexZ, apexY = rear + 0.36, deckY + 1.31
		local legEnd = function(sx) return Vector3.new(sx * 0.2, apexY - 0.01, apexZ - 0.15) end
		local function legAt(sx, t)
			local a, b = Vector3.new(sx * footX, footY, footZ), legEnd(sx)
			local q = a:Lerp(b, t); return W(q.X, q.Y, q.Z)
		end
		-- foot brackets: two plates each side welded to the hull corner, a boss and the hinge pin
		for _, sx in { -1, 1 } do
			for _, off in { -0.16, 0.16 } do
				local bx = sx * footX + off
				-- (down to the lowest point of the deck under the plate, so neither end stands in the air)
				local low = math.max(math.min(surf(bx, footZ - 0.22), surf(bx, footZ + 0.22)) - 0.03, deckY - 0.35)
				local hgt = footY + 0.12 - low
				-- a tapered plate: a narrow upright with a gusset wedge before and behind it
				mk(gear, "FootBracket", Vector3.new(0.06, hgt, 0.34), L(bx, low + hgt / 2, footZ), plate)
				for _, fz in { -1, 1 } do
					local gh = hgt * 0.62
					local gw = Instance.new("WedgePart"); gw.Name = "BracketTaper"; gw.Size = Vector3.new(0.06, gh, 0.26)
					gw.CFrame = R * CFrame.new(bx, low + gh / 2, footZ + fz * 0.3) * CFrame.Angles(0, fz < 0 and 0 or math.pi, 0)
					gw.Color = plate; gw.Material = M.Metal; gw.Anchored = true; gw.CanCollide = false; gw.CanTouch = false; gw.Parent = gear
				end
				disc(gear, "BracketBoss", W(bx + (off > 0 and 0.03 or -0.03), footY, footZ), R.RightVector, 0.34, 0.03, seam)
			end
		end
		-- the boom proper (Model "Boom", pivots at its feet; swings up and over the front to work)
		for _, sx in { -1, 1 } do
			local f0 = W(sx * footX, footY, footZ)
			local e = legEnd(sx)
			local e0 = W(e.X, e.Y, e.Z)
			disc(boom, "Hinge", f0, R.RightVector, 0.3, 0.26, seam)
			rod(boom, "HingePin", f0 - R.RightVector * 0.22, f0 + R.RightVector * 0.22, 0.08, black)
			rod(boom, "Leg", f0, e0, 0.22, boomCol)
			rod(boom, "LegCollar", f0:Lerp(e0, 0.035) , f0:Lerp(e0, 0.06), 0.26, seam)
			rod(boom, "LegCollar", f0:Lerp(e0, 0.94), f0:Lerp(e0, 0.965), 0.26, seam)
		end
		for _, t in { 0.12, 0.8 } do
			local a, b = legAt(-1, t), legAt(1, t)
			rod(boom, "Tie", a, b, 0.12, boomCol)
			for _, q in { a, b } do disc(boom, "TieGusset", q, (b - a).Unit, 0.3, 0.05, seam) end
		end
		-- the head: cheek plates either side of the sheave, a crosshead block joining the legs
		local sheC = W(0, apexY, apexZ + 0.05)
		mk(boom, "Crosshead", Vector3.new(0.62, 0.28, 0.2), L(0, apexY, apexZ - 0.15), seam)
		for _, sx in { -1, 1 } do
			mk(boom, "HeadCheek", Vector3.new(0.04, 0.5, 0.52), L(sx * 0.12, apexY, apexZ + 0.02), seam)
		end
		local wheel = disc(boom, "Sheave", sheC, R.RightVector, 0.46, 0.14, steel)
		disc(boom, "Groove", sheC, R.RightVector, 0.38, 0.16, black)
		rod(boom, "SheavePin", sheC - R.RightVector * 0.17, sheC + R.RightVector * 0.17, 0.07, black)
		-- the hook block hangs from the head on its two falls (a Model "Hang" that stays hanging as the boom swings)
		local hang = Instance.new("Model"); hang.Name = "Hang"; hang.Parent = boom
		hang:SetAttribute("HangLocal", Vector3.new(0, apexY, apexZ + 0.05))
		local hookTop = sheC - UP * 0.48
		for _, s2 in { -0.06, 0.06 } do rod(hang, "Cable", sheC + R.RightVector * s2 - UP * 0.2, hookTop + R.RightVector * s2, 0.04, black) end
		hook(hang, hookTop, -R.LookVector)
		-- the hoist line back to the fairlead on the turret rear (re-stretched by Recovery as the boom swings)
		local fair = Vector3.new(cx, top - 0.12, rearZ + 0.09)
		mk(gear, "Fairlead", Vector3.new(0.44, 0.26, 0.12), L(fair.X, fair.Y, fair.Z - 0.03), seam)
		for _, sx in { -1, 1 } do rod(gear, "FairRoller", W(fair.X + sx * 0.12, fair.Y - 0.11, fair.Z + 0.03), W(fair.X + sx * 0.12, fair.Y + 0.11, fair.Z + 0.03), 0.06, steel) end
		local lineTo = Vector3.new(0, apexY - 0.25, apexZ + 0.02)
		local line = rod(boom, "HoistLine", W(fair.X, fair.Y, fair.Z + 0.06), W(lineTo.X, lineTo.Y, lineTo.Z), 0.04, black)
		line:SetAttribute("From", Vector3.new(fair.X, fair.Y, fair.Z + 0.06)); line:SetAttribute("To", lineTo)
		-- once the boom is up and over the front, the line pays out through the bow fairlead instead (a line from the
		-- turret rear would cut through the turret)
		local bowZ = front + 1.05
		local bowY = surf(0, bowZ) + 0.06
		mk(gear, "BowFairlead", Vector3.new(0.5, 0.24, 0.2), L(0, bowY, bowZ), seam)
		for _, sx in { -1, 1 } do rod(gear, "FairRoller", W(sx * 0.13, bowY - 0.1, bowZ - 0.11), W(sx * 0.13, bowY + 0.1, bowZ - 0.11), 0.06, steel) end
		line:SetAttribute("FromFront", Vector3.new(0, bowY + 0.1, bowZ - 0.1))
		-- the travel rest: two posts on the engine deck under the legs, a saddle with rubber pads
		local restZ = rear - 0.39
		local tR = (restZ - footZ) / (apexZ - 0.15 - footZ)
		local lx = footX + (0.2 - footX) * tR
		local ly = footY + (apexY - 0.01 - footY) * tR - 0.11
		for _, sx in { -1, 1 } do
			rod(gear, "RestPost", W(sx * lx, surf(sx * lx, restZ) - 0.02, restZ), W(sx * lx, ly - 0.1, restZ), 0.1, steel)
			mk(gear, "RestPad", Vector3.new(0.26, 0.04, 0.2), L(sx * lx, ly - 0.05, restZ), black, M.Rubber)
		end
		mk(gear, "RestSaddle", Vector3.new(lx * 2 + 0.3, 0.07, 0.16), L(0, ly - 0.105, restZ), steel)
		-- wire tow ropes coiled flat on the rear plate, on hooks, either side of the towing A-frame
		for _, sx in { -1, 1 } do
			-- (hung against the rear plate itself: its face is found by ray-casting, the bounding box sat proud of it)
			local plateZ = backAt(sx * 1.1, 1.65) or rear
			local cc = W(sx * 1.1, 1.65, plateZ + 0.11)
			local u = R.RightVector
			-- (five turns, packed tight and of slightly different sizes, so it reads as a coil of rope, not rings)
			local radii = { 0.33, 0.3, 0.335, 0.31, 0.325 }
			for l = 0, 4 do
				local c2 = cc + R.LookVector * -(l - 2) * 0.04 + UP * (l % 2) * 0.015
				local rr = radii[l + 1]
				local prev
				for k = 0, 20 do
					local an = k / 20 * math.pi * 2
					local pnt = c2 + u * math.cos(an) * rr + UP * math.sin(an) * rr
					if prev then rod(gear, "TowRope", prev, pnt, 0.055, Color3.fromRGB(58, 56, 52)) end
					prev = pnt
				end
			end
			rod(gear, "RopeHook", W(sx * 1.1, 2.02, (backAt(sx * 1.1, 2.02) or plateZ) - 0.02), W(sx * 1.1, 2.02, plateZ + 0.24), 0.05, black)
			disc(gear, "RopeEye", W(sx * 1.1 + sx * 0.36, 1.45, plateZ + 0.09), R.LookVector, 0.16, 0.04, Color3.fromRGB(58, 56, 52))
		end
		-- ===== skin: the plates wear the hull's own texture =====
		-- Every face of the flat plates gets a Texture of the Sherman hull's atlas, scaled so the face shows only a plain
		-- painted-and-weathered patch of it (atlas UV regions, measured off the image), in the hull's Plastic material,
		-- so the new steel reads as the same paint, grime and rust as the hull it's welded to. Round parts can't carry a
		-- Texture cleanly: they take the patch's mean colour.
		local atlas
		for _, p in m:GetDescendants() do
			if p:IsA("MeshPart") and p.TextureID ~= "" and p.Size.Magnitude > 6 and not p:IsDescendantOf(gear) then atlas = p.TextureID; break end
		end
		local PATCH = { Plate = { 0.62, 0.16, 0.1, 0.2 }, Strip = { 0.19, 0.735, 0.18, 0.045 } }
		local function skin(p, patch)
			if not atlas then return end
			local s = p.Size
			for _, face in Enum.NormalId:GetEnumItems() do
				local w, h
				if face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then w, h = s.X, s.Z
				elseif face == Enum.NormalId.Front or face == Enum.NormalId.Back then w, h = s.X, s.Y
				else w, h = s.Z, s.Y end
				-- (a long, low face takes the strip patch; then the largest piece of the patch with the face's own shape,
				--  so the texture is never stretched more one way than the other - stretched, it read as wood grain)
				local r = (patch == "Plate" and w > 2.6 * h) and PATCH.Strip or PATCH[patch]
				local k = math.min(r[3] / w, r[4] / h)
				local t = Instance.new("Texture"); t.Name = "HullSkin"; t.Texture = atlas; t.Face = face
				t.StudsPerTileU = 1 / k; t.StudsPerTileV = 1 / k
				t.OffsetStudsU = r[1] * t.StudsPerTileU; t.OffsetStudsV = r[2] * t.StudsPerTileV
				t.Parent = p
			end
			p.Material = M.Plastic; p.Color = plate
		end
		local SKIN = { FixedTurret = 1, TurretFront = 1, TurretSide = 1, TurretCorner = 1, TurretRoof = 1, FootBracket = 1, BracketTaper = 1,
			HatchDoor = 1, Fairlead = 1, BowFairlead = 1, Crosshead = 1, HeadCheek = 1, MortarMount = 1, Periscope = 1 }
		for _, p in gear:GetDescendants() do
			if p:IsA("BasePart") then
				if SKIN[p.Name] then skin(p, "Plate")
				elseif p.Color == plate or p.Color == seam or p.Color == boomCol then p.Material = M.Plastic end
			end
		end
		skinAll({})
		boom:SetAttribute("PivotLocal", Vector3.new(0, footY, footZ))
		boom:SetAttribute("SwingDeg", -125)
		boom.PrimaryPart = wheel
		towGear(true)
	elseif sp.Style == "T34T" then
		-- T-34-T: a worn-out T-34 converted in the field into a tow tractor. The turret ring plated over and bolted,
		-- with a hatch; a timber platform on the engine deck for the recovery kit under a tarp, fuel drums; heavy tow
		-- cables on the hull's top edges; the unditching log on the rear plate; spare track on the glacis; toolboxes
		-- on the fenders; the tow bar. No crane - they towed.
		local plate, seam = SOLID, SEAM
		local rr = ringR * 0.97
		-- (set down on the lowest point of the deck round the ring: on the highest it stood proud like a manhole cover)
		local ry = lowUnder(ring.X - rr * 0.8, ring.X + rr * 0.8, ring.Z - rr * 0.8, ring.Z + rr * 0.8) + 0.03
		local rc = W(ring.X, ry, ring.Z)
		disc(gear, "RingCover", rc, UP, rr * 2, 0.08, plate:Lerp(Color3.new(0, 0, 0), 0.15))
		for k = 0, 15 do
			local an = k / 16 * math.pi * 2
			disc(gear, "RingBolt", rc + R:VectorToWorldSpace(Vector3.new(math.cos(an) * rr * 0.9, 0.05, math.sin(an) * rr * 0.9)), UP, 0.08, 0.04, seam)
		end
		local hc = rc + R:VectorToWorldSpace(Vector3.new(-0.35, 0.06, 0.1))
		disc(gear, "Hatch", hc, UP, 0.8, 0.05, plate)
		rod(gear, "HatchHinge", hc + R:VectorToWorldSpace(Vector3.new(-0.2, 0.04, 0.38)), hc + R:VectorToWorldSpace(Vector3.new(0.2, 0.04, 0.38)), 0.05, seam)
		rod(gear, "HatchGrip", hc + R:VectorToWorldSpace(Vector3.new(-0.08, 0.06, -0.2)), hc + R:VectorToWorldSpace(Vector3.new(0.08, 0.06, -0.2)), 0.03, black)
		local pz0, pz1 = ring.Z + rr + 0.25, ring.Z + rr + 2.45
		local pw = 2.5
		local py = highUnder(-pw / 2, pw / 2, pz0, pz1) + 0.12
		for _, sx in { -1, 1 } do
			local bx = sx * pw * 0.32
			local by = lowUnder(bx - 0.05, bx + 0.05, pz0, pz1)
			mk(gear, "Bearer", Vector3.new(0.14, py - by, pz1 - pz0), L(bx, (py + by) / 2 - 0.04, (pz0 + pz1) / 2), Color3.fromRGB(96, 74, 50), M.Wood)
		end
		mk(gear, "Platform", Vector3.new(pw, 0.08, pz1 - pz0), L(0, py, (pz0 + pz1) / 2), wood, M.WoodPlanks)
		for _, sx in { -1, 1 } do
			for k = 0, 1 do mk(gear, "SideBoard", Vector3.new(0.06, 0.14, pz1 - pz0), L(sx * pw / 2, py + 0.14 + k * 0.16, (pz0 + pz1) / 2), wood:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15)), M.WoodPlanks) end
			for _, z in { pz0, (pz0 + pz1) / 2, pz1 } do mk(gear, "Stake", Vector3.new(0.07, 0.42, 0.07), L(sx * pw / 2, py + 0.17, z), seam) end
		end
		tarpLoad(gear, L(0.15, py + 0.32, (pz0 + pz1) / 2 + 0.25), Vector3.new(pw * 0.7, 0.55, (pz1 - pz0) * 0.62))
		for _, sx in { -1, 1 } do
			local dc = W(sx * (pw / 2 - 0.3), py + 0.04 + 0.42, pz0 + 0.32)
			rod(gear, "Drum", dc - UP * 0.42, dc + UP * 0.42, 0.5, Color3.fromRGB(66, 76, 54))
			for _, h in { -0.22, 0.22 } do rod(gear, "DrumHoop", dc + UP * (h - 0.015), dc + UP * (h + 0.015), 0.52, Color3.fromRGB(52, 60, 42)) end
			disc(gear, "DrumCap", dc + UP * 0.43, UP, 0.08, 0.03, black)
		end
		local cx = halfW - 0.48
		local cy = highUnder(cx - 0.05, cx + 0.05, ring.Z - 1.4, ring.Z + 2.2) + 0.05
		sideCables(cy, ring.Z - 1.4, ring.Z + 2.2, cx)
		local rp = backAt(0, 1.6) or rear
		local ly = 1.85
		for _, sx in { -1, 1 } do mk(gear, "LogBracket", Vector3.new(0.1, 0.3, 0.3), L(sx * halfW * 0.6, ly - 0.12, rp + 0.13), seam) end
		rod(gear, "Log", W(-halfW + 0.15, ly, rp + 0.22), W(halfW - 0.15, ly, rp + 0.22), 0.36, Color3.fromRGB(96, 76, 52), M.Wood)
		for _, sx in { -1, 1 } do rod(gear, "Chain", W(sx * halfW * 0.6, ly + 0.19, rp + 0.22), W(sx * halfW * 0.6, ly - 0.2, rp + 0.05), 0.04, black) end
		for _, sx in { -1, 1 } do
			local tx, tz = sx * (halfW - 0.25), rp - 1.0
			toolbox(gear, L(tx, surf(tx, tz) + 0.21, tz), Vector3.new(0.4, 0.4, 1.0), seam)
		end
		for _, sx in { -1, 1 } do glacisLinks(sx * 1.0, front + 0.85, 3, 0.6) end
		towBar(rp, 1.15)
		-- (the ring cover is a shade darker than the hull paint: the same texture, tinted down)
		for _, p in gear:GetChildren() do if p.Name == "RingCover" then skin(p, Color3.new(0.85, 0.85, 0.85)) end end
		skinAll({ LogBracket = 1 })
	else
		-- Se-Ri (Type 97 chassis, 1939, three built): the Chi-Ha's gun turret replaced by a small machine-gun turret
		-- (a Model "MGTurret" that Recovery traverses onto enemy infantry), a collapsible jib crane laid back along
		-- the left of the hull clear of the turret, the winch on the rear deck over the engine, tow cables on the
		-- sides, the tow bar.
		local plate, seam = SOLID, SEAM
		local tr = 0.82
		local ty = highUnder(ring.X - tr, ring.X + tr, ring.Z - tr, ring.Z + tr) - 0.02
		local tc = W(ring.X, ty, ring.Z)
		disc(gear, "TurretCollar", tc + UP * 0.03, UP, tr * 2 + 0.24, 0.07, seam)
		local tur = Instance.new("Model"); tur.Name = "MGTurret"; tur.Parent = gear
		local th = 0.5
		disc(tur, "TurretBody", tc + UP * (0.07 + th / 2), UP, tr * 2, th, plate)
		disc(tur, "TurretBand", tc + UP * (0.07 + th - 0.03), UP, tr * 2 + 0.05, 0.05, seam)
		disc(tur, "TurretRoof", tc + UP * (0.07 + th + 0.03), UP, tr * 2 - 0.12, 0.06, plate)
		local rt = tc + UP * (0.07 + th + 0.06)
		disc(tur, "Hatch", rt + R:VectorToWorldSpace(Vector3.new(0.12, 0.02, 0.18)), UP, 0.56, 0.04, plate)
		rod(tur, "HatchHinge", rt + R:VectorToWorldSpace(Vector3.new(-0.05, 0.04, 0.44)), rt + R:VectorToWorldSpace(Vector3.new(0.3, 0.04, 0.44)), 0.04, seam)
		for k = 0, 5 do
			local an = math.rad(-90 + k * 60)
			local cen = tc + UP * (0.07 + th * 0.62)
			local p = cen + R:VectorToWorldSpace(Vector3.new(math.cos(an) * (tr + 0.005), 0, math.sin(an) * (tr + 0.005)))
			mk(tur, "VisionSlit", Vector3.new(0.18, 0.03, 0.01), CFrame.lookAt(p, p + (p - cen)), Color3.fromRGB(20, 20, 18))
		end
		for k = 0, 15 do
			local an = k / 16 * math.pi * 2
			disc(tur, "Rivet", tc + UP * (0.07 + th * 0.2) + R:VectorToWorldSpace(Vector3.new(math.cos(an) * (tr + 0.005), 0, math.sin(an) * (tr + 0.005))), R:VectorToWorldSpace(Vector3.new(math.cos(an), 0, math.sin(an))), 0.05, 0.02, seam)
		end
		local my = 0.07 + th * 0.45
		local ball = tc + UP * my + R.LookVector * (tr + 0.02)
		disc(tur, "MGBall", ball, R.LookVector, 0.26, 0.12, seam)
		rod(tur, "MGJacket", ball, ball + R.LookVector * 0.35, 0.07, black)
		rod(tur, "MGBarrel", ball + R.LookVector * 0.35, ball + R.LookVector * 0.62, 0.035, black)
		mk(tur, "MGMuzzle", Vector3.new(0.05, 0.05, 0.05), CFrame.new(ball + R.LookVector * 0.64) * R.Rotation, black)
		tur:SetAttribute("PivotLocal", Vector3.new(ring.X, ty, ring.Z))
		local fx = -halfW * 0.5
		local fz = front + 1.55
		local fb = surf(fx, fz)
		local fy = math.max(fb + 0.55, ty + 0.62)
		for _, off in { -0.12, 0.12 } do
			local low = math.min(surf(fx + off, fz - 0.17), surf(fx + off, fz + 0.17)) - 0.02
			mk(gear, "FootBracket", Vector3.new(0.05, fy + 0.1 - low, 0.34), L(fx + off, (fy + 0.1 + low) / 2, fz), plate)
		end
		local az = rear - 1.0
		local apex = Vector3.new(fx - 0.1, fy + 0.4, az)
		local wz = rear - 1.75
		local wy = surf(0.3, wz) + 0.3
		winch(W(0.3, wy, wz), 1.0, 0.42)
		local nose = Vector3.new(fx, surf(fx, front + 0.6) + 0.12, front + 0.6)
		mk(gear, "BowFairlead", Vector3.new(0.34, 0.2, 0.18), L(nose.X, nose.Y - 0.02, nose.Z), seam)
		tubeJib(Vector3.new(fx, fy, fz), apex, 0.16, Vector3.new(0.3, wy + 0.25, wz), -115, plate:Lerp(Color3.new(0, 0, 0), 0.06), nose + Vector3.new(0, 0.1, 0), 0.08)
		local rz = az - 0.25
		local rb = surf(apex.X, rz)
		local ryT = fy + (apex.Y - fy) * (rz - fz) / (az - fz) - 0.08 - 0.03
		rod(gear, "JibRest", W(apex.X, rb - 0.02, rz), W(apex.X, ryT, rz), 0.09, steel)
		mk(gear, "RestSaddle", Vector3.new(0.3, 0.05, 0.14), L(apex.X, ryT, rz), black, M.Rubber)
		local cx = halfW - 0.3
		local cy = highUnder(cx - 0.05, cx + 0.05, front + 2.6, rear - 2.6) + 0.05
		sideCables(cy, front + 2.6, rear - 2.6, cx)
		toolbox(gear, L(halfW - 0.22, surf(halfW - 0.22, rear - 1.2) + 0.18, rear - 1.2), Vector3.new(0.34, 0.34, 0.8), seam)
		local rp = backAt(0, 1.2) or rear
		towBar(rp, 0.95)
		skinAll({ FootBracket = 1, BowFairlead = 1, HeadCheek = 1 })
		for _, p in tur:GetDescendants() do if p:IsA("BasePart") and (p.Color == SOLID or p.Color == SEAM) then p.Material = M.Plastic end end
	end
	-- (gear parts: anchored like the rest of the template; welded to the hull when the vehicle is rigged)
	for _, d in gear:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanTouch = false end end
	-- attributes the rest of the game reads
	m:SetAttribute("TankId", "ARV_" .. nation); m:SetAttribute("Short", sp.Name); m:SetAttribute("Type", "Recovery")
	m:SetAttribute("Rarity", "Support")
	m.PrimaryPart = root
	m.Parent = nil   -- (it was in the workspace only so the hull could be ray-cast)
	return m
end

function B.BuildAll()
	local VT = game.ServerStorage:FindFirstChild("VehicleTemplates")
	for nation in SPECS do
		local old = VT:FindFirstChild("ARV_" .. nation); if old then old:Destroy() end
		local m = B.Build(nation)
		m.Parent = VT
	end
end
return B
