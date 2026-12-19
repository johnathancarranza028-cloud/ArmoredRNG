--[[
	DigInSkins (data only) - season skins for the Dig-in templates (Builder, 14 Dec 2026; the Dig-in Defences note,
	Field Defences by Nation). Every part in ServerStorage.DigInTemplates has a Role attribute; a skin gives each Role
	a look:  { C = {r, g, b}, M = "Material", V = "MaterialVariant" or nil, Hide = true or nil }
	  * C, M, V: set Color, Material and MaterialVariant (V = "" clears it). MeshParts (Branches, CutGrass) keep their
	    SurfaceAppearance, so Color does nothing on them: they are only kept or hidden.
	  * Hide: Transparency 1, CanCollide and CanQuery off (no foliage in the desert or on snow).
	  * A Role missing from a skin keeps the template's own look (= Summer).
	Summer is what the templates are built in. Colours follow FM 5-20 (1944) Table II [F20]:
	  summer and tropical, mostly dark green with light green and field drab; desert, mostly sand with earth yellow and
	  earth red plus very black shadows [F20 54]; snow, white [F20 58]. Winter works use packed snow over the earth [TM].
	Seasons: Summer, Winter, Desert, DesertRock (stone sangar look where the ground is rock), Jungle.
	Foxholes_Soviet (quality pass, 14 Dec): its liner is in two bands, topsoil (Wall) over a lighter subsoil (Subsoil;
	Kursk chernozem over loess loam), and its revetted pits have brushwood withies on stakes (Wattle). Its Summer
	colours are lighter than the table below so the holes read as holes from above: Wall 92,77,60; Subsoil 158,130,94;
	Floor 126,106,80; Spoil 104,88,66; Print 84,94,52; PrintMud 74,64,48 (Mud); Wattle 84,70,52.
	S.ByArea is a SUGGESTION (Workspace.Areas names -> season) for the Coder and Designer to confirm; the Dig-in note's
	front overrides list Moscow, Leningrad, Bastogne and Bulge as winter and Tunisia as desert.
]]
local S = {}

S.Skins = {}

S.Skins.Summer = {
	Turf = { C = { 98, 110, 58 }, M = "Grass" },
	TurfTop = { C = { 106, 118, 63 }, M = "Grass" },
	Face = { C = { 62, 53, 42 }, M = "Ground" },
	Wall = { C = { 46, 39, 31 }, M = "Ground" },
	Floor = { C = { 70, 60, 47 }, M = "Ground" },
	Ramp = { C = { 66, 56, 44 }, M = "Ground" },
	Spoil = { C = { 76, 64, 49 }, M = "Ground" },
	Stripped = { C = { 78, 68, 52 }, M = "Ground" },
	Print = { C = { 81, 92, 49 }, M = "Grass" },
	PrintMud = { C = { 38, 32, 27 }, M = "Mud" },
	Wood = { C = { 110, 86, 58 }, M = "Wood" },
	Pole = { C = { 92, 74, 52 }, M = "Wood" },
	Stake = { C = { 104, 84, 60 }, M = "Wood" },
	Revetment = { C = { 92, 76, 55 }, M = "Wood" },
	Subsoil = { C = { 158, 130, 94 }, M = "Ground" },
	Wattle = { C = { 84, 70, 52 }, M = "Wood" },
	Twine = { C = { 186, 172, 136 }, M = "Fabric" },
	Steel = { C = { 72, 74, 72 }, M = "Metal" },
	NetCord = { C = { 78, 82, 56 }, M = "Fabric" },
	NetRope = { C = { 92, 88, 64 }, M = "Fabric" },
	GarnishDark = { C = { 72, 88, 48 }, M = "Fabric", V = "CamoScrim" },
	GarnishMid = { C = { 98, 114, 62 }, M = "Fabric", V = "CamoScrim2" },
	GarnishLight = { C = { 116, 132, 72 }, M = "Fabric", V = "CamoScrim1" },
	GarnishDrab = { C = { 118, 104, 74 }, M = "Fabric", V = "CamoScrim3" },
	GarnishBrown = { C = { 86, 70, 48 }, M = "Fabric", V = "CamoScrim2" },
}

