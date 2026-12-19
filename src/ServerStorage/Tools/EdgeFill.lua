--[[
	EdgeFill — the terrain ground behind every map-edge berm, out to the Border walls (Builder, 11 Dec 2026).
	Without it a player on foot who jumps a berm (or walks off the camp pocket, or a Japanese map's east edge)
	falls into the void. FrontPipeline phase 1 clears a front's terrain with Air, so the pipeline calls
	EdgeFill.Apply(id) after phase 1 and again after phase 2 (AreaApproach sculpts terrain and builds the berms).

	DATA  EdgeFill.Regions[front] = list of
	  { "B", material, x0, x1, z0, z1, surface }                    a flat block
	  { "W", material, xHigh, surfHigh, xLow, surfLow, z0, z1 }     a slope across X (J east trenches)
	X is relative to the front's AreaDefs Origin (fronts sit 600 apart, so a moved front stays on the 4-stud
	voxel grid); Z and Y are world values. "surface" is the walkable smooth-terrain surface the Builder measured:
	the fill itself runs from Y BOTTOM (-12) to surface - BELOW (2), which is how Terrain:FillBlock's result reads.
	Source: the Builder's log ServerStorage.MapBackup.EdgeVoid_preFill.TerrainFillRegions (not read by code).
	Corrections (11 Dec, Coder), so the data matches the terrain as it stands and a re-fill changes nothing:
	  * Kursk: the strips' outer ends (Z -343.56, 120.44, 200.44, not -343 / 121 / 201): Kursk was filled first
	    and then trimmed, so the last voxel row reads 0.44 studs, not 1.
	  * JNagasaki's east slope: surface 13.31 -> 2.46 (the log says 14.7 -> 3.8; the terrain is 1.4 lower).
	South camp edge (11 Dec, Coder batch 7): the last entries of Kursk, Normandy, Bulge, DDay, NewGuinea, Berlin,
	Okinawa, Bastogne, Moscow and Vienna (Z 200-208) replace the Ground.CampPockets parts that sat inside BorderS
	(house rule: no overlapping parts). The ground you see past the camp's south edge is now terrain, as it already
	was past the E/W edges. They start at Z 196, under the camp pockets' last 4 studs (surface 3.9, just under the
	parts' top at 4), so the smooth terrain runs on level past the wall instead of rounding down at Z 200.
	Originals: ServerStorage.MapBackup.BorderOverlap_preFix.

	API (server / Edit only; no per-frame work)
	  EdgeFill.Plan(id)          dry run: how many voxels Apply would raise (0 = the fills are already there)
	  EdgeFill.Apply(id)         writes them; returns a summary string. Idempotent: occupancy only ever rises to
	                             the fill's own value (max-merge, as FillBlock does), nothing is lowered or removed,
	                             water is left alone, and a second call changes 0 voxels.
	  opts.Origin (Vector3)       build a front's fills at another origin (a multiple of 4 in X): for tests.
	  EdgeFill.ApplyAll()        every front in Regions.
	  Fronts with no edge void (Paris, Pacific, Leningrad) have no entry: Apply returns "no fills".
]]
local E = {}
E.BOTTOM = -12
E.BELOW = 2
local VOX = 4

