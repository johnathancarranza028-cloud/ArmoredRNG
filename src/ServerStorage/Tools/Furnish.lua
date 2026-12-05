--[[
	Furnish — fills the empty single rooms of small enterable buildings (izbas, barns, huts, Quonsets) that
	InteriorBuilder left bare: furniture set back against the walls, kept clear of the door, a table in the middle
	when there's room. What goes in depends on the front:
	  Russia : the big whitewashed Russian stove, a plank bed, table and bench, a dresser, an icon shelf
	  Pacific: canvas cots, footlockers, a radio table, crates, jerrycans and a fuel drum
	  other  : a bed, table and chairs, a cupboard, crates and a barrel
	F.Run(areaId, minPieces) -> number furnished.  Pieces go in the building's Interior model (so Destruction
	throws them about like the rest), tagged _Furnish so a re-run replaces them.
]]
local F = {}
local M = Enum.Material
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local WOOD, DARK, PALE = C(112, 82, 54), C(72, 52, 36), C(150, 120, 84)

local function part(parent, name, size, cf, col, mat, shape, collide)
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.CanCollide = collide == true; p.CanTouch = false; p.CanQuery = collide == true
	p.CastShadow = math.max(size.X, size.Y, size.Z) > 0.8
	p:SetAttribute("_Furnish", true)
	p.Parent = parent
	return p
end
local ROT = CFrame.Angles(0, 0, math.rad(90))   -- cylinder axis up

