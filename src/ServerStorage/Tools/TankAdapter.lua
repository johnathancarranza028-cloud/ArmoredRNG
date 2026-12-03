--[[
	TankAdapter — turns an imported tank model (Creator Store mesh models) into a platoon-tank template:
	  Root (bottom centre, LookVector = forward)  ·  Turret{TurretBase, …}  ·  Turret.Gun{Barrel, Mantlet, …}  ·  Track ×2
	A.Adapt{ Source = model, Name = "T60_Small", Forward = "-Z"|"+Z", Length = studs,
	         TurretBase = part, Turret = {parts}, Barrel = part, Gun = {parts}, Attributes = {...} }
	The source is left untouched. The turret is turned so the gun points straight ahead at rest.
]]
local A = {}
local function longAxis(p: BasePart): Vector3
	local s = p.Size
	if s.X >= s.Y and s.X >= s.Z then return p.CFrame.RightVector end
	if s.Y >= s.Z then return p.CFrame.UpVector end
	return p.CFrame.LookVector
end
-- world-aligned bounds from the parts themselves (Model:GetBoundingBox can be stale while we move parts)
local function aabb(m)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local h = p.Size / 2
			for _, c in { Vector3.new(-1, -1, -1), Vector3.new(-1, -1, 1), Vector3.new(-1, 1, -1), Vector3.new(-1, 1, 1), Vector3.new(1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(1, 1, -1), Vector3.new(1, 1, 1) } do
				local w = p.CFrame:PointToWorldSpace(h * c)
				lo = lo:Min(w); hi = hi:Max(w)
			end
		end
	end
	return CFrame.new((lo + hi) / 2), hi - lo
end
local function each(m, f) for _, p in m:GetDescendants() do if p:IsA("BasePart") then f(p) end end end
function A.Adapt(spec)
	local src = spec.Source
	local work = Instance.new("Model"); work.Name = spec.Name or "Adapted"
	-- build inside the world: Model:PivotTo/ScaleTo use stale part data on models that aren't parented
	work.Parent = workspace
	-- copy every part (keeping world CFrames) and remember which role it plays
	local map = {}
	for _, d in src:GetDescendants() do
		if d:IsA("BasePart") then
			local c = d:Clone()
			for _, x in c:GetChildren() do
				if x:IsA("JointInstance") or x:IsA("WeldConstraint") or x:IsA("Constraint") or x:IsA("LuaSourceContainer") or x:IsA("ParticleEmitter") or x:IsA("Attachment") then x:Destroy() end
			end
			c.Anchored = true; c.CanCollide = false
			c.CFrame = d.CFrame
			map[d] = c
		end
	end
	local function role(list) local s = {}; for _, p in list or {} do if map[p] then s[map[p]] = true end end; return s end
	local turretSet, gunSet = role(spec.Turret), role(spec.Gun)
	local tb, barrel = map[spec.TurretBase], map[spec.Barrel]
	turretSet[tb] = true; gunSet[barrel] = true
	local turret = Instance.new("Model"); turret.Name = "Turret"; turret.Parent = work
	local gun = Instance.new("Model"); gun.Name = "Gun"; gun.Parent = turret
	-- optional secondary mounts (MG turrets, crew positions): spec.Sub = { Name = {parts} } -> Model "Name" in work.Secondary
	local subOf = {}
	local subs = Instance.new("Folder"); subs.Name = "Secondary"; subs.Parent = work
	for name, list in spec.Sub or {} do
		local sm = Instance.new("Model"); sm.Name = name; sm.Parent = subs
		for _, p in list do if map[p] then subOf[map[p]] = sm end end
	end
	for _, c in map do
		if gunSet[c] then c.Parent = gun elseif turretSet[c] then c.Parent = turret elseif subOf[c] then c.Parent = subOf[c] else c.Parent = work end
	end
	tb.Name = "TurretBase"; barrel.Name = "Barrel"
	-- overall frame: forward along world -Z (or +Z, then everything is spun 180°)
	local cf, size = aabb(work)
	local centre = Vector3.new(cf.X, cf.Y - size.Y / 2, cf.Z)
	local frame = CFrame.new(centre) * (({ ["+Z"] = CFrame.Angles(0, math.pi, 0), ["-X"] = CFrame.Angles(0, math.pi / 2, 0), ["+X"] = CFrame.Angles(0, -math.pi / 2, 0) })[spec.Forward or "-Z"] or CFrame.identity)
	-- re-express everything in a forward = -Z frame at the origin
	for _, c in work:GetDescendants() do if c:IsA("BasePart") then c.CFrame = frame:ToObjectSpace(c.CFrame) end end
	-- turn the turret so the barrel lies along -Z (measure, rotate, re-measure; flip if it got worse)
	local function err()
		local ax = longAxis(barrel); if ax.Z > 0 then ax = -ax end
		return math.atan2(-ax.X, -ax.Z)
	end
	local pivot = CFrame.new(tb.Position.X, 0, tb.Position.Z)
	local function rotate(ang)
		local rot = pivot * CFrame.Angles(0, ang, 0) * pivot:Inverse()
		for _, c in turret:GetDescendants() do if c:IsA("BasePart") then c.CFrame = rot * c.CFrame end end
	end
	local e0 = err()
	if math.abs(e0) > math.rad(0.5) then
		rotate(-e0)
		if math.abs(err()) > math.abs(e0) then rotate(2 * e0) end
	end
	-- scale to the wanted length
	local _, s2 = aabb(work)
	local k = (spec.Length or s2.Z) / s2.Z
	if math.abs(k - 1) > 0.001 then
		each(work, function(p)
			local c0 = p.CFrame
			p.Size = p.Size * k
			p.CFrame = CFrame.new(c0.Position * k) * c0.Rotation
			for _, sm in p:GetChildren() do if sm:IsA("SpecialMesh") then sm.Scale = sm.Scale * k; sm.Offset = sm.Offset * k end end
		end)
	end
	-- root at the bottom centre
	local cf3, s3 = aabb(work)
	local shift = Vector3.new(cf3.X, cf3.Y - s3.Y / 2, cf3.Z)
	each(work, function(p) p.CFrame = p.CFrame - shift end)
	local root = Instance.new("Part"); root.Name = "Root"; root.Size = Vector3.one * 0.33; root.Transparency = 1
	root.Anchored = true; root.CanCollide = false; root.CFrame = CFrame.identity; root.Parent = work
	work.PrimaryPart = root
	-- trunnion (gun pivot) at the rear end of the barrel
	local bAxis = longAxis(barrel)
	if bAxis.Z > 0 then bAxis = -bAxis end
	local half = 0.5 * math.max(barrel.Size.X, barrel.Size.Y, barrel.Size.Z)
	local man = Instance.new("Part"); man.Name = "Mantlet"; man.Size = Vector3.one * 0.13; man.Transparency = 1; man.Anchored = true; man.CanCollide = false
	man.CFrame = CFrame.new(barrel.Position - bAxis * half * (spec.PivotBack or 0.95)); man.Parent = gun
	-- invisible track boxes (exhaust + moving-link effect read these)
	local cf4, s4 = aabb(work)
	local tw = spec.TrackWidth or math.max(0.6, s4.X * 0.16)
	local th = spec.TrackHeight or s4.Y * 0.38
	for _, sx in { -1, 1 } do
		local t = Instance.new("Part"); t.Name = "Track"; t.Transparency = 1; t.Anchored = true; t.CanCollide = false
		t.Size = Vector3.new(tw, th, s4.Z * 0.88); t.CFrame = CFrame.new(sx * (s4.X / 2 - tw / 2 - (spec.TrackInset or 0.05)), th / 2, 0)
		t.Parent = work
	end
	for k2, v in spec.Attributes or {} do work:SetAttribute(k2, v) end
	work.Parent = nil
	return work
end
return A