E.Regions = {
	Kursk = {
		{ "B", "Grass", -258, 258, -355, -343.56, 3.8 },
		{ "B", "Grass", -258, -58, -347, -301, 3.8 },
		{ "B", "Grass", 58, 258, -347, -301, 3.8 },
		{ "B", "Grass", 142, 258, -305, -299, 3.8 },
		{ "B", "Grass", -190, -174, -305, -299, 3.8 },
		{ "B", "Grass", 118, 134, -305, -299, 3.8 },
		{ "B", "Grass", -174, -58, -305, -299, 3.8 },
		{ "B", "Grass", 86, 102, -305, -299, 3.8 },
		{ "B", "Grass", -258, -238, -305, -299, 3.8 },
		{ "B", "Grass", -258, -246, -303, -297, 3.8 },
		{ "B", "Grass", -170, -74, -303, -297, 3.8 },
		{ "B", "Grass", 158, 258, -303, -297, 3.8 },
		{ "B", "Grass", 248, 258, -301, 117, 3.8 },
		{ "B", "Grass", -258, -248, -301, 117, 3.8 },
		{ "B", "Grass", 90, 258, 113, 120.44, 3.8 },
		{ "B", "Grass", -258, -90, 113, 120.44, 3.8 },
		{ "B", "Grass", 248, 258, 117, 200.44, 3.8 },
		{ "B", "Grass", -258, -248, 117, 200.44, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "Grass", -258, -252, 196, 208, 3.9 },
		{ "B", "Grass", -252, -90, 196, 206, 3.9 },
		{ "B", "Grass", -90, 90, 196, 208, 3.9 },
		{ "B", "Grass", 90, 252, 196, 206, 3.9 },
		{ "B", "Grass", 252, 258, 196, 208, 3.9 },
	},
	Normandy = {
		{ "B", "Grass", -258, 258, -355, -343, 3.8 },
		{ "B", "Grass", -258, -58, -347, -301, 3.8 },
		{ "B", "Grass", -126, -74, -305, -299, 3.8 },
		{ "B", "Grass", -258, -162, -305, -299, 3.8 },
		{ "B", "Grass", -258, -166, -303, -297, 3.8 },
		{ "B", "Grass", -122, -78, -303, -297, 3.8 },
		{ "B", "Grass", 58, 258, -347, -297, 3.8 },
		{ "B", "Grass", -258, -248, -301, 117, 3.8 },
		{ "B", "Grass", 248, 258, -301, 117, 3.8 },
		{ "B", "Grass", -258, -90, 113, 121, 3.8 },
		{ "B", "Grass", 90, 258, 113, 121, 3.8 },
		{ "B", "Grass", -258, -248, 117, 201, 3.8 },
		{ "B", "Grass", 248, 258, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "Grass", -258, -252, 196, 208, 3.9 },
		{ "B", "Grass", -252, -90, 196, 206, 3.9 },
		{ "B", "Grass", -90, 90, 196, 208, 3.9 },
		{ "B", "Grass", 90, 252, 196, 206, 3.9 },
		{ "B", "Grass", 252, 258, 196, 208, 3.9 },
	},
	Bulge = {
		{ "B", "Snow", -258, 258, -355, -343, 3.8 },
		{ "B", "Snow", 58, 258, -347, -301, 3.8 },
		{ "B", "Snow", -258, -58, -347, -301, 3.8 },
		{ "B", "Snow", 158, 258, -305, -299, 3.8 },
		{ "B", "Snow", -258, -206, -305, -299, 3.8 },
		{ "B", "Snow", -186, -66, -305, -299, 3.8 },
		{ "B", "Snow", 102, 122, -305, -299, 3.8 },
		{ "B", "Snow", -182, -70, -303, -297, 3.8 },
		{ "B", "Snow", 106, 118, -303, -297, 3.8 },
		{ "B", "Snow", -258, -210, -303, -297, 3.8 },
		{ "B", "Snow", 162, 258, -303, -297, 3.8 },
		{ "B", "Snow", -258, -248, -301, 117, 3.8 },
		{ "B", "Snow", 248, 258, -301, 117, 3.8 },
		{ "B", "Snow", -258, -90, 113, 121, 3.8 },
		{ "B", "Snow", 90, 258, 113, 121, 3.8 },
		{ "B", "Snow", -258, -248, 117, 201, 3.8 },
		{ "B", "Snow", 248, 258, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "Snow", -258, -252, 196, 208, 3.9 },
		{ "B", "Snow", -252, -90, 196, 206, 3.9 },
		{ "B", "Snow", -90, 90, 196, 208, 3.9 },
		{ "B", "Snow", 90, 252, 196, 206, 3.9 },
		{ "B", "Snow", 252, 258, 196, 208, 3.9 },
	},
	DDay = {
		{ "B", "Sand", -258, 258, -355, -343, 3.8 },
		{ "B", "Sand", -258, -58, -347, -301, 3.8 },
		{ "B", "Sand", -174, -58, -305, -299, 3.8 },
		{ "B", "Sand", -258, -182, -305, -299, 3.8 },
		{ "B", "Sand", -170, -58, -303, -297, 3.8 },
		{ "B", "Sand", -258, -186, -303, -297, 3.8 },
		{ "B", "Sand", 58, 258, -347, -297, 3.8 },
		{ "B", "Sand", 248, 258, -301, 117, 3.8 },
		{ "B", "Sand", -258, -248, -301, 117, 3.8 },
		{ "B", "Sand", 90, 258, 113, 121, 3.8 },
		{ "B", "Sand", -258, -90, 113, 121, 3.8 },
		{ "B", "Sand", 248, 258, 117, 201, 3.8 },
		{ "B", "Sand", -258, -248, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "Sand", -258, -252, 196, 208, 3.9 },
		-- (DDay: the last 16 studs at each side start at Z 200: its higher dune terrain by the E/W walls would
		-- otherwise lift the fill through the corner pockets' tops)
		{ "B", "Sand", -252, -232, 200, 206, 3.9 },
		{ "B", "Sand", -232, -90, 196, 206, 3.9 },
		{ "B", "Sand", -90, 90, 196, 208, 3.9 },
		{ "B", "Sand", 90, 232, 196, 206, 3.9 },
		{ "B", "Sand", 232, 252, 200, 206, 3.9 },
		{ "B", "Sand", 252, 258, 196, 208, 3.9 },
	},
	NewGuinea = {
		{ "B", "LeafyGrass", -258, 258, -355, -311, 3.8 },
		{ "B", "LeafyGrass", 10, 258, -315, -301, 3.8 },
		{ "B", "LeafyGrass", 138, 258, -305, -299, 3.8 },
		{ "B", "LeafyGrass", 10, 94, -305, -299, 3.8 },
		{ "B", "LeafyGrass", 10, 90, -303, -297, 3.8 },
		{ "B", "LeafyGrass", 142, 258, -303, -297, 3.8 },
		{ "B", "LeafyGrass", -258, -10, -315, -297, 3.8 },
		{ "B", "LeafyGrass", 248, 258, -301, 117, 3.8 },
		{ "B", "LeafyGrass", -258, -248, -301, 117, 3.8 },
		{ "B", "LeafyGrass", 90, 258, 113, 121, 3.8 },
		{ "B", "LeafyGrass", -258, -90, 113, 121, 3.8 },
		{ "B", "LeafyGrass", 248, 258, 117, 201, 3.8 },
		{ "B", "LeafyGrass", -258, -248, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "LeafyGrass", -258, -252, 196, 208, 3.9 },
		{ "B", "LeafyGrass", -252, -90, 196, 206, 3.9 },
		{ "B", "LeafyGrass", -90, 90, 196, 208, 3.9 },
		{ "B", "LeafyGrass", 90, 252, 196, 206, 3.9 },
		{ "B", "LeafyGrass", 252, 258, 196, 208, 3.9 },
	},
	Berlin = {
		{ "B", "Ground", -232, 258, -355, -311, 3.8 },
		{ "B", "Ground", -232, -10, -315, -297, 3.8 },
		{ "B", "Ground", 10, 258, -315, -297, 3.8 },
		{ "B", "Ground", 248, 258, -301, 117, 3.8 },
		{ "B", "Ground", -232, -90, 113, 121, 3.8 },
		{ "B", "Ground", 90, 258, 113, 121, 3.8 },
		{ "B", "Ground", 248, 258, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "Ground", -228, -90, 196, 206, 3.9 },
		{ "B", "Ground", -90, 90, 196, 208, 3.9 },
		{ "B", "Ground", 90, 252, 196, 206, 3.9 },
		{ "B", "Ground", 252, 258, 196, 208, 3.9 },
	},
	Okinawa = {
		{ "B", "LeafyGrass", -232, 258, -355, -311, 3.8 },
		{ "B", "LeafyGrass", -232, -10, -315, -301, 3.8 },
		{ "B", "LeafyGrass", 10, 258, -315, -301, 3.8 },
		{ "B", "LeafyGrass", 230, 258, -305, -299, 3.8 },
		{ "B", "LeafyGrass", 10, 38, -305, -299, 3.8 },
		{ "B", "LeafyGrass", -38, -10, -305, -299, 3.8 },
		{ "B", "LeafyGrass", -232, -222, -305, -299, 3.8 },
		{ "B", "LeafyGrass", 234, 258, -303, -297, 3.8 },
		{ "B", "LeafyGrass", -34, -10, -303, -297, 3.8 },
		{ "B", "LeafyGrass", 10, 34, -303, -297, 3.8 },
		{ "B", "LeafyGrass", 248, 258, -301, 117, 3.8 },
		{ "B", "LeafyGrass", 90, 258, 113, 121, 3.8 },
		{ "B", "LeafyGrass", -232, -90, 113, 121, 3.8 },
		{ "B", "LeafyGrass", 248, 258, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "LeafyGrass", -228, -90, 196, 206, 3.9 },
		{ "B", "LeafyGrass", -90, 90, 196, 208, 3.9 },
		{ "B", "LeafyGrass", 90, 252, 196, 206, 3.9 },
		{ "B", "LeafyGrass", 252, 258, 196, 208, 3.9 },
	},
	Bastogne = {
		{ "B", "Snow", -258, 258, -355, -343, 3.8 },
		{ "B", "Snow", -258, -58, -347, -301, 3.8 },
		{ "B", "Snow", 58, 258, -347, -301, 3.8 },
		{ "B", "Snow", -126, -78, -305, -299, 3.8 },
		{ "B", "Snow", -258, -134, -305, -299, 3.8 },
		{ "B", "Snow", 58, 106, -305, -299, 3.8 },
		{ "B", "Snow", 118, 258, -305, -299, 3.8 },
		{ "B", "Snow", -122, -82, -303, -297, 3.8 },
		{ "B", "Snow", -258, -138, -303, -297, 3.8 },
		{ "B", "Snow", 58, 102, -303, -297, 3.8 },
		{ "B", "Snow", 122, 258, -303, -297, 3.8 },
		{ "B", "Snow", -258, -248, -301, 117, 3.8 },
		{ "B", "Snow", 248, 258, -301, 117, 3.8 },
		{ "B", "Snow", -258, -90, 113, 121, 3.8 },
		{ "B", "Snow", 90, 258, 113, 121, 3.8 },
		{ "B", "Snow", -258, -248, 117, 201, 3.8 },
		{ "B", "Snow", 248, 258, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "Snow", -258, -252, 196, 208, 3.9 },
		{ "B", "Snow", -252, -90, 196, 206, 3.9 },
		{ "B", "Snow", -90, 90, 196, 208, 3.9 },
		{ "B", "Snow", 90, 252, 196, 206, 3.9 },
		{ "B", "Snow", 252, 258, 196, 208, 3.9 },
	},
	Moscow = {
		{ "B", "Snow", -178, 258, -355, -343, 3.8 },
		{ "B", "Snow", 58, 258, -347, -301, 3.8 },
		{ "B", "Snow", 142, 258, -305, -299, 3.8 },
		{ "B", "Snow", -178, -58, -347, -297, 3.8 },
		{ "B", "Snow", 146, 258, -303, -297, 3.8 },
		{ "B", "Snow", 248, 258, -301, 117, 3.8 },
		{ "B", "Snow", 90, 258, 113, 121, 3.8 },
		{ "B", "Snow", -170, -90, 113, 121, 3.8 },
		{ "B", "Snow", 248, 258, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "Snow", -175, -90, 196, 206, 3.9 },
		{ "B", "Snow", -90, 90, 196, 208, 3.9 },
		{ "B", "Snow", 90, 252, 196, 206, 3.9 },
		{ "B", "Snow", 252, 258, 196, 208, 3.9 },
	},
	Vienna = {
		{ "B", "Mud", -232, 258, -355, -311, 3.8 },
		{ "B", "Mud", -232, -10, -315, -301, 3.8 },
		{ "B", "Mud", 10, 258, -315, -301, 3.8 },
		{ "B", "Mud", 134, 258, -305, -299, 3.8 },
		{ "B", "Mud", -232, -206, -305, -299, 3.8 },
		{ "B", "Mud", 10, 62, -305, -299, 3.8 },
		{ "B", "Mud", -170, -10, -305, -299, 3.8 },
		{ "B", "Mud", -166, -10, -303, -297, 3.8 },
		{ "B", "Mud", 10, 58, -303, -297, 3.8 },
		{ "B", "Mud", -232, -210, -303, -297, 3.8 },
		{ "B", "Mud", 138, 258, -303, -297, 3.8 },
		{ "B", "Mud", 248, 258, -301, 117, 3.8 },
		{ "B", "Mud", -232, -90, 113, 121, 3.8 },
		{ "B", "Mud", 90, 258, 113, 121, 3.8 },
		{ "B", "Mud", 248, 258, 117, 201, 3.8 },
		-- south camp edge, past BorderS (batch 7)
		{ "B", "Mud", -228, -90, 196, 206, 3.9 },
		{ "B", "Mud", -90, 90, 196, 208, 3.9 },
		{ "B", "Mud", 90, 252, 196, 206, 3.9 },
		{ "B", "Mud", 252, 258, 196, 208, 3.9 },
	},
	Stalingrad = {
		{ "B", "Ground", -258, 258, -355, -343, 3.8 },
		{ "B", "Ground", -258, -58, -347, -297, 3.8 },
		{ "B", "Ground", 58, 258, -347, -297, 3.8 },
		{ "B", "Ground", -258, -248, -301, 105, 3.8 },
		{ "B", "Mud", 248, 258, -301, 105, 3.8 },
	},
	JKyushu = {
		{ "B", "Grass", -258, 258, -355, -311, 3.8 },
		{ "B", "Grass", 10, 258, -315, -297, 3.8 },
		{ "B", "Grass", -258, -10, -315, -297, 3.8 },
		{ "B", "Grass", -258, -248, -301, 105, 3.8 },
		{ "B", "Grass", 230, 244, 109, 445, 3.8 },
		{ "W", "Grass", 230, 10.3, 243, 3.8, 109, 445 },
		{ "B", "Grass", 248, 258, -301, 447, 3.8 },
	},
	JTokyo = {
		{ "B", "Pavement", -258, 258, -355, -311, 3.8 },
		{ "B", "Pavement", -258, -10, -315, -297, 3.8 },
		{ "B", "Pavement", 10, 258, -315, -297, 3.8 },
		{ "B", "Ground", -258, -248, -301, 105, 3.8 },
		{ "B", "Pavement", 248, 258, -301, 105, 3.8 },
	},
	JPeleliu = {
		{ "B", "Sand", -258, 258, -355, -311, 3.8 },
		{ "B", "Sand", -258, -10, -315, -297, 3.8 },
		{ "B", "Sand", 10, 258, -315, -297, 3.8 },
		{ "B", "Sand", -258, -248, -301, 105, 3.8 },
		{ "B", "Sand", 228, 244, 109, 289, 3.8 },
		{ "W", "Sand", 228, 5, 243, 3.8, 109, 289 },
		{ "B", "Rock", 226, 244, 285, 291, 3.8 },
		{ "B", "Sand", 228, 244, 287, 445, 3.8 },
		{ "W", "Sand", 228, 5, 243, 3.8, 287, 445 },
		{ "B", "Sand", 248, 258, -301, 447, 3.8 },
	},
	JLuzon = {
		{ "B", "Pavement", -258, 258, -355, -311, 3.8 },
		{ "B", "Pavement", -258, -10, -315, -297, 3.8 },
		{ "B", "Pavement", 10, 258, -315, -297, 3.8 },
		{ "B", "Pavement", 248, 258, -301, 105, 3.8 },
		{ "B", "Pavement", -258, -248, -301, 105, 3.8 },
	},
	JIwoJima = {
		{ "B", "Sand", -258, 258, -355, -311, 3.8 },
		{ "B", "Sand", -258, -10, -315, -297, 3.8 },
		{ "B", "Sand", 10, 258, -315, -297, 3.8 },
		{ "B", "Sand", 230, 244, 109, 443, 3.8 },
		{ "W", "Sand", 230, 10.3, 243, 3.8, 109, 443 },
		{ "B", "Sand", -244, -230, 109, 445, 3.8 },
		{ "W", "Sand", -230, 10.3, -243, 3.8, 109, 445 },
		{ "B", "Basalt", 232, 244, 439, 445, 3.8 },
		{ "B", "Sand", 248, 258, -301, 447, 3.8 },
		{ "B", "Basalt", 234, 244, 441, 447, 3.8 },
		{ "B", "Sand", -258, -248, -301, 447, 3.8 },
		{ "B", "Basalt", -244, -236, 441, 447, 3.8 },
	},
	JNagasaki = {
		{ "B", "Pavement", -258, 258, -355, -311, 3.8 },
		{ "B", "Pavement", -258, -10, -315, -297, 3.8 },
		{ "B", "Pavement", 10, 258, -315, -297, 3.8 },
		{ "B", "Grass", -258, -248, -301, 105, 3.8 },
		{ "B", "Grass", 230, 244, 109, 445, 3.8 },
		{ "W", "Grass", 230, 13.31, 243, 2.46, 109, 445 },
		{ "B", "Grass", 248, 258, -301, 447, 3.8 },
	},
	JLeyte = {
		{ "B", "LeafyGrass", -258, 258, -355, -311, 3.8 },
		{ "B", "LeafyGrass", -258, -10, -315, -297, 3.8 },
		{ "B", "LeafyGrass", 10, 258, -315, -297, 3.8 },
		{ "B", "LeafyGrass", -258, -248, -301, 105, 3.8 },
		{ "B", "LeafyGrass", 230, 244, 109, 445, 3.8 },
		{ "W", "LeafyGrass", 230, 10.3, 243, 3.8, 109, 445 },
		{ "B", "LeafyGrass", 248, 258, -301, 447, 3.8 },
	},
	JHiroshima = {
		{ "B", "Pavement", -258, 258, -355, -311, 3.8 },
		{ "B", "Pavement", 10, 258, -315, -297, 3.8 },
		{ "B", "Pavement", -258, -10, -315, -297, 3.8 },
		{ "B", "Pavement", -258, -248, -301, 105, 3.8 },
		{ "B", "Pavement", 228, 244, 109, 445, 3.8 },
		{ "W", "Pavement", 228, 5, 243, 3.8, 109, 445 },
		{ "B", "Pavement", 248, 258, -301, 447, 3.8 },
	},
	JSaipan = {
		{ "B", "Grass", -232, 258, -355, -311, 3.8 },
		{ "B", "Grass", 10, 258, -315, -301, 3.8 },
		{ "B", "Grass", -232, -10, -315, -301, 3.8 },
		{ "B", "Grass", -222, -10, -305, -299, 3.8 },
		{ "B", "Grass", 10, 102, -305, -299, 3.8 },
		{ "B", "Grass", 110, 186, -305, -299, 3.8 },
		{ "B", "Grass", 194, 258, -305, -299, 3.8 },
		{ "B", "Grass", 114, 182, -303, -297, 3.8 },
		{ "B", "Grass", -218, -10, -303, -297, 3.8 },
		{ "B", "Grass", 198, 258, -303, -297, 3.8 },
		{ "B", "Grass", 10, 98, -303, -297, 3.8 },
		{ "B", "Grass", -258, -248, 99, 105, 3.8 },
		{ "B", "Grass", 228, 244, 109, 445, 3.8 },
		{ "W", "Grass", 228, 5, 243, 3.8, 109, 445 },
		{ "B", "Grass", 248, 258, -301, 447, 3.8 },
	},
	Tunisia = {
		{ "B", "Sandstone", -258, 258, -355, -343, 10 },
		{ "B", "Sandstone", 58, 258, -347, -309, 10 },
		{ "B", "Sandstone", 124, 172, -313, -307, 10 },
		{ "B", "Sandstone", 208, 258, -313, -307, 10 },
		{ "B", "Sandstone", 58, 88, -313, -307, 10 },
		{ "B", "Sandstone", -258, -58, -347, -301, 10 },
		{ "B", "Sandstone", 58, 258, -311, -301, 10 },
		{ "B", "Sandstone", 242, 258, -305, -299, 10 },
		{ "B", "Sandstone", -258, -242, -305, -299, 10 },
		{ "B", "Sandstone", 246, 258, -303, -297, 10 },
		{ "B", "Sandstone", -258, -246, -303, -297, 10 },
		{ "B", "Sandstone", -258, -248, -301, -291, 13.6 },
		{ "B", "Sandstone", -258, -248, -295, -283, 10.1 },
		{ "B", "Sandstone", -258, -248, -287, -275, 9.6 },
		{ "B", "Sandstone", -258, -248, -279, -267, 8.5 },
		{ "B", "Sandstone", -258, -248, -271, -259, 7.9 },
		{ "B", "Sandstone", -258, -248, -263, -251, 7.9 },
		{ "B", "Sandstone", -258, -248, -255, -243, 8.6 },
		{ "B", "Sandstone", -258, -248, -247, -235, 11.9 },
		{ "B", "Sandstone", -258, -248, -239, -227, 10.7 },
		{ "B", "Sandstone", -258, -248, -231, -219, 10 },
		{ "B", "Sandstone", -258, -248, -223, -211, 9.5 },
		{ "B", "Sandstone", -258, -248, -215, -203, 9.7 },
		{ "B", "Sandstone", -258, -248, -207, -195, 9.5 },
		{ "B", "Sandstone", -258, -248, -199, -187, 8.3 },
		{ "B", "Sandstone", -258, -248, -191, -179, 7.3 },
		{ "B", "Sandstone", -258, -248, -183, -171, 5.3 },
		{ "B", "Sandstone", -258, -248, -175, -163, 4.6 },
		{ "B", "Sandstone", -258, -248, -167, -155, 4.6 },
		{ "B", "Sandstone", -258, -248, -159, -147, 4.6 },
		{ "B", "Sandstone", -258, -248, -151, -139, 4.6 },
		{ "B", "Sandstone", -258, -248, -143, -131, 4.6 },
		{ "B", "Sandstone", -258, -248, -135, -123, 4.6 },
		{ "B", "Sandstone", -258, -248, -127, -115, 4.6 },
		{ "B", "Sandstone", -258, -248, -119, -107, 4.6 },
		{ "B", "Sandstone", -258, -248, -111, -99, 4.6 },
		{ "B", "Sandstone", -258, -248, -103, -91, 4.6 },
		{ "B", "Sandstone", -258, -248, -95, -83, 4.6 },
		{ "B", "Sandstone", -258, -248, -87, -75, 4.6 },
		{ "B", "Sandstone", -258, -248, -79, -67, 5 },
		{ "B", "Sandstone", -258, -248, -71, -59, 7.5 },
		{ "B", "Sandstone", -258, -248, -63, -51, 8.1 },
		{ "B", "Sandstone", -258, -248, -55, -43, 8.4 },
		{ "B", "Sandstone", -258, -248, -47, -35, 7.9 },
		{ "B", "Sandstone", -258, -248, -39, -27, 6.5 },
		{ "B", "Sandstone", -258, -248, -31, -19, 5.7 },
		{ "B", "Sandstone", -258, -248, -23, -11, 4.8 },
		{ "B", "Sandstone", -258, -248, -15, -3, 4.6 },
		{ "B", "Sandstone", -258, -248, -7, 5, 4.6 },
		{ "B", "Sandstone", -258, -248, 1, 13, 4.9 },
		{ "B", "Sandstone", -258, -248, 9, 21, 5.3 },
		{ "B", "Sandstone", -258, -248, 17, 29, 5.3 },
		{ "B", "Sandstone", -258, -248, 25, 37, 5.3 },
		{ "B", "Sandstone", -258, -248, 33, 45, 6.5 },
		{ "B", "Sandstone", -258, -248, 41, 53, 4.9 },
		{ "B", "Sandstone", -258, -248, 49, 61, 4.6 },
		{ "B", "Sandstone", -258, -248, 57, 69, 4.6 },
		{ "B", "Sandstone", -258, -248, 65, 77, 4.6 },
		{ "B", "Sandstone", -258, -248, 73, 85, 4.6 },
		{ "B", "Sandstone", -258, -248, 81, 93, 5 },
		{ "B", "Sandstone", -258, -248, 89, 101, 8.1 },
		{ "B", "Sandstone", -258, -248, 97, 107, 8.5 },
		{ "B", "Sandstone", 248, 258, -301, -291, 9.1 },
		{ "B", "Sandstone", 248, 258, -295, -283, 8.7 },
		{ "B", "Sandstone", 248, 258, -287, -275, 7.8 },
		{ "B", "Sandstone", 248, 258, -279, -267, 6.4 },
		{ "B", "Sandstone", 248, 258, -271, -259, 5.7 },
		{ "B", "Sandstone", 248, 258, -263, -251, 6 },
		{ "B", "Sandstone", 248, 258, -255, -243, 7.7 },
		{ "B", "Sandstone", 248, 258, -247, -235, 12.1 },
		{ "B", "Sandstone", 248, 258, -239, -227, 13.4 },
		{ "B", "Sandstone", 248, 258, -231, -219, 13.1 },
		{ "B", "Sandstone", 248, 258, -223, -211, 12.8 },
		{ "B", "Sandstone", 248, 258, -215, -203, 8.9 },
		{ "B", "Sandstone", 248, 258, -207, -195, 8.2 },
		{ "B", "Sandstone", 248, 258, -199, -187, 5.8 },
		{ "B", "Sandstone", 248, 258, -191, -179, 4.8 },
		{ "B", "Sandstone", 248, 258, -183, -171, 4.8 },
		{ "B", "Sandstone", 248, 258, -175, -163, 5.1 },
		{ "B", "Sandstone", 248, 258, -167, -155, 4.7 },
		{ "B", "Sandstone", 248, 258, -159, -147, 4.6 },
		{ "B", "Sandstone", 248, 258, -151, -139, 4.6 },
		{ "B", "Sandstone", 248, 258, -143, -131, 4.9 },
		{ "B", "Sandstone", 248, 258, -135, -123, 5.6 },
		{ "B", "Sandstone", 248, 258, -127, -115, 5.7 },
		{ "B", "Sandstone", 248, 258, -119, -107, 6 },
		{ "B", "Sandstone", 248, 258, -111, -99, 5.7 },
		{ "B", "Sandstone", 248, 258, -103, -91, 6.1 },
		{ "B", "Sandstone", 248, 258, -95, -83, 5.7 },
		{ "B", "Sandstone", 248, 258, -87, -75, 5.7 },
		{ "B", "Sandstone", 248, 258, -79, -67, 5.8 },
		{ "B", "Sandstone", 248, 258, -71, -59, 8 },
		{ "B", "Sandstone", 248, 258, -63, -51, 8.2 },
		{ "B", "Sandstone", 248, 258, -55, -43, 8.1 },
		{ "B", "Sandstone", 248, 258, -47, -35, 7 },
		{ "B", "Sandstone", 248, 258, -39, -27, 5.2 },
		{ "B", "Sandstone", 248, 258, -31, -19, 4.6 },
		{ "B", "Sandstone", 248, 258, -23, -11, 4.6 },
		{ "B", "Sandstone", 248, 258, -15, -3, 4.6 },
		{ "B", "Sandstone", 248, 258, -7, 5, 4.6 },
		{ "B", "Sandstone", 248, 258, 1, 13, 4.9 },
		{ "B", "Sandstone", 248, 258, 9, 21, 4.7 },
		{ "B", "Sandstone", 248, 258, 17, 29, 4.6 },
		{ "B", "Sandstone", 248, 258, 25, 37, 4.6 },
		{ "B", "Sandstone", 248, 258, 33, 45, 5 },
		{ "B", "Sandstone", 248, 258, 41, 53, 4.8 },
		{ "B", "Sandstone", 248, 258, 49, 61, 4.6 },
		{ "B", "Sandstone", 248, 258, 57, 69, 4.6 },
		{ "B", "Sandstone", 248, 258, 65, 77, 5 },
		{ "B", "Sandstone", 248, 258, 73, 85, 6.7 },
		{ "B", "Sandstone", 248, 258, 81, 93, 8 },
		{ "B", "Sandstone", 248, 258, 89, 101, 10.7 },
		{ "B", "Sandstone", 248, 258, 97, 107, 11.6 },
		{ "B", "Sand", -98, -90, 103, 109, 3.8 },
		{ "B", "Sand", 90, 98, 103, 109, 3.8 },
		{ "B", "Sand", 90, 96, 105, 111, 3.8 },
		{ "B", "Sand", -96, -90, 105, 111, 3.8 },
		{ "B", "Sandstone", -258, -248, -304, -296, 15.7 },
		{ "B", "Sandstone", -258, -248, -298, -290, 16 },
		{ "B", "Sandstone", -258, -248, -292, -284, 14.7 },
		{ "B", "Sandstone", -258, -248, -286, -278, 13.5 },
		{ "B", "Sandstone", -258, -248, -280, -272, 13.1 },
		{ "B", "Sandstone", -258, -248, -274, -266, 12 },
		{ "B", "Sandstone", -258, -248, -268, -260, 11.8 },
		{ "B", "Sandstone", -258, -248, -262, -254, 11.8 },
		{ "B", "Sandstone", -258, -248, -256, -248, 11.8 },
		{ "B", "Sandstone", -258, -248, -250, -242, 14 },
		{ "B", "Sandstone", -258, -248, -244, -236, 13.5 },
		{ "B", "Sandstone", -258, -248, -238, -230, 13 },
		{ "B", "Sandstone", -258, -248, -232, -224, 12.6 },
		{ "B", "Sandstone", -258, -248, -226, -218, 12.5 },
		{ "B", "Sandstone", -258, -248, -220, -212, 12.5 },
		{ "B", "Sandstone", -258, -248, -214, -206, 12.4 },
		{ "B", "Sandstone", -258, -248, -208, -200, 12.3 },
		{ "B", "Sandstone", -258, -248, -202, -194, 12.3 },
		{ "B", "Sandstone", -258, -248, -196, -188, 11.8 },
		{ "B", "Sandstone", -258, -248, -190, -182, 11.3 },
		{ "B", "Sandstone", -258, -248, -184, -176, 11.3 },
		{ "B", "Sandstone", -258, -248, -178, -170, 9 },
		{ "B", "Sandstone", -258, -248, -172, -164, 8.6 },
		{ "B", "Sandstone", -258, -248, -166, -158, 8.6 },
		{ "B", "Sandstone", -258, -248, -160, -152, 8.6 },
		{ "B", "Sandstone", -258, -248, -154, -146, 8.6 },
		{ "B", "Sandstone", -258, -248, -148, -140, 8.6 },
		{ "B", "Sandstone", -258, -248, -142, -134, 8.6 },
		{ "B", "Sandstone", -258, -248, -136, -128, 8.6 },
		{ "B", "Sandstone", -258, -248, -130, -122, 8.6 },
		{ "B", "Sandstone", -258, -248, -124, -116, 8.6 },
		{ "B", "Sandstone", -258, -248, -118, -110, 8.6 },
		{ "B", "Sandstone", -258, -248, -112, -104, 8.6 },
		{ "B", "Sandstone", -258, -248, -106, -98, 8.6 },
		{ "B", "Sandstone", -258, -248, -100, -92, 8.6 },
		{ "B", "Sandstone", -258, -248, -94, -86, 8.6 },
		{ "B", "Sandstone", -258, -248, -88, -80, 8.6 },
		{ "B", "Sandstone", -258, -248, -82, -74, 8.6 },
		{ "B", "Sandstone", -258, -248, -76, -68, 9.8 },
		{ "B", "Sandstone", -258, -248, -70, -62, 11.5 },
		{ "B", "Sandstone", -258, -248, -64, -56, 11.5 },
		{ "B", "Sandstone", -258, -248, -58, -50, 12.6 },
		{ "B", "Sandstone", -258, -248, -52, -44, 12.2 },
		{ "B", "Sandstone", -258, -248, -46, -38, 11.9 },
		{ "B", "Sandstone", -258, -248, -40, -32, 11.9 },
		{ "B", "Sandstone", -258, -248, -34, -26, 9.6 },
		{ "B", "Sandstone", -258, -248, -28, -20, 9.7 },
		{ "B", "Sandstone", -258, -248, -22, -14, 8.9 },
		{ "B", "Sandstone", -258, -248, -16, -8, 8.6 },
		{ "B", "Sandstone", -258, -248, -10, -2, 8.6 },
		{ "B", "Sandstone", -258, -248, -4, 4, 8.6 },
		{ "B", "Sandstone", -258, -248, 2, 10, 8.9 },
		{ "B", "Sandstone", -258, -248, 8, 16, 9.4 },
		{ "B", "Sandstone", -258, -248, 14, 22, 9.2 },
		{ "B", "Sandstone", -258, -248, 20, 28, 9.2 },
		{ "B", "Sandstone", -258, -248, 26, 34, 9.2 },
		{ "B", "Sandstone", -258, -248, 32, 40, 9.2 },
		{ "B", "Sandstone", -258, -248, 38, 46, 9.8 },
		{ "B", "Sandstone", -258, -248, 44, 52, 8.5 },
		{ "B", "Sandstone", -258, -248, 50, 58, 8.6 },
		{ "B", "Sandstone", -258, -248, 56, 64, 8.6 },
		{ "B", "Sandstone", -258, -248, 62, 70, 8.6 },
		{ "B", "Sandstone", -258, -248, 68, 76, 8.6 },
		{ "B", "Sandstone", -258, -248, 74, 82, 8.6 },
		{ "B", "Sandstone", -258, -248, 80, 88, 8.6 },
		{ "B", "Sandstone", -258, -248, 86, 94, 11.2 },
		{ "B", "Sandstone", -258, -248, 92, 100, 12.1 },
		{ "B", "Sandstone", -258, -248, 98, 106, 12.5 },
		{ "B", "Sandstone", -258, -248, 104, 112, 13.2 },
		{ "B", "Sandstone", 248, 258, -304, -296, 11.6 },
		{ "B", "Sandstone", 248, 258, -298, -290, 13.7 },
		{ "B", "Sandstone", 248, 258, -292, -284, 12.2 },
		{ "B", "Sandstone", 248, 258, -286, -278, 11.8 },
		{ "B", "Sandstone", 248, 258, -280, -272, 11.8 },
		{ "B", "Sandstone", 248, 258, -274, -266, 9.6 },
		{ "B", "Sandstone", 248, 258, -268, -260, 9.6 },
		{ "B", "Sandstone", 248, 258, -262, -254, 10.1 },
		{ "B", "Sandstone", 248, 258, -256, -248, 10.4 },
		{ "B", "Sandstone", 248, 258, -250, -242, 13.4 },
		{ "B", "Sandstone", 248, 258, -244, -236, 14.6 },
		{ "B", "Sandstone", 248, 258, -238, -230, 15.4 },
		{ "B", "Sandstone", 248, 258, -232, -224, 16 },
		{ "B", "Sandstone", 248, 258, -226, -218, 16 },
		{ "B", "Sandstone", 248, 258, -220, -212, 16 },
		{ "B", "Sandstone", 248, 258, -214, -206, 15.8 },
		{ "B", "Sandstone", 248, 258, -208, -200, 12.2 },
		{ "B", "Sandstone", 248, 258, -202, -194, 12.2 },
		{ "B", "Sandstone", 248, 258, -196, -188, 10.3 },
		{ "B", "Sandstone", 248, 258, -190, -182, 8.8 },
		{ "B", "Sandstone", 248, 258, -184, -176, 8.8 },
		{ "B", "Sandstone", 248, 258, -178, -170, 8.8 },
		{ "B", "Sandstone", 248, 258, -172, -164, 9.2 },
		{ "B", "Sandstone", 248, 258, -166, -158, 8.9 },
		{ "B", "Sandstone", 248, 258, -160, -152, 8.6 },
		{ "B", "Sandstone", 248, 258, -154, -146, 8.6 },
		{ "B", "Sandstone", 248, 258, -148, -140, 8.6 },
		{ "B", "Sandstone", 248, 258, -142, -134, 8.8 },
		{ "B", "Sandstone", 248, 258, -136, -128, 9.6 },
		{ "B", "Sandstone", 248, 258, -130, -122, 9.6 },
		{ "B", "Sandstone", 248, 258, -124, -116, 9.7 },
		{ "B", "Sandstone", 248, 258, -118, -110, 10.2 },
		{ "B", "Sandstone", 248, 258, -112, -104, 9.6 },
		{ "B", "Sandstone", 248, 258, -106, -98, 10.4 },
		{ "B", "Sandstone", 248, 258, -100, -92, 9.8 },
		{ "B", "Sandstone", 248, 258, -94, -86, 9.6 },
		{ "B", "Sandstone", 248, 258, -88, -80, 9.7 },
		{ "B", "Sandstone", 248, 258, -82, -74, 9.6 },
		{ "B", "Sandstone", 248, 258, -76, -68, 10.3 },
		{ "B", "Sandstone", 248, 258, -70, -62, 12 },
		{ "B", "Sandstone", 248, 258, -64, -56, 12 },
		{ "B", "Sandstone", 248, 258, -58, -50, 12.5 },
		{ "B", "Sandstone", 248, 258, -52, -44, 11.9 },
		{ "B", "Sandstone", 248, 258, -46, -38, 11.2 },
		{ "B", "Sandstone", 248, 258, -40, -32, 11.2 },
		{ "B", "Sandstone", 248, 258, -34, -26, 8.9 },
		{ "B", "Sandstone", 248, 258, -28, -20, 8.6 },
		{ "B", "Sandstone", 248, 258, -22, -14, 8.6 },
		{ "B", "Sandstone", 248, 258, -16, -8, 8.6 },
		{ "B", "Sandstone", 248, 258, -10, -2, 8.6 },
		{ "B", "Sandstone", 248, 258, -4, 4, 8.6 },
		{ "B", "Sandstone", 248, 258, 2, 10, 8.9 },
		{ "B", "Sandstone", 248, 258, 8, 16, 9.1 },
		{ "B", "Sandstone", 248, 258, 14, 22, 8.6 },
		{ "B", "Sandstone", 248, 258, 20, 28, 8.6 },
		{ "B", "Sandstone", 248, 258, 26, 34, 8.6 },
		{ "B", "Sandstone", 248, 258, 32, 40, 8.6 },
		{ "B", "Sandstone", 248, 258, 38, 46, 8.6 },
		{ "B", "Sandstone", 248, 258, 44, 52, 7.8 },
		{ "B", "Sandstone", 248, 258, 50, 58, 8.4 },
		{ "B", "Sandstone", 248, 258, 56, 64, 8.6 },
		{ "B", "Sandstone", 248, 258, 62, 70, 8.6 },
		{ "B", "Sandstone", 248, 258, 68, 76, 9.5 },
		{ "B", "Sandstone", 248, 258, 74, 82, 10.7 },
		{ "B", "Sandstone", 248, 258, 80, 88, 9.8 },
		{ "B", "Sandstone", 248, 258, 86, 94, 12 },
		{ "B", "Sandstone", 248, 258, 92, 100, 13.8 },
		{ "B", "Sandstone", 248, 258, 98, 106, 15.4 },
		{ "B", "Sandstone", 248, 258, 104, 112, 14.7 },
	},
}

local function origin(id)
	local ok, Defs = pcall(require, game:GetService("ReplicatedStorage").Squads.AreaDefs)
	local def = ok and Defs.Get(id)
	return def and def.Origin or nil
end

-- the fill-top height (Y) for a voxel column [vx0, vx0 + 4) of a slope: the highest point of the slope over
-- the column's share of it (FillWedge's voxels read that way)
local function slopeTop(r, ox, a, b)
	local xh, hh, xl, hl = ox + r[3], r[4] - E.BELOW, ox + r[5], r[6] - E.BELOW
	local function h(x) return hh + (hl - hh) * (x - xh) / (xl - xh) end
	return math.max(h(a), h(b))