-- each piece: { w = width along the wall, d = depth out from it, h = height, build(parent, cf) } with cf at the
-- piece's floor centre, -Z facing into the room
local P = {}
P.Stove = { w = 2.2, d = 2.0, h = 2.6, build = function(m, cf, r)
	local white = C(222, 216, 202)
	part(m, "Stove", Vector3.new(2.2, 1.9, 2.0), cf * CFrame.new(0, 0.95, 0), white, M.Plaster, nil, true)
	part(m, "Stove", Vector3.new(1.5, 0.6, 1.4), cf * CFrame.new(0.3, 2.2, 0.2), white, M.Plaster, nil, true)
	part(m, "Hearth", Vector3.new(0.8, 0.6, 0.1), cf * CFrame.new(-0.3, 1.0, -1.01), C(22, 18, 16), M.SmoothPlastic)
	part(m, "Embers", Vector3.new(0.6, 0.12, 0.08), cf * CFrame.new(-0.3, 0.76, -0.98), C(255, 120, 40), M.Neon)
	part(m, "Flue", Vector3.new(0.5, 3, 0.5), cf * CFrame.new(0.6, 3.6, 0.5), white:Lerp(C(0, 0, 0), 0.15), M.Plaster)
	part(m, "Pot", Vector3.new(0.35, 0.4, 0.4), cf * CFrame.new(-0.6, 2.1, -0.6) * ROT, C(40, 38, 36), M.Metal, Enum.PartType.Cylinder)
end }
P.PlankBed = { w = 2.4, d = 1.3, h = 1.2, build = function(m, cf, r)
	part(m, "Bed", Vector3.new(2.4, 0.15, 1.3), cf * CFrame.new(0, 0.6, 0), WOOD, M.WoodPlanks, nil, true)
	for _, x in { -1.1, 1.1 } do for _, z in { -0.55, 0.55 } do part(m, "Leg", Vector3.new(0.12, 0.55, 0.12), cf * CFrame.new(x, 0.28, z), DARK, M.Wood) end end
	local quilt = ({ C(140, 40, 36), C(60, 76, 110), C(120, 100, 50) })[r:NextInteger(1, 3)]
	part(m, "Quilt", Vector3.new(1.8, 0.14, 1.2), cf * CFrame.new(0.25, 0.74, 0), quilt, M.Fabric)
	part(m, "Pillow", Vector3.new(0.45, 0.16, 0.8), cf * CFrame.new(-0.9, 0.76, 0), C(220, 214, 196), M.Fabric)
end }
P.Cot = { w = 2.4, d = 1.0, h = 0.9, build = function(m, cf, r)
	part(m, "Cot", Vector3.new(2.3, 0.1, 0.9), cf * CFrame.new(0, 0.5, 0), C(96, 104, 70), M.Fabric, nil, true)
	for _, z in { -0.45, 0.45 } do part(m, "Rail", Vector3.new(2.4, 0.08, 0.08), cf * CFrame.new(0, 0.5, z), C(70, 60, 44), M.Wood) end
	for _, x in { -1.0, 1.0 } do part(m, "Leg", Vector3.new(0.08, 0.5, 0.95), cf * CFrame.new(x, 0.25, 0) * CFrame.Angles(math.rad(20), 0, 0), C(70, 60, 44), M.Wood) end
	part(m, "Blanket", Vector3.new(1.3, 0.08, 0.86), cf * CFrame.new(0.4, 0.58, 0), C(84, 80, 64), M.Fabric)
end }
P.Table = { w = 1.8, d = 1.1, h = 1.3, centre = true, build = function(m, cf, r)
	part(m, "Table", Vector3.new(1.8, 0.12, 1.1), cf * CFrame.new(0, 1.0, 0), WOOD, M.Wood, nil, true)
	for _, x in { -0.78, 0.78 } do for _, z in { -0.44, 0.44 } do part(m, "Leg", Vector3.new(0.12, 0.95, 0.12), cf * CFrame.new(x, 0.48, z), DARK, M.Wood) end end
	part(m, "Bottle", Vector3.new(0.35, 0.14, 0.14), cf * CFrame.new(0.4, 1.24, 0.1) * ROT, C(40, 70, 46), M.Glass, Enum.PartType.Cylinder)
	part(m, "Plate", Vector3.new(0.03, 0.4, 0.4), cf * CFrame.new(-0.35, 1.075, -0.15) * ROT, C(226, 222, 210), M.SmoothPlastic, Enum.PartType.Cylinder)
	part(m, "Bread", Vector3.new(0.3, 0.16, 0.2), cf * CFrame.new(-0.35, 1.16, -0.15), C(170, 120, 70), M.SmoothPlastic)
	-- a bench / chairs either side
	for _, z in { -0.9, 0.9 } do
		part(m, "Bench", Vector3.new(1.6, 0.1, 0.4), cf * CFrame.new(0, 0.6, z), PALE, M.Wood, nil, true)
		for _, x in { -0.65, 0.65 } do part(m, "Leg", Vector3.new(0.1, 0.55, 0.3), cf * CFrame.new(x, 0.28, z), DARK, M.Wood) end
	end
end }
P.Dresser = { w = 1.5, d = 0.6, h = 2.2, build = function(m, cf, r)
	part(m, "Dresser", Vector3.new(1.5, 1.0, 0.6), cf * CFrame.new(0, 0.5, 0), DARK, M.Wood, nil, true)
	part(m, "Hutch", Vector3.new(1.5, 1.1, 0.35), cf * CFrame.new(0, 1.55, 0.12), DARK, M.Wood, nil, true)
	for _, y in { 1.25, 1.75 } do
		for k = -2, 2 do part(m, "Jar", Vector3.new(0.22, 0.18, 0.18), cf * CFrame.new(k * 0.26, y + 0.11, -0.12) * ROT, ({ C(200, 190, 160), C(80, 110, 140), C(160, 90, 60) })[r:NextInteger(1, 3)], M.Glass, Enum.PartType.Cylinder) end
	end
	for _, x in { -0.36, 0.36 } do part(m, "Drawer", Vector3.new(0.6, 0.35, 0.04), cf * CFrame.new(x, 0.65, -0.31), WOOD, M.Wood) end
end }
P.Icon = { w = 0.8, d = 0.3, h = 2.4, build = function(m, cf, r)
	part(m, "IconShelf", Vector3.new(0.8, 0.08, 0.3), cf * CFrame.new(0, 1.9, 0), DARK, M.Wood)
	part(m, "Icon", Vector3.new(0.5, 0.65, 0.05), cf * CFrame.new(0, 2.27, 0.08), C(200, 160, 60), M.Foil)
	part(m, "Lamp", Vector3.new(0.12, 0.12, 0.12), cf * CFrame.new(0, 2.0, -0.08), C(255, 90, 50), M.Neon)
	part(m, "Towel", Vector3.new(0.9, 0.9, 0.04), cf * CFrame.new(0, 2.35, 0.13), C(232, 226, 210), M.Fabric)
end }
P.Cupboard = { w = 1.4, d = 0.7, h = 2.3, build = function(m, cf, r)
	part(m, "Cupboard", Vector3.new(1.4, 2.2, 0.7), cf * CFrame.new(0, 1.1, 0), DARK, M.Wood, nil, true)
	for _, x in { -0.35, 0.35 } do part(m, "CupboardDoor", Vector3.new(0.64, 1.9, 0.04), cf * CFrame.new(x, 1.15, -0.36), WOOD, M.Wood) end
end }
P.Crates = { w = 1.6, d = 1.0, h = 1.8, build = function(m, cf, r)
	local function crate(o, s, rot)
		part(m, "Crate", Vector3.one * s, cf * CFrame.new(o) * CFrame.Angles(0, rot, 0), PALE:Lerp(DARK, r:NextNumber() * 0.4), M.WoodPlanks, nil, true)
	end
	crate(Vector3.new(-0.4, 0.45, 0), 0.9, 0.05); crate(Vector3.new(0.5, 0.4, 0.05), 0.8, -0.1); crate(Vector3.new(-0.3, 1.3, 0.05), 0.75, 0.3)
end }
P.Barrel = { w = 0.9, d = 0.9, h = 1.2, build = function(m, cf, r)
	part(m, "Barrel", Vector3.new(1.15, 0.85, 0.85), cf * CFrame.new(0, 0.575, 0) * ROT, WOOD, M.WoodPlanks, Enum.PartType.Cylinder, true)
	for _, y in { 0.2, 0.95 } do part(m, "Hoop", Vector3.new(0.07, 0.88, 0.88), cf * CFrame.new(0, y, 0) * ROT, C(50, 48, 44), M.Metal, Enum.PartType.Cylinder) end
end }
P.Footlocker = { w = 1.1, d = 0.6, h = 0.6, build = function(m, cf, r)
	part(m, "Footlocker", Vector3.new(1.1, 0.55, 0.6), cf * CFrame.new(0, 0.28, 0), C(64, 78, 52), M.Wood, nil, true)
	part(m, "Hasp", Vector3.new(0.12, 0.14, 0.04), cf * CFrame.new(0, 0.4, -0.31), C(150, 140, 110), M.Metal)
end }
P.Radio = { w = 1.4, d = 0.8, h = 1.6, build = function(m, cf, r)
	part(m, "RadioTable", Vector3.new(1.4, 0.1, 0.8), cf * CFrame.new(0, 0.95, 0), WOOD, M.Wood, nil, true)
	for _, x in { -0.62, 0.62 } do for _, z in { -0.32, 0.32 } do part(m, "Leg", Vector3.new(0.1, 0.9, 0.1), cf * CFrame.new(x, 0.45, z), DARK, M.Wood) end end
	part(m, "Radio", Vector3.new(0.8, 0.5, 0.45), cf * CFrame.new(0, 1.25, 0.1), C(70, 78, 60), M.Metal)
	part(m, "Dial", Vector3.new(0.05, 0.14, 0.14), cf * CFrame.new(-0.2, 1.3, -0.13) * CFrame.Angles(0, math.rad(90), 0), C(230, 220, 170), M.SmoothPlastic, Enum.PartType.Cylinder)
	part(m, "Lamp", Vector3.new(0.06, 0.06, 0.06), cf * CFrame.new(0.2, 1.38, -0.13), C(120, 255, 120), M.Neon)
	part(m, "Aerial", Vector3.new(0.04, 1.0, 0.04), cf * CFrame.new(0.32, 1.95, 0.25), C(40, 40, 40), M.Metal)
end }
P.Jerrycans = { w = 1.2, d = 0.6, h = 0.8, build = function(m, cf, r)
	for k = -1, 1 do part(m, "Jerrycan", Vector3.new(0.32, 0.72, 0.52), cf * CFrame.new(k * 0.38, 0.36, 0), C(70, 84, 52), M.Metal, nil, true) end
end }
P.Drum = { w = 1.0, d = 1.0, h = 1.4, build = function(m, cf, r)
	part(m, "Drum", Vector3.new(1.3, 0.9, 0.9), cf * CFrame.new(0, 0.65, 0) * ROT, ({ C(120, 44, 36), C(66, 74, 48) })[r:NextInteger(1, 2)], M.Metal, Enum.PartType.Cylinder, true)
end }

