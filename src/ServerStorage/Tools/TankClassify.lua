--[[
	TankClassify — works out which parts of an imported tank model are the turret and the gun, from the
	actual geometry (top-down ray grid), so TankAdapter can rig models whose parts are just "MeshPart".
	C.Classify(model, opts) -> spec { Forward, TurretBase, Turret = {}, Barrel, Gun = {}, Report }
	  opts.Turretless = true  -> casemate vehicle (StuG, M3 GMC): "turret" = the gun and its mount only
	  opts.Exclude = {parts}  -> parts never to treat as turret/gun (antenna, crew, ...)
]]
local C = {}
local function partsOf(m) local t = {} for _, p in m:GetDescendants() do if p:IsA("BasePart") then table.insert(t, p) end end return t end

function C.Classify(model: Model, opts)
	opts = opts or {}
	local cf, size = model:GetBoundingBox()
	-- model frame: Z = long axis (along), X = across, Y = up; origin at bbox centre, bottom at -size.Y/2
	local alongZ = size.Z >= size.X
	local frame = alongZ and CFrame.new(cf.Position) or CFrame.new(cf.Position) * CFrame.Angles(0, math.pi / 2, 0)
	local L = math.max(size.X, size.Z); local W = math.min(size.X, size.Z); local H = size.Y
	local bottom = -H / 2
	local exclude = {}
	for _, p in opts.Exclude or {} do exclude[p] = true end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	local list = {}
	for _, p in partsOf(model) do if not exclude[p] and p.Transparency < 0.95 then table.insert(list, p) end end
	rp.FilterDescendantsInstances = list
	-- top-down height map
	local step = math.max(L, W) / 70
	local hits = {}   -- {x, z, h, part}
	for x = -W / 2, W / 2, step do
		for z = -L / 2, L / 2, step do
			local o = frame:PointToWorldSpace(Vector3.new(x, H / 2 + 2, z))
			local r = workspace:Raycast(o, Vector3.new(0, -(H + 4), 0), rp)
			if r then
				local lp = frame:PointToObjectSpace(r.Position)
				table.insert(hits, { x = x, z = z, h = lp.Y - bottom, part = r.Instance })
			end
		end
	end
	-- deck height = typical top surface over the hull footprint (median of hits)
	local hs = {}
	for _, h in hits do table.insert(hs, h.h) end
	table.sort(hs)
	local deck = hs[math.floor(#hs * 0.5) + 1] or H * 0.4
	local report = { string.format("L %.2f W %.2f H %.2f deck %.2f hits %d", L, W, H, deck, #hits) }

	-- turret shell: the part owning most hits clearly above the deck, near the centre line
	local turret, tb = {}, nil
	local tcx, tcz, tR = 0, 0, 0
	if not opts.Turretless then
		local score = {}
		for _, h in hits do
			if h.h > deck + H * 0.12 and math.abs(h.x) < W * 0.42 then score[h.part] = (score[h.part] or 0) + 1 end
		end
		local best, bs = nil, 0
		for p, s in score do if s > bs then best, bs = p, s end end
		tb = best
		if tb then
			-- turret footprint from that part's hits
			local n, sx, sz = 0, 0, 0
			for _, h in hits do if h.part == tb then n += 1; sx += h.x; sz += h.z end end
			tcx, tcz = sx / n, sz / n
			for _, h in hits do if h.part == tb then tR = math.max(tR, math.sqrt((h.x - tcx) ^ 2 + (h.z - tcz) ^ 2)) end end
			table.insert(report, string.format("turret %s hits %d centre (%.2f, %.2f) r %.2f", tb:GetFullName():sub(-40), bs, tcx, tcz, tR))
		end
	end

	-- gun: thin strip of hits along the centre line outside the turret footprint (or, turretless, the most
	-- forward thin centre-line part above the deck); its side gives the front
	local gunScore, gunFront = {}, {}
	for _, h in hits do
		local dz = h.z - tcz
		local outside
		if opts.Front then
			-- known front: anything on the centre line ahead of the turret's middle (short guns sit inside the footprint)
			outside = dz * opts.Front > (tb and tR * 0.45 or -math.huge) and (tb or dz * opts.Front > -L * 0.1)
		else
			outside = tb and math.sqrt((h.x - tcx) ^ 2 + dz ^ 2) > tR * 0.92 or (not tb)
		end
		if outside and math.abs(h.x - tcx) < W * 0.09 and h.h > deck - H * 0.05 and h.part ~= tb then
			local p = h.part
			local s = p.Size
			local thin = math.min(s.X, s.Y, s.Z) < W * 0.22
			if thin then
				gunScore[p] = (gunScore[p] or 0) + 1
				gunFront[p] = (gunFront[p] or 0) + (dz < 0 and -1 or 1)
			end
		end
	end
	local barrel, gs = nil, 0
	for p, s in gunScore do
		-- prefer long thin parts that reach far out
		local sz = p.Size
		local len = math.max(sz.X, sz.Y, sz.Z)
		local v = s * (len / math.max(math.min(sz.X, sz.Y, sz.Z), 0.05)) ^ 0.5
		if v > gs then barrel, gs = p, v end
	end
	if opts.Barrel then barrel = opts.Barrel end
	local front = -1   -- -1 = toward frame -Z
	if barrel then
		local bp = frame:PointToObjectSpace(barrel.Position)
		front = (bp.Z - tcz) < 0 and -1 or 1
		table.insert(report, string.format("barrel %s (%.2f along) front %s", barrel:GetFullName():sub(-40), bp.Z, front < 0 and "-" or "+"))
	end
	if opts.Front then front = opts.Front end
	local worldFront = frame:VectorToWorldSpace(Vector3.new(0, 0, front))
	local forward = (math.abs(worldFront.Z) > math.abs(worldFront.X)) and (worldFront.Z < 0 and "-Z" or "+Z") or (worldFront.X < 0 and "-X" or "+X")

	-- gun set: barrel + parts close to the barrel axis in front of the turret centre (mantlet, sleeve)
	local gun = {}
	if barrel then
		gun[barrel] = true
		local s = barrel.Size
		local ax = (s.X >= s.Y and s.X >= s.Z) and barrel.CFrame.RightVector or (s.Y >= s.Z and barrel.CFrame.UpVector or barrel.CFrame.LookVector)
		local bpos = barrel.Position
		for _, p in list do
			if p ~= tb and p ~= barrel then
				local rel = p.Position - bpos
				local perp = (rel - ax * rel:Dot(ax)).Magnitude
				local ps = p.Size
				local lp = frame:PointToObjectSpace(p.Position)
				local ahead = (lp.Z - tcz) * front > tR * 0.35
				if perp < W * 0.11 and ahead and math.max(ps.X, ps.Y, ps.Z) < L * 0.45 and lp.Y - bottom > deck - H * 0.1 then gun[p] = true end
			end
		end
	end
	-- turret set: shell + everything sitting on it inside its footprint
	if tb then
		turret[tb] = true
		local tbVol = tb.Size.X * tb.Size.Y * tb.Size.Z
		for _, p in list do
			if not gun[p] and p ~= tb then
				local lp = frame:PointToObjectSpace(p.Position)
				local d = math.sqrt((lp.X - tcx) ^ 2 + (lp.Z - tcz) ^ 2)
				local ps = p.Size
				local small = ps.X * ps.Y * ps.Z < tbVol * 0.9
				if d < tR * 1.02 and lp.Y - bottom > deck - H * 0.02 and small then turret[p] = true end
			end
		end
	end
	if opts.Turretless and barrel then
		-- mount = biggest gun-set part that isn't the barrel (mantlet / shield); falls back to the barrel
		local mount, mv = barrel, 0
		for p in gun do if p ~= barrel then local v = p.Size.X * p.Size.Y * p.Size.Z; if v > mv then mount, mv = p, v end end end
		tb = mount
		for p in gun do turret[p] = true end
		gun = { [barrel] = true }
		if mount ~= barrel then turret[mount] = true end
	end
	local tList, gList = {}, {}
	for p in turret do table.insert(tList, p) end
	for p in gun do table.insert(gList, p) end
	table.insert(report, string.format("turret parts %d gun parts %d forward %s", #tList, #gList, forward))
	return { Forward = forward, TurretBase = tb, Turret = tList, Barrel = barrel, Gun = gList, Report = table.concat(report, "\n"), TurretCentre = Vector3.new(tcx, 0, tcz), TurretRadius = tR }
end
return C
