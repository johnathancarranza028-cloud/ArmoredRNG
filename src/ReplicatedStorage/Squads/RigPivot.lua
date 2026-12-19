--[[
	RigPivot - where a gun swings, one rule for every script that turns one (17 Dec 2026).

	A casemate gun (catalog Casemate <= 60: assault guns, tank destroyers, SP guns, towed guns) traverses a few
	degrees about its mount in the front plate - the trunnion - not about a turret ring. Templates and previews still
	carry Turret.RingCentre on many of them, and on some it is far off (StuG G: mirrored onto the engine deck).

	The pivot: the point on the bore line level with the trunnion marker (Turret.Gun.Mantlet), where the bore line
	runs through Turret.Gun.Barrel along its longest side - or, when Barrel isn't elongated (a box mantlet or a
	breech block: its "longest side" could be across the gun), through the longest `GunTube*` part (not GunTube2).

	Used by SessionKit.TankRig (battle rig), Combat.TankRig (test tools), Combat.Interior (the turret-ring box of
	the damage model) and LegendaryCutscenes (film rigs), so battle, films and the damage model agree.

	RP.IsCasemate(id) -> bool
	RP.Trunnion(gun) -> world Vector3 | nil          (gun = a Turret.Gun model with Barrel and Mantlet)
	RP.BoreAxis(gun, rootCF?) -> world unit Vector3 | nil   (forward out of the hull when rootCF is given)
	RP.CasemateLocal(model, rootCF, id?) -> Vector3 | nil   root-local, Y = 0 (the same form as Turret.RingCentre);
	                                                          nil for a turreted vehicle or a gun without markers
]]
local C = require(script.Parent:WaitForChild("TankCatalog"))
local RP = {}
RP.MAX_ARC = 60     -- (the PaK 38/40 32.5, the 57 mm M1 45; the Flak 88's 180 is a turret)

function RP.IsCasemate(id)
	local s = C.Tanks[id or ""]
	return s ~= nil and s.Casemate ~= nil and s.Casemate <= RP.MAX_ARC
end

local function aspect(q)
	local s = q.Size
	local t = { s.X, s.Y, s.Z }
	table.sort(t)
	return t[3] / math.max(t[2], 0.01)
end
local function axisOf(q)
	local s = q.Size
	return (s.X >= s.Y and s.X >= s.Z) and q.CFrame.RightVector or (s.Y >= s.Z and q.CFrame.UpVector or q.CFrame.LookVector)
end
-- the part whose long axis is the bore
function RP.BorePart(gun)
	local b = gun:FindFirstChild("Barrel")
	if not (b and b:IsA("BasePart")) then return nil end
	if aspect(b) >= 2.2 then return b end
	local best, ba = b, 0
	for _, q in gun:GetDescendants() do
		if q:IsA("BasePart") and q.Transparency < 0.95 and q.Name:match("^GunTube") and not q.Name:match("^GunTube2") then
			local a = aspect(q)
			if a >= 2.2 and a > ba then best, ba = q, a end
		end
	end
	return best
end

-- the bore's direction (unit, world), pointing out of the muzzle end when a root frame is given
function RP.BoreAxis(gun, rootCF)
	local bp = gun and RP.BorePart(gun)
	if not bp then return nil end
	local d = axisOf(bp)
	if rootCF and rootCF:VectorToObjectSpace(d).Z > 0 then d = -d end
	return d
end

function RP.Trunnion(gun)
	local mt = gun and gun:FindFirstChild("Mantlet")
	local bp = gun and RP.BorePart(gun)
	if not (mt and mt:IsA("BasePart") and bp) then return nil end
	local d = axisOf(bp)
	local on = bp.Position + d * (mt.Position - bp.Position):Dot(d)
	return Vector3.new(on.X, mt.Position.Y, on.Z)
end

function RP.CasemateLocal(m, rootCF, id)
	id = id or m:GetAttribute("TankId")
	if not RP.IsCasemate(id) then return nil end
	local tur = m:FindFirstChild("Turret")
	local p = RP.Trunnion(tur and tur:FindFirstChild("Gun"))
	if not p then return nil end
	local l = rootCF:PointToObjectSpace(p)
	return Vector3.new(l.X, 0, l.Z)
end

return RP
