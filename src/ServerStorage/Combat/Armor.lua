--[[
	Armor — plate-by-plate armour for every vehicle (data in TankCatalog.Armour).
	  Resolve(unit, part, hitPos, dir, gun, dist) -> result
	    1. which plate was struck: hull or turret (by the part hit), face by position + direction, then the
	       plate on that face (glacis, driver's plate, visor, lower plate, mantlet...)
	    2. impact angle against the plate's real slope (angling the hull raises it)
	    3. ricochet / skim chance rises steeply past ~62°; a shell 3x thicker than the plate overmatches it
	    4. effective thickness = mm / cos(angle - normalisation) vs the shell's penetration at that range
	  AimPoints(target, from, gun, dist, spread) -> candidate aim points (weak spots first) with odds,
	    used by gunners to pick where to put the shell.
	Unit fields used: Model, Root, Pos, Yaw, Pitch, TurretYaw, RingC0 (+ Setup adds HullSize, TurretBox, ArmourData)
]]
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local Armor = {}

local function hullCF(u) return CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw or 0, 0) * CFrame.Angles(u.Pitch or 0, 0, 0) end
local function turretCF(u) return hullCF(u) * (u.RingC0 or CFrame.identity) * CFrame.Angles(0, u.TurretYaw or 0, 0) end
Armor.HullCF = hullCF

function Armor.Setup(u)
	local m = u.Model
	local id = m:GetAttribute("TankId")
	local t = id and C.Tanks[id]
	u.TankId = id; u.Spec = t
	u.ArmourData = t and C.Armour[t.Armour]
	u.GunData = t and t.Gun and C.Guns[t.Gun]
	local hs = m:GetAttribute("HullSize")
	if not hs then local _, s = m:GetBoundingBox(); hs = s end
	u.HullSize = hs
	-- the hull's own box (no turret, no gun sticking out, no aerials), measured at rest in the root's frame:
	-- plates are found from where on this box a shell lands, so it has to be the real hull, not the
	-- whole tank's bounding box (that put upper-hull hits on the lower plate and the glacis out of reach)
	local root = u.Root or m:FindFirstChild("Root")
	if root then
		local rf = root.CFrame
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		local tur, sec = m:FindFirstChild("Turret"), m:FindFirstChild("Secondary")
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p ~= root and p.Transparency < 0.95 and not (tur and p:IsDescendantOf(tur)) and not (sec and p:IsDescendantOf(sec)) then
				local s = p.Size
				local dims = { s.X, s.Y, s.Z }; table.sort(dims)
				-- skip wires and aerials (thin in two directions)
				if dims[2] > 0.12 then
					local h = s / 2
					for _, c in { Vector3.new(-1,-1,-1), Vector3.new(1,1,1), Vector3.new(-1,1,1), Vector3.new(1,-1,-1), Vector3.new(1,-1,1), Vector3.new(-1,1,-1), Vector3.new(-1,-1,1), Vector3.new(1,1,-1) } do
						local l = rf:PointToObjectSpace(p.CFrame:PointToWorldSpace(h * c)); lo = lo:Min(l); hi = hi:Max(l)
					end
				end
			end
		end
		if lo.X < math.huge then
			-- the hull roof can't be above the turret ring
			if tur and u.RingC0 then hi = Vector3.new(hi.X, math.min(hi.Y, u.RingC0.Position.Y + 0.15), hi.Z) end
			u.HullBox = { Lo = lo, Hi = hi, C = (lo + hi) / 2, S = hi - lo }
		end
	end
	-- turret box in the ring frame, measured at rest
	local tur = m:FindFirstChild("Turret")
	if tur and u.RingC0 and u.Root then
		local ring = u.Root.CFrame * u.RingC0
		local lo, hi = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, p in tur:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local h = p.Size / 2
				for _, c in { Vector3.new(-1,-1,-1), Vector3.new(1,1,1), Vector3.new(-1,1,1), Vector3.new(1,-1,-1), Vector3.new(1,-1,1), Vector3.new(-1,1,-1), Vector3.new(-1,-1,1), Vector3.new(1,1,-1) } do
					local l = ring:PointToObjectSpace(p.CFrame:PointToWorldSpace(h * c)); lo = lo:Min(l); hi = hi:Max(l)
				end
			end
		end
		if lo.X < math.huge then
			-- ignore the barrel sticking out in front when sizing the turret shell
			local s = hi - lo
			local zFront = math.max(lo.Z, -(math.abs(hi.Z)) * 1.25)
			u.TurretBox = { C = Vector3.new((lo.X + hi.X) / 2, (lo.Y + hi.Y) / 2, (zFront + hi.Z) / 2), S = Vector3.new(s.X, s.Y, hi.Z - zFront) }
		end
	end
