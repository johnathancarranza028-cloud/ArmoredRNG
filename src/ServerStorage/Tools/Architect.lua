--[[
	Architect — period buildings that fit each front, so towns stop being rows of the same box.
	A.Build(kind, baseCF, sx, sz, rng) -> Model (not parented). baseCF = ground centre, facing -Z (front door side).
	A.KindsFor(areaId) -> list of kinds that belong on that front; A.Pick(list, sx, sz, rng) picks one that
	suits the footprint. Every design varies its own proportions, colours and details from the rng.
]]
local A = {}

local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local M = Enum.Material
local function P(m, name, size, cf, color, mat, class, shape)
	local p = Instance.new(class or "Part")
	p.Name = name
	if shape then p.Shape = shape end
	p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = m
	return p
end
local function soft(p) p.CanCollide = false; p.CanQuery = false; return p end
local function pick(r, t) return t[r:NextInteger(1, #t)] end
local function jit(r, c, k) local d = (r:NextNumber() - 0.5) * (k or 0.12); return Color3.new(math.clamp(c.R + d, 0, 1), math.clamp(c.G + d, 0, 1), math.clamp(c.B + d, 0, 1)) end
local GLASS = C(34, 40, 46)

-- gable roof along X (ridge along X) over a sx*sz box whose top is at y = h
local function gable(m, base, sx, sz, h, rh, col, mat, over)
	over = over or 0.6
	for s = -1, 1, 2 do
		P(m, "Roof", Vector3.new(sx + over * 2, rh, sz / 2 + over), base * CFrame.new(0, h + rh / 2, s * (sz / 4 + over / 2)) * CFrame.Angles(0, s > 0 and math.pi or 0, 0), col, mat, "WedgePart")
	end
end
-- stepped spire / pyramid of n tiers
local function spire(m, cf, w, hgt, col, mat, tiers)
	tiers = tiers or 4
	for k = 0, tiers - 1 do
		local f = 1 - k / tiers
		P(m, "Spire", Vector3.new(w * f, hgt / tiers, w * f), cf * CFrame.new(0, (k + 0.5) * hgt / tiers, 0), col, mat)
	end
	soft(P(m, "Tip", Vector3.new(0.15, 1.6, 0.15), cf * CFrame.new(0, hgt + 0.8, 0), C(60, 56, 50), M.Metal))
end
-- a row of windows on the face at local z = zf (normal sign s), floors at y list
local function windows(m, base, len, zf, s, ys, opts)
	opts = opts or {}
	local n = math.max(1, math.floor(len / (opts.pitch or 3.4)))
	for _, y in ys do
		for k = 0, n - 1 do
			local x = -len / 2 + (k + 0.5) * len / n
			if not (opts.door and y == ys[1] and k == math.floor(n / 2)) then
				soft(P(m, "Pane", Vector3.new(opts.w or 1.2, opts.h or 1.8, 0.1), base * CFrame.new(x, y, zf + s * 0.05), opts.glass or GLASS, M.Glass))
				if opts.frame then soft(P(m, "Frame", Vector3.new((opts.w or 1.2) + 0.3, 0.2, 0.25), base * CFrame.new(x, y - (opts.h or 1.8) / 2 - 0.1, zf + s * 0.1), opts.frame, M.SmoothPlastic)) end
				if opts.shutter then
					for _, dx in { -1, 1 } do soft(P(m, "Shutter", Vector3.new(0.5, (opts.h or 1.8), 0.08), base * CFrame.new(x + dx * ((opts.w or 1.2) / 2 + 0.3), y, zf + s * 0.08), opts.shutter, M.WoodPlanks)) end
				end
			end
		end
	end
end
-- windows on all four faces of a box (front/back along X, sides along Z)
local function windows4(m, base, sx, sz, ys, opts)
	windows(m, base, sx, -sz / 2, -1, ys, opts and setmetatable({ door = true }, { __index = opts }) or { door = true })
	windows(m, base, sx, sz / 2, 1, ys, opts)
	local side = base * CFrame.Angles(0, math.pi / 2, 0)
	windows(m, side, sz, -sx / 2, -1, ys, opts)
	windows(m, side, sz, sx / 2, 1, ys, opts)
end
local function door(m, base, sz, col, w, h)
	soft(P(m, "Door", Vector3.new(w or 1.6, h or 2.6, 0.12), base * CFrame.new(0, (h or 2.6) / 2 + 0.3, -sz / 2 - 0.06), col or C(70, 52, 36), M.Wood))
end
local function floorsY(n, fh, y0) local t = {}; for f = 0, n - 1 do table.insert(t, (y0 or 0) + f * fh + fh * 0.58) end; return t end

local D = {}
-- ===================== PARIS =====================
D.Haussmann = function(m, base, sx, sz, r)
	local floors = r:NextInteger(4, 6)
	local fh = 3.6
	local h = floors * fh
	local stone = jit(r, pick(r, { C(222, 206, 176), C(214, 198, 168), C(206, 194, 170), C(226, 214, 190) }), 0.05)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), stone, M.Limestone)
	local shop = pick(r, { C(40, 64, 50), C(96, 30, 34), C(30, 40, 70), C(60, 40, 30) })
	P(m, "ShopFront", Vector3.new(sx + 0.1, fh * 0.9, sz + 0.1), base * CFrame.new(0, fh * 0.45, 0), shop, M.Wood)
	soft(P(m, "ShopWindow", Vector3.new(sx * 0.7, fh * 0.55, 0.1), base * CFrame.new(0, fh * 0.48, -sz / 2 - 0.08), C(70, 86, 96), M.Glass))
	local aw = pick(r, { C(150, 30, 34), C(30, 90, 60), C(200, 170, 60), C(40, 60, 110) })
	P(m, "Awning", Vector3.new(sx * 0.8, 0.2, 1.6), base * CFrame.new(0, fh * 0.95, -sz / 2 - 0.8) * CFrame.Angles(math.rad(-14), 0, 0), aw, M.Fabric)
	windows4(m, base, sx, sz, floorsY(floors - 1, fh, fh), { w = 1.1, h = 2.2, pitch = 2.8, frame = stone:Lerp(Color3.new(1, 1, 1), 0.2) })
	for _, f in { 2, floors } do
		local y = (f - 1) * fh + 0.1
		P(m, "Balcony", Vector3.new(sx + 0.2, 0.25, 1.1), base * CFrame.new(0, y, -sz / 2 - 0.55), stone:Lerp(Color3.new(0, 0, 0), 0.1), M.Limestone)
		soft(P(m, "Railing", Vector3.new(sx + 0.2, 1.0, 0.08), base * CFrame.new(0, y + 0.6, -sz / 2 - 1.08), C(24, 24, 26), M.Metal))
	end
	for f = 1, floors - 1 do P(m, "Cornice", Vector3.new(sx + 0.3, 0.2, sz + 0.3), base * CFrame.new(0, f * fh, 0), stone:Lerp(Color3.new(1, 1, 1), 0.12), M.Limestone) end
	local roof = C(96, 104, 116)
	P(m, "Mansard", Vector3.new(sx - 0.8, 2.8, sz - 0.8), base * CFrame.new(0, h + 1.4, 0), roof, M.Slate)
	P(m, "MansardTop", Vector3.new(sx - 3, 0.6, sz - 3), base * CFrame.new(0, h + 3.1, 0), roof:Lerp(Color3.new(0, 0, 0), 0.15), M.Metal)
	local nd = math.max(2, math.floor(sx / 4))
	for k = 1, nd do
		local x = -sx / 2 + k * sx / (nd + 1)
		P(m, "Dormer", Vector3.new(1.4, 1.6, 1.0), base * CFrame.new(x, h + 1.5, -sz / 2 + 0.5), stone, M.Limestone)
		soft(P(m, "Pane", Vector3.new(0.8, 1.0, 0.1), base * CFrame.new(x, h + 1.5, -sz / 2 - 0.02), GLASS, M.Glass))
	end
	for _, x in { -sx / 2 + 1.2, sx / 2 - 1.2 } do P(m, "Chimney", Vector3.new(1.2, 2.4, sz * 0.5), base * CFrame.new(x, h + 3.2, 0), C(170, 120, 96), M.Brick) end
