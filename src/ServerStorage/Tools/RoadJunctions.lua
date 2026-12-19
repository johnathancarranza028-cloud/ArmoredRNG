--[[ RoadJunctions (Builder, 15 Dec 2026): fixes for faulty road junctions found by tools/roads/road_junction_check.py
(see the vault note "Road Junction Audit"). Works on a map's road surface parts in Areas.<map>.Ground.

  J.Cx(area)                       the camp road's centre x (the template's origin; the template maps share z)
  J.Surfaces(area)                 { {p, x0, x1, z0, z1, rect} } road surfaces (rect: an axis-aligned Part)
  J.Find(area, name, x0, x1, z0, z1, tol)   the axis-aligned road Part with that box (x relative to J.Cx)
  J.Delete(area, part, log)        removes a road piece and the RoadDetail ruts / verges / puddles lying on it
  J.SetBox(part, x0, x1, z0, z1)   moves / resizes an axis-aligned road Part to that world box (same top, thickness)
  J.Blockers(area, x0, x1, z0, z1) solid things (not road, not ground) standing in a world box
  J.Template(areaName, opts)       the template fixes (doubled flank strips, stubs, slivers, width jumps, the
                                   RoadLink dog-leg); opts.dry lists what it would do
  J.FillGap(area, a, b, log)       fills the gap between two road pieces' facing ends with flat road (a convex
                                   patch made of WedgeParts, then R.Untangle cuts it edge to edge)
Nothing here saves; back up first (MapBackup.<Area>_Roads_preJunction).
]]
local J = {}
local SURF = { Road = true, RoadLink = true, CampRoad = true, CrossStreet = true, Lane = true, DirtRoad = true, Embankment_Road = true,
	NorthBank_Road = true, RoadGround = true }
local DETAIL = { Rut = true, Verge = true, Puddle = true, PuddleRim = true }
J.SURF = SURF

function J.Cx(area)
	local c = area.Ground:FindFirstChild("CampRoad", true)
	return c and c.Position.X or 0
end
local function box(p)
	local cf, s = p.CFrame, p.Size
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	-- (a flat WedgePart lies on its side: local X is up, its footprint is local Y by local Z)
	local corners = p:IsA("WedgePart") and { Vector3.new(1, -1, -1), Vector3.new(1, 1, -1), Vector3.new(1, 1, 1), Vector3.new(1, -1, 1) }
		or { Vector3.new(-1, 1, -1), Vector3.new(1, 1, -1), Vector3.new(1, 1, 1), Vector3.new(-1, 1, 1) }
	for _, c in corners do
		local w = cf:PointToWorldSpace(c * s / 2)
		x0 = math.min(x0, w.X); x1 = math.max(x1, w.X); z0 = math.min(z0, w.Z); z1 = math.max(z1, w.Z)
	end
	return x0, x1, z0, z1
end
J.Box = box
local function isRect(p)
	return p.ClassName == "Part" and math.abs(p.CFrame.UpVector.Y) > 0.999 and (math.abs(p.CFrame.RightVector.X) > 0.999 or math.abs(p.CFrame.RightVector.Z) > 0.999)
end
function J.Surfaces(area)
	local out = {}
	for _, d in area.Ground:GetDescendants() do
		if d:IsA("BasePart") and SURF[d.Name] then
			local x0, x1, z0, z1 = box(d)
			table.insert(out, { p = d, x0 = x0, x1 = x1, z0 = z0, z1 = z1, rect = isRect(d) })
		end
	end
	return out
end
function J.Find(area, name, x0, x1, z0, z1, tol)
	tol = tol or 0.06
	local cx = J.Cx(area)
	for _, s in J.Surfaces(area) do
		if s.rect and (name == nil or s.p.Name == name) and math.abs(s.x0 - cx - x0) < tol and math.abs(s.x1 - cx - x1) < tol
			and math.abs(s.z0 - z0) < tol and math.abs(s.z1 - z1) < tol then return s.p end
	end
end
-- RoadDetail ruts, verges and puddles whose centre lies on this road piece (widened by m) and on no other road
function J.DetailOn(area, part, m)
	m = m or 1.5
	local rd = area:FindFirstChild("Dressing") and area.Dressing:FindFirstChild("RoadDetail")
	if not rd then return {} end
	local x0, x1, z0, z1 = box(part)
	local others = {}
	for _, s in J.Surfaces(area) do if s.p ~= part then table.insert(others, s) end end
	local out = {}
	for _, d in rd:GetDescendants() do
		if d:IsA("BasePart") and DETAIL[d.Name] then
			local p = d.Position
			if p.X > x0 - m and p.X < x1 + m and p.Z > z0 - m and p.Z < z1 + m then
				local onOther = false
				for _, s in others do
					if p.X > s.x0 + 0.2 and p.X < s.x1 - 0.2 and p.Z > s.z0 + 0.2 and p.Z < s.z1 - 0.2 then onOther = true break end
				end
				if not onOther then table.insert(out, d) end
			end
		end
	end
	return out
