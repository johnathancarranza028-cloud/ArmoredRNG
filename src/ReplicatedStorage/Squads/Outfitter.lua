--[[
	Outfitter — dresses the infantry templates (ServerStorage.EnemyTemplates.<Nation>.<Role>) in their real
	uniforms and kit, and gives each army its own rifle. Run in Edit (Command bar / a tool call):
		require(game.ServerStorage.Tools.Outfitter).DressAll()
	It throws away the old "Gear" model and the rifle parts and rebuilds them, so it is safe to run again.
	Every piece is a small massless, non-colliding part welded to the body part it rides on.

	What they wear (the common soldier of that army, that year):
	  Germany        M40 field-grey tunic (dark green collar), M35 Stahlhelm, black jackboots, black Y-straps,
	                 3-cell K98 pouches, bread bag + canteen, fluted gas-mask can, spade and bayonet. Kar98k.
	  GermanyDAK     Afrika Korps olive tropical tunic, sand helmet, brown lace-up boots, olive web gear. Kar98k.
	  GermanyWinter  white snow smock and trousers over the uniform, whitewashed helmet. Kar98k.
	  USSR           khaki gymnastyorka and sharovary, SSh-40 helmet with red star, kirza boots, brown belt,
	                 canvas pouches, the rolled greatcoat (skatka) over the left shoulder, sidor. Mosin-Nagant.
	  Japan          olive Type 98 tunic, Type 90 helmet with star, puttees, tan leather pouches. Arisaka.
	  France         khaki-moutarde capote (greatcoat), Adrian M26 helmet with crest, puttees, brown leather
	                 M1935 pouches. MAS-36.
]]
local M = {}
local SPHERE, CYL = "Sphere", "Cylinder"

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local SKIN = rgb(226, 182, 148)

local N = {
	Germany = {
		Tunic = rgb(92, 98, 82), Trousers = rgb(86, 90, 78), Collar = rgb(52, 64, 50), Boot = "jack", BootCol = rgb(26, 24, 22),
		Helmet = "M35", HelmetCol = rgb(80, 86, 78), Leather = rgb(30, 28, 26), Pouch = "K98", Kit = { "Bread", "Canteen", "GasCan", "Spade", "Bayonet" },
		Rifle = "Kar98k", Pockets = true, Buttons = rgb(150, 150, 140),
	},
	GermanyDAK = {
		Tunic = rgb(150, 134, 92), Trousers = rgb(142, 126, 88), Collar = rgb(150, 134, 92), Boot = "lace", BootCol = rgb(96, 70, 44),
		Helmet = "M35", HelmetCol = rgb(176, 156, 112), Leather = rgb(110, 96, 64), Pouch = "K98", Kit = { "Bread", "Canteen", "GasCan", "Spade" },
		Rifle = "Kar98k", Pockets = true, Buttons = rgb(120, 110, 80),
	},
	GermanyWinter = {
		Tunic = rgb(222, 224, 226), Trousers = rgb(214, 216, 220), Collar = rgb(222, 224, 226), Boot = "jack", BootCol = rgb(30, 28, 26),
		Helmet = "M35", HelmetCol = rgb(226, 228, 230), Leather = rgb(34, 32, 30), Pouch = "K98", Kit = { "Bread", "Canteen", "GasCan" },
		Rifle = "Kar98k", Hood = true,
	},
	USSR = {
		Tunic = rgb(132, 122, 84), Trousers = rgb(112, 104, 72), Collar = rgb(132, 122, 84), Boot = "jack", BootCol = rgb(40, 34, 30),
		Helmet = "SSh40", HelmetCol = rgb(68, 80, 56), Leather = rgb(96, 66, 42), Pouch = "Canvas", Kit = { "Skatka", "Sidor", "Canteen", "Spade" },
		Rifle = "Mosin", Star = true, Buttons = rgb(90, 84, 60),
	},
	Japan = {
		Tunic = rgb(128, 116, 70), Trousers = rgb(124, 112, 68), Collar = rgb(128, 116, 70), Boot = "puttee", BootCol = rgb(100, 74, 46), Puttee = rgb(118, 106, 68),
		Helmet = "Type90", HelmetCol = rgb(104, 98, 66), Leather = rgb(132, 96, 56), Pouch = "Leather2", Kit = { "Canteen", "Bayonet", "Bread" },
		Rifle = "Arisaka", Star = true, Buttons = rgb(110, 100, 60),
	},
	US = {
		-- the GI of 1944: the M1941 field jacket over OD wool, OD trousers, canvas leggings over brown service
		-- shoes, the M1 helmet, OD web gear (M1936 suspenders, M1923 cartridge belt), a canteen on the hip
		Tunic = rgb(118, 106, 76), Trousers = rgb(92, 82, 62), Collar = rgb(118, 106, 76), Boot = "puttee", BootCol = rgb(92, 64, 42), Puttee = rgb(142, 130, 98),
		Helmet = "M1", HelmetCol = rgb(80, 84, 60), Leather = rgb(112, 104, 76), Pouch = "Canvas", Kit = { "Canteen" },
		Pockets = true, Buttons = rgb(70, 64, 50),
	},
	-- the British Tommy: the 1937-pattern battledress in brown-khaki serge, the Mk II "Brodie" helmet with its wide
	-- flat brim (scrim netting), 1937-pattern webbing in pale blancoed khaki - the two big basic pouches high on the
	-- chest, braces over the shoulders - short web anklets over ammunition boots. The Lee-Enfield.
	UK = {
		Tunic = rgb(122, 104, 70), Trousers = rgb(118, 100, 68), Collar = rgb(122, 104, 70), Boot = "puttee", BootCol = rgb(38, 30, 24), Puttee = rgb(150, 140, 104),
		Helmet = "Brodie", HelmetCol = rgb(86, 88, 66), Leather = rgb(150, 140, 104), Pouch = "P37", Kit = { "Canteen", "Bayonet", "Spade" },
		Rifle = "LeeEnfield", Pockets = true, Buttons = rgb(84, 74, 52),
	},
	France = {
		Tunic = rgb(138, 120, 76), Trousers = rgb(130, 112, 72), Collar = rgb(138, 120, 76), Boot = "puttee", BootCol = rgb(70, 50, 34), Puttee = rgb(124, 108, 70),
		Helmet = "Adrian", HelmetCol = rgb(84, 90, 70), Leather = rgb(104, 70, 42), Pouch = "Leather2", Kit = { "Canteen", "Bread", "GasCan" },
		Rifle = "MAS36", Coat = true, Buttons = rgb(120, 104, 64),
	},
}
M.Nations = N

