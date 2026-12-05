--[[
	RuinDress - turns the plain brick-box ruins into shelled-out city blocks, and battle-damages the intact ones.
	Everything new that sits OUTSIDE a building's footprint is CanCollide/CanQuery/CanTouch = false, so the
	tank nav-mesh, LOS rays and hull checks see exactly what they saw before. Solid parts are overlap-checked
	against the building and dropped if they would intersect anything.
	R.Shell(model, area)   rebuild a plain "Ruin_n" (Wall + Rubble parts)
	R.Damage(model, area, heavy)  scorch/hole/shatter an architect building in place
]]
local R = {}

local TEX = {
	soot = "rbxassetid://115814906376484", shellhole = "rbxassetid://123886193677037",
	scorch = "rbxassetid://137086264274453", crater = "rbxassetid://121468909269492",
	pocks = "rbxassetid://70845709374117", charwood = "rbxassetid://83211174730494",
}
R.TEX = TEX

local BRICK = Color3.fromRGB(150, 110, 92)
local BRICKS = { Color3.fromRGB(126, 81, 66), Color3.fromRGB(116, 74, 60), Color3.fromRGB(134, 89, 72), Color3.fromRGB(106, 68, 56) }
local CONCRETE = Color3.fromRGB(128, 124, 116)
local DUST = Color3.fromRGB(122, 100, 86)
local STUCCO = { Color3.fromRGB(196, 182, 156), Color3.fromRGB(184, 172, 150), Color3.fromRGB(176, 160, 132) }
local WALLPAPER = { Color3.fromRGB(122, 118, 92), Color3.fromRGB(138, 112, 82), Color3.fromRGB(110, 100, 86), Color3.fromRGB(128, 96, 84) }
local CHAR = Color3.fromRGB(40, 34, 30)
local STOREY = 3.4
R.BRICKS = BRICKS; R.CONCRETE = CONCRETE; R.DUST = DUST; R.CHAR = CHAR

local function ghost(p)
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
end

local function mk(cls, parent, size, cf, color, mat, var)
	local p = Instance.new(cls)
	p.Anchored = true
	p.Size = size; p.CFrame = cf
	p.Color = color or BRICK
	p.Material = mat or Enum.Material.Brick
	if var then p.MaterialVariant = var end
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function guard(p, model, extra)
	local op = OverlapParams.new()
	op.FilterType = Enum.RaycastFilterType.Include
	local inc = { model }
	if extra then for _, e in extra do table.insert(inc, e) end end
	op.FilterDescendantsInstances = inc
	local s = p.Size
	p.Size = Vector3.new(math.max(s.X - 0.06, 0.02), math.max(s.Y - 0.06, 0.02), math.max(s.Z - 0.06, 0.02))
	local hits = workspace:GetPartsInPart(p, op)
	p.Size = s
	for _, h in hits do
		if h ~= p and h.Transparency < 1 then p:Destroy() return nil end
	end
	return p
end

local function card(parent, pos, normal, w, h, tex, transp, color, z)
	local p = Instance.new("Part")
	p.Anchored = true; ghost(p); p.CastShadow = false
	p.Transparency = 0.985; p.Size = Vector3.new(w, h, 0.05)
	p.CFrame = CFrame.lookAt(pos, pos + normal)
	p.Name = "Grime"
	local d = Instance.new("Decal"); d.Texture = tex; d.Face = Enum.NormalId.Front
	d.Transparency = transp or 0; if color then d.Color3 = color end
	d.ZIndex = z or 1
	d.Parent = p
	p.Parent = parent
	return p
end
local function flatCard(parent, pos, w, d, tex, transp, rot)
	local p = Instance.new("Part")
	p.Anchored = true; ghost(p); p.CastShadow = false
	p.Transparency = 1; p.Size = Vector3.new(w, 0.05, d)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(0, rot or 0, 0)
	p.Name = "Scorch"
	local dc = Instance.new("Decal"); dc.Texture = tex; dc.Face = Enum.NormalId.Top; dc.Transparency = transp or 0
	dc.Parent = p
	p.Parent = parent
	return p
end
R.card = card; R.flatCard = flatCard; R.mk = mk; R.ghost = ghost; R.guard = guard