-- ---- Japan: a tatami house - low furniture, everything at floor level ----
local TATAMI, HERI, KIRI = C(196, 184, 132), C(44, 40, 34), C(150, 116, 80)
P.Tansu = { w = 1.6, d = 0.7, h = 1.9, build = function(m, cf, r)
	-- a stepped chest of drawers (kaidan-dansu) in dark wood with iron pulls
	part(m, "Tansu", Vector3.new(1.6, 1.0, 0.7), cf * CFrame.new(0, 0.5, 0), KIRI:Lerp(DARK, 0.4), M.Wood, nil, true)
	part(m, "Tansu", Vector3.new(0.9, 0.8, 0.7), cf * CFrame.new(0.35, 1.4, 0), KIRI:Lerp(DARK, 0.4), M.Wood, nil, true)
	for _, y in { 0.3, 0.72 } do for _, x in { -0.4, 0.4 } do part(m, "Drawer", Vector3.new(0.7, 0.34, 0.04), cf * CFrame.new(x, y, -0.36), KIRI, M.Wood); part(m, "Pull", Vector3.new(0.16, 0.05, 0.05), cf * CFrame.new(x, y, -0.39), C(30, 30, 30), M.Metal) end end
	part(m, "Drawer", Vector3.new(0.8, 0.6, 0.04), cf * CFrame.new(0.35, 1.4, -0.36), KIRI, M.Wood)
end }
P.Butsudan = { w = 1.0, d = 0.6, h = 1.8, build = function(m, cf, r)
	-- the family altar: a black-lacquered cabinet, doors open on gilt, a candle and an incense bowl
	part(m, "Butsudan", Vector3.new(1.0, 1.5, 0.6), cf * CFrame.new(0, 0.75, 0), C(24, 20, 18), M.SmoothPlastic, nil, true)
	part(m, "Gilt", Vector3.new(0.7, 0.9, 0.04), cf * CFrame.new(0, 0.95, -0.29), C(190, 150, 60), M.Foil)
	for _, x in { -0.55, 0.55 } do part(m, "AltarDoor", Vector3.new(0.04, 1.0, 0.5), cf * CFrame.new(x, 0.95, -0.5) * CFrame.Angles(0, x > 0 and 0.6 or -0.6, 0), C(24, 20, 18), M.SmoothPlastic) end
	part(m, "Candle", Vector3.new(0.05, 0.2, 0.05), cf * CFrame.new(-0.2, 0.6, -0.36), C(236, 232, 220), M.SmoothPlastic)
	part(m, "Incense", Vector3.new(0.12, 0.16, 0.16), cf * CFrame.new(0.15, 0.58, -0.36) * ROT, C(90, 80, 70), M.Metal, Enum.PartType.Cylinder)
end }
P.Futon = { w = 2.2, d = 1.3, h = 0.4, build = function(m, cf, r)
	-- a futon laid out on the tatami, quilt and buckwheat pillow
	part(m, "Shikibuton", Vector3.new(2.0, 0.12, 1.1), cf * CFrame.new(0, 0.06, 0), C(226, 222, 208), M.Fabric)
	local q = ({ C(60, 70, 110), C(130, 50, 46), C(90, 104, 74), C(150, 120, 70) })[r:NextInteger(1, 4)]
	part(m, "Kakebuton", Vector3.new(1.5, 0.16, 1.15), cf * CFrame.new(0.25, 0.2, 0), q, M.Fabric)
	part(m, "Makura", Vector3.new(0.35, 0.14, 0.6), cf * CFrame.new(-0.8, 0.19, 0), C(200, 190, 160), M.Fabric)
end }
P.FutonStack = { w = 1.3, d = 0.8, h = 1.0, build = function(m, cf, r)
	for k = 0, 2 do part(m, "Futon", Vector3.new(1.2, 0.26, 0.75), cf * CFrame.new(0, 0.13 + k * 0.27, 0), ({ C(226, 222, 208), C(60, 70, 110), C(150, 120, 70) })[k + 1], M.Fabric, nil, k == 0) end
end }
P.Hibachi = { w = 0.9, d = 0.9, h = 0.8, build = function(m, cf, r)
	-- the charcoal brazier with a kettle on its trivet
	part(m, "Hibachi", Vector3.new(0.6, 0.8, 0.8), cf * CFrame.new(0, 0.3, 0) * ROT, C(70, 84, 96), M.Glass, Enum.PartType.Cylinder, true)
	part(m, "Ash", Vector3.new(0.04, 0.66, 0.66), cf * CFrame.new(0, 0.6, 0) * ROT, C(170, 166, 158), M.Sand, Enum.PartType.Cylinder)
	part(m, "Embers", Vector3.new(0.05, 0.22, 0.22), cf * CFrame.new(0, 0.62, 0) * ROT, C(255, 110, 40), M.Neon, Enum.PartType.Cylinder)
	part(m, "Kettle", Vector3.new(0.3, 0.34, 0.34), cf * CFrame.new(0, 0.82, 0) * ROT, C(34, 32, 30), M.Metal, Enum.PartType.Cylinder)
end }
P.Byobu = { w = 2.2, d = 0.5, h = 1.6, build = function(m, cf, r)
	-- a folding screen, four leaves zig-zagged, painted gold and ink
	for k = 0, 3 do
		local a = (k % 2 == 0) and 0.35 or -0.35
		part(m, "Byobu", Vector3.new(0.55, 1.5, 0.04), cf * CFrame.new(-0.82 + k * 0.55, 0.75, 0) * CFrame.Angles(0, a, 0), ({ C(196, 164, 90), C(176, 150, 96) })[k % 2 + 1], M.Fabric)
	end
end }
P.Scroll = { w = 1.4, d = 0.7, h = 2.2, build = function(m, cf, r)
	-- the tokonoma: a raised alcove floor, a hanging scroll and a flower vase
	part(m, "Tokonoma", Vector3.new(1.4, 0.16, 0.7), cf * CFrame.new(0, 0.08, 0), KIRI:Lerp(DARK, 0.3), M.Wood, nil, true)
	part(m, "Kakejiku", Vector3.new(0.5, 1.2, 0.03), cf * CFrame.new(0, 1.35, 0.32), C(232, 226, 206), M.Fabric)
	part(m, "Mounting", Vector3.new(0.6, 0.06, 0.05), cf * CFrame.new(0, 1.97, 0.32), C(70, 50, 34), M.Wood)
	part(m, "Ink", Vector3.new(0.06, 0.7, 0.01), cf * CFrame.new(0.05, 1.35, 0.30), C(30, 28, 26), M.SmoothPlastic)
	part(m, "Vase", Vector3.new(0.4, 0.16, 0.16), cf * CFrame.new(-0.35, 0.36, 0) * ROT, C(90, 110, 120), M.Glass, Enum.PartType.Cylinder)
	part(m, "Branch", Vector3.new(0.04, 0.5, 0.04), cf * CFrame.new(-0.33, 0.75, 0) * CFrame.Angles(0, 0, 0.3), C(70, 50, 34), M.Wood)
end }
P.ShopCounter = { w = 2.4, d = 0.8, h = 1.4, build = function(m, cf, r)
	-- a shop's counter with goods: sacks of rice, sake bottles, bolts of cloth or tins
	part(m, "Counter", Vector3.new(2.4, 1.0, 0.8), cf * CFrame.new(0, 0.5, 0), KIRI:Lerp(DARK, 0.25), M.WoodPlanks, nil, true)
	local kind = r:NextInteger(1, 3)
	for k = -2, 2 do
		if kind == 1 then part(m, "Bottle", Vector3.new(0.4, 0.14, 0.14), cf * CFrame.new(k * 0.4, 1.2, 0.1) * ROT, C(60, 80, 56), M.Glass, Enum.PartType.Cylinder)
		elseif kind == 2 then part(m, "Cloth", Vector3.new(0.34, 0.2, 0.6), cf * CFrame.new(k * 0.42, 1.1, 0), ({ C(60, 70, 110), C(150, 60, 50), C(210, 200, 170) })[r:NextInteger(1, 3)], M.Fabric)
		else part(m, "Sack", Vector3.new(0.4, 0.5, 0.4), cf * CFrame.new(k * 0.44, 1.25, 0), C(200, 186, 150), M.Fabric) end
	end
end }
P.Chabudai = { w = 1.3, d = 1.3, h = 0.6, centre = true, build = function(m, cf, r)
	-- the low round table, a teapot and cups, and zabuton cushions round it
	part(m, "Chabudai", Vector3.new(0.08, 1.2, 1.2), cf * CFrame.new(0, 0.5, 0) * ROT, KIRI, M.Wood, Enum.PartType.Cylinder, true)
	for _, x in { -0.35, 0.35 } do for _, z in { -0.35, 0.35 } do part(m, "Leg", Vector3.new(0.08, 0.46, 0.08), cf * CFrame.new(x, 0.23, z), DARK, M.Wood) end end
	part(m, "Teapot", Vector3.new(0.18, 0.22, 0.22), cf * CFrame.new(0.15, 0.63, 0) * ROT, C(50, 44, 40), M.Metal, Enum.PartType.Cylinder)
	for k = 0, 1 do part(m, "Cup", Vector3.new(0.1, 0.1, 0.1), cf * CFrame.new(-0.2, 0.59, -0.2 + k * 0.4) * ROT, C(226, 222, 210), M.SmoothPlastic, Enum.PartType.Cylinder) end
	for a = 0, 3 do local d = CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.new(0, 0.05, -1.05); part(m, "Zabuton", Vector3.new(0.6, 0.1, 0.6), cf * d, ({ C(140, 60, 56), C(60, 74, 110) })[a % 2 + 1], M.Fabric) end
end }
-- the tatami floor: rush mats laid over the boards, the black cloth edges (heri) where they meet
function F.Tatami(int, room, W, D)
	part(int, "Tatami", Vector3.new(W - 0.2, 0.08, D - 0.2), room * CFrame.new(0, 0.04, 0), TATAMI, M.Fabric)
	for x = -W / 2 + 1.8, W / 2 - 0.5, 1.8 do part(int, "Heri", Vector3.new(0.08, 0.02, D - 0.2), room * CFrame.new(x, 0.09, 0), HERI, M.Fabric) end
	for z = -D / 2 + 0.9, D / 2 - 0.4, 0.9 * 2 do part(int, "Heri", Vector3.new(W - 0.2, 0.02, 0.08), room * CFrame.new(0, 0.09, z), HERI, M.Fabric) end