end

-- one region: read, raise to the target, write back only if something rose. Returns the voxels raised.
local function doRegion(r, ox, write)
	local T = workspace.Terrain
	local mat = Enum.Material[r[2]]
	local x0, x1, z0, z1, topMax
	if r[1] == "B" then
		x0, x1, z0, z1 = ox + r[3], ox + r[4], r[5], r[6]
		topMax = r[7] - E.BELOW
	else
		x0, x1 = ox + math.min(r[3], r[5]), ox + math.max(r[3], r[5])
		z0, z1 = r[7], r[8]
		topMax = math.max(r[4], r[6]) - E.BELOW
	end
	local reg = Region3.new(Vector3.new(x0, E.BOTTOM, z0), Vector3.new(x1, topMax + VOX, z1)):ExpandToGrid(VOX)
	local mats, occ = T:ReadVoxels(reg, VOX)
	local mn = reg.CFrame.Position - reg.Size / 2
	local sz = occ.Size
	local raised = 0
	for i = 1, sz.X do
		local vx0 = mn.X + (i - 1) * VOX
		local fx = math.clamp((math.min(vx0 + VOX, x1) - math.max(vx0, x0)) / VOX, 0, 1)
		if fx > 0 then
			local top = topMax
			if r[1] == "W" then top = slopeTop(r, ox, math.max(vx0, x0), math.min(vx0 + VOX, x1)) end
			for k = 1, sz.Z do
				local vz0 = mn.Z + (k - 1) * VOX
				local fz = math.clamp((math.min(vz0 + VOX, z1) - math.max(vz0, z0)) / VOX, 0, 1)
				if fz > 0 then
					for j = 1, sz.Y do
						local vy0 = mn.Y + (j - 1) * VOX
						local fy = vy0 < E.BOTTOM and 0 or math.clamp((top - vy0) / VOX, 0, 1)
						local t = math.min(fx, fy, fz)
						-- (a hair of slack: voxel occupancy is stored as bytes)
						if t > occ[i][j][k] + 0.02 and mats[i][j][k] ~= Enum.Material.Water then
							occ[i][j][k] = t; mats[i][j][k] = mat; raised += 1
						end
					end
				end
			end
		end
	end
	if write and raised > 0 then T:WriteVoxels(reg, VOX, mats, occ) end
	return raised
end

local function run(id, write, opts)
	local list = E.Regions[id]
	if not list then return 0, id .. ": no fills" end
	local O = (type(opts) == "table" and typeof(opts.Origin) == "Vector3") and opts.Origin or origin(id)
	if not O then return 0, id .. ": no AreaDefs Origin" end
	local n = 0
	for _, r in list do n += doRegion(r, O.X, write) end
	return n, string.format("%s: %d regions, %d voxels %s", id, #list, n, write and "raised" or "would rise")
end

function E.Plan(id, opts) return run(id, false, opts) end

function E.Apply(id, opts)
	local _, s = run(id, true, opts)
	return s
end

function E.ApplyAll()
	local out = {}
	for id in E.Regions do table.insert(out, E.Apply(id)); task.wait() end
	table.sort(out)
	return table.concat(out, "\n")
end

return E