-- Snow fronts: packed snow on the banks and parapets [TM], white garnish [F20 58]; fresh spoil is dark earth on the
-- snow until it is covered (Stage 1-2 only); broadleaf branches and cut grass are hidden.
S.Skins.Winter = {
	Turf = { C = { 226, 230, 234 }, M = "Snow" },
	TurfTop = { C = { 238, 241, 244 }, M = "Snow" },
	Face = { C = { 184, 188, 192 }, M = "Snow" },
	Wall = { C = { 100, 92, 84 }, M = "Ground" },          -- frozen earth in the cut (lighter 14 Dec: holes read as black on snow)
	Floor = { C = { 160, 158, 154 }, M = "Snow" },          -- trodden snow
	Ramp = { C = { 168, 166, 162 }, M = "Snow" },
	Spoil = { C = { 96, 86, 76 }, M = "Ground" },
	Stripped = { C = { 112, 102, 92 }, M = "Ground" },      -- snow scraped back to the earth
	Print = { C = { 196, 200, 204 }, M = "Snow" },          -- packed track prints
	PrintMud = { C = { 104, 96, 88 }, M = "Mud" },          -- slush
	Revetment = { C = { 86, 76, 64 }, M = "Wood" },
	Subsoil = { C = { 132, 122, 110 }, M = "Ground" },    -- frozen subsoil, lighter than the topsoil
	Wattle = { C = { 80, 70, 58 }, M = "Wood" },
	GarnishDark = { C = { 222, 224, 222 }, M = "Fabric", V = "" },        -- plain white cloth (burlap texture reads beige)
	GarnishMid = { C = { 236, 236, 232 }, M = "Fabric", V = "" },
	GarnishLight = { C = { 246, 246, 244 }, M = "Fabric", V = "" },
	GarnishDrab = { C = { 198, 196, 188 }, M = "Fabric", V = "CamoScrim3" }, -- a few hessian patches left
	GarnishBrown = { C = { 150, 142, 128 }, M = "Fabric", V = "CamoScrim3" },
	NetCord = { C = { 168, 166, 156 }, M = "Fabric" },
	NetRope = { C = { 176, 172, 160 }, M = "Fabric" },
	Branches = { Hide = true },
	CutGrass = { Hide = true },
}

-- Desert (sand and gravel): sand banks, sand-coloured garnish with earth yellow, earth red and black shadow
-- patches [F20 54]; no foliage.
S.Skins.Desert = {
	Turf = { C = { 196, 170, 124 }, M = "Sand" },
	TurfTop = { C = { 204, 180, 134 }, M = "Sand" },
	Face = { C = { 172, 142, 102 }, M = "Sandstone" },
	Wall = { C = { 152, 122, 86 }, M = "Sandstone" },
	Floor = { C = { 186, 158, 114 }, M = "Sand" },
	Ramp = { C = { 180, 152, 110 }, M = "Sand" },
	Spoil = { C = { 176, 146, 104 }, M = "Sand" },
	Stripped = { C = { 184, 156, 112 }, M = "Sand" },
	Print = { C = { 178, 152, 112 }, M = "Sand" },
	PrintMud = { C = { 156, 128, 92 }, M = "Sand" },
	Revetment = { C = { 178, 154, 110 }, M = "Fabric" },    -- sand-filled bags / hessian [F44 25a]
	Stake = { C = { 120, 100, 74 }, M = "Wood" },
	Subsoil = { C = { 200, 174, 132 }, M = "Sandstone" },
	Wattle = { Hide = true },                             -- no brushwood in the desert: the cut face shows
	GarnishDark = { C = { 200, 176, 128 }, M = "Fabric", V = "CamoScrim" },   -- sand
	GarnishMid = { C = { 184, 150, 82 }, M = "Fabric", V = "CamoScrim2" },    -- earth yellow
	GarnishLight = { C = { 216, 198, 156 }, M = "Fabric", V = "CamoScrim1" }, -- light sand
	GarnishDrab = { C = { 148, 94, 62 }, M = "Fabric", V = "CamoScrim3" },    -- earth red
	GarnishBrown = { C = { 34, 30, 28 }, M = "Fabric", V = "CamoScrim2" },    -- black shadow
	NetCord = { C = { 150, 132, 98 }, M = "Fabric" },
	NetRope = { C = { 160, 140, 104 }, M = "Fabric" },
	Branches = { Hide = true },
	CutGrass = { Hide = true },
}

