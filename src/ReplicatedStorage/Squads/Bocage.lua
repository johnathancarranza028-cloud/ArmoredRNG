--[==[
	Bocage - the Normandy hedgerow, built the one way everywhere (maps, camps, films). 11 Dec 2026.
	Spec: "07 Maps and World/Hedgehogs and Hedges 2026-12-11" section 3a (Historian; Combat Lessons No. 4,
	Breakout and Pursuit ch. 1, Busting the Bocage).

	A real bocage hedge is an earth bank (1.2-1.8 m high, 2.4-3.0 m wide at the foot: about 2 x 3.6 studs here) with a
	rounded top, a ditch along one or both sides, and on top a dense ragged hedge of hawthorn, hazel and bramble, with an
	oak standard or a pollard (a knobbly trunk cut back at head height, a brush of straight shoots) every 7-20 studs.
	The hedges join into a network: every field is closed by banks that meet at corners and T-junctions, with one
	opening (owner call: about 6 studs) and sunken lanes between pairs of hedges.

	Bocage.Leg(parent, a, b, opts) -> Model "Hedgerow" (attributes Hedge, Bocage)   one straight hedgerow
		a, b         ends on the ground (X/Z; Y used only when there is no opts.Ground)
		opts.CapA / CapB  how each end finishes: "S" slope down (a field opening, an open end), "R" the same in raw torn
		             loam (a gap a Rhino hedgecutter tore), "F" a flat end (butting against another bank, or the
		             map-edge berm), "C" a flat end at a field corner (may carry a corner oak)
		opts.Ground(p: Vector3) -> y, onPart   the ground under p (nil: flat at min(a.Y, b.Y)); onPart = a Part's top
		             (never sink a bank into a part), otherwise terrain (the bank may sit a little into it)
		opts.Rng       Random (default: from the position)
		opts.Collide   bank solid (default true; films pass false)
		opts.TankWalls folder for invisible tanks-only walls over the bank (CollisionGroup TankWall, CanQuery off:
		               shells and sight pass, infantry walk over); nil = none
		opts.NoGo      folder for the path-finder's TankNoGo volumes along the bank (cost 40); nil = none
		opts.Trees     standards on (default true); opts.TreeGap {min, max} (default 7-20)
		opts.Bank      false: hedge only, on whatever the ground is (an existing raised bank)
		opts.Ditch     -1 / 1 the side of the ditch (local -Z / +Z), 2 both, 0 none (default random side)
		opts.Season    "Summer" (default) or "Winter" (leafless: no leaf shrubs, bare twigs and stems only)
		opts.W, opts.H bank width at the foot (3.4-3.8) and height (1.8-2.25)
	Bocage.Segment(parent, a, b, opts)   the old single hedgerow (both ends sloped): Leg with CapA = CapB = "S"
	Bocage.Network(area, layout, opts)   a whole baked field network (ServerStorage.Tools.BocageFields[front]):
		layout.Legs  { {ax, az, bx, bz, capA, capB, ditch, seed}, ... }   X/Z relative to opts.Origin
		layout.Gaps  { {x, z, dx, dz, style, fieldSide}, ... }   worn earth in each opening (style Plain / Gate / Torn)
		layout.Lanes { {ax, az, bx, bz}, ... }   the floor of each sunken lane
	Performance (11 Dec 2026): the hedge is built mostly from Shrub6 / Shrub3 crowns (about 0.3k triangles on screen
	each) with Shrub5 and a few Shrub7 as accents. Shrub1, Plant2 and Grass2 are left out: they are see-through by a
	hair (Transparency 0.02-0.4, for their leaf cut-outs), so every copy is its own draw call (measured: about 400 extra
	draw calls over Normandy's network). Low growth, weeds, shoots, ditches and gap earth cast no shadow and take no ray
	queries; of the bank only the two side slopes cast shadows; banks are long merged pieces (5 parts per 16-28 studs).
]==]
local Bocage = {}

local CP = script.Parent:WaitForChild("CutsceneProps")

local GRASS = Color3.fromRGB(88, 112, 58)    -- bank grass (July)
local GRASS2 = Color3.fromRGB(76, 102, 50)
local LOAM = Color3.fromRGB(104, 84, 62)     -- raw loam on the crown and where it's worn
local DITCH = Color3.fromRGB(78, 68, 50)
local BARK = Color3.fromRGB(70, 60, 50)
local SHOOT = Color3.fromRGB(92, 82, 62)

-- every prop's native box, measured once: offset of the box bottom-centre from the pivot, and the height
local native = {}
local function measure(name)
	local n = native[name]
	if n then return n end
	local src = CP:FindFirstChild(name)
	if not src then return nil end
	local cf, size = src:GetBoundingBox()
	local piv = src:GetPivot()
	n = { Bottom = piv:PointToObjectSpace(cf.Position - Vector3.new(0, size.Y / 2, 0)), H = size.Y, W = math.max(size.X, size.Z), Scale = src:GetScale() }
	native[name] = n
	return n
end

-- a real plant model from CutsceneProps, scaled to height h, its box bottom-centre on p
-- (opts: Shadow false = no shadow; Query false = rays pass; Fidelity = a RenderFidelity for its meshes)
local function plant(parent, name, p, h, yaw, tilt, rng, o)
	local n = measure(name)
	if not n then return nil end
	local m = CP[name]:Clone()
	local k = h / n.H
	m:ScaleTo(n.Scale * k)
	local rot = CFrame.Angles(0, yaw, 0)
	if tilt and tilt > 0 then rot = rot * CFrame.Angles(math.rad(rng:NextNumber(-tilt, tilt)), 0, math.rad(rng:NextNumber(-tilt, tilt))) end
	local piv = CFrame.new(p) * rot * CFrame.new(-n.Bottom * k)
	m:PivotTo(piv)
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = true; q.CanCollide = false; q.CanTouch = false
			if o then
				if o.Shadow == false then q.CastShadow = false end
				if o.Query == false then q.CanQuery = false end
				if q:IsA("MeshPart") then
					if o.Fidelity then pcall(function() q.RenderFidelity = o.Fidelity end) end
					if o.Box then pcall(function() q.CollisionFidelity = Enum.CollisionFidelity.Box end) end
				end
			end
		end
	end
	m.Parent = parent
	return m
end
Bocage.Plant = plant

local function part(parent, cls, name, size, cf, col, mat, collide)
	local p = Instance.new(cls)
	p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat
	p.Anchored = true; p.CanCollide = collide; p.CanTouch = false
	if cls == "Part" then p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth end
	p.Parent = parent
	return p
end
local function deco(p) p.CanCollide = false; p.CanQuery = false; p.CastShadow = false; return p end

-- a pollard: a knobbly trunk cut back at 2-2.7 studs, the boll, and a brush of straight shoots (leafy in summer)
local function pollard(parent, p, rng, winter)
	local m = Instance.new("Model"); m.Name = "Pollard"
	local th = rng:NextNumber(2.0, 2.7)
	local d = rng:NextNumber(0.9, 1.25)
	local lean = CFrame.Angles(math.rad(rng:NextNumber(-4, 4)), rng:NextNumber(0, 6.28), math.rad(rng:NextNumber(-4, 4)))
	local base = CFrame.new(p) * lean
	part(m, "Part", "Trunk", Vector3.new(th, d, d), base * CFrame.new(0, th / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), BARK, Enum.Material.Wood, false).Shape = Enum.PartType.Cylinder
	local bd = d * 1.35
	part(m, "Part", "Boll", Vector3.new(0.55, bd, bd), base * CFrame.new(0, th + 0.275, 0) * CFrame.Angles(0, 0, math.pi / 2), BARK:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.Wood, false).Shape = Enum.PartType.Cylinder
	local top = th + 0.55
	local shoots = winter and rng:NextInteger(4, 5) or 3      -- (in leaf the crown hides most of them)
	for i = 1, shoots do
		local a = (i / shoots) * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
		local r = bd * 0.32
		local len = rng:NextNumber(2.6, 4.2)
		local tiltA = math.rad(rng:NextNumber(8, 24))
		local foot = base * CFrame.new(math.cos(a) * r, top, math.sin(a) * r)
		local dir = CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -tiltA)   -- leaning outward
		deco(part(m, "Part", "Shoot", Vector3.new(0.08, len, 0.08), foot * dir * CFrame.new(0, len / 2, 0), SHOOT, Enum.Material.Wood, false))
	end
	if not winter then
		-- (a brush of leafy shoots: Shrub6's open multi-stem crown, not the heavy Shrub7 lump)
		plant(m, "Shrub6", (base * CFrame.new(0, top - 0.9, 0)).Position, rng:NextNumber(3.6, 4.6), rng:NextNumber(0, 6.28), 5, rng, { Box = true, Query = false })
	end
	m.Parent = parent
	return m
end
Bocage.Pollard = pollard

-- bare winter stems: a tangle of thin straight twigs (Moscow, the Ardennes, Vienna in March)
local function twigs(parent, p, h, rng)
	local m = Instance.new("Model"); m.Name = "BareShrub"
	-- (a fan of thin stems from one rootstock, splaying 15-45 deg; feet on a small ring so no two stems touch)
	local n = rng:NextInteger(5, 7)
	local a0 = rng:NextNumber(0, 6.28)
	for i = 1, n do
		local a = a0 + (i / n) * math.pi * 2 + rng:NextNumber(-0.25, 0.25)
		local r = 0.12 + rng:NextNumber(0, 0.1)
		local len = h * rng:NextNumber(0.7, 1.15)
		local foot = CFrame.new(p + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
		local dir = CFrame.Angles(0, -a, 0) * CFrame.Angles(0, 0, -math.rad(rng:NextNumber(15, 45)))
		local c = Color3.fromRGB(74, 60, 52):Lerp(Color3.fromRGB(116, 96, 82), rng:NextNumber())
		local t = 0.045 + h * 0.004
		part(m, "Part", "Twig", Vector3.new(t, len, t), foot * dir * CFrame.new(0, len / 2, 0), c, Enum.Material.Wood, false).CastShadow = false
	end
	m.Parent = parent
	return m
end
Bocage.Twigs = twigs

-- the hedge on the bank: hawthorn and hazel crowns packed tight (Shrub6 / Shrub3 sunk to their crowns), dense
-- holly-and-bramble lumps (Shrub5, Shrub7) as accents; all of them opaque, so the copies draw instanced
-- { name, weight, sink (share of the model's height buried in the hedge / bank), min, max height above the crown }
local HEDGE = {
	{ "Shrub6", 38, 0.38 },
	{ "Shrub3", 28, 0.36 },
	{ "Shrub7", 7, 0.08 },      -- (the densest, but 6.5k triangles a bush: used sparingly)
	{ "Shrub5", 15, 0.3 },
	{ "Shrub6", 13, 0.45 },     -- (a low, wide one: laid hedge)
}
local HEDGE_W = 0; for _, e in HEDGE do HEDGE_W += e[2] end
local function pickHedge(rng, last)
	for _ = 1, 4 do
		local r = rng:NextNumber() * HEDGE_W
		for _, e in HEDGE do
			r -= e[2]
			if r <= 0 then if e ~= last then return e end break end
		end
	end
	return HEDGE[1]
end
local FACE = { "Fern1", "Fern2", "Fern1", "Fern3" }                      -- bank face (bracken and hart's-tongue)

-- one straight hedgerow (see the header)
function Bocage.Leg(parent: Instance, a: Vector3, b: Vector3, opts)
	opts = opts or {}
	local rng = opts.Rng or Random.new(math.floor(a.X * 7 + a.Z * 13 + b.X * 3))
	local winter = opts.Season == "Winter"
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	local L = flat.Magnitude
	if L < 1.5 then return nil end
	local dir = flat.Unit
	local acr = Vector3.new(-dir.Z, 0, dir.X)                     -- local +Z (the frame's Z = X cross Y)
	local mid = Vector3.new((a.X + b.X) / 2, 0, (a.Z + b.Z) / 2)
	local function at(x, y, z) return CFrame.fromMatrix(mid + dir * x + acr * z + Vector3.new(0, y, 0), dir, Vector3.yAxis) end
	local function wpos(x, z) return mid + dir * x + acr * z end
	local y0 = math.min(a.Y, b.Y)
	local function ground(x, z)
		if opts.Ground then
			local y, onPart = opts.Ground(wpos(x, z))
			if y then return y, onPart end
		end
		return y0, false
	end
	local m = Instance.new("Model"); m.Name = "Hedgerow"; m:SetAttribute("Hedge", true); m:SetAttribute("Bocage", true)
	local collide = opts.Collide ~= false
	local bank = opts.Bank ~= false
	local capA, capB = opts.CapA or "S", opts.CapB or "S"
	local W = opts.W or rng:NextNumber(3.4, 3.8)
	local H = opts.H or rng:NextNumber(1.8, 2.25)
	-- the crest line the hedge stands on: list of { x0, x1, y } (piece by piece)
	local crest = {}
	local function crestY(x)
		for _, c in crest do if x >= c[1] - 0.01 and x <= c[2] + 0.01 then return c[3] end end
		local best, bd = nil, 1e9
		for _, c in crest do local d = math.min(math.abs(x - c[1]), math.abs(x - c[2])); if d < bd then bd = d; best = c[3] end end
		return best or (ground(x, 0) + 0.0)
	end
	-- (2.8 studs of slope for a 2-stud bank at an open end: about 35 deg, a slumped end, not a sawn-off box face;
	-- 1.1 at a corner or a T, as steep as the bank's own sides, so the corner is hipped and a T meets in a shallow saddle)
	local function capLen(c) if c == "S" or c == "R" then return 2.8 elseif c == "F" or c == "C" then return 1.1 end return 0 end
	local eA = bank and capLen(capA) or 0
	local eB = bank and capLen(capB) or 0
	if bank and L - eA - eB < 2 then
		-- a short piece: shorter slopes, not none
		local k = math.max(0, (L - 2) / math.max(eA + eB, 1e-6))
		eA, eB = eA * k, eB * k
		if eA < 0.8 then eA = 0 end
		if eB < 0.8 then eB = 0 end
	end
	local ditchSide = opts.Ditch; if ditchSide == nil then ditchSide = rng:NextNumber() < 0.5 and -1 or 1 end
	if bank then
		local x0, x1 = -L / 2 + eA, L / 2 - eB
		-- the ground under a stretch: lowest and highest of 3 x 3 samples, and the highest Part top (a bank never
		-- sinks into a part; it may sit a little into terrain)
		local function survey(xa, xb)
			local lo, hi, pt = 1e9, -1e9, -1e9
			for i = 0, 2 do for _, z in { -W / 2, 0, W / 2 } do
				local y, onPart = ground(xa + (xb - xa) * i / 2, z)
				lo = math.min(lo, y); hi = math.max(hi, y)
				if onPart then pt = math.max(pt, y) end
			end end
			return math.max(lo, pt), hi
		end
		-- pieces: 16-28 studs, halved while the ground under one varies more than 0.6
		local cuts = { x0 }
		local x = x0
		while x1 - x > 32 do x += rng:NextNumber(16, 28); table.insert(cuts, x) end
		table.insert(cuts, x1)
		local pieces = {}
		local function add(xa, xb, depth)
			local base, hi = survey(xa, xb)
			if hi - base > 0.6 and xb - xa > 4 and depth < 4 then
				local xm = (xa + xb) / 2
				add(xa, xm, depth + 1); add(xm, xb, depth + 1)
			else
				table.insert(pieces, { xa, xb, base, hi })
			end
		end
		for i = 1, #cuts - 1 do add(cuts[i], cuts[i + 1], 0) end
		local wornA, wornB = capA == "R", capB == "R"
		for i, pc in pieces do
			local xa, xb, base, hi = pc[1], pc[2], pc[3], pc[4]
			local len, cx = xb - xa, (xa + xb) / 2
			local top = hi + H * rng:NextNumber(0.93, 1.07)
			-- an irregular profile: each side slope its own width, a low rounded crown over the core
			local sL = rng:NextNumber(0.78, 1.15) * W / 3.6
			local sR = rng:NextNumber(0.78, 1.15) * W / 3.6
			local Wc = W - sL - sR
			local cr = math.min(rng:NextNumber(0.3, 0.5), (top - base) * 0.3)
			local hc = top - base - cr
			local cc = (sL - sR) / 2                        -- the core's centre (toes stay at -W/2 and +W/2)
			local g = GRASS:Lerp(GRASS2, rng:NextNumber()):Lerp(LOAM, rng:NextNumber(0, 0.12))
			local worn = (i == 1 and wornA) or (i == #pieces and wornB)
			local wornSide = rng:NextNumber() < 0.14 and (rng:NextNumber() < 0.5 and -1 or 1) or 0
			part(m, "Part", "Bank", Vector3.new(len, hc, Wc), at(cx, base + hc / 2, cc), LOAM, Enum.Material.Ground, collide).CastShadow = false
			for _, s in { -1, 1 } do
				local sw = s == -1 and sL or sR
				local col, mat = g, Enum.Material.Grass
				if worn or wornSide == s then col, mat = g:Lerp(LOAM, 0.6), Enum.Material.Ground end
				-- (a wedge is high at its +Z: the left one as it is, the right one turned round; high side against the core)
				part(m, "WedgePart", "Bank", Vector3.new(len, hc, sw), at(cx, base + hc / 2, s == -1 and (-W / 2 + sw / 2) or (W / 2 - sw / 2)) * CFrame.Angles(0, s == 1 and math.pi or 0, 0), col, mat, collide)
				-- the rounded crown: two low wedges meeting over the core (loam and grass under the hedge)
				part(m, "WedgePart", "Crown", Vector3.new(len, cr, Wc / 2), at(cx, base + hc + cr / 2, cc + s * Wc / 4) * CFrame.Angles(0, s == 1 and math.pi or 0, 0), g:Lerp(LOAM, 0.45), Enum.Material.Ground, collide).CastShadow = false
			end
			table.insert(crest, { xa, xb, top - cr * 0.35 })
			-- the ditch: a strip of wet mud along the foot (on the field, 0.06 thick); none on a bank in a gap
			for _, s in (ditchSide == 2 and { -1, 1 } or (ditchSide ~= 0 and { ditchSide } or {})) do
				local ya = ground(cx, s * (W / 2 + 0.5))
				if math.abs(ya - base) < 0.35 then
					deco(part(m, "Part", "Ditch", Vector3.new(len + (i == 1 and eA or 0) * 0.4 + (i == #pieces and eB or 0) * 0.4, 0.06, rng:NextNumber(0.8, 1.05)), at(cx, base + 0.03, s * (W / 2 + 0.5)), DITCH:Lerp(LOAM, rng:NextNumber(0, 0.25)), Enum.Material.Mud, false))
				end
			end
			if opts.TankWalls then
				-- tanks can't climb a bocage bank (Combat Lessons No. 4): a tanks-only wall, invisible to shells and sight
				local wa = xa - ((i == 1) and (eA > 0 and eA - 0.5 or 0) or 0)
				local wb = xb + ((i == #pieces) and (eB > 0 and eB - 0.5 or 0) or 0)
				local tw = part(opts.TankWalls, "Part", "Bocage", Vector3.new(wb - wa, top - base + 4, W), at((wa + wb) / 2, base + (top - base + 4) / 2, 0), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, true)
				tw.Transparency = 1; tw.CanQuery = false; tw.CastShadow = false; tw.CollisionGroup = "TankWall"
			end
		end
		-- the sloped ends (a field opening, a torn gap or an open end): the bank runs down to the field
		for _, e in { { eA, -1, wornA }, { eB, 1, wornB } } do
			if e[1] > 0 then
				local pc = e[2] == -1 and pieces[1] or pieces[#pieces]
				local base, top = pc[3], crestY(e[2] == -1 and x0 or x1) + 0.1
				local h = math.max(0.6, top - base)
				local xe = e[2] == -1 and (x0 - e[1] / 2) or (x1 + e[1] / 2)
				local col = e[3] and LOAM or GRASS:Lerp(LOAM, 0.3)
				-- (two halves, so the ramp narrows with the bank's own side slopes: a hipped end, not a slab)
				local ramp = part(m, "WedgePart", "BankEnd", Vector3.new(W * 0.62, h, e[1]), at(xe, base + h / 2, 0) * CFrame.Angles(0, e[2] == 1 and -math.pi / 2 or math.pi / 2, 0), col, e[3] and Enum.Material.Ground or Enum.Material.Grass, collide)
				for _, s in { -1, 1 } do
					-- the two outer corners: corner wedges sloping both ways
					local cw = part(m, "CornerWedgePart", "BankEnd", Vector3.new(W * 0.19, h, e[1]), at(xe, base + h / 2, s * (W * 0.31 + W * 0.095)), col, e[3] and Enum.Material.Ground or Enum.Material.Grass, collide)
					cw.CastShadow = false
					-- (measured: unturned, the apex is at local (+X, -Z); turned 90 / 180 / -90 deg it is at (-,-) / (-,+) / (+,+).
					-- Wanted: the apex toward the core along the leg (ix) and toward the bank's middle across it (iz))
					local ix, iz = e[2] == 1 and -1 or 1, -s
					local yaw
					if ix == 1 and iz == -1 then yaw = 0
					elseif ix == -1 and iz == -1 then yaw = math.pi / 2
					elseif ix == -1 and iz == 1 then yaw = math.pi
					else yaw = -math.pi / 2 end
					local sz = (yaw == 0 or yaw == math.pi) and Vector3.new(e[1], h, W * 0.19) or Vector3.new(W * 0.19, h, e[1])
					cw.Size = sz
					cw.CFrame = at(xe, base + h / 2, s * (W * 0.31 + W * 0.095)) * CFrame.Angles(0, yaw, 0)
				end
				ramp.CastShadow = false
			end
		end
	else
		-- hedge only (on an existing bank or a slope): the hedge finds its own ground
		table.insert(crest, { -L / 2, L / 2, nil })
		crestY = function(x) return ground(x, 0) - 0.1 end
	end
	-- the hedge: tight, ragged, mixed; its height swells and dips along the bank (1.2-6 studs over the crown)
	local ph1, ph2, ph3 = rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28), rng:NextNumber(0, 6.28)
	local f1, f2 = rng:NextNumber(0.035, 0.08), rng:NextNumber(0.14, 0.28)
	local mood = rng:NextNumber(0.75, 1.2)        -- (a trimmed, laid hedge ... an overgrown one)
	local function hh(x)
		local n = 0.5 + 0.3 * math.sin(x * f1 + ph1) + 0.2 * math.sin(x * f2 + ph2)
		return 1.2 + 4.8 * math.clamp(n * mood, 0, 1)
	end
	local hs = -L / 2 + (bank and (eA > 0 and eA * 0.6 or 0.9) or 0.6)
	local he = L / 2 - (bank and (eB > 0 and eB * 0.6 or 0.9) or 0.6)
	local x = hs + rng:NextNumber(0, 0.8)
	local last
	while x <= he do
		local cy = crestY(x)
		if winter then
			twigs(m, wpos(x, rng:NextNumber(-0.3, 0.3)) + Vector3.new(0, cy, 0), rng:NextNumber(2.2, 3.6), rng)
		else
			local e = pickHedge(rng, last); last = e
			local v = hh(x) * rng:NextNumber(0.85, 1.15)
			local name, sink = e[1], e[3]
			if e == HEDGE[5] then v = math.min(v, rng:NextNumber(1.2, 2.2)) end
			local h = v / (1 - sink)
			local off = rng:NextNumber(-0.4, 0.4)
			-- (only the taller growth throws a shadow you'd see; the low growth's falls on the hedge itself)
			-- (Query off: a bush's query box is its whole 7-stud canopy, which hangs over the lane - SquadServer's wall
			--  blockcast stopped a tank dead in the road against leaves. Sight and shots still stop at the B_Hedgerow screen.)
			plant(m, name, wpos(x, off) + Vector3.new(0, cy - sink * h - 0.1, 0), h, rng:NextNumber(0, 6.28), 6, rng, { Shadow = v > 2.6, Box = true, Query = false })
		end
		-- density varies: a gappy, thin stretch now and then, a thick tangle elsewhere
		x += rng:NextNumber(2.3, 3.4) * (1 + 0.28 * math.sin(x * 0.11 + ph3))
	end
	-- standards: an oak (ash and chestnut read the same at this scale) or a pollard every 7-20 studs
	if opts.Trees ~= false then
		local gap = opts.TreeGap or { 7, 20 }
		local tx = -L / 2 + rng:NextNumber(1.5, math.min(gap[1], math.max(1.6, L / 2)))
		-- (a field corner often keeps an old oak: "C" ends may carry one right on the corner)
		if capA == "C" and rng:NextNumber() < 0.45 then tx = -L / 2 + rng:NextNumber(0.8, 1.6) end
		while tx < L / 2 - 1.2 do
			local p = wpos(tx, rng:NextNumber(-0.2, 0.2)) + Vector3.new(0, crestY(tx), 0)
			local r = rng:NextNumber()
			if winter then
				if r < 0.5 or L < 12 then pollard(m, p, rng, true) else plant(m, "DeadTree", p, rng:NextNumber(13, 17), rng:NextNumber(0, 6.28), 3, rng) end
			elseif r < 0.5 or L < 10 then
				pollard(m, p, rng, false)
			elseif r < 0.86 then
				plant(m, "Oak" .. rng:NextInteger(1, 3), p, rng:NextNumber(14, 20), rng:NextNumber(0, 6.28), 3, rng)
			else
				-- a tall hazel or thorn standing out of the hedge
				plant(m, "Shrub3", p - Vector3.new(0, 1.2, 0), rng:NextNumber(7, 9.5), rng:NextNumber(0, 6.28), 4, rng, { Box = true, Query = false })
			end
			tx += rng:NextNumber(gap[1], gap[2])
		end
		if capB == "C" and rng:NextNumber() < 0.45 then
			plant(m, "Oak" .. rng:NextInteger(1, 3), wpos(L / 2 - rng:NextNumber(0.8, 1.6), 0) + Vector3.new(0, crestY(L / 2 - 1), 0), rng:NextNumber(15, 21), rng:NextNumber(0, 6.28), 3, rng)
		end
	end
	-- weeds on the bank faces: fern, nettle and long grass (no shadow, no ray queries: dressing)
	if bank and not winter then
		local wx = -L / 2 + rng:NextNumber(1, 6)
		while wx < L / 2 - 1.5 do
			local s = rng:NextNumber() < 0.5 and -1 or 1
			local gy = ground(wx, s * (W / 2 + 0.15))
			plant(m, FACE[rng:NextInteger(1, #FACE)], wpos(wx, s * (W / 2 + 0.15)) + Vector3.new(0, gy - 0.05, 0), rng:NextNumber(1.3, 2.3), rng:NextNumber(0, 6.28), 10, rng, { Shadow = false, Query = false })
			wx += rng:NextNumber(7, 13)
		end
	end
	-- the path-finder's no-go strip over the bank (cost 40; never over a gap: it stops half a stud short of each end).
	-- It is also the hedge's sight-and-shot screen (the bushes don't take ray queries), so it reaches 5 studs over the crest.
	if opts.NoGo and bank and L > 3 then
		local ng = Instance.new("Part"); ng.Name = "B_Hedgerow"
		ng.Size = Vector3.new(L - 1, 12, W + 2); ng.CFrame = at(0, crestY(0) - 1, 0)
		ng.Anchored = true; ng.CanCollide = false; ng.CanTouch = false; ng.CanQuery = true; ng.Transparency = 1; ng.CastShadow = false
		ng.CollisionGroup = "NoGoVolume"
		local pm = Instance.new("PathfindingModifier"); pm.Label = "TankNoGo"; pm.Parent = ng
		ng.Parent = opts.NoGo
	end
	m.WorldPivot = at(0, y0, 0)
	m:SetAttribute("Length", math.round(L * 10) / 10)     -- (the bank's length along the pivot's X: the squad map draws it)
	-- (Passable: SquadServer turns every unmarked Buildings model's bounding box into a no-drive footprint; a leg's box,
	--  widened by its oak crowns, shut the 6.5-stud field openings and clipped road edges. The bank is already walled
	--  exactly by its TankWalls strip and NoGo, so the footprint must not apply.)
	m:SetAttribute("Passable", true)
	m.Parent = parent
	return m
end

-- the old single hedgerow: both ends slope down to the field
function Bocage.Segment(parent: Instance, a: Vector3, b: Vector3, opts)
	opts = opts or {}
	local o = table.clone(opts)
	o.CapA = o.CapA or "S"; o.CapB = o.CapB or "S"
	return Bocage.Leg(parent, a, b, o)
end

-- worn earth in a field opening: the bare track through the gap, ruts, and (style) an open five-bar gate swung back
-- against the bank, or the raw torn soil and an uprooted bush of a gap a Rhino hedgecutter tore (late July 1944)
local GATE = Color3.fromRGB(122, 112, 96)
local function gapDressing(parent, c: Vector3, along: Vector3, style, fieldSide, rng, ground)
	local m = Instance.new("Model"); m.Name = "FieldGap"
	c = Vector3.new(c.X, 0, c.Z)
	local acr = Vector3.new(-along.Z, 0, along.X)
	local function at(x, z, y) return CFrame.fromMatrix(c + along * x + acr * z + Vector3.new(0, y, 0), along, Vector3.yAxis) end
	local function gy(x, z) return ground and ground(c + along * x + acr * z) or c.Y end
	local y = gy(0, 0)
	deco(part(m, "Part", "Worn", Vector3.new(5.6, 0.05, 8.5), at(0, 0, y + 0.025), LOAM:Lerp(DITCH, rng:NextNumber(0, 0.4)), Enum.Material.Ground, false))
	for _, s in { -1, 1 } do
		deco(part(m, "Part", "Rut", Vector3.new(0.7, 0.06, 9.5), at(s * 1.55 + rng:NextNumber(-0.15, 0.15), 0, y + 0.03), DITCH:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Mud, false))
	end
	if style == "Gate" then
		-- hung on a post at one side of the opening, swung back flat along the field side of the bank
		local hs = rng:NextNumber() < 0.5 and -1 or 1
		local px, pz = hs * 3.6, fieldSide * 2.5
		local py = gy(px, pz)
		local post = part(m, "Part", "GatePost", Vector3.new(0.38, 2.6, 0.38), at(px, pz, py + 1.3), BARK, Enum.Material.Wood, false)
		post.CanQuery = false
		local len = 4.2
		for _, k in { 0, 1 } do   -- stiles
			deco(part(m, "Part", "Stile", Vector3.new(0.16, 1.5, 0.12), at(px + hs * (0.35 + k * (len - 0.1)), pz + fieldSide * 0.05, py + 0.95), GATE, Enum.Material.Wood, false))
		end
		for r = 0, 3 do   -- bars
			deco(part(m, "Part", "Bar", Vector3.new(len - 0.3, 0.12, 0.07), at(px + hs * (0.35 + len / 2), pz + fieldSide * 0.05, py + 0.35 + r * 0.38), GATE, Enum.Material.Wood, false))
		end
		local brace = deco(part(m, "Part", "Brace", Vector3.new(len - 0.4, 0.1, 0.06), at(px + hs * (0.35 + len / 2), pz + fieldSide * 0.1, py + 0.9) * CFrame.Angles(0, 0, hs * math.atan2(1.1, len - 0.4)), GATE, Enum.Material.Wood, false))
		_ = brace
	elseif style == "Torn" then
		-- the bush the cutter tore out, lying on its side in the field beside the opening
		local s = rng:NextNumber() < 0.5 and -1 or 1
		local p = c + along * (s * 4.6) + acr * (fieldSide * 4.2)
		p = Vector3.new(p.X, gy(s * 4.6, fieldSide * 4.2) + 0.2, p.Z)
		local b = plant(m, "Shrub6", p, rng:NextNumber(3.2, 4.2), 0, 0, rng, { Query = false, Shadow = true })
		if b then b:PivotTo(b:GetPivot() * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.Angles(math.rad(80), 0, 0)) end
		deco(part(m, "Part", "Spoil", Vector3.new(2.4, 0.08, 1.6), at(s * 3.4, fieldSide * 3.0, gy(s * 3.4, fieldSide * 3) + 0.04) * CFrame.Angles(0, rng:NextNumber(-0.4, 0.4), 0), LOAM, Enum.Material.Ground, false))
	end
	m.Parent = parent
	return m
end
Bocage.GapDressing = gapDressing

-- a whole baked field network (see the header). opts.Origin, opts.Ground, opts.Season; builds into
-- area.Buildings (hedgerows), area.TankWalls, area.TankNoGo and area.Dressing.FieldGaps
function Bocage.Network(area: Instance, layout, opts)
	opts = opts or {}
	local O = opts.Origin or Vector3.zero
	local tw = area:FindFirstChild("TankWalls") or Instance.new("Folder"); tw.Name = "TankWalls"; tw.Parent = area
	local ng = area:FindFirstChild("TankNoGo") or Instance.new("Folder"); ng.Name = "TankNoGo"; ng.Parent = area
	local dress = area:FindFirstChild("Dressing") or Instance.new("Folder"); dress.Name = "Dressing"; dress.Parent = area
	local gf = dress:FindFirstChild("FieldGaps") or Instance.new("Folder"); gf.Name = "FieldGaps"; gf.Parent = dress
	local made = 0
	for i, l in layout.Legs do
		local a = O + Vector3.new(l[1], 4, l[2])
		local b = O + Vector3.new(l[3], 4, l[4])
		local m = Bocage.Leg(area.Buildings, a, b, { CapA = l[5], CapB = l[6], Ditch = l[7], Rng = Random.new(l[8]), TankWalls = tw, NoGo = ng, Ground = opts.Ground, Season = opts.Season })
		if m then m:SetAttribute("Leg", i); made += 1 end
		if i % 25 == 0 then task.wait() end
	end
	for i, g in layout.Gaps or {} do
		local c = O + Vector3.new(g[1], 4, g[2])
		gapDressing(gf, c, Vector3.new(g[3], 0, g[4]).Unit, g[5], g[6], Random.new(i * 7717), opts.Ground)
	end
	for _, l in layout.Lanes or {} do
		-- the lane's floor: a worn earth track between its two hedges, field to field
		local a, b = O + Vector3.new(l[1], 0, l[2]), O + Vector3.new(l[3], 0, l[4])
		local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local n = math.max(1, math.ceil(d.Magnitude / 12))
		for k = 1, n do
			local p0, p1 = a:Lerp(b, (k - 1) / n), a:Lerp(b, k / n)
			local pc = (p0 + p1) / 2
			local y = opts.Ground and opts.Ground(pc) or 4
			deco(part(gf, "Part", "LaneFloor", Vector3.new(d.Magnitude / n, 0.05, 5.2), CFrame.fromMatrix(Vector3.new(pc.X, y + 0.025, pc.Z), d.Unit, Vector3.yAxis), LOAM:Lerp(DITCH, 0.3), Enum.Material.Ground, false))
		end
	end
	return made
end

return Bocage
