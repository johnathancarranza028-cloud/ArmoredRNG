--[[
	RoadWorks — joins up each map's road network and dresses the roads for their front.
	  1. Connect: a road that stops short of another road straight ahead (gap up to 90 studs, nothing built in
	     the way) is extended to meet it; overlapping junctions get one flush pad so they don't flicker.
	  2. Detail (Dressing.RoadDetail, visual only: no collision, no ray hits, so pathing and cover are untouched),
	     broken off wherever another road crosses:
	       city (Paris, Leningrad)  kerbs, drains / manholes, cobbles in Paris, tram rails on Leningrad's long roads
	       ruins (Stalingrad)       broken kerbs, rubble and shell holes in the road
	       snow (Moscow, Bastogne, the Bulge)  packed-snow ruts, snow banks pushed to the sides, telegraph line
	       country (Normandy, Kursk, D-Day, Pacific, Tunisia)  wheel ruts, verges, puddles / sand drifts,
	                                telegraph poles and wires
	     and a wooden fingerpost at every junction.
	R.Run(areaName) -> summary (idempotent: rebuilds RoadDetail each time; extensions are only done once)
]]
local R = {}
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function isRoad(d) return d:IsA("BasePart") and (d.Name:find("Road") ~= nil or d.Name == "Lane" or d.Name == "CrossStreet") end

local STYLE = {
	Paris = "City", Leningrad = "City", Stalingrad = "Ruins", Berlin = "Ruins",
	Moscow = "Snow", Bastogne = "Snow", Bulge = "Snow",
	Normandy = "Country", Kursk = "Country", DDay = "Country", Pacific = "Country", Tunisia = "Desert",
	-- Peleliu's roads were crushed coral like the airfield: pale drifts and ruts, no grass verges
	JPeleliu = "Desert",
}
STYLE.JLuzon = "City"; STYLE.JNagasaki = "City"; STYLE.JHiroshima = "City"; STYLE.JTokyo = "Ruins"
STYLE.JIwoJima = "Desert"

local function rectOf(p)
	local h = p.Size / 2
	local ax = math.abs(p.CFrame.RightVector.X) > 0.5
	local sx, sz = ax and h.X or h.Z, ax and h.Z or h.X
	return { x0 = p.Position.X - sx, x1 = p.Position.X + sx, z0 = p.Position.Z - sz, z1 = p.Position.Z + sz, part = p, top = p.Position.Y + h.Y }
end
local function alongX(r) return (r.x1 - r.x0) >= (r.z1 - r.z0) end
local function setRect(r)
	-- write the rectangle back to the part (keeps its thickness and Y)
	local p = r.part
	local w, l = r.x1 - r.x0, r.z1 - r.z0
	p.Size = Vector3.new(w, p.Size.Y, l)
	p.CFrame = CFrame.new((r.x0 + r.x1) / 2, p.Position.Y, (r.z0 + r.z1) / 2)
end