end

-- plate normals in the local frame (slope = degrees from vertical)
local function normalFor(face, slope)
	local s, c = math.sin(math.rad(slope or 0)), math.cos(math.rad(slope or 0))
	if face == "Front" then return Vector3.new(0, s, -c)
	elseif face == "Rear" then return Vector3.new(0, s, c)
	elseif face == "Left" then return Vector3.new(-c, s, 0)
	elseif face == "Right" then return Vector3.new(c, s, 0) end
	return Vector3.yAxis
end
local FACES = {
	{ F = "Front", N = Vector3.new(0, 0, -1) }, { F = "Rear", N = Vector3.new(0, 0, 1) },
	{ F = "Left", N = Vector3.new(-1, 0, 0) }, { F = "Right", N = Vector3.new(1, 0, 0) }, { F = "Top", N = Vector3.yAxis },
}
local function prox(face, n)
	if face == "Front" then return n.Z + 1 elseif face == "Rear" then return 1 - n.Z
	elseif face == "Left" then return n.X + 1 elseif face == "Right" then return 1 - n.X end
	return (1 - n.Y) * 1.2
end
-- plate on a face from the normalised hit point n (x -1..1, y 0..1 from the bottom, z -1 front..1 rear)
local PLATE_NAME = { Front = "upper front plate", Glacis = "glacis", Driver = "driver's plate", Visor = "driver's visor", Lower = "lower front plate",
	Side = "side", SideLow = "lower side", Rear = "rear", Top = "roof", TFront = "turret front", Mantlet = "gun mantlet", TSide = "turret side", TRear = "turret rear", Roof = "turret roof" }
