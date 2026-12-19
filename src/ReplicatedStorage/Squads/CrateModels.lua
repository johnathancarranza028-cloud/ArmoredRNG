--[[
	CrateModels — 3D supply crates for the crate store, one look per front.
	A wooden ammunition crate (planked sides, iron corner brackets, rope handles, hinged lid) painted for its
	front and stencilled with the nation's mark, sitting on that front's ground with its own dressing:
	snow and icicles in Russia and the Ardennes, a tarp and sandbags in Tunisia, palm fronds on Guadalcanal,
	brick rubble at Stalingrad, a camouflage net in the bocage...
	Build(crateId) -> Model (centred on the origin, front face toward +Z)
]]
local M = {}
local Mat = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local THEME = {
	Pacific    = { paint = rgb(86, 100, 58),  ground = rgb(214, 196, 150), gmat = Mat.Sand,     dress = "Jungle" },
	Okinawa    = { paint = rgb(86, 100, 58),  ground = rgb(214, 196, 150), gmat = Mat.Sand,     dress = "Jungle" },
	-- the Japan sub-campaign's crates: IJA khaki-green
	JGuadalcanal = { paint = rgb(104, 96, 62), ground = rgb(214, 196, 150), gmat = Mat.Sand,     dress = "Jungle" },
	JShuri     = { paint = rgb(104, 96, 62),  ground = rgb(110, 120, 80),  gmat = Mat.Grass,    dress = "Jungle" },
	JBuna      = { paint = rgb(98, 96, 60),   ground = rgb(96, 84, 60),   gmat = Mat.Mud,      dress = "Jungle" },
	JSaipan    = { paint = rgb(104, 96, 62),  ground = rgb(214, 196, 150), gmat = Mat.Sand,     dress = "Beach" },
	JPeleliu   = { paint = rgb(104, 96, 62),  ground = rgb(200, 196, 180), gmat = Mat.Limestone, dress = "Beach" },
	JLeyte     = { paint = rgb(98, 100, 58),  ground = rgb(96, 84, 60),   gmat = Mat.Mud,      dress = "Jungle" },
	JLuzon     = { paint = rgb(104, 96, 62),  ground = rgb(120, 116, 110), gmat = Mat.Cobblestone, dress = "City" },
	JIwoJima   = { paint = rgb(96, 90, 64),   ground = rgb(62, 58, 54),   gmat = Mat.Basalt,   dress = "Rubble" },
	JKyushu    = { paint = rgb(104, 96, 62),  ground = rgb(214, 198, 152), gmat = Mat.Sand,     dress = "Beach" },
	JNagasaki  = { paint = rgb(104, 96, 62),  ground = rgb(120, 116, 110), gmat = Mat.Cobblestone, dress = "City" },
	JHiroshima = { paint = rgb(104, 96, 62),  ground = rgb(120, 116, 110), gmat = Mat.Cobblestone, dress = "City" },
	JTokyo     = { paint = rgb(104, 96, 62),  ground = rgb(110, 98, 84),  gmat = Mat.Ground,   dress = "Rubble" },
	AdminBoxJapan = { paint = rgb(104, 96, 62), ground = rgb(110, 120, 80), gmat = Mat.Grass, dress = "Jungle" },
	-- the British sub-campaign's crates: khaki-brown (1940), desert stone (1942), SCC 15 olive drab (1944-45)
	UKArras    = { paint = rgb(104, 92, 64),  ground = rgb(120, 116, 110), gmat = Mat.Cobblestone, dress = "City" },
	UKAlamein  = { paint = rgb(196, 170, 120), ground = rgb(222, 196, 146), gmat = Mat.Sand,    dress = "Desert" },
	UKCassino  = { paint = rgb(92, 92, 66),   ground = rgb(110, 98, 84),  gmat = Mat.Ground,    dress = "Rubble" },
	UKGold     = { paint = rgb(84, 84, 62),   ground = rgb(214, 198, 152), gmat = Mat.Sand,     dress = "Beach", atlantic = true },
	UKCaen     = { paint = rgb(84, 84, 62),   ground = rgb(80, 108, 54),  gmat = Mat.Grass,     dress = "Bocage" },
	UKArnhem   = { paint = rgb(84, 84, 62),   ground = rgb(120, 116, 110), gmat = Mat.Cobblestone, dress = "City" },
	UKReichswald = { paint = rgb(84, 84, 62), ground = rgb(96, 84, 60),   gmat = Mat.Mud,       dress = "Forest" },
	AdminBoxUK = { paint = rgb(84, 84, 62),   ground = rgb(80, 108, 54),  gmat = Mat.Grass,     dress = "Bocage" },
	NewGuinea  = { paint = rgb(78, 96, 54),   ground = rgb(96, 84, 60),   gmat = Mat.Mud,      dress = "Jungle" },
	Leningrad  = { paint = rgb(86, 98, 56),   ground = rgb(92, 112, 62),  gmat = Mat.Grass,     dress = "Bocage" },   -- (September 1941: no whitewash, no snow)
	Paris      = { paint = rgb(96, 100, 104), ground = rgb(120, 116, 110), gmat = Mat.Cobblestone, dress = "City" },
	Moscow     = { paint = rgb(212, 216, 212), ground = rgb(236, 240, 244), gmat = Mat.Snow,    dress = "Snow" },
	Stalingrad = { paint = rgb(164, 128, 78), ground = rgb(110, 98, 84),  gmat = Mat.Ground,    dress = "Rubble" },
	Berlin = { paint = rgb(164, 128, 78), ground = rgb(110, 98, 84),  gmat = Mat.Ground,    dress = "Rubble" },
	Tunisia    = { paint = rgb(200, 172, 118), ground = rgb(222, 196, 146), gmat = Mat.Sand,    dress = "Desert" },
	Kursk      = { paint = rgb(92, 102, 58),  ground = rgb(110, 126, 62), gmat = Mat.Grass,     dress = "Steppe" },
	Vienna      = { paint = rgb(92, 102, 58),  ground = rgb(110, 126, 62), gmat = Mat.Grass,     dress = "Steppe" },
	DDay       = { paint = rgb(92, 98, 64),   ground = rgb(214, 198, 152), gmat = Mat.Sand,     dress = "Beach", atlantic = true },
	Normandy   = { paint = rgb(84, 96, 58),   ground = rgb(80, 108, 54),  gmat = Mat.Grass,     dress = "Bocage" },
	Bastogne   = { paint = rgb(214, 216, 212), ground = rgb(236, 240, 244), gmat = Mat.Snow,    dress = "Forest" },
	Bulge      = { paint = rgb(214, 216, 212), ground = rgb(236, 240, 244), gmat = Mat.Snow,    dress = "Forest" },
}
M.Theme = THEME