-- Rocky desert and Italy: the stone sangar, a breastwork of stacked stone where digging is impracticable [SG]
-- (use where the ground under the footprint is Rock, Slate, Basalt or Sandstone). Same as Desert otherwise.
S.Skins.DesertRock = table.clone(S.Skins.Desert)
S.Skins.DesertRock.Turf = { C = { 150, 134, 110 }, M = "Rock" }
S.Skins.DesertRock.TurfTop = { C = { 160, 144, 118 }, M = "Rock" }
S.Skins.DesertRock.Face = { C = { 140, 124, 100 }, M = "Slate" }
S.Skins.DesertRock.Revetment = { C = { 132, 118, 96 }, M = "Slate" }
S.Skins.DesertRock.Stake = { Hide = true }
S.Skins.DesertRock.Subsoil = { C = { 168, 156, 136 }, M = "Slate" }

-- Jungle and tropical islands: dark green sods, red-brown soil, dark green garnish with light green and field drab
-- [F20 Table II]; revetment logs greyer (palm) - coconut log and sand is the Pacific wall (EST).
S.Skins.Jungle = {
	Turf = { C = { 60, 82, 40 }, M = "Grass" },
	TurfTop = { C = { 68, 92, 44 }, M = "Grass" },
	Face = { C = { 80, 56, 40 }, M = "Ground" },
	Wall = { C = { 62, 44, 32 }, M = "Ground" },
	Floor = { C = { 74, 56, 40 }, M = "Mud" },
	Ramp = { C = { 72, 54, 40 }, M = "Mud" },
	Spoil = { C = { 92, 64, 44 }, M = "Ground" },
	Stripped = { C = { 88, 64, 46 }, M = "Ground" },
	Print = { C = { 56, 76, 38 }, M = "Grass" },
	PrintMud = { C = { 52, 40, 30 }, M = "Mud" },
	Revetment = { C = { 112, 98, 78 }, M = "Wood" },
	Subsoil = { C = { 132, 74, 46 }, M = "Ground" },     -- red laterite under the humus (EST)
	Wattle = { C = { 104, 92, 66 }, M = "Wood" },
	GarnishDark = { C = { 48, 66, 34 }, M = "Fabric", V = "CamoScrim" },
	GarnishMid = { C = { 70, 92, 46 }, M = "Fabric", V = "CamoScrim2" },
	GarnishLight = { C = { 96, 120, 60 }, M = "Fabric", V = "CamoScrim1" },
	GarnishDrab = { C = { 104, 92, 64 }, M = "Fabric", V = "CamoScrim3" },
	GarnishBrown = { C = { 66, 54, 38 }, M = "Fabric", V = "CamoScrim2" },
}

-- Suggested season per area (Workspace.Areas child names). To confirm: Stalingrad (Nov 1942 - Feb 1943 was winter;
-- the map's own look decides), Iwo Jima (black volcanic ash: an Ash skin would fit better than Jungle or Summer).
S.ByArea = {
	Moscow = "Winter", Leningrad = "Winter", Bastogne = "Winter", Bulge = "Winter",
	Tunisia = "Desert",
	NewGuinea = "Jungle", JLuzon = "Jungle", JLeyte = "Jungle", JSaipan = "Jungle", JPeleliu = "Jungle",
	Pacific = "Jungle", Okinawa = "Jungle",
	-- every other area: Summer
}
S.Default = "Summer"

return S