end
local THEMES = {
	Russia = { "Stove", "PlankBed", "Dresser", "Icon", "Barrel", "Crates" },
	Pacific = { "Cot", "Cot", "Radio", "Footlocker", "Crates", "Jerrycans", "Drum" },
	Other = { "PlankBed", "Cupboard", "Crates", "Barrel", "Dresser" },
	-- a Japanese home or shop: tatami floor, low table in the middle
	Japan = { "Tansu", "Butsudan", "Futon", "FutonStack", "Hibachi", "Byobu", "Scroll" },
	JapanShop = { "ShopCounter", "Tansu", "Crates", "Barrel", "Hibachi" },
	-- a Filipino house: a Catholic home altar, a bed, a cupboard and a dresser, the table in the middle
	Filipino = { "Icon", "PlankBed", "Cupboard", "Dresser", "Crates" },
}
local AREA_THEME = { Kursk = "Russia", Moscow = "Russia", Stalingrad = "Russia", Leningrad = "Russia",
	Pacific = "Pacific", NewGuinea = "Pacific", Okinawa = "Pacific", JSaipan = "Pacific" }
AREA_THEME.JLuzon = "Filipino"
AREA_THEME.JKyushu = "Japan"; AREA_THEME.JNagasaki = "Japan"; AREA_THEME.JHiroshima = "Japan"; AREA_THEME.JTokyo = "Japan"
AREA_THEME.JIwoJima = "Pacific"
AREA_THEME.JLeyte = "Filipino"
AREA_THEME.JPeleliu = "Pacific"