end
D.Cafe = function(m, base, sx, sz, r)
	local fh = 3.6
	local floors = r:NextInteger(2, 3)
	local h = floors * fh
	local wall = jit(r, pick(r, { C(232, 220, 196), C(214, 186, 150), C(190, 170, 150) }), 0.05)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), wall, M.Plaster)
	local trim = pick(r, { C(26, 70, 52), C(110, 26, 30), C(30, 30, 34) })
	P(m, "Front", Vector3.new(sx + 0.1, fh * 0.92, sz + 0.1), base * CFrame.new(0, fh * 0.46, 0), trim, M.Wood)
	soft(P(m, "Glazing", Vector3.new(sx * 0.82, fh * 0.6, 0.1), base * CFrame.new(0, fh * 0.5, -sz / 2 - 0.08), C(90, 104, 110), M.Glass))
	local a, b = pick(r, { C(170, 30, 36), C(36, 100, 60), C(40, 60, 120) }), C(236, 232, 220)
	local n = math.floor(sx / 0.9)
	for k = 0, n - 1 do P(m, "Awning", Vector3.new(sx / n, 0.15, 2.2), base * CFrame.new(-sx / 2 + (k + 0.5) * sx / n, fh * 0.98, -sz / 2 - 1.1) * CFrame.Angles(math.rad(-16), 0, 0), k % 2 == 0 and a or b, M.Fabric) end
	soft(P(m, "Sign", Vector3.new(sx * 0.5, 0.6, 0.1), base * CFrame.new(0, fh * 1.12, -sz / 2 - 0.06), C(230, 206, 120), M.Neon))
	for k = -1, 1 do
		local cf = base * CFrame.new(k * sx * 0.28, 0, -sz / 2 - 2.8)
		soft(P(m, "Table", Vector3.new(0.08, 0.9, 0.9), cf * CFrame.new(0, 1.1, 0) * CFrame.Angles(0, 0, math.pi / 2), C(40, 40, 40), M.Metal, nil, Enum.PartType.Cylinder))
		soft(P(m, "Leg", Vector3.new(0.1, 1.1, 0.1), cf * CFrame.new(0, 0.55, 0), C(40, 40, 40), M.Metal))
	end
	windows4(m, base, sx, sz, floorsY(floors - 1, fh, fh), { w = 1.1, h = 2.0, pitch = 2.8, shutter = C(70, 96, 110) })
	P(m, "Roof", Vector3.new(sx + 0.4, 0.4, sz + 0.4), base * CFrame.new(0, h + 0.2, 0), C(90, 96, 104), M.Slate)
	gable(m, base, sx, sz, h + 0.4, math.min(sz * 0.35, 3), C(120, 70, 52), M.Slate, 0.2)
end
D.Chapel = function(m, base, sx, sz, r)
	local stone = jit(r, pick(r, { C(196, 186, 166), C(176, 168, 150), C(160, 150, 134) }), 0.05)
	local nh = r:NextNumber(6, 8)
	local L, W = math.max(sx, sz), math.min(sx, sz)
	local along = sx >= sz
	local b = along and base or base * CFrame.Angles(0, math.pi / 2, 0)
	P(m, "Nave", Vector3.new(L * 0.75, nh, W), b * CFrame.new(L * 0.125, nh / 2, 0), stone, M.Limestone)
	gable(m, b * CFrame.new(L * 0.125, 0, 0), L * 0.75, W, nh, W * 0.55, C(84, 88, 96), M.Slate, 0.4)
	local tw = math.min(W * 0.7, 5)
	local th = nh + r:NextNumber(5, 8)
	P(m, "Tower", Vector3.new(tw, th, tw), b * CFrame.new(-L / 2 + tw / 2, th / 2, 0), stone:Lerp(Color3.new(0, 0, 0), 0.06), M.Limestone)
	soft(P(m, "Belfry", Vector3.new(tw + 0.1, 1.4, tw * 0.4), b * CFrame.new(-L / 2 + tw / 2, th - 1.6, 0), C(20, 20, 22), M.SmoothPlastic))
	spire(m, b * CFrame.new(-L / 2 + tw / 2, th, 0), tw, tw * 2.2, C(70, 76, 86), M.Slate, 5)
	for k = 0, 3 do
		local x = -L * 0.2 + k * L * 0.18
		for _, s in { -1, 1 } do soft(P(m, "Lancet", Vector3.new(0.8, nh * 0.5, 0.1), b * CFrame.new(x, nh * 0.5, s * (W / 2 + 0.05)), C(60, 70, 110), M.Glass)) end
	end
	for k = 0, 3 do for _, s in { -1, 1 } do P(m, "Buttress", Vector3.new(0.7, nh * 0.7, 0.9), b * CFrame.new(-L * 0.28 + k * L * 0.2, nh * 0.35, s * (W / 2 + 0.45)), stone, M.Limestone) end end
	soft(P(m, "Door", Vector3.new(0.12, 3.2, 1.8), b * CFrame.new(-L / 2 - 0.06, 1.9, 0), C(70, 48, 32), M.Wood))
end
-- ===================== NORMANDY / D-DAY =====================
D.NormanHouse = function(m, base, sx, sz, r)
	local floors = r:NextInteger(1, 2)
	local fh = 3.4
	local h = floors * fh + 0.6
	local stone = jit(r, pick(r, { C(200, 186, 156), C(186, 172, 146), C(170, 160, 140), C(210, 200, 176) }), 0.06)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), stone, M.Cobblestone)
	P(m, "Quoins", Vector3.new(sx + 0.15, h, 0.6), base * CFrame.new(0, h / 2, -sz / 2 + 0.25), stone:Lerp(Color3.new(1, 1, 1), 0.2), M.Limestone)
	local roofc = pick(r, { C(70, 74, 82), C(120, 62, 46), C(84, 70, 60) })
	local rh = sz * r:NextNumber(0.55, 0.75)
	gable(m, base, sx, sz, h, rh, roofc, M.Slate, 0.5)
	for _, x in { -sx / 2 + 0.6, sx / 2 - 0.6 } do P(m, "Chimney", Vector3.new(1.0, rh + 1.4, 1.4), base * CFrame.new(x, h + (rh + 1.4) / 2, 0), stone:Lerp(Color3.new(0, 0, 0), 0.1), M.Cobblestone) end
	local sh = pick(r, { C(60, 96, 70), C(60, 84, 120), C(150, 140, 120), C(120, 40, 40) })
	windows4(m, base, sx, sz, floorsY(floors, fh, 0.4), { w = 1.0, h = 1.6, pitch = 3.2, shutter = sh })
	door(m, base, sz, sh:Lerp(Color3.new(0, 0, 0), 0.3))
	P(m, "Dormer", Vector3.new(1.6, 1.6, 1.4), base * CFrame.new(0, h + 0.9, -sz / 4), stone, M.Cobblestone)
	soft(P(m, "Pane", Vector3.new(0.9, 1.0, 0.1), base * CFrame.new(0, h + 0.9, -sz / 4 - 0.72), GLASS, M.Glass))
end
D.StoneBarn = function(m, base, sx, sz, r)
	local h = r:NextNumber(4.2, 5.5)
	local stone = jit(r, C(176, 164, 140), 0.08)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), stone, M.Cobblestone)
	gable(m, base, sx, sz, h, sz * 0.45, pick(r, { C(126, 64, 48), C(96, 84, 70) }), M.Slate, 0.5)
	local wood = pick(r, { C(110, 60, 40), C(80, 70, 60), C(60, 80, 64) })
	soft(P(m, "BarnDoor", Vector3.new(3.4, 3.4, 0.15), base * CFrame.new(-sx * 0.15, 1.7, -sz / 2 - 0.08), wood, M.WoodPlanks))
	soft(P(m, "Brace", Vector3.new(4.4, 0.25, 0.1), base * CFrame.new(-sx * 0.15, 1.7, -sz / 2 - 0.17) * CFrame.Angles(0, 0, math.rad(42)), wood:Lerp(Color3.new(0, 0, 0), 0.3), M.Wood))
	soft(P(m, "Loft", Vector3.new(1.4, 1.2, 0.12), base * CFrame.new(sx * 0.25, h - 1, -sz / 2 - 0.07), wood, M.WoodPlanks))
	for k = 0, r:NextInteger(1, 3) do P(m, "Hay", Vector3.new(1.4, 1.0, 1.0), base * CFrame.new(sx * 0.2 + k * 1.5, 0.5, -sz / 2 - 1.4), C(206, 180, 100), M.Grass) end
end
D.SeasideVilla = function(m, base, sx, sz, r)
	local fh = 3.4
	local h = 2 * fh
	local wall = jit(r, pick(r, { C(236, 230, 214), C(220, 206, 180), C(206, 210, 214) }), 0.04)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), wall, M.Plaster)
	local wood = C(80, 56, 40)
	for k = 0, 3 do soft(P(m, "Timber", Vector3.new(0.25, fh, 0.12), base * CFrame.new(-sx / 2 + (k + 0.5) * sx / 4, fh * 1.5, -sz / 2 - 0.06), wood, M.Wood)) end
	soft(P(m, "Timber", Vector3.new(sx, 0.3, 0.12), base * CFrame.new(0, fh, -sz / 2 - 0.06), wood, M.Wood))
	gable(m, base, sx, sz, h, sz * 0.5, C(120, 64, 50), M.Slate, 0.6)
	windows4(m, base, sx, sz, floorsY(2, fh), { w = 1.2, h = 1.7, pitch = 3, shutter = C(90, 120, 150) })
	door(m, base, sz, C(60, 90, 120))
	P(m, "Porch", Vector3.new(sx * 0.4, 0.3, 1.6), base * CFrame.new(0, 2.9, -sz / 2 - 0.8), C(80, 84, 90), M.Slate)
