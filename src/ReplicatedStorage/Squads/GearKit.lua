--[[
	GearKit - our own running gear, built in place of running gear that a tank model only has baked into one
	solid mesh (so it can't turn or spring). Each Track part may carry a "Gear" spec, measured from the model's
	own mesh by the GearScan tool: every road wheel, the sprocket and idler at the ends and the return rollers,
	with their centres and sizes in the Root's frame (z along the hull, y up):
	  Gear = "R,z,y,r;R,z,y,r;...;F,z,y,r;B,z,y,r;O,z,y,r"     R road wheel · F / B front / back end · O roller
	  GearX = the wheels' centre line (x) · GearW = the track's width · GearPaint = the hull colour
	  GearDrive = "F" or "B": which end is the driving sprocket (toothed); the other is the idler
	GearKit.Parse(track) -> list of wheels; GearKit.Pieces(kind, r, w, paint, drive) -> the parts of one wheel as
	{ Size, Shape, Color, Material, Off } with Off relative to the wheel centre (axle along X). TankFX makes and
	turns them (only on tanks close to the camera, together with the link-by-link tracks).
]]
local K = {}
local RUBBER = Color3.fromRGB(36, 36, 34)
local STEEL = Color3.fromRGB(72, 72, 70)
local CYL = Enum.PartType.Cylinder
local BLOCK = Enum.PartType.Block
local M, P = Enum.Material.SmoothPlastic, Enum.Material.SmoothPlastic
local function dark(c, k) return Color3.new(c.R * k, c.G * k, c.B * k) end

function K.Parse(track)
	local s = track:GetAttribute("Gear")
	if typeof(s) ~= "string" or s == "" then return nil end
	local list = {}
	for _, e in s:split(";") do
		local f = e:split(",")
		if #f >= 4 then
			table.insert(list, { Kind = f[1], Z = tonumber(f[2]), Y = tonumber(f[3]), R = tonumber(f[4]), DX = tonumber(f[5] or "") })
		end
	end
	return #list > 0 and list or nil
end

-- the pieces of one wheel. kind: "R" road wheel, "S" sprocket, "I" idler, "O" return roller
function K.Pieces(kind, r, w, paint, tyre)
	local RUBBER = tyre or RUBBER
	local out = {}
	local function add(size, shape, col, mat, off) table.insert(out, { Size = size, Shape = shape, Color = col, Material = mat, Off = off or CFrame.new() }) end
	local function disc(width, dia, col, mat, x) add(Vector3.new(width, dia, dia), CYL, col, mat, CFrame.new(x or 0, 0, 0)) end
	local function bolts(n, rad, width, size, col)
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			add(Vector3.new(width, size, size), CYL, col, M, CFrame.new(0, math.cos(a) * rad, math.sin(a) * rad))
		end
	end
	if kind == "R" then
		-- a pressed-steel road wheel with its rubber tyre, the dished centre, the hub and its cap
		disc(w, 2 * r, RUBBER, P)
		disc(w + 0.02, 1.62 * r, paint, M)
		disc(w + 0.035, 1.18 * r, dark(paint, 0.86), M)
		disc(w + 0.06, 0.52 * r, dark(paint, 0.74), M)
		disc(w + 0.09, 0.24 * r, STEEL, M)
		bolts(4, 0.38 * r, w + 0.075, math.max(0.035, 0.09 * r), STEEL)
	elseif kind == "S" then
		-- the drive sprocket: toothed rings either side of a dished centre
		local n = math.clamp(math.floor(2 * math.pi * r / 0.17 + 0.5), 10, 22)
		disc(w * 0.75, 1.62 * r, paint, M)
		disc(w * 0.8, 1.2 * r, dark(paint, 0.8), M)
		for k = 0, n - 1 do
			local a = k / n * math.pi * 2
			add(Vector3.new(w * 0.7, math.max(0.08, 0.2 * r), math.max(0.09, 0.26 * r)), BLOCK, paint, M,
				CFrame.Angles(a, 0, 0) * CFrame.new(0, 0.86 * r, 0))
		end
		disc(w * 0.85, 0.6 * r, dark(paint, 0.7), M)
		disc(w * 0.95, 0.3 * r, STEEL, M)
		bolts(6, 0.42 * r, w * 0.9, math.max(0.035, 0.08 * r), STEEL)
	elseif kind == "I" then
		-- the idler: an open wheel - a rim on eight spokes, the dark of the hull showing between them
		disc(w * 0.7, 2 * r, paint, P)
		disc(w * 0.72, 1.74 * r, Color3.fromRGB(28, 26, 24), P)
		for k = 0, 3 do
			add(Vector3.new(w * 0.86, 1.78 * r, math.max(0.05, 0.12 * r)), BLOCK, paint, P, CFrame.Angles(k * math.pi / 4, 0, 0))
		end
		disc(w * 0.92, 0.5 * r, paint, P)
		disc(w, 0.24 * r, dark(paint, 0.7), P)
	else
		-- a return roller: a small rubber-tyred wheel high up under the top run
		disc(w * 0.7, 2 * r, RUBBER, P)
		disc(w * 0.72, 1.2 * r, paint, M)
		disc(w * 0.78, 0.45 * r, STEEL, M)
		bolts(3, 0.36 * r, w * 0.76, math.max(0.03, 0.12 * r), STEEL)
	end
	return out
end
-- a road wheel copied from the model's own: N concentric rings, each standing out from the wheel's inner face by
-- the depth measured off the original mesh (GearRP) and in the colour measured off it (GearRC). Off is relative
-- to the wheel's centre on its INNER face; sx = which side (the face looks outward)
-- the measured colours were read off the lit, textured original: plain parts in the same light come out paler,
-- so the paint is taken down a shade; and a road wheel's rubber tyre is dark rubber whatever the light did to it
local RUBBER = Color3.fromRGB(34, 34, 33)
function K.Shade(c) return Color3.new(c.R * 0.72, c.G * 0.72, c.B * 0.72) end
function K.Rubber(c) return c:Lerp(RUBBER, 0.7) end
function K.Profiled(rpStr, rcStr, r, sx)
	local rp, rc = {}, {}
	for _, v in rpStr:split(",") do table.insert(rp, tonumber(v)) end
	for _, c in rcStr:split(";") do local f = c:split(","); table.insert(rc, K.Shade(Color3.fromRGB(tonumber(f[1]), tonumber(f[2]), tonumber(f[3])))) end
	local n = math.min(#rp, #rc)
	if n < 2 then return nil end
	rc[n] = K.Rubber(rc[n])
	-- (the steel rim just inside the tyre sits in the tyre's shadow: a darker band, so the tyre reads as a tyre)
	if n >= 3 then local c = rc[n - 1]; rc[n - 1] = Color3.new(c.R * 0.72, c.G * 0.72, c.B * 0.72) end
	-- each ring must stand at least a hair proud of the one outside it, or it would be hidden
	local w = {}
	w[n] = math.max(rp[n], 0.06)
	for k = n - 1, 1, -1 do w[k] = math.max(rp[k], w[k + 1] + 0.004) end
	local out = {}
	for k = n, 1, -1 do
		local d = 2 * r * k / n
		table.insert(out, { Size = Vector3.new(w[k], d, d), Shape = CYL, Color = rc[k], Material = P,
			Off = CFrame.new(sx * w[k] / 2, 0, 0) })
	end
	-- the bolt circle round the hub and the ring of lightening dimples in the disc, as on the original
	local nb = 8
	for b = 0, nb - 1 do
		local a = b / nb * math.pi * 2
		local bc = rc[2]
		table.insert(out, { Size = Vector3.new(w[2] + 0.025, r * 0.07, r * 0.07), Shape = CYL, Color = Color3.new(bc.R * 0.55, bc.G * 0.55, bc.B * 0.55), Material = P,
			Off = CFrame.new(sx * (w[2] + 0.025) / 2, math.cos(a) * r * 0.27, math.sin(a) * r * 0.27) })
	end
	local dc = rc[math.max(1, math.floor(n * 0.55))]
	for b = 0, 5 do
		local a = (b + 0.5) / 6 * math.pi * 2
		table.insert(out, { Size = Vector3.new(w[math.floor(n * 0.55)] + 0.012, r * 0.16, r * 0.16), Shape = CYL, Color = Color3.new(dc.R * 0.7, dc.G * 0.7, dc.B * 0.7), Material = P,
			Off = CFrame.new(sx * (w[math.floor(n * 0.55)] + 0.012) / 2, math.cos(a) * r * 0.5, math.sin(a) * r * 0.5) })
	end
	-- the hub cap and its bolts, in the hub's own colour
	local hub = rc[1]
	table.insert(out, { Size = Vector3.new(w[1] + 0.02, r * 0.2, r * 0.2), Shape = CYL, Color = Color3.new(hub.R * 0.8, hub.G * 0.8, hub.B * 0.8), Material = M, Off = CFrame.new(sx * (w[1] + 0.02) / 2, 0, 0) })
	return out
end
-- modelled running gear (ReplicatedStorage.Squads.WheelMeshes, made in Blender): one family's road wheel, sprocket,
-- idler and return roller, each a painted steel mesh (<Set>_<Part>_P) and, for the tyred ones, a rubber tyre mesh
-- (_T). Their sizes are in wheel diameters (SX = width across, SY / SZ = height), CX = the mesh's centre off the
-- wheel's centre along the axle; the detailed face looks along -X, so it is turned to face outward on the right.
local WheelMeshes = game:GetService("ReplicatedStorage"):WaitForChild("Squads"):FindFirstChild("WheelMeshes")
local PART = { R = "Road", S = "Sprocket", I = "Idler", O = "Roller" }
function K.HasSet(set)
	return WheelMeshes ~= nil and set ~= nil and WheelMeshes:FindFirstChild(set .. "_Road_P") ~= nil
end
function K.MeshPieces(set, kind, r, w, paint, tyre, sx)
	if not K.HasSet(set) then return nil end
	local base = set .. "_" .. (PART[kind] or "Road")
	local turn = CFrame.Angles(0, sx > 0 and math.pi or 0, 0)
	local out = {}
	for _, suf in { "_P", "_T" } do
		local src = WheelMeshes:FindFirstChild(base .. suf)
		if src then
			local col = suf == "_T" and (tyre or RUBBER) or paint
			table.insert(out, { Mesh = src, Size = Vector3.new(src:GetAttribute("SX") * w, src:GetAttribute("SY") * 2 * r, src:GetAttribute("SZ") * 2 * r),
				Color = col, Material = Enum.Material.SmoothPlastic, Off = turn * CFrame.new(src:GetAttribute("CX") * w, 0, 0) })
		end
	end
	return #out > 0 and out or nil
end
return K