local function rayDown(pos, include, len)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = include
	return workspace:Raycast(pos, Vector3.new(0, -(len or 40), 0), rp)
end
R.rayDown = rayDown

local function scatter(parent, rng, centre, rx, rz, n, include, uAxis, nAxis)
	uAxis = uAxis or Vector3.xAxis; nAxis = nAxis or Vector3.zAxis
	for i = 1, n do
		local q = centre + uAxis * rng:NextNumber(-rx, rx) + nAxis * rng:NextNumber(-rz, rz)
		local hit = rayDown(q + Vector3.new(0, 20, 0), include, 40)
		if hit then
			local conc = rng:NextNumber() < 0.3
			local sz = conc and Vector3.new(rng:NextNumber(0.5, 1.3), rng:NextNumber(0.15, 0.3), rng:NextNumber(0.4, 1.0))
				or Vector3.new(rng:NextNumber(0.35, 0.8), rng:NextNumber(0.2, 0.4), rng:NextNumber(0.25, 0.55))
			local p = mk("Part", parent, sz, CFrame.new(hit.Position + Vector3.new(0, sz.Y / 2, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0),
				conc and CONCRETE or BRICKS[rng:NextInteger(1, #BRICKS)], conc and Enum.Material.Concrete or Enum.Material.Brick, conc and "AR_OldConcrete" or "")
			p.Name = "Chunk"; ghost(p)
		end
	end
end
R.scatter = scatter

local function wallFrame(w, centre)
	local s, c = w.Size, w.Position
	local alongX = s.X >= s.Z
	local u = alongX and Vector3.xAxis or Vector3.zAxis
	local L = alongX and s.X or s.Z
	local t = alongX and s.Z or s.X
	local n = alongX and Vector3.zAxis or Vector3.xAxis
	if (c - centre):Dot(n) < 0 then n = -n end
	local y0 = c.Y - s.Y / 2
	return { u = u, n = n, L = L, t = t, H = s.Y, y0 = y0, o = Vector3.new(c.X, y0, c.Z) }
end

local function partAt(parent, F, ua, ub, ya, yb, color, mat, var, name)
	local len, h = ub - ua, yb - ya
	if len < 0.05 or h < 0.05 then return nil end
	local pos = F.o + F.u * ((ua + ub) / 2) + Vector3.new(0, (ya + yb) / 2, 0)
	local p = mk("Part", parent, Vector3.new(len, h, F.t), CFrame.fromMatrix(pos, F.u, Vector3.yAxis), color, mat, var)
	p.Name = name or "Wall"
	return p
end

function R.Shell(m, area)
	if m:GetAttribute("RuinDressed") then return 0 end
	local rng = Random.new(#m.Name * 7919 + (tonumber(m.Name:match("%d+")) or 0) * 104729)
	local cf, size = m:GetBoundingBox()
	local centre = cf.Position
	local walls, rubble = {}, {}
	for _, c in m:GetChildren() do
		if c:IsA("BasePart") and c.Name == "Wall" then table.insert(walls, c) end
		if c:IsA("BasePart") and c.Name == "Rubble" then table.insert(rubble, c) end
	end
	if #walls == 0 then return 0 end
	local shell = Instance.new("Model"); shell.Name = "Shell"; shell.Parent = m
	local dress = Instance.new("Model"); dress.Name = "Damage"; dress.Parent = m
	local made = 0
	local ground = { area:FindFirstChild("Ground"), workspace.Terrain }

	local breachWall = rng:NextInteger(1, #walls)
	local frames = {}
	for i, w in walls do
		local F = wallFrame(w, centre)
		frames[i] = F
		local half = F.L / 2
		local nwin = math.max(0, math.floor((F.L - 0.8) / 2.4))
		local pitch = nwin > 0 and F.L / nwin or F.L
		local cols = {}
		local x = -half
		for k = 1, nwin do
			local cx = -half + pitch * (k - 0.5)
			local wa, wb = cx - 0.55, cx + 0.55
			if wa > x + 0.05 then table.insert(cols, { x, wa, false }) end
			table.insert(cols, { wa, wb, true })
			x = wb
		end
		if x < half - 0.02 then table.insert(cols, { x, half, false }) end
		local base = F.H
		local h = base * rng:NextNumber(0.75, 1.05)
		local isBreach = (i == breachWall) and #cols >= 3
		local bA = isBreach and rng:NextInteger(2, math.max(2, #cols - 1)) or -1
		for k, col in cols do
			h += rng:NextNumber(-1.8, 1.6)
			local lo = math.min(math.max(2.9, base * 0.4), base)
			local top = math.clamp(h, lo, base + 1.2)
			if k == 1 or k == #cols then top = math.max(top, base * rng:NextNumber(0.85, 1.05)) end
			if isBreach and math.abs(k - bA) <= 1 then top = rng:NextNumber(2.9, 3.6) end
			col.top = top
			h = top
		end
		local wallColor = BRICKS[rng:NextInteger(1, #BRICKS)]
		local stuccoed = rng:NextNumber() < 0.55
		local stuccoCol = STUCCO[rng:NextInteger(1, #STUCCO)]
		local doorCol = rng:NextNumber() < 0.5 and math.ceil(#cols / 2) or -1
		for k, col in cols do
			local ua, ub, isWin, top = col[1], col[2], col[3], col.top
			local pieces = {}
			if isWin then
				local y, s = 0, 0
				while true do
					local hb, ht = s * STOREY + 1.07, s * STOREY + 2.87
					if s == 0 and k == doorCol then hb = 0; ht = 2.6 end
					if hb >= top then table.insert(pieces, { y, top, "b" }) break end
					if hb > y + 0.01 then table.insert(pieces, { y, hb, "b" }) end
					if ht >= top - 0.05 then break end
					local lt = math.min(ht + 0.28, top)
					table.insert(pieces, { ht, lt, "c" })
					y = lt; s += 1
					if y >= top - 0.01 then break end
				end
			else
				table.insert(pieces, { 0, top, "b" })
			end
			for _, pc in pieces do
				local conc = pc[3] == "c"
				local p = partAt(shell, F, ua, ub, pc[1], pc[2], conc and CONCRETE or wallColor, conc and Enum.Material.Concrete or Enum.Material.Brick, conc and "AR_OldConcrete" or "")
				if p then made += 1 end
			end
			local st = 0; for _, pc in pieces do st = math.max(st, pc[2]) end
			if st >= top - 0.01 and rng:NextNumber() < 0.7 then
				local ch = rng:NextNumber(0.35, 1.0)
				local dir = rng:NextNumber() < 0.5 and F.u or -F.u
				local pos = F.o + F.u * ((ua + ub) / 2) + Vector3.new(0, top + ch / 2, 0)
				local X = Vector3.yAxis:Cross(dir)
				local wdg = mk("WedgePart", shell, Vector3.new(F.t, ch, ub - ua), CFrame.fromMatrix(pos, X, Vector3.yAxis, dir), wallColor, Enum.Material.Brick, "")
				wdg.Name = "Broken"
				made += 1
			end
			if stuccoed and top > 1.5 and rng:NextNumber() < 0.6 then
				local pa = rng:NextNumber(0.3, top * 0.5)
				local pb = math.min(top - 0.1, pa + rng:NextNumber(1.0, top * 0.6))
				local ia = ua + (ub - ua) * rng:NextNumber(0, 0.2)
				local ib = ub - (ub - ua) * rng:NextNumber(0, 0.2)
				if not isWin and pb > pa + 0.3 then
					local pos = F.o + F.u * ((ia + ib) / 2) + Vector3.new(0, (pa + pb) / 2, 0) + F.n * (F.t / 2 + 0.04)
					local p = mk("Part", shell, Vector3.new(ib - ia, pb - pa, 0.08), CFrame.fromMatrix(pos, F.u, Vector3.yAxis), stuccoCol, Enum.Material.Plaster, "AR_Stucco1")
					p.Name = "Stucco"; ghost(p); made += 1
				end
			end
			if not isWin and top > STOREY + 1 and rng:NextNumber() < 0.5 then
				local s = rng:NextInteger(1, math.max(1, math.floor(top / STOREY)))
				local ya, yb = s * STOREY - STOREY + 0.4, math.min(top - 0.1, s * STOREY - 0.2)
				if yb > ya + 0.4 then
					local pos = F.o + F.u * ((ua + ub) / 2) + Vector3.new(0, (ya + yb) / 2, 0) - F.n * (F.t / 2 + 0.03)
					local p = mk("Part", shell, Vector3.new((ub - ua) * 0.9, yb - ya, 0.05), CFrame.fromMatrix(pos, F.u, Vector3.yAxis), WALLPAPER[rng:NextInteger(1, #WALLPAPER)], Enum.Material.Fabric)
					p.Name = "Wallpaper"; ghost(p); made += 1
				end
			end
		end
		F.cols = cols
		F.color = wallColor
		w:Destroy()
	end

	for _, F in frames do
		for _, col in F.cols do
			local ua, ub, isWin, top = col[1], col[2], col[3], col.top
			if isWin then
				for s = 0, 4 do
					local ht = s * STOREY + 2.87
					local sh = rng:NextNumber(2.0, 3.0)
					if ht + sh * 0.5 < top and rng:NextNumber() < 0.45 then
						local pos = F.o + F.u * ((ua + ub) / 2) + Vector3.new(0, ht + 0.28 + sh / 2, 0) + F.n * (F.t / 2 + 0.07)
						card(dress, pos, F.n, rng:NextNumber(1.6, 2.2), sh, TEX.soot, rng:NextNumber(0.05, 0.25))
					end
				end
			elseif top > 2.5 and rng:NextNumber() < 0.35 then
				local y = rng:NextNumber(1.2, top - 1)
				local sz = rng:NextNumber(1.6, 2.8)
				card(dress, F.o + F.u * ((ua + ub) / 2) + Vector3.new(0, y, 0) + F.n * (F.t / 2 + 0.09), F.n, sz, sz, TEX.shellhole, 0, nil, 2)
			end
		end
		if rng:NextNumber() < 0.6 then
			local y = rng:NextNumber(1.0, math.min(F.H, 4))
			card(dress, F.o + F.u * rng:NextNumber(-F.L / 3, F.L / 3) + Vector3.new(0, y, 0) + F.n * (F.t / 2 + 0.11), F.n, rng:NextNumber(2.5, 4), rng:NextNumber(2, 3), TEX.pocks, 0.15)
		end
	end

	for _, F in frames do
		for s = 1, 3 do
			local fy = s * STOREY
			local runA, runB
			for _, col in F.cols do
				if col.top > fy + 0.6 then runA = runA or col[1]; runB = col[2] elseif runA then break end
			end
			if runA and runB - runA > 1.6 and rng:NextNumber() < 0.55 then
				local depth = rng:NextNumber(1.0, 2.4)
				local ia = runA + rng:NextNumber(0, 0.6); local ib = runB - rng:NextNumber(0, 0.6)
				local pos = F.o + F.u * ((ia + ib) / 2) + Vector3.new(0, fy - 0.2, 0) - F.n * (F.t / 2 + 0.02 + depth / 2)
				local slab = mk("Part", shell, Vector3.new(ib - ia, 0.35, depth), CFrame.fromMatrix(pos, F.u, Vector3.yAxis), CONCRETE, Enum.Material.Concrete, "AR_OldConcrete2")
				slab.Name = "FloorSlab"
				if guard(slab, m) then
					made += 1
					for r = 1, rng:NextInteger(2, 5) do
						local rx = rng:NextNumber(ia + 0.2, ib - 0.2)
						local base = F.o + F.u * rx + Vector3.new(0, fy - 0.2, 0) - F.n * (F.t / 2 + 0.02 + depth)
						local len = rng:NextNumber(0.6, 1.4)
						local dirv = (-F.n * 1 + Vector3.new(0, rng:NextNumber(-0.9, 0.3), 0) + F.u * rng:NextNumber(-0.3, 0.3)).Unit
						local rb = mk("Part", shell, Vector3.new(0.07, 0.07, len), CFrame.lookAt(base + dirv * (len / 2 + 0.01), base + dirv * len), Color3.fromRGB(80, 58, 44), Enum.Material.CorrodedMetal)
						rb.Name = "Rebar"; ghost(rb); made += 1
					end
				end
			elseif runA and runB - runA > 1 and rng:NextNumber() < 0.6 then
				for j = 1, rng:NextInteger(2, 4) do
					local rx = rng:NextNumber(runA + 0.3, runB - 0.3)
					local len = rng:NextNumber(1.0, 2.6)
					local droop = math.rad(rng:NextNumber(0, 28))
					local root = F.o + F.u * rx + Vector3.new(0, fy - 0.25, 0) - F.n * (F.t / 2 + 0.02)
					local dirv = (-F.n * math.cos(droop) - Vector3.new(0, math.sin(droop), 0)).Unit
					local b = mk("Part", shell, Vector3.new(0.3, 0.3, len), CFrame.lookAt(root + dirv * (len / 2), root + dirv * len), CHAR, Enum.Material.Wood, "AR_Timber2")
					b.Name = "Joist"
					if guard(b, m) then made += 1 end
				end
			end
		end
	end

	for _, rb in rubble do rb.Color = DUST; rb.Material = Enum.Material.Slate; rb.MaterialVariant = "" end
	local incl = { shell }
	for _, rb in rubble do table.insert(incl, rb) end
	scatter(dress, rng, Vector3.new(centre.X, frames[1].y0 + 10, centre.Z), size.X * 0.35, size.Z * 0.35, rng:NextInteger(10, 18), incl)
	for _, F in frames do
		if rng:NextNumber() < 0.45 then
			local wdt = rng:NextNumber(1.6, math.min(4, math.max(1.7, F.L)))
			local hgt = rng:NextNumber(0.35, 0.8)
			local dep = rng:NextNumber(1.0, 1.8)
			local at = rng:NextNumber(-F.L / 2 + wdt / 2, math.max(-F.L / 2 + wdt / 2, F.L / 2 - wdt / 2))
			local pos = F.o + F.u * at + F.n * (F.t / 2 + 0.03 + dep / 2) + Vector3.new(0, hgt / 2, 0)
			local wdg = mk("WedgePart", dress, Vector3.new(wdt, hgt, dep), CFrame.lookAt(pos, pos + F.n), DUST, Enum.Material.Slate)
			wdg.Name = "Spill"; ghost(wdg)
			scatter(dress, rng, F.o + F.u * at + F.n * (F.t / 2 + dep * 0.6) + Vector3.new(0, 10, 0), wdt * 0.6, dep * 0.7, rng:NextInteger(3, 7), { wdg, ground[1], ground[2] }, F.u, F.n)
		end
	end
	local g = rayDown(Vector3.new(centre.X, frames[1].y0 + 10, centre.Z) + frames[1].n * (math.max(size.X, size.Z) / 2 + 2.5), ground)
	if g and rng:NextNumber() < 0.5 then flatCard(dress, g.Position + Vector3.new(0, 0.04, 0), rng:NextNumber(5, 9), rng:NextNumber(5, 9), TEX.scorch, 0.1, rng:NextNumber(0, 6.28)) end

	m:SetAttribute("RuinDressed", true)
	return made
end

function R.Damage(m, area, heavy)
	if m:GetAttribute("RuinDressed") then return 0 end
	local rng = Random.new(#m.Name * 3571 + (tonumber(m.Name:match("%d+")) or 0) * 7727)
	local cf, size = m:GetBoundingBox()
	local centre = cf.Position
	local dress = Instance.new("Model"); dress.Name = "Damage"; dress.Parent = m
	local made = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Window" and d.Material == Enum.Material.Glass then
			local r = rng:NextNumber()
			local out = d.CFrame.LookVector
			if (d.Position + out - centre).Magnitude < (d.Position - out - centre).Magnitude then out = -out end
			out = Vector3.new(out.X, 0, out.Z)
			if out.Magnitude > 0.5 then
				out = out.Unit
				if r < (heavy and 0.75 or 0.55) then
					d.Transparency = 1; d:SetAttribute("Shattered", true)
					if rng:NextNumber() < 0.5 then
						local sh = mk("WedgePart", dress, Vector3.new(0.04, rng:NextNumber(0.3, 0.6), rng:NextNumber(0.25, 0.45)), d.CFrame * CFrame.new(rng:NextNumber(-0.25, 0.25), -d.Size.Y / 2 + 0.25, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(160, 180, 190), Enum.Material.Glass)
						sh.Transparency = 0.45; sh.Name = "Shard"; ghost(sh); made += 1
					end
					if rng:NextNumber() < (heavy and 0.6 or 0.35) then
						card(dress, d.Position + Vector3.new(0, d.Size.Y / 2 + 1.0, 0) + out * 0.42, out, rng:NextNumber(1.6, 2.2), rng:NextNumber(2.0, 2.8), TEX.soot, rng:NextNumber(0.05, 0.3))
						made += 1
					end
				end
			end
		end
	end
	local faces = {
		{ Vector3.xAxis, size.X / 2, Vector3.zAxis, size.Z }, { -Vector3.xAxis, size.X / 2, Vector3.zAxis, size.Z },
		{ Vector3.zAxis, size.Z / 2, Vector3.xAxis, size.X }, { -Vector3.zAxis, size.Z / 2, Vector3.xAxis, size.X },
	}
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { m }
	local yb = cf.Position.Y - size.Y / 2
	for _, f in faces do
		local nrm, half, along, len = f[1], f[2], f[3], f[4]
		local nHits = rng:NextInteger(heavy and 2 or 0, heavy and 4 or 2)
		for k = 1, nHits + 2 do
			local isPock = k > nHits
			local y = yb + rng:NextNumber(1.5, math.max(2, size.Y * (isPock and 0.4 or 0.85)))
			local a = rng:NextNumber(-len / 2 + 1.5, math.max(-len / 2 + 1.5, len / 2 - 1.5))
			local from = Vector3.new(centre.X, y, centre.Z) + along * a + nrm * (half + 3)
			local hit = workspace:Raycast(from, -nrm * 8, rp)
			if hit and hit.Normal:Dot(nrm) > 0.9 and hit.Instance.Transparency < 0.5 and not hit.Instance.Name:find("Window") then
				local sz = isPock and rng:NextNumber(2.5, 3.5) or rng:NextNumber(1.6, 3.0)
				card(dress, hit.Position + nrm * (isPock and 0.05 or 0.07), nrm, sz, sz * (isPock and 0.8 or 1), isPock and TEX.pocks or TEX.shellhole, isPock and 0.15 or 0, nil, isPock and 1 or 2)
				made += 1
				if not isPock then
					scatter(dress, rng, Vector3.new(hit.Position.X, yb + 10, hit.Position.Z) + nrm * 1.2, 0.8, 0.7, rng:NextInteger(2, 4), { area:FindFirstChild("Ground"), workspace.Terrain }, along, nrm)
				end
			end
		end
	end
	if heavy then
		local tops = {}
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "Wall" and d.Material == Enum.Material.Brick then
				local t = d.Position.Y + d.Size.Y / 2
				if t > cf.Position.Y + size.Y / 2 - 1.2 and math.max(d.Size.X, d.Size.Z) > 3 then table.insert(tops, d) end
			end
		end
		for _, w in tops do
			local alongX = w.Size.X >= w.Size.Z
			local u = alongX and Vector3.xAxis or Vector3.zAxis
			local L = alongX and w.Size.X or w.Size.Z
			local th = alongX and w.Size.Z or w.Size.X
			local x = -L / 2
			while x < L / 2 - 0.4 do
				local seg = math.min(rng:NextNumber(0.8, 2.2), L / 2 - x)
				if rng:NextNumber() < 0.55 then
					local ch = rng:NextNumber(0.3, 1.1)
					local dir = rng:NextNumber() < 0.5 and u or -u
					local pos = w.Position + u * (x + seg / 2) + Vector3.new(0, w.Size.Y / 2 + ch / 2, 0)
					local wdg = mk("WedgePart", dress, Vector3.new(th, ch, seg), CFrame.fromMatrix(pos, Vector3.yAxis:Cross(dir), Vector3.yAxis, dir), w.Color, w.Material, w.MaterialVariant)
					wdg.Name = "Broken"
					if guard(wdg, m) then made += 1 end
				end
				x += seg
			end
		end
	end
	m:SetAttribute("RuinDressed", true)
	return made
end

return R