end
-- ===================== RUSSIA / ARDENNES (wood & snow) =====================
D.Izba = function(m, base, sx, sz, r)
	local logs = jit(r, pick(r, { C(110, 82, 56), C(96, 72, 50), C(124, 96, 66) }), 0.06)
	local rows = r:NextInteger(4, 5)
	local d = 0.75
	local h = rows * d
	for k = 0, rows - 1 do
		local y = 0.3 + d / 2 + k * d
		for _, s in { -1, 1 } do
			P(m, "Log", Vector3.new(sx + 0.8, d, d), base * CFrame.new(0, y, s * sz / 2), logs, M.Wood, nil, Enum.PartType.Cylinder)
			P(m, "Log", Vector3.new(sz + 0.8, d, d), base * CFrame.new(s * sx / 2, y + d * 0.5 - (k == rows - 1 and d * 0.5 or 0), 0) * CFrame.Angles(0, math.pi / 2, 0), logs:Lerp(Color3.new(0, 0, 0), 0.05), M.Wood, nil, Enum.PartType.Cylinder)
		end
	end
	P(m, "Infill", Vector3.new(sx - 0.4, h, sz - 0.4), base * CFrame.new(0, 0.3 + h / 2, 0), logs:Lerp(Color3.new(0, 0, 0), 0.2), M.WoodPlanks)
	P(m, "Sill", Vector3.new(sx + 0.4, 0.6, sz + 0.4), base * CFrame.new(0, 0.3, 0), C(90, 86, 80), M.Cobblestone)
	local paint = pick(r, { C(236, 236, 230), C(80, 130, 180), C(60, 120, 90), C(190, 60, 50) })
	windows(m, base, sx, -sz / 2 - 0.35, -1, { 0.3 + h * 0.55 }, { w = 1.0, h = 1.3, pitch = 2.6, frame = paint, shutter = paint })
	windows(m, base * CFrame.Angles(0, math.pi / 2, 0), sz, -sx / 2 - 0.35, -1, { 0.3 + h * 0.55 }, { w = 1.0, h = 1.3, pitch = 3, frame = paint })
	local roofc = pick(r, { C(84, 78, 70), C(110, 104, 92), C(70, 90, 70) })
	gable(m, base * CFrame.Angles(0, math.pi / 2, 0), sz, sx, 0.3 + h, sx * 0.42, roofc, M.WoodPlanks, 0.6)
	soft(P(m, "Gable", Vector3.new(0.15, sx * 0.3, sx * 0.4), base * CFrame.new(0, 0.3 + h + sx * 0.15, -sz / 2 - 0.4), paint, M.WoodPlanks))
	P(m, "Chimney", Vector3.new(0.9, 2.6, 0.9), base * CFrame.new(sx * 0.2, 0.3 + h + 1.3, sz * 0.15), C(170, 160, 150), M.Brick)
	P(m, "Porch", Vector3.new(2.2, 0.3, 1.6), base * CFrame.new(-sx * 0.25, 0.9, -sz / 2 - 1.1), logs, M.WoodPlanks)
	door(m, base * CFrame.new(-sx * 0.25, 0, -0.4), sz, C(70, 52, 36), 1.3, 2.3)
	for k = 0, math.floor(sx / 0.8) do soft(P(m, "Picket", Vector3.new(0.15, 1.2, 0.1), base * CFrame.new(-sx / 2 + k * 0.8, 0.6, -sz / 2 - 2.6), C(120, 100, 76), M.Wood)) end
end
D.WoodChurch = function(m, base, sx, sz, r)
	local wood = jit(r, C(118, 88, 60), 0.06)
	local h = r:NextNumber(5, 6.5)
	P(m, "Body", Vector3.new(sx * 0.7, h, sz * 0.7), base * CFrame.new(0, h / 2, 0), wood, M.WoodPlanks)
	gable(m, base, sx * 0.7, sz * 0.7, h, sz * 0.3, C(90, 104, 90), M.WoodPlanks, 0.4)
	local dw = math.min(sx, sz) * 0.35
	P(m, "Drum", Vector3.new(dw, 3, dw), base * CFrame.new(0, h + sz * 0.3, 0), wood, M.WoodPlanks)
	local dome = pick(r, { C(60, 110, 80), C(200, 160, 60), C(60, 90, 150) })
	P(m, "Onion", Vector3.new(dw * 1.4, dw * 1.6, dw * 1.4), base * CFrame.new(0, h + sz * 0.3 + 1.5 + dw * 0.6, 0), dome, M.Metal, nil, Enum.PartType.Ball)
	P(m, "OnionTip", Vector3.new(dw * 0.5, dw * 0.8, dw * 0.5), base * CFrame.new(0, h + sz * 0.3 + 1.5 + dw * 1.3, 0), dome, M.Metal, nil, Enum.PartType.Ball)
	local top = h + sz * 0.3 + 1.5 + dw * 1.65
	soft(P(m, "Cross", Vector3.new(0.15, 2, 0.15), base * CFrame.new(0, top + 1, 0), C(210, 180, 80), M.Metal))
	soft(P(m, "CrossBar", Vector3.new(1, 0.15, 0.15), base * CFrame.new(0, top + 1.4, 0), C(210, 180, 80), M.Metal))
	P(m, "Belltower", Vector3.new(2.6, h + 3, 2.6), base * CFrame.new(0, (h + 3) / 2, -sz * 0.35 - 1.1), wood:Lerp(Color3.new(0, 0, 0), 0.08), M.WoodPlanks)
	spire(m, base * CFrame.new(0, h + 3, -sz * 0.35 - 1.1), 2.6, 4, C(84, 98, 84), M.WoodPlanks, 4)
	windows4(m, base, sx * 0.7, sz * 0.7, { h * 0.55 }, { w = 0.8, h = 1.8, pitch = 3, frame = C(230, 230, 220) })
end
D.Barn = function(m, base, sx, sz, r)
	local wood = jit(r, pick(r, { C(120, 60, 44), C(110, 100, 86), C(90, 76, 60) }), 0.06)
	local h = r:NextNumber(3.6, 4.6)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), wood, M.WoodPlanks)
	local roofc = pick(r, { C(80, 80, 82), C(100, 90, 74), C(70, 74, 70) })
	for s = -1, 1, 2 do
		P(m, "RoofLow", Vector3.new(sx + 0.8, 2.4, sz * 0.22), base * CFrame.new(0, h + 1.2, s * sz * 0.39) * CFrame.Angles(0, s > 0 and math.pi or 0, 0), roofc, M.WoodPlanks, "WedgePart")
	end
	P(m, "RoofMid", Vector3.new(sx + 0.8, 2.4, sz * 0.56), base * CFrame.new(0, h + 1.2, 0), wood:Lerp(Color3.new(0, 0, 0), 0.15), M.WoodPlanks)
	gable(m, base, sx, sz * 0.56, h + 2.4, 1.6, roofc, M.WoodPlanks, 0.4)
	soft(P(m, "BarnDoor", Vector3.new(0.15, 3.2, 3.6), base * CFrame.new(-sx / 2 - 0.08, 1.6, 0), wood:Lerp(Color3.new(1, 1, 1), 0.1), M.WoodPlanks))
	soft(P(m, "Trim", Vector3.new(0.12, 0.25, 4.6), base * CFrame.new(-sx / 2 - 0.15, 1.6, 0) * CFrame.Angles(math.rad(40), 0, 0), C(220, 216, 200), M.Wood))
	for k = 0, r:NextInteger(2, 4) do P(m, "Hay", Vector3.new(1.4, 1.0, 1.0), base * CFrame.new(-sx / 2 - 1.4, 0.5 + (k > 2 and 1 or 0), -sz / 2 + 1 + (k % 3) * 1.1) * CFrame.Angles(0, math.pi / 2, 0), C(206, 180, 100), M.Grass) end
