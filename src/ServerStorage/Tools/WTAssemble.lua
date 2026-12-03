--[[
	WTAssemble - builds a platoon-tank template from a rig uploaded out of Blender (Documents/ArmoredRNG_planes/wt_rig.py:
	KojfDiscord's War Thunder models, CC-BY). The upload comes in at 1 stud = 1 m, front -Z, left -X, with parts named
	  Hull* Susp* <Id>_Track{L,R} Sprocket* Idler* RoadWheel* ReturnRoller*   (hull: stay with the Root)
	  Turret* TurretHatch*                                                    (turret)
	  Barrel* GunTube*                                                        (gun: elevates; GunTube* recoil)
	B.Build(raw, { Name, TankId, Scale = studs per metre (1.36), Recoil = metres, Attrs = {...} }) -> template
	The shapes are exactly the source model's, scaled uniformly.
]]
local B = {}
local function aabb(list)
	local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, p in list do
		local h = p.Size / 2
		for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
			local w = p.CFrame:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz))
			lo = lo:Min(w); hi = hi:Max(w)
		end end end
	end
	return (lo + hi) / 2, hi - lo, lo, hi
end
local function starts(n, list) for _, s in list do if n:sub(1, #s) == s then return true end end return false end
function B.Build(raw, o)
	local S = o.Scale or 1.36
	local m = raw:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("PackageLink") or d:IsA("LuaSourceContainer") or d:IsA("JointInstance") or d:IsA("WeldConstraint") then d:Destroy() end
	end
	m.Parent = workspace
	local parts = {}
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then table.insert(parts, p) end end
	-- scale about the model, then put the bottom centre of the hull at the origin
	m:ScaleTo(m:GetScale() * S)
	local c, s, lo = aabb(parts)
	local shift = Vector3.new(c.X, lo.Y, c.Z)
	for _, p in parts do
		p.CFrame = p.CFrame - shift
		p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = true
	end
	local t = Instance.new("Model"); t.Name = o.Name
	local root = Instance.new("Part"); root.Name = "Root"; root.Size = Vector3.one * 0.33; root.Transparency = 1
	root.Anchored = true; root.CanCollide = false; root.CFrame = CFrame.new(); root.Parent = t
	t.PrimaryPart = root
	local tur = Instance.new("Model"); tur.Name = "Turret"; tur.Parent = t
	local gun = Instance.new("Model"); gun.Name = "Gun"; gun.Parent = tur
	local turParts, gunParts = {}, {}
	for _, p in parts do
		local n = p.Name
		if starts(n, { "Barrel", "GunTube" }) then p.Parent = gun; table.insert(gunParts, p)
		elseif starts(n, { "Turret" }) then p.Parent = tur; table.insert(turParts, p)
		else p.Parent = t end
	end
	local tb = tur:FindFirstChild("Turret")
	local casemate = tb == nil
	local tc, ts, tlo, thi
	if tb then
		tb.Name = "TurretBase"
		tc, ts, tlo, thi = aabb({ tb })
		tur:SetAttribute("RingCentre", Vector3.new(tc.X, 0, tc.Z))
	else
		-- a casemate (assault gun / SPG): the gun's own parts give the box the trunnion sits in
		tc, ts, tlo, thi = aabb(gunParts)
	end
	-- the gun: Barrel = the mantlet / breech (what elevates), the main tube recoils
	local tube = gun:FindFirstChild("GunTube")
	local mant = gun:FindFirstChild("Barrel")
	if not mant then
		-- no separate mantlet mesh: the tube is the Barrel
		assert(tube, o.Name .. ": no gun parts")
		tube.Name = "Barrel"; mant = tube; tube = nil
	end
	if tube then
		for _, p in gun:GetChildren() do
			if p:IsA("BasePart") and p.Name:sub(1, 7) == "GunTube" then p:SetAttribute("Recoil", (o.Recoil or 0.45) * S) end
		end
	end
	-- the trunnion: on the bore axis, a little behind the turret's face
	local axis = tube or mant
	local gc, gs, glo = aabb(gunParts)
	local trun = Vector3.new(axis.Position.X, axis.Position.Y, tlo.Z + ts.Z * (o.TrunnionK or 0.12))
	if o.Trunnion then trun = o.Trunnion(tc, ts, tlo, thi, gc, gs) end
	if casemate then
		-- the gun's mount: a hidden TurretBase at the trunnion, so the gun can swing a little and elevate
		if not o.Trunnion then
			-- (casemate guns: the trunnion is about a third of the way back from the muzzle end of the gun group's mantlet)
			local mc, ms, mlo, mhi = aabb({ mant })
			trun = Vector3.new(axis.Position.X, axis.Position.Y, mhi.Z - ms.Z * (o.TrunnionK or 0.45))
		end
		local b = Instance.new("Part"); b.Name = "TurretBase"; b.Size = Vector3.one * 0.4; b.Transparency = 1
		b.Anchored = true; b.CanCollide = false; b.CFrame = CFrame.new(trun); b.Parent = tur
		tur:SetAttribute("RingCentre", Vector3.new(trun.X, 0, trun.Z))
	end
	local man = Instance.new("Part"); man.Name = "Mantlet"; man.Size = Vector3.one * 0.13; man.Transparency = 1
	man.Anchored = true; man.CanCollide = false; man.CFrame = CFrame.new(trun); man.Parent = gun
	-- track boxes (what the link tracks and the profile scan use), one per side, on each track mesh
	for _, p in t:GetChildren() do
		if p:IsA("MeshPart") and p.Name:match("_Track[LR]$") then
			local b = Instance.new("Part"); b.Name = "Track"; b.Anchored = true; b.CanCollide = false; b.Transparency = 1
			b.Size = p.Size; b.CFrame = p.CFrame; b.Parent = t
		end
	end
	Instance.new("Folder", t).Name = "Secondary"
	local _, hs = aabb((function() local l = {} for _, p in t:GetDescendants() do if p:IsA("BasePart") and p ~= root then table.insert(l, p) end end return l end)())
	t:SetAttribute("HullSize", hs)
	t:SetAttribute("TankId", o.TankId)
	for k, v in o.Attrs or {} do t:SetAttribute(k, v) end
	m:Destroy()
	t.Parent = workspace
	local TP = require(script.Parent.TrackProfile)
	local prof = TP.One(t)
	t.Parent = nil
	return t, prof, hs
end
return B
