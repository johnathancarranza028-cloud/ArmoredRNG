--[[
	TankRig — turns a placed tank template clone into a drivable, server-owned rig (used for the player's
	platoon and for enemy armour alike):
	  Root (AlignPosition/AlignOrientation "Drive"), TurretMotor (hull->turret ring), GunMotor (trunnion),
	  welds for everything else, and secondary mounts:
	    Secondary.<Mount> sub-models (MG turrets)          -> Motor6D "Sec_<Mount>" at the sub-turret's ring
	    catalog Secondary entries of Kind "Crew"            -> a small soldier with his weapon, on a Motor6D
	R.Rig(model) -> root, alignPos, alignOri, secondaries {{Kind, Motor, C0, Base, Muzzle (base-local), Spec}}
]]
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local R = {}

-- ---------- crewmen: Robloxians (ServerStorage.CrewTemplates: Gunner = hands on the gun, Passenger) ----------
-- `at` = where his feet stand, facing at.LookVector
function R.Crewman(pose: string, at: CFrame)
	local tpl = game.ServerStorage.CrewTemplates:FindFirstChild(pose) or game.ServerStorage.CrewTemplates.Passenger
	local f = tpl:Clone()
	f:PivotTo(at * CFrame.new(0, tpl:GetAttribute("FeetDrop") or 1.3, 0))
	return f, f.PrimaryPart
end

local function lowestPoint(model)
	local lo = math.huge
	for _, q in model:GetDescendants() do if q:IsA("BasePart") then lo = math.min(lo, q.Position.Y - q.Size.Y / 2) end end
	return lo
end