end
D.Windmill = function(m, base, sx, sz, r)
	local wood = jit(r, C(120, 96, 70), 0.06)
	local h = r:NextNumber(8, 10)
	P(m, "Tower", Vector3.new(4, h * 0.6, 4), base * CFrame.new(0, h * 0.3, 0), wood, M.WoodPlanks)
	P(m, "Cap", Vector3.new(3.4, h * 0.4, 3.4), base * CFrame.new(0, h * 0.8, 0), wood:Lerp(Color3.new(0, 0, 0), 0.1), M.WoodPlanks)
	gable(m, base, 3.4, 3.4, h, 1.6, C(90, 84, 76), M.WoodPlanks, 0.3)
	local hub = base * CFrame.new(0, h * 0.85, -2.2) * CFrame.Angles(0, 0, r:NextNumber(0, math.pi))
	for k = 0, 3 do
		local a = hub * CFrame.Angles(0, 0, k * math.pi / 2)
		soft(P(m, "Sail", Vector3.new(0.3, 6, 0.15), a * CFrame.new(0, 3, 0), C(150, 130, 100), M.Wood))
		soft(P(m, "SailCloth", Vector3.new(1.4, 4.4, 0.05), a * CFrame.new(0.8, 3.6, 0.1), C(220, 214, 196), M.Fabric))
	end
	P(m, "Stair", Vector3.new(1, 0.3, 4), base * CFrame.new(0, 1.4, 3.6) * CFrame.Angles(math.rad(-25), 0, 0), wood, M.WoodPlanks)
end
D.Ardennes = function(m, base, sx, sz, r)
	local fh = 3.4
	local floors = r:NextInteger(1, 2)
	local h = floors * fh + 0.6
	local stone = jit(r, pick(r, { C(120, 114, 108), C(140, 132, 120), C(104, 100, 96), C(150, 140, 126) }), 0.05)
	local bx = sx * 0.4
	local hx = sx - bx
	local hb = base * CFrame.new(-bx / 2, 0, 0)
	P(m, "Body", Vector3.new(hx, h, sz), hb * CFrame.new(0, h / 2, 0), stone, M.Slate)
	P(m, "Byre", Vector3.new(bx, h - 0.6, sz), base * CFrame.new(hx / 2, (h - 0.6) / 2, 0), stone:Lerp(Color3.new(0, 0, 0), 0.08), M.Slate)
	soft(P(m, "ByreDoor", Vector3.new(2.6, 2.8, 0.12), base * CFrame.new(hx / 2, 1.4, -sz / 2 - 0.07), C(80, 64, 50), M.WoodPlanks))
	local slate = C(52, 56, 62)
	gable(m, hb, hx, sz, h, sz * 0.6, slate, M.Slate, 0.5)
	gable(m, base * CFrame.new(hx / 2, 0, 0), bx, sz, h - 0.6, sz * 0.5, slate, M.Slate, 0.3)
	windows4(m, hb, hx, sz, floorsY(floors, fh, 0.4), { w = 1.0, h = 1.5, pitch = 3, frame = C(230, 228, 220) })
	door(m, hb, sz, C(110, 40, 36))
	P(m, "Chimney", Vector3.new(1.0, sz * 0.6 + 1.6, 1.0), hb * CFrame.new(-hx / 2 + 0.8, h + (sz * 0.6 + 1.6) / 2 - 0.4, 0), stone, M.Slate)
	for k = 0, 2 do P(m, "Woodpile", Vector3.new(0.6, 0.6, 2.4), hb * CFrame.new(-hx / 2 - 0.5, 0.3 + k * 0.55, 0), C(120, 90, 60), M.Wood) end
end
-- ===================== SOVIET CITIES =====================
D.Stalinka = function(m, base, sx, sz, r)
	local floors = r:NextInteger(4, 6)
	local fh = 3.5
	local h = floors * fh
	local stucco = jit(r, pick(r, { C(214, 176, 120), C(200, 150, 130), C(170, 180, 150), C(196, 190, 170), C(160, 170, 186) }), 0.05)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), stucco, M.Plaster)
	P(m, "Rusticated", Vector3.new(sx + 0.2, fh * 1.1, sz + 0.2), base * CFrame.new(0, fh * 0.55, 0), stucco:Lerp(Color3.fromRGB(90, 80, 70), 0.4), M.Granite)
	windows4(m, base, sx, sz, floorsY(floors - 1, fh, fh), { w = 1.1, h = 1.9, pitch = 2.9, frame = stucco:Lerp(Color3.new(1, 1, 1), 0.35) })
	P(m, "Cornice", Vector3.new(sx + 0.8, 0.6, sz + 0.8), base * CFrame.new(0, h + 0.3, 0), stucco:Lerp(Color3.new(1, 1, 1), 0.3), M.Plaster)
	P(m, "Roof", Vector3.new(sx - 0.4, 0.4, sz - 0.4), base * CFrame.new(0, h + 0.8, 0), C(80, 84, 82), M.Metal)
	P(m, "Arch", Vector3.new(3.2, fh * 1.4, 0.6), base * CFrame.new(0, fh * 0.7, -sz / 2 - 0.3), stucco:Lerp(Color3.new(1, 1, 1), 0.2), M.Plaster)
	soft(P(m, "ArchDark", Vector3.new(2.2, fh * 1.1, 0.1), base * CFrame.new(0, fh * 0.55, -sz / 2 - 0.62), C(30, 28, 26), M.SmoothPlastic))
	if r:NextNumber() < 0.6 then
		local cx, cz = sx / 2 - 1.8, -sz / 2 + 1.8
		P(m, "CornerTower", Vector3.new(3.6, 3.4, 3.6), base * CFrame.new(cx, h + 1.7, cz), stucco, M.Plaster)
		spire(m, base * CFrame.new(cx, h + 3.4, cz), 2.6, 4, C(150, 140, 110), M.Metal, 4)
	end
	P(m, "Balconies", Vector3.new(sx * 0.4, 0.25, 0.9), base * CFrame.new(0, fh * 2, -sz / 2 - 0.45), stucco:Lerp(Color3.new(1, 1, 1), 0.2), M.Plaster)
end
D.Tenement = function(m, base, sx, sz, r)
	local floors = r:NextInteger(3, 5)
	local fh = 3.4
	local h = floors * fh
	local brick = jit(r, pick(r, { C(146, 96, 80), C(130, 84, 70), C(160, 112, 92) }), 0.05)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), brick, M.Brick)
	for f = 1, floors - 1 do P(m, "Band", Vector3.new(sx + 0.2, 0.25, sz + 0.2), base * CFrame.new(0, f * fh, 0), C(200, 190, 170), M.Concrete) end
	windows4(m, base, sx, sz, floorsY(floors, fh), { w = 1.0, h = 1.8, pitch = 2.6, frame = C(220, 214, 196) })
	door(m, base, sz)
	gable(m, base, sx, sz, h, sz * 0.32, C(90, 96, 92), M.Metal, 0.4)
	for k = -1, 1, 2 do P(m, "Chimney", Vector3.new(1.0, 2.6, 1.0), base * CFrame.new(k * sx * 0.3, h + 1.9, sz * 0.12), brick, M.Brick) end
	local nt = math.max(1, math.floor(sx / 2.6))
	for k = 0, nt - 1 do
		local x = -sx / 2 + (k + 0.5) * sx / nt
		soft(P(m, "Tape", Vector3.new(1.3, 0.1, 0.05), base * CFrame.new(x, fh * 1.58, -sz / 2 - 0.08) * CFrame.Angles(0, 0, math.rad(50)), C(236, 232, 220), M.Fabric))
		soft(P(m, "Tape", Vector3.new(1.3, 0.1, 0.05), base * CFrame.new(x, fh * 1.58, -sz / 2 - 0.08) * CFrame.Angles(0, 0, math.rad(-50)), C(236, 232, 220), M.Fabric))
	end
end
D.FactoryHall = function(m, base, sx, sz, r)
	local h = r:NextNumber(6, 8)
	local brick = jit(r, pick(r, { C(128, 92, 76), C(116, 80, 66), C(140, 104, 86) }), 0.05)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), brick, M.Brick)
	local n = math.max(2, math.floor(sx / 4))
	for k = 0, n - 1 do
		local x = -sx / 2 + (k + 0.5) * sx / n
		P(m, "Saw", Vector3.new(sz, 2.2, sx / n), base * CFrame.new(x, h + 1.1, 0) * CFrame.Angles(0, math.pi / 2, 0), C(70, 72, 76), M.Metal, "WedgePart")
		soft(P(m, "Skylight", Vector3.new(0.1, 2.0, sz - 0.4), base * CFrame.new(x + sx / n / 2 - 0.06, h + 1.0, 0), C(80, 96, 104), M.Glass))
	end
	local nw = math.max(1, math.floor(sx / 3.2))
	for _, s in { -1, 1 } do
		for k = 0, nw - 1 do
			local x = -sx / 2 + (k + 0.5) * sx / nw
			soft(P(m, "Pane", Vector3.new(2.0, h * 0.55, 0.1), base * CFrame.new(x, h * 0.5, s * (sz / 2 + 0.05)), C(60, 74, 80), M.Glass))
		end
	end
	local ch = h * r:NextNumber(2, 2.8)
	P(m, "Chimney", Vector3.new(ch, 2.2, 2.2), base * CFrame.new(sx / 2 - 1.6, ch / 2, sz / 2 + 1.4) * CFrame.Angles(0, 0, math.pi / 2), brick:Lerp(Color3.new(0, 0, 0), 0.08), M.Brick, nil, Enum.PartType.Cylinder)
	soft(P(m, "Loading", Vector3.new(4, 4, 0.12), base * CFrame.new(-sx * 0.2, 2, -sz / 2 - 0.07), C(70, 74, 72), M.CorrodedMetal))
	P(m, "Pipe", Vector3.new(sx, 0.6, 0.6), base * CFrame.new(0, h - 0.6, -sz / 2 - 0.6), C(96, 90, 80), M.CorrodedMetal, nil, Enum.PartType.Cylinder)
