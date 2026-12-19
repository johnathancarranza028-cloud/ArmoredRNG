--[[
	WreckHitboxFix - one-off pass over the map wrecks (owner 11 Dec 2026: "I want the hit box to be accurate on
	the tank"; turrets that turn an impossible way). Run in Edit from the command bar; Undo puts back exactly what
	it changed (kept on each model / box as WHF_* attributes).
	  W.Run()  -> report     every Areas.<map> wreck (Wreck_*, ZeroWreck, BettyWreck; not StreetWar's ghosted
	                         WarDressing ones, which nothing meets):
	      - its visible meshes: Box collision fidelity -> Default (a shell meets the tank's shape, not its box)
	      - its visible parts that shells passed through (CanQuery off: the hand-placed cover wrecks used a box
	        under them instead) -> CanQuery on; camouflage nets stay see-through
	      - the rig's invisible joints and armour zones (Root, Mantlet, Track...) -> CanQuery off
	      - its invisible Blocker / GunBlocker and the old barricade boxes under it -> attribute Collider: they
	        still stop tanks, and shells and sight lines look past them (SessionKit Battle.Colliders)
	      - turret: a casemate gun (template attribute Casemate) back to straight ahead, any other turret to at
	        most 30 deg off the hull's line; its GunBlocker follows the barrel
	  W.Undo() -> report
]]
local W = {}
local HTTP = game:GetService("HttpService")
local CAP = math.rad(30)

local function isWreck(m)
	return m:IsA("Model") and (m.Name:sub(1, 6) == "Wreck_" or m.Name == "ZeroWreck" or m.Name == "BettyWreck")
end
local function wrecksOf(A)
	local out = {}
	for _, d in A:GetDescendants() do
		if isWreck(d) and not d:FindFirstAncestor("WarDressing") then
			local up = d.Parent
			local nested = false
			while up and up ~= A do if isWreck(up) then nested = true break end up = up.Parent end
			if not nested then table.insert(out, d) end
		end
	end
	return out
end
local function parts(m)
	local l = {}
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then table.insert(l, p) end end
	return l
end
local function wrap(a) return (a + math.pi) % (2 * math.pi) - math.pi end
-- the turret's yaw off the hull's line, in the hull's frame
local function turretYaw(m)
	local root = m:FindFirstChild("Root")
	local tur = m:FindFirstChild("Turret")
	local tb = tur and tur:FindFirstChild("TurretBase")
	if not (root and tb) then return nil end
	local lv = root.CFrame:ToObjectSpace(tb.CFrame).LookVector
	return math.atan2(-lv.X, -lv.Z), tur, tb
end
-- swing the turret by `a` about the vertical through its ring (as AreaDressing swung it); its GunBlockers follow
local function swing(m, tur, tb, a)
	local piv = CFrame.new(tb.Position)
	local rot = piv * CFrame.Angles(0, a, 0) * piv:Inverse()
	local gbs = {}
	for _, gb in m:GetChildren() do
		if gb:IsA("BasePart") and gb.Name == "GunBlocker" then
			for _, q in tur:GetDescendants() do
				if q:IsA("BasePart") and q.Name == "Barrel" and (q.Position - gb.Position).Magnitude < 0.05 then gbs[gb] = true end
			end
		end
	end
	for _, q in tur:GetDescendants() do if q:IsA("BasePart") then q.CFrame = rot * q.CFrame end end
	for gb in gbs do gb.CFrame = rot * gb.CFrame end
end

function W.Run()
	local rep = { Wrecks = 0, Fid = 0, QOn = 0, QOff = 0, Colliders = 0, Boxes = 0, Straight = {}, Capped = 0, Skipped = 0 }
	for _, A in workspace.Areas:GetChildren() do
		-- the old barricade boxes (each now under a real wreck): keep tanks off, nothing else
		local bar = A:FindFirstChild("Barricades")
		if bar then
			for _, w in bar:GetChildren() do
				if w:IsA("Model") and w.Name == "Wreck" then
					for _, q in parts(w) do
						if not q:GetAttribute("Collider") then q:SetAttribute("Collider", true); q:SetAttribute("WHF_Col", true); rep.Boxes += 1 end
					end
				end
			end
		end
		for _, m in wrecksOf(A) do
			if m:GetAttribute("WHF_Undo") then rep.Skipped += 1; continue end
			rep.Wrecks += 1
			local undo = { F = {}, Q1 = {}, Q0 = {}, C = {}, Yaw = 0 }
			for i, p in parts(m) do
				local vis = p.Transparency < 0.99
				if p.Name == "Blocker" or p.Name == "GunBlocker" then
					if not p:GetAttribute("Collider") then p:SetAttribute("Collider", true); table.insert(undo.C, i); rep.Colliders += 1 end
				elseif vis then
					if p:IsA("MeshPart") and p.CollisionFidelity == Enum.CollisionFidelity.Box then
						p.CollisionFidelity = Enum.CollisionFidelity.Default; table.insert(undo.F, i); rep.Fid += 1
					end
					if not p.CanQuery and not p.Name:find("Net") then
						p.CanQuery = true; table.insert(undo.Q1, i); rep.QOn += 1
					end
				elseif p.CanQuery and not p.CanCollide then
					p.CanQuery = false; table.insert(undo.Q0, i); rep.QOff += 1
				end
			end
			local y, tur, tb = turretYaw(m)
			if y then
				local want = m:GetAttribute("Casemate") and 0 or math.clamp(y, -CAP, CAP)
				local d = wrap(want - y)
				if math.abs(d) > 1e-3 then
					swing(m, tur, tb, d)
					undo.Yaw = d
					if m:GetAttribute("Casemate") then table.insert(rep.Straight, A.Name .. "/" .. m.Name .. string.format(" %.0f -> 0", math.deg(y))) else rep.Capped += 1 end
				end
			end
			m:SetAttribute("WHF_Undo", HTTP:JSONEncode(undo))
			task.wait()
		end
	end
	return rep
end

function W.Undo()
	local n = 0
	for _, A in workspace.Areas:GetChildren() do
		local bar = A:FindFirstChild("Barricades")
		if bar then
			for _, q in bar:GetDescendants() do
				if q:IsA("BasePart") and q:GetAttribute("WHF_Col") then q:SetAttribute("Collider", nil); q:SetAttribute("WHF_Col", nil) end
			end
		end
		for _, m in wrecksOf(A) do
			local s = m:GetAttribute("WHF_Undo")
			if not s then continue end
			local u = HTTP:JSONDecode(s)
			if u.Yaw and u.Yaw ~= 0 then
				local _, tur, tb = turretYaw(m)
				if tur then swing(m, tur, tb, -u.Yaw) end
			end
			local ps = parts(m)
			for _, i in u.F do if ps[i] then ps[i].CollisionFidelity = Enum.CollisionFidelity.Box end end
			for _, i in u.Q1 do if ps[i] then ps[i].CanQuery = false end end
			for _, i in u.Q0 do if ps[i] then ps[i].CanQuery = true end end
			for _, i in u.C do if ps[i] then ps[i]:SetAttribute("Collider", nil) end end
			m:SetAttribute("WHF_Undo", nil)
			n += 1
			task.wait()
		end
	end
	return n
end

return W
