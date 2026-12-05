--[[
	CSBuild - a Creator Store tank model (unnamed MeshParts) -> a platoon template, by part index (the order
	the source's parts come in GetDescendants). Wraps TankAdapter and finishes the job WTAssemble does for the
	War Thunder rigs: ring centre on the turret's own footprint, trunnion just inside the turret front, gun tube(s)
	with recoil, Hull / TurretBase / TurretHatch names, HullSize, track profile, catalogue stats as attributes.
	B.Build{ Source, Id, Length, Turret = {i...}, TurretBase = i, Barrel = i, Tube = i, Tube2 = i, Gun = {i...},
	         Sub = { Name = {i...} }, Forward = "-Z", Turretless = bool, TrunnionBack = studs }
]]
local B = {}
function B.Parts(src)
	local P, i = {}, 0
	for _, p in src:GetDescendants() do if p:IsA("BasePart") then i += 1; P[i] = p end end
	return P
end
function B.Build(o)
	local src = o.Source
	local P = B.Parts(src)
	local function pick(list) local t = {} for _, i in list or {} do if P[i] then table.insert(t, P[i]) end end return t end
	for i, p in P do p:SetAttribute("CSIdx", i) end
	local A = require(script.Parent.TankAdapter)
	local sub = {}
	for n, l in o.Sub or {} do sub[n] = pick(l) end
	local gun = pick(o.Gun)
	if o.Tube then table.insert(gun, P[o.Tube]) end
	if o.Tube2 then table.insert(gun, P[o.Tube2]) end
	local m = A.Adapt({ Source = src, Name = o.Id .. "_Small", Forward = o.Forward or "-Z", Length = o.Length,
		TurretBase = P[o.TurretBase], Turret = pick(o.Turret), Barrel = P[o.Barrel], Gun = gun, Sub = sub, Attributes = { TankId = o.Id } })
	for _, p in src:GetDescendants() do if p:IsA("BasePart") then p:SetAttribute("CSIdx", nil) end end
	m.Parent = workspace
	local byIdx = {}
	for _, p in m:GetDescendants() do if p:IsA("BasePart") and p:GetAttribute("CSIdx") then byIdx[p:GetAttribute("CSIdx")] = p end end
	local r = m.Root
	local tb = m.Turret.TurretBase
	-- ring centre: the turret's own footprint (bottom of the turret mesh, by rays), else its box centre
	local rc
	do
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { tb }
		local s = tb.Size; local lo = tb.Position - s / 2
		local pts, miny = {}, math.huge
		local step = math.max(s.X, s.Z) / 40
		for x = lo.X, lo.X + s.X, step do for z = lo.Z, lo.Z + s.Z, step do
			local h = workspace:Raycast(Vector3.new(x, lo.Y - 2, z), Vector3.new(0, s.Y + 4, 0), rp)
			if h then table.insert(pts, h.Position); miny = math.min(miny, h.Position.Y) end
		end end
		local sx, sz, n = 0, 0, 0
		for _, p in pts do if p.Y < miny + s.Y * 0.25 then sx += p.X; sz += p.Z; n += 1 end end
		local w = n > 0 and Vector3.new(sx / n, 0, sz / n) or tb.Position
		local l = r.CFrame:PointToObjectSpace(w)
		rc = Vector3.new(l.X, 0, l.Z)
	end
	if o.Turretless then
		local bl = r.CFrame:PointToObjectSpace(m.Turret.Gun.Barrel.Position)
		rc = Vector3.new(bl.X, 0, bl.Z)
	end
	m.Turret:SetAttribute("RingCentre", rc)
	-- the trunnion: on the gun's axis, just inside the front of the turret (casemate: of the gun housing)
	local tube = o.Tube and byIdx[o.Tube] or m.Turret.Gun.Barrel
	local tl = r.CFrame:PointToObjectSpace(tube.Position)
	local tbl = r.CFrame:PointToObjectSpace(tb.Position)
	local frontZ = o.Turretless and (r.CFrame:PointToObjectSpace(m.Turret.Gun.Barrel.Position).Z - m.Turret.Gun.Barrel.Size.Z * 0.2) or (tbl.Z - tb.Size.Z / 2 + (o.TrunnionBack or 0.15))
	m.Turret.Gun.Mantlet.CFrame = r.CFrame * CFrame.new(tl.X, tl.Y, frontZ)
	-- names
	local gb = m.Turret.Gun.Barrel
	if o.Tube then
		local t = byIdx[o.Tube]
		if t ~= gb then t.Name = "GunTube"; t:SetAttribute("Recoil", o.Recoil or 0.25) end
	end
	if o.Tube2 then local t = byIdx[o.Tube2]; t.Name = "GunTube2"; t:SetAttribute("Recoil", o.Recoil2 or 0.18) end
	local n = 0
	for _, p in m.Turret.Gun:GetChildren() do
		if p:IsA("BasePart") and p.Name == "MeshPart" then n += 1; p.Name = "BarrelDetail" .. n end
	end
	local d, h = 0, 0
	for _, p in m.Turret:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "TurretBase" then
			if table.find(o.Hatches or {}, p:GetAttribute("CSIdx")) then h += 1; p.Name = "TurretHatch" .. h else d += 1; p.Name = "TurretDetail" .. d end
		end
	end
	local big
	for _, p in m:GetChildren() do if p:IsA("BasePart") and p.Name == "MeshPart" and (not big or p.Size.Magnitude > big.Size.Magnitude) then big = p end end
	local k = 0
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p.Name == "MeshPart" then if p == big then p.Name = "Hull" else k += 1; p.Name = "HullDetail" .. k end end
	end
	for _, sm in m.Secondary:GetChildren() do
		local parts = {}
		for _, p in sm:GetDescendants() do if p:IsA("BasePart") then table.insert(parts, p) end end
		table.sort(parts, function(a, b) return a.Size.Magnitude > b.Size.Magnitude end)
		if parts[1] then local l = r.CFrame:PointToObjectSpace(parts[1].Position); sm:SetAttribute("RingCentre", Vector3.new(l.X, 0, l.Z)) end
	end
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p:SetAttribute("CSIdx", nil) end end
	local _, s = m:GetBoundingBox()
	m:SetAttribute("HullSize", s)
	pcall(function() require(script.Parent.TrackProfile).One(m) end)
	-- catalogue stats (SquadServer reads these off the template)
	local cs = game.ReplicatedStorage.Squads.TankCatalog:Clone(); cs.Parent = game.ReplicatedStorage.Squads
	local okC, C = pcall(require, cs); cs:Destroy()
	local t = okC and C.Tanks[o.Id]
	if t then
		local g = C.Guns[t.Gun] or {}
		for k2, v in { SpeedStat = t.Speed, MaxHealthStat = t.Health, Traverse = t.Traverse, Type = t.Type, Rarity = t.Rarity, Power = g.HE, ReloadTime = g.Reload, Short = t.Short } do
			if v ~= nil then m:SetAttribute(k2, v) end
		end
	end
	return m
end
-- into TankTemplates and TankPreviews (replacing any older one)
function B.Install(m, id)
	m:PivotTo(CFrame.new())
	local TT = game.ServerStorage.TankTemplates
	local old = TT:FindFirstChild(m.Name); if old and old ~= m then old:Destroy() end
	m.Parent = TT
	local PV = game.ReplicatedStorage.Squads.TankPreviews
	local op = PV:FindFirstChild(id); if op then op:Destroy() end
	local c = m:Clone(); c.Name = id; c.Parent = PV
end
return B