-- ------------------------------------------------------------------------------------------------
local function part(model, host, name, size, localCF, col, mat, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = host.CFrame * localCF
	p.Color = col
	p.Material = mat or Enum.Material.Plastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false; p.Massless = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	if shape == SPHERE then
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = p
	elseif shape == CYL then
		p.Shape = Enum.PartType.Cylinder
	elseif shape == "Wedge" then
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Wedge; sm.Parent = p
	end
	local w = Instance.new("WeldConstraint"); w.Part0 = host; w.Part1 = p; w.Parent = p
	p.Parent = model
	return p
end
local A = function(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end
local C = CFrame.new
-- a cylinder lying along a direction (local to host): from a to b, diameter d
local function rod(model, host, name, a, b, d, col, mat)
	local mid, len = (a + b) / 2, (b - a).Magnitude
	return part(model, host, name, Vector3.new(len, d, d), CFrame.lookAt(mid, b) * A(0, 90, 0), col, mat, CYL)
end

-- ------------------------------------------------------------------------------------------------
local function helmet(G, head, cfg, k)
	local col = cfg.HelmetCol
	local mat = cfg.Hood and Enum.Material.SmoothPlastic or Enum.Material.SmoothPlastic
	local hs = head.Size.X
	local parts = {}
	local function add(...) local p = part(G, head, ...); p.CanQuery = true; table.insert(parts, p); return p end
	-- a real helmet mesh (ServerStorage.ModelSources.HelmetMeshes: the M35's front is the mesh's -X)
	local function meshHelmet(name, size, cf)
		local src = game.ReplicatedStorage.Squads:FindFirstChild("HelmetMeshes")
		src = src and src:FindFirstChild(name)
		if not src then return nil end
		local p = src:Clone()
		p.Name = "Helmet"; p.Size = size; p.CFrame = head.CFrame * cf; p.Color = col; p.Material = Enum.Material.SmoothPlastic
		p.Anchored = false; p.Massless = true; p.CanCollide = false; p.CanQuery = true; p.CanTouch = false; p.CastShadow = false
		local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = p; w.Parent = p
		p.Parent = G
		table.insert(parts, p)
		return p
	end
	if cfg.Helmet == "M35" then
		-- the Stahlhelm: deep, the flared skirt over the ears, the neck guard swept out behind
		if not meshHelmet("M35", Vector3.new(hs * 1.78, hs * 0.98, hs * 1.52), C(0, hs * 0.27, hs * 0.1) * A(0, -90, 0)) then
			add("Helmet", Vector3.new(hs * 1.14, hs * 0.92, hs * 1.18), C(0, hs * 0.22, hs * 0.02), col, mat, SPHERE)
		end
		-- leather chinstrap
		add("Chinstrap", Vector3.new(hs * 1.02, hs * 0.05, hs * 0.04), C(0, -hs * 0.33, -hs * 0.06) * A(0, 0, 0), cfg.Leather, Enum.Material.Leather)
	elseif cfg.Helmet == "SSh40" then
		-- the Soviet SSh-40: a round dome, a short rolled brim all the way round, the red star on the front
		if not meshHelmet("SSh40", Vector3.new(hs * 1.56, hs * 1.02, hs * 1.5), C(0, hs * 0.33, hs * 0.03) * A(0, -90, 0)) then
			add("Helmet", Vector3.new(hs * 1.14, hs * 0.92, hs * 1.18), C(0, hs * 0.27, 0), col, mat, SPHERE)
		end
		add("Star", Vector3.new(hs * 0.18, hs * 0.18, hs * 0.03), C(0, hs * 0.44, -hs * 0.53) * A(-34, 0, 0), rgb(176, 32, 28), Enum.Material.SmoothPlastic)
	elseif cfg.Helmet == "Type90" then
		-- the Japanese Type 90: a smooth dome, a narrow flat brim, the brass star
		add("Helmet", Vector3.new(hs * 1.12, hs * 0.88, hs * 1.16), C(0, hs * 0.28, 0), col, mat, SPHERE)
		add("HelmetSkirt", Vector3.new(hs * 1.26, hs * 0.1, hs * 1.3), C(0, hs * 0.1, 0), col:Lerp(rgb(0, 0, 0), 0.1), mat, SPHERE)
		add("Star", Vector3.new(hs * 0.16, hs * 0.16, hs * 0.03), C(0, hs * 0.42, -hs * 0.565) * A(-16, 0, 0), rgb(196, 164, 70), Enum.Material.Metal)
		-- the cloth neck flap (havelock) hanging behind
		add("Havelock", Vector3.new(hs * 0.96, hs * 0.5, hs * 0.05), C(0, -hs * 0.12, hs * 0.54) * A(10, 0, 0), cfg.Tunic, Enum.Material.Plastic)
	elseif cfg.Helmet == "M1" then
		-- the American M1: a deep round steel pot with a slight flare to the rim, the chin straps hanging loose
		add("Helmet", Vector3.new(hs * 1.18, hs * 0.94, hs * 1.24), C(0, hs * 0.24, hs * 0.02), col, mat, SPHERE)
		add("HelmetRim", Vector3.new(hs * 1.34, hs * 0.08, hs * 1.4), C(0, hs * 0.02, hs * 0.02), col:Lerp(rgb(0, 0, 0), 0.12), mat, SPHERE)
		for _, sx in { -1, 1 } do add("Chinstrap", Vector3.new(hs * 0.03, hs * 0.42, hs * 0.06), C(sx * hs * 0.58, -hs * 0.2, -hs * 0.02) * A(0, 0, sx * 6), cfg.Leather, Enum.Material.Fabric) end
	elseif cfg.Helmet == "Brodie" then
		-- the British Mk II: a shallow bowl on a wide, flat brim all round, scrim net over it
		add("Helmet", Vector3.new(hs * 1.12, hs * 0.56, hs * 1.14), C(0, hs * 0.3, 0), col, mat, SPHERE)
		add("HelmetBrim", Vector3.new(hs * 1.95, hs * 0.07, hs * 2.0), C(0, hs * 0.18, 0), col:Lerp(rgb(0, 0, 0), 0.1), mat, SPHERE)
		add("Netting", Vector3.new(hs * 1.0, hs * 0.22, hs * 1.02), C(0, hs * 0.48, 0), col:Lerp(rgb(150, 140, 100), 0.35), Enum.Material.Fabric, SPHERE)
		add("Chinstrap", Vector3.new(hs * 1.0, hs * 0.05, hs * 0.04), C(0, -hs * 0.33, -hs * 0.06), rgb(110, 96, 70), Enum.Material.Fabric)
	elseif cfg.Helmet == "Adrian" then
		-- the French Adrian M26: a shallow bowl, the long brim fore and aft, the comb along the top
		add("Helmet", Vector3.new(hs * 1.1, hs * 0.74, hs * 1.12), C(0, hs * 0.3, 0), col, mat, SPHERE)
		add("HelmetSkirt", Vector3.new(hs * 1.3, hs * 0.08, hs * 1.62), C(0, hs * 0.12, hs * 0.02), col:Lerp(rgb(0, 0, 0), 0.08), mat, SPHERE)
		add("Crest", Vector3.new(hs * 0.06, hs * 0.14, hs * 0.8), C(0, hs * 0.6, 0), col:Lerp(rgb(0, 0, 0), 0.15), Enum.Material.Metal, SPHERE)
		add("Badge", Vector3.new(hs * 0.14, hs * 0.14, hs * 0.03), C(0, hs * 0.4, -hs * 0.545) * A(-20, 0, 0), col:Lerp(rgb(255, 255, 255), 0.15), Enum.Material.Metal, SPHERE)
	end
	if cfg.Hood then
		-- a white cloth helmet cover's tie strings / the smock's hood bunched behind the neck
		add("Hood", Vector3.new(hs * 1.0, hs * 0.36, hs * 0.5), C(0, -hs * 0.36, hs * 0.38), cfg.Tunic, Enum.Material.Plastic, SPHERE)
	end
	return parts
end

-- ------------------------------------------------------------------------------------------------
local function rifle(G, grip, kind, k)
	-- rifles lie along the grip's -Z (muzzle forward), the trigger hand at the grip, the stock behind (+Z)
	local WOOD = kind == "Arisaka" and rgb(140, 92, 52) or (kind == "MAS36" and rgb(100, 66, 40) or rgb(108, 70, 42))
	local STEEL = rgb(42, 42, 44)
	local len = ({ Kar98k = 1.0, Mosin = 1.14, Arisaka = 1.08, MAS36 = 0.92, LeeEnfield = 0.98 })[kind] or 1
	local function wp(name, size, cf, col, mat, shape) return part(G, grip, name, size * k, C(cf.Position * k) * cf.Rotation, col, mat, shape) end
	-- the stock: butt and wrist (a wedge-ish butt dropping below the line of the bore)
	wp("Butt", Vector3.new(0.1, 0.25, 0.42), C(0, -0.07, 0.42) * A(-6, 0, 0), WOOD, Enum.Material.Wood)
	wp("Wrist", Vector3.new(0.09, 0.13, 0.3), C(0, -0.01, 0.12) * A(-10, 0, 0), WOOD, Enum.Material.Wood)
	wp("Buttplate", Vector3.new(0.105, 0.26, 0.02), C(0, -0.08, 0.635) * A(-6, 0, 0), STEEL, Enum.Material.Metal)
	-- the fore-end: wood out to the nose cap, a little short of the muzzle
	local foreL = 0.98 * len
	wp("Fore", Vector3.new(0.1, 0.12, foreL), C(0, 0.0, -0.03 - foreL / 2), WOOD, Enum.Material.Wood)
	-- the receiver, the barrel, the bands
	part(G, grip, "Receiver", Vector3.new(0.34 * k, 0.075 * k, 0.075 * k), C(0, 0.07 * k, -0.1 * k) * A(0, 90, 0), STEEL, Enum.Material.Metal, CYL)
	local bl = 1.32 * len
	local barrel = part(G, grip, "Barrel", Vector3.new(bl * k, 0.05 * k, 0.05 * k), C(0, 0.075 * k, (-0.1 - bl / 2 + 0.1) * k) * A(0, 90, 0), STEEL, Enum.Material.Metal, CYL)
	for _, z in { -0.55, -0.95 * len } do wp("Band", Vector3.new(0.11, 0.13, 0.03), C(0, 0.01, z), STEEL, Enum.Material.Metal) end
	-- bolt: Kar98k / Arisaka turned-down handle with a round knob; Mosin straight; MAS-36 angled forward
	local boltAng = ({ Kar98k = 60, Mosin = 85, Arisaka = 60, MAS36 = 40, LeeEnfield = 70 })[kind] or 60
	local bh = wp("Bolt", Vector3.new(0.17, 0.025, 0.025), C(0.08, 0.06, -0.02) * A(0, 0, -boltAng + 90) , STEEL, Enum.Material.Metal)
	wp("BoltKnob", Vector3.new(0.05, 0.05, 0.05), C(0.16, 0.03, -0.02), STEEL, Enum.Material.Metal, SPHERE)
	if kind == "Arisaka" then wp("DustCover", Vector3.new(0.085, 0.03, 0.2), C(0, 0.115, -0.1), STEEL:Lerp(rgb(255, 255, 255), 0.08), Enum.Material.Metal) end
	-- trigger guard and magazine floorplate
	wp("TriggerGuard", Vector3.new(0.02, 0.06, 0.12), C(0, -0.08, -0.02), STEEL, Enum.Material.Metal)
	-- sights: rear sight on the barrel ahead of the receiver, a hooded post at the muzzle
	wp("RearSight", Vector3.new(0.06, 0.035, 0.08), C(0, 0.11, -0.36), STEEL, Enum.Material.Metal)
	local mz = -0.1 - bl + 0.1
	wp("FrontSight", Vector3.new(0.035, 0.05, 0.04), C(0, 0.115, mz + 0.03), STEEL, Enum.Material.Metal)
	-- the sling, slack under the rifle from the band to the butt
	local sling = rgb(70, 54, 36)
	local a0, a1 = Vector3.new(-0.055, -0.04, -0.55) * k, Vector3.new(-0.055, -0.16, 0.32) * k
	rod(G, grip, "Sling", a0, (a0 + a1) / 2 + Vector3.new(0, -0.1, 0) * k, 0.025 * k, sling, Enum.Material.Leather)
	rod(G, grip, "Sling", (a0 + a1) / 2 + Vector3.new(0, -0.1, 0) * k, a1, 0.025 * k, sling, Enum.Material.Leather)
	-- France: the MAS-36's spike bayonet, reversed in the tube under the barrel; the others: none fixed
	if kind == "MAS36" then wp("Spike", Vector3.new(0.02, 0.02, 0.3), C(0, 0.0, mz + 0.12), STEEL, Enum.Material.Metal) end
	-- the No.4's detachable box magazine under the receiver, and its bare muzzle standing proud of the fore-end
	if kind == "LeeEnfield" then wp("Magazine", Vector3.new(0.06, 0.12, 0.14), C(0, -0.1, -0.12), STEEL, Enum.Material.Metal) end
	return mz
end

-- ------------------------------------------------------------------------------------------------
function M.Dress(m, nation)
	local cfg = N[nation]
	if not cfg then return false, "no outfit for " .. tostring(nation) end
	local UT, LT, head = m:FindFirstChild("UpperTorso"), m:FindFirstChild("LowerTorso"), m:FindFirstChild("Head")
	if not (UT and LT and head) then return false, "not an R15 soldier" end
	local k = UT.Size.X / 1.07
	-- clear the old kit
	local old = m:FindFirstChild("Gear"); if old then old:Destroy() end
	local G = Instance.new("Model"); G.Name = "Gear"; G.Parent = m
	-- the uniform colours on the body itself
	local function col(name, c, mat) local p = m:FindFirstChild(name); if p then p.Color = c; if mat then p.Material = mat end end end
	for _, n in { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm" } do col(n, cfg.Tunic, Enum.Material.Plastic) end
	for _, n in { "LeftHand", "RightHand" } do col(n, cfg.Hood and rgb(220, 222, 224) or SKIN, Enum.Material.SmoothPlastic) end
	for _, n in { "LeftUpperLeg", "RightUpperLeg" } do col(n, cfg.Coat and cfg.Tunic or cfg.Trousers, Enum.Material.Plastic) end
	if cfg.Boot == "puttee" then
		for _, n in { "LeftLowerLeg", "RightLowerLeg" } do col(n, cfg.Puttee, Enum.Material.Plastic) end
		for _, n in { "LeftFoot", "RightFoot" } do col(n, cfg.BootCol, Enum.Material.Leather) end
	else
		for _, n in { "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } do col(n, cfg.BootCol, Enum.Material.Leather) end
	end

	local ut, lt = UT.Size, LT.Size
	local F = -1                                -- (front is local -Z)
	-- collar
	part(G, UT, "Collar", Vector3.new(ut.X * 0.6, 0.1 * k, ut.Z * 1.02), C(0, ut.Y * 0.5 - 0.03 * k, 0), cfg.Collar)
	if nation == "Germany" then
		-- collar tabs (Litzen)
		for _, sx in { -1, 1 } do part(G, UT, "Litzen", Vector3.new(0.1 * k, 0.06 * k, 0.02 * k), C(sx * 0.14 * k, ut.Y * 0.5 - 0.05 * k, F * ut.Z * 0.515), rgb(150, 150, 140), Enum.Material.SmoothPlastic) end
	end
	-- the tunic front: a placket with buttons, breast pockets with flaps
	if cfg.Buttons then
		for i = 0, 3 do part(G, UT, "Button", Vector3.new(0.02 * k, 0.05 * k, 0.05 * k), C(0, ut.Y * (0.3 - i * 0.22), F * ut.Z * 0.51) * A(0, 90, 0), cfg.Buttons, Enum.Material.Metal, CYL) end
	end
	if cfg.Pockets or nation == "USSR" or nation == "Japan" then
		for _, sx in { -1, 1 } do
			part(G, UT, "Pocket", Vector3.new(0.26 * k, 0.24 * k, 0.025 * k), C(sx * 0.26 * k, ut.Y * 0.08, F * ut.Z * 0.505), cfg.Tunic:Lerp(rgb(0, 0, 0), 0.06))
			part(G, UT, "PocketFlap", Vector3.new(0.28 * k, 0.08 * k, 0.035 * k), C(sx * 0.26 * k, ut.Y * 0.08 + 0.13 * k, F * ut.Z * 0.51), cfg.Tunic:Lerp(rgb(0, 0, 0), 0.12))
		end
	end
	-- shoulder straps on the tunic
	for _, sx in { -1, 1 } do part(G, UT, "Epaulette", Vector3.new(0.14 * k, 0.03 * k, 0.32 * k), C(sx * 0.38 * k, ut.Y * 0.5 + 0.01 * k, 0), cfg.Collar:Lerp(rgb(0, 0, 0), 0.1)) end

	-- the belt and buckle
	local L = cfg.Leather
	part(G, LT, "Belt", Vector3.new(lt.X * 1.02, 0.12 * k, lt.Z * 1.06), C(0, lt.Y * 0.35, 0), L, Enum.Material.Leather)
	part(G, LT, "Buckle", Vector3.new(0.17 * k, 0.12 * k, 0.03 * k), C(0, lt.Y * 0.35, F * lt.Z * 0.54), nation == "USSR" and rgb(176, 146, 70) or rgb(140, 140, 132), Enum.Material.Metal)
	-- the tunic skirt over the hips (or a greatcoat's, longer)
	part(G, LT, "TunicSkirt", Vector3.new(lt.X * 1.01, (cfg.Coat and 0.22 or 0.14) * k, lt.Z * 1.02), C(0, -lt.Y * 0.5 - (cfg.Coat and 0.1 or 0.06) * k, 0), cfg.Tunic)

	-- webbing
	if nation == "USSR" then
		-- the rolled greatcoat (skatka) across the body from the left shoulder to the right hip, front and back
		local coat = rgb(106, 96, 76)
		local d = 0.21 * k
		for _, zz in { F * (ut.Z * 0.5 + d * 0.4), -F * (ut.Z * 0.5 + d * 0.4) } do
			rod(G, UT, "Skatka", Vector3.new(-ut.X * 0.42, ut.Y * 0.52, zz * 0.98), Vector3.new(ut.X * 0.34, -ut.Y * 0.48, zz), d, coat, Enum.Material.Plastic)
		end
		rod(G, UT, "Skatka", Vector3.new(-ut.X * 0.42, ut.Y * 0.52, F * (ut.Z * 0.5 + d * 0.4)), Vector3.new(-ut.X * 0.42, ut.Y * 0.52, -F * (ut.Z * 0.5 + d * 0.4)), d, coat, Enum.Material.Plastic)
		-- the ties binding the roll
		for _, t in { 0.2, 0.55, 0.85 } do
			local a, b = Vector3.new(-ut.X * 0.42, ut.Y * 0.52, F * (ut.Z * 0.5 + d * 0.4)), Vector3.new(ut.X * 0.34, -ut.Y * 0.48, F * (ut.Z * 0.5 + d * 0.4))
			local p = a:Lerp(b, t); local dir = (b - a).Unit
			rod(G, UT, "SkatkaTie", p - dir * 0.012 * k, p + dir * 0.012 * k, d * 1.08, rgb(70, 54, 36), Enum.Material.Leather)
		end
		-- one strap over the right shoulder for the pouches
		rod(G, UT, "Strap", Vector3.new(ut.X * 0.3, ut.Y * 0.5, F * ut.Z * 0.52), Vector3.new(ut.X * 0.18, -ut.Y * 0.5, F * ut.Z * 0.52), 0.05 * k, L, Enum.Material.Leather)
	elseif nation == "France" or nation == "UK" then
		-- the French M1935 harness / the British 1937 braces: over both shoulders
		for _, sx in { -1, 1 } do rod(G, UT, "Strap", Vector3.new(sx * ut.X * 0.24, ut.Y * 0.5, F * ut.Z * 0.52), Vector3.new(sx * ut.X * 0.26, -ut.Y * 0.5, F * ut.Z * 0.52), 0.05 * k, L, Enum.Material.Leather) end
	else
		-- the German Y-straps: two braces down the front, meeting in a ring at the back
		for _, sx in { -1, 1 } do
			rod(G, UT, "Strap", Vector3.new(sx * ut.X * 0.22, ut.Y * 0.5, F * ut.Z * 0.52), Vector3.new(sx * ut.X * 0.28, -ut.Y * 0.5, F * ut.Z * 0.52), 0.05 * k, L, Enum.Material.Leather)
			rod(G, UT, "Strap", Vector3.new(sx * ut.X * 0.22, ut.Y * 0.5, -F * ut.Z * 0.52), Vector3.new(0, ut.Y * 0.05, -F * ut.Z * 0.52), 0.05 * k, L, Enum.Material.Leather)
		end
		rod(G, UT, "Strap", Vector3.new(0, ut.Y * 0.05, -F * ut.Z * 0.52), Vector3.new(0, -ut.Y * 0.5, -F * ut.Z * 0.52), 0.05 * k, L, Enum.Material.Leather)
	end

	-- ammunition pouches on the belt, either side of the buckle
	for _, sx in { -1, 1 } do
		if cfg.Pouch == "K98" then
			-- three cells each side, each with its own flap
			for i = 0, 2 do
				local x = sx * (0.17 + i * 0.105) * k
				part(G, LT, "Pouch", Vector3.new(0.095 * k, 0.17 * k, 0.1 * k), C(x, lt.Y * 0.2, F * (lt.Z * 0.5 + 0.05 * k)), L, Enum.Material.Leather)
				part(G, LT, "PouchFlap", Vector3.new(0.1 * k, 0.05 * k, 0.11 * k), C(x, lt.Y * 0.2 + 0.07 * k, F * (lt.Z * 0.5 + 0.055 * k)), L:Lerp(rgb(0, 0, 0), 0.25), Enum.Material.Leather)
			end
		elseif cfg.Pouch == "P37" then
			-- the 1937-pattern basic pouches: two big square canvas boxes riding high on the chest
			part(G, UT, "Pouch", Vector3.new(0.24 * k, 0.26 * k, 0.12 * k), C(sx * 0.25 * k, -ut.Y * 0.12, F * (ut.Z * 0.5 + 0.06 * k)), L, Enum.Material.Fabric)
			part(G, UT, "PouchFlap", Vector3.new(0.25 * k, 0.08 * k, 0.13 * k), C(sx * 0.25 * k, -ut.Y * 0.12 + 0.1 * k, F * (ut.Z * 0.5 + 0.065 * k)), L:Lerp(rgb(0, 0, 0), 0.15), Enum.Material.Fabric)
		elseif cfg.Pouch == "Canvas" then
			part(G, LT, "Pouch", Vector3.new(0.2 * k, 0.2 * k, 0.11 * k), C(sx * 0.26 * k, lt.Y * 0.15, F * (lt.Z * 0.5 + 0.055 * k)), rgb(108, 100, 72), Enum.Material.Plastic)
			part(G, LT, "PouchFlap", Vector3.new(0.21 * k, 0.07 * k, 0.12 * k), C(sx * 0.26 * k, lt.Y * 0.15 + 0.08 * k, F * (lt.Z * 0.5 + 0.06 * k)), rgb(96, 88, 64), Enum.Material.Plastic)
		else
			part(G, LT, "Pouch", Vector3.new(0.22 * k, 0.18 * k, 0.1 * k), C(sx * 0.25 * k, lt.Y * 0.2, F * (lt.Z * 0.5 + 0.05 * k)), L, Enum.Material.Leather)
			part(G, LT, "PouchFlap", Vector3.new(0.23 * k, 0.06 * k, 0.11 * k), C(sx * 0.25 * k, lt.Y * 0.2 + 0.075 * k, F * (lt.Z * 0.5 + 0.055 * k)), L:Lerp(rgb(0, 0, 0), 0.2), Enum.Material.Leather)
		end
	end

	-- kit hung on the belt and the back
	for _, item in cfg.Kit do
		if item == "Bread" then
			part(G, LT, "BreadBag", Vector3.new(0.3 * k, 0.28 * k, 0.15 * k), C(lt.X * 0.42, -0.12 * k, -F * lt.Z * 0.42), nation == "GermanyWinter" and rgb(120, 112, 86) or cfg.Tunic:Lerp(rgb(120, 110, 80), 0.6))
		elseif item == "Canteen" then
			local cc = nation == "USSR" and rgb(80, 86, 70) or (nation == "Japan" and rgb(106, 88, 54) or rgb(96, 74, 52))
			part(G, LT, "Canteen", Vector3.new(0.13 * k, 0.24 * k, 0.17 * k), C(lt.X * 0.53, -0.13 * k, -F * lt.Z * 0.08), cc, Enum.Material.Plastic, SPHERE)
			part(G, LT, "CanteenCup", Vector3.new(0.14 * k, 0.07 * k, 0.17 * k), C(lt.X * 0.53, -0.02 * k, -F * lt.Z * 0.08), rgb(40, 40, 36), Enum.Material.Metal)
		elseif item == "GasCan" then
			-- the fluted gas-mask canister slung across the back, slanting down to the right
			local c = part(G, UT, "GasMask", Vector3.new(0.5 * k, 0.17 * k, 0.17 * k), C(0, -ut.Y * 0.38, -F * (ut.Z * 0.5 + 0.09 * k)) * A(0, 0, -18), nation == "GermanyDAK" and rgb(150, 134, 92) or rgb(86, 94, 78), Enum.Material.Metal, CYL)
			for i = -1, 1 do part(G, UT, "Flute", Vector3.new(0.025 * k, 0.18 * k, 0.18 * k), C(i * 0.12 * k, -ut.Y * 0.38 + i * 0.04 * k, -F * (ut.Z * 0.5 + 0.09 * k)) * A(0, 0, -18), rgb(60, 64, 56), Enum.Material.Metal, CYL) end
		elseif item == "Spade" then
			-- the short entrenching spade on the left hip, blade down in its carrier
			part(G, LT, "SpadeCarrier", Vector3.new(0.05 * k, 0.24 * k, 0.2 * k), C(-lt.X * 0.53, -0.16 * k, -F * lt.Z * 0.15), L, Enum.Material.Leather)
			part(G, LT, "SpadeHandle", Vector3.new(0.035 * k, 0.2 * k, 0.035 * k), C(-lt.X * 0.53, 0.06 * k, -F * lt.Z * 0.15), rgb(110, 80, 50), Enum.Material.Wood)
		elseif item == "Bayonet" then
			part(G, LT, "Bayonet", Vector3.new(0.03 * k, 0.3 * k, 0.05 * k), C(-lt.X * 0.52, -0.2 * k, F * lt.Z * 0.1) * A(8, 0, 0), rgb(36, 36, 36), Enum.Material.Metal)
		elseif item == "Sidor" then
			part(G, UT, "Sidor", Vector3.new(0.44 * k, 0.38 * k, 0.2 * k), C(0, -ut.Y * 0.1, -F * (ut.Z * 0.5 + 0.1 * k)), rgb(104, 96, 68), Enum.Material.Plastic, SPHERE)
		end
	end

	-- the helmet
	helmet(G, head, cfg, k)

	-- the rifle (riflemen; AT men keep their weapon)
	local grip = m:FindFirstChild("WeaponGrip")
	local wm = m:FindFirstChild("Kar98k") or m:FindFirstChild("Rifle")
	if grip and wm and m:GetAttribute("Role") == "Rifleman" then
		wm:ClearAllChildren()
		wm.Name = "Rifle"
		local mz = rifle(wm, grip, cfg.Rifle, k)
		local ma = grip:FindFirstChild("Muzzle")
		if ma then ma.Position = Vector3.new(0, 0.075 * k, mz * k) end
		m:SetAttribute("RifleName", ({ Kar98k = "Kar98k", Mosin = "Mosin-Nagant M91/30", Arisaka = "Arisaka Type 99", MAS36 = "MAS-36", LeeEnfield = "Lee-Enfield No.4 Mk I" })[cfg.Rifle])
	end
	return true
end

function M.DressAll()
	local T = game.ServerStorage.EnemyTemplates
	local bk = game.ServerStorage.ModelSources:FindFirstChild("EnemyTemplates_old")
	if not bk then bk = T:Clone(); bk.Name = "EnemyTemplates_old"; bk.Parent = game.ServerStorage.ModelSources end
	local out = {}
	for _, nat in T:GetChildren() do
		for _, m in nat:GetChildren() do
			local ok, err = M.Dress(m, nat.Name)
			table.insert(out, nat.Name .. "/" .. m.Name .. " " .. tostring(ok) .. (err and (" " .. err) or ""))
		end
	end
	return table.concat(out, "\n")
end
return M