-- the room: inside the shell walls, floor at the bottom of the walls
local function roomOf(b)
	local shell = b:FindFirstChild("Shell")
	if not shell then return end
	local ok, cf, size = pcall(function() return shell:GetBoundingBox() end)
	if not ok then return end
	local floorY = math.huge
	for _, p in shell:GetDescendants() do if p:IsA("BasePart") then floorY = math.min(floorY, p.Position.Y - p.Size.Y / 2) end end
	-- an interior floor slab sits on that
	local int = b:FindFirstChild("Interior")
	if int then
		for _, p in int:GetChildren() do
			if p:IsA("BasePart") and (p.Name == "Floor" or p.Name == "Floorboards") then
				local top = p.Position.Y + p.Size.Y / 2
				if top > floorY and top < floorY + 1.2 then floorY = top end
			end
		end
	end
	-- BuildingPolish's plinth is a solid course under the whole footprint: inside, it is the floor
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Plinth" then
			local top = p.Position.Y + p.Size.Y / 2
			if top > floorY and top < floorY + 1.2 then floorY = top end
		end
	end
	local T = 0.75
	return CFrame.new(cf.Position.X, floorY, cf.Position.Z) * cf.Rotation, size.X - T * 2, size.Z - T * 2, (cf.Position.Y + size.Y / 2) - floorY