local W, H, D = 4, 2.5, 2.6             -- crate size (X wide, Y tall, Z deep)
local model
local function P(size, cf, col, mat, shape, cls)
	local p = Instance.new(cls or "Part")
	p.Anchored = true; p.CanCollide = false; p.CastShadow = false
	p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Mat.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = model
	return p
end
local function dark(c, k) return c:Lerp(Color3.new(0, 0, 0), k) end
local function light(c, k) return c:Lerp(Color3.new(1, 1, 1), k) end

-- a flat triangle (tip, b1, b2 with |M-tip| ⟂ |b1-b2|) in a face; F = face frame, points in its XY plane
local function halfTri(F, A, tip, b, col, t)
	local y = (tip - A); local L1 = y.Magnitude; y = y.Unit
	local zneg = (b - A); local L2 = zneg.Magnitude; local z = -zneg.Unit
	local Y = F:VectorToWorldSpace(Vector3.new(y.X, y.Y, 0))
	local Z = F:VectorToWorldSpace(Vector3.new(z.X, z.Y, 0))
	local X = Y:Cross(Z)
	local Aw = F:PointToWorldSpace(Vector3.new(A.X, A.Y, 0))
	local c = Aw + Y * (L1 / 2) - Z * (L2 / 2)
	P(Vector3.new(t, L1, L2), CFrame.fromMatrix(c, X, Y, Z), col, Mat.SmoothPlastic, nil, "WedgePart")