-- ln: the struck surface's real normal in the hull frame (nil when only a spot is known, e.g. aiming)
local function hullPlate(h, face, n, ln)
	if face == "Front" then
		if ln and -ln.Z > 0.2 then
			-- the model's own surface tells which plate this is: one leaning forward and down is the lower
			-- nose plate; one laid well back is the glacis (where the tank has one); anything near upright is
			-- the upper plate / driver's plate, found by height and side below
			if ln.Y < -0.2 then return "Lower", h.Lower or h.Front end
			if h.Glacis and ln.Y > 0.6 and ln.Y < 0.97 then return "Glacis", h.Glacis end
		elseif h.Glacis and n.Z < -0.7 and n.Y >= 0.42 and n.Y < 0.72 then
			return "Glacis", h.Glacis
		end
		-- a plate laid back (facing up and forward) is upper hull whatever its height on the box
		if n.Y >= 0.5 or (ln and ln.Y > 0.3 and -ln.Z > 0.2) then
			local ds = h.DriverSide or 0
			local cx = ds * 0.45
			if h.Visor and math.abs(n.X - cx) < 0.17 and n.Y > 0.66 and n.Y < 0.94 then return "Visor", h.Visor end
			if h.Driver and math.abs(n.X - cx) < 0.36 and n.Y > 0.55 then return "Driver", h.Driver end
			return "Front", h.Front
		end
		return "Lower", h.Lower or h.Front
	elseif face == "Rear" then return "Rear", h.Rear
	elseif face == "Top" then return "Top", { h.Top or 10, 90 }
	end
	-- tracks + wheels in front of the lower hull (+8 mm), unless the tank lists its own lower side (SideLow: the
	-- real plate behind the running gear, e.g. the T-34's vertical 45 mm under its sloped upper side)
	if n.Y < 0.45 then
		if h.SideLow then return "SideLow", h.SideLow end
		local s = h.Side; return "SideLow", { s[1] + 8, s[2] or 0 }
	end
	return "Side", h.Side
end
local function turretPlate(t, face, n)
	if face == "Front" then
		if t.Mantlet and math.abs(n.X) < 0.38 and n.Y > 0.15 and n.Y < 0.85 then return "Mantlet", t.Mantlet end
		return "TFront", t.Front
	elseif face == "Rear" then return "TRear", t.Rear
	elseif face == "Top" then return "Roof", { t.Roof or 10, 90 } end
	return "TSide", t.Side
end

-- where on the unit is world point p? returns frame, normalised point, isTurret
local function locate(u, part, pos)
	local m = u.Model
	local onTurret = part and ((m:FindFirstChild("Turret") and part:IsDescendantOf(m.Turret)) or (m:FindFirstChild("Secondary") and part:IsDescendantOf(m.Secondary)))
	if onTurret and u.TurretBox and u.ArmourData and u.ArmourData.Turret then
		local f = turretCF(u)
		local l = f:PointToObjectSpace(pos) - u.TurretBox.C
		local S = u.TurretBox.S
		return f, Vector3.new(l.X / (S.X / 2), (l.Y + S.Y / 2) / S.Y, l.Z / (S.Z / 2)), true
	end
	local f = hullCF(u)
	local l = f:PointToObjectSpace(pos)
	local B = u.HullBox
	if B then
		return f, Vector3.new((l.X - B.C.X) / (B.S.X / 2), (l.Y - B.Lo.Y) / B.S.Y, (l.Z - B.C.Z) / (B.S.Z / 2)), false
	end
	local S = u.HullSize
	return f, Vector3.new(l.X / (S.X / 2), l.Y / S.Y, l.Z / (S.Z / 2)), false
end
local function pickFace(n, ld)
	local best, bs
	for _, f in FACES do
		local facing = -ld:Dot(f.N)
		if facing > 0.02 then
			local s = prox(f.F, n) - 0.6 * facing
			if not bs or s < bs then best, bs = f.F, s end
		end
	end
	return best or "Front"
end

-- the face a shell struck, from the real surface it hit (ln, in the hull/turret frame). Only a surface that
-- truly faces up is roof: stepped superstructures, sloped turret fronts and gun shields used to land deep
-- inside the box and get called "roof" by position alone, turning flat shots into free ricochets.
local function faceFromNormal(ln, ld)
	if ln.Y >= 0.97 then return "Top" end
	local flat = Vector3.new(ln.X, 0, ln.Z)
	if flat.Magnitude < 0.05 then return nil end
	flat = flat.Unit
	local best, bd
	for _, f in FACES do
		if f.F ~= "Top" and -ld:Dot(f.N) > 0 then
			local d = flat:Dot(f.N)
			if not bd or d > bd then best, bd = f.F, d end
		end
	end
	return best
end

-- odds that a shell with penetration `pen` defeats `mm` at impact angle `deg`
local function riccoChance(deg, cal, mm, heat, shift)
	if mm <= 0 or cal >= mm * 3 then return 0 end
	if heat then return deg >= 80 and 0.7 or 0 end
	-- HE bursts on contact: nothing to ricochet
	if (shift or 0) >= 90 then return 0 end
	-- small shells glance off sooner: the onset falls from ~66° (big guns) to ~52° (20 mm), and a shell
	-- that is small against the plate skids off more readily. APCR's hard core skids off earlier still.
	local start = math.clamp(50 + cal * 0.18 + (cal / mm) * 4, 52, 66) + (shift or 0)
	if deg >= start + 13 then return 0.94 end
	if deg >= start then return (deg - start) / 13 * 0.7 end
	return 0
end
local function effective(mm, deg, heat, overmatch, cal, gun)
	-- what a sloped plate is worth, from WW2 firing trials (the US/British slope-effect curves): about the
	-- line-of-sight thickness mm / cos(angle) when the shell is as wide as the plate is thick; MORE than that
	-- when the plate is thick for the shell (a 50 mm shot on the T-34's 45 mm at 60 degrees meets ~100 mm, not
	-- 90), LESS when a big shell meets a thin plate (it punches through instead of skidding).
	--   slope multiplier = (1 / cos(angle)) ^ e,   e = 0.7 + 0.45 * (plate / calibre), 0.75..1.35
	-- A capped APHE round (NormMul > 1) bites a little better; APCR's hard core shatters on slopes (SlopePow);
	-- HEAT simply has to burn through the line-of-sight thickness (e = 1).
	local td = mm / math.max(cal or 50, 1)
	local e = math.clamp(0.7 + 0.45 * td, 0.75, 1.35)
	if overmatch then e = math.min(e, 0.8) end
	if heat then e = 1 end
	if not heat and gun then
		if gun.NormMul and gun.NormMul > 1 then e *= 0.95 end
		if gun.SlopePow and gun.SlopePow ~= 1 then e *= gun.SlopePow end
	end
	local c = math.max(math.cos(math.rad(deg)), 0.1)
	return mm / (c ^ e)
end
local function penAt(gun, dist)
	if gun.HEAT then return gun.Pen end
	return math.max(gun.Pen * 0.4, gun.Pen - (gun.Drop or 6) * dist / 100)
end
Armor.PenAt = penAt

function Armor.Resolve(u, part, pos, dir, gun, dist)
	local data = u.ArmourData
	if not data then
		return { Outcome = "Pen", Plate = "hull", Eff = 0, Angle = 0, Damage = gun.Dmg, Normal = -dir }
	end
	local f, n, onTurret = locate(u, part, pos)
	local ld = f:VectorToObjectSpace(dir).Unit
	local face = pickFace(n, ld)
	-- the real surface the shell struck (a short probe at the hit point, against that part only)
	local ln
	if part and part:IsA("BasePart") then
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { part }
		local cq = part.CanQuery; part.CanQuery = true
		local h = workspace:Raycast(pos - dir * 0.4, dir * 0.8, rp)
		part.CanQuery = cq
		if h then ln = f:VectorToObjectSpace(h.Normal) end
	end
	if ln then face = faceFromNormal(ln, ld) or face end
	-- the top of a track run or a road wheel isn't the hull roof: a flat shot clipping it strikes the lower side
	if face == "Top" and not onTurret and part and (part.Name == "Track" or part.Name:lower():find("wheel")) then
		face = (ld.X > 0) and "Left" or "Right"
	end
	local plateId, plate
	if onTurret then plateId, plate = turretPlate(data.Turret, face, n) else plateId, plate = hullPlate(data.Hull, face, n, ln) end
	local mm, slope = plate[1], plate[2] or 0
	if (face == "Left" or face == "Right") and u.SideBonus and mm > 0 then mm += u.SideBonus end
	if face == "Top" then slope = 90 end
	local localN = (face == "Top") and Vector3.yAxis or normalFor(face, slope)
	local cosT = math.clamp(-ld:Dot(localN), 0, 1)
	local deg = math.deg(math.acos(cosT))
	local worldN = f:VectorToWorldSpace(localN)
	local res = { Plate = PLATE_NAME[plateId] or plateId, PlateId = plateId, Face = face, Turret = onTurret, Angle = deg, Thickness = mm,
		Weak = plate.Weak == true, Normal = worldN }
	-- open-topped vehicles (SPGs, the M10's turret, half-tracks): an HE shell's blast and fragments go straight
	-- into the crew compartment - more damage when it gets through, and real damage even when it doesn't
	local openTop = u.Spec and u.Spec.OpenTop
	local heBurst = gun.HEShell or (not gun.HEAT and (gun.HE or 0) >= 1.5)
	local openMul = (openTop and gun.HEShell) and 1.4 or 1
	if mm <= 0 then
		res.Outcome = "Pen"; res.Eff = 0; res.Damage = gun.Dmg * (0.9 + math.random() * 0.2) * openMul
		return res
	end
	local overmatch = gun.Cal >= mm * 3 and not gun.HEShell
	local rc = riccoChance(deg, gun.Cal, mm, gun.HEAT, gun.RicoShift)
	if math.random() < rc then
		res.Outcome = deg > 82 and "Skim" or "Ricochet"
		res.Eff = math.floor(effective(mm, deg, gun.HEAT, overmatch, gun.Cal, gun) + 0.5)
		res.Damage = 0
		return res
	end
	local eff = effective(mm, deg, gun.HEAT, overmatch, gun.Cal, gun)
	local pen = penAt(gun, dist) * (0.93 + math.random() * 0.14)
	res.Eff = math.floor(eff + 0.5); res.PenValue = math.floor(pen + 0.5)
	if pen >= eff then
		res.Outcome = "Pen"
		res.Damage = gun.Dmg * (0.85 + math.random() * 0.3) * (res.Weak and 1.35 or 1) * openMul
	else
		res.Outcome = "NoPen"
		-- big HE shells still shake the crew up
		res.Damage = (gun.HE or 0) >= 1 and math.max(0, gun.HE * 28 - mm * 0.3) * 0.35 or 0
		-- ...and on an open-topped vehicle the burst sprays over the armour into the fighting compartment
		if openTop and heBurst then
			res.Damage = math.max(res.Damage, (gun.HE or 1) * 28 * 0.6 * (0.85 + math.random() * 0.3))
			res.OpenTopBlast = true
		end
	end
	return res
end

-- ---------- the player's gunsight: what would this shot do? ----------
-- The same plate / angle / slope maths as Resolve, without the dice: the chance this round gets through the
-- exact spot under the crosshair, the plate, its angle, what it's worth there and what the round has left.
function Armor.Predict(u, part, pos, dir, gun, dist)
	local data = u.ArmourData
	if not data then return { P = 1, Plate = "hull", Eff = 0, Angle = 0, Pen = penAt(gun, dist), Mm = 0 } end
	dir = dir.Unit
	local f, n, onTurret = locate(u, part, pos)
	local ld = f:VectorToObjectSpace(dir).Unit
	local face = pickFace(n, ld)
	local ln
	if part and part:IsA("BasePart") then
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { part }
		local cq = part.CanQuery; part.CanQuery = true
		local h = workspace:Raycast(pos - dir * 0.4, dir * 0.8, rp)
		part.CanQuery = cq
		if h then ln = f:VectorToObjectSpace(h.Normal) end
	end
	if ln then face = faceFromNormal(ln, ld) or face end
	if face == "Top" and not onTurret and part and (part.Name == "Track" or part.Name:lower():find("wheel")) then
		face = (ld.X > 0) and "Left" or "Right"
	end
	local plateId, plate
	if onTurret then plateId, plate = turretPlate(data.Turret, face, n) else plateId, plate = hullPlate(data.Hull, face, n, ln) end
	local mm, slope = plate[1], plate[2] or 0
	if (face == "Left" or face == "Right") and u.SideBonus and mm > 0 then mm += u.SideBonus end
	if face == "Top" then slope = 90 end
	local localN = (face == "Top") and Vector3.yAxis or normalFor(face, slope)
	local deg = math.deg(math.acos(math.clamp(-ld:Dot(localN), 0, 1)))
	local pen = penAt(gun, dist)
	local res = { Plate = PLATE_NAME[plateId] or plateId, Angle = deg, Mm = mm, Pen = math.floor(pen + 0.5), Weak = plate.Weak == true, Turret = onTurret }
	if mm <= 0 then res.P = 1; res.Eff = 0 return res end
	local overmatch = gun.Cal >= mm * 3 and not gun.HEShell
	local eff = effective(mm, deg, gun.HEAT, overmatch, gun.Cal, gun)
	res.Eff = math.floor(eff + 0.5)
	-- the round's own spread is +-7 %: the odds it beats the plate, then the odds it doesn't glance off
	local p = math.clamp((pen * 1.07 - eff) / (pen * 0.14), 0, 1)
	res.Rico = riccoChance(deg, gun.Cal, mm, gun.HEAT, gun.RicoShift)
	res.P = p * (1 - res.Rico)
	return res
end

-- ---------- gunner aim: weak spots ----------
-- normalised centre, plate key, rough radius (fraction of hull size) of each aimable spot
local function spots(u)
	local h, t = u.ArmourData.Hull, u.ArmourData.Turret
	local ds = (h.DriverSide or 0) * 0.45
	local list = {
		{ Hull = true, Face = "Front", N = Vector3.new(0, 0.72, -0.92), R = 0.28 },
		{ Hull = true, Face = "Front", N = Vector3.new(0, 0.28, -0.97), R = 0.22 },
		{ Hull = true, Face = "Left", N = Vector3.new(-0.98, 0.68, 0), R = 0.3 },
		{ Hull = true, Face = "Right", N = Vector3.new(0.98, 0.68, 0), R = 0.3 },
		{ Hull = true, Face = "Left", N = Vector3.new(-0.98, 0.3, 0.1), R = 0.25 },
		{ Hull = true, Face = "Right", N = Vector3.new(0.98, 0.3, 0.1), R = 0.25 },
		{ Hull = true, Face = "Rear", N = Vector3.new(0, 0.6, 0.97), R = 0.25 },
	}
	if h.Driver then table.insert(list, { Hull = true, Face = "Front", N = Vector3.new(ds, 0.74, -0.9), R = 0.16 }) end
	if h.Visor then table.insert(list, { Hull = true, Face = "Front", N = Vector3.new(ds, 0.8, -0.9), R = 0.07 }) end
	if h.Glacis then table.insert(list, { Hull = true, Face = "Front", N = Vector3.new(0, 0.55, -0.95), R = 0.2 }) end
	if t and u.TurretBox then
		table.insert(list, { Hull = false, Face = "Front", N = Vector3.new(0.6, 0.5, -0.95), R = 0.2 })
		table.insert(list, { Hull = false, Face = "Front", N = Vector3.new(0, 0.5, -1), R = 0.14 })
		table.insert(list, { Hull = false, Face = "Left", N = Vector3.new(-0.95, 0.5, 0), R = 0.25 })
		table.insert(list, { Hull = false, Face = "Right", N = Vector3.new(0.95, 0.5, 0), R = 0.25 })
		table.insert(list, { Hull = false, Face = "Rear", N = Vector3.new(0, 0.5, 0.95), R = 0.22 })
	end
	return list
end
-- spread = shooter's dispersion in degrees; returns sorted list { Pos, Score, Plate, PPen }
function Armor.AimPoints(u, from, gun, dist, spread)
	if not u.ArmourData then return {} end
	local out = {}
	local hf, tf = hullCF(u), turretCF(u)
	local HS = u.HullSize
	local sigma = math.max(0.05, dist * math.tan(math.rad(spread or 0.35)))
	local pen = penAt(gun, dist)
	for _, s in spots(u) do
		local f, wp, size
		if s.Hull then
			f = hf
			local B = u.HullBox
			if B then
				wp = hf:PointToWorldSpace(Vector3.new(B.C.X + s.N.X * B.S.X / 2, B.Lo.Y + s.N.Y * B.S.Y, B.C.Z + s.N.Z * B.S.Z / 2))
				size = s.R * math.min(B.S.X, B.S.Y) * 1.2
			else
				wp = hf:PointToWorldSpace(Vector3.new(s.N.X * HS.X / 2, s.N.Y * HS.Y, s.N.Z * HS.Z / 2))
				size = s.R * math.min(HS.X, HS.Y) * 1.2
			end
		else
			f = tf
			local S, Cc = u.TurretBox.S, u.TurretBox.C
			wp = tf:PointToWorldSpace(Cc + Vector3.new(s.N.X * S.X / 2, (s.N.Y - 0.5) * S.Y, s.N.Z * S.Z / 2))
			size = s.R * math.min(S.X, S.Y) * 1.3
		end
		local ld = f:VectorToObjectSpace((wp - from).Unit)
		local faceN = FACES[1].N
		for _, fc in FACES do if fc.F == s.Face then faceN = fc.N end end
		if -ld:Dot(faceN) > 0.12 then
			local plateId, plate
			if s.Hull then plateId, plate = hullPlate(u.ArmourData.Hull, s.Face, s.N) else plateId, plate = turretPlate(u.ArmourData.Turret, s.Face, s.N) end
			local mm, slope = plate[1], plate[2] or 0
			local cosT = math.clamp(-ld:Dot(normalFor(s.Face, slope)), 0, 1)
			local deg = math.deg(math.acos(cosT))
			local eff = mm <= 0 and 0 or effective(mm, deg, gun.HEAT, gun.Cal >= mm * 3, gun.Cal, gun)
			local pPen = eff <= 0 and 1 or math.clamp((pen - eff) / (pen * 0.14) + 0.5, 0, 1)
			pPen *= 1 - riccoChance(deg, gun.Cal, mm, gun.HEAT, gun.RicoShift)
			local pHit = 1 - math.exp(-(size * size) / (2 * sigma * sigma))
			local score = pHit * pPen * (plate.Weak and 1.25 or 1)
			table.insert(out, { Pos = wp, Score = score, Plate = PLATE_NAME[plateId] or plateId, PPen = pPen, PHit = pHit, Weak = plate.Weak == true })
		end
	end
	table.sort(out, function(a, b) return a.Score > b.Score end)
	return out
end
return Armor
