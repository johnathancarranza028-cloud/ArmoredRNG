local Kit = require(script.Parent.Kit)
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

-- towed-gun crews: the standing figure gets Motor6D joints (crew figures have none) and is posed for its job:
--   Gunner  kneeling on the right knee at the sight, hands up on the traverse / elevation wheels
--   Loader  crouched behind the breech with a round across his arms ("Shell", welded to the right hand)
-- Clients animate the joints (StarterPlayerScripts.CrewAnim: the loader's reload cycle after every shot, the
-- gunner's flinch); Battle.CrewHit lays a killed crewman down (the "Root" joint).
local JOINTS = {   -- child, parent, joint name, pivot (figure-local, standing figure)
	{ "LowerTorso", "Base", "Root", Vector3.new(0, -0.27, 0) },
	{ "UpperTorso", "LowerTorso", "Waist", Vector3.new(0, -0.21, 0) },
	{ "Head", "UpperTorso", "Neck", Vector3.new(0, 0.35, 0) },
	{ "Helmet", "Head", "HelmetJ", Vector3.new(0, 0.55, 0) },
	{ "Strap", "Head", "StrapJ", Vector3.new(0, 0.45, 0) },
	{ "LeftUpperArm", "UpperTorso", "LeftShoulder", Vector3.new(-0.42, 0.32, 0) },
	{ "LeftLowerArm", "LeftUpperArm", "LeftElbow", Vector3.new(-0.49, 0.12, 0) },
	{ "LeftHand", "LeftLowerArm", "LeftWrist", Vector3.new(-0.49, -0.24, 0) },
	{ "RightUpperArm", "UpperTorso", "RightShoulder", Vector3.new(0.42, 0.32, 0) },
	{ "RightLowerArm", "RightUpperArm", "RightElbow", Vector3.new(0.49, 0.12, 0) },
	{ "RightHand", "RightLowerArm", "RightWrist", Vector3.new(0.49, -0.24, 0) },
	{ "LeftUpperLeg", "LowerTorso", "LeftHip", Vector3.new(-0.17, -0.28, 0) },
	{ "LeftLowerLeg", "LeftUpperLeg", "LeftKnee", Vector3.new(-0.17, -0.63, 0) },
	{ "LeftFoot", "LeftLowerLeg", "LeftAnkle", Vector3.new(-0.17, -0.97, 0) },
	{ "RightUpperLeg", "LowerTorso", "RightHip", Vector3.new(0.17, -0.28, 0) },
	{ "RightLowerLeg", "RightUpperLeg", "RightKnee", Vector3.new(0.17, -0.63, 0) },
	{ "RightFoot", "RightLowerLeg", "RightAnkle", Vector3.new(0.17, -0.97, 0) },
}
-- degrees about the joint's X axis (+ swings a limb forward / tips the torso back); Drop lowers the hips
local POSES = {
	Gunner = { Drop = 0.42, Waist = -12, Neck = -6, LeftHip = 90, LeftKnee = -90, RightHip = -8, RightKnee = -95, RightAnkle = 10,
		LeftShoulder = 70, RightShoulder = 70, LeftElbow = 25, RightElbow = 25 },
	Loader = { Drop = 0.4, Waist = -25, Neck = 15, LeftHip = 75, RightHip = 60, LeftKnee = -105, RightKnee = -110, LeftAnkle = 30, RightAnkle = 50,
		LeftShoulder = 55, RightShoulder = 55, LeftElbow = 55, RightElbow = 55 },
}
function R.PoseCrew(fig: Model, role: string, jointed)
	local base = fig:FindFirstChild("Base")
	if not base then return end
	local pose = POSES[role] or POSES.Gunner
	for _, j in JOINTS do
		local child, parent = fig:FindFirstChild(j[1]), fig:FindFirstChild(j[2])
		if child and parent then
			local pv = base.CFrame * CFrame.new(j[4])
			local mo = Instance.new("Motor6D"); mo.Name = j[3]; mo.Part0 = parent; mo.Part1 = child
			mo.C0 = parent.CFrame:ToObjectSpace(pv); mo.C1 = child.CFrame:ToObjectSpace(pv)
			local deg = pose[j[3]]
			if j[3] == "Root" then mo.C0 = mo.C0 * CFrame.new(0, -(pose.Drop or 0), 0)
			elseif deg then mo.C0 = mo.C0 * CFrame.Angles(math.rad(deg), 0, 0) end
			mo.Parent = child
			if jointed then jointed[child] = true end
		end
	end
	if role == "Loader" then
		local rh = fig:FindFirstChild("RightHand")
		if rh then
			local sh = Instance.new("Part"); sh.Name = "Shell"; sh.Shape = Enum.PartType.Cylinder; sh.Size = Vector3.new(1.05, 0.24, 0.24)
			sh.Color = Color3.fromRGB(196, 160, 70); sh.Material = Enum.Material.Metal; sh.CanCollide = false; sh.CanQuery = false; sh.CanTouch = false
			sh.CFrame = rh.CFrame * CFrame.new(-0.49, -0.1, 0)
			local mo = Instance.new("Motor6D"); mo.Name = "ShellJ"; mo.Part0 = rh; mo.Part1 = sh
			mo.C0 = CFrame.new(-0.49, -0.1, 0); mo.C1 = CFrame.identity; mo.Parent = sh
			sh.Parent = fig
			if jointed then jointed[sh] = true end
		end
	end
	fig:SetAttribute("CrewRole", role)
end

-- a towed gun's crewman: a real soldier of the gun's nation (Squads.CrewSoldiers - the infantry's own figures,
-- weapons off), R15 joints, standing at `at` (his feet) facing at.LookVector. The clients animate him (CrewAnim:
-- the Blender clips GunLay / GunFire for the gunner, GunReady / GunLoad for the loader); Battle.CrewHit lays a
-- killed man down through his Root joint, as before.
local SOLDIERS = game.ReplicatedStorage.Squads:WaitForChild("CrewSoldiers")
local FALLBACK = { UK = "US", Hungary = "Germany", Italy = "Germany", Finland = "Germany", Romania = "Germany", Poland = "USSR" }
function R.GunCrewman(fac, at: CFrame, role: string, jointed, root: BasePart, scale: number?)
	local tpl = SOLDIERS:FindFirstChild(fac or "") or SOLDIERS:FindFirstChild(FALLBACK[fac] or "") or SOLDIERS:FindFirstChild("Germany")
	local f = tpl:Clone()
	if scale then f:ScaleTo(scale) end
	local hrp = f:FindFirstChild("HumanoidRootPart")
	local s = f:GetScale()
	-- (the crew spots were laid out for the small old figures: a full-size man needs a little more room - the
	--  gunner in at the sight, the loader a pace back and out to the side, clear of him)
	if role == "Loader" then at = at * CFrame.new(0.55, 0, 1.0) else at = at * CFrame.new(-0.25, 0, -0.1) end
	local want = at * CFrame.new(0, 3.19 * s, 0)
	f:PivotTo(want * hrp.CFrame:ToObjectSpace(f:GetPivot()))
	local hum = f:FindFirstChildOfClass("Humanoid")
	if hum then hum.EvaluateStateMachine = false; hum.PlatformStand = true end
	for _, q in f:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = false; q.CanCollide = false; q.CanTouch = false; q.CanQuery = true; q.Massless = true
			if q ~= hrp and jointed then jointed[q] = true end
		end
	end
	-- (held to the gun by the root part; everything else hangs on his own joints)
	if jointed then jointed[hrp] = true end
	local w = Instance.new("WeldConstraint"); w.Part0 = root; w.Part1 = hrp; w.Parent = hrp
	if role == "Loader" then
		local rh = f:FindFirstChild("RightHand")
		if rh then
			local sh = Instance.new("Part"); sh.Name = "Shell"; sh.Shape = Enum.PartType.Cylinder; sh.Size = Vector3.new(1.05, 0.22, 0.22)
			sh.Color = Color3.fromRGB(196, 160, 70); sh.Material = Enum.Material.Metal; sh.CanCollide = false; sh.CanQuery = false; sh.CanTouch = false; sh.Massless = true
			-- across both hands in front of his chest (the right hand's frame: the round runs left-right)
			local c0 = CFrame.new(-0.45 * s / 0.55, 0.05, -0.15)
			sh.CFrame = rh.CFrame * c0
			local mo = Instance.new("Motor6D"); mo.Name = "ShellJ"; mo.Part0 = rh; mo.Part1 = sh; mo.C0 = c0; mo.Parent = sh
			sh.Parent = f
			if jointed then jointed[sh] = true end
		end
	end
	f:SetAttribute("CrewRole", role)
	f:SetAttribute("Soldier", true)
	return f
end

local function lowestPoint(model)
	local lo = math.huge
	for _, q in model:GetDescendants() do if q:IsA("BasePart") then lo = math.min(lo, q.Position.Y - q.Size.Y / 2) end end
	return lo
end

-- a mount's gun barrel: the longest clearly elongated, level part; its muzzle is the end away from the
-- receiver / grips / ammo box (the bulk of the mount's other parts). Returns muzzle (world) and bearing
-- (radians, in the frame `ref`, 0 = forward -Z)
local function boreOf(parts, ref: CFrame, pivotPos: Vector3)
	local best, bl = nil, 0
	for _, q in parts do
		if q.Transparency < 0.95 then
			local s = q.Size; local t = { s.X, s.Y, s.Z }; table.sort(t)
			local ax = (s.X >= s.Y and s.X >= s.Z) and q.CFrame.RightVector or (s.Y >= s.Z and q.CFrame.UpVector or q.CFrame.LookVector)
			if t[3] / math.max(t[2], 0.01) >= 2.2 and math.abs(ax.Y) < 0.6 and t[3] > bl then best, bl = q, t[3] end
		end
	end
	if not best then return nil end
	local s = best.Size
	local ax = (s.X >= s.Y and s.X >= s.Z) and best.CFrame.RightVector * s.X / 2 or (s.Y >= s.Z and best.CFrame.UpVector * s.Y / 2 or best.CFrame.LookVector * s.Z / 2)
	local A, B = best.Position + ax, best.Position - ax
	local c, w = Vector3.zero, 0
	for _, q in parts do
		if q ~= best and q.Transparency < 0.95 then local v = q.Size.X * q.Size.Y * q.Size.Z; c += q.Position * v; w += v end
	end
	local muzzle
	if w > 0 then
		c /= w
		local da, db = (A - c).Magnitude, (B - c).Magnitude
		if math.abs(da - db) > 0.05 then muzzle = da > db and A or B end
	end
	if not muzzle then muzzle = ((A - pivotPos).Magnitude > (B - pivotPos).Magnitude) and A or B end
	local d = ref:VectorToObjectSpace(muzzle - (muzzle == A and B or A))
	return muzzle, math.atan2(-d.X, -d.Z)
end

function R.Rig(m: Model)
	local root: BasePart = m.Root
	local tb: BasePart = m.Turret.TurretBase
	local barrel: BasePart = m.Turret.Gun.Barrel
	local mantlet: BasePart = m.Turret.Gun.Mantlet
	local rot = root.CFrame.Rotation
	-- the turret turns about the hull's turret-ring centre (measured from the ring opening in the hull and
	-- stored on the template as Turret.RingCentre, root-local); the turret mesh's own centre is usually off
	-- it (bustles, mantlets), which made turrets swing off their ring as they traversed
	local rc = m.Turret:GetAttribute("RingCentre")
	local ringY = tb.Position.Y - tb.Size.Y * 0.35
	local ringXZ = rc and root.CFrame:PointToWorldSpace(rc) or tb.Position
	local ring = rot + Vector3.new(ringXZ.X, ringY, ringXZ.Z)
	-- a casemate gun (a few degrees each way) swings about its mount in the front plate - the ball or the
	-- trunnion bearing - not about a ring centre behind it: pivoting from back there carried the mantlet
	-- sideways out of its opening and the barrel through the plate. The pivot: the point on the bore
	-- level with the trunnion marker (Gun.Mantlet).
	local cspec = C.Tanks[m:GetAttribute("TankId") or ""]
	if cspec and cspec.Casemate and cspec.Casemate <= 30 then
		local s = barrel.Size
		local d = (s.X >= s.Y and s.X >= s.Z) and barrel.CFrame.RightVector or (s.Y >= s.Z and barrel.CFrame.UpVector or barrel.CFrame.LookVector)
		local on = barrel.Position + d * (mantlet.Position - barrel.Position):Dot(d)
		ring = rot + Vector3.new(on.X, mantlet.Position.Y, on.Z)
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
	local jointed = {}      -- posed crew limbs: on Motor6Ds, not welded
	local staticCrew = 0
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
				-- (longest side over the middle one: a thin hatch lid is flat, not long, and must not count as the gun)
				for _, q in parts do local s = q.Size; local t = { s.X, s.Y, s.Z }; table.sort(t); local asp = t[3] / math.max(t[2], 0.01); if asp > ba then barrel, ba = q, asp end end
				local s = barrel.Size
				local ax = (s.X >= s.Y and s.X >= s.Z) and barrel.CFrame.RightVector * s.X / 2 or (s.Y >= s.Z and barrel.CFrame.UpVector * s.Y / 2 or barrel.CFrame.LookVector * s.Z / 2)
				local tipA, tipB = barrel.Position + ax, barrel.Position - ax
				local muzzleW = ((tipA - pivotPos).Magnitude > (tipB - pivotPos).Magnitude) and tipA or tipB
				-- where the gun as modelled really points: the bullets leave its own muzzle, and the mount's rest
				-- bearing is the barrel's (a pintle MG modelled lying across the roof, or facing forward on a mount
				-- whose arc is to the rear, otherwise fired out of its side)
				local bm, byaw = boreOf(parts, root.CFrame, pivotPos)
				if bm then muzzleW = bm; rest = byaw end
				local restPivot = pivot * CFrame.Angles(0, rest, 0)
				local entry = { Kind = sd.Kind, Index = i, Base = base, Muzzle = restPivot:PointToObjectSpace(muzzleW), Spec = sd, RestYaw = rest }
				if sd.Gunner then
					-- standing in the hatch, chest-up, facing the gun
					local fig, fbase = R.Crewman("Gunner", restPivot * CFrame.new(0, -1.2, 0.0))
					fig.Name = "Gunner" .. i; fig.Parent = sm
					for _, q in fig:GetDescendants() do if q:IsA("BasePart") then secBase[q] = base end end
					entry.Figure = fig
				end
				-- OnTurret: a pintle MG on the turret roof rides the turret ring (its arc is relative to the turret)
				local carrier = sd.OnTurret and tb or root
				local mot = Instance.new("Motor6D"); mot.Name = "Sec_" .. sd.Mount; mot.Part0 = carrier; mot.Part1 = base
				mot.C0 = carrier.CFrame:ToObjectSpace(restPivot); mot.C1 = base.CFrame:ToObjectSpace(restPivot); mot.Parent = carrier
				entry.Motor = mot; entry.C0 = mot.C0; entry.OnTurret = sd.OnTurret == true
				table.insert(secs, entry)
			end
		elseif sd.Kind == "HullGun" then
			-- a gun laid in the hull front (the Char B1's 75 mm): no mount to turn - the hull aims it, give or take a
			-- degree or two. Offset = the muzzle, root-local.
			local pivot = rot + root.CFrame:PointToWorldSpace(sd.Offset or Vector3.new(0, hs.Y * 0.4, -hs.Z / 2))
			table.insert(secs, { Kind = "HullGun", Index = i, Base = root, Muzzle = Vector3.new(0, 0, -0.3), Spec = sd, RestYaw = 0, C0 = root.CFrame:ToObjectSpace(pivot) })
		elseif sd.Kind == "Crew" and sd.Static then
			-- passengers: sit in the vehicle, nothing else
			local at = root.CFrame * CFrame.new(sd.Pos.X * hs.X / 2, sd.Pos.Y * hs.Y - 0.6, sd.Pos.Z * hs.Z / 2)
			-- a towed gun's crew stand on the ground beside the trail (the root is at ground level), not inside a hull
			if spec.Static then at = root.CFrame * CFrame.new(sd.Pos.X * hs.X / 2, 0, sd.Pos.Z * hs.Z / 2) end
			-- a towed gun's crew: real soldiers (R.GunCrewman), the first lays the gun, the second loads it
			if spec.Static then
				staticCrew += 1
				local ok, fig = pcall(R.GunCrewman, spec.Faction, at, staticCrew == 1 and "Gunner" or "Loader", jointed, root)
				if ok and fig then fig.Name = "Crew" .. i; fig.Parent = m; continue end
				staticCrew -= 1
			end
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
			-- a towed gun's crew: the first man lays the gun, the second loads it
			if spec.Static then
				staticCrew += 1
				R.PoseCrew(fig, staticCrew == 1 and "Gunner" or "Loader", jointed)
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
	-- crew inside an open-topped / roof-hatched fighting compartment (catalog InnerCrew): real soldiers on their
	-- own joints, animated by CrewAnim like a towed gun's crew (the gunner lays, the loader loads after each shot)
	local ic = spec and spec.InnerCrew
	if ic then
		for k, c in ipairs(ic) do
			local at = root.CFrame * CFrame.new(c.Pos) * CFrame.Angles(0, math.rad(c.Yaw or 0), 0)
			local ok, fig = pcall(R.GunCrewman, spec.Faction, at, c.Role, jointed, root, ic.Scale)
			if ok and fig then fig.Name = "Inner" .. c.Role; fig.Parent = m end
		end
	end
	local secBaseSet = {}
	for _, s in secs do secBaseSet[s.Base] = true end

	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Anchored = false; q.CanCollide = false; q.CanTouch = false
			q.Massless = q ~= root; q.CollisionGroup = Kit.U
			if q ~= root and q ~= tb and q ~= barrel and not secBaseSet[q] and not jointed[q] then
				local to = secBase[q] or ((q == mantlet or q:IsDescendantOf(m.Turret.Gun)) and barrel or (q:IsDescendantOf(m.Turret) and tb or root))
				local w = Instance.new("WeldConstraint"); w.Part0 = to; w.Part1 = q; w.Parent = q
			end
		end
	end
	require(game.ServerStorage.Combat.WheelRig).Rig(m, root)
	root.CanQuery = false
	local a = Instance.new("Attachment"); a.Name = "Drive"; a.Parent = root
	local ap = Instance.new("AlignPosition"); ap.Mode = Enum.PositionAlignmentMode.OneAttachment; ap.Attachment0 = a
	ap.RigidityEnabled = true; ap.Position = root.Position; ap.Parent = root
	local ao = Instance.new("AlignOrientation"); ao.Mode = Enum.OrientationAlignmentMode.OneAttachment; ao.Attachment0 = a
	ao.RigidityEnabled = true; ao.CFrame = root.CFrame.Rotation; ao.Parent = root
	return root, ap, ao, secs
end
return R
