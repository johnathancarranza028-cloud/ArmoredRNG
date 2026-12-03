-- AircraftBuild: turns a source aircraft model into a Squads.Aircraft entry (all anchored, Core at the box
-- centre as PrimaryPart, nose toward -Z, scaled to ~1.55 studs per metre of real wingspan).
-- B.Build{ Source=<Model>, Id=<string>, Span=<metres>, Drop={<Part>...}, DropNames={pattern...},
--          Props={ {Part=<Part>, Hub=<Vector3 world>} ... }, Turrets={ {Parts={...}, Hub=<Vector3 world>, Sweep=deg, Rest=deg} } }
local B = {}
local KEEP = { SurfaceAppearance = true, SpecialMesh = true, Decal = true, Texture = true }
function B.Build(o)
	local m = o.Source:Clone()
	m.Name = o.Id
	-- mark what we need before anything moves
	local drop = {}
	for _, p in o.Drop or {} do drop[p] = true end
	local map = {}
	local srcParts, cloneParts = {}, {}
	for _, d in o.Source:GetDescendants() do table.insert(srcParts, d) end
	for _, d in m:GetDescendants() do table.insert(cloneParts, d) end
	for i, d in srcParts do map[d] = cloneParts[i] end
	-- o.Rot: turns the source so its nose points along -Z and its wings along X (rotation about the origin)
	local rot = o.Rot or CFrame.identity
	if o.Rot then m:PivotTo(rot * m:GetPivot()) end
	for _, pr in o.Props or {} do local c = map[pr.Part]; if c then c:SetAttribute("Spin", true); c:SetAttribute("_hubW", rot * pr.Hub) end end
	for k, t in o.Turrets or {} do
		for _, p in t.Parts do local c = map[p]; if c then c:SetAttribute("Turret", k) end end
		m:SetAttribute("_TurretHubW" .. k, rot * t.Hub)
		m:SetAttribute("TurretSweep" .. k, t.Sweep or 40)
		m:SetAttribute("TurretRest" .. k, t.Rest or 0)
	end
	for _, d in m:GetDescendants() do
		local src
		for s, c in map do if c == d then src = s break end end
		if src and drop[src] then d:Destroy() end
	end
	for _, d in m:GetDescendants() do
		if d.Parent == nil then continue end
		if d:IsA("BasePart") then
			local kill = d.Transparency >= (o.MaxT or 0.5)
			for _, pat in o.DropNames or {} do if d.Name:match(pat) then kill = true end end
			if kill then d:Destroy() else d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Massless = true end
		elseif not (d:IsA("Model") or d:IsA("Folder") or KEEP[d.ClassName]) then
			d:Destroy()
		end
	end
	-- collapse empty models
	for _, d in m:GetDescendants() do if d.Parent and d:IsA("Model") and #d:GetDescendants() == 0 then d:Destroy() end end
	-- span from the visible parts
	local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			local cf, s = d.CFrame, d.Size / 2
			for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
				local w = cf:PointToWorldSpace(Vector3.new(s.X * sx, s.Y * sy, s.Z * sz)); mn = mn:Min(w); mx = mx:Max(w)
			end end end
		end
	end
	local centre = (mn + mx) / 2
	local core = Instance.new("Part")
	core.Name = "Core"; core.Size = Vector3.one * 0.5; core.Transparency = 1; core.Anchored = true; core.CanCollide = false
	core.CanQuery = false; core.CanTouch = false
	core.CFrame = CFrame.new(centre)
	core.Parent = m
	m.PrimaryPart = core
	-- hubs into the parts' / core's own frames (before scaling, scaled with them after)
	local f = (o.Span * (o.PerMetre or 1.55)) / (mx.X - mn.X)
	for _, d in m:GetDescendants() do
		local h = d:GetAttribute("_hubW")
		if h then d:SetAttribute("SpinHub", d.CFrame:PointToObjectSpace(h) * f); d:SetAttribute("_hubW", nil) end
	end
	for k = 1, 8 do
		local h = m:GetAttribute("_TurretHubW" .. k)
		if h then m:SetAttribute("TurretHub" .. k, core.CFrame:PointToObjectSpace(h) * f); m:SetAttribute("_TurretHubW" .. k, nil) end
	end
	m:ScaleTo(m:GetScale() * f)
	m:PivotTo(CFrame.new(o.At or Vector3.new(0, 200, 0)))
	for k, v in o.Attributes or {} do m:SetAttribute(k, v) end
	return m, f, (mx - mn) * f
end
return B
