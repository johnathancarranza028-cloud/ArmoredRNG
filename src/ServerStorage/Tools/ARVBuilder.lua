--[[
	ARVBuilder — builds each nation's armoured recovery vehicle from one of its tank hulls (turret off,
	recovery gear on). Output: ServerStorage.VehicleTemplates.ARV_<nation>, rigged by EnemyArmor as a soft unit.
	  Germany  Bergepanther  (Panther hull: open wooden superstructure, derrick crane, big rear spade)
	  US       M32 TRV       (Sherman hull: fixed turret, A-frame boom laid back over the hull, winch)
	  USSR     T-34-T        (T-34 hull: deck plate, tarp-covered stowage box, light jib crane)
	  Japan    Se-Ri         (Chi-Ha hull: small box cab, jib crane)
	The crane boom is a Model named "Boom" pivoting at its foot (attribute PivotLocal) so the server can swing it
	down over a wreck while it works.
]]
local B = {}
local SPECS = {
	Germany = { Hull = "Panther_Small", Name = "Bergepanther", Style = "Berge", Col = Color3.fromRGB(176, 156, 104) },
	US = { Hull = "M4S_Small", Name = "M32 TRV", Style = "M32", Col = Color3.fromRGB(86, 92, 60) },
	USSR = { Hull = "T34_Small", Name = "T-34-T", Style = "T34T", Col = Color3.fromRGB(74, 90, 56) },
	Japan = { Hull = "ChiHa_Small", Name = "Se-Ri", Style = "SeRi", Col = Color3.fromRGB(122, 112, 78) },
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
	local function trackLinks(parent, cf, n, along)
		for k = 0, n - 1 do
			local c = cf * CFrame.new(0, 0, (k - (n - 1) / 2) * along)
			mk(parent, "Link", Vector3.new(0.75, 0.06, along * 0.9), c, Color3.fromRGB(58, 56, 52), M.Metal)
			mk(parent, "Grouser", Vector3.new(0.75, 0.06, 0.05), c * CFrame.new(0, 0.05, 0), Color3.fromRGB(50, 48, 45), M.Metal)
			mk(parent, "Pin", Vector3.new(0.82, 0.04, 0.04), c * CFrame.new(0, -0.02, along * 0.45), black)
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
	local function towGear()
		for _, sx in { -1, 1 } do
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
	-- the old turret ring, plated over and bolted down
	disc(gear, "RingCover", W(ring.X, deckY + 0.05, ring.Z), UP, ringR * 2, 0.1, hullCol)
	for k = 0, 11 do
		local an = k / 12 * math.pi * 2
		disc(gear, "RingBolt", W(ring.X + math.cos(an) * ringR * 0.88, deckY + 0.11, ring.Z + math.sin(an) * ringR * 0.88), UP, 0.08, 0.05, dark)
	end
	if sp.Style == "Berge" then
		-- Bergepanther: an open box of armour plate with a timber extension, around the old turret ring
		local bw, bl, bh, th = halfW * 1.55, 3.9, 0.6, 0.5
		local cz = ring.Z + 0.25
		for _, sx in { -1, 1 } do
			mk(gear, "BoxSide", Vector3.new(0.1, bh, bl), R * CFrame.new(sx * bw / 2, deckY + bh / 2, cz) * CFrame.Angles(0, 0, sx * math.rad(-6)), hullCol)
			for k = 0, 2 do
				mk(gear, "Plank", Vector3.new(0.07, 0.15, bl * 0.98), R * CFrame.new(sx * (bw / 2 + 0.02), deckY + bh + 0.08 + k * 0.17, cz), wood:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15)), M.WoodPlanks)
			end
			for _, z in { -bl / 2, -bl / 6, bl / 6, bl / 2 } do mk(gear, "Post", Vector3.new(0.09, bh + th + 0.05, 0.09), R * CFrame.new(sx * bw / 2, deckY + (bh + th) / 2, cz + z), dark) end
		end
		mk(gear, "BoxFront", Vector3.new(bw, bh, 0.1), R * CFrame.new(0, deckY + bh / 2, cz - bl / 2) * CFrame.Angles(math.rad(10), 0, 0), hullCol)
		for k = 0, 2 do mk(gear, "Plank", Vector3.new(bw * 0.98, 0.15, 0.07), R * CFrame.new(0, deckY + bh + 0.08 + k * 0.17, cz - bl / 2 - 0.02), wood:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15)), M.WoodPlanks) end
		mk(gear, "BoxRear", Vector3.new(bw, bh * 0.75, 0.1), R * CFrame.new(0, deckY + bh * 0.37, cz + bl / 2), hullCol)
		rod(gear, "TopRail", W(-bw / 2, deckY + bh + th, cz - bl / 2), W(bw / 2, deckY + bh + th, cz - bl / 2), 0.06, dark)
		-- inside: a tarp over the load, jerrycans, a toolbox
		tarpLoad(gear, R * CFrame.new(0.2, deckY + 0.38, cz + 0.8), Vector3.new(bw * 0.62, 0.6, 1.6))
		for k = 0, 3 do jerrycan(gear, R * CFrame.new(-bw / 2 + 0.3 + k * 0.22, deckY + 0.27, cz - 1.25), Color3.fromRGB(64, 70, 52)) end
		toolbox(gear, R * CFrame.new(bw / 4, deckY + 0.2, cz - 1.15), Vector3.new(0.8, 0.38, 0.45), dark)
		-- the big earth spade at the rear, raised: ribbed plate, teeth, hinge tube, the arms
		local sp0 = R * CFrame.new(0, 1.55, rear + 0.38) * CFrame.Angles(math.rad(-18), 0, 0)
		mk(gear, "Spade", Vector3.new(halfW * 1.9, 1.25, 0.16), sp0, dark)
		for k = -2, 2 do mk(gear, "SpadeRib", Vector3.new(0.1, 1.2, 0.22), sp0 * CFrame.new(k * halfW * 0.4, 0, 0.1), dark:Lerp(Color3.new(0, 0, 0), 0.1)) end
		for k = -3, 3 do
			local tooth = Instance.new("WedgePart"); tooth.Name = "SpadeTooth"; tooth.Size = Vector3.new(0.22, 0.28, 0.14)
			tooth.CFrame = sp0 * CFrame.new(k * halfW * 0.27, -0.72, 0) * CFrame.Angles(math.rad(180), 0, 0); tooth.Color = black; tooth.Material = M.Metal
			tooth.Anchored = true; tooth.CanCollide = false; tooth.CanTouch = false; tooth.Parent = gear
		end
		rod(gear, "SpadeHinge", W(-halfW * 0.9, 2.1, rear + 0.1), W(halfW * 0.9, 2.1, rear + 0.1), 0.2, black)
		for _, sx in { -1, 1 } do rod(gear, "SpadeArm", W(sx * halfW * 0.82, 1.5, rear - 1.7), W(sx * halfW * 0.82, 1.15, rear + 0.32), 0.17, steel) end
		winch(W(0, deckY + 0.32, cz + bl / 2 + 0.55), halfW * 1.1, 0.5)
		trackLinks(gear, R * CFrame.new(0, deckY - 0.35, front + 0.9) * CFrame.Angles(math.rad(-50), 0, 0), 4, 0.32)
		-- derrick crane on the front deck
		addBoom(front + 1.7, deckY + 0.1, 0.48, 2.5, 2.5, 0.07, 0.3)
		towGear()
	elseif sp.Style == "M32" then
		-- M32: the fixed turret, a welded box with bevelled faces, cupola, the 81 mm mortar
		local tw, tl, th = ringR * 2.05, ringR * 2.25, 1.05
		local tc = R * CFrame.new(ring.X, deckY + th / 2, ring.Z)
		mk(gear, "FixedTurret", Vector3.new(tw, th, tl), tc, hullCol)
		mk(gear, "TurretRoof", Vector3.new(tw * 0.92, 0.08, tl * 0.92), tc * CFrame.new(0, th / 2 + 0.04, 0), dark)
		mk(gear, "TurretBevel", Vector3.new(tw, 0.5, 0.8), tc * CFrame.new(0, th / 2 - 0.12, -tl / 2 - 0.18) * CFrame.Angles(math.rad(38), 0, 0), hullCol)
		for _, sx in { -1, 1 } do mk(gear, "SideBevel", Vector3.new(0.6, 0.5, tl * 0.95), tc * CFrame.new(sx * (tw / 2 + 0.1), th / 2 - 0.12, 0) * CFrame.Angles(0, 0, sx * math.rad(-38)), hullCol) end
		local cup = (tc * CFrame.new(tw * 0.24, th / 2 + 0.2, tl * 0.15)).Position
		disc(gear, "Cupola", cup, UP, 0.75, 0.3, dark)
		for k = 0, 5 do
			local an = k / 6 * math.pi * 2
			mk(gear, "Periscope", Vector3.new(0.12, 0.12, 0.08), CFrame.lookAt(cup + R:VectorToWorldSpace(Vector3.new(math.cos(an) * 0.33, 0.08, math.sin(an) * 0.33)), cup + UP * 0.08) , black)
		end
		disc(gear, "Hatch", cup + UP * 0.17, UP, 0.62, 0.05, hullCol)
		local mz = (tc * CFrame.new(-tw * 0.22, 0.1, -tl / 2 - 0.35)).Position
		rod(gear, "Mortar", mz, mz - R.LookVector * 0.9 + UP * 0.12, 0.26, black)
		disc(gear, "MortarMount", mz + R.LookVector * 0.05, R.LookVector, 0.5, 0.18, dark)
		-- the A-frame boom: hinged at the front, laid back over the hull onto its rest
		local footZ = front + 0.9
		addBoom(footZ, deckY - 0.05, halfW * 0.85, -(rear - footZ - 0.7), 1.35, 0.08, 0.34)
		mk(gear, "BoomRest", Vector3.new(0.22, 1.15, 0.22), R * CFrame.new(0, deckY + 0.57, rear - 0.65), steel)
		mk(gear, "RestSaddle", Vector3.new(halfW * 1.8, 0.12, 0.3), R * CFrame.new(0, deckY + 1.15, rear - 0.65), steel)
		-- the 60,000 lb winch behind the turret
		winch(W(0, deckY + 0.4, ring.Z + tl / 2 + 0.6), halfW * 1.25, 0.62)
		for _, sx in { -1, 1 } do toolbox(gear, R * CFrame.new(sx * (halfW - 0.3), deckY + 0.18, front + 2.3), Vector3.new(0.5, 0.34, 1.0), dark) end
		for k = 0, 2 do jerrycan(gear, R * CFrame.new(-halfW + 0.4 + k * 0.22, deckY + 0.26, rear - 1.6), Color3.fromRGB(70, 78, 52)) end
		trackLinks(gear, R * CFrame.new(0, deckY - 0.3, front + 0.75) * CFrame.Angles(math.rad(-56), 0, 0), 5, 0.3)
		towGear()
	elseif sp.Style == "T34T" then
		-- T-34-T: hatch over the old ring, a timber platform with a tarp-covered load, logs, a jib crane
		mk(gear, "HatchPlate", Vector3.new(ringR * 1.1, 0.06, ringR * 0.9), R * CFrame.new(ring.X, deckY + 0.13, ring.Z - 0.1), dark)
		for _, sx in { -1, 1 } do mk(gear, "HatchHandle", Vector3.new(0.05, 0.08, 0.3), R * CFrame.new(ring.X + sx * ringR * 0.35, deckY + 0.2, ring.Z - 0.1), black) end
		local pz = ring.Z + deckLen * 0.45
		local pw, pl = halfW * 1.6, deckLen * 0.9
		mk(gear, "Platform", Vector3.new(pw, 0.12, pl), R * CFrame.new(0, deckY + 0.06, pz), wood, M.WoodPlanks)
		for _, sx in { -1, 1 } do
			for k = 0, 1 do mk(gear, "SideBoard", Vector3.new(0.07, 0.16, pl), R * CFrame.new(sx * pw / 2, deckY + 0.2 + k * 0.18, pz), wood:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15)), M.WoodPlanks) end
			for _, z in { -pl / 2, 0, pl / 2 } do mk(gear, "Stake", Vector3.new(0.08, 0.5, 0.08), R * CFrame.new(sx * pw / 2, deckY + 0.25, pz + z), dark) end
		end
		tarpLoad(gear, R * CFrame.new(0, deckY + 0.42, pz), Vector3.new(pw * 0.85, 0.65, pl * 0.8))
		-- two logs chained across the rear (for unditching)
		for k = 0, 1 do
			local lz = rear - 0.15 - k * 0.42
			rod(gear, "Log", W(-halfW * 0.98, deckY - 0.05, lz), W(halfW * 0.98, deckY - 0.05, lz), 0.36, Color3.fromRGB(96, 76, 52), M.Wood)
		end
		for _, sx in { -0.6, 0.6 } do mk(gear, "Chain", Vector3.new(0.06, 0.5, 0.95), R * CFrame.new(sx * halfW, deckY + 0.05, rear - 0.36), black, M.Metal) end
		for _, sx in { -1, 1 } do toolbox(gear, R * CFrame.new(sx * (halfW + 0.05), deckY - 0.35, rear - 2.6), Vector3.new(0.42, 0.42, 1.1), dark) end
		trackLinks(gear, R * CFrame.new(0, deckY - 0.45, front + 0.85) * CFrame.Angles(math.rad(-60), 0, 0), 4, 0.32)
		-- jib crane: one truss jib up from the front deck, held back by stays, hand winch at its foot
		local ap = addBoom(front + 1.4, deckY + 0.05, 0.32, 2.1, 2.3, 0.06, 0.26)
		for _, sx in { -1, 1 } do rod(boom, "Stay", ap, W(sx * halfW * 0.7, deckY + 0.12, ring.Z + 0.6), 0.035, black) end
		winch(W(0, deckY + 0.28, front + 2.15), 0.9, 0.38)
		towGear()
	else
		-- Se-Ri: a small armoured cab, a jib crane, stowage
		local cw, cl, ch = ringR * 1.9, ringR * 2.0, 0.85
		local cc = R * CFrame.new(ring.X, deckY + ch / 2, ring.Z)
		mk(gear, "Cab", Vector3.new(cw, ch, cl), cc, hullCol)
		mk(gear, "CabRoof", Vector3.new(cw * 1.04, 0.08, cl * 1.04), cc * CFrame.new(0, ch / 2 + 0.04, 0), dark)
		mk(gear, "CabSlope", Vector3.new(cw, 0.45, 0.6), cc * CFrame.new(0, ch / 2 - 0.15, -cl / 2 - 0.12) * CFrame.Angles(math.rad(40), 0, 0), hullCol)
		for _, sx in { -1, 1 } do mk(gear, "Slit", Vector3.new(0.3, 0.05, 0.02), cc * CFrame.new(sx * cw * 0.25, 0.15, -cl / 2 - 0.01), black) end
		disc(gear, "Hatch", (cc * CFrame.new(0, ch / 2 + 0.1, 0.2)).Position, UP, 0.6, 0.06, dark)
		local ap = addBoom(front + 1.2, deckY + 0.05, 0.3, 1.9, 2.0, 0.055, 0.24)
		rod(boom, "Stay", ap, W(0, deckY + ch, ring.Z), 0.035, black)
		tarpLoad(gear, R * CFrame.new(0, deckY + 0.3, rear - 1.0), Vector3.new(halfW * 1.3, 0.5, 1.3))
		for k = 0, 1 do jerrycan(gear, R * CFrame.new(halfW - 0.25, deckY + 0.26, rear - 1.9 - k * 0.42), Color3.fromRGB(96, 92, 62)) end
		toolbox(gear, R * CFrame.new(-halfW + 0.25, deckY + 0.18, rear - 2.0), Vector3.new(0.36, 0.34, 0.8), dark)
		towGear()
	end
	-- (gear parts: anchored like the rest of the template; welded to the hull when the vehicle is rigged)
	for _, d in gear:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanTouch = false end end
	-- attributes the rest of the game reads
	m:SetAttribute("TankId", "ARV_" .. nation); m:SetAttribute("Short", sp.Name); m:SetAttribute("Type", "Recovery")
	m:SetAttribute("Rarity", "Support")
	m.PrimaryPart = root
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
