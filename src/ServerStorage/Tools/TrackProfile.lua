--[[
	TrackProfile — records the exact side-on shape of every tank's own track mesh, so the client's link-by-link
	tracks (TankFX) can follow it precisely: the raised drive sprocket, the sag of the top run, the idler, the
	return rollers - whatever that model's track really does.
	For each side the track mesh is scanned in the Root's frame: every 0.06 studs along its length, a ray down
	from above finds the top edge and a ray up from below finds the bottom edge. The two profiles are written on
	that side's Track box as attributes (ProfZ0, ProfStep, ProfTop, ProfBot, ProfX, ProfW).
	P.Run(folder) -> summary
]]
local P = {}
local STEP = 0.06
-- (things that sit along the track but aren't it: "Track Armor" skirts, "Spare Track" links, a tow rope along
--  the hull side. Taken for the track, they raised the recorded top run over the hull - the M5A1's ran 1 stud
--  above its return rollers, Bug Audit C1 - and TankFX hid them as track meshes in battle.)
local NOT_TRACK_WORDS = { "spare", "armor", "armour", "rope", "cable", "fender", "guard", "skirt", "schurz", "tool" }
local function notTrack(name)
	name = name:lower()
	for _, w in NOT_TRACK_WORDS do if name:find(w, 1, true) then return true end end
	return false
end
local function extents(rc, p)
	local R = rc:ToObjectSpace(p.CFrame).Rotation
	local s = p.Size
	return Vector3.new(
		math.abs(R.RightVector.X) * s.X + math.abs(R.UpVector.X) * s.Y + math.abs(R.LookVector.X) * s.Z,
		math.abs(R.RightVector.Y) * s.X + math.abs(R.UpVector.Y) * s.Y + math.abs(R.LookVector.Y) * s.Z,
		math.abs(R.RightVector.Z) * s.X + math.abs(R.UpVector.Z) * s.Y + math.abs(R.LookVector.Z) * s.Z)