end
D.WaterTower = function(m, base, sx, sz, r)
	local brick = jit(r, C(150, 100, 80), 0.06)
	local h = r:NextNumber(9, 12)
	P(m, "Shaft", Vector3.new(h, 3.6, 3.6), base * CFrame.new(0, h / 2, 0) * CFrame.Angles(0, 0, math.pi / 2), brick, M.Brick, nil, Enum.PartType.Cylinder)
	P(m, "Tank", Vector3.new(3, 6, 6), base * CFrame.new(0, h + 1.5, 0) * CFrame.Angles(0, 0, math.pi / 2), C(110, 104, 96), M.WoodPlanks, nil, Enum.PartType.Cylinder)
	spire(m, base * CFrame.new(0, h + 3, 0), 5, 2, C(80, 84, 86), M.Metal, 3)
	soft(P(m, "Door", Vector3.new(1.2, 2.2, 0.1), base * CFrame.new(0, 1.1, -1.85), C(60, 50, 40), M.Wood))
end
D.GrainElevator = function(m, base, sx, sz, r)
	local conc = jit(r, C(176, 170, 156), 0.04)
	local h = r:NextNumber(12, 16)
	local n = math.max(2, math.floor(sx / 4))
	for k = 0, n - 1 do
		for j = 0, 1 do
			local cf = base * CFrame.new(-sx / 2 + (k + 0.5) * sx / n, h / 2, (j - 0.5) * sz * 0.45)
			P(m, "Silo", Vector3.new(h, sx / n - 0.2, sx / n - 0.2), cf * CFrame.Angles(0, 0, math.pi / 2), conc, M.Concrete, nil, Enum.PartType.Cylinder)
		end
	end
	P(m, "Headhouse", Vector3.new(sx * 0.35, h * 0.35, sz * 0.9), base * CFrame.new(sx * 0.2, h + h * 0.175, 0), conc:Lerp(Color3.new(0, 0, 0), 0.06), M.Concrete)
	for k = 1, 5 do soft(P(m, "ShellHole", Vector3.new(1.5, 1.5, 0.1), base * CFrame.new(r:NextNumber(-sx / 2, sx / 2), r:NextNumber(3, h), -sz * 0.45 - (sx / n) / 2 + 0.1), C(30, 28, 26), M.Slate)) end
end
-- ===================== NORTH AFRICA =====================
D.WhiteHouse = function(m, base, sx, sz, r)
	local white = jit(r, pick(r, { C(236, 232, 222), C(226, 218, 200), C(240, 236, 230) }), 0.03)
	local h1 = r:NextNumber(3.4, 4.2)
	P(m, "Body", Vector3.new(sx, h1, sz), base * CFrame.new(0, h1 / 2, 0), white, M.Plaster)
	P(m, "Parapet", Vector3.new(sx + 0.2, 0.5, sz + 0.2), base * CFrame.new(0, h1 + 0.25, 0), white, M.Plaster)
	local ux, uz = sx * r:NextNumber(0.35, 0.55), sz * r:NextNumber(0.4, 0.6)
	local h2 = r:NextNumber(2.6, 3.2)
	local up = base * CFrame.new(sx / 2 - ux / 2, 0, sz / 2 - uz / 2)
	P(m, "Upper", Vector3.new(ux, h2, uz), up * CFrame.new(0, h1 + h2 / 2, 0), white, M.Plaster)
	if r:NextNumber() < 0.5 then P(m, "Dome", Vector3.new(ux * 0.8, ux * 0.8, ux * 0.8), up * CFrame.new(0, h1 + h2, 0), white, M.Plaster, nil, Enum.PartType.Ball) end
	local blue = pick(r, { C(40, 90, 160), C(30, 120, 150), C(60, 70, 140) })
	soft(P(m, "Door", Vector3.new(1.6, 2.6, 0.12), base * CFrame.new(-sx * 0.2, 1.3, -sz / 2 - 0.06), blue, M.Wood))
	soft(P(m, "DoorArch", Vector3.new(0.13, 1.6, 1.6), base * CFrame.new(-sx * 0.2, 2.6, -sz / 2 - 0.06) * CFrame.Angles(0, math.pi / 2, 0), blue, M.Wood, nil, Enum.PartType.Cylinder))
	-- small shuttered windows on every side (front ones clear of the door), so a garrison can cover all round
	local wy = h1 * 0.62
	local function win(cf) soft(P(m, "Window", Vector3.new(0.9, 1.0, 0.1), cf, blue, M.Wood)) end
	for k = 0, 1 do win(base * CFrame.new(sx * 0.12 + k * math.min(1.9, sx * 0.17), wy, -sz / 2 - 0.06)) end
	local nb = sx >= 11 and 3 or 2
	for k = 1, nb do win(base * CFrame.new(-sx / 2 + k * sx / (nb + 1), wy, sz / 2 + 0.06) * CFrame.Angles(0, math.pi, 0)) end
	for _, sd in { -1, 1 } do
		local ns = sz >= 10 and 2 or 1
		for k = 1, ns do win(base * CFrame.new(sd * (sx / 2 + 0.06), wy, -sz / 2 + k * sz / (ns + 1)) * CFrame.Angles(0, sd * math.pi / 2, 0)) end
	end
	P(m, "Wall", Vector3.new(0.5, 2, sz), base * CFrame.new(-sx / 2 - 2.5, 1, 0), white:Lerp(Color3.fromRGB(200, 180, 140), 0.3), M.Plaster)
	P(m, "Wall", Vector3.new(2.5, 2, 0.5), base * CFrame.new(-sx / 2 - 1.25, 1, sz / 2 - 0.25), white:Lerp(Color3.fromRGB(200, 180, 140), 0.3), M.Plaster)
	P(m, "Beams", Vector3.new(0.2, 0.2, sz * 0.7), base * CFrame.new(sx / 2 + 0.1, h1 - 0.4, 0), C(110, 80, 50), M.Wood)
end
D.Koubba = function(m, base, sx, sz, r)
	local w = math.min(sx, sz) * 0.7
	local white = jit(r, C(234, 228, 214), 0.03)
	P(m, "Base", Vector3.new(w, 3.6, w), base * CFrame.new(0, 1.8, 0), white, M.Plaster)
	P(m, "Drum", Vector3.new(w * 0.8, 0.8, w * 0.8), base * CFrame.new(0, 4, 0), white, M.Plaster)
	P(m, "Dome", Vector3.new(w * 0.8, w * 0.8, w * 0.8), base * CFrame.new(0, 4.4, 0), white, M.Plaster, nil, Enum.PartType.Ball)
	soft(P(m, "Door", Vector3.new(1.2, 2.2, 0.12), base * CFrame.new(0, 1.1, -w / 2 - 0.06), C(40, 90, 150), M.Wood))
	if r:NextNumber() < 0.5 then
		P(m, "Minaret", Vector3.new(1.8, 9, 1.8), base * CFrame.new(w / 2 + 1.4, 4.5, w / 2 - 0.9), white:Lerp(Color3.fromRGB(200, 170, 120), 0.3), M.Sandstone)
		P(m, "Lantern", Vector3.new(2.2, 1.2, 2.2), base * CFrame.new(w / 2 + 1.4, 9.6, w / 2 - 0.9), white, M.Plaster)
		P(m, "Cap", Vector3.new(1.6, 1.6, 1.6), base * CFrame.new(w / 2 + 1.4, 10.4, w / 2 - 0.9), C(60, 120, 90), M.Metal, nil, Enum.PartType.Ball)
	end