end
function J.Delete(area, part, log, dry)
	local det = J.DetailOn(area, part)
	local x0, x1, z0, z1 = box(part)
	local cx = J.Cx(area)
	table.insert(log, string.format("delete %s [%g..%g | %g..%g] (rel x %g..%g) + %d detail", part.Name, x0, x1, z0, z1, x0 - cx, x1 - cx, #det))
	if dry then return end
	for _, d in det do d:Destroy() end
	part:Destroy()
end
function J.SetBox(part, x0, x1, z0, z1, log, dry)
	local a0, a1, b0, b1 = box(part)
	if log then table.insert(log, string.format("%s [%g..%g | %g..%g] -> [%g..%g | %g..%g]", part.Name, a0, a1, b0, b1, x0, x1, z0, z1)) end
	if dry then return end
	local cf, s = part.CFrame, part.Size
	local xIsX = math.abs(cf.RightVector.X) > 0.999
	local w, l = x1 - x0, z1 - z0
	part.Size = xIsX and Vector3.new(w, s.Y, l) or Vector3.new(l, s.Y, w)
	part.CFrame = CFrame.new((x0 + x1) / 2, cf.Position.Y, (z0 + z1) / 2) * cf.Rotation
end
function J.Blockers(area, x0, x1, z0, z1, top)
	top = top or 4.2
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = { area }
	local out = {}
	for _, p in workspace:GetPartBoundsInBox(CFrame.new((x0 + x1) / 2, top + 3.05, (z0 + z1) / 2), Vector3.new(x1 - x0 - 0.1, 6, z1 - z0 - 0.1), op) do
		if not SURF[p.Name] and p.Parent.Name ~= "Ground" and (p.CanCollide or p.Transparency < 0.9) and not DETAIL[p.Name] then
			table.insert(out, p:GetFullName():gsub("^Workspace%.Areas%.", "") .. string.format(" (%.0f,%.0f)", p.Position.X, p.Position.Z))
		end
	end
	return out
end

-- the template (21 maps): x relative to the camp road's centre, z as built
local DEL = {
	-- the flank E-W road at z 18.5..29.5 doubling the main road (z 30.5..44) by the flank zones
	-- (outside the N-S roads at +-128..140; the stretch inside is decided per side in J.Template)
	{ "Road", -200, -140, 18.5, 29.5 }, { "Road", -142.75, -140, 18.5, 29.5 }, { "Road", 140, 142.75, 18.5, 29.5 }, { "Road", 140, 200, 18.5, 29.5 },
	-- stubs past the perimeter roads
	{ "Road", -214.75, -212, 30.5, 41.5 }, { "Road", 212, 214.75, 30.5, 41.5 }, { "Road", -214.5, -212, -133, -123 }, { "Road", 212, 214.5, -133, -123 },
	-- 1-wide RoadLink slivers along the south road
	{ "RoadLink", -200, -139.5, -254, -253 }, { "RoadLink", 139.5, 200, -254, -253 },
	-- the RoadLink dog-leg 9.5 studs off the z -73..-63 road, and the N-S stubs that led to it
	{ "RoadLink", -63, -53, -92.5, -86.5 }, { "RoadLink", -53, -7, -92.5, -82.5 }, { "RoadLink", 7, 53, -92.5, -82.5 }, { "RoadLink", 53, 63, -92.5, -86.5 },
	{ "Road", -63, -53, -86.5, -73 }, { "Road", 53, 63, -86.5, -73 },
	-- the 1-wide sliver beside the middle road
	{ "Road", 7, 8, 65, 75 }, { "Road", -8, -7, 65, 75 },
}
local SET = {
	-- the outer flank pieces in line with the main road (z 32..44, 12 wide)
	{ { "Road", -200, -140, 30.5, 41.5 }, { -200, -140, 32, 44 } }, { { "Road", 140, 200, 30.5, 41.5 }, { 140, 200, 32, 44 } },
	-- width jumps 10 -> 12 at z -30
	{ { "Road", -128, -95, -35, -25 }, { -128, -95, -36, -24 } }, { { "Road", 95, 128, -35, -25 }, { 95, 128, -36, -24 } },
	-- width jumps 11 -> 12 (and 0.5 offset) at z -187
	{ { "Road", -139.5, -128.5, -254, -187 }, { -140, -128, -254, -187 } }, { { "Road", 128.5, 139.5, -254, -187 }, { 128, 140, -254, -187 } },
	-- the z -73..-63 road stuck 1.5 out past the N-S road
	{ { "Road", -64.5, -7, -73, -63 }, { -63, -7, -73, -63 } }, { { "Road", 7, 64.5, -73, -63 }, { 7, 63, -73, -63 } },
	{ { "Road", -64.5, -63, -73, -63 }, "delete" }, { { "Road", 63, 64.5, -73, -63 }, "delete" },
}
function J.Template(areaName, opts)
	opts = opts or {}
	local area = workspace.Areas:FindFirstChild(areaName)
	local log = {}
	if not area then return "no area" end
	local cx = J.Cx(area)
	for _, d in DEL do
		local p = J.Find(area, d[1], d[2], d[3], d[4], d[5])
		if p then J.Delete(area, p, log, opts.dry) end
	end
	for _, s in SET do
		local f = s[1]
		local p = J.Find(area, f[1], f[2], f[3], f[4], f[5])
		if p then
			if s[2] == "delete" then J.Delete(area, p, log, opts.dry)
			else
				local t = s[2]
				local bl = J.Blockers(area, cx + t[1], cx + t[2], t[3], t[4])
				if #bl > 0 then table.insert(log, "  blockers: " .. table.concat(bl, "; ")) end
				J.SetBox(p, cx + t[1], cx + t[2], t[3], t[4], log, opts.dry)
			end
		end
	end
	-- inside the N-S roads: the main road (z 32..44) and the flank road (z 18.5..29.5) by the flank zones.
	-- Where the main road already reaches the N-S road (+-128) the flank road beside it is an extra road: delete it.
	-- Where the main road stops at +-95 (the 11 Dec Untangle deleted the Junction pad that joined them, leaving a
	-- 2.5-stud gap): run the main road on to +-128 if the ground is clear, else keep the flank road and join the two
	-- with a 12-stud overlap (flank road from +-83, the strip between them filled).
	for _, sg in { -1, 1 } do
		local M, F
		for _, s in J.Surfaces(area) do
			local a, b = (s.x0 - cx) * sg, (s.x1 - cx) * sg
			local inner, outer = math.min(a, b), math.max(a, b)
			if s.rect and s.p.Name == "Road" and math.abs(s.z0 - 32) < 0.06 and math.abs(s.z1 - 44) < 0.06 and outer > 94 and outer < 128.1 then
				if not M or outer > M.outer then M = { p = s.p, inner = inner, outer = outer } end
			end
			if s.rect and s.p.Name == "Road" and math.abs(s.z0 - 18.5) < 0.06 and math.abs(s.z1 - 29.5) < 0.06 and math.abs(outer - 128) < 0.06 and inner >= 62 then
				F = { p = s.p, inner = inner, outer = outer }
			end
		end
		local function wx(r) return cx + sg * r end
		local function lo(a, b) return math.min(wx(a), wx(b)) end
		local function hi(a, b) return math.max(wx(a), wx(b)) end
		if not M then
			table.insert(log, "side " .. sg .. ": no main road piece (z 32..44) found")
		elseif math.abs(M.outer - 128) < 0.06 then
			if F then J.Delete(area, F.p, log, opts.dry) end
		else
			local bl = J.Blockers(area, lo(M.outer, 128), hi(M.outer, 128), 32, 44)
			local hard = {}
			for _, b in bl do
				if not (b:find("%.Barricades%.Sandbags") or b:find("%.Shrub") or b:find("%.Drift") or b:find("Haystack")) then table.insert(hard, b) end
			end
			if #hard == 0 or opts.forceStraight then
				local x0, x1, z0, z1 = box(M.p)
				if sg < 0 then x0 = cx - 128 else x1 = cx + 128 end
				if #bl > 0 then table.insert(log, "  (on the new stretch: " .. table.concat(bl, "; ") .. ")") end
				J.SetBox(M.p, x0, x1, z0, z1, log, opts.dry)
				if F then J.Delete(area, F.p, log, opts.dry) end
			elseif F then
				-- find a clear 12-stud stretch [k, k + 12] where the two can overlap: the main road runs out to k + 12,
				-- the flank road in to k, and the 2.5-stud strip between them is filled (nearest to the old ends first)
				local function hardIn(x0r, x1r, z0, z1)
					if x1r - x0r < 0.05 then return nil end
					for _, b in J.Blockers(area, lo(x0r, x1r), hi(x0r, x1r), z0, z1) do
						if not (b:find("%.Barricades%.Sandbags") or b:find("%.Shrub") or b:find("%.Drift") or b:find("Haystack")) then return b end
					end
				end
				local best
				local cands = {}
				for k = 70, 116, 0.25 do table.insert(cands, k) end
				table.sort(cands, function(a, b) return math.abs(a - 89) < math.abs(b - 89) end)
				for _, k in cands do
					local e = k + 12
					if e <= 126 and not hardIn(M.outer, math.max(M.outer, e), 32, 44) and not hardIn(math.min(k, F.inner), F.inner, 18.5, 29.5)
						and not hardIn(k, e, 29.5, 32) then best = k break end
				end
				if not best then
					table.insert(log, string.format("side %d: main road stops at %g, blocked (%s) and no clear join: left for a hand fix", sg, M.outer, hard[1]))
				else
					local k, e = best, best + 12
					table.insert(log, string.format("side %d: main road stops at %g, blocked beyond (%s): keep the flank road, join at %g..%g", sg, M.outer, hard[1], k, e))
					if e > M.outer then
						local x0, x1, z0, z1 = box(M.p)
						if sg < 0 then x0 = cx - e else x1 = cx + e end
						J.SetBox(M.p, x0, x1, z0, z1, log, opts.dry)
					end
					local fi = k   -- (a flank road reaching further in, beside the main road, is cut back to the join)
					J.SetBox(F.p, lo(fi, 128), hi(fi, 128), 18.5, 29.5, log, opts.dry)
					table.insert(log, string.format("  new Road [%g..%g | 29.5..32]", lo(k, e), hi(k, e)))
					if not opts.dry then
						local n = M.p:Clone()
						for _, c in n:GetChildren() do c:Destroy() end
						n.Parent = M.p.Parent
						J.SetBox(n, lo(k, e), hi(k, e), 29.5, 32)
					end
				end
			else
				table.insert(log, "side " .. sg .. ": main road stops at " .. M.outer .. ", blocked, and no flank road: left for a hand fix")
			end
		end
	end
	return table.concat(log, "\n")
end

-- after J.Template: each join becomes one square [k, e] x [18.5, 44] that the main and flank roads end against;
-- the N-S roads at +-58 that ran on 13.5 past the z -73..-63 road (to the deleted dog-leg) stop at it; the 7.5 x 2.5
-- stubs left beside the N-S roads' south ends (z 72.5..75) go
function J.Post(areaName, opts)
	opts = opts or {}
	local area = workspace.Areas:FindFirstChild(areaName)
	local log = {}
	local cx = J.Cx(area)
	local S = J.Surfaces(area)
	for _, s in S do
		if s.rect and s.p.Name == "Road" and math.abs(s.z0 - 29.5) < 0.06 and math.abs(s.z1 - 32) < 0.06 and math.abs(s.x1 - s.x0 - 12) < 0.06 then
			local k0, k1 = s.x0, s.x1
			for _, t in S do
				if t.rect and t.p ~= s.p and t.p.Name == "Road" then
					local main = math.abs(t.z0 - 32) < 0.06 and math.abs(t.z1 - 44) < 0.06
					local flank = math.abs(t.z0 - 18.5) < 0.06 and math.abs(t.z1 - 29.5) < 0.06
					if (main or flank) and t.x0 < k1 - 0.05 and t.x1 > k0 + 0.05 then
						-- cut it back to whichever side of the square it runs on to
						if t.x1 - k1 > k0 - t.x0 then J.SetBox(t.p, k1, t.x1, t.z0, t.z1, log, opts.dry) else J.SetBox(t.p, t.x0, k0, t.z0, t.z1, log, opts.dry) end
					end
				end
			end
			J.SetBox(s.p, k0, k1, 18.5, 44, log, opts.dry)
		end
	end
	S = J.Surfaces(area)
	for _, s in S do
		local a, b = s.x0 - cx, s.x1 - cx
		if s.rect and s.p.Name == "Road" and math.abs(s.z0 + 86.5) < 0.06 and s.z1 > -73 and (math.abs(a + 63) < 0.06 and math.abs(b + 53) < 0.06 or math.abs(a - 53) < 0.06 and math.abs(b - 63) < 0.06) then
			-- nothing north of it any more?
			local north = false
			for _, t in S do if t.p ~= s.p and t.z1 <= -86.4 and t.z1 > -87 and t.x1 > s.x0 and t.x0 < s.x1 then north = true end end
			if not north then J.SetBox(s.p, s.x0, s.x1, -73, s.z1, log, opts.dry) end
		end
		if s.rect and s.p.Name == "Road" and math.abs(s.z0 - 72.5) < 0.06 and math.abs(s.z1 - 75) < 0.06 and (math.abs(a + 60.5) < 0.06 and math.abs(b + 53) < 0.06 or math.abs(a - 53) < 0.06 and math.abs(b - 60.5) < 0.06) then
			J.Delete(area, s.p, log, opts.dry)
		end
	end
	return table.concat(log, "\n")
end

-- a hand-picked join [k, e] (x relative, outward from the centre) where J.Template found no clear 12-stud stretch: one
-- square [k, e] x [18.5, 44] that the main road (z 32..44) and the flank road (z 18.5..29.5) end against
function J.Join(areaName, sg, k, e, opts)
	opts = opts or {}
	local area = workspace.Areas:FindFirstChild(areaName)
	local cx = J.Cx(area)
	local log = {}
	local x0, x1 = math.min(cx + sg * k, cx + sg * e), math.max(cx + sg * k, cx + sg * e)
	local M, F
	for _, s in J.Surfaces(area) do
		if s.rect and s.p.Name == "Road" and s.x1 > x0 - 0.1 and s.x0 < x1 + 0.1 then
			if math.abs(s.z0 - 32) < 0.06 and math.abs(s.z1 - 44) < 0.06 then M = s end
			if math.abs(s.z0 - 18.5) < 0.06 and math.abs(s.z1 - 29.5) < 0.06 then F = s end
		end
	end
	if not (M and F) then return "no main / flank road at the join" end
	local hb = {}
	for _, b in { { 32, 44 }, { 29.5, 32 }, { 18.5, 29.5 } } do
		for _, h in J.HardBlockers(area, x0, x1, b[1], b[2]) do table.insert(hb, h) end
	end
	if #hb > 0 then table.insert(log, "  (in the join: " .. table.concat(hb, "; ") .. ")") end
	-- the main road ends at the square's inner side, the flank road starts at its outer side
	if sg > 0 then
		J.SetBox(M.p, M.x0, x0, 32, 44, log, opts.dry); J.SetBox(F.p, x1, F.x1, 18.5, 29.5, log, opts.dry)
	else
		J.SetBox(M.p, x1, M.x1, 32, 44, log, opts.dry); J.SetBox(F.p, F.x0, x0, 18.5, 29.5, log, opts.dry)
	end
	table.insert(log, string.format("  new Road [%g..%g | 18.5..44]", x0, x1))
	if not opts.dry then
		local n = M.p:Clone()
		for _, c in n:GetChildren() do c:Destroy() end
		n.Parent = M.p.Parent
		J.SetBox(n, x0, x1, 18.5, 44)
	end
	return table.concat(log, "\n")
end

-- generic clean-up, any map:
--  slivers (axis pieces under 2 wide) and wedge fragments under 0.5 sq studs go;
--  a RoadLink running beside a road (under 6 apart, along 80 % of its length) goes;
--  a free road end that stops short of another road (within opts.reach, default 15) is run on to it, if the ground
--  is clear (no solid building, wall, tree, wreck or barricade in the new stretch)
local function hardBlockers(area, x0, x1, z0, z1)
	local out = {}
	for _, b in J.Blockers(area, x0, x1, z0, z1) do
		if not (b:find("%.Barricades%.Sandbags") or b:find("%.Shrub") or b:find("%.Drift") or b:find("Haystack") or b:find("%.Wheat") or b:find("Grass")) then table.insert(out, b) end
	end
	return out
end
J.HardBlockers = hardBlockers
function J.Generic(areaName, opts)
	opts = opts or {}
	local reach = opts.reach or 15
	local area = workspace.Areas:FindFirstChild(areaName)
	local R = require(game.ServerStorage.Tools.RoadWorks)
	local log = {}
	local S = J.Surfaces(area)
	for _, s in S do
		local w = math.min(s.x1 - s.x0, s.z1 - s.z0)
		if s.rect and w < 2 then J.Delete(area, s.p, log, opts.dry); s.gone = true
		elseif s.p:IsA("WedgePart") then
			local P = R.Geo.footprint(s.p)
			if math.abs(R.Geo.polyArea(P)) < 0.5 then J.Delete(area, s.p, log, opts.dry); s.gone = true end
		end
	end
	-- RoadLinks doubling a road
	for _, a in S do
		if not a.gone and a.rect and a.p.Name == "RoadLink" then
			local alongX = (a.x1 - a.x0) >= (a.z1 - a.z0)
			local len = alongX and (a.x1 - a.x0) or (a.z1 - a.z0)
			for _, b in S do
				if b ~= a and not b.gone and b.rect and b.p.Name ~= "RoadLink" then
					local bAlongX = (b.x1 - b.x0) >= (b.z1 - b.z0)
					if bAlongX == alongX then
						local gap = alongX and math.max(b.z0 - a.z1, a.z0 - b.z1) or math.max(b.x0 - a.x1, a.x0 - b.x1)
						local ov = alongX and (math.min(a.x1, b.x1) - math.max(a.x0, b.x0)) or (math.min(a.z1, b.z1) - math.max(a.z0, b.z0))
						if gap > 0.05 and gap < 6 and ov >= 0.8 * len then J.Delete(area, a.p, log, opts.dry); a.gone = true break end
					end
				end
			end
		end
	end
	-- free ends that stop short
	local live = {}
	for _, s in S do if not s.gone then s.poly = R.Geo.footprint(s.p); table.insert(live, s) end end
	local function onRoad(x, z, except)
		for _, t in live do
			if t ~= except and x > t.x0 - 0.01 and x < t.x1 + 0.01 and z > t.z0 - 0.01 and z < t.z1 + 0.01 and R.InPoly(t.poly, x, z, 0.01) then return t end
		end
	end
	for _, s in live do
		if s.rect then
			local alongX = (s.x1 - s.x0) >= (s.z1 - s.z0)
			for _, dir in { -1, 1 } do
				-- the end edge, and is anything just beyond it?
				local function pt(t, f)   -- t: distance out from the end, f: 0..1 across the end
					if alongX then return (dir > 0 and s.x1 or s.x0) + dir * t, s.z0 + (s.z1 - s.z0) * f
					else return s.x0 + (s.x1 - s.x0) * f, (dir > 0 and s.z1 or s.z0) + dir * t end
				end
				local touched = false
				for f = 0.05, 0.96, 0.1 do local x, z = pt(0.05, f); if onRoad(x, z, s) then touched = true break end end
				if not touched then
					local hitT, T
					for k = 1, reach * 4 do
						local t = k * 0.25
						local x, z = pt(t, 0.5)
						if onRoad(x, z, s) then hitT = t break end
					end
					if hitT then
						-- run on until the whole end has met the road (it may meet a slanted edge)
						local Tmin = hitT
						T = hitT
						for _, f in { 0.02, 0.98 } do
							local tt = math.max(0.05, hitT - 4)
							while tt < hitT + 4 do local x, z = pt(tt, f); if onRoad(x, z, s) then break end; tt += 0.05 end
							T = math.max(T, tt); Tmin = math.min(Tmin, tt)
						end
						-- (a road met at a slant, more than 3 studs from square across the end: left for J.FillGap)
						if T - Tmin > 3 or T >= hitT + 3.95 then hitT = nil; table.insert(log, string.format("short end of %s [%g..%g | %g..%g] meets a slanted road: left for FillGap", s.p.Name, s.x0, s.x1, s.z0, s.z1)) end
					end
					if hitT then
						local x0, x1, z0, z1 = s.x0, s.x1, s.z0, s.z1
						if alongX then if dir > 0 then x1 += T else x0 -= T end else if dir > 0 then z1 += T else z0 -= T end end
						local nx0, nx1, nz0, nz1
						if alongX then nx0, nx1, nz0, nz1 = (dir > 0 and s.x1 or x0), (dir > 0 and x1 or s.x0), z0, z1 else nx0, nx1, nz0, nz1 = x0, x1, (dir > 0 and s.z1 or z0), (dir > 0 and z1 or s.z0) end
						local hb = hardBlockers(area, nx0, nx1, nz0, nz1)
						if #hb == 0 then
							J.SetBox(s.p, x0, x1, z0, z1, log, opts.dry)
							s.x0, s.x1, s.z0, s.z1 = x0, x1, z0, z1
							if not opts.dry then s.poly = R.Geo.footprint(s.p) end
						else
							table.insert(log, string.format("short end of %s [%g..%g | %g..%g] (%.1f short) blocked: %s", s.p.Name, s.x0, s.x1, s.z0, s.z1, T, hb[1]))
						end
					end
				end
			end
		end
	end
	return table.concat(log, "\n")
end

-- a flat wedge (right triangle Q, A, B with the right angle at Q) cut from road part src, the way RoadWorks.Untangle
-- makes them: local X vertical, same top and thickness as src
function J.Wedge(src, Q, A, B)
	local y, th = src.Position.Y, src.Size.Y
	Q, A, B = Vector3.new(Q.X, y, Q.Y), Vector3.new(A.X, y, A.Y), Vector3.new(B.X, y, B.Y)
	local la, lb = (A - Q).Magnitude, (B - Q).Magnitude
	if la < 0.05 or lb < 0.05 then return end
	local vZ = (Q - A).Unit; local vY = (B - Q).Unit
	local vX = vY:Cross(vZ)
	local w = Instance.new("WedgePart")
	w.Name = src.Name; w.Color = src.Color; w.Material = src.Material; w.MaterialVariant = src.MaterialVariant
	w.Reflectance = src.Reflectance; w.Transparency = src.Transparency; w.Anchored = true
	w.CanCollide = src.CanCollide; w.CanQuery = src.CanQuery; w.CanTouch = src.CanTouch; w.CastShadow = false
	w.CollisionGroup = src.CollisionGroup; w.Locked = src.Locked
	w.TopSurface = Enum.SurfaceType.Smooth; w.BottomSurface = Enum.SurfaceType.Smooth
	for k, val in src:GetAttributes() do w:SetAttribute(k, val) end
	for _, t in src:GetTags() do w:AddTag(t) end
	w.Size = Vector3.new(th, lb, la)
	w.CFrame = CFrame.fromMatrix(Q + vY * lb / 2 - vZ * la / 2, vX, vY, vZ)
	w:SetAttribute("JunctionFill", true)
	w.Parent = src.Parent
	return w
end

-- a square road end that stops short of a road crossing it at a slant: run the end on to where its nearer corner
-- meets that road, then fill the triangle left between the end and the slanted edge with a flat wedge
function J.FillGap(areaName, opts)
	opts = opts or {}
	local reach = opts.reach or 25
	local area = workspace.Areas:FindFirstChild(areaName)
	local R = require(game.ServerStorage.Tools.RoadWorks)
	local log = {}
	local S = J.Surfaces(area)
	for _, s in S do s.poly = R.Geo.footprint(s.p) end
	local function onRoad(x, z, except)
		for _, t in S do
			if t ~= except and x > t.x0 - 0.01 and x < t.x1 + 0.01 and z > t.z0 - 0.01 and z < t.z1 + 0.01 and R.InPoly(t.poly, x, z, 0.005) then return t end
		end
	end
	for _, s in S do
		if s.rect and s.p:IsA("Part") then
			local ax = (s.x1 - s.x0) >= (s.z1 - s.z0)
			for _, dir in { -1, 1 } do
				local function pt(t, f)
					if ax then return (dir > 0 and s.x1 or s.x0) + dir * t, s.z0 + (s.z1 - s.z0) * f
					else return s.x0 + (s.x1 - s.x0) * f, (dir > 0 and s.z1 or s.z0) + dir * t end
				end
				local touched = false
				for f = 0.05, 0.96, 0.1 do local x, z = pt(0.05, f); if onRoad(x, z, s) then touched = true break end end
				if not touched then
					local function hit(f)
						local t = 0
						while t < reach do
							t += 0.25
							local x, z = pt(t, f)
							local o = onRoad(x, z, s)
							if o then
								local lo, hi = t - 0.25, t
								for _ = 1, 12 do local m = (lo + hi) / 2; local mx, mz = pt(m, f); if onRoad(mx, mz, s) then hi = m else lo = m end end
								return hi, o
							end
						end
					end
					local tA, oA = hit(0.002)
					local tB, oB = hit(0.998)
					if tA and tB and oA == oB and math.abs(tA - tB) > 0.05 then
						local tmin, tmax = math.min(tA, tB), math.max(tA, tB)
						-- the slanted edge must be straight between the two hits: its middle lies on the edge too
						local tm = hit(0.5)
						if tm and math.abs(tm - (tA + tB) / 2) < 0.1 then
							local x0, x1, z0, z1 = s.x0, s.x1, s.z0, s.z1
							if ax then if dir > 0 then x1 += tmax else x0 -= tmax end else if dir > 0 then z1 += tmax else z0 -= tmax end end
							local bx0, bx1, bz0, bz1
							if ax then bx0, bx1, bz0, bz1 = math.min(s.x0, x0, s.x1, x1), math.max(s.x0, x0, s.x1, x1), z0, z1 else bx0, bx1, bz0, bz1 = x0, x1, math.min(s.z0, z0, s.z1, z1), math.max(s.z0, z0, s.z1, z1) end
							if ax then if dir > 0 then bx0 = s.x1 else bx1 = s.x0 end else if dir > 0 then bz0 = s.z1 else bz1 = s.z0 end end
							local hb = J.HardBlockers(area, bx0, bx1, bz0, bz1)
							if #hb > 0 then
								table.insert(log, string.format("slanted gap at %s [%g..%g | %g..%g] blocked: %s", s.p.Name, s.x0, s.x1, s.z0, s.z1, hb[1]))
							else
								-- square run-on to tmin
								local n0, n1, m0, m1 = s.x0, s.x1, s.z0, s.z1
								if ax then if dir > 0 then n1 += tmin else n0 -= tmin end else if dir > 0 then m1 += tmin else m0 -= tmin end end
								-- triangle: far corner after the run-on (Q), near corner after the run-on (A), far hit (B)
								local fFar = (tA > tB) and 0 or 1
								local function P2(t, f) local x, z = pt(t, f); return Vector2.new(x, z) end
								local Q, A, B = P2(tmin, fFar), P2(tmin, 1 - fFar), P2(tmax, fFar)
								table.insert(log, string.format("slanted gap at %s [%g..%g | %g..%g] end %d: run on %.2f, wedge %.2f x %.2f", s.p.Name, s.x0, s.x1, s.z0, s.z1, dir, tmin, (A - Q).Magnitude, tmax - tmin))
								if not opts.dry then
									if tmin > 0.01 then J.SetBox(s.p, n0, n1, m0, m1) end
									local w = J.Wedge(s.p, Q, A, B)
									s.x0, s.x1, s.z0, s.z1 = n0, n1, m0, m1
									s.poly = R.Geo.footprint(s.p)
									if w then
										local P = R.Geo.footprint(w)
										local wx0, wx1, wz0, wz1 = math.huge, -math.huge, math.huge, -math.huge
										for _, q in P do wx0 = math.min(wx0, q.X); wx1 = math.max(wx1, q.X); wz0 = math.min(wz0, q.Y); wz1 = math.max(wz1, q.Y) end
										table.insert(S, { p = w, poly = P, x0 = wx0, x1 = wx1, z0 = wz0, z1 = wz1, rect = false })
									end
								end
							end
						else
							table.insert(log, string.format("slanted gap at %s [%g..%g | %g..%g] end %d: edge not straight (%s, %s, %s): hand fix", s.p.Name, s.x0, s.x1, s.z0, s.z1, dir, tostring(tA), tostring(tm), tostring(tB)))
						end
					elseif tA and tB and oA ~= oB then
						table.insert(log, string.format("gap at %s [%g..%g | %g..%g] end %d: corners meet two roads (%.2f %s, %.2f %s): hand fix", s.p.Name, s.x0, s.x1, s.z0, s.z1, dir, tA, oA.p.Name, tB, oB.p.Name))
					end
				 end
			end
		end
	end
	return table.concat(log, "\n")
end

-- new flat road over a convex world polygon, minus every road already there: the leftover is drawn as square
-- pieces and flat wedges in frame u (the way RoadWorks.Untangle draws its cuts), copying src's look
function J.Patch(area, poly, src, u, log, dry)
	local R = require(game.ServerStorage.Tools.RoadWorks)
	local G = R.Geo
	local v = Vector2.new(-u.Y, u.X)
	local pieces = { G.ccw(poly) }
	for _, d in area.Ground:GetDescendants() do
		if d:IsA("BasePart") and SURF[d.Name] and math.abs((d:IsA("WedgePart") and d.Position.Y + d.Size.X / 2 or d.Position.Y + d.Size.Y / 2) - (src.Position.Y + src.Size.Y / 2)) < 0.15 then
			local Q = G.footprint(d)
			local nxt = {}
			for _, P in pieces do
				if G.penetration(P, Q) > 0.001 then
					for _, S in G.subtract(P, Q, u) do table.insert(nxt, S) end
				else table.insert(nxt, P) end
			end
			pieces = nxt
		end
	end
	local made, areaSum = 0, 0
	local y, th = src.Position.Y, src.Size.Y
	local function world(q) local w = u * q.X + v * q.Y; return Vector3.new(w.X, y, w.Y) end
	local minPiece = 0.5            -- (a smaller leftover is a crack nobody sees, and a part nobody needs)
	local total = 0
	for _, P in pieces do local a = math.abs(G.polyArea(P)); if a > minPiece then total += a end end
	if total < 1.0 then pieces = {} end
	for _, P in pieces do
		local a = math.abs(G.polyArea(P))
		if a > minPiece then
			areaSum += a
			local L = {}
			for _, q in P do table.insert(L, Vector2.new(q:Dot(u), q:Dot(v))) end
			local rs, ts = G.decompose(G.ccw(L))
			for _, r in rs do
				if not dry then
					local p = src:Clone()
					for _, c in p:GetChildren() do c:Destroy() end
					local c = world(Vector2.new((r.x0 + r.x1) / 2, (r.y0 + r.y1) / 2))
					p.Size = Vector3.new(r.x1 - r.x0, th, r.y1 - r.y0)
					p.CFrame = CFrame.fromMatrix(c, Vector3.new(u.X, 0, u.Y), Vector3.yAxis)
					p:SetAttribute("JunctionFill", true)
					p.Parent = src.Parent
				end
				made += 1
			end
			for _, T in ts do
				if not dry then
					local Q, A, B = world(T[1]), world(T[2]), world(T[3])
					J.Wedge(src, Vector2.new(Q.X, Q.Z), Vector2.new(A.X, A.Z), Vector2.new(B.X, B.Z))
				end
				made += 1
			end
		end
	end
	if log then table.insert(log, string.format("patch %.1f sq studs in %d parts beside %s (%.1f, %.1f)", areaSum, made, src.Name, src.Position.X, src.Position.Z)) end
	return made, areaSum
end

-- gaps of 0.05..maxGap studs between two road pieces that no third piece fills: patch the strip between the two
-- facing edges (clipped to radius r of the gap) with new road
local function closest(P, Q)
	local best
	for pass = 1, 2 do
		local A, B = pass == 1 and P or Q, pass == 1 and Q or P
		for _, p in A do
			for j = 1, #B do
				local a, b = B[j], B[j % #B + 1]
				local e = b - a
				local L = e:Dot(e)
				local t = L == 0 and 0 or math.clamp((p - a):Dot(e) / L, 0, 1)
				local q = a + e * t
				local d = (p - q).Magnitude
				if not best or d < best.d then
					best = { d = d, pa = pass == 1 and p or q, pb = pass == 1 and q or p }
				end
			end
		end
	end
	return best
end
local function edgeNear(P, pt, nrm)
	-- the edge through pt; at a corner, the one facing across the gap (most square to nrm)
	local best, bd, bs
	for j = 1, #P do
		local a, b = P[j], P[j % #P + 1]
		local e = b - a
		local L = e:Dot(e)
		if L > 1e-8 then
			local t = math.clamp((pt - a):Dot(e) / L, 0, 1)
			local d = (pt - (a + e * t)).Magnitude
			local sq = math.abs(e.Unit:Dot(nrm))
			if not bd or d < bd - 1e-3 or (d < bd + 1e-3 and sq < bs) then bd, bs, best = d, sq, { a, b } end
		end
	end
	return best
end
function J.CloseGaps(areaName, opts)
	opts = opts or {}
	local maxGap, rad = opts.maxGap or 6, opts.r or 8
	local area = workspace.Areas:FindFirstChild(areaName)
	local R = require(game.ServerStorage.Tools.RoadWorks)
	local G = R.Geo
	local log = {}
	local S = J.Surfaces(area)
	for _, s in S do s.poly = G.ccw(G.footprint(s.p)); s.top = s.p:IsA("WedgePart") and s.p.Position.Y + s.p.Size.X / 2 or s.p.Position.Y + s.p.Size.Y / 2 end
	local function covered(pt, a, b)
		for _, t in S do
			if t ~= a and t ~= b and pt.X > t.x0 - 0.01 and pt.X < t.x1 + 0.01 and pt.Y > t.z0 - 0.01 and pt.Y < t.z1 + 0.01 and R.InPoly(t.poly, pt.X, pt.Y, -0.01) then return true end
		end
	end
	local done = 0
	local jobs = {}
	for i = 1, #S do for j = i + 1, #S do
		local a, b = S[i], S[j]
		if math.abs(a.top - b.top) < 0.05 and a.x0 < b.x1 + maxGap and b.x0 < a.x1 + maxGap and a.z0 < b.z1 + maxGap and b.z0 < a.z1 + maxGap then
			local c = closest(a.poly, b.poly)
			if c.d > 0.3 and c.d < maxGap then
				local m = (c.pa + c.pb) / 2
				if not covered(m, a, b) then
					-- the facing edges, clipped to the stretch where they face each other (their shared span across the
					-- gap direction), and to within rad of m
					local pts = {}
					local nrm = (c.pb - c.pa).Unit
					local tax = Vector2.new(-nrm.Y, nrm.X)
					local E = { edgeNear(a.poly, c.pa, nrm), edgeNear(b.poly, c.pb, nrm) }
					local lo, hi = -rad, rad
					-- two long sides running side by side are two roads (or a doubled strip): not a joint to close
					local da, db = E[1][2] - E[1][1], E[2][2] - E[2][1]
					if da.Magnitude > 14.5 and db.Magnitude > 14.5 and math.abs(da.Unit.X * db.Unit.Y - da.Unit.Y * db.Unit.X) < 0.05 and c.d > 1 then lo, hi = 1, 0 end
					for _, e in E do
						local t0, t1 = (e[1] - m):Dot(tax), (e[2] - m):Dot(tax)
						lo = math.max(lo, math.min(t0, t1)); hi = math.min(hi, math.max(t0, t1))
					end
					if hi - lo > 0.1 then
						for _, e in E do
							local p0, p1 = e[1], e[2]
							local t0, t1 = (p0 - m):Dot(tax), (p1 - m):Dot(tax)
							if math.abs(t1 - t0) < 1e-4 then table.insert(pts, p0); table.insert(pts, p1)
							else
								for _, tt in { lo, hi } do table.insert(pts, p0 + (p1 - p0) * math.clamp((tt - t0) / (t1 - t0), 0, 1)) end
							end
						end
					end
					-- convex hull of the (up to) four points
					table.sort(pts, function(p, q) return p.X < q.X or (p.X == q.X and p.Y < q.Y) end)
					local function cr(o, p, q) return (p.X - o.X) * (q.Y - o.Y) - (p.Y - o.Y) * (q.X - o.X) end
					local H = {}
					for _, p in pts do while #H >= 2 and cr(H[#H - 1], H[#H], p) <= 1e-9 do table.remove(H) end; table.insert(H, p) end
					local lo = #H + 1
					for k = #pts - 1, 1, -1 do local p = pts[k]; while #H >= lo and cr(H[#H - 1], H[#H], p) <= 1e-9 do table.remove(H) end; table.insert(H, p) end
					table.remove(H)
					local hb = {}
					if #H >= 3 then
						local bx0, bx1, bz0, bz1 = math.huge, -math.huge, math.huge, -math.huge
						for _, q in H do bx0 = math.min(bx0, q.X); bx1 = math.max(bx1, q.X); bz0 = math.min(bz0, q.Y); bz1 = math.max(bz1, q.Y) end
						hb = J.HardBlockers(area, bx0, bx1, bz0, bz1)
						if #hb > 0 then table.insert(log, string.format("gap %.2f between %s and %s at (%.1f, %.1f) blocked: %s", c.d, a.p.Name, b.p.Name, m.X, m.Y, hb[1])) end
					end
					if #H >= 3 and #hb == 0 then
						-- frame: the longer piece's square frame
						local src = (a.p:IsA("Part") and (not b.p:IsA("Part") or a.p.Size.X * a.p.Size.Z >= b.p.Size.X * b.p.Size.Z)) and a.p or (b.p:IsA("Part") and b.p or a.p)
						if src:IsA("Part") then
							local u = Vector2.new(src.CFrame.RightVector.X, src.CFrame.RightVector.Z).Unit
							-- (one pass over the gaps found at the start: patching again and again chases ever thinner
							-- slivers along a narrowing gap and leaves a pile of crumbs)
							table.insert(jobs, { H = H, src = src, u = u, what = string.format("gap %.2f between %s and %s at (%.1f, %.1f)", c.d, a.p.Name, b.p.Name, m.X, m.Y) })
						end
					end
				end
			end
		end
	end end
	for _, jb in jobs do
		local sub = {}
		local made = J.Patch(area, jb.H, jb.src, jb.u, sub, opts.dry)
		if made > 0 then table.insert(log, jb.what); table.insert(log, sub[1]); done += 1 end
	end
	return table.concat(log, "\n"), done
end

return J