end
function P.One(src)
	local root0 = src:FindFirstChild("Root")
	if not root0 then return "no root" end
	local boxes0 = {}
	for _, t in src:GetChildren() do if t.Name == "Track" and t:IsA("BasePart") then table.insert(boxes0, t) end end
	if #boxes0 == 0 then return "no track box" end
	local m = src:Clone()
	-- (clone and source list their parts in the same order: a found part in the copy -> the same part in the source)
	local srcList, cloneList = src:GetDescendants(), m:GetDescendants()
	local toSrc = {}
	for i, d in cloneList do toSrc[d] = srcList[i] end
	for _, d in srcList do if d:IsA("BasePart") then d:SetAttribute("TrackMesh", nil) end end
	m.Parent = workspace
	m:PivotTo(CFrame.new(0, 3000, 0) * src:GetPivot().Rotation)
	local root = m:FindFirstChild("Root")
	local rc = root.CFrame
	local _, size = m:GetBoundingBox()
	local turret = m:FindFirstChild("Turret")
	local out = {}
	for bi, box in ipairs((function() local l = {} for _, t in m:GetChildren() do if t.Name == "Track" and t:IsA("BasePart") then table.insert(l, t) end end return l end)()) do
		local bc = rc:PointToObjectSpace(box.Position)
		local sx = bc.X < 0 and -1 or 1
		-- that side's track mesh: long, narrow, low parts lying along the box (or named so)
		local parts = {}
		-- (picked out by hand - IsTrack - on models whose track is split into links or merged across both sides:
		--  those on this side, or spanning both)
		local picked = false
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p:GetAttribute("IsTrack") then
				picked = true
				local c = rc:PointToObjectSpace(p.Position)
				local e = extents(rc, p)
				if math.sign(c.X) == sx or (c.X - e.X / 2 < 0 and c.X + e.X / 2 > 0) then table.insert(parts, p) end
			end
		end
		for _, p in (picked and {} or m:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "Track" and p ~= root and not (turret and p:IsDescendantOf(turret)) and not notTrack(p.Name) then
				local c = rc:PointToObjectSpace(p.Position)
				local e = extents(rc, p)
				local named = p.Name:lower():find("track") ~= nil
				local sideLocal = math.sign(c.X) == sx and ((named and math.abs(c.X) > size.X * 0.15)
					or (math.abs(c.X - bc.X) < math.max(box.Size.X, 0.6) and e.X < 1.9 and e.Z > box.Size.Z * 0.55 and c.Y - e.Y / 2 < bc.Y))
				-- (both tracks modelled as one mesh: it spans both track lines, sits on the ground, is as long as a
				-- track and no taller than one)
				local both = c.X - e.X / 2 < -math.abs(bc.X) + 0.25 and c.X + e.X / 2 > math.abs(bc.X) - 0.25
					and c.Y - e.Y / 2 < bc.Y - box.Size.Y / 2 + 0.25 and e.Z > box.Size.Z * 0.6 and e.Y < box.Size.Y * 1.5
				if sideLocal or both then table.insert(parts, p) end
			end
		end
		if #parts == 0 then table.insert(out, "side " .. sx .. ": no mesh"); continue end
		-- precise collision, so the rays see the real shape (the copy only)
		local x0, x1, z0, z1, ylo, yhi = math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge
		for _, p in parts do
			if p:IsA("MeshPart") then pcall(function() p.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition end) end
			p.CanQuery = true
			local c = rc:PointToObjectSpace(p.Position)
			local e = extents(rc, p)
			x0 = math.min(x0, c.X - e.X / 2); x1 = math.max(x1, c.X + e.X / 2)
			z0 = math.min(z0, c.Z - e.Z / 2); z1 = math.max(z1, c.Z + e.Z / 2)
			ylo = math.min(ylo, c.Y - e.Y / 2); yhi = math.max(yhi, c.Y + e.Y / 2)
		end
		task.wait()
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
		if x1 - x0 > box.Size.X * 2.5 then
			-- one mesh holding both tracks: this side's track is the band at its outer edge. The Track box marks it,
			-- unless the box sits off the mesh's real edge - then a box-wide band in from that edge
			local edge = sx < 0 and x0 or x1
			local boxEdge = bc.X + sx * box.Size.X / 2
			if picked and math.abs(boxEdge - edge) > 0.15 then
				if sx < 0 then x0, x1 = edge, edge + box.Size.X else x0, x1 = edge - box.Size.X, edge end
			else
				x0, x1 = bc.X - box.Size.X / 2, bc.X + box.Size.X / 2
			end
		end
		local cx = (x0 + x1) / 2
		-- a few rays across the width at each station; the outermost hit wins (a gap between links can't fool it)
		local xs = { cx - (x1 - x0) * 0.3, cx, cx + (x1 - x0) * 0.3 }
		local tops, bots = {}, {}
		local first, last
		local n = math.floor((z1 - z0) / STEP)
		for i = 0, n do
			local z = z0 + i * STEP
			local t, b
			for _, x in xs do
				local h1 = workspace:Raycast(rc:PointToWorldSpace(Vector3.new(x, yhi + 1, z)), rc.UpVector * -(yhi - ylo + 2), rp)
				local h2 = workspace:Raycast(rc:PointToWorldSpace(Vector3.new(x, ylo - 1, z)), rc.UpVector * (yhi - ylo + 2), rp)
				if h1 then local y = rc:PointToObjectSpace(h1.Position).Y; t = t and math.max(t, y) or y end
				if h2 then local y = rc:PointToObjectSpace(h2.Position).Y; b = b and math.min(b, y) or y end
			end
			if t and b and t - b > 0.04 then
				first = first or i; last = i
				tops[i] = t; bots[i] = b
			end
		end
		if not first then table.insert(out, "side " .. sx .. ": no hits"); continue end
		-- fill any holes by interpolation
		local tl, bl = {}, {}
		local lastT, lastB = tops[first], bots[first]
		for i = first, last do
			if tops[i] then lastT, lastB = tops[i], bots[i] end
			table.insert(tl, string.format("%.3f", tops[i] or lastT)); table.insert(bl, string.format("%.3f", bots[i] or lastB))
		end
		for _, p in parts do if toSrc[p] then toSrc[p]:SetAttribute("TrackMesh", true) end end
		local orig = boxes0[bi]
		orig:SetAttribute("ProfZ0", z0 + first * STEP); orig:SetAttribute("ProfStep", STEP)
		orig:SetAttribute("ProfTop", table.concat(tl, ",")); orig:SetAttribute("ProfBot", table.concat(bl, ","))
		orig:SetAttribute("ProfX", cx); orig:SetAttribute("ProfW", x1 - x0)
		table.insert(out, string.format("side %d: %d stations, z %.2f..%.2f, w %.2f", sx, last - first + 1, z0 + first * STEP, z0 + last * STEP, x1 - x0))
	end
	m:Destroy()
	return table.concat(out, "; ")
end
function P.Run(folder)
	local res = {}
	for _, src in folder:GetChildren() do
		if src:IsA("Model") then
			local ok, r = pcall(P.One, src)
			table.insert(res, src.Name .. ": " .. (ok and r or ("ERR " .. tostring(r))))
		end
	end
	return res
end
return P