end
local function star(F, R, col, t)
	local r = R * 0.382
	for k = 0, 4 do
		local a = math.rad(90 + 72 * k)
		local tip = Vector2.new(math.cos(a), math.sin(a)) * R
		local b1 = Vector2.new(math.cos(a - math.rad(36)), math.sin(a - math.rad(36))) * r
		local b2 = Vector2.new(math.cos(a + math.rad(36)), math.sin(a + math.rad(36))) * r
		local m = (b1 + b2) / 2
		halfTri(F, m, tip, b1, col, t)
		halfTri(F, m, tip, b2, col, t)
	end
	-- the pentagon in the middle
	P(Vector3.new(t, r * 1.62, r * 1.62), F * CFrame.Angles(0, math.rad(90), 0), col, Mat.SmoothPlastic, Enum.PartType.Cylinder)
end
-- the nation's mark stencilled on face frame F (its +Z points out of the crate)
local function mark(F, faction, size)
	if faction == "US" then
		local white = rgb(236, 234, 226)
		-- on a whitewashed winter crate the star is stencilled in olive drab instead
		local pc = model:GetAttribute("Paint")
		if (pc.R + pc.G + pc.B) / 3 > 0.7 then white = rgb(74, 86, 54) end
		P(Vector3.new(0.02, size * 2.1, size * 2.1), F * CFrame.new(0, 0, 0.005) * CFrame.Angles(0, math.rad(90), 0), white, Mat.SmoothPlastic, Enum.PartType.Cylinder)
		local paint = model:GetAttribute("Paint")
		P(Vector3.new(0.02, size * 1.86, size * 1.86), F * CFrame.new(0, 0, 0.012) * CFrame.Angles(0, math.rad(90), 0), paint, Mat.SmoothPlastic, Enum.PartType.Cylinder)
		star(F * CFrame.new(0, 0, 0.022), size * 0.9, white, 0.02)
	elseif faction == "USSR" then
		star(F * CFrame.new(0, 0, 0.012), size, rgb(196, 36, 30), 0.02)
	elseif faction == "Japan" then
		-- the Imperial Army's five-pointed star
		star(F * CFrame.new(0, 0, 0.012), size, rgb(200, 164, 64), 0.02)
	elseif faction == "UK" then
		-- the War Department's broad arrow, stencilled on every piece of British army stores
		local k = rgb(24, 24, 22)
		P(Vector3.new(size * 0.16, size * 1.5, 0.02), F * CFrame.new(0, -size * 0.05, 0.012), k)
		for _, s in { -1, 1 } do
			P(Vector3.new(size * 0.16, size * 0.82, 0.02), F * CFrame.new(s * size * 0.25, size * 0.38, 0.012) * CFrame.Angles(0, 0, math.rad(s * 38)), k)
		end
	else
		for _, d in { { 1.7, 0.56 }, { 0.56, 1.7 } } do P(Vector3.new(d[1] * size + 0.16, d[2] * size + 0.16, 0.02), F * CFrame.new(0, 0, 0.006), rgb(236, 236, 230)) end
		for _, d in { { 1.7, 0.56 }, { 0.56, 1.7 } } do P(Vector3.new(d[1] * size, d[2] * size, 0.02), F * CFrame.new(0, 0, 0.016), rgb(22, 22, 22)) end
	end
end