end
D.RomanRuin = function(m, base, sx, sz, r)
	local stone = jit(r, C(204, 170, 120), 0.05)
	P(m, "Podium", Vector3.new(sx, 1.2, sz), base * CFrame.new(0, 0.6, 0), stone:Lerp(Color3.new(0, 0, 0), 0.08), M.Sandstone)
	P(m, "Steps", Vector3.new(sx * 0.6, 0.6, 1.4), base * CFrame.new(0, 0.3, -sz / 2 - 0.7), stone, M.Sandstone)
	local n = math.max(3, math.floor(sx / 2.4))
	for k = 0, n - 1 do
		for _, zz in { -sz / 2 + 1, sz / 2 - 1 } do
			if r:NextNumber() < 0.7 then
				local ch = r:NextNumber() < 0.4 and r:NextNumber(1.5, 4) or 7
				local cf = base * CFrame.new(-sx / 2 + (k + 0.5) * sx / n, 1.2 + ch / 2, zz)
				P(m, "Column", Vector3.new(ch, 1.0, 1.0), cf * CFrame.Angles(0, 0, math.pi / 2), stone, M.Sandstone, nil, Enum.PartType.Cylinder)
				if ch >= 7 then P(m, "Capital", Vector3.new(1.4, 0.5, 1.4), base * CFrame.new(-sx / 2 + (k + 0.5) * sx / n, 8.45, zz), stone, M.Sandstone) end
			end
		end
	end
	P(m, "Architrave", Vector3.new(sx * 0.45, 0.9, 1.4), base * CFrame.new(-sx * 0.2, 9.1, -sz / 2 + 1), stone, M.Sandstone)
	for k = 1, 3 do P(m, "Drum", Vector3.new(1.2, 1.0, 1.0), base * CFrame.new(r:NextNumber(-sx / 2, sx / 2), 1.7, r:NextNumber(-sz / 3, sz / 3)) * CFrame.Angles(0, r:NextNumber(0, 3), 0), stone, M.Sandstone, nil, Enum.PartType.Cylinder) end
end
-- ===================== PACIFIC =====================
D.StiltHut = function(m, base, sx, sz, r)
	local wood = C(96, 74, 50)
	for _, cx in { -1, 1 } do for _, cz in { -1, 0, 1 } do P(m, "Stilt", Vector3.new(0.35, 2, 0.35), base * CFrame.new(cx * (sx / 2 - 0.3), 1, cz * (sz / 2 - 0.3)), wood, M.Wood) end end
	P(m, "Floor", Vector3.new(sx, 0.3, sz), base * CFrame.new(0, 2.1, 0), C(130, 104, 66), M.WoodPlanks)
	local wall = jit(r, C(170, 140, 90), 0.08)
	P(m, "Body", Vector3.new(sx - 0.6, 2.6, sz - 0.6), base * CFrame.new(0, 3.55, 0), wall, M.Fabric)
	gable(m, base, sx, sz, 4.85, sz * 0.55, jit(r, C(176, 150, 92), 0.08), M.Grass, 0.9)
	P(m, "Ladder", Vector3.new(1, 0.2, 2.6), base * CFrame.new(0, 1.1, -sz / 2 - 0.9) * CFrame.Angles(math.rad(50), 0, 0), wood, M.Wood)
	soft(P(m, "Doorway", Vector3.new(1.2, 1.8, 0.1), base * CFrame.new(0, 3.2, -sz / 2 + 0.25), C(30, 24, 18), M.SmoothPlastic))
end
D.Quonset = function(m, base, sx, sz, r)
	local L, W = math.max(sx, sz), math.min(sx, sz)
	local b = sx >= sz and base * CFrame.Angles(0, math.pi / 2, 0) or base
	local metal = jit(r, C(120, 124, 110), 0.05)
	P(m, "Shell", Vector3.new(L, W, W), b * CFrame.Angles(0, math.pi / 2, 0), metal, M.CorrodedMetal, nil, Enum.PartType.Cylinder)
	for _, s in { -1, 1 } do
		P(m, "End", Vector3.new(W * 0.9, W * 0.45, 0.2), b * CFrame.new(0, W * 0.22, s * L / 2), C(110, 96, 70), M.WoodPlanks)
	end
	soft(P(m, "Door", Vector3.new(1.4, 2.2, 0.1), b * CFrame.new(0, 1.1, -L / 2 - 0.12), C(60, 64, 56), M.Metal))
	for k = 0, 2 do P(m, "Drum", Vector3.new(1.2, 0.8, 0.8), b * CFrame.new(W / 2 + 0.6, 0.6, -L / 4 + k * 1.0) * CFrame.Angles(0, 0, math.pi / 2), pick(r, { C(60, 76, 50), C(90, 70, 40) }), M.Metal, nil, Enum.PartType.Cylinder) end
end
D.LogBunker = function(m, base, sx, sz, r)
	local log = C(100, 78, 52)
	local h = 2.4
	for k = 0, 2 do
		P(m, "Log", Vector3.new(sx, 0.8, 0.8), base * CFrame.new(0, 0.4 + k * 0.75, -sz / 2), log, M.Wood, nil, Enum.PartType.Cylinder)
		P(m, "Log", Vector3.new(sz, 0.8, 0.8), base * CFrame.new(-sx / 2, 0.4 + k * 0.75, 0) * CFrame.Angles(0, math.pi / 2, 0), log, M.Wood, nil, Enum.PartType.Cylinder)
		P(m, "Log", Vector3.new(sz, 0.8, 0.8), base * CFrame.new(sx / 2, 0.4 + k * 0.75, 0) * CFrame.Angles(0, math.pi / 2, 0), log, M.Wood, nil, Enum.PartType.Cylinder)
	end
	soft(P(m, "Slit", Vector3.new(sx * 0.6, 0.4, 0.2), base * CFrame.new(0, 1.9, -sz / 2 - 0.3), C(14, 14, 14), M.SmoothPlastic))
	P(m, "Roof", Vector3.new(sx + 1, 0.8, sz + 1), base * CFrame.new(0, h + 0.4, 0), log, M.Wood)
	P(m, "Earth", Vector3.new(sx + 2, 1.6, sz + 2), base * CFrame.new(0, h + 1.4, 0), C(88, 76, 52), M.Ground)
	for _, s in { -1, 1 } do P(m, "Bank", Vector3.new(sz + 2, h + 1.6, 2.6), base * CFrame.new(s * (sx / 2 + 1.3), (h + 1.6) / 2, 0) * CFrame.Angles(0, s > 0 and -math.pi / 2 or math.pi / 2, 0), C(88, 80, 54), M.Ground, "WedgePart") end
	P(m, "Fronds", Vector3.new(sx + 1, 0.4, sz + 1), base * CFrame.new(0, h + 2.3, 0) * CFrame.Angles(0, 0.3, 0), C(70, 110, 50), M.Grass)
end
D.RadioShack = function(m, base, sx, sz, r)
	local wood = jit(r, C(120, 104, 80), 0.06)
	P(m, "Body", Vector3.new(sx, 3.2, sz), base * CFrame.new(0, 1.9, 0), wood, M.WoodPlanks)
	P(m, "Roof", Vector3.new(sx + 0.8, 0.3, sz + 0.8), base * CFrame.new(0, 3.65, 0) * CFrame.Angles(math.rad(6), 0, 0), C(110, 110, 104), M.CorrodedMetal)
	local mh = r:NextNumber(10, 14)
	P(m, "Mast", Vector3.new(0.3, mh, 0.3), base * CFrame.new(sx / 2 + 1, mh / 2, 0), C(80, 80, 80), M.Metal)
	for _, a in { -1, 1 } do soft(P(m, "Guy", Vector3.new(0.05, mh * 1.1, 0.05), base * CFrame.new(sx / 2 + 1 + a * 2.4, mh / 2, 0) * CFrame.Angles(0, 0, a * math.rad(14)), C(60, 60, 60), M.Metal)) end
	soft(P(m, "Window", Vector3.new(1.4, 1.0, 0.1), base * CFrame.new(sx * 0.2, 2.4, -sz / 2 - 0.06), GLASS, M.Glass))
	door(m, base * CFrame.new(-sx * 0.25, 0, 0), sz, C(70, 60, 44), 1.2, 2.2)
	P(m, "Generator", Vector3.new(1.4, 1.0, 1.0), base * CFrame.new(-sx / 2 - 1, 0.5, 0), C(70, 84, 60), M.Metal)
end