end

function F.FurnishOne(b, theme, seed, level, levelH, keepOld)
	local room, W, D, H = roomOf(b)
	if room and level then room = CFrame.new(room.Position.X, level, room.Position.Z) * room.Rotation; H = levelH or H end
	if not room or W < 2.5 or D < 2.5 or H < 1.8 then return 0 end
	local int = b:FindFirstChild("Interior") or Instance.new("Model")
	int.Name = "Interior"; int.Parent = b
	if not keepOld then for _, p in int:GetChildren() do if p:GetAttribute("_Furnish") then p:Destroy() end end end
	local r = Random.new(seed)
	local door = b:FindFirstChild("Door")
	local doorL = door and room:PointToObjectSpace(door.Position)
	local used = {}
	-- the stairs (and the landing in front of them) stay clear
	for _, p in int:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Stairs" then
			local l = room:PointToObjectSpace(p.Position)
			if math.abs(l.Y) < 6 then
				local hx, hz = p.Size.X / 2 + 1, p.Size.Z / 2 + 1
				local rx = math.abs(room.Rotation:VectorToObjectSpace(p.CFrame.RightVector).X) > 0.5
				if not rx then hx, hz = hz, hx end
				table.insert(used, { l.X - hx, l.X + hx, l.Z - hz, l.Z + hz })
			end
		end
	end
	local function free(x0, x1, z0, z1)
		if doorL and doorL.X > x0 - 1.6 and doorL.X < x1 + 1.6 and doorL.Z > z0 - 1.8 and doorL.Z < z1 + 1.8 then return false end
		for _, u in used do if x0 < u[2] and x1 > u[1] and z0 < u[4] and z1 > u[3] then return false end end
		return true
	end
	local kindN = b:GetAttribute("Architect")
	if theme == "Japan" and not level and (kindN == "ShowaBlock" or (kindN == "Machiya" and r:NextNumber() < 0.5)) then theme = "JapanShop" end
	if theme == "Japan" then F.Tatami(int, room, W, D) end
	local list = table.clone(THEMES[theme] or THEMES.Other)
	-- a big room gets the set twice over, so it doesn't stand half empty
	if W * D > 60 then for _, n in table.clone(list) do if n ~= "Stove" and n ~= "Butsudan" and n ~= "Scroll" and n ~= "ShopCounter" then table.insert(list, n) end end end
	-- Japanese rooms: the walls are sliding paper screens (shoji) and painted fusuma in wooden frames, a
	-- lattice transom (ranma) over them, and a paper andon lamp in a corner
	if theme == "Japan" or theme == "JapanShop" then
		local FR, PAPER, FUSUMA = C(70, 50, 34), C(230, 224, 202), ({ C(196, 186, 150), C(170, 176, 150), C(186, 170, 140) })[r:NextInteger(1, 3)]
		local ph = math.min(H - 0.5, 2.6)
		for wi, w in { { Vector3.new(0, 0, D / 2), W, 0 }, { Vector3.new(0, 0, -D / 2), W, math.pi }, { Vector3.new(W / 2, 0, 0), D, -math.pi / 2 }, { Vector3.new(-W / 2, 0, 0), D, math.pi / 2 } } do
			local n = math.max(1, math.floor(w[2] / 1.7))
			local pw = w[2] / n
			local face = room * CFrame.new(w[1]) * CFrame.Angles(0, w[3], 0) * CFrame.new(0, 0, -0.03)
			local shoji = (wi % 2 == 0) == (theme == "JapanShop")
			for k = 0, n - 1 do
				local x = -w[2] / 2 + (k + 0.5) * pw
				local c = face * CFrame.new(x, ph / 2 + 0.1, 0)
				local wp = c.Position
				if not (doorL and (room:PointToObjectSpace(wp) - Vector3.new(doorL.X, room:PointToObjectSpace(wp).Y, doorL.Z)).Magnitude < 1.6) then
					part(int, shoji and "Shoji" or "Fusuma", Vector3.new(pw - 0.12, ph, 0.03), c, shoji and PAPER or FUSUMA, M.Fabric)
					part(int, "Stile", Vector3.new(0.08, ph, 0.05), c * CFrame.new(pw / 2 - 0.04, 0, 0), FR, M.Wood)
					if shoji then
						for _, y in { -ph / 4, ph / 4 } do part(int, "Kumiko", Vector3.new(pw - 0.12, 0.04, 0.05), c * CFrame.new(0, y, 0), FR, M.Wood) end
						part(int, "Kumiko", Vector3.new(0.04, ph, 0.05), c, FR, M.Wood)
					else
						part(int, "Hikite", Vector3.new(0.1, 0.1, 0.05), c * CFrame.new(pw / 2 - 0.25, 0, 0), C(40, 36, 30), M.Metal)
					end
				end
			end
			-- the lintel (kamoi) and the lattice transom above it
			part(int, "Kamoi", Vector3.new(w[2], 0.12, 0.06), face * CFrame.new(0, ph + 0.16, 0), FR, M.Wood)
			if H - ph > 0.9 then
				for k = 0, math.floor(w[2] / 0.5) - 1 do part(int, "Ranma", Vector3.new(0.05, 0.45, 0.04), face * CFrame.new(-w[2] / 2 + 0.25 + k * 0.5, ph + 0.48, 0), FR, M.Wood) end
			end
		end
		local corner = room * CFrame.new(W / 2 - 0.6, 0, D / 2 - 0.6)
		part(int, "AndonFoot", Vector3.new(0.4, 0.1, 0.4), corner * CFrame.new(0, 0.05, 0), FR, M.Wood)
		part(int, "Andon", Vector3.new(0.38, 0.6, 0.38), corner * CFrame.new(0, 0.45, 0), C(255, 226, 170), M.Neon).Transparency = 0.35
		table.insert(used, { W / 2 - 1, W / 2, D / 2 - 1, D / 2 })
	end
	-- (the stove always first, if it's a Russian house)
	for i = #list, 2, -1 do if list[i] ~= "Stove" then local j = r:NextInteger(2, i); list[i], list[j] = list[j], list[i] end end
	local placed = 0
	-- wall slots: each wall, sliding along it
	local walls = {
		{ o = Vector3.new(0, 0, D / 2), along = Vector3.xAxis, len = W, yaw = 0 },            -- piece's back to +Z wall, faces -Z
		{ o = Vector3.new(0, 0, -D / 2), along = Vector3.xAxis, len = W, yaw = math.pi },
		{ o = Vector3.new(W / 2, 0, 0), along = Vector3.zAxis, len = D, yaw = -math.pi / 2 },
		{ o = Vector3.new(-W / 2, 0, 0), along = Vector3.zAxis, len = D, yaw = math.pi / 2 },
	}
	for _, name in list do
		local piece = P[name]
		if piece.h > H - 0.2 then continue end
		local done = false
		for attempt = 1, 16 do
			local wl = walls[r:NextInteger(1, 4)]
			if wl.len < piece.w + 0.2 then continue end
			local u = r:NextNumber(-(wl.len - piece.w) / 2, (wl.len - piece.w) / 2)
			local inward = -wl.o.Unit
			local c = wl.o + wl.along * u + inward * (piece.d / 2 + 0.05)
			local hx = (wl.along == Vector3.xAxis) and piece.w / 2 or piece.d / 2
			local hz = (wl.along == Vector3.xAxis) and piece.d / 2 or piece.w / 2
			if free(c.X - hx, c.X + hx, c.Z - hz, c.Z + hz) then
				table.insert(used, { c.X - hx, c.X + hx, c.Z - hz, c.Z + hz })
				piece.build(int, room * CFrame.new(c) * CFrame.Angles(0, wl.yaw, 0), r)
				placed += 1; done = true
				break
			end
		end
	end
	-- the table in the middle when there's room
	if W > 4.5 and D > 4.5 and theme ~= "Pacific" then
		local t = (theme == "Japan") and P.Chabudai or P.Table
		if free(-t.w / 2 - 0.2, t.w / 2 + 0.2, -1.2, 1.2) then t.build(int, room * CFrame.new(r:NextNumber(-0.3, 0.3), 0, r:NextNumber(-0.3, 0.3)) * CFrame.Angles(0, r:NextNumber(-0.15, 0.15), 0), r); placed += 1 end
	end
	return placed
end

local WESTERN = { Headboard = true, BedFrame = true, Mattress = true, Pillow = true, ChairSeat = true, ChairBack = true, ChairBase = true,
	Table = true, TableLeg = true, Wardrobe = true, WardrobeSeam = true, Knob = true, Dresser = true, Drawer = true, Wallpaper = true,
	Picture = true, Rug = true, Stove = true, StoveDoor = true, StovePipe = true, Shelf = true, Book = true, Bottle = true, Blanket = true }
local TRADITIONAL = { Machiya = true, Minka = true, Kura = true }
function F.Japanify(b, seed)
	local int = b:FindFirstChild("Interior"); if not int then return 0 end
	for _, p in int:GetDescendants() do if p:IsA("BasePart") and WESTERN[p.Name] and not p:GetAttribute("_Furnish") then p:Destroy() end end
	for _, p in int:GetChildren() do if p:GetAttribute("_Furnish") then p:Destroy() end end
	local room = roomOf(b); if not room then return 0 end
	local _, _, _, Htot = roomOf(b)
	local levels = { room.Position.Y }
	for _, p in int:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "Floor" or p.Name == "Floorboards") and p.Position.Y + p.Size.Y / 2 > room.Position.Y - 0.05 then
			local top = p.Position.Y + p.Size.Y / 2
			-- (floors within a step of each other are one storey: furnish on the highest of them)
			local new = true
			for i, l in levels do if math.abs(l - top) < 1.5 then new = false; levels[i] = math.max(l, top) end end
			if new then table.insert(levels, top) end
		end
	end
	table.sort(levels)
	local n = 0
	for k, y in levels do
		local h = (levels[k + 1] or (room.Position.Y + Htot)) - y - 0.3
		local theme = (k == 1 and (b:GetAttribute("Architect") == "Machiya") and (seed % 2 == 0)) and "JapanShop" or "Japan"
		local ok, c = pcall(F.FurnishOne, b, theme, seed + k * 13, y, h, true)
		if ok then n += c end
	end
	return n