local function crateBody(paint)
	local wood = paint
	local seam = dark(paint, 0.45)
	local iron = rgb(58, 58, 56)
	-- core
	P(Vector3.new(W - 0.1, H - 0.1, D - 0.1), CFrame.new(0, H / 2, 0), dark(paint, 0.35), Mat.Wood)
	-- planks on front / back / sides: 4 boards with gaps
	local n = 4
	local bh = (H - 0.5) / n
	for i = 1, n do
		local y = 0.25 + (i - 0.5) * bh
		local tint = wood:Lerp(dark(wood, 0.12), (i % 2) * 0.6)
		P(Vector3.new(W - 0.5, bh - 0.06, 0.12), CFrame.new(0, y, D / 2 - 0.02), tint, Mat.Wood)
		P(Vector3.new(W - 0.5, bh - 0.06, 0.12), CFrame.new(0, y, -D / 2 + 0.02), tint, Mat.Wood)
		P(Vector3.new(0.12, bh - 0.06, D - 0.5), CFrame.new(W / 2 - 0.02, y, 0), tint, Mat.Wood)
		P(Vector3.new(0.12, bh - 0.06, D - 0.5), CFrame.new(-W / 2 + 0.02, y, 0), tint, Mat.Wood)
	end
	-- corner posts and top/bottom rails (the frame of the crate)
	for _, x in { -1, 1 } do for _, z in { -1, 1 } do
		P(Vector3.new(0.3, H, 0.3), CFrame.new(x * (W / 2 - 0.1), H / 2, z * (D / 2 - 0.1)), dark(wood, 0.08), Mat.Wood)
	end end
	for _, y in { 0.14, H - 0.14 } do
		for _, z in { -1, 1 } do P(Vector3.new(W, 0.26, 0.2), CFrame.new(0, y, z * (D / 2 - 0.02)), dark(wood, 0.1), Mat.Wood) end
		for _, x in { -1, 1 } do P(Vector3.new(0.2, 0.26, D), CFrame.new(x * (W / 2 - 0.02), y, 0), dark(wood, 0.1), Mat.Wood) end
	end
	-- the lid, a touch proud, with two battens
	P(Vector3.new(W + 0.12, 0.22, D + 0.12), CFrame.new(0, H + 0.09, 0), light(wood, 0.05), Mat.Wood)
	for _, x in { -1.1, 1.1 } do P(Vector3.new(0.34, 0.1, D + 0.06), CFrame.new(x, H + 0.24, 0), dark(wood, 0.08), Mat.Wood) end
	-- iron corner brackets (8 corners) and lid hasp
	for _, x in { -1, 1 } do for _, z in { -1, 1 } do for _, y in { 0.2, H - 0.05 } do
		P(Vector3.new(0.4, 0.4, 0.4), CFrame.new(x * (W / 2), y, z * (D / 2)), iron, Mat.Metal)
	end end end
	P(Vector3.new(0.34, 0.5, 0.08), CFrame.new(0, H - 0.1, D / 2 + 0.1), iron, Mat.Metal)
	P(Vector3.new(0.14, 0.14, 0.14), CFrame.new(0, H - 0.3, D / 2 + 0.16), rgb(150, 120, 60), Mat.Metal)
	-- rope handles on the ends
	local rope = rgb(170, 146, 98)
	for _, x in { -1, 1 } do
		local cx = x * (W / 2 + 0.2)
		P(Vector3.new(0.12, 0.12, 1.1), CFrame.new(cx, H * 0.62, 0), rope, Mat.Fabric)
		for _, z in { -0.55, 0.55 } do P(Vector3.new(0.3, 0.12, 0.12), CFrame.new(x * (W / 2 + 0.08), H * 0.66, z), rope, Mat.Fabric) end
	end
	-- seams shadow under the lid
	P(Vector3.new(W - 0.2, 0.04, 0.04), CFrame.new(0, H - 0.03, D / 2 + 0.03), seam, Mat.SmoothPlastic)
end