-- ===================== JAPAN (1945-46) =====================
-- shop and house signs (kanban): a word painted in black on a pale board, hung by the door
local KANBAN = { "酒", "米", "薬", "茶", "呉服", "旅館", "豆腐", "菓子", "醤油", "金物", "本", "床屋", "うどん", "質", "煙草", "時計" }
local function kanban(m, cf, w, h, text, vertical)
	local b = soft(P(m, "Kanban", Vector3.new(w, h, 0.12), cf, C(214, 200, 168), M.Wood))
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui"); g.Face = face; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 40; g.LightInfluence = 1; g.Parent = b
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.TextScaled = true
		t.Font = Enum.Font.SourceSansBold; t.TextColor3 = Color3.fromRGB(26, 22, 20)
		local txt = text
		if vertical then
			local chars = {}
			for _, c in utf8.codes(text) do table.insert(chars, utf8.char(c)) end
			txt = table.concat(chars, "\n")
		end
		t.Text = txt
		t.Parent = g
	end
	return b
end
-- a Japanese tiled gable roof: dark grey kawara, deep eaves, a heavy ridge with raised ends (onigawara)
local function kawara(m, base, sx, sz, h, rh, col)
	gable(m, base, sx, sz, h, rh, col, M.Slate, 0.9)
	P(m, "Ridge", Vector3.new(sx + 1.4, 0.45, 0.6), base * CFrame.new(0, h + rh + 0.2, 0), col:Lerp(Color3.new(0, 0, 0), 0.25), M.Slate)
	for _, x in { -1, 1 } do P(m, "Onigawara", Vector3.new(0.5, 0.8, 0.7), base * CFrame.new(x * (sx / 2 + 0.9), h + rh + 0.5, 0), col:Lerp(Color3.new(0, 0, 0), 0.3), M.Slate) end
end
-- machiya: the narrow two-storey timber townhouse of every Japanese city street - dark wood lattice on the
-- ground floor shop front, plastered upper floor with low windows, a pent roof (hisashi) between, tile roof
D.Machiya = function(m, base, sx, sz, r)
	local fh = 3.1
	local h1, h2 = fh, fh * 0.85
	local h = h1 + h2
	local wood = jit(r, pick(r, { C(74, 56, 42), C(60, 46, 36), C(88, 66, 46) }), 0.04)
	local plaster = jit(r, pick(r, { C(214, 206, 188), C(196, 186, 166), C(176, 168, 150) }), 0.04)
	P(m, "Body", Vector3.new(sx, h1, sz), base * CFrame.new(0, h1 / 2, 0), wood, M.WoodPlanks)
	P(m, "Upper", Vector3.new(sx, h2, sz), base * CFrame.new(0, h1 + h2 / 2, 0), plaster, M.Plaster)
	-- the ground-floor lattice (koshi): close vertical slats just proud of the front
	local n = math.floor(sx / 0.45)
	for k = 0, n - 1 do
		local x = -sx / 2 + (k + 0.5) * sx / n
		if math.abs(x) > 0.9 then soft(P(m, "Koshi", Vector3.new(0.12, h1 * 0.62, 0.12), base * CFrame.new(x, h1 * 0.5, -sz / 2 - 0.08), wood:Lerp(Color3.new(0, 0, 0), 0.25), M.Wood)) end
	end
	-- the pent roof over the street
	P(m, "Hisashi", Vector3.new(sx + 0.4, 0.5, 1.4), base * CFrame.new(0, h1 + 0.1, -sz / 2 - 0.7) * CFrame.Angles(0, math.pi, 0), C(70, 72, 76), M.Slate, "WedgePart")
	-- upper windows (mushiko-mado: low slatted openings in the plaster) and paper-screen panes behind
	windows(m, base, sx, -sz / 2, -1, { h1 + h2 * 0.5 }, { w = 1.3, h = 0.9, pitch = 2.6, glass = C(222, 214, 192) })
	windows(m, base, sx, sz / 2, 1, { h1 + h2 * 0.5, h1 * 0.55 }, { w = 1.2, h = 1.0, pitch = 3, glass = C(222, 214, 192) })
	door(m, base, sz, C(46, 34, 26), 1.4, 2.3)
	soft(P(m, "Noren", Vector3.new(1.6, 0.8, 0.06), base * CFrame.new(0, 2.3, -sz / 2 - 0.2), pick(r, { C(36, 48, 84), C(110, 30, 30), C(40, 40, 44) }), M.Fabric))
	local roof = jit(r, pick(r, { C(70, 72, 76), C(60, 62, 66), C(84, 82, 80) }), 0.03)
	kawara(m, base, sx, sz, h, sz * 0.32, roof)
	if r:NextNumber() < 0.75 then kanban(m, base * CFrame.new(sx / 2 - 0.7, h1 * 0.62, -sz / 2 - 0.35), 0.7, 2.2, pick(r, KANBAN), true) end
end
-- minka: a farmhouse - low timber walls under a huge steep thatched roof, a veranda (engawa) along the front
D.Minka = function(m, base, sx, sz, r)
	local h = 2.9
	local wood = jit(r, C(104, 82, 58), 0.06)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), wood, M.WoodPlanks)
	windows4(m, base, sx, sz, { h * 0.55 }, { w = 1.6, h = 1.4, pitch = 2.8, glass = C(222, 214, 192) })
	door(m, base, sz, C(70, 52, 36), 1.6, 2.2)
	local thatch = jit(r, pick(r, { C(140, 118, 78), C(124, 104, 70), C(150, 128, 86) }), 0.04)
	local thatched = r:NextNumber() < 0.65
	if thatched then
		gable(m, base, sx, sz, h, sz * 0.62, thatch, M.Grass, 0.9)
		P(m, "Ridge", Vector3.new(sx + 1.4, 0.7, 1.0), base * CFrame.new(0, h + sz * 0.62 + 0.2, 0), C(70, 60, 46), M.Wood)
	else
		kawara(m, base, sx, sz, h, sz * 0.42, jit(r, C(72, 74, 78), 0.03))
	end
	soft(P(m, "Engawa", Vector3.new(sx - 0.4, 0.3, 1.1), base * CFrame.new(0, 0.6, -sz / 2 - 0.55), wood:Lerp(Color3.new(1, 1, 1), 0.1), M.WoodPlanks))
	for k = 0, r:NextInteger(1, 3) do P(m, "Firewood", Vector3.new(0.5, 0.5, 2.2), base * CFrame.new(sx / 2 + 0.4, 0.25 + k * 0.48, 0), C(120, 90, 60), M.Wood) end
end
-- kura: the fireproof storehouse - thick white plaster walls on a black-and-white tiled base, heavy tile roof
D.Kura = function(m, base, sx, sz, r)
	local h = r:NextNumber(5.2, 6.4)
	local white = jit(r, C(232, 228, 216), 0.03)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), white, M.Plaster)
	-- namako-kabe: the dark tiled band round the base with its white pointing
	P(m, "Namako", Vector3.new(sx + 0.16, 1.6, sz + 0.16), base * CFrame.new(0, 0.8, 0), C(44, 46, 50), M.Slate)
	soft(P(m, "Pane", Vector3.new(1.0, 1.0, 0.1), base * CFrame.new(0, h - 1.4, -sz / 2 - 0.05), C(40, 40, 42), M.Glass))
	soft(P(m, "Shutter", Vector3.new(1.4, 1.4, 0.2), base * CFrame.new(0, h - 1.4, -sz / 2 - 0.15), white:Lerp(Color3.new(0, 0, 0), 0.08), M.Plaster))
	door(m, base, sz, C(40, 36, 32), 1.6, 2.4)
	kawara(m, base, sx, sz, h, sz * 0.4, jit(r, C(66, 68, 72), 0.03))
end
-- a Showa-era concrete block: offices, a bank, a department store - flat roof, parapet, steel windows
D.ShowaBlock = function(m, base, sx, sz, r)
	local floors = r:NextInteger(3, 5)
	local fh = 3.4
	local h = floors * fh
	local c = jit(r, pick(r, { C(196, 188, 168), C(176, 170, 156), C(206, 198, 180), C(160, 150, 136) }), 0.04)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), c, M.Concrete)
	P(m, "Base", Vector3.new(sx + 0.2, fh, sz + 0.2), base * CFrame.new(0, fh / 2, 0), c:Lerp(Color3.fromRGB(70, 64, 58), 0.35), M.Granite)
	windows4(m, base, sx, sz, floorsY(floors - 1, fh, fh), { w = 1.6, h = 1.9, pitch = 2.6, frame = c:Lerp(Color3.new(0, 0, 0), 0.25) })
	soft(P(m, "ShopWindow", Vector3.new(sx * 0.6, fh * 0.55, 0.1), base * CFrame.new(0, fh * 0.48, -sz / 2 - 0.16), C(70, 86, 96), M.Glass))
	door(m, base * CFrame.new(sx * 0.35, 0, 0), sz + 0.2, C(40, 40, 42), 1.6, 2.6)
	P(m, "Parapet", Vector3.new(sx + 0.4, 0.8, sz + 0.4), base * CFrame.new(0, h + 0.4, 0), c:Lerp(Color3.new(1, 1, 1), 0.1), M.Concrete)
	P(m, "Roof", Vector3.new(sx - 0.4, 0.2, sz - 0.4), base * CFrame.new(0, h + 0.1, 0), C(80, 80, 82), M.Concrete)
	if r:NextNumber() < 0.6 then kanban(m, base * CFrame.new(-sx / 2 + 0.9, fh * 2.2, -sz / 2 - 0.4), 0.9, fh * 2, pick(r, { "百貨店", "銀行", "商会", "新聞社", "郵便局", "病院", "電話局" }), true) end
