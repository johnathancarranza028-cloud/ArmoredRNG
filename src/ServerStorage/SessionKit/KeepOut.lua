local Kit = require(script.Parent.Kit)
--[[
	KeepOut — the ground our self-driving tanks leave alone: our own dug-in guns and their crews.
	(Support-drive fix, 6 Dec 2026.)

	Before this, AA guns, MG nests and towed AT guns were invisible to every driver: skipped as hulls
	(Spec.Static), their parts in the session's U collision group (which the drivers' ray casts use), the pit
	sandbags CanQuery off. Support tanks (EnemyArmor) and the platoon (SquadServer) drove straight through the
	pits and the crews. The player's own driven tank is never held back (no invisible walls).

	K.Add(key, pos, radius, opts) -> entry    opts.Crew = true: slow to walking pace near it; opts.Model:
	                                          dropped when that model leaves the workspace
	K.Remove(key)
	K.List()                                  key -> { Pos, R, Crew, Hull }
	K.Inside(p, margin) -> entry?             p is within an entry's radius + margin
	K.SegmentHits(a, b, halfWidth) -> entry?  a straight drive a -> b, a hull halfWidth wide, ENTERS one
	                                          (a leg that starts inside one - driving out - is allowed)
	K.Blocks(np, pos, yaw, half, r) -> entry? a hull (two circles `half` from its centre along it, radius r)
	                                          moving from pos to np gets deeper into one
	K.SlowCap(p) -> number?                   walking pace (K.WALK) within K.SLOW_R of a crew or one of our men
	K.Smooth(pts, clear, keepLast) -> pts      a route's waypoints pushed out to `clear` past every pit edge
	K.Label                                   the path-finder cost label: put it in every Costs table

	Each entry places one invisible, non-colliding box with a PathfindingModifier labelled K.Label, so routes go
	round it (the callers' Costs give the price). The box is CanQuery on in the NoGoVolume collision group, like
	the maps' TankNoGo volumes: with CanQuery off the path-finder ignored the label. One folder per session (workspace.KeepOut_<UserId>).
]]
local Battle = require(script.Parent.Battle)

local K = {}
K.Label = "KeepOut_" .. Kit.UserId
K.WALK = 3.2            -- studs/s: a man's walking pace (support tanks past crews and infantry)
K.SLOW_R = 15

local entries = {}
local folder

local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function getFolder()
	if folder and folder.Parent then return folder end
	folder = Instance.new("Folder"); folder.Name = "KeepOut_" .. Kit.UserId; folder.Parent = workspace
	return folder
end

function K.Remove(key)
	local e = entries[key]
	if not e then return end
	entries[key] = nil
	if e.Part then e.Part:Destroy() end
	if e.Conn then e.Conn:Disconnect() end
end

function K.Add(key, pos, radius, opts)
	K.Remove(key)
	opts = opts or {}
	local e = { Pos = pos, R = radius, Crew = opts.Crew == true }
	-- (what SquadServer's detour code is told it bumped into)
	e.Hull = { Pos = pos, Yaw = 0, Speed = 0, Destroyed = true, StaticHull = true, KeepOut = true, Index = math.huge }
	local p = Instance.new("Part")
	-- (set up like the maps' TankNoGo volumes: the path-finder ignores a modifier label on a CanQuery-off part, so
	-- it stays queryable, but in the NoGoVolume group, which collides with nothing, so no shot or ray ever hits it)
	p.Name = "KeepOut"; p.Anchored = true; p.CanCollide = false; p.CanQuery = true; p.CanTouch = false
	p.CollisionGroup = "NoGoVolume"
	p.Transparency = 1; p.CastShadow = false; p.Locked = true
	-- (a round pit, not a square box: the corners of a box narrowed the gap between two guns by ~2 studs each)
	p.Shape = Enum.PartType.Cylinder
	p.Size = Vector3.new(10, radius * 2, radius * 2)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	local pm = Instance.new("PathfindingModifier"); pm.Label = K.Label; pm.Parent = p
	p.Parent = getFolder()
	e.Part = p
	if opts.Model then
		local m = opts.Model
		e.Conn = m.AncestryChanged:Connect(function()
			if not m:IsDescendantOf(workspace) then K.Remove(key) end
		end)
	end
	entries[key] = e
	return e
end

function K.List() return entries end

function K.Inside(p, margin)
	margin = margin or 0
	for _, e in entries do
		if flat(p - e.Pos).Magnitude < e.R + margin then return e end
	end
	return nil
end

local function segDist(a, b, c)
	local ab, ac = flat(b - a), flat(c - a)
	local L2 = ab:Dot(ab)
	if L2 < 1e-6 then return ac.Magnitude end
	local t = math.clamp(ac:Dot(ab) / L2, 0, 1)
	return (ac - ab * t).Magnitude
end

function K.SegmentHits(a, b, halfWidth)
	halfWidth = halfWidth or 2.5
	for _, e in entries do
		local lim = e.R + halfWidth
		if flat(a - e.Pos).Magnitude >= lim and segDist(a, b, e.Pos) < lim then return e end
	end
	return nil
end

function K.Blocks(np, pos, yaw, half, r)
	if next(entries) == nil then return nil end
	local f = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) * half
	for _, e in entries do
		local lim = e.R + r
		local dn = math.min(flat(np + f - e.Pos).Magnitude, flat(np - f - e.Pos).Magnitude)
		if dn < lim then
			local d0 = math.min(flat(pos + f - e.Pos).Magnitude, flat(pos - f - e.Pos).Magnitude)
			if dn < d0 - 1e-3 then return e end
		end
	end
	return nil
end

-- a route's waypoints moved out to `clear` studs past every pit edge (the path-finder's own clearance is for
-- walls only: a cost region it is allowed to graze, so a route past a pit hugged its edge and the hull, two
-- studs wider, was stopped there for good). Legs that still pass too close get a pushed-out midpoint.
local function push(p, clear)
	for _ = 1, 3 do
		local moved = false
		for _, e in entries do
			local d = flat(p - e.Pos)
			local lim = e.R + clear
			if d.Magnitude < lim then
				local dir = d.Magnitude > 0.05 and d.Unit or Vector3.new(1, 0, 0)
				local q = e.Pos + dir * lim
				p = Vector3.new(q.X, p.Y, q.Z); moved = true
			end
		end
		if not moved then break end
	end
	return p
end
function K.Smooth(pts, clear, keepLast)
	if next(entries) == nil or not pts then return pts end
	local out = {}
	for i, p in pts do
		local q = (keepLast and i == #pts) and p or push(p, clear)
		local prev = out[#out]
		if prev then
			for _, e in entries do
				if segDist(prev, q, e.Pos) < e.R + clear - 0.3 then
					table.insert(out, push((prev + q) / 2, clear)); break
				end
			end
		end
		table.insert(out, q)
	end
	return out
end

function K.SlowCap(p)
	for _, e in entries do
		if e.Crew and flat(p - e.Pos).Magnitude < e.R + K.SLOW_R then return K.WALK end
	end
	-- (our own infantry: the Infantry call-in, the Advance event's men)
	for f in Battle.Allies or {} do
		if not f.Dead and f.Root and f.Root.Parent and flat(p - f.Root.Position).Magnitude < K.SLOW_R then return K.WALK end
	end
	return nil
end

return K