local DRESS = {}
function DRESS.Snow(th, r)
	local snow = rgb(242, 246, 250)
	P(Vector3.new(W - 0.1, 0.34, D - 0.2), CFrame.new(0.05, H + 0.36, 0.05), snow, Mat.Snow)
	P(Vector3.new(1.6, 0.5, 1.4), CFrame.new(-0.7, H + 0.5, -0.2) * CFrame.Angles(0, 0.4, 0), snow, Mat.Snow, Enum.PartType.Ball)
	P(Vector3.new(1.4, 0.4, 1.2), CFrame.new(0.9, H + 0.46, 0.3), snow, Mat.Snow, Enum.PartType.Ball)
	-- icicles hanging off the lid
	for i = 0, 6 do
		local len = 0.18 + r:NextNumber() * 0.32
		P(Vector3.new(0.07, len, 0.07), CFrame.new(-1.6 + i * 0.52 + r:NextNumber(-0.1, 0.1), H - len / 2 + 0.02, D / 2 + 0.08), rgb(214, 232, 244), Mat.Ice)
	end
	-- drifts banked against it
	P(Vector3.new(2.6, 0.9, 1.6), CFrame.new(-1.6, 0.1, 1.2), snow, Mat.Snow, Enum.PartType.Ball)
	P(Vector3.new(2, 0.7, 1.4), CFrame.new(1.9, 0.05, -0.8), snow, Mat.Snow, Enum.PartType.Ball)
end
function DRESS.Forest(th, r)
	DRESS.Snow(th, r)
	-- a cut fir sprig laid on the lid
	local g = rgb(40, 66, 44)
	for i = 0, 5 do
		local s = 1 - i * 0.13
		P(Vector3.new(0.9 * s, 0.06, 0.3), CFrame.new(1.05, H + 0.6 + i * 0.01, -0.6 + i * 0.22) * CFrame.Angles(0, 0.5 + i * 0.05, 0.1), g, Mat.Grass)
	end
	P(Vector3.new(0.06, 0.06, 1.4), CFrame.new(1.05, H + 0.6, -0.1) * CFrame.Angles(0, 0.3, 0), rgb(80, 60, 40), Mat.Wood)
end
function DRESS.Desert(th, r)
	-- a canvas tarp half pulled over, roped down
	local tarp = rgb(176, 156, 112)
	P(Vector3.new(W * 0.62, 0.08, D + 0.4), CFrame.new(-W * 0.2, H + 0.3, 0) * CFrame.Angles(0, 0, 0.06), tarp, Mat.Fabric)
	P(Vector3.new(0.08, H * 0.7, D + 0.4), CFrame.new(-W / 2 - 0.12, H * 0.68, 0) * CFrame.Angles(0, 0, -0.05), tarp, Mat.Fabric)
	P(Vector3.new(W * 0.62, 0.6, 0.08), CFrame.new(-W * 0.2, H - 0.05, D / 2 + 0.24) * CFrame.Angles(0.12, 0, 0), dark(tarp, 0.08), Mat.Fabric)
	-- sandbags stacked on one end, sand drifted against the front
	local bag = rgb(190, 168, 124)
	for i, s in { { 2.75, 0.25, 0.4 }, { 2.75, 0.25, -0.6 }, { 2.7, 0.62, -0.1 } } do
		P(Vector3.new(0.9, 0.42, 1.0), CFrame.new(s[1], s[2], s[3]) * CFrame.Angles(0, 1.57 + r:NextNumber(-0.2, 0.2), 0), dark(bag, (i % 2) * 0.07), Mat.Fabric, Enum.PartType.Ball)
	end
	P(Vector3.new(3.2, 0.7, 1.5), CFrame.new(-0.6, 0.05, 1.5), th.ground, Mat.Sand, Enum.PartType.Ball)