end
-- ===================== THE PHILIPPINES =====================
-- bahay na bato: stone ground floor, an overhanging timber upper floor with capiz-shell sliding windows, tile roof
D.BahayNaBato = function(m, base, sx, sz, r)
	local h1, h2 = 3.2, 3.2
	local stone = jit(r, pick(r, { C(176, 164, 140), C(160, 150, 130), C(190, 178, 152) }), 0.05)
	local wood = jit(r, pick(r, { C(110, 78, 52), C(92, 66, 46), C(126, 92, 60) }), 0.05)
	P(m, "Body", Vector3.new(sx, h1, sz), base * CFrame.new(0, h1 / 2, 0), stone, M.Cobblestone)
	P(m, "Upper", Vector3.new(sx + 0.8, h2, sz + 0.8), base * CFrame.new(0, h1 + h2 / 2, 0), wood, M.WoodPlanks)
	windows4(m, base, sx + 0.8, sz + 0.8, { h1 + h2 * 0.52 }, { w = 1.7, h = 1.8, pitch = 2.2, glass = C(226, 220, 196) })
	windows(m, base, sx, -sz / 2, -1, { h1 * 0.5 }, { w = 0.9, h = 1.2, pitch = 3.4, door = true })
	door(m, base, sz, C(70, 46, 30), 1.8, 2.6)
	gable(m, base, sx + 0.8, sz + 0.8, h1 + h2, sz * 0.38, jit(r, pick(r, { C(150, 74, 52), C(126, 66, 50), C(90, 90, 92) }), 0.04), M.Slate, 0.8)
end
-- Manila between the wars: a small concrete Art Deco block in a pale colour, vertical fins and a stepped top
D.ManilaDeco = function(m, base, sx, sz, r)
	local floors = r:NextInteger(2, 4)
	local fh = 3.4
	local h = floors * fh
	local c = jit(r, pick(r, { C(222, 210, 180), C(206, 214, 200), C(226, 206, 190), C(200, 196, 186) }), 0.04)
	P(m, "Body", Vector3.new(sx, h, sz), base * CFrame.new(0, h / 2, 0), c, M.Concrete)
	windows4(m, base, sx, sz, floorsY(floors, fh), { w = 1.4, h = 1.8, pitch = 2.6, frame = c:Lerp(Color3.new(0, 0, 0), 0.2) })
	for k = -1, 1, 2 do P(m, "Fin", Vector3.new(0.5, h + 1.6, 0.6), base * CFrame.new(k * sx * 0.18, (h + 1.6) / 2, -sz / 2 - 0.3), c:Lerp(Color3.new(1, 1, 1), 0.2), M.Concrete) end
	P(m, "Step", Vector3.new(sx * 0.5, 1.4, sz * 0.6), base * CFrame.new(0, h + 0.7, 0), c, M.Concrete)
	P(m, "Roof", Vector3.new(sx, 0.3, sz), base * CFrame.new(0, h + 0.15, 0), c:Lerp(Color3.new(0, 0, 0), 0.15), M.Concrete)
	door(m, base, sz, C(50, 40, 34), 1.8, 2.6)
end
-- ---------------- palettes per front ----------------
local KINDS = {
	Paris = { "Haussmann", "Haussmann", "Haussmann", "Cafe", "Cafe", "Chapel" },
	Leningrad = { "Stalinka", "Tenement", "Tenement", "FactoryHall" },
	Stalingrad = { "Stalinka", "Tenement", "FactoryHall", "FactoryHall", "WaterTower" },
	Moscow = { "Izba", "Izba", "Izba", "Barn", "WoodChurch", "Windmill" },
	Kursk = { "Izba", "Izba", "Barn", "Barn", "Windmill", "WaterTower" },
	Tunisia = { "WhiteHouse", "WhiteHouse", "WhiteHouse", "Koubba", "RomanRuin" },
	Normandy = { "NormanHouse", "NormanHouse", "StoneBarn", "StoneBarn", "Chapel" },
	DDay = { "NormanHouse", "SeasideVilla", "SeasideVilla", "StoneBarn" },
	Bastogne = { "Ardennes", "Ardennes", "Ardennes", "Barn", "Chapel" },
	Bulge = { "Ardennes", "Barn", "Barn", "Ardennes" },
	Berlin = { "Tenement", "Tenement", "Stalinka", "FactoryHall", "Chapel" },
	Okinawa = { "StiltHut", "StoneBarn", "StoneBarn", "LogBunker" },
	JSaipan = { "StoneBarn", "StoneBarn", "StiltHut", "Quonset", "RadioShack" },
	NewGuinea = { "StiltHut", "StiltHut", "LogBunker", "LogBunker" },
	Vienna = { "Barn", "Barn", "Ardennes", "Chapel", "WaterTower", "Windmill" },
	Pacific = { "StiltHut", "StiltHut", "Quonset", "LogBunker", "RadioShack" },
}
KINDS.JLuzon = { "BahayNaBato", "BahayNaBato", "BahayNaBato", "ManilaDeco", "ManilaDeco", "Chapel" }
KINDS.JKyushu = { "Minka", "Minka", "Minka", "Kura", "Machiya" }
KINDS.JNagasaki = { "Machiya", "Machiya", "Machiya", "Kura", "ShowaBlock" }
KINDS.JHiroshima = { "Machiya", "Machiya", "Machiya", "Kura", "ShowaBlock", "ShowaBlock" }
KINDS.JTokyo = { "ShowaBlock", "ShowaBlock", "Machiya", "Machiya", "Kura" }
KINDS.JIwoJima = { "LogBunker", "LogBunker", "StoneBarn" }
KINDS.JLeyte = { "StiltHut", "StiltHut", "StiltHut", "StoneBarn", "LogBunker" }
KINDS.JPeleliu = { "StoneBarn", "LogBunker", "LogBunker", "RadioShack" }
-- smallest footprint each design needs (x, z) and the largest it looks right at
local FIT = {
	Haussmann = { 9, 8, 30 }, Cafe = { 7, 6, 20 }, Chapel = { 10, 7, 30 }, NormanHouse = { 7, 6, 18 }, StoneBarn = { 8, 6, 24 },
	SeasideVilla = { 7, 6, 16 }, Izba = { 6, 5, 14 }, WoodChurch = { 8, 8, 18 }, Barn = { 7, 6, 22 }, Windmill = { 5, 5, 14 },
	Ardennes = { 8, 6, 22 }, Stalinka = { 10, 8, 32 }, Tenement = { 8, 7, 26 }, FactoryHall = { 12, 9, 40 }, WaterTower = { 5, 5, 12 },
	GrainElevator = { 14, 10, 40 }, WhiteHouse = { 6, 6, 16 }, Koubba = { 5, 5, 12 }, RomanRuin = { 8, 6, 22 }, StiltHut = { 5, 5, 12 },
	Quonset = { 6, 5, 20 }, LogBunker = { 5, 5, 12 }, RadioShack = { 4, 4, 12 },
	Machiya = { 6, 6, 20 }, Minka = { 7, 6, 22 }, Kura = { 5, 5, 12 }, ShowaBlock = { 9, 8, 30 }, BahayNaBato = { 7, 6, 18 }, ManilaDeco = { 8, 7, 26 },
}
function A.KindsFor(areaId) return KINDS[areaId] or KINDS.Normandy end
function A.Pick(list, sx, sz, r)
	local ok = {}
	for _, k in list do
		local f = FIT[k]
		if f and math.max(sx, sz) >= math.max(f[1], f[2]) and math.min(sx, sz) >= math.min(f[1], f[2]) and math.max(sx, sz) <= f[3] then table.insert(ok, k) end
	end
	if #ok == 0 then return list[1] end
	return ok[r:NextInteger(1, #ok)]
end
function A.Build(kind, baseCF, sx, sz, r)
	local m = Instance.new("Model"); m.Name = kind
	local fn = D[kind] or D.NormanHouse
	fn(m, baseCF, sx, sz, r)
	m:SetAttribute("Architect", kind)
	return m
end
A.Designs = D
A.Fit = FIT
return A