end
function F.Run(areaId, minPieces)
	local area = workspace.Areas[areaId]
	local theme = AREA_THEME[areaId] or "Other"
	local n = 0
	for i, b in area.Buildings:GetChildren() do
		if theme == "Japan" and b:FindFirstChild("Shell") and TRADITIONAL[b:GetAttribute("Architect") or ""] then
			local ok, k = pcall(F.Japanify, b, i * 97 + #b.Name)
			if ok and k > 0 then n += 1 elseif not ok then warn("[Furnish] " .. b.Name .. ": " .. tostring(k)) end
		elseif b:FindFirstChild("Shell") and not b:GetAttribute("Furnished2") then
			local int = b:FindFirstChild("Interior")
			local furn = 0
			if int then for _, p in int:GetDescendants() do if p:IsA("BasePart") and not p:GetAttribute("_Furnish") and p.Name ~= "Floor" and p.Name ~= "Stairs" and p.Name ~= "Ceiling" and p.Name ~= "Floorboards" then furn += 1 end end end
			if furn < (minPieces or 8) then
				local ok, k = pcall(F.FurnishOne, b, theme, i * 97 + #b.Name)
				if ok and k > 0 then n += 1; b:SetAttribute("Furnished2", true) elseif not ok then warn("[Furnish] " .. b.Name .. ": " .. tostring(k)) end
			end
		end
	end
	return n
end
return F