end
function DRESS.Jungle(th, r)
	-- palm fronds draped over the lid
	local leaf = rgb(64, 120, 46)
	for k = 0, 4 do
		local a = -0.9 + k * 0.45
		local base = CFrame.new(-0.6, H + 0.32, -0.3) * CFrame.Angles(0, a, 0)
		P(Vector3.new(0.06, 0.06, 2.6), base * CFrame.new(0, 0, 1.1) * CFrame.Angles(0.2, 0, 0), rgb(110, 90, 50), Mat.Wood)
		for j = 0, 6 do
			for _, sd in { -1, 1 } do
				P(Vector3.new(0.5 - j * 0.04, 0.03, 0.14), base * CFrame.new(sd * 0.22, 0.02 - j * 0.03, 0.2 + j * 0.34) * CFrame.Angles(0, sd * 0.5, sd * -0.35), dark(leaf, r:NextNumber(0, 0.25)), Mat.Grass)
			end
		end
	end
	-- a coconut and a helmet on the sand
	P(Vector3.new(0.5, 0.5, 0.5), CFrame.new(2.5, 0.25, 1.3), rgb(96, 70, 40), Mat.Wood, Enum.PartType.Ball)
	P(Vector3.new(0.8, 0.4, 0.8), CFrame.new(-2.6, 0.2, 1.2), rgb(70, 80, 54), Mat.Metal, Enum.PartType.Ball)
end
function DRESS.Beach(th, r)
	-- an Atlantic Wall beach hedgehog behind it (Squads.Hedgehog "Omaha": the real right-angle design, tide line
	-- and all), and sand piled at the foot. The Pacific beaches had no Czech hedgehogs (Historian, 11 Dec 2026):
	-- theirs is a coconut-log barricade lashed to two stakes.
	if th.atlantic then
		local Hog = require(script.Parent:WaitForChild("Hedgehog"))
		-- (the crate is a toy-scale diorama, 4 studs wide on a 8.5 x 6.5 disc: the hedgehog is at the same scale,
		--  half size, so it stands on the sand beside the crate instead of hanging off the disc)
		local m = Hog.Build(CFrame.new(3.15, 0, -0.9) * CFrame.Angles(0, 0.5, 0), "Omaha", nil, { Collide = false })
		m:ScaleTo(0.5)
		m:PivotTo(CFrame.new(3.15, 0, -0.9) * CFrame.Angles(0, 0.5, 0))
		for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.CastShadow = false end end
		m.Parent = model
	else
		local log = rgb(104, 84, 60)
		for k = 0, 2 do
			P(Vector3.new(1.6 - k * 0.15, 0.3, 0.3), CFrame.new(3.1, 0.15 + k * 0.3, -0.6) * CFrame.Angles(0, math.rad(80), 0), dark(log, k * 0.06), Mat.Wood, Enum.PartType.Cylinder)
		end
		for _, s in { -1, 1 } do
			P(Vector3.new(0.12, 1.1, 0.12), CFrame.new(3.1, 0, -0.6) * CFrame.Angles(0, math.rad(80), 0) * CFrame.new(s * 0.6, 0.55, -0.22), dark(log, 0.2), Mat.Wood)
		end
	end
	P(Vector3.new(3.4, 0.6, 1.4), CFrame.new(-0.4, 0.05, 1.5), th.ground, Mat.Sand, Enum.PartType.Ball)
	P(Vector3.new(0.9, 0.45, 0.6), CFrame.new(-2.6, 0.22, 0.9) * CFrame.Angles(0, 0.4, 0), rgb(84, 92, 62), Mat.Metal)   -- ammo can