function R.Rig(m: Model)
	local root: BasePart = m.Root
	local tb: BasePart = m.Turret.TurretBase
	local barrel: BasePart = m.Turret.Gun.Barrel
	local mantlet: BasePart = m.Turret.Gun.Mantlet
	local rot = root.CFrame.Rotation
	local rc = m.Turret:GetAttribute("RingCentre")
	local ringXZ = rc and root.CFrame:PointToWorldSpace(rc) or tb.Position
	local ring = rot + Vector3.new(ringXZ.X, tb.Position.Y - tb.Size.Y * 0.35, ringXZ.Z)
	-- (a casemate gun swings about its trunnion, as in battle: SessionKit.TankRig and Squads.RigPivot, 17 Dec 2026)
	local RP = require(game.ReplicatedStorage.Squads.RigPivot)
	if RP.IsCasemate(m:GetAttribute("TankId")) then
		local on = RP.Trunnion(m.Turret.Gun)
		if on then ring = rot + on end
	end
	local tm = Instance.new("Motor6D"); tm.Name = "TurretMotor"; tm.Part0 = root; tm.Part1 = tb
	tm.C0 = root.CFrame:ToObjectSpace(ring); tm.C1 = tb.CFrame:ToObjectSpace(ring); tm.Parent = root
	local trun = rot + mantlet.Position
	local gm = Instance.new("Motor6D"); gm.Name = "GunMotor"; gm.Part0 = tb; gm.Part1 = barrel
	gm.C0 = tb.CFrame:ToObjectSpace(trun); gm.C1 = barrel.CFrame:ToObjectSpace(trun); gm.Parent = tb

	-- secondary mounts
	local secs = {}
	local spec = C.Tanks[m:GetAttribute("TankId") or ""]
	local secFolder = m:FindFirstChild("Secondary")
	local secBase = {}   -- part -> base part it rides on
	local hs = m:GetAttribute("HullSize") or Vector3.new(4, 3, 8)
	for i, sd in (spec and spec.Secondary) or {} do
		if sd.Kind == "MGTurret" and secFolder and secFolder:FindFirstChild(sd.Mount) then
			local sm = secFolder[sd.Mount]
			local parts = {}
			for _, q in sm:GetDescendants() do if q:IsA("BasePart") then table.insert(parts, q) end end
			table.sort(parts, function(a, b) return a.Size.X * a.Size.Y * a.Size.Z > b.Size.X * b.Size.Y * b.Size.Z end)
			local base = parts[1]
			if base then
				local rc = sm:GetAttribute("RingCentre")
				local cf, sz = sm:GetBoundingBox()
				local pivotPos = rc and root.CFrame:PointToWorldSpace(rc) or Vector3.new(cf.X, cf.Y - sz.Y / 2, cf.Z)
				local pivot = rot + pivotPos
				local rest = math.rad(sd.Rest or 0)
				for _, q in parts do if q ~= base then secBase[q] = base end end
				-- the gun's muzzle: far end of its most elongated part
				local barrel, ba = base, 0
				for _, q in parts do local s = q.Size; local t = { s.X, s.Y, s.Z }; table.sort(t); local asp = t[3] / math.max(t[2], 0.01); if asp > ba then barrel, ba = q, asp end end
				local s = barrel.Size
				local ax = (s.X >= s.Y and s.X >= s.Z) and barrel.CFrame.RightVector * s.X / 2 or (s.Y >= s.Z and barrel.CFrame.UpVector * s.Y / 2 or barrel.CFrame.LookVector * s.Z / 2)
				local tipA, tipB = barrel.Position + ax, barrel.Position - ax
				local muzzleW = ((tipA - pivotPos).Magnitude > (tipB - pivotPos).Magnitude) and tipA or tipB
				local restPivot = pivot * CFrame.Angles(0, rest, 0)
				local entry = { Kind = sd.Kind, Index = i, Base = base, Muzzle = restPivot:PointToObjectSpace(muzzleW), Spec = sd, RestYaw = rest }
				if sd.Gunner then
					-- standing in the hatch, chest-up, facing the gun
					local fig, fbase = R.Crewman("Gunner", restPivot * CFrame.new(0, -1.2, 0.0))
					fig.Name = "Gunner" .. i; fig.Parent = sm
					for _, q in fig:GetDescendants() do if q:IsA("BasePart") then secBase[q] = base end end
					entry.Figure = fig
				end
				local mot = Instance.new("Motor6D"); mot.Name = "Sec_" .. sd.Mount; mot.Part0 = root; mot.Part1 = base
				mot.C0 = root.CFrame:ToObjectSpace(restPivot); mot.C1 = base.CFrame:ToObjectSpace(restPivot); mot.Parent = root
				entry.Motor = mot; entry.C0 = mot.C0
				table.insert(secs, entry)
			end
		elseif sd.Kind == "Crew" and sd.Static then
			-- passengers: sit in the vehicle, nothing else
			local at = root.CFrame * CFrame.new(sd.Pos.X * hs.X / 2, sd.Pos.Y * hs.Y - 0.6, sd.Pos.Z * hs.Z / 2)
			local fig = R.Crewman("Passenger", at)
			fig.Name = "Crew" .. i; fig.Parent = m
			if sd.Tint then
				for _, q in fig:GetDescendants() do
					if q:IsA("BasePart") then
						if q.Name:find("Arm") or q.Name == "UpperTorso" then q.Color = sd.Tint.Coat
						elseif q.Name:find("Leg") or q.Name == "LowerTorso" then q.Color = sd.Tint.Legs
						elseif q.Name == "Helmet" then q.Color = sd.Tint.Helmet end
					end
				end
			end
		elseif sd.Kind == "Crew" then
			local at = root.CFrame * CFrame.new(sd.Pos.X * hs.X / 2, sd.Pos.Y * hs.Y - 0.6, sd.Pos.Z * hs.Z / 2) * CFrame.Angles(0, math.rad(sd.Arc[1]), 0)
			local fig, base, muzzle = R.Crewman(sd.Weapon, at)
			fig.Name = "Crew" .. i; fig.Parent = m
			local pivot = CFrame.new(at.Position) * rot
			local mot = Instance.new("Motor6D"); mot.Name = "Sec_Crew" .. i; mot.Part0 = root; mot.Part1 = base
			mot.C0 = root.CFrame:ToObjectSpace(pivot); mot.C1 = base.CFrame:ToObjectSpace(pivot); mot.Parent = root
			for _, q in fig:GetDescendants() do if q:IsA("BasePart") and q ~= base then secBase[q] = base end end
			-- rest yaw = the crewman's arc centre; muzzle in pivot space at rest
			local muzzleW = at:PointToWorldSpace(muzzle)
			table.insert(secs, { Kind = "Crew", Index = i, Motor = mot, C0 = mot.C0, Base = base, Muzzle = (pivot * CFrame.Angles(0, math.rad(sd.Arc[1]), 0)):PointToObjectSpace(muzzleW), Spec = sd, RestYaw = math.rad(sd.Arc[1]), Figure = fig })
		end
	end
	local secBaseSet = {}
	for _, s in secs do secBaseSet[s.Base] = true end

	-- a towed trailer (the Crocodile's fuel trailer, a `Trailer` model with a `TrailerBody`): its own piece hung on
	-- the tow hitch - Motor6D "TrailerHitch" from the Root to the body at the template's `Hitch` point (Root space) -
	-- with each tyre on a Motor6D "TrailerAxle" to the body and its rim, hub, bolts and lugs welded to the tyre, so
	-- the whole wheel turns as one. The server keeps it straight behind; each client (TrailerFX) swings and pitches
	-- it after the hitch so its wheels stay on the ground, and rolls the wheels. (Before Dec 2026 it was welded
	-- rigid to the hull: on a slope its wheels sank into the ground or hung in the air.)
	local trailer = m:FindFirstChild("Trailer")
	local tBody = trailer and trailer:FindFirstChild("TrailerBody")
	local hitch = m:GetAttribute("Hitch")
	if tBody and typeof(hitch) == "Vector3" then
		local hcf = rot + root.CFrame:PointToWorldSpace(hitch)
		local hm = Instance.new("Motor6D"); hm.Name = "TrailerHitch"; hm.Part0 = root; hm.Part1 = tBody
		hm.C0 = root.CFrame:ToObjectSpace(hcf); hm.C1 = tBody.CFrame:ToObjectSpace(hcf); hm.Parent = root
		-- (tagged, so TrailerFX finds it by its tag instead of hearing about every instance added to the workspace)
		hm:AddTag("TrailerHitch")
		secBaseSet[tBody] = true
		local tyres = {}
		for _, q in trailer:GetDescendants() do
			if q:IsA("BasePart") and q.Name == "TrailerWheel" then
				local wcf = rot + q.Position
				local am = Instance.new("Motor6D"); am.Name = "TrailerAxle"; am.Part0 = tBody; am.Part1 = q
				am.C0 = tBody.CFrame:ToObjectSpace(wcf); am.C1 = q.CFrame:ToObjectSpace(wcf); am.Parent = tBody
				am:SetAttribute("R", q.Size.Y / 2)
				secBaseSet[q] = true
				table.insert(tyres, q)
			end
		end
		local ON_TYRE = { TrailerWheelRim = true, TrailerWheelHub = true, WheelBolt = true, TyreLug = true }
		for _, q in trailer:GetDescendants() do
			if q:IsA("BasePart") and not secBaseSet[q] then
				local to = tBody
				if ON_TYRE[q.Name] then
					local best, bd = nil, math.huge
					for _, t in tyres do
						local d = (q.Position - t.Position).Magnitude
						if d < bd then best, bd = t, d end
					end
					if best and bd < best.Size.Y * 0.75 then to = best end
				end
				secBase[q] = to
			end
		end
	end

	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = false; q.CanCollide = false; q.CanTouch = false
			q.Massless = q ~= root; q.CollisionGroup = "Units"
			if q ~= root and q ~= tb and q ~= barrel and not secBaseSet[q] then
				local to = secBase[q] or ((q == mantlet or q:IsDescendantOf(m.Turret.Gun)) and barrel or (q:IsDescendantOf(m.Turret) and tb or root))
				local w = Instance.new("WeldConstraint"); w.Part0 = to; w.Part1 = q; w.Parent = q
			end
		end
	end
	require(script.Parent.WheelRig).Rig(m, root)
	root.CanQuery = false
	local a = Instance.new("Attachment"); a.Name = "Drive"; a.Parent = root
	local ap = Instance.new("AlignPosition"); ap.Mode = Enum.PositionAlignmentMode.OneAttachment; ap.Attachment0 = a
	ap.RigidityEnabled = true; ap.Position = root.Position; ap.Parent = root
	local ao = Instance.new("AlignOrientation"); ao.Mode = Enum.OrientationAlignmentMode.OneAttachment; ao.Attachment0 = a
	ao.RigidityEnabled = true; ao.CFrame = root.CFrame.Rotation; ao.Parent = root
	return root, ap, ao, secs
end
return R
