--[[
	GunBuilds - the infantry guns that aren't bolt rifles, built from small parts (Builder, 14 Dec 2026).
	Used by Squads.Outfitter. Every gun is laid out like Outfitter's rifles: along the WeaponGrip's -Z
	(muzzle forward), +Y up, the firing hand at the grip origin, the butt behind (+Z).
	Specs are in METRES (real dimensions), scaled by SCALE studs per metre (the rifles' own scale: the
	Kar98k is 1.11 m and 1.97 studs) times the rig factor k.

	Kind (GunKind)    GunName            Action  Real length / barrel (Wikipedia; Historian's sources)
	  PPSh41          PPSh-41            Auto    843 / 269 mm, 71-round drum
	  PPS43           PPS-43             Auto    820 (stock out) / 243 mm, from mid-1943
	  ThompsonM1A1    Thompson M1A1      Auto    810 / 267 mm, smooth barrel, no compensator, 30-round stick
	  M3              M3                 Auto    740 (stock out) / 203 mm, from summer 1944
	  StenMk2         Sten Mk II         Auto    762 / 197 mm, magazine out to the left
	  StenMk5         Sten Mk V          Auto    as Mk II; wooden butt and pistol grip, No.4 foresight
	  MP40            MP 40              Auto    833 (stock out) / 251 mm
	  Garand          M1 Garand          Semi    1,100 / 610 mm, 8-round en-bloc clip
	No two parts overlap (checked by the Builder); some only touch.
	Fix15 (Coder, 15 Dec 2026): magazines, drum, crank, sights, muzzles and HandL moved to where the Builder's v2
	meshes have them (ArmoredRNG_planes/guns/guns.py, guns_info.json), so these part guns stand in for the meshes
	until they are imported and the reload grabs fit both. Old values are in ScriptBackup.GunBuilds_preFix15.
]]
local M = {}
M.SCALE = 1.76

local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local MT = Enum.Material
local BLUE = { rgb(80, 81, 86), MT.Metal }          -- blued / black-painted steel
local PARK = { rgb(88, 90, 82), MT.Metal }          -- US parkerized
local BRASS = { rgb(176, 140, 70), MT.Metal }
local BIRCH = { rgb(120, 70, 38), MT.Wood }         -- Soviet stained birch
local WALNUT = { rgb(96, 60, 36), MT.Wood }
local GWOOD = { rgb(112, 72, 44), MT.Wood }         -- Garand walnut
local BAKE = { rgb(56, 36, 28), MT.SmoothPlastic }  -- Margolit / Bakelite
local SLING_SU = { rgb(118, 104, 72), MT.Fabric }
local SLING_US = { rgb(104, 96, 66), MT.Fabric }
local SLING_UK = { rgb(150, 140, 104), MT.Fabric }
local LEATHER = { rgb(92, 60, 36), MT.Leather }
local LEATHER_DK = { rgb(44, 34, 26), MT.Leather }
local GRIPWOOD = { rgb(70, 44, 30), MT.Wood }

-- spec helpers: B block, W wedge, Y cylinder from a to b, Yx cylinder with its axis along X
local function B(n, sx, sy, sz, x, y, z, c, rx, ry, rz) return { "B", n, Vector3.new(sx, sy, sz), Vector3.new(x, y, z), c, Vector3.new(rx or 0, ry or 0, rz or 0) } end
local function W(n, sx, sy, sz, x, y, z, c, rx, ry, rz) return { "W", n, Vector3.new(sx, sy, sz), Vector3.new(x, y, z), c, Vector3.new(rx or 0, ry or 0, rz or 0) } end
local function Y(n, a, b, d, c) return { "Y", n, a, b, d, c } end
local function Yx(n, len, d, x, y, z, c) return { "Yx", n, Vector3.new(len, d, d), Vector3.new(x, y, z), c } end
local V = Vector3.new

M.Specs = {
	-- PPSh-41: one-piece birch stock, the drum let in ahead of the trigger guard; slab receiver; round
	-- barrel jacket cut off on the slant at the muzzle (the built-in compensator); L flip rear sight
	PPSh41 = {
		Name = "PPSh-41", Action = "Auto", HandR = V(0.004, -0.03, 0.02), HandL = V(0, 0, -0.1), Muzzle = V(0, 0.048, -0.522),
		Parts = {
			-- (Fix15: the butt 4 cm further forward and the jacket 2.35 cm longer, as the v2 mesh: 834 mm overall)
			B("Buttplate", 0.045, 0.13, 0.012, 0, -0.0275, 0.314, BLUE),
			B("Butt", 0.042, 0.075, 0.22, 0, 0.0, 0.198, BIRCH),
			W("ButtToe", 0.042, 0.055, 0.22, 0, -0.065, 0.198, BIRCH, 0, 0, 180),
			B("Wrist", 0.036, 0.05, 0.09, 0, 0.0, 0.043, BIRCH),
			B("TriggerGuard", 0.012, 0.03, 0.055, 0, -0.04, -0.03, BLUE),
			B("Fore", 0.038, 0.045, 0.048, 0, -0.0025, -0.026, BIRCH),
			B("MagWell", 0.04, 0.03, 0.116, 0, 0.005, -0.108, BLUE),
			B("Receiver", 0.04, 0.045, 0.156, 0, 0.0425, -0.088, BLUE),
			-- the front block over the drum's top
			B("ReceiverFront", 0.04, 0.032, 0.06, 0, 0.049, -0.196, BLUE),
			B("RearSight", 0.02, 0.012, 0.03, 0, 0.071, -0.17, BLUE),
			B("Cocking", 0.012, 0.012, 0.02, 0.026, 0.045, -0.08, BLUE),
			Y("Jacket", V(0, 0.045, -0.226), V(0, 0.045, -0.4785), 0.042, BLUE),
			W("Compensator", 0.042, 0.042, 0.035, 0, 0.045, -0.496, BLUE, 0, 0, 180),
			B("FrontSight", 0.008, 0.018, 0.012, 0, 0.075, -0.448, BLUE),
			-- 71-round drum: its axis along the bore, 150 mm across and 52 mm deep, the front cover with the winding key
			Y("Drum", V(0, -0.042, -0.166), V(0, -0.042, -0.218), 0.150, BLUE),
			Y("DrumCap", V(0, -0.042, -0.218), V(0, -0.042, -0.2215), 0.044, BLUE),
			B("DrumKey", 0.038, 0.009, 0.004, 0, -0.042, -0.2235, BLUE),
			Y("Sling", V(-0.0335, 0.014, -0.105), V(-0.0335, -0.092, 0.24), 0.012, SLING_SU),
		},
	},
	-- PPS-43: all stamped steel, a box receiver running on into the slotted barrel shroud, curved 35-round
	-- magazine, the stock unfolded behind, U-shaped muzzle brake
	PPS43 = {
		Name = "PPS-43", Action = "Auto", HandR = V(0, -0.005, 0.005), HandL = V(0, 0, -0.258), Muzzle = V(0, 0.0835, -0.515),
		Parts = {
			B("Grip", 0.03, 0.095, 0.04, 0, -0.00606, 0.01298, GRIPWOOD, -15, 0, 0),
			W("GripFill", 0.03, 0.01035, 0.03864, 0, 0.03982, 0.00068, GRIPWOOD, 180, 0, 0),
			B("TriggerGuard", 0.01, 0.02, 0.06, 0, 0.035, -0.065, BLUE),
			-- (Fix15, the v2 mesh's layout: one stamped box receiver running on into the shroud, the lower frame under it
			--  forward to the magazine housing, the curved magazine going in on the slant well ahead of the trigger)
			B("Receiver", 0.029, 0.034, 0.4112, 0, 0.0835, -0.1324, BLUE),
			B("LowerFrame", 0.027, 0.0215, 0.4082, 0, 0.05575, -0.1309, BLUE),
			B("MagHousing", 0.032, 0.055, 0.076, 0, 0.0175, -0.258, BLUE),
			W("MagBend", 0.024, 0.02283, 0.038, 0, -0.010, -0.27383, BLUE, 31, 0, 0),
			B("Magazine", 0.024, 0.1321, 0.038, 0, -0.0764, -0.3137, BLUE, 31, 0, 0),
			B("MagBase", 0.027, 0.0065, 0.042, 0, -0.13581, -0.34942, BLUE, 31, 0, 0),
			B("Shroud", 0.029, 0.034, 0.155, 0, 0.0835, -0.4155, BLUE),
			Y("Barrel", V(0, 0.0835, -0.493), V(0, 0.0835, -0.5135), 0.018, BLUE),
			B("BrakeTop", 0.029, 0.0075, 0.0205, 0, 0.09675, -0.50325, BLUE),
			B("MuzzleBrake", 0.029, 0.0385, 0.0105, 0, 0.08125, -0.51875, BLUE),
			B("FrontSight", 0.021, 0.02, 0.018, 0, 0.1105, -0.47, BLUE),
			B("RearSight", 0.016, 0.017, 0.029, 0, 0.109, -0.1545, BLUE),
			B("Cocking", 0.01, 0.0095, 0.012, 0.0195, 0.08375, -0.011, BLUE),
			Yx("CockingKnob", 0.005, 0.011, 0.027, 0.0838, -0.011, BLUE),
			Y("StrutL", V(-0.012, 0.094, 0.0782), V(-0.012, 0.03, 0.325), 0.01, BLUE),
			Y("StrutR", V(0.012, 0.094, 0.0782), V(0.012, 0.03, 0.325), 0.01, BLUE),
			B("Buttplate", 0.035, 0.11, 0.012, 0, 0.01, 0.331, BLUE),
			Y("Sling", V(-0.021, 0.05, -0.2), V(-0.021, 0.0, 0.32), 0.01, SLING_SU),
		},
	},
	-- Thompson M1A1: the big slab receiver, smooth barrel, plain horizontal fore-end, 30-round stick,
	-- fixed rear sight with wings, cocking knob on the right, walnut butt and grip, parkerized
	ThompsonM1A1 = {
		Name = "Thompson M1A1", Action = "Auto", HandR = V(0, -0.02, 0.005), HandL = V(0, 0.072, -0.28), Muzzle = V(0, 0.103, -0.448),
		Parts = {
			B("Grip", 0.03, 0.09, 0.042, 0, -0.02538, 0.00981, WALNUT, -12, 0, 0),
			W("GripFill", 0.03, 0.00873, 0.04108, 0, 0.01863, 0.00046, WALNUT, 180, 0, 0),
			B("Frame", 0.03, 0.025, 0.21, 0, 0.0355, -0.045, PARK),
			B("TriggerGuard", 0.012, 0.025, 0.05, 0, 0.0105, -0.06, PARK),
			-- (Fix15, the v2 mesh's lengths: the long receiver runs back to the butt at z 0.159 and forward to -0.18; the
			--  barrel sits high in it; the fore-end from -0.193 to -0.378; 820 mm overall)
			B("Receiver", 0.034, 0.065, 0.339, 0, 0.0805, -0.0105, PARK),
			B("Magazine", 0.022, 0.132, 0.036, 0, -0.043, -0.109, PARK),
			B("MagBase", 0.025, 0.008, 0.04, 0, -0.113, -0.109, PARK),
			B("ForeEnd", 0.04, 0.038, 0.185, 0, 0.074, -0.2855, WALNUT),
			Y("Barrel", V(0, 0.103, -0.18), V(0, 0.103, -0.448), 0.02, PARK),
			B("FrontSight", 0.007, 0.023, 0.015, 0, 0.1245, -0.4375, PARK),
			B("RearSight", 0.024, 0.025, 0.06, 0, 0.1255, 0.106, PARK),
			B("Cocking", 0.016, 0.014, 0.014, 0.025, 0.1025, -0.064, PARK),
			B("Stock", 0.036, 0.05, 0.203, 0, 0.06, 0.2605, WALNUT),
			W("StockToe", 0.036, 0.07, 0.203, 0, 0.0, 0.2605, WALNUT, 0, 0, 180),
			B("Buttplate", 0.038, 0.122, 0.01, 0, 0.024, 0.367, PARK),
			Y("Sling", V(-0.026, 0.06, -0.3), V(-0.026, 0.01, 0.33), 0.012, SLING_US),
		},
	},
	-- M3 "grease gun": tube receiver, stamped grip, the wire stock out, the crank and the ejection-port
	-- cover on the right, a short barrel on its collar, parkerized
	M3 = {
		Name = "M3", Action = "Auto", HandR = V(0, -0.01, 0.005), HandL = V(0, 0.01, -0.212), Muzzle = V(0, 0.085, -0.455),
		Parts = {
			-- (Fix15, the v2 mesh's layout: the long trigger housing forward to the magazine housing at the front of the
			--  receiver, the cocking crank on the right beside it, the ejection-port cover over the magazine)
			Y("Receiver", V(0, 0.085, 0.05), V(0, 0.085, -0.249), 0.05, PARK),
			B("Grip", 0.028, 0.085, 0.04, 0, -0.00623, 0.01168, PARK, -15, 0, 0),
			W("GripFill", 0.028, 0.01035, 0.03864, 0, 0.03482, 0.00068, PARK, 180, 0, 0),
			B("Frame", 0.026, 0.02, 0.2186, 0, 0.05, -0.0793, PARK),
			B("TriggerGuard", 0.01, 0.022, 0.05, 0, 0.029, -0.065, PARK),
			B("MagWell", 0.033, 0.096, 0.0464, 0, 0.012, -0.2118, PARK),
			B("Magazine", 0.022, 0.154, 0.032, 0, -0.113, -0.212, PARK),
			B("MagBase", 0.025, 0.006, 0.035, 0, -0.193, -0.212, PARK),
			Y("BarrelCollar", V(0, 0.085, -0.249), V(0, 0.085, -0.286), 0.054, PARK),
			Y("Barrel", V(0, 0.085, -0.286), V(0, 0.085, -0.455), 0.019, PARK),
			B("PortCover", 0.006, 0.03, 0.07, 0.028, 0.092, -0.188, PARK),
			Yx("CrankBoss", 0.0075, 0.016, 0.01625, 0.03, -0.133, PARK),
			B("Crank", 0.004, 0.009, 0.064, 0.022, 0.038, -0.163, PARK, 17.2, 0, 0),
			Yx("CrankHandle", 0.008, 0.01, 0.028, 0.0475, -0.192, PARK),
			B("RearSight", 0.012, 0.02, 0.012, 0, 0.12, 0.04, PARK),
			B("FrontSight", 0.006, 0.02, 0.012, 0, 0.12, -0.241, PARK),
			Y("StockL", V(-0.022, 0.07, 0.05), V(-0.022, 0.06, 0.335), 0.01, PARK),
			Y("StockR", V(0.022, 0.07, 0.05), V(0.022, 0.06, 0.335), 0.01, PARK),
			Yx("ButtBar", 0.034, 0.01, 0, 0.06, 0.335, PARK),
			B("ButtUpright", 0.01, 0.086, 0.01, 0, 0.012, 0.335, PARK),
			Y("Sling", V(-0.04, 0.085, -0.2), V(-0.04, 0.05, 0.3), 0.012, SLING_US),
		},
	},
	-- Sten Mk II: tube receiver, the box trigger housing, the skeleton tube butt, magazine out to the left,
	-- the short barrel sleeve, cocking knob on the right
	StenMk2 = {
		Name = "Sten Mk II", Action = "Auto", HandR = V(0, 0.005, 0.045), HandL = V(-0.06, 0.06, -0.262), Muzzle = V(0, 0.06, -0.457),
		Parts = {
			-- (Fix15, the v2 mesh: the magazine housing at the FRONT of the receiver, the left hand holds it)
			Y("Receiver", V(0, 0.06, 0.08), V(0, 0.06, -0.309), 0.045, BLUE),
			B("TriggerHousing", 0.03, 0.0525, 0.09, 0, 0.01125, -0.015, BLUE),
			B("TriggerGuard", 0.01, 0.025, 0.04, 0, -0.0275, -0.03, BLUE),
			Y("StockTube", V(0, 0.05, 0.085), V(0, 0.02, 0.32), 0.02, BLUE),
			B("Buttplate", 0.03, 0.12, 0.012, 0, 0.0, 0.326, BLUE),
			B("MagHousing", 0.0315, 0.034, 0.057, -0.03825, 0.06, -0.2615, BLUE),
			B("Magazine", 0.158, 0.022, 0.032, -0.133, 0.06, -0.2615, BLUE),
			Y("Sleeve", V(0, 0.06, -0.309), V(0, 0.06, -0.383), 0.036, BLUE),
			Y("Barrel", V(0, 0.06, -0.383), V(0, 0.06, -0.457), 0.018, BLUE),
			B("FrontSight", 0.006, 0.018, 0.01, 0, 0.0915, -0.301, BLUE),
			B("RearSight", 0.016, 0.02, 0.01, 0, 0.0925, 0.07, BLUE),
			B("Cocking", 0.02, 0.014, 0.014, 0.0325, 0.06, 0.02, BLUE),
			Y("Sling", V(0.032, 0.05, -0.32), V(0.032, 0.0, 0.31), 0.012, SLING_UK),
		},
	},
	-- Sten Mk V: the Mk II's works with a wooden butt and pistol grip and the No.4 rifle's foresight
	StenMk5 = {
		Name = "Sten Mk V", Action = "Auto", HandR = V(0, -0.06, 0.005), HandL = V(-0.06, 0.06, -0.262), Muzzle = V(0, 0.06, -0.457),
		Parts = {
			Y("Receiver", V(0, 0.06, 0.08), V(0, 0.06, -0.309), 0.045, BLUE),
			B("TriggerHousing", 0.03, 0.0525, 0.09, 0, 0.01125, -0.015, BLUE),
			B("Grip", 0.03, 0.08, 0.04, 0, -0.05828, 0.01875, WALNUT, -12, 0, 0),
			W("GripFill", 0.03, 0.00832, 0.03913, 0, -0.01916, 0.01044, WALNUT, 180, 0, 0),
			B("TriggerGuard", 0.01, 0.025, 0.04, 0, -0.0275, -0.045, BLUE),
			B("StockNeck", 0.03, 0.04, 0.12, 0, 0.04, 0.145, WALNUT),
			B("StockButt", 0.036, 0.11, 0.13, 0, 0.015, 0.27, WALNUT),
			B("Buttplate", 0.038, 0.112, 0.01, 0, 0.015, 0.34, BLUE),
			B("MagHousing", 0.0315, 0.034, 0.057, -0.03825, 0.06, -0.2615, BLUE),
			B("Magazine", 0.158, 0.022, 0.032, -0.133, 0.06, -0.2615, BLUE),
			Y("Sleeve", V(0, 0.06, -0.309), V(0, 0.06, -0.383), 0.036, BLUE),
			Y("Barrel", V(0, 0.06, -0.383), V(0, 0.06, -0.457), 0.018, BLUE),
			B("FrontSightEarL", 0.005, 0.026, 0.014, -0.0095, 0.0897, -0.37, BLUE),
			B("FrontSightEarR", 0.005, 0.026, 0.014, 0.0095, 0.0897, -0.37, BLUE),
			B("FrontSight", 0.004, 0.02, 0.006, 0, 0.088, -0.37, BLUE),
			B("RearSight", 0.016, 0.02, 0.01, 0, 0.0925, 0.07, BLUE),
			B("Cocking", 0.02, 0.014, 0.014, 0.0325, 0.06, 0.02, BLUE),
			Y("Sling", V(0.032, 0.05, -0.32), V(0.032, 0.0, 0.3), 0.012, SLING_UK),
		},
	},
	-- MP 40: tube receiver over the Margolit lower housing and grip, 32-round box in the magwell ahead,
	-- the resting bar under the barrel, hooded foresight, cocking handle on the LEFT, the stock unfolded
	MP40 = {
		Name = "MP 40", Action = "Auto", HandR = V(0, -0.024, 0.005), HandL = V(0, 0.045, -0.27), Muzzle = V(0, 0.087, -0.538),
		Parts = {
			-- (Fix15, the v2 mesh: the receiver tube on to the barrel collar at -0.372, the magazine housing well ahead
			--  of the trigger where the left hand holds it, the flip rear sight forward on the receiver, the longer barrel)
			Y("Receiver", V(0, 0.087, 0.047), V(0, 0.087, -0.352), 0.04, BLUE),
			Y("Collar", V(0, 0.087, -0.352), V(0, 0.087, -0.372), 0.046, BLUE),
			B("Housing", 0.03, 0.043, 0.252, 0, 0.0455, -0.106, BAKE),
			B("Grip", 0.03, 0.085, 0.042, 0, -0.02232, 0.01091, BAKE, -14, 0, 0),
			W("GripFill", 0.03, 0.01016, 0.04075, 0, 0.01892, 0.00062, BAKE, 180, 0, 0),
			B("TriggerGuard", 0.01, 0.022, 0.05, 0, 0.013, -0.06, BLUE),
			B("MagWell", 0.034, 0.045, 0.076, 0, 0.0445, -0.27, BLUE),
			B("Magazine", 0.022, 0.172, 0.034, 0, -0.064, -0.278, BLUE),
			B("MagBase", 0.026, 0.008, 0.038, 0, -0.154, -0.278, BLUE),
			Y("Barrel", V(0, 0.087, -0.372), V(0, 0.087, -0.522), 0.02, BLUE),
			Y("MuzzleNut", V(0, 0.087, -0.522), V(0, 0.087, -0.538), 0.025, BLUE),
			B("RestBar", 0.011, 0.015, 0.027, 0, 0.0695, -0.4755, BAKE),
			B("FrontSight", 0.012, 0.016, 0.016, 0, 0.1075, -0.526, BLUE),
			B("RearSight", 0.016, 0.014, 0.027, 0, 0.114, -0.1355, BLUE),
			B("Cocking", 0.022, 0.012, 0.012, -0.032, 0.085, -0.04, BLUE),
			Y("StrutL", V(-0.016, 0.03, 0.06), V(-0.016, 0.06, 0.35), 0.009, BLUE),
			Y("StrutR", V(0.016, 0.03, 0.06), V(0.016, 0.06, 0.35), 0.009, BLUE),
			B("Buttplate", 0.045, 0.1, 0.012, 0, 0.045, 0.357, BLUE),
			Y("Sling", V(-0.03, 0.06, -0.25), V(-0.03, 0.0, 0.34), 0.012, LEATHER_DK),
		},
	},
	-- M1 Garand: walnut stock with the upper and lower handguards and two bands, the aperture rear sight
	-- with its windage knob, the operating-rod handle on the right, the gas cylinder under the muzzle, the
	-- eared foresight, a clip of brass rounds in the open receiver, the M1907 leather sling slack beneath
	Garand = {
		Name = "M1 Garand", Action = "Semi", HandR = V(0.004, -0.03, 0.02), HandL = V(0, 0.01, -0.38), Muzzle = V(0, 0.045, -0.74),
		Parts = {
			B("Buttplate", 0.046, 0.135, 0.01, 0, -0.03, 0.355, PARK),
			B("Butt", 0.044, 0.075, 0.22, 0, 0.0, 0.24, GWOOD),
			W("ButtToe", 0.044, 0.06, 0.22, 0, -0.0675, 0.24, GWOOD, 0, 0, 180),
			B("Wrist", 0.036, 0.05, 0.13, 0, 0.0, 0.065, GWOOD),
			B("Receiver", 0.034, 0.04, 0.2, 0, 0.05, -0.105, PARK),
			B("Clip", 0.02, 0.006, 0.05, 0, 0.073, -0.09, BRASS),
			B("StockMid", 0.04, 0.04, 0.2, 0, 0.01, -0.105, GWOOD),
			B("TriggerGuard", 0.012, 0.03, 0.07, 0, -0.025, -0.035, PARK),
			B("RearSight", 0.03, 0.02, 0.025, 0, 0.08, -0.02, PARK),
			Yx("WindageKnob", 0.008, 0.016, -0.019, 0.08, -0.02, PARK),
			B("OpRodHandle", 0.016, 0.012, 0.02, 0.025, 0.05, -0.12, PARK),
			Y("Barrel", V(0, 0.045, -0.605), V(0, 0.045, -0.74), 0.022, PARK),
			B("HandguardRear", 0.032, 0.018, 0.18, 0, 0.066, -0.31, GWOOD),
			B("BandUpper", 0.032, 0.018, 0.015, 0, 0.066, -0.4075, PARK),
			B("HandguardFront", 0.032, 0.018, 0.165, 0, 0.066, -0.4975, GWOOD),
			B("ForeRear", 0.042, 0.063, 0.195, 0, 0.0255, -0.3025, GWOOD),
			B("BandLower", 0.044, 0.063, 0.015, 0, 0.0255, -0.4075, PARK),
			B("ForeFront", 0.042, 0.063, 0.19, 0, 0.0255, -0.51, GWOOD),
			B("GasCylinder", 0.03, 0.03, 0.11, 0, 0.0185, -0.66, PARK),
			B("SightEarL", 0.005, 0.025, 0.012, -0.0095, 0.066, -0.71, PARK),
			B("SightEarR", 0.005, 0.025, 0.012, 0.0095, 0.066, -0.71, PARK),
			B("SightPost", 0.004, 0.02, 0.006, 0, 0.066, -0.71, PARK),
			Y("Sling", V(0, -0.0125, -0.40), V(0, -0.12, -0.05), 0.012, LEATHER),
			Y("Sling2", V(0, -0.12, -0.05), V(0, -0.1, 0.30), 0.012, LEATHER),
		},
	},
}

-- build one gun into model G, welded to grip; k = the rig factor. Returns the spec.
function M.Build(G, grip, kind, k)
	local spec = M.Specs[kind]
	if not spec then return nil end
	local s = M.SCALE * (k or 1)
	for _, d in spec.Parts do
		local p
		if d[1] == "W" then p = Instance.new("WedgePart") else p = Instance.new("Part") end
		p.Name = d[2]
		local col = d[1] == "Y" and d[6] or d[5]
		if d[1] == "Y" then
			local a, b = d[3] * s, d[4] * s
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new((b - a).Magnitude, d[5] * s, d[5] * s)
			p.CFrame = grip.CFrame * (CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.rad(90), 0))
		elseif d[1] == "Yx" then
			p.Shape = Enum.PartType.Cylinder
			p.Size = d[3] * s
			p.CFrame = grip.CFrame * CFrame.new(d[4] * s)
		else
			p.Size = d[3] * s
			local r = d[6]
			p.CFrame = grip.CFrame * CFrame.new(d[4] * s) * CFrame.Angles(math.rad(r.X), math.rad(r.Y), math.rad(r.Z))
		end
		p.Color = col[1]; p.Material = col[2]
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		p.Anchored = false; p.Massless = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		local w = Instance.new("WeldConstraint"); w.Part0 = grip; w.Part1 = p; w.Parent = p
		p.Parent = G
	end
	return spec
end
return M
