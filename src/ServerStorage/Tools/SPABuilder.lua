--[[
	SPABuilder — turns a downloaded vehicle model into a game template with a casemate-style gun:
	the hull stays put; the gun parts (picked by opts.Gun(rel, ext, part)) ride a hidden TurretBase at the
	trunnion so the gun can swing a little and elevate.
	Build(src, { Name, Yaw (deg, turns the model so its front faces -Z), Len (studs, nose to tail),
	            Gun = function(rel, ext, part) -> bool, Attrs = {...} }) -> template Model
]]
local H = require(script.Parent.AdaptHelper)
local B = {}
function B.Build(src, o)
	local m = src:Clone()
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Seat") or d:IsA("VehicleSeat") or d:IsA("JointInstance") or d:IsA("WeldConstraint") or d:IsA("Camera") then d:Destroy() end
	end
	local ps = {}
	for _, p in H.parts(m) do
		if p.Transparency >= 0.95 then p:Destroy() else p.Anchored = true; p.CanCollide = false; p.CanTouch = false; table.insert(ps, p) end
	end
	-- turn and scale into template space: front -Z, centred on x/z, bottom at y = 0
	local c = H.aabb(ps)
	local R = CFrame.Angles(0, math.rad(o.Yaw or 0), 0)
	for _, p in ps do p.CFrame = R * (CFrame.new(-c) * p.CFrame) end
	local _, s = H.aabb(ps)
	m:ScaleTo(m:GetScale() * (o.Len / s.Z))
	local c2, s2, lo = H.aabb(ps)
	for _, p in ps do p.Position -= Vector3.new(c2.X, lo.Y, c2.Z) end
	local cc, ss = H.aabb(ps)
	local t = Instance.new("Model"); t.Name = o.Name
	local root = Instance.new("Part"); root.Name = "Root"; root.Size = Vector3.one * 0.33; root.Transparency = 1
	root.CanCollide = false; root.Anchored = true; root.CFrame = CFrame.new(); root.Parent = t
	t.PrimaryPart = root
	local tur = Instance.new("Model"); tur.Name = "Turret"; tur.Parent = t
	local gun = Instance.new("Model"); gun.Name = "Gun"; gun.Parent = tur
	local gunParts = {}
	for _, p in ps do
		local pc, pe = H.aabb({ p })
		-- rel: position in units of the vehicle's half size (-1..1), y from 0 (bottom) to 1 (top)
		local rel = Vector3.new(pc.X / (ss.X / 2), pc.Y / ss.Y, pc.Z / (ss.Z / 2))
		if o.Gun(rel, pe, p) then table.insert(gunParts, p); p.Parent = gun else p.Parent = t end
	end
	assert(#gunParts > 0, o.Name .. ": no gun parts matched")
	-- barrel: the gun part reaching furthest forward
	local barrel, bz
	for _, p in gunParts do local _, _, plo = H.aabb({ p }); if not bz or plo.Z < bz then barrel, bz = p, plo.Z end end
	barrel.Name = "Barrel"
	local gc, gs, glo, ghi = H.aabb(gunParts)
	-- trunnion: at the back third of the gun group
	local trun = Vector3.new(gc.X, gc.Y, ghi.Z - gs.Z * 0.3)
	if o.Trunnion then trun = o.Trunnion(gc, gs, glo, ghi) end
	local tb = Instance.new("Part"); tb.Name = "TurretBase"; tb.Size = Vector3.one * 0.4; tb.Transparency = 1
	tb.CanCollide = false; tb.Anchored = true; tb.CFrame = CFrame.new(trun); tb.Parent = tur
	local man = Instance.new("Part"); man.Name = "Mantlet"; man.Size = Vector3.one * 0.13; man.Transparency = 1
	man.CanCollide = false; man.Anchored = true; man.CFrame = CFrame.new(trun + Vector3.new(0, 0, -0.3)); man.Parent = gun
	tur:SetAttribute("RingCentre", Vector3.new(trun.X, 0, trun.Z))
	Instance.new("Folder", t).Name = "Secondary"
	local _, hs = H.aabb(H.parts(t))
	t:SetAttribute("HullSize", hs)
	for k, v in o.Attrs or {} do t:SetAttribute(k, v) end
	m:Destroy()
	return t, #gunParts, hs
end
return B
