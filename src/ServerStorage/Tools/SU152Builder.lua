--[[
	SU152Builder - the SU-152 (KV-14) heavy assault gun, Kursk 1943: built on the KV-85 template's KV-1S hull.
	The turret goes; a fully enclosed casemate covers the front half of the hull (60 mm front plate leaning
	back 30 deg, side plates leaning in, rear plate), cut as one solid from its plate planes. The 152 mm ML-20S
	gun-howitzer sits right of centre in its heavy cast mantlet, with the long barrel and slotted muzzle brake.
	Driver's visor left on the front plate, no bow MG (the SU-152 had none), roof hatches, periscopes, the
	panoramic sight's armoured cover, fan dome, pistol ports, lifting lugs, weld seams and stowage.
	B.Build(model) works on a clone of KV85_Small (root-relative, front = -Z).
]]
local B = {}
function B.Build(m)
	local R = m.Root.CFrame
	local tur = m:FindFirstChild("Turret")
	-- keep the Turret/Gun/Mantlet/TurretBase skeleton the rig needs; everything else of the KV-85 turret goes
	local gun = tur.Gun
	for _, c in gun:GetChildren() do if c.Name ~= "Mantlet" then c:Destroy() end end
	for _, c in tur:GetChildren() do if c ~= gun and c.Name ~= "TurretBase" then c:Destroy() end end
	local tb = tur:FindFirstChild("TurretBase")
	if tb and tb:IsA("MeshPart") then
		local n = Instance.new("Part"); n.Name = "TurretBase"; n.Size = Vector3.new(0.4, 0.4, 0.4); n.Transparency = 1
		n.Anchored = true; n.CanCollide = false; n.CanQuery = false; n.CanTouch = false; n.CFrame = tb.CFrame; n.Parent = tur
		tb:Destroy(); tb = n
	end
	local old = m:FindFirstChild("Superstructure"); if old then old:Destroy() end
	-- the KV-1S's bow MG and its hull visor go (the SU-152's driver looks out through the casemate front)
	for _, d in m:GetChildren() do
		if d:IsA("MeshPart") then
			local p = R:PointToObjectSpace(d.Position)
			if p.Z < -1.4 and p.Z > -2.5 and p.Y > 1.6 and math.abs(p.X) < 1.1 and d.Size.Magnitude < 1.6 then d:Destroy() end
		end
	end
	local GREEN = m:GetAttribute("CasePaint") or Color3.fromRGB(112, 118, 86)
	local TRIM = Color3.new(GREEN.R * 0.8, GREEN.G * 0.8, GREEN.B * 0.8)
	local DARK = Color3.fromRGB(20, 21, 18)
	local rng = Random.new(1521943)
	local function shade(c) local k = rng:NextNumber(-0.025, 0.025); return Color3.new(math.clamp(c.R + k, 0, 1), math.clamp(c.G + k, 0, 1), math.clamp(c.B + k, 0, 1)) end
	local sup = Instance.new("Model"); sup.Name = "Superstructure"; sup.Parent = m
	local function P(name, size, cf, col, parent, shape, mat)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = R * cf; p.Color = col or GREEN
		p.Material = mat or Enum.Material.SmoothPlastic; if not mat then p.MaterialVariant = "ArmourPaint" end; p.Anchored = true; p.CanCollide = false; p.CastShadow = true
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = parent or sup
		return p
	end
	local function Cyl(name, dia, len, cf, col, parent) return P(name, Vector3.new(len, dia, dia), cf, col, parent, Enum.PartType.Cylinder) end
	local function Bolt(cf, d, parent) return P("Bolt", Vector3.new(d or 0.05, d or 0.05, d or 0.05), cf, TRIM, parent, Enum.PartType.Ball) end
	local ALONG = CFrame.Angles(0, math.rad(90), 0)
	local UP = CFrame.Angles(0, 0, math.rad(90))

	-- ===== the casemate =====
	local XB, Y0, Y1, ZF, ZR = 1.47, 2.18, 3.24, -2.16, 1.62
	local H = Y1 - Y0
	local SL, FL, RL = math.rad(15), math.rad(30), math.rad(9)       -- side, front and rear plate leans
	local XT = XB - H * math.tan(SL)
	local ZFT = ZF + H * math.tan(FL)
	local ZRT = ZR - H * math.tan(RL)
	local YB = 2.06                                                     -- (the block runs down into the hull deck)
	local function halfW(y) return XB - (y - Y0) * math.tan(SL) end
	local function frontAt(y) return ZF + (y - Y0) * math.tan(FL) end
	local function rearAt(y) return ZR - (y - Y0) * math.tan(RL) end
	local blk = P("Casemate", Vector3.new(2 * XB + 0.4, Y1 - YB, ZR - ZF + 0.4), CFrame.new(0, (Y1 + YB) / 2, (ZF + ZR) / 2), GREEN)
	local cutters = {}
	local function cutter(pt, n)
		n = n.Unit
		local up = math.abs(n.Y) < 0.9 and Vector3.yAxis or Vector3.xAxis
		local v2 = (up - n * up:Dot(n)).Unit
		local c = Instance.new("Part"); c.Anchored = true; c.Size = Vector3.new(10, 20, 20)
		c.CFrame = R * CFrame.fromMatrix(pt + n * 5, n, v2)
		table.insert(cutters, c)
	end
	for _, sx in { -1, 1 } do cutter(Vector3.new(sx * XB, Y0, 0), Vector3.new(sx * math.cos(SL), math.sin(SL), 0)) end
	cutter(Vector3.new(0, Y0, ZF), Vector3.new(0, math.sin(FL), -math.cos(FL)))
	cutter(Vector3.new(0, Y0, ZR), Vector3.new(0, math.sin(RL), math.cos(RL)))
	for _, c in cutters do c.Parent = workspace end
	local ok, u = pcall(function() return blk:SubtractAsync(cutters) end)
	for _, c in cutters do c:Destroy() end
	if ok and u then
		u.Name = "Casemate"; u.UsePartColor = true; u.Color = GREEN; u.Material = Enum.Material.SmoothPlastic; u.MaterialVariant = "ArmourPaint"
		u.Anchored = true; u.CanCollide = false; u.Parent = sup; blk:Destroy()
	end
	-- a plate seen edge-on: the frame of a sloped face (X across it, Y up its slope, -Z out of it)
	local function sideFrame(sx, y, z)
		local x = sx * halfW(y)
		return CFrame.new(x, y, z) * CFrame.Angles(0, sx * math.rad(-90), 0) * CFrame.Angles(SL, 0, 0)
	end
	local function frontFrame(x, y) return CFrame.new(x, y, frontAt(y)) * CFrame.Angles(FL, 0, 0) end
	local function rearFrame(x, y) return CFrame.new(x, y, rearAt(y)) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(RL, 0, 0) end

	-- weld seams on the plate edges
	local function seamLine(a, b, d)
		local mid = (a + b) / 2; local len = (b - a).Magnitude
		P("Seam", Vector3.new(d or 0.05, d or 0.05, len + 0.02), CFrame.lookAt(mid, b), TRIM)
	end
	for _, sx in { -1, 1 } do
		seamLine(Vector3.new(sx * XB, Y0 + 0.02, ZF + 0.02), Vector3.new(sx * XT, Y1, ZFT))         -- front corner
		seamLine(Vector3.new(sx * XB, Y0 + 0.02, ZR), Vector3.new(sx * XT, Y1, ZRT))                -- rear corner
		seamLine(Vector3.new(sx * XT, Y1, ZFT), Vector3.new(sx * XT, Y1, ZRT))                      -- roof edge
		seamLine(Vector3.new(sx * XB, Y0 + 0.02, ZF + 0.1), Vector3.new(sx * XB, Y0 + 0.02, ZR - 0.05), 0.06) -- foot
	end
	seamLine(Vector3.new(-XT, Y1, ZFT), Vector3.new(XT, Y1, ZFT))
	seamLine(Vector3.new(-XT, Y1, ZRT), Vector3.new(XT, Y1, ZRT))
	seamLine(Vector3.new(-XB, Y0 + 0.02, ZF), Vector3.new(XB, Y0 + 0.02, ZF), 0.06)
	-- the roof plate is a separate plate, bolted round its edge
	for z = ZFT + 0.15, ZRT - 0.1, 0.3 do for _, sx in { -1, 1 } do Bolt(CFrame.new(sx * (XT - 0.09), Y1 + 0.01, z)) end end
	-- the joint line between the front plate and the roof plate across the casemate (the roof's front piece)
	P("RoofJoint", Vector3.new(2 * XT - 0.1, 0.02, 0.04), CFrame.new(0, Y1 + 0.005, ZFT + 0.55), TRIM)

	-- ===== front plate: the driver's visor (left) =====
	local vx, vy = -0.82, 2.62
	local f = frontFrame(vx, vy)
	P("DriverVisor", Vector3.new(0.5, 0.22, 0.1), f * CFrame.new(0, 0, -0.04), shade(GREEN))
	P("VisorSlit", Vector3.new(0.34, 0.035, 0.02), f * CFrame.new(0, -0.02, -0.1), DARK)
	P("VisorBrow", Vector3.new(0.56, 0.04, 0.07), f * CFrame.new(0, 0.14, -0.05), TRIM)
	for _, dx in { -0.2, 0.2 } do Bolt(f * CFrame.new(dx, 0.06, -0.1), 0.045) end
	-- lifting lugs and the tow-cable hooks on the front plate's top corners
	for _, sx in { -1, 1 } do
		local lf = frontFrame(sx * (XT - 0.25), Y1 - 0.12)
		P("Lug", Vector3.new(0.06, 0.16, 0.14), lf * CFrame.new(0, 0, -0.06), TRIM)
		Cyl("LugEye", 0.08, 0.07, lf * CFrame.new(0, 0.02, -0.1), DARK)
	end

	-- ===== the gun: 152 mm ML-20S in its cast mantlet, right of centre =====
	local GX, GY = 0.3, 2.66
	local fz = frontAt(GY)
	-- the mantlet's fixed armour frame on the front plate, then the moving cast housing
	local frame = frontFrame(GX, GY)
	P("MantletFrame", Vector3.new(1.06, 0.92, 0.1), frame * CFrame.new(0, -0.02, -0.03), shade(GREEN))
	for _, d in { { -0.45, 0.38 }, { 0.45, 0.38 }, { -0.45, -0.42 }, { 0.45, -0.42 }, { 0, 0.42 }, { 0, -0.46 } } do Bolt(frame * CFrame.new(d[1], d[2], -0.09), 0.05) end
	local hz = fz - 0.08
	P("MantletBody", Vector3.new(0.84, 0.86, 0.12), CFrame.new(GX, GY, hz - 0.06), shade(GREEN), gun)
	-- (the casting's rounded cheeks: a vertical drum across its front)
	P("MantletDrum", Vector3.new(0.74, 0.86, 0.74), CFrame.new(GX, GY, hz - 0.36) * UP, shade(GREEN), gun, Enum.PartType.Cylinder)
	-- (its top and bottom rounded over: half-drums lying across)
	for _, dy in { 0.33, -0.33 } do Cyl("MantletRoll", 0.2, 0.84, CFrame.new(GX, GY + dy, hz - 0.2), shade(GREEN), gun) end
	P("MantletBody", Vector3.new(0.84, 0.66, 0.2), CFrame.new(GX, GY, hz - 0.2), shade(GREEN), gun)
	-- the barrel sleeve: a long cast collar tapering to the barrel
	local cz = hz - 0.7
	Cyl("Sleeve", 0.5, 0.5, CFrame.new(GX, GY, cz - 0.05) * ALONG, shade(GREEN), gun)
	Cyl("SleeveRing", 0.56, 0.06, CFrame.new(GX, GY, cz + 0.2) * ALONG, TRIM, gun)
	Cyl("SleeveTaper", 0.42, 0.34, CFrame.new(GX, GY, cz - 0.45) * ALONG, shade(GREEN), gun)
	Cyl("SleeveTaper2", 0.37, 0.24, CFrame.new(GX, GY, cz - 0.73) * ALONG, shade(GREEN), gun)
	local bz0 = cz - 0.85
	local BL = 2.9
	Cyl("Barrel", 0.31, BL, CFrame.new(GX, GY, bz0 - BL / 2) * ALONG, shade(GREEN), gun).Name = "Barrel"
	-- the slotted multi-baffle muzzle brake
	local mz = bz0 - BL
	Cyl("BrakeRing", 0.42, 0.06, CFrame.new(GX, GY, mz - 0.03) * ALONG, TRIM, gun)
	Cyl("Brake", 0.4, 0.46, CFrame.new(GX, GY, mz - 0.29) * ALONG, shade(GREEN), gun)
	for i = 0, 5 do
		local z = mz - 0.1 - i * 0.065
		for _, sx in { -1, 1 } do P("BrakeSlot", Vector3.new(0.02, 0.22, 0.028), CFrame.new(GX + sx * 0.195, GY, z), Color3.fromRGB(30, 32, 27), gun) end
	end
	Cyl("BrakeFace", 0.42, 0.05, CFrame.new(GX, GY, mz - 0.535) * ALONG, TRIM, gun)
	Cyl("Bore", 0.24, 0.02, CFrame.new(GX, GY, mz - 0.565) * ALONG, DARK, gun)
	-- the trunnion behind the front plate: the gun lays about it
	local mk = gun:FindFirstChild("Mantlet")
	if mk then mk.CFrame = R * CFrame.new(GX, GY, fz + 0.14) end
	gun:SetAttribute("PivotFixed", true)
	if tb then tb.CFrame = R * CFrame.new(GX, GY, fz + 0.3) end

	-- ===== roof =====
	local RY = Y1
	-- the commander's round hatch (right rear) and the loader's two-piece rectangular hatch (left rear)
	Cyl("CmdHatchRing", 0.72, 0.05, CFrame.new(0.55, RY + 0.025, ZRT - 0.6) * UP, TRIM)
	Cyl("CmdHatch", 0.64, 0.07, CFrame.new(0.55, RY + 0.06, ZRT - 0.6) * UP, shade(GREEN))
	Cyl("Hinge", 0.07, 0.2, CFrame.new(0.55, RY + 0.07, ZRT - 0.27) , TRIM)
	P("Grab", Vector3.new(0.2, 0.04, 0.03), CFrame.new(0.55, RY + 0.12, ZRT - 0.8), TRIM)
	Cyl("CmdPeriscope", 0.18, 0.12, CFrame.new(0.55, RY + 0.13, ZRT - 0.6) * UP, TRIM)
	P("LoaderHatchFrame", Vector3.new(0.82, 0.05, 0.66), CFrame.new(-0.55, RY + 0.025, ZRT - 0.55), TRIM)
	for _, dz in { -0.155, 0.155 } do
		P("LoaderHatch", Vector3.new(0.74, 0.06, 0.29), CFrame.new(-0.55, RY + 0.06, ZRT - 0.55 + dz), shade(GREEN))
		P("Grab", Vector3.new(0.18, 0.04, 0.03), CFrame.new(-0.55, RY + 0.11, ZRT - 0.55 + dz), TRIM)
	end
	for _, dx in { -0.3, 0.3 } do Cyl("Hinge", 0.07, 0.12, CFrame.new(-0.55 + dx, RY + 0.07, ZRT - 0.22) * ALONG * CFrame.Angles(0, math.rad(90), 0), TRIM) end
	-- MK-4 periscopes on the forward roof (driver, gunner)
	for _, x in { -0.82, -0.25 } do
		P("PeriscopeBase", Vector3.new(0.26, 0.06, 0.22), CFrame.new(x, RY + 0.03, ZFT + 0.35), TRIM)
		P("Periscope", Vector3.new(0.2, 0.14, 0.14), CFrame.new(x, RY + 0.12, ZFT + 0.35), shade(GREEN))
		P("PeriscopeGlass", Vector3.new(0.15, 0.05, 0.02), CFrame.new(x, RY + 0.12, ZFT + 0.27), DARK)
		P("PeriscopeGuard", Vector3.new(0.24, 0.03, 0.16), CFrame.new(x, RY + 0.21, ZFT + 0.33), TRIM)
	end
	-- the panoramic sight's armoured cover (hinged box, left of the gun)
	P("SightCover", Vector3.new(0.32, 0.16, 0.38), CFrame.new(-0.12, RY + 0.08, ZFT + 0.95), shade(GREEN))
	P("SightCoverLip", Vector3.new(0.36, 0.03, 0.42), CFrame.new(-0.12, RY + 0.175, ZFT + 0.95), TRIM)
	Cyl("SightHinge", 0.06, 0.3, CFrame.new(-0.12, RY + 0.06, ZFT + 1.16), TRIM)
	-- the ventilator fan's armoured dome (centre rear)
	Cyl("FanBase", 0.42, 0.05, CFrame.new(0.02, RY + 0.02, ZRT - 1.25) * UP, TRIM)
	P("FanDome", Vector3.new(0.36, 0.2, 0.36), CFrame.new(0.02, RY + 0.06, ZRT - 1.25), shade(GREEN), nil, Enum.PartType.Ball)
	-- lifting lugs on the roof corners
	for _, sx in { -1, 1 } do for _, z in { ZFT + 0.2, ZRT - 0.15 } do
		P("RoofLug", Vector3.new(0.05, 0.14, 0.18), CFrame.new(sx * (XT - 0.22), RY + 0.07, z), TRIM)
	end end

	-- ===== sides: pistol ports and grab rails =====
	for _, sx in { -1, 1 } do
		for _, z in { -0.55, 0.75 } do
			local sf = sideFrame(sx, 2.72, z)
			Cyl("PistolPort", 0.18, 0.06, sf * CFrame.new(0, 0, -0.03) * ALONG, TRIM)
			Cyl("PortPlug", 0.11, 0.05, sf * CFrame.new(0, 0, -0.07) * ALONG, shade(GREEN))
		end
		local gf = sideFrame(sx, 2.42, 0.1)
		P("GrabRail", Vector3.new(1.3, 0.035, 0.035), gf * CFrame.new(0, 0, -0.08), TRIM)
		for _, dx in { -0.62, 0, 0.62 } do P("RailFoot", Vector3.new(0.035, 0.035, 0.08), gf * CFrame.new(dx, 0, -0.04), TRIM) end
	end

	-- ===== rear plate: the crew's escape hatch outline and stowage =====
	local rf = rearFrame(0, 2.7)
	P("RearHatch", Vector3.new(0.7, 0.42, 0.05), rf * CFrame.new(-0.35, 0, -0.025), shade(GREEN))
	for _, d in { { -0.3, 0.17 }, { 0.3, 0.17 }, { -0.3, -0.17 }, { 0.3, -0.17 } } do Bolt(rf * CFrame.new(-0.35 + d[1], d[2], -0.06), 0.045) end
	-- a spare-parts box on the rear plate
	P("ToolBox", Vector3.new(0.7, 0.3, 0.2), rf * CFrame.new(0.55, -0.1, -0.1), shade(Color3.fromRGB(78, 84, 58)))
	P("ToolBoxLid", Vector3.new(0.72, 0.04, 0.22), rf * CFrame.new(0.55, 0.06, -0.1), TRIM)

	-- a tow cable laid along the left side of the casemate
	for i = 0, 9 do
		local z = ZF + 0.3 + i * 0.36
		Cyl("Cable", 0.06, 0.38, CFrame.new(-XB - 0.06, 2.24, z) * ALONG, Color3.fromRGB(48, 46, 42))
	end
	return m
end
return B