end
function DRESS.Bocage(th, r)
	-- a scrap of camouflage net over one corner, leaves and grass tufts
	local greens = { rgb(66, 92, 46), rgb(90, 108, 58), rgb(110, 92, 60), rgb(52, 74, 40) }
	for i = 0, 13 do
		local x, z = r:NextNumber(-0.4, 2.0), r:NextNumber(-1.2, 1.3)
		P(Vector3.new(0.5, 0.04, 0.3), CFrame.new(x, H + 0.3 + r:NextNumber(0, 0.06), z) * CFrame.Angles(r:NextNumber(-0.2, 0.2), r:NextNumber(0, 3), r:NextNumber(-0.2, 0.2)), greens[r:NextInteger(1, #greens)], Mat.Fabric)
	end
	for i = 0, 6 do P(Vector3.new(0.14, 0.4 + r:NextNumber() * 0.3, 0.06), CFrame.new(W / 2 + 0.1, H - 0.2 - r:NextNumber() * 0.2, -1 + i * 0.32) * CFrame.Angles(0, 0, 0.15), greens[r:NextInteger(1, #greens)], Mat.Fabric) end
	for i = 0, 8 do P(Vector3.new(0.1, 0.5, 0.1), CFrame.new(r:NextNumber(-2.6, 2.6), 0.2, r:NextNumber(1.4, 1.9)) * CFrame.Angles(r:NextNumber(-0.3, 0.3), 0, r:NextNumber(-0.3, 0.3)), rgb(84, 118, 52), Mat.Grass) end
end
function DRESS.Steppe(th, r)
	-- tall grass and wheat around the foot, a jerrycan on top
	for i = 0, 22 do
		local x = r:NextNumber(-2.8, 2.8); local z = r:NextNumber(-1.8, 1.9)
		if math.abs(x) > 2.1 or math.abs(z) > 1.4 then
			local h = 0.6 + r:NextNumber() * 0.7
			P(Vector3.new(0.08, h, 0.08), CFrame.new(x, h / 2, z) * CFrame.Angles(r:NextNumber(-0.3, 0.3), 0, r:NextNumber(-0.3, 0.3)), r:NextNumber() < 0.5 and rgb(196, 176, 96) or rgb(118, 140, 66), Mat.Grass)
		end
	end
	P(Vector3.new(0.7, 0.9, 0.3), CFrame.new(1.1, H + 0.65, 0.2) * CFrame.Angles(0, 0.3, 0), rgb(72, 80, 50), Mat.Metal)
end
function DRESS.Rubble(th, r)
	-- broken bricks and a scorched beam against it
	local brick = { rgb(140, 70, 50), rgb(120, 60, 44), rgb(160, 120, 96) }
	for i = 0, 16 do
		P(Vector3.new(0.5, 0.24, 0.26), CFrame.new(r:NextNumber(-2.8, 2.8), 0.12 + r:NextNumber() * 0.2, r:NextNumber(1.3, 2.0)) * CFrame.Angles(r:NextNumber(-0.5, 0.5), r:NextNumber(0, 3), r:NextNumber(-0.5, 0.5)), brick[r:NextInteger(1, 3)], Mat.Brick)
	end
	P(Vector3.new(0.4, 0.4, 3.4), CFrame.new(-2.5, 1.1, -0.2) * CFrame.Angles(0.5, 0.2, 0.3), rgb(40, 34, 30), Mat.Wood)
	P(Vector3.new(2.2, 0.03, 1.6), CFrame.new(0.8, H + 0.21, 0.2), rgb(40, 36, 32), Mat.Slate)   -- soot on the lid
end
function DRESS.City(th, r)
	-- a jerrycan and a stack of shells beside it on the cobbles
	P(Vector3.new(0.7, 0.9, 0.3), CFrame.new(-2.6, 0.45, 0.9), rgb(64, 66, 68), Mat.Metal)
	for i = 0, 2 do P(Vector3.new(1.0, 0.24, 0.24), CFrame.new(2.6, 0.13 + i * 0.22, 0.6 + (i % 2) * 0.1) * CFrame.Angles(0, 1.57, 1.57), rgb(176, 140, 60), Mat.Metal, Enum.PartType.Cylinder) end
end

function M.Build(cid, faction)
	local th = THEME[cid] or THEME.Pacific
	local r = Random.new(#cid * 31)
	model = Instance.new("Model"); model.Name = "Crate_" .. cid
	model:SetAttribute("Paint", th.paint)
	-- the ground it sits on: a rounded patch
	P(Vector3.new(0.4, 8.5, 6.5), CFrame.new(0, -0.2, 0) * CFrame.Angles(0, 0, math.rad(90)), th.ground, th.gmat, Enum.PartType.Cylinder)
	crateBody(th.paint)
	-- the nation's mark on the front and the lid
	mark(CFrame.new(0, H / 2 + 0.05, D / 2 + 0.05), faction, 0.62)
	if (DRESS[th.dress]) then DRESS[th.dress](th, r) end
	model.WorldPivot = CFrame.new()
	local m = model; model = nil
	return m
end
return M
