local G = {}
local M = Enum.Material
local THEME = {
	Tunisia    = { low = M.Sand, mid = M.Sandstone, top = M.Sandstone, H = 46 },
	Pacific    = { low = M.LeafyGrass, mid = M.Grass, top = M.Rock, H = 50, NoSouth = true },
	DDay       = { low = M.Grass, mid = M.Grass, top = M.Rock, H = 34, NoSouth = true },
	Normandy   = { low = M.Grass, mid = M.Grass, top = M.Rock, H = 36 },
	Paris      = { low = M.Grass, mid = M.Grass, top = M.Rock, H = 30 },
	Kursk      = { low = M.Grass, mid = M.Ground, top = M.Rock, H = 32 },
	Vienna      = { low = M.Grass, mid = M.Ground, top = M.Rock, H = 32 },
	Stalingrad = { low = M.Ground, mid = M.Mud, top = M.Rock, H = 34 },
	Berlin = { low = M.Ground, mid = M.Mud, top = M.Rock, H = 34 },
	Moscow     = { low = M.Snow, mid = M.Rock, top = M.Snow, H = 44 },
	Leningrad  = { low = M.Snow, mid = M.Rock, top = M.Snow, H = 40 },
	Bastogne   = { low = M.Snow, mid = M.Rock, top = M.Snow, H = 44 },
	Bulge      = { low = M.Snow, mid = M.Rock, top = M.Snow, H = 50 },
	Okinawa    = { low = M.LeafyGrass, mid = M.Grass, top = M.Rock, H = 46 },
	JSaipan    = { low = M.Grass, mid = M.LeafyGrass, top = M.Rock, H = 52, NoNorth = true },
	-- the Owen Stanley Range: steep, jungle-covered, much higher than anywhere else
	NewGuinea  = { low = M.LeafyGrass, mid = M.LeafyGrass, top = M.Grass, H = 78 },
}
THEME.JLuzon = { low = M.LeafyGrass, mid = M.LeafyGrass, top = M.Grass, H = 46 }
THEME.JKyushu = { low = M.Grass, mid = M.LeafyGrass, top = M.Rock, H = 64, NoNorth = true }
THEME.JNagasaki = { low = M.LeafyGrass, mid = M.LeafyGrass, top = M.Rock, H = 72 }
THEME.JHiroshima = { low = M.LeafyGrass, mid = M.LeafyGrass, top = M.Rock, H = 60 }
THEME.JTokyo = { low = M.Grass, mid = M.Grass, top = M.Ground, H = 26 }
-- Iwo Jima: black basalt and ash; the sea to the north (the landing beaches)
THEME.JIwoJima = { low = M.Basalt, mid = M.Basalt, top = M.Slate, H = 40, NoNorth = true }
-- Leyte: the jungle-covered central cordillera
THEME.JLeyte = { low = M.LeafyGrass, mid = M.LeafyGrass, top = M.Grass, H = 70 }
-- Peleliu: the grey coral crags of the Umurbrogol
THEME.JPeleliu = { low = M.LeafyGrass, mid = M.Rock, top = M.Rock, H = 58, NoNorth = true }
local function rectOf(a)
	local b = a:FindFirstChild("Border"); if not b then return nil end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "Lid" then
			x0 = math.min(x0, p.Position.X); x1 = math.max(x1, p.Position.X)
			z0 = math.min(z0, p.Position.Z); z1 = math.max(z1, p.Position.Z)
		end
	end
	return { x0 = x0, x1 = x1, z0 = z0, z1 = z1 }
end
local function sm(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
function G.Run(name)
	local A = workspace.Areas[name]
	local th = THEME[name]
	local R = rectOf(A)
	local rects = {}
	for _, a in workspace.Areas:GetChildren() do local r = rectOf(a); if r then table.insert(rects, r) end end
	local W = 112
	local GY, RES = 4, 4
	local zmax = th.NoSouth and R.z1 or (R.z1 + W)
	local zmin = th.NoNorth and R.z0 or (R.z0 - W)      -- (NoNorth: the sea lies beyond the north edge)
	local lo = Vector3.new(R.x0 - W, -8, zmin)
	local hi = Vector3.new(R.x1 + W, GY + th.H + 18, zmax)
	local reg = Region3.new(lo, hi):ExpandToGrid(RES)
	local T = workspace.Terrain
	local mats, occ = T:ReadVoxels(reg, RES)
	local SX, SY, SZ = mats.Size.X, mats.Size.Y, mats.Size.Z
	local o = reg.CFrame.Position - reg.Size / 2
	local seed = #name * 13.7
	local cols = 0
	for x = 1, SX do
		local wx = o.X + (x - 0.5) * RES
		for z = 1, SZ do
			local wz = o.Z + (z - 0.5) * RES
			-- distance outside the nearest battlefield (inside any of them: leave alone)
			local d = math.huge
			for _, r in rects do
				local dx = math.max(r.x0 - wx, 0, wx - r.x1)
				local dz = math.max(r.z0 - wz, 0, wz - r.z1)
				d = math.min(d, math.sqrt(dx * dx + dz * dz))
			end
			if d > 3 and not (th.NoSouth and wz > R.z1) and not (th.NoNorth and wz < R.z0) then
				local n1 = math.noise(wx / 70, wz / 70, seed) * 0.5 + 0.5
				local n2 = math.noise(wx / 26, wz / 26, seed + 3)
				local n3 = math.abs(math.noise(wx / 140, wz / 140, seed + 7))
				local rise = sm((d - 3) / 55)
				local h = rise * th.H * (0.45 + 0.75 * n1 + 0.35 * n3) + n2 * 4 * rise + 2
				local top = GY + h
				cols += 1
				for y = 1, SY do
					local yb = o.Y + (y - 1) * RES
					local v = math.clamp((top - yb) / RES, 0, 1)
					if v > occ[x][y][z] then
						occ[x][y][z] = v
						local rel = (yb - GY) / math.max(1, th.H)
						mats[x][y][z] = (rel > 0.75 and th.top) or (rel > 0.25 and th.mid) or th.low
					end
				end
			end
		end
	end
	T:WriteVoxels(reg, RES, mats, occ)
	-- the old block / wedge silhouettes go
	local n = 0
	local B = A:FindFirstChild("Boundary")
	if B then for _, s in B:GetChildren() do if s.Name == "Silhouette" then s:Destroy(); n += 1 end end end
	return string.format("%s: %d columns of mountains, %d silhouette pieces removed", name, cols, n)
end
return G
