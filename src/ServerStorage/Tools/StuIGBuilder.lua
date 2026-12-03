--[[
	StuIGBuilder - the Sturm-Infanteriegeschuetz 33B (Stalingrad, late 1942): built on the StuG III F template.
	The StuG's own L/43 gun goes; a tall, fully enclosed box superstructure goes over the StuG casemate (80 mm
	front leaning back a little, vertical sides out over the track guards, flat roof) with the short 15 cm
	sIG 33 in a heavy box mantlet right of centre, the driver's visor and binocular ports on the left, hatches,
	sights, vent, lifting lugs, bolt rows, weld seams, jerrycans on the rear plate and spare track on the nose.
	B.Build(model) works on a clone of StuGF_Small (root-relative, front = -Z) and returns it.
]]
local B = {}
function B.Build(m)
	local R = m.Root.CFrame
	local gun = m.Turret.Gun
	-- (the StuG's own gun - or an earlier build's - out of the Gun model; the trunnion marker stays)
	for _, c in gun:GetChildren() do if c.Name ~= "Mantlet" then c:Destroy() end end
	local old = m:FindFirstChild("Superstructure"); if old then old:Destroy() end
	-- (panzer grey, matched by eye against the StuG F hull beside it in the same light, on worn Metal)
	local GREY, TRIM, DARK = Color3.fromRGB(100, 102, 100), Color3.fromRGB(76, 78, 76), Color3.fromRGB(22, 22, 21)
	local rng = Random.new(331942)
	local function shade(c) local k = rng:NextNumber(-0.035, 0.035); return Color3.new(math.clamp(c.R + k, 0, 1), math.clamp(c.G + k, 0, 1), math.clamp(c.B + k, 0, 1)) end
	local sup = Instance.new("Model"); sup.Name = "Superstructure"; sup.Parent = m
	local function P(name, size, cf, col, parent, shape, mat)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = R * cf; p.Color = col or GREY
		p.Material = mat or Enum.Material.Metal; p.Anchored = true; p.CanCollide = false; p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = parent or sup
		return p
	end
	local function Cyl(name, dia, len, cf, col, parent) return P(name, Vector3.new(len, dia, dia), cf, col, parent, Enum.PartType.Cylinder) end
	local function Bolt(cf, d, parent) return P("Bolt", Vector3.new(d or 0.055, d or 0.055, d or 0.055), cf, TRIM, parent, Enum.PartType.Ball) end
	local function W(name, size, cf, col, parent)
		local p = Instance.new("WedgePart"); p.Name = name; p.Size = size; p.CFrame = R * cf; p.Color = col or GREY
		p.Material = Enum.Material.Metal; p.Anchored = true; p.CanCollide = false; p.Parent = parent or sup
		return p
	end
	local ALONG = CFrame.Angles(0, math.rad(90), 0)     -- a cylinder's axis (X) turned to point along Z
	local UP = CFrame.Angles(0, 0, math.rad(90))        -- ... or up

	-- ===== the box =====
	local X1, Y0, Y1, ZF, ZR, T = 1.76, 1.95, 3.12, -2.05, 1.85, 0.14
	local H = Y1 - Y0
	local LEAN = math.rad(9)
	local topZ = ZF + H * math.tan(LEAN)              -- the front plate's top edge (it leans back)
	local function frontAt(y) return ZF + (y - Y0) * math.tan(LEAN) end
	P("FrontPlate", Vector3.new(2 * X1, H / math.cos(LEAN) + 0.02, T), CFrame.new(0, (Y0 + Y1) / 2, (ZF + topZ) / 2 + T / 2) * CFrame.Angles(LEAN, 0, 0), shade(GREY))
	P("FrontLower", Vector3.new(2.86, 0.4, T), CFrame.new(0, Y0 - 0.19, ZF + T / 2 + 0.01), shade(GREY))
	for _, sx in { -1, 1 } do
		-- the side plates run back from the front plate's slope to the rear plate
		P("Side", Vector3.new(T, H, ZR - ZF), CFrame.new(sx * (X1 - T / 2), (Y0 + Y1) / 2, (ZF + ZR) / 2), shade(GREY))
		-- their front edge follows the lean: a thin wedge fills the corner
		W("SideNose", Vector3.new(T, H, topZ - ZF), CFrame.new(sx * (X1 - T / 2), (Y0 + Y1) / 2, ZF + (topZ - ZF) / 2) * CFrame.Angles(0, 0, 0), GREY)
		P("SideSkirt", Vector3.new(T, 0.17, ZR - ZF - 0.02), CFrame.new(sx * (X1 - T / 2), Y0 - 0.08, (ZF + ZR) / 2), TRIM)
	end
	P("RearPlate", Vector3.new(2 * X1, H, T), CFrame.new(0, (Y0 + Y1) / 2, ZR - T / 2), shade(GREY))
	P("Roof", Vector3.new(2 * X1 - 0.02, 0.09, ZR - topZ), CFrame.new(0, Y1 + 0.035, (topZ + ZR) / 2), shade(GREY))
	-- welded seams round the roof and down the corners
	for _, sx in { -1, 1 } do
		P("Seam", Vector3.new(0.045, 0.045, ZR - topZ), CFrame.new(sx * (X1 - 0.02), Y1 + 0.085, (topZ + ZR) / 2), TRIM)
		P("Seam", Vector3.new(0.045, H, 0.045), CFrame.new(sx * (X1 - 0.01), (Y0 + Y1) / 2, ZR - 0.01), TRIM)
		P("Seam", Vector3.new(0.045, H / math.cos(LEAN), 0.045), CFrame.new(sx * (X1 - 0.01), (Y0 + Y1) / 2, (ZF + topZ) / 2 + 0.01) * CFrame.Angles(LEAN, 0, 0), TRIM)
	end
	P("Seam", Vector3.new(2 * X1, 0.045, 0.045), CFrame.new(0, Y1 + 0.085, topZ + 0.03), TRIM)
	P("Seam", Vector3.new(2 * X1, 0.045, 0.045), CFrame.new(0, Y1 + 0.085, ZR - 0.02), TRIM)
	-- bolt rows along the roof edges (the roof plate was bolted down so it could come off for the gun)
	for z = topZ + 0.2, ZR - 0.15, 0.32 do for _, sx in { -1, 1 } do Bolt(CFrame.new(sx * (X1 - 0.12), Y1 + 0.09, z)) end end
	for x = -X1 + 0.18, X1 - 0.15, 0.3 do Bolt(CFrame.new(x, Y1 + 0.09, topZ + 0.13)); Bolt(CFrame.new(x, Y1 + 0.09, ZR - 0.12)) end

	-- ===== front plate fittings (left: the driver) =====
	local vy = 2.55
	local vz = frontAt(vy) - 0.02
	local visor = P("DriverVisor", Vector3.new(0.64, 0.26, 0.11), CFrame.new(-0.74, vy, vz) * CFrame.Angles(LEAN, 0, 0), shade(GREY))
	P("VisorSlit", Vector3.new(0.44, 0.045, 0.02), CFrame.new(-0.74, vy, vz - 0.06) * CFrame.Angles(LEAN, 0, 0), DARK)
	P("VisorBrow", Vector3.new(0.7, 0.04, 0.08), CFrame.new(-0.74, vy + 0.16, frontAt(vy + 0.16) - 0.05) * CFrame.Angles(LEAN, 0, 0), TRIM)
	for _, dx in { -0.27, 0.27 } do Bolt(CFrame.new(-0.74 + dx, vy, vz - 0.06)) end
	-- the driver's binocular periscope ports above the visor
	for _, dx in { -0.12, 0.12 } do Cyl("KFFPort", 0.085, 0.04, CFrame.new(-0.74 + dx, 2.8, frontAt(2.8) - 0.01) * ALONG, DARK) end
	-- the MG 34 in its ball mount, right of the main gun
	local my = 2.5
	local mz = frontAt(my)
	Cyl("BallRing", 0.46, 0.08, CFrame.new(1.2, my, mz - 0.03) * ALONG, TRIM)
	P("Ball", Vector3.new(0.34, 0.34, 0.34), CFrame.new(1.2, my, mz - 0.08), shade(GREY), nil, Enum.PartType.Ball)
	Cyl("MGJacket", 0.08, 0.34, CFrame.new(1.2, my, mz - 0.38) * ALONG, Color3.fromRGB(40, 40, 38))
	Cyl("MGMuzzle", 0.05, 0.1, CFrame.new(1.2, my, mz - 0.6) * ALONG, Color3.fromRGB(30, 30, 28))
	-- a row of bolts along the front plate's lower edge
	for x = -1.55, 1.56, 0.31 do Bolt(CFrame.new(x, Y0 + 0.08, frontAt(Y0 + 0.08) - 0.02)) end

	-- ===== the gun: 15 cm sIG 33 in a heavy box mantlet, right of centre =====
	local GX, GY = 0.18, 2.74       -- (high in the box, as on the real vehicle: the barrel's top nearly level with the roof)
	local fz = frontAt(GY)
	local mant = P("MantletBox", Vector3.new(0.92, 0.72, 0.36), CFrame.new(GX, GY, fz - 0.16) * CFrame.Angles(LEAN * 0.5, 0, 0), shade(GREY), gun)
	P("MantletFace", Vector3.new(0.8, 0.6, 0.04), CFrame.new(GX, GY, fz - 0.35), TRIM, gun)
	for _, d in { { -0.33, 0.22 }, { 0.33, 0.22 }, { -0.33, -0.22 }, { 0.33, -0.22 }, { 0, 0.26 }, { 0, -0.26 } } do Bolt(CFrame.new(GX + d[1], GY + d[2], fz - 0.38), 0.06, gun) end
	local collarZ = fz - 0.37
	Cyl("Collar", 0.58, 0.44, CFrame.new(GX, GY, collarZ - 0.22) * ALONG, shade(GREY), gun)
	Cyl("CollarRing", 0.64, 0.06, CFrame.new(GX, GY, collarZ - 0.02) * ALONG, TRIM, gun)
	Cyl("CollarLip", 0.5, 0.08, CFrame.new(GX, GY, collarZ - 0.48) * ALONG, TRIM, gun)
	local BL = 1.62
	local barrel = Cyl("Barrel", 0.36, BL, CFrame.new(GX, GY, collarZ - 0.44 - BL / 2) * ALONG, shade(GREY), gun)
	local tipZ = collarZ - 0.44 - BL
	Cyl("MuzzleBand", 0.42, 0.16, CFrame.new(GX, GY, tipZ + 0.08) * ALONG, TRIM, gun)
	Cyl("Bore", 0.27, 0.02, CFrame.new(GX, GY, tipZ - 0.005) * ALONG, DARK, gun)
	-- the sIG 33's cradle and recoil housing: a long box under the barrel, most of its length (as on the real gun)
	local CL = BL * 0.78
	P("Cradle", Vector3.new(0.3, 0.2, CL), CFrame.new(GX, GY - 0.25, collarZ - 0.4 - CL / 2), shade(GREY), gun)
	Cyl("Recuperator", 0.16, CL - 0.1, CFrame.new(GX, GY - 0.3, collarZ - 0.45 - CL / 2) * ALONG, TRIM, gun)
	P("CradleStrap", Vector3.new(0.34, 0.06, 0.08), CFrame.new(GX, GY - 0.16, collarZ - 0.4 - CL + 0.08), TRIM, gun)
	P("CradleStrap", Vector3.new(0.34, 0.06, 0.08), CFrame.new(GX, GY - 0.16, collarZ - 0.4 - CL * 0.45), TRIM, gun)
	-- the trunnion just behind the front plate (the mantlet turns about it, not about the muzzle end)
	local mk = gun:FindFirstChild("Mantlet")
	if mk then mk.CFrame = R * CFrame.new(GX, GY, fz + 0.12) end
	gun:SetAttribute("PivotFixed", true)
	local tb = m.Turret:FindFirstChild("TurretBase")
	if tb then tb.CFrame = R * CFrame.new(GX, GY, fz + 0.3) end

	-- ===== roof =====
	local RY = Y1 + 0.08
	-- commander's split hatch (left rear), with hinges and grab handles
	P("HatchRing", Vector3.new(0.9, 0.05, 0.66), CFrame.new(-0.78, RY, 1.05), TRIM)
	for _, sx in { -1, 1 } do
		P("HatchLid", Vector3.new(0.41, 0.06, 0.6), CFrame.new(-0.78 + sx * 0.215, RY + 0.045, 1.05), shade(GREY))
		Cyl("Hinge", 0.07, 0.14, CFrame.new(-0.78 + sx * 0.43, RY + 0.05, 0.86) * ALONG, TRIM)
		Cyl("Hinge", 0.07, 0.14, CFrame.new(-0.78 + sx * 0.43, RY + 0.05, 1.24) * ALONG, TRIM)
		P("Grab", Vector3.new(0.03, 0.04, 0.22), CFrame.new(-0.78 + sx * 0.16, RY + 0.1, 1.05), TRIM)
	end
	-- loader's hatch (right rear)
	P("LoaderHatchRing", Vector3.new(0.76, 0.05, 0.6), CFrame.new(0.74, RY, 1.1), TRIM)
	P("LoaderHatch", Vector3.new(0.68, 0.06, 0.52), CFrame.new(0.74, RY + 0.045, 1.1), shade(GREY))
	for _, dz in { -0.18, 0.18 } do Cyl("Hinge", 0.07, 0.12, CFrame.new(0.74, RY + 0.05, 1.1 + dz) * ALONG * CFrame.Angles(0, math.rad(90), 0), TRIM) end
	P("Grab", Vector3.new(0.22, 0.04, 0.03), CFrame.new(0.74, RY + 0.1, 0.94), TRIM)
	-- the commander's scissors periscope mount (forward of his hatch), its lid shut
	Cyl("ScopeBase", 0.28, 0.08, CFrame.new(-0.78, RY + 0.02, 0.45) * UP, TRIM)
	Cyl("ScopeLid", 0.22, 0.07, CFrame.new(-0.78, RY + 0.09, 0.45) * UP, shade(GREY))
	-- the gunner's sight hood over the gun
	local hz = topZ + 0.32
	P("SightHood", Vector3.new(0.4, 0.2, 0.34), CFrame.new(GX - 0.1, RY + 0.08, hz), shade(GREY))
	W("SightHoodFront", Vector3.new(0.4, 0.2, 0.14), CFrame.new(GX - 0.1, RY + 0.08, hz - 0.24), shade(GREY))
	P("SightSlit", Vector3.new(0.28, 0.05, 0.02), CFrame.new(GX - 0.1, RY + 0.06, hz - 0.31), DARK)
	-- ventilator
	Cyl("VentBase", 0.36, 0.06, CFrame.new(0.12, RY + 0.01, 0.42) * UP, TRIM)
	Cyl("VentCap", 0.3, 0.1, CFrame.new(0.12, RY + 0.08, 0.42) * UP, shade(GREY))
	for a = 0, 3 do
		local ang = a * math.pi / 2 + math.pi / 4
		P("VentSlot", Vector3.new(0.08, 0.035, 0.012), CFrame.new(0.12 + math.cos(ang) * 0.15, RY + 0.08, 0.42 + math.sin(ang) * 0.15) * CFrame.Angles(0, -ang + math.pi / 2, 0), DARK)
	end
	-- lifting lugs at the four corners
	for _, sx in { -1, 1 } do for _, z in { topZ + 0.35, ZR - 0.3 } do
		for _, dz in { -0.06, 0.06 } do P("LugPost", Vector3.new(0.04, 0.12, 0.04), CFrame.new(sx * (X1 - 0.24), RY + 0.06, z + dz), TRIM) end
		P("LugBar", Vector3.new(0.04, 0.04, 0.16), CFrame.new(sx * (X1 - 0.24), RY + 0.12, z), TRIM)
	end end
	-- antenna (rear left): base and a thin whip
	Cyl("AntennaBase", 0.12, 0.12, CFrame.new(-X1 + 0.2, RY + 0.05, ZR - 0.2) * UP, TRIM)
	local whip = P("Antenna", Vector3.new(0.025, 2.2, 0.025), CFrame.new(-X1 + 0.2, RY + 1.15, ZR - 0.2), Color3.fromRGB(46, 46, 44))
	whip.CastShadow = false

	-- ===== sides =====
	for _, sx in { -1, 1 } do
		local x = sx * (X1 + 0.02)
		-- pistol port plug and its chain
		Cyl("PistolPort", 0.22, 0.05, CFrame.new(x, 2.42, 0.55), TRIM)
		Cyl("PistolPortKnob", 0.08, 0.05, CFrame.new(x + sx * 0.04, 2.42, 0.55), shade(GREY))
		-- vision block forward
		P("SideVisor", Vector3.new(0.06, 0.16, 0.42), CFrame.new(x, 2.6, -1.35), shade(GREY))
		P("SideSlit", Vector3.new(0.02, 0.035, 0.3), CFrame.new(x + sx * 0.035, 2.6, -1.35), DARK)
		-- the vertical weld where the two side plates meet
		P("Seam", Vector3.new(0.04, H - 0.06, 0.04), CFrame.new(x - sx * 0.005, (Y0 + Y1) / 2, -0.05), TRIM)
		-- bolt line along the side's top edge
		for z = topZ + 0.25, ZR - 0.2, 0.36 do Bolt(CFrame.new(x, Y1 - 0.08, z)) end
	end
	-- a tow cable along the left side, on brackets
	Cyl("TowCable", 0.07, 3.0, CFrame.new(-X1 - 0.06, 2.12, -0.15) * ALONG, Color3.fromRGB(52, 50, 46))
	for _, z in { -1.4, -0.15, 1.1 } do P("CableClamp", Vector3.new(0.1, 0.1, 0.06), CFrame.new(-X1 - 0.05, 2.12, z), TRIM) end

	-- front corner pillars: the side plates' front edges stand proud of the front plate, a bolt row down each
	for _, sx in { -1, 1 } do
		local px = sx * (X1 - 0.12)
		P("Pillar", Vector3.new(0.26, H / math.cos(LEAN), 0.06), CFrame.new(px, (Y0 + Y1) / 2, (ZF + topZ) / 2 - 0.03) * CFrame.Angles(LEAN, 0, 0), shade(GREY))
		for y = Y0 + 0.12, Y1 - 0.08, 0.17 do Bolt(CFrame.new(px, y, frontAt(y) - 0.07)) end
		-- and a bolt row down the side plate's front edge
		for y = Y0 + 0.12, Y1 - 0.08, 0.17 do Bolt(CFrame.new(sx * (X1 + 0.02), y, frontAt(y) + 0.12)) end
	end
	-- worn top edges catch the light: a thin, lighter strip along every top edge of the box
	local EDGE = Color3.fromRGB(128, 130, 127)
	for _, sx in { -1, 1 } do P("Edge", Vector3.new(0.03, 0.03, ZR - topZ), CFrame.new(sx * (X1 + 0.005), Y1 + 0.075, (topZ + ZR) / 2), EDGE) end
	P("Edge", Vector3.new(2 * X1, 0.03, 0.03), CFrame.new(0, Y1 + 0.075, topZ - 0.005), EDGE)
	P("Edge", Vector3.new(2 * X1, 0.03, 0.03), CFrame.new(0, Y1 + 0.075, ZR + 0.005), EDGE)
	-- grime: the lowest band of each plate is darker (mud and exhaust soot)
	for _, sx in { -1, 1 } do P("Grime", Vector3.new(0.012, 0.22, ZR - ZF - 0.1), CFrame.new(sx * (X1 + 0.004), Y0 + 0.11, (ZF + ZR) / 2), Color3.fromRGB(62, 60, 55)) end
	P("Grime", Vector3.new(2 * X1 - 0.1, 0.24, 0.012), CFrame.new(0, Y0 + 0.12, frontAt(Y0 + 0.12) - 0.004) * CFrame.Angles(LEAN, 0, 0), Color3.fromRGB(62, 60, 55))
	-- right side: a stowage box; left side: the jack and a shovel above the tow cable
	P("StowBox", Vector3.new(0.26, 0.34, 0.9), CFrame.new(X1 + 0.13, 2.26, 1.05), Color3.fromRGB(78, 80, 76))
	P("StowLid", Vector3.new(0.28, 0.04, 0.92), CFrame.new(X1 + 0.13, 2.445, 1.05), Color3.fromRGB(70, 72, 68))
	for _, dz in { -0.3, 0.3 } do P("StowLatch", Vector3.new(0.03, 0.08, 0.05), CFrame.new(X1 + 0.27, 2.38, 1.05 + dz), TRIM) end
	Cyl("Jack", 0.16, 0.5, CFrame.new(-X1 - 0.09, 2.42, 1.2) * ALONG, Color3.fromRGB(58, 58, 54))
	P("ShovelBlade", Vector3.new(0.03, 0.22, 0.26), CFrame.new(-X1 - 0.03, 2.3, -1.1), Color3.fromRGB(64, 64, 60))
	Cyl("ShovelHaft", 0.05, 0.8, CFrame.new(-X1 - 0.03, 2.3, -0.57) * ALONG, Color3.fromRGB(84, 66, 46))

	-- ===== rear plate: jerrycans in a rack =====
	P("Rack", Vector3.new(1.9, 0.05, 0.3), CFrame.new(0.25, 2.12, ZR + 0.16), TRIM)
	for k = 0, 3 do
		local x = -0.48 + k * 0.48
		local can = P("Jerrycan", Vector3.new(0.4, 0.56, 0.2), CFrame.new(x, 2.43, ZR + 0.12), Color3.fromRGB(72, 74, 66))
		P("CanX", Vector3.new(0.3, 0.035, 0.012), CFrame.new(x, 2.43, ZR + 0.225) * CFrame.Angles(0, 0, math.rad(55)), Color3.fromRGB(60, 62, 55))
		P("CanX", Vector3.new(0.3, 0.035, 0.012), CFrame.new(x, 2.43, ZR + 0.225) * CFrame.Angles(0, 0, math.rad(-55)), Color3.fromRGB(60, 62, 55))
		for _, dx in { -0.09, 0.09 } do P("CanHandle", Vector3.new(0.05, 0.06, 0.1), CFrame.new(x + dx, 2.74, ZR + 0.12), Color3.fromRGB(60, 62, 55)) end
	end
	P("Strap", Vector3.new(1.94, 0.05, 0.02), CFrame.new(0.0, 2.55, ZR + 0.235), Color3.fromRGB(70, 60, 44))

	-- ===== spare track links on the nose =====
	for k = -2, 2 do
		local x = k * 0.44
		local z = -2.62
		P("SpareLink", Vector3.new(0.4, 0.06, 0.26), CFrame.new(x, 2.06, z) * CFrame.Angles(math.rad(-14), 0, 0), Color3.fromRGB(58, 56, 52))
		P("LinkHorn", Vector3.new(0.05, 0.08, 0.12), CFrame.new(x, 2.11, z) * CFrame.Angles(math.rad(-14), 0, 0), Color3.fromRGB(58, 56, 52))
	end
	P("LinkBar", Vector3.new(2.3, 0.05, 0.05), CFrame.new(0, 2.12, -2.62) * CFrame.Angles(math.rad(-14), 0, 0), TRIM)
	return m
end
return B
