--[[
	CamoWrap — a camouflage net fitted to a vehicle, the way crews actually rigged them:
	  • SHRINK-WRAPPED: the net is sampled by casting rays inward from an arc wrapped round the hull (left side,
	    over the top, right side), so it follows the real mesh - the glacis, the hull sides, the casemate, the
	    engine deck - instead of a height-map dropped from above. It's pulled taut across gaps and open fighting
	    compartments (it can't sag into them) and stops at the track guards in a ragged hem.
	  • THREE PIECES, each riding what it covers: the hull net (welded to the hull), a turret net (welded to the
	    TurretBase, so it traverses with the turret) and a SLEEVE on the barrel (welded to the barrel, so it
	    elevates with the gun): the barrel is wrapped in net and scrim, bound with cord every stride, with
	    tassels hanging off it. The muzzle is left clear.
	  • GARNISH: burlap scrim strips laced through the mesh at random angles, some twisted up off it, small
	    leaf flaps, and long strands hanging down the sides and off every edge.
	Every piece carries attribute W (how freely it hangs) for NetSway, and is welded to its anchor part.
	CamoWrap.Build(model, { Level = 1..3, Scrim = {Color3...}, Cord = Color3, Seed = n })
]]
local MaterialService = game:GetService("MaterialService")
local M = {}
M.SCRIM_VARIANT = "CamoScrim"
M.NET_VARIANT = "CamoNetting"

-- aerials (often dashed: many short sticks), grab handles, rails: the net doesn't rest on these
local function isThin(s) return (math.min(s.X, s.Y, s.Z) < 0.1 and math.max(s.X, s.Y, s.Z) > 0.6) or math.min(s.X, s.Y, s.Z) < 0.07 or s.Magnitude < 0.22 end
local function collect(from, exclude)
	local out = {}
	for _, q in from:GetDescendants() do
		if q:IsA("BasePart") and q.Transparency < 0.9 and q.Name ~= "Root" and q.Name ~= "TrackBand" and not isThin(q.Size) then
			local skip = false
			for _, ex in exclude do if q == ex or q:IsDescendantOf(ex) then skip = true break end end
			if not skip then
				-- not the crew, an old net, or an ARV's crane
				local a = q.Parent
				while a and a ~= from do
					local n = a.Name
					if n:find("^Crew") or n:find("^Gunner") or n == "CamoNet" or n == "CamoBushes" or n == "Recovery" then skip = true break end
					a = a.Parent
				end
				if not skip then table.insert(out, q) end
			end
		end
	end
	return out
end
local function bounds(frame, parts)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, q in parts do
		local cf, s = q.CFrame, q.Size / 2
		for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
			local p = frame:PointToObjectSpace(cf:PointToWorldSpace(Vector3.new(sx * s.X, sy * s.Y, sz * s.Z)))
			lo = lo:Min(p); hi = hi:Max(p)
		end end end
	end
	return lo, hi
end

-- ---------------------------------------------------------------------------------------------------
function M.Build(m: Model, opts)
	opts = opts or {}
	for _, n in { "CamoNet", "CamoBushes" } do local old = m:FindFirstChild(n); if old then old:Destroy() end end
	local level = math.clamp(math.floor((opts.Level or 1) + 0.5), 0, 3)
	if level <= 0 then return nil end
	local root = m:FindFirstChild("Root"); if not root then return nil end
	local turret = m:FindFirstChild("Turret")
	local gun = turret and turret:FindFirstChild("Gun")
	local tb = turret and turret:FindFirstChild("TurretBase")
	local barrel = gun and gun:FindFirstChild("Barrel")
	local rng = Random.new(opts.Seed or 1)
	local scrim = opts.Scrim or { Color3.fromRGB(80, 100, 56), Color3.fromRGB(104, 118, 66), Color3.fromRGB(120, 100, 70), Color3.fromRGB(64, 82, 46) }
	local cord = opts.Cord or Color3.fromRGB(46, 50, 36)
	local hasScrimV = MaterialService:FindFirstChild(M.SCRIM_VARIANT, true) ~= nil
	local hasNetV = MaterialService:FindFirstChild(M.NET_VARIANT, true) ~= nil
	local function shade(c, k) return c:Lerp(Color3.new(0, 0, 0), k) end
	local function pick() local c = scrim[rng:NextInteger(1, #scrim)]; return shade(c, rng:NextNumber(0, 0.22)) end
	-- camouflage blotches: the garnish colour follows a slow noise over the vehicle, so it reads as patches of
	-- colour (like a painted scheme) instead of confetti
	local seedN = (opts.Seed or 1) * 3.17
	local function blotch(p: Vector3)
		local n = math.noise(p.X * 0.42 + seedN, p.Y * 0.42, p.Z * 0.42 - seedN) * 0.5 + 0.5
		n = math.clamp(n + rng:NextNumber(-0.12, 0.12), 0, 0.999)
		local c = scrim[math.floor(n * #scrim) + 1]
		return shade(c, rng:NextNumber(0, 0.16))
	end

	local folder = Instance.new("Model"); folder.Name = "CamoNet"
	local count = 0
	local function piece(name, size, cf, col, anchor, w, kind)
		local p = Instance.new("Part")
		p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col
		p.Material = Enum.Material.Fabric
		if kind == "Net" and hasNetV then p.MaterialVariant = M.NET_VARIANT
		elseif kind == "Scrim" and hasScrimV then p.MaterialVariant = M.SCRIM_VARIANT end
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = kind ~= "Net"
		p.Anchored = anchor.Anchored
		p:SetAttribute("W", w or 0)
		local wc = Instance.new("WeldConstraint"); wc.Part0 = anchor; wc.Part1 = p; wc.Parent = p
		p.Parent = folder
		count += 1
		return p
	end

	-- a hanging strand: from `top` straight down (in the vehicle's frame), a little out from the surface
	local function strand(frame, top, out, len, anchor, w)
		local dn = -frame.UpVector
		local mid = top + dn * (len / 2) + out * 0.04
		local look = out.Magnitude > 0.1 and out or frame.LookVector
		local cf = CFrame.lookAt(mid, mid + look, frame.UpVector) * CFrame.Angles(rng:NextNumber(-0.18, 0.12), rng:NextNumber(-0.5, 0.5), rng:NextNumber(-0.15, 0.15))
		local col = pick()
		piece("Strand", Vector3.new(rng:NextNumber(0.05, 0.09), len, 0.018), cf, col, anchor, w, "Scrim")
		-- a frayed end: a shorter strip beside it
		if rng:NextNumber() < 0.45 then
			local l2 = len * rng:NextNumber(0.45, 0.8)
			piece("Strand", Vector3.new(0.035, l2, 0.016), cf * CFrame.new(rng:NextNumber(-0.06, 0.06), (len - l2) / 2, -0.012) * CFrame.Angles(0, 0, rng:NextNumber(-0.25, 0.25)), shade(col, 0.1), anchor, w, "Scrim")
		end
	end

	-- real vegetation the crews cut and stuffed into the net: leafy sprigs (a foliage mesh, small), clumps of
	-- moss / turf laid on the flat, and tufts of long grass standing up off the deck
	local FOLIAGE = game.ServerStorage:FindFirstChild("CamoFoliage")
	local TUFT = game.ServerStorage:FindFirstChild("NetGrassTuft")
	local function mesh(src, name, size, cf, col, mat, anchor, w)
		local p = src:Clone()
		p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
		p.Anchored = anchor.Anchored
		p:SetAttribute("W", w or 0)
		for _, c in p:GetChildren() do c:Destroy() end
		local wc = Instance.new("WeldConstraint"); wc.Part0 = anchor; wc.Part1 = p; wc.Parent = p
		p.Parent = folder
		count += 1
		return p
	end
	local function greenery(cf, w, h, anchor, wgt, up)
		local base = blotch(cf.Position)
		-- a leafy sprig
		if FOLIAGE and rng:NextNumber() < 0.34 then
			local s = rng:NextNumber(0.55, 1.05)
			local at = cf * CFrame.new(rng:NextNumber(-0.35, 0.35) * w, 0.04, rng:NextNumber(-0.35, 0.35) * h) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0)
			mesh(FOLIAGE, "Sprig", Vector3.new(s * 1.1, s * 0.42, s), at * CFrame.new(0, s * 0.12, 0),
				base:Lerp(pick(), rng:NextNumber(0, 0.4)), Enum.Material.Grass, anchor, math.min(1, wgt + 0.15))
		end
		-- moss / cut turf lying flat in the mesh
		if rng:NextNumber() < 0.3 then
			local moss = Color3.fromRGB(78, 92, 46):Lerp(base, 0.45):Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.2))
			local p = piece("Moss", Vector3.new(rng:NextNumber(0.35, 0.7), rng:NextNumber(0.04, 0.09), rng:NextNumber(0.3, 0.6)),
				cf * CFrame.new(rng:NextNumber(-0.3, 0.3) * w, 0.035, rng:NextNumber(-0.3, 0.3) * h) * CFrame.Angles(rng:NextNumber(-0.12, 0.12), rng:NextNumber(0, 3.14), rng:NextNumber(-0.12, 0.12)),
				moss, anchor, wgt * 0.5)
			p.Material = rng:NextNumber() < 0.6 and Enum.Material.Grass or Enum.Material.LeafyGrass; p.MaterialVariant = ""
		end
		-- long grass standing up off the flat parts
		if TUFT and up and up > 0.55 and rng:NextNumber() < 0.2 then
			local k = rng:NextNumber(1.2, 2.0)
			local col = Color3.fromRGB(104, 118, 58):Lerp(base, 0.5):Lerp(Color3.fromRGB(150, 140, 86), rng:NextNumber(0, 0.35))
			mesh(TUFT, "Tuft", TUFT.Size * k, cf * CFrame.new(rng:NextNumber(-0.3, 0.3) * w, TUFT.Size.Y * k * 0.45, rng:NextNumber(-0.3, 0.3) * h) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
				col, Enum.Material.Grass, anchor, math.min(1, wgt + 0.35))
		end
	end
	-- garnish on one net cell: cut-leaf patches lying in the net in blotches of colour, a burlap strip or two
	-- laced through it, now and then a bunched tuft standing up off it to break the outline
	local function garnish(cf, w, h, anchor, wgt, density, up)
		greenery(cf, w, h, anchor, wgt, up)
		local base = blotch(cf.Position)
		for g = 1, density do
			local off = Vector3.new(rng:NextNumber(-0.38, 0.38) * w, 0.02 + 0.012 * g, rng:NextNumber(-0.38, 0.38) * h)
			piece("Leaf", Vector3.new(rng:NextNumber(0.16, 0.3), 0.018, rng:NextNumber(0.1, 0.2)),
				cf * CFrame.new(off) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0) * CFrame.Angles(rng:NextNumber(-0.22, 0.22), 0, rng:NextNumber(-0.22, 0.22)),
				base:Lerp(pick(), rng:NextNumber(0, 0.3)), anchor, wgt, "Scrim")
		end
		if rng:NextNumber() < 0.55 then
			local raised = rng:NextNumber() < 0.15
			piece("Scrim", Vector3.new(rng:NextNumber(0.045, 0.075), 0.016, rng:NextNumber(0.2, 0.42)),
				cf * CFrame.new(rng:NextNumber(-0.4, 0.4) * w, 0.05, rng:NextNumber(-0.4, 0.4) * h) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
					* CFrame.Angles(raised and rng:NextNumber(-0.6, -0.3) or rng:NextNumber(-0.15, 0.15), 0, raised and rng:NextNumber(0.4, 0.9) or rng:NextNumber(-0.2, 0.2)),
				shade(base:Lerp(pick(), 0.5), rng:NextNumber(0, 0.15)), anchor, math.min(1, wgt + (raised and 0.2 or 0)), "Scrim")
		end
		if rng:NextNumber() < 0.09 then
			local b2 = cf * CFrame.new(rng:NextNumber(-0.3, 0.3) * w, 0.04, rng:NextNumber(-0.3, 0.3) * h)
			for t = 1, 3 do
				piece("Tuft", Vector3.new(rng:NextNumber(0.05, 0.08), rng:NextNumber(0.16, 0.26), 0.016),
					b2 * CFrame.Angles(0, t * 2.1 + rng:NextNumber(-0.4, 0.4), 0) * CFrame.Angles(rng:NextNumber(-0.7, -0.3), 0, 0) * CFrame.new(0, 0.08, 0), shade(base, rng:NextNumber(0, 0.15)), anchor, math.min(1, wgt + 0.25), "Scrim")
			end
		end
	end

	-- ---------- shrink-wrap a set of parts (hull, or turret) ----------
	local function wrap(frame: CFrame, anchor: BasePart, parts, zFrac0, zFrac1, o)
		if #parts == 0 then return end
		o = o or {}
		local saved = {}
		for _, q in parts do saved[q] = q.CanQuery; q.CanQuery = true end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
		local lo, hi = bounds(frame, parts)
		-- (a known hull height caps it: one tall fitting mustn't lift the hem line off the deck)
		if o.MaxH then hi = Vector3.new(hi.X, math.min(hi.Y, lo.Y + o.MaxH), hi.Z) end
		local cx = (lo.X + hi.X) / 2
		local ht = hi.Y - lo.Y
		local yAim = lo.Y + ht * (o.Aim or 0.42)
		local floorY = lo.Y + ht * (o.Floor or 0.3)
		local hx = (hi.X - lo.X) / 2
		local CELL = o.Cell or 0.47
		local TH = math.rad(o.Theta or 104)
		local arc = 2 * (hi.Y - floorY) + 2 * hx
		local NU = math.clamp(math.ceil(arc / CELL), 6, 34)
		local z0 = lo.Z + (hi.Z - lo.Z) * zFrac0
		local z1 = lo.Z + (hi.Z - lo.Z) * zFrac1
		local NV = math.clamp(math.ceil(math.abs(z1 - z0) / CELL), 2, 34)
		local RAD = math.max(hx, ht) + 3
		-- radial distance of the surface along each ray (nil = the ray missed: a gap to be bridged)
		local rr, dir, axis, real = {}, {}, {}, {}
		local nHit = 0
		for i = 0, NU do
			rr[i] = {}; real[i] = {}
			local th = -TH + 2 * TH * i / NU
			dir[i] = Vector3.new(math.sin(th), math.cos(th), 0)
			for j = 0, NV do
				local z = z0 + (z1 - z0) * j / NV
				axis[j] = Vector3.new(cx, yAim, z)
				local from = axis[j] + dir[i] * RAD
				local wf = frame:PointToWorldSpace(from)
				local h = workspace:Raycast(wf, frame:PointToWorldSpace(axis[j]) - wf, rp)
				if h then rr[i][j] = (frame:PointToObjectSpace(h.Position) - axis[j]).Magnitude; real[i][j] = true; nHit += 1 end
			end
		end
		for q, v in saved do q.CanQuery = v end
		-- (too little actually under it to drape over: no net)
		if nHit < (NU + 1) * (NV + 1) * 0.3 then return end
		-- fill the misses from their neighbours
		for _ = 1, NU + NV do
			local any = false
			for i = 0, NU do for j = 0, NV do
				if not rr[i][j] then
					local s, n = 0, 0
					for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local v = rr[i + d[1]] and rr[i + d[1]][j + d[2]]
						if v then s += v; n += 1 end
					end
					if n > 0 then rr[i][j] = s / n; any = true end
				end
			end end
			if not any then break end
		end
		-- open-topped vehicles: each cross-section is pulled out to its convex outline, so the net never follows
		-- the rays down into the fighting compartment. Where the outline is well clear of the real surface (over
		-- the opening) the point no longer counts as resting on the vehicle, so those cells aren't drawn: the
		-- compartment stays open with the net ending at its rim.
		if o.Convex then
			for j = 0, NV do
				local P = {}
				for i = 0, NU do if rr[i][j] then P[i] = Vector2.new(dir[i].X, dir[i].Y) * rr[i][j] end end
				local env = {}
				for i = 0, NU do
					local r0 = rr[i][j]
					if r0 then
						local d = Vector2.new(dir[i].X, dir[i].Y)
						local best = r0
						for a = 0, i - 1 do
							local pa = P[a]
							if pa then
								for b = i + 1, NU do
									local pb = P[b]
									if pb then
										local e = pb - pa
										local den = d.X * e.Y - d.Y * e.X
										if math.abs(den) > 1e-6 then
											local t = (pa.X * e.Y - pa.Y * e.X) / den
											local sgm = (pa.X * d.Y - pa.Y * d.X) / den
											if sgm >= 0 and sgm <= 1 and t > best then best = t end
										end
									end
								end
							end
						end
						env[i] = best
					end
				end
				for i, v in env do
					if v - rr[i][j] > (o.ConvexGap or 0.2) then real[i][j] = nil end
					rr[i][j] = v
				end
			end
		end
		-- pulled taut: never deeper than its neighbours allow (spans gaps, open compartments, between fittings)
		local SLACK = o.Slack or 0.1
		for _ = 1, 6 do
			for i = 0, NU do for j = 0, NV do
				local v = rr[i][j]
				if v then
					local s, n = 0, 0
					for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
						local w = rr[i + d[1]] and rr[i + d[1]][j + d[2]]
						if w then s += w; n += 1 end
					end
					if n > 0 then rr[i][j] = math.max(v, s / n - SLACK) end
				end
			end end
		end
		local function V(i, j)
			local v = rr[i][j]; if not v then return nil end
			return axis[j] + dir[i] * (v + 0.06 + rng:NextNumber(0, 0.035))
		end
		local pts = {}
		for i = 0, NU do pts[i] = {}; for j = 0, NV do pts[i][j] = V(i, j) end end
		local function below(p) return p.Y < floorY end
		-- open-topped: a cell with nothing close under it is hanging over the fighting compartment - straight
		-- down from it there's only the floor far below. Those cells aren't drawn, whatever the outline says:
		-- the net was tenting across the open top in a ramp up to the gun shield (SU-76M, level 1 nets)
		local overHole
		if o.Convex then
			local saved2 = {}
			for _, q in parts do saved2[q] = q.CanQuery; q.CanQuery = true end
			local holes = {}
			local dn = frame:VectorToWorldSpace(Vector3.new(0, -1, 0))
			for i = 0, NU - 1 do
				holes[i] = {}
				for j = 0, NV - 1 do
					local a, b, c, d = pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j + 1]
					if a and b and c and d then
						local ctr = (a + b + c + d) / 4
						-- (only the upper cells: the sides of the hull are steep and always have the hull beside them)
						if ctr.Y > yAim then
							local from = frame:PointToWorldSpace(ctr + Vector3.new(0, 0.3, 0))
							-- (lying on something = within half a stud below it; a net tented over the opening is higher)
							local h = workspace:Raycast(from, dn * 0.8, rp)
							holes[i][j] = h == nil
						end
					end
				end
			end
			for q, v in saved2 do q.CanQuery = v end
			overHole = function(i, j) return holes[i] and holes[i][j] end
		end
		for i = 0, NU - 1 do
			for j = 0, NV - 1 do
				local a, b, c, d = pts[i][j], pts[i + 1][j], pts[i + 1][j + 1], pts[i][j + 1]
				-- it rests on the vehicle: a cell needs at least two corners on real surface (it bridges gaps
				-- between them, but never floats out over nothing)
				local onHull = (real[i][j] and 1 or 0) + (real[i + 1][j] and 1 or 0) + (real[i + 1][j + 1] and 1 or 0) + (real[i][j + 1] and 1 or 0)
				if a and b and c and d and onHull >= 2 and not (below(a) and below(b) and below(c) and below(d)) and not (overHole and overHole(i, j)) then
					-- clamp a corner that dips below the track guards up to them (the hem)
					local function cl(p) return below(p) and Vector3.new(p.X, floorY, p.Z) or p end
					a, b, c, d = cl(a), cl(b), cl(c), cl(d)
					local centre = (a + b + c + d) / 4
					local ax = ((b - a) + (c - d)) / 2
					local az = ((d - a) + (c - b)) / 2
					-- (a cell stretched over a big opening - an open fighting compartment - isn't drawn: the net
					-- sags into it out of sight rather than tenting up in a flat sheet)
					if ax.Magnitude > 0.02 and az.Magnitude > 0.02 and ax.Magnitude < CELL * 2.1 and az.Magnitude < CELL * 2.1 then
						local up = ax:Cross(az).Unit
						local outv = centre - Vector3.new(cx, yAim, centre.Z)
						if up:Dot(outv) < 0 then up = -up end
						local right = (ax - up * ax:Dot(up)).Unit
						local back = right:Cross(up)
						local cf = frame * CFrame.fromMatrix(centre, right, up, back)
						local w, h = ax.Magnitude, az.Magnitude
						-- how loosely it hangs: the steep sides and the hem swing, the deck barely moves
						local steep = 1 - math.clamp(up.Y, 0, 1)
						local wgt = math.clamp(steep * 0.55 + (centre.Y < floorY + 0.5 and 0.3 or 0), 0, 0.9)
						piece("Net", Vector3.new(w * 1.1, 0.03, h * 1.1), cf, shade(blotch(cf.Position):Lerp(cord, 0.55), rng:NextNumber(0, 0.12)), anchor, wgt, "Net")
						garnish(cf, w, h, anchor, wgt, o.Density or 2, frame:VectorToWorldSpace(up).Y)
						-- strands hanging down the sides
						if steep > 0.6 and rng:NextNumber() < (o.SideStrands or 0.08) then
							local outW = frame:VectorToWorldSpace(Vector3.new(up.X, 0, up.Z)).Unit
							strand(frame, cf.Position, outW, rng:NextNumber(0.4, 0.95), anchor, 0.9)
						end
						-- the hem: where the net ends at the track guards, and the two arc ends
						local hem = (below(pts[i][j]) or below(pts[i + 1][j])) or i == 0 or i == NU - 1
						if hem and rng:NextNumber() < 0.65 then
							local outW = frame:VectorToWorldSpace(Vector3.new(up.X, 0, up.Z))
							outW = outW.Magnitude > 0.1 and outW.Unit or frame.RightVector
							local low = frame:PointToWorldSpace(Vector3.new(centre.X, math.min(a.Y, b.Y, c.Y, d.Y), centre.Z))
							for _ = 1, rng:NextInteger(1, 2) do
								strand(frame, low + frame:VectorToWorldSpace(Vector3.new(0, 0, rng:NextNumber(-0.3, 0.3) * h)), outW, rng:NextNumber(0.3, 0.85), anchor, 1.1)
							end
						end
						-- the front and rear edges: strips hanging off the end of the net
						if (j == 0 or j == NV - 1) and rng:NextNumber() < 0.5 then
							local sgn = (j == 0) == (z1 > z0) and -1 or 1
							local edgeL = Vector3.new(centre.X, centre.Y, (j == 0) and (a.Z + b.Z) / 2 or (c.Z + d.Z) / 2)
							strand(frame, frame:PointToWorldSpace(edgeL), frame:VectorToWorldSpace(Vector3.new(0, 0, sgn)), rng:NextNumber(0.3, 0.8), anchor, 1.1)
						end
					end
				end
			end
		end
	end

	-- ---------- the hull ----------
	local exclude = { root }
	if turret then table.insert(exclude, turret) end
	local hullParts = collect(m, exclude)
	local cover = ({ { 0.4, 1.0 }, { 0.12, 1.0 }, { -0.02, 1.02 } })[level]
	-- (root space: +Z is the rear; the net starts at the back deck and creeps forward with the level)
	local hs = m:GetAttribute("HullSize")
	local okC, Cat = pcall(require, game.ReplicatedStorage.Squads.TankCatalog)
	local spec = okC and Cat.Tanks and Cat.Tanks[m:GetAttribute("TankId") or ""]
	local openTop = spec and spec.OpenTop
	wrap(root.CFrame, root, hullParts, cover[1], cover[2], { MaxH = hs and hs.Y * 1.05 or nil, Floor = 0.3, Aim = 0.4, Density = 1, SideStrands = 0.04 + level * 0.02, Convex = openTop })

	-- ---------- the turret (traverses: welded to the TurretBase) ----------
	-- (an open casemate's "turret" is the gun and its shield standing inside the fighting compartment: no net)
	if turret and tb and level >= 2 and not (openTop and spec.Casemate) then
		local tParts = collect(turret, gun and { gun } or {})
		local vis = {}
		for _, q in tParts do if q ~= tb or q.Transparency < 0.5 then table.insert(vis, q) end end
		if #vis > 0 then
			local tf = CFrame.new(tb.Position) * root.CFrame.Rotation
			wrap(tf, tb, vis, 0, 1, { Floor = 0.05, Aim = 0.3, Theta = 112, Cell = 0.4, Density = 1, SideStrands = 0.1, Slack = 0.08, Convex = openTop })
		end
	end

	-- ---------- the barrel sleeve (elevates: welded to the barrel) ----------
	if barrel then
		-- the tube: the most elongated part of the gun (on some models "Barrel" is the mantlet block)
		local tube, best = barrel, 0
		for _, q in (gun or barrel):GetDescendants() do
			if q:IsA("BasePart") and q.Transparency < 0.9 then
				local sz = q.Size
				local long = math.max(sz.X, sz.Y, sz.Z)
				local asp = long / math.max(0.05, math.min(sz.X, sz.Y, sz.Z))
				if long > 0.9 and asp > best then tube, best = q, asp end
			end
		end
		do local sz = barrel.Size; local asp = math.max(sz.X, sz.Y, sz.Z) / math.max(0.05, math.min(sz.X, sz.Y, sz.Z)); if math.max(sz.X, sz.Y, sz.Z) > 0.9 and asp >= best then tube = barrel end end
		local s = tube.Size
		local axL = (s.X >= s.Y and s.X >= s.Z) and Vector3.xAxis or ((s.Y >= s.Z) and Vector3.yAxis or Vector3.zAxis)
		local L = (axL == Vector3.xAxis and s.X) or (axL == Vector3.yAxis and s.Y) or s.Z
		local ax = tube.CFrame:VectorToWorldSpace(axL)
		if ax:Dot(root.CFrame.LookVector) < 0 then ax = -ax end
		-- where the tube is: walk along the axis and measure its radius with rays from all round
		local gunParts = {}
		for _, q in (gun or barrel):GetDescendants() do if q:IsA("BasePart") and q.Transparency < 0.9 then table.insert(gunParts, q) end end
		table.insert(gunParts, barrel)
		local saved = {}
		for _, q in gunParts do saved[q] = q.CanQuery; q.CanQuery = true end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = gunParts
		local u = ax:Cross(Vector3.yAxis); if u.Magnitude < 0.1 then u = ax:Cross(Vector3.xAxis) end; u = u.Unit
		local v = u:Cross(ax).Unit
		local c0 = tube.Position - ax * (L / 2)
		local SEG = 0.34
		local t0, t1 = L * 0.1, L * (0.42 + level * 0.1)
		local K = 8
		local fallback = math.min(s.X, s.Y, s.Z) / 2
		local rings = {}
		local t = t0
		while t <= t1 do
			local c = c0 + ax * t
			local sum, n = 0, 0
			for k = 0, 5 do
				local ph = k / 6 * math.pi * 2
				local d = u * math.cos(ph) + v * math.sin(ph)
				local h = workspace:Raycast(c + d * 1.5, -d * 1.5, rp)
				if h then sum += (h.Position - c).Magnitude; n += 1 end
			end
			local r = n > 0 and math.min(sum / n, 0.55) or fallback
			table.insert(rings, { t = t, c = c, r = r })
			t += SEG
		end
		for q, val in saved do q.CanQuery = val end
		for ri, ring in rings do
			local r = ring.r + 0.035
			for k = 0, K - 1 do
				local ph = (k + (ri % 2) * 0.5) / K * math.pi * 2
				local radial = u * math.cos(ph) + v * math.sin(ph)
				local tang = ax:Cross(radial).Unit
				local pos = ring.c + radial * r
				local cf = CFrame.fromMatrix(pos, tang, radial, -ax)
				local fw = 2 * math.pi * r / K * 1.25
				piece("Sleeve", Vector3.new(fw, 0.025, SEG * 1.15), cf, shade(cord, rng:NextNumber(0, 0.15)), barrel, 0.1, "Net")
				-- scrim wound round it in a spiral
				if rng:NextNumber() < 0.85 then
					piece("Scrim", Vector3.new(rng:NextNumber(0.08, 0.13), 0.02, rng:NextNumber(0.3, 0.5)),
						cf * CFrame.new(0, 0.025, 0) * CFrame.Angles(0, math.rad(rng:NextNumber(30, 55)) * (ri % 2 == 0 and 1 or -1), rng:NextNumber(-0.3, 0.3)), pick(), barrel, 0.15, "Scrim")
				end
				-- tassels hanging off the underside
				if radial:Dot(Vector3.yAxis) < -0.3 and rng:NextNumber() < 0.42 then
					local len = rng:NextNumber(0.28, 0.85)
					local mid = pos + Vector3.new(0, -len / 2, 0)
					piece("Tassel", Vector3.new(rng:NextNumber(0.06, 0.11), len, 0.02), CFrame.lookAt(mid, mid + tang) * CFrame.Angles(rng:NextNumber(-0.15, 0.15), 0, rng:NextNumber(-0.2, 0.2)), pick(), barrel, 1.0, "Scrim")
				end
			end
			-- binding cord every few rings
			if ri % 4 == 1 then
				for k = 0, K - 1 do
					local ph = (k + 0.5) / K * math.pi * 2
					local radial = u * math.cos(ph) + v * math.sin(ph)
					local tang = ax:Cross(radial).Unit
					local pos = ring.c + radial * (ring.r + 0.075)
					piece("Cord", Vector3.new(2 * math.pi * (ring.r + 0.075) / K * 1.1, 0.045, 0.05), CFrame.fromMatrix(pos, tang, radial, -ax), shade(cord, 0.35), barrel, 0.05)
				end
			end
		end
	end

	folder:SetAttribute("NetSway", true)
	folder:SetAttribute("Pieces", count)
	folder.Parent = m
	return folder
end

return M