function R.Run(areaName)
	local area = workspace.Areas:FindFirstChild(areaName)
	if not area then return "no area" end
	local style = STYLE[areaName] or "Country"
	local rng = Random.new(#areaName * 131)
	local roads = {}
	for _, d in area.Ground:GetDescendants() do if isRoad(d) then table.insert(roads, rectOf(d)) end end
	local blockers = {}
	for _, n in { "Buildings", "Barricades", "Props", "Nature" } do local f = area:FindFirstChild(n); if f then table.insert(blockers, f) end end
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = blockers
	local function clear(x0, x1, z0, z1, y)
		local parts = workspace:GetPartBoundsInBox(CFrame.new((x0 + x1) / 2, y + 3, (z0 + z1) / 2), Vector3.new(math.max(0.5, x1 - x0), 4, math.max(0.5, z1 - z0)), op)
		for _, q in parts do if q.CanCollide and q.Transparency < 0.9 then return false end end
		return true
	end

	-- 1. connect loose ends to the road straight ahead
	local joined = 0
	for i, r in roads do
		if not r.part:GetAttribute("Joined") then
			local ax = alongX(r)
			for _, e in { -1, 1 } do
				local ex = ax and (e < 0 and r.x0 or r.x1) or (r.x0 + r.x1) / 2
				local ez = ax and (r.z0 + r.z1) / 2 or (e < 0 and r.z0 or r.z1)
				local touching = false
				local best, bestO
				for j, o in roads do if j ~= i then
					if ex >= o.x0 - 0.5 and ex <= o.x1 + 0.5 and ez >= o.z0 - 0.5 and ez <= o.z1 + 0.5 then touching = true end
					local d
					if ax then if ez >= o.z0 and ez <= o.z1 then d = e > 0 and (o.x0 - ex) or (ex - o.x1) end
					else if ex >= o.x0 and ex <= o.x1 then d = e > 0 and (o.z0 - ez) or (ez - o.z1) end end
					if d and d > 0 and (not best or d < best) then best, bestO = d, o end
				end end
				if not touching and best and best <= 90 then
					-- run on to the middle of the road ahead
					local o = bestO
					local reach = best + (ax and (o.x1 - o.x0) or (o.z1 - o.z0)) / 2
					local n = { x0 = r.x0, x1 = r.x1, z0 = r.z0, z1 = r.z1 }
					if ax then if e > 0 then n.x1 += reach else n.x0 -= reach end
					else if e > 0 then n.z1 += reach else n.z0 -= reach end end
					-- only the new stretch has to be clear of buildings
					local sx0, sx1, sz0, sz1
					if ax then sx0, sx1 = (e > 0) and r.x1 or n.x0, (e > 0) and n.x1 or r.x0; sz0, sz1 = r.z0 + 1, r.z1 - 1
					else sz0, sz1 = (e > 0) and r.z1 or n.z0, (e > 0) and n.z1 or r.z0; sx0, sx1 = r.x0 + 1, r.x1 - 1 end
					if clear(sx0, sx1, sz0, sz1, r.top) then
						r.x0, r.x1, r.z0, r.z1 = n.x0, n.x1, n.z0, n.z1
						setRect(r)
						joined += 1
					end
				end
			end
			r.part:SetAttribute("Joined", true)
		end
	end

	-- 2. detail
	local dressing = area:FindFirstChild("Dressing")
	if not dressing then dressing = Instance.new("Folder"); dressing.Name = "Dressing"; dressing.Parent = area end
	local old = dressing:FindFirstChild("RoadDetail"); if old then old:Destroy() end
	local D = Instance.new("Model"); D.Name = "RoadDetail"
	local count = 0
	local function P(name, size, cf, col, mat, shape, shadow)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = shadow == true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = D; count += 1
		return p
	end
	-- junction pads: where two roads overlap, one flush pad on top stops the surfaces fighting
	local junctions = {}
	for i = 1, #roads do for j = i + 1, #roads do
		local a, b = roads[i], roads[j]
		local x0, x1, z0, z1 = math.max(a.x0, b.x0), math.min(a.x1, b.x1), math.max(a.z0, b.z0), math.min(a.z1, b.z1)
		if x1 - x0 > 1 and z1 - z0 > 1 then
			local top = math.max(a.top, b.top)
			local pad = P("Junction", Vector3.new(x1 - x0, 0.04, z1 - z0), CFrame.new((x0 + x1) / 2, top + 0.005, (z0 + z1) / 2), a.part.Color, a.part.Material)
			table.insert(junctions, { x0 = x0, x1 = x1, z0 = z0, z1 = z1, top = top, a = a, b = b })
		end
	end end
	-- along-road intervals that are free of crossings (for strips that must break at junctions)
	local function freeSpans(r)
		local ax = alongX(r)
		local s0, s1 = ax and r.x0 or r.z0, ax and r.x1 or r.z1
		local cuts = {}
		for _, o in roads do if o ~= r then
			local x0, x1, z0, z1 = math.max(r.x0, o.x0), math.min(r.x1, o.x1), math.max(r.z0, o.z0), math.min(r.z1, o.z1)
			if x1 - x0 > 0.5 and z1 - z0 > 0.5 and alongX(o) ~= ax then
				table.insert(cuts, ax and { x0 - 1, x1 + 1 } or { z0 - 1, z1 + 1 })
			end
		end end
		-- and wherever a building stands on the road, nothing is drawn under it
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		local bStart
		for s = s0, s1, 2 do
			local x, z = ax and s or cx, ax and cz or s
			local blocked = not clear(x - 1, x + 1, z - 1, z + 1, r.top)
			if blocked and not bStart then bStart = s end
			if not blocked and bStart then table.insert(cuts, { bStart - 2, s + 1 }); bStart = nil end
		end
		if bStart then table.insert(cuts, { bStart - 2, s1 + 1 }) end
		table.sort(cuts, function(a, b) return a[1] < b[1] end)
		local spans, cur = {}, s0
		for _, c in cuts do
			if c[1] > cur + 1 then table.insert(spans, { cur, c[1] }) end
			cur = math.max(cur, c[2])
		end
		if s1 > cur + 1 then table.insert(spans, { cur, s1 }) end
		return spans
	end
	-- a strip lying on road r, from along-coordinate a to b, at a side offset `off` from the centre line
	local function strip(r, a, b, off, width, thick, yOff, name, col, mat, shadow)
		local ax = alongX(r)
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		local mid = (a + b) / 2
		local pos = ax and Vector3.new(mid, r.top + yOff + thick / 2, cz + off) or Vector3.new(cx + off, r.top + yOff + thick / 2, mid)
		local size = ax and Vector3.new(b - a, thick, width) or Vector3.new(width, thick, b - a)
		return P(name, size, CFrame.new(pos), col, mat, nil, shadow)
	end
	local function point(r, s, off, yOff)
		local ax = alongX(r)
		local cx, cz = (r.x0 + r.x1) / 2, (r.z0 + r.z1) / 2
		return ax and Vector3.new(s, r.top + yOff, cz + off) or Vector3.new(cx + off, r.top + yOff, s)
	end
	local function onAnyRoad(p, pad)
		for _, o in roads do if p.X > o.x0 - pad and p.X < o.x1 + pad and p.Z > o.z0 - pad and p.Z < o.z1 + pad then return true end end
		return false
	end
	local ground = area:FindFirstChild("Ground")
	local rpG = RaycastParams.new(); rpG.FilterType = Enum.RaycastFilterType.Include; rpG.FilterDescendantsInstances = { ground }
	local function groundY(p) local h = workspace:Raycast(p + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), rpG); return h and h.Position.Y or p.Y end

	local base = roads[1] and roads[1].part.Color or rgb(90, 80, 70)
	local rut = base:Lerp(rgb(0, 0, 0), 0.28)
	if areaName == "Paris" then
		for _, r in roads do r.part.Material = Enum.Material.Cobblestone; r.part.Color = rgb(110, 106, 100) end
		for _, j in D:GetChildren() do if j.Name == "Junction" then j.Material = Enum.Material.Cobblestone; j.Color = rgb(110, 106, 100) end end
	end
	for _, r in roads do
		local ax = alongX(r)
		local w = ax and (r.z1 - r.z0) or (r.x1 - r.x0)
		local len = ax and (r.x1 - r.x0) or (r.z1 - r.z0)
		local spans = freeSpans(r)
		for _, sp in spans do
			local a, b = sp[1], sp[2]
			if style == "City" or style == "Ruins" then
				-- kerbstones along both edges (the ruined city's are broken up)
				for _, sd in { -1, 1 } do
					if style == "Ruins" then
						local s = a
						while s < b - 1 do
							local l = rng:NextNumber(2, 7)
							if rng:NextNumber() < 0.7 then strip(r, s, math.min(b, s + l), sd * (w / 2 - 0.2), 0.4, 0.22, 0, "Kerb", rgb(120, 112, 104), Enum.Material.Concrete, true) end
							s += l + rng:NextNumber(0.5, 3)
						end
					else
						strip(r, a, b, sd * (w / 2 - 0.2), 0.4, 0.22, 0, "Kerb", rgb(150, 146, 138), Enum.Material.Concrete, true)
					end
				end
				-- drains / manholes
				for s = a + 6, b - 4, 22 do
					local p = point(r, s, (rng:NextNumber() < 0.5 and -1 or 1) * (w / 2 - 0.9), 0.012)
					P("Manhole", Vector3.new(0.02, 1.2, 1.2), CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), rgb(52, 50, 48), Enum.Material.DiamondPlate, Enum.PartType.Cylinder)
				end
				-- Leningrad's long avenues carry tram lines
				if areaName == "Leningrad" and len > 100 then
					for _, off in { -0.75, 0.75 } do strip(r, a, b, off, 0.12, 0.03, 0, "TramRail", rgb(120, 118, 114), Enum.Material.Metal) end
				end
			else
				-- wheel and track ruts: two worn lanes, darker (packed snow is greyer, sand paler)
				local rc = style == "Snow" and rgb(150, 150, 152) or (style == "Desert" and base:Lerp(rgb(255, 240, 210), 0.12) or rut)
				for _, off in { -w * 0.24, w * 0.24 } do
					strip(r, a, b, off + rng:NextNumber(-0.2, 0.2), math.min(1.2, w * 0.12), 0.02, 0.004, "Rut", rc, style == "Snow" and Enum.Material.Snow or Enum.Material.Mud)
				end
				-- verges: a strip of the roadside colour each side
				local vc = style == "Snow" and rgb(236, 240, 246) or (style == "Desert" and rgb(214, 190, 140) or rgb(108, 116, 70))
				for _, sd in { -1, 1 } do
					strip(r, a, b, sd * (w / 2 + 0.55), 1.1, 0.03, -0.05, "Verge", vc, style == "Snow" and Enum.Material.Snow or (style == "Desert" and Enum.Material.Sand or Enum.Material.Grass))
				end
				if style == "Snow" then
					-- snow ploughed up into banks along both sides
					for _, sd in { -1, 1 } do
						for s = a + 2, b - 2, 7 do
							local p = point(r, s + rng:NextNumber(-1, 1), sd * (w / 2 + 1.2), 0)
							if not onAnyRoad(p, 0.5) then
								local sz = rng:NextNumber(3, 5)
								P("SnowBank", Vector3.new(sz, sz * 0.32, sz * 0.7), CFrame.new(p.X, groundY(p) - sz * 0.05, p.Z) * CFrame.Angles(0, ax and 0 or math.rad(90), 0), rgb(240, 243, 248), Enum.Material.Snow, Enum.PartType.Ball)
							end
						end
					end
				elseif style == "Desert" then
					-- sand blown across the road
					for _ = 1, math.floor((b - a) / 30) do
						local p = point(r, rng:NextNumber(a + 3, b - 3), rng:NextNumber(-w / 2, w / 2), 0.01)
						P("SandDrift", Vector3.new(rng:NextNumber(3, 6), 0.08, rng:NextNumber(1.2, 2.5)), CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), rgb(222, 198, 150), Enum.Material.Sand)
					end
				else
					-- puddles in the ruts
					for _ = 1, math.floor((b - a) / 35) do
						local p = point(r, rng:NextNumber(a + 3, b - 3), (rng:NextNumber() < 0.5 and -1 or 1) * w * 0.24, 0.02)
						local pd = P("Puddle", Vector3.new(0.02, rng:NextNumber(1.2, 2.4), rng:NextNumber(2, 4)), CFrame.new(p) * CFrame.Angles(0, ax and math.rad(90) or 0, math.rad(90)), rgb(70, 82, 90), Enum.Material.Glass, Enum.PartType.Cylinder)
						pd.Transparency = 0.25; pd.Reflectance = 0.15
					end
				end
			end
			-- shell holes / patched potholes in the road on the hard-fought fronts
			if style == "Ruins" or areaName == "Kursk" or areaName == "Leningrad" or areaName == "Bastogne" then
				for _ = 1, math.floor((b - a) / 40) do
					local p = point(r, rng:NextNumber(a + 3, b - 3), rng:NextNumber(-w * 0.3, w * 0.3), 0.012)
					local s = rng:NextNumber(1.6, 3)
					P("ShellHole", Vector3.new(0.02, s, s), CFrame.new(p) * CFrame.Angles(0, 0, math.rad(90)), rgb(40, 36, 32), Enum.Material.Ground, Enum.PartType.Cylinder)
					P("ShellRim", Vector3.new(0.01, s * 1.35, s * 1.35), CFrame.new(p - Vector3.new(0, 0.004, 0)) * CFrame.Angles(0, 0, math.rad(90)), base:Lerp(rgb(0, 0, 0), 0.12), Enum.Material.Ground, Enum.PartType.Cylinder)
					if style == "Ruins" then
						for k = 1, 3 do P("Rubble", Vector3.new(0.6, 0.35, 0.5) * rng:NextNumber(0.7, 1.4), CFrame.new(p + Vector3.new(rng:NextNumber(-1.5, 1.5), 0.12, rng:NextNumber(-1.5, 1.5))) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), rgb(130, 82, 64), Enum.Material.Brick, nil, true) end
					end
				end
			end
		end
		-- telegraph line along one side of the country roads (long stretches only)
		if style ~= "City" and style ~= "Ruins" and len > 60 then
			local sd = (#r.part.Name % 2 == 0) and 1 or -1
			local last
			for _, sp in spans do
				for s = sp[1] + 6, sp[2] - 4, 26 do
					local p = point(r, s, sd * (w / 2 + 3), 0)
					local gy = groundY(p)
					if not onAnyRoad(p, 1) and clear(p.X - 0.6, p.X + 0.6, p.Z - 0.6, p.Z + 0.6, gy) then
						local pole = P("TelegraphPole", Vector3.new(0.35, 9, 0.35), CFrame.new(p.X, gy + 4.5, p.Z), rgb(86, 66, 46), Enum.Material.Wood, nil, true)
						local arm = P("CrossArm", ax and Vector3.new(0.2, 0.2, 2.4) or Vector3.new(2.4, 0.2, 0.2), CFrame.new(p.X, gy + 8.4, p.Z), rgb(80, 62, 44), Enum.Material.Wood, nil, true)
						local top = Vector3.new(p.X, gy + 8.55, p.Z)
						if last and (top - last).Magnitude < 30 then
							for _, o in { -1, 1 } do
								local oo = ax and Vector3.new(0, 0, o) or Vector3.new(o, 0, 0)
								local a1, b1 = last + oo, top + oo
								local mid = (a1 + b1) / 2 - Vector3.new(0, 0.5, 0)        -- sags a little
								for _, seg in { { a1, mid }, { mid, b1 } } do
									P("Wire", Vector3.new(0.04, 0.04, (seg[2] - seg[1]).Magnitude), CFrame.lookAt((seg[1] + seg[2]) / 2, seg[2]), rgb(30, 30, 30), Enum.Material.Metal)
								end
							end
						end
						last = top
					else
						last = nil
					end
				end
				last = nil
			end
		end
	end
	-- fingerposts at the junctions (one per junction, on a free corner)
	for _, j in junctions do
		for _, c in { { 1, 1 }, { -1, 1 }, { 1, -1 }, { -1, -1 } } do
			local p = Vector3.new(c[1] > 0 and j.x1 + 1.6 or j.x0 - 1.6, 0, c[2] > 0 and j.z1 + 1.6 or j.z0 - 1.6)
			local gy = groundY(Vector3.new(p.X, j.top, p.Z))
			if not onAnyRoad(p, 0.4) and clear(p.X - 0.5, p.X + 0.5, p.Z - 0.5, p.Z + 0.5, gy) then
				P("SignPost", Vector3.new(0.25, 5, 0.25), CFrame.new(p.X, gy + 2.5, p.Z), rgb(92, 72, 50), Enum.Material.Wood, nil, true)
				for k, yaw in { 0, 90 } do
					local board = P("SignBoard", Vector3.new(2.4, 0.45, 0.08), CFrame.new(p.X, gy + 4.2 - k * 0.6, p.Z) * CFrame.Angles(0, math.rad(yaw + rng:NextNumber(-8, 8)), 0) * CFrame.new(1.1, 0, 0),
						style == "Desert" and rgb(210, 200, 170) or rgb(226, 220, 200), Enum.Material.Wood, nil, true)
					P("SignTip", Vector3.new(0.35, 0.32, 0.081), board.CFrame * CFrame.new(1.2, 0, 0) * CFrame.Angles(0, 0, math.rad(45)), board.Color, Enum.Material.Wood)
				end
				break
			end
		end
	end
	D.Parent = dressing
	return string.format("%s (%s): %d roads, %d ends joined, %d junctions, %d detail parts", areaName, style, #roads, joined, #junctions, count)
end

return R
