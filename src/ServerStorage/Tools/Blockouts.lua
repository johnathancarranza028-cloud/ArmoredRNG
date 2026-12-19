-- Blockouts — playable first passes of the later areas, generated with AreaBuilder from a shared road/zone
-- skeleton and a theme "fill". Each is meant to be detailed by hand later, like Leningrad was.
local BO = {}
local Hedgehog = require(game.ReplicatedStorage.Squads.Hedgehog)   -- (which fronts may have hedgehogs: Hedgehog.ALLOWED)
local SLOTS = { { 0, 70 }, { -58, 38 }, { 58, 38 }, { 0, 8 }, { -62, -30 }, { 62, -30 }, { -30, -68 }, { 30, -68 }, { 0, -96 } }
BO.NAMES = {
	Paris      = { "Porte de la Chapelle", "Gare du Nord", "Montmartre", "Place de l'Opéra", "Les Halles", "Place de la Concorde", "Pont Neuf", "Champs-Élysées", "Hôtel de Ville" },
	Moscow     = { "Volokolamsk Road", "Kolkhoz", "Birch Wood", "Railway Halt", "Anti-Tank Ditch", "Khimki Bridge", "Village Church", "Tank Traps", "Moscow Canal" },
	Stalingrad = { "Volga Landing", "Grain Elevator", "Railway Station No. 1", "Pavlov's House", "Red October Works", "Tractor Factory", "Barrikady Works", "Univermag", "Mamayev Kurgan" },
	Tunisia    = { "Sidi Bou Zid", "Wadi Crossing", "Oasis", "Kasserine Road", "Djebel Ridge", "Thala Road", "Fondouk Pass", "Supply Dump", "Kasserine Pass" },
	Kursk      = { "Kolkhoz Fields", "Oktyabrsky State Farm", "Psel Ford", "Railway Embankment", "Trench Line", "Prokhorovka", "Hill 252.2", "Anti-Tank Line", "Command Post" },
	DDay       = { "Dog Green", "Vierville Draw", "Les Moulins Draw", "Easy Red", "WN 70", "WN 62", "Bluff Road", "Colleville Church", "Saint-Laurent" },
	Normandy   = { "Saint-Lô Road", "Hedgerow Lane", "Orchard", "Crossroads", "Farmstead", "Château", "Railway Bridge", "Church Square", "Saint-Lô" },
	Bastogne   = { "Marvie Road", "Rail Yard", "Seminary", "Main Square", "Neffe Road", "Barracks", "Mardasson Hill", "Foy Road", "Noville Road" },
	Bulge      = { "Losheim Gap", "Lanzerath", "Logging Camp", "Baugnez Crossroads", "Pine Ridge", "Elsenborn Road", "Clervaux Road", "Sawmill", "St. Vith Road" },
	Berlin     = { "Seelow Road", "Tempelhof Airfield", "Landwehr Canal", "Potsdamer Platz", "Anhalter Bahnhof", "Wilhelmstrasse", "Moltke Bridge", "Königsplatz", "Reichstag" },
	Okinawa    = { "Hagushi Beach", "Kadena Airfield", "Cactus Ridge", "Kakazu Ridge", "Tombstone Ridge", "Sugar Loaf Hill", "Half Moon Hill", "Conical Hill", "Shuri Castle" },
	NewGuinea  = { "Duropa Plantation", "Simemi Creek", "Cape Endaiadere", "New Strip", "Old Strip", "Giropa Point", "Entrance Creek", "Buna Government Station", "Buna Mission" },
	-- (the Japan sub-campaign's own maps: the Japanese camp is inland to the south, the Americans hold the north)
	JPeleliu   = { "Umurbrogol Road", "The Five Sisters", "East Road", "Runway Crossing", "Hangar Ruins", "Administration Building", "Revetments", "Ammunition Dump", "White Beach" },
	JLeyte     = { "Dagami Road", "Tabontabon", "Buri Airstrip", "Rice Paddies", "Binahaan Creek", "Dagami Church", "Coconut Grove", "Julita Barrio", "Bayug Airstrip" },
	JIwoJima   = { "Nishi Ridge", "Hill 382", "Turkey Knob", "Airfield No. 2", "Motoyama Village", "The Amphitheater", "Charlie-Dog Ridge", "Sulphur Mine", "Airfield No. 1" },
	JLuzon     = { "Rizal Avenue", "San Agustin Church", "Santo Tomas", "Quiapo", "Intramuros", "Manila Post Office", "Binondo", "Jones Bridge", "Escolta" },
	JNagasaki  = { "Urakami Cathedral", "Mitsubishi Steel Works", "Nagasaki Station", "Hamanomachi", "Nakashima River", "Megane Bridge", "Shianbashi", "Dejima", "Suwa Shrine" },
	JHiroshima = { "Hiroshima Castle", "Army Barracks", "Kamiya-cho", "Hondori", "Ota River", "Hiroshima Station", "Kyobashi", "Hijiyama Hill", "Ujina Road" },
	JTokyo     = { "Ueno", "Kanda", "Akihabara", "Ginza", "Imperial Palace Moat", "Nihonbashi", "Hibiya", "Marunouchi", "Tokyo Station" },
	JKyushu    = { "Miyazaki Road", "Hitotsuse River", "Sadowara", "Rice Terraces", "Shrine Hill", "Kura Village", "Pine Grove", "Nippo Railway", "Hyuga Beach" },
	JSaipan    = { "Hill 500 Road", "Lake Susupe", "Cane Fields", "Sugar Railway", "Susupe Village", "Radio Station", "Coastal Road", "Japanese Hospital", "Charan Kanoa" },
	Vienna     = { "Seregelyes", "Lake Velence", "Sarkeresztur", "Hill 159.0", "Sarviz Canal", "Enying", "Sio Canal", "Simontornya", "Dunafoldvar (Danube)" },
}
local ROADS = {
	{ Vector2.new(0, 104), Vector2.new(0, -108), 14 },
	{ Vector2.new(-92, 38), Vector2.new(92, 38), 12 },
	{ Vector2.new(-92, -30), Vector2.new(92, -30), 12 },
	{ Vector2.new(-58, 70), Vector2.new(-58, -84), 10 },
	{ Vector2.new(58, 70), Vector2.new(58, -84), 10 },
	{ Vector2.new(-62, -68), Vector2.new(62, -68), 10 },
	{ Vector2.new(-58, 70), Vector2.new(58, 70), 10 },
}
local function segDist(p, a, b)
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude
end
local function clearOf(p: Vector2, pad)
	for _, r in ROADS do if segDist(p, r[1], r[2]) < r[3] / 2 + pad then return false end end
	for _, s in SLOTS do if (p - Vector2.new(s[1], s[2])).Magnitude < 12 + pad then return false end end
	return math.abs(p.X) < 96 and p.Y > -106 and p.Y < 98
end

function BO.Build(B, id)
	local ctx = B.Begin(id)
	local th = ctx.Def.Theme
	local r = Random.new(#id * 1009 + 7)
	local snowy = th == "Snow" or th == "SnowTown" or th == "Forest"
	B.Ground(ctx, { SilhouetteColor = snowy and Color3.fromRGB(150, 160, 172) or (th == "Desert" and Color3.fromRGB(180, 150, 110) or nil) })
	B.Camp(ctx, { Name = "Staging Camp", TentColor = th == "Desert" and Color3.fromRGB(176, 156, 112) or (snowy and Color3.fromRGB(200, 200, 196) or nil) })
	for _, rd in ROADS do B.Road(ctx, rd[1], rd[2], rd[3]) end
	local function lots(step, pad, fn)
		step = step * 0.8; pad = pad * 0.7
		for x = -92, 92, step do
			for z = -102, 94, step do
				local p = Vector2.new(x + r:NextNumber(-step * 0.25, step * 0.25), z + r:NextNumber(-step * 0.25, step * 0.25))
				if clearOf(p, pad) then fn(p) end
			end
		end
	end
	local function cover(p, toward)
		-- sandbag nest facing the camp side + a fire point behind it
		local face = toward or Vector2.new(p.X * 0.5, p.Y + 60)
		B.Foxhole(ctx, p.X, p.Y, face.X, face.Y)
	end
	-- ---------- Japan / Philippines set pieces (shared by the Japan sub-campaign's city and country fronts) ----------
	local JP = {}
	local function C3(a, b, c) return Color3.fromRGB(a, b, c) end
	-- take buildings / cover out of a rectangle (to make room for a set piece)
	function JP.clear(x0, x1, z0, z1)
		for _, f in { ctx.Buildings, ctx.Barricades, ctx.Props } do
			for _, b in f:GetChildren() do
				local ok, lp = pcall(function() return b:GetPivot().Position - ctx.O end)
				if ok and lp.X > x0 and lp.X < x1 and lp.Z > z0 and lp.Z < z1 then b:Destroy() end
			end
		end
		for _, fp in ctx.FirePoints:GetChildren() do
			local lp = fp.Position - ctx.O
			if lp.X > x0 and lp.X < x1 and lp.Z > z0 and lp.Z < z1 then fp:Destroy() end
		end
	end
	-- an earth berm along local X of cf (cf at ground level, centre of the berm): a flat crest and a sloped face
	-- either side, so it reads as bulldozed earth, not a concrete block
	function JP.berm(parent, cf, len, h, w, col, mat)
		local crest = math.max(0.6, w * 0.3)
		local side = (w - crest) / 2
		B.Part(ctx, parent, "Crest", Vector3.new(len, h, crest), cf * CFrame.new(0, h / 2, 0), col, mat)
		for _, sd in { -1, 1 } do
			B.Part(ctx, parent, "Slope", Vector3.new(len, h, side), cf * CFrame.new(0, h / 2, sd * (crest / 2 + side / 2)) * CFrame.Angles(0, sd > 0 and math.pi or 0, 0), col:Lerp(Color3.new(0, 0, 0), 0.06), mat, nil, "WedgePart")
		end
	end
	-- a river right across the map at z: stone-walled banks in a city (earth in the country), water a tank keeps
	-- out of (TankRiver), the roads carried over on bridges with stone parapets
	function JP.river(z, w, opts)
		opts = opts or {}
		JP.clear(-104, 104, z - w / 2 - 4, z + w / 2 + 4)
		local water = opts.Color or C3(70, 86, 84)
		local bankC = opts.Bank or C3(150, 144, 132)
		local cuts = { { -104, -63.5 }, { -52.5, -7.5 }, { 7.5, 52.5 }, { 63.5, 104 } }
		for _, c in cuts do
			local len, mid = c[2] - c[1], (c[1] + c[2]) / 2
			local wp = B.Part(ctx, "Props", "Water", Vector3.new(len, 0.2, w), B.CF(ctx, mid, 4.15, z), water, Enum.Material.Glass)
			wp.CanCollide = false; wp.Transparency = 0.1; wp.Reflectance = 0.18
			local ng = B.Part(ctx, "TankNoGo", "River", Vector3.new(len, 5, w + 1), B.CF(ctx, mid, 6.5, z), Color3.new(), Enum.Material.SmoothPlastic)
			ng.Transparency = 1; ng.CanCollide = false
			local m = Instance.new("Model"); m.Name = "Embankment"
			for _, sd in { -1, 1 } do
				B.Part(ctx, m, "Wall", Vector3.new(len, 1.0, 0.8), B.CF(ctx, mid, 4.5, z + sd * (w / 2 + 0.4)), bankC, opts.City and Enum.Material.Granite or Enum.Material.Mud)
			end
			m.Parent = ctx.Buildings
		end
		for _, rd in { { 0, 14 }, { -58, 10 }, { 58, 10 } } do
			local m = Instance.new("Model"); m.Name = "Bridge"
			for _, sd in { -1, 1 } do
				B.Part(ctx, m, "Parapet", Vector3.new(0.7, 1.2, w + 2.4), B.CF(ctx, rd[1] + sd * (rd[2] / 2 + 0.35), 4.8, z), bankC:Lerp(Color3.new(1, 1, 1), 0.1), Enum.Material.Granite)
				if opts.Lamps then
					for _, e in { -1, 1 } do
						B.Part(ctx, m, "LampPost", Vector3.new(0.25, 4, 0.25), B.CF(ctx, rd[1] + sd * (rd[2] / 2 + 0.35), 7.4, z + e * (w / 2)), C3(40, 40, 42), Enum.Material.Metal).CanCollide = false
					end
				end
			end
			m.Parent = ctx.Buildings
		end
	end
	-- streetcar tracks down a north-south avenue, with the overhead wire on poles
	function JP.tram(x, z0, z1)
		local len, mid = math.abs(z1 - z0), (z0 + z1) / 2
		local m = Instance.new("Model"); m.Name = "Tramway"
		for _, o in { -2.2, -1.2, 1.2, 2.2 } do
			local p = B.Part(ctx, m, "Rail", Vector3.new(0.16, 0.06, len), B.CF(ctx, x + o, 4.23, mid), C3(70, 66, 62), Enum.Material.Metal)
			p.CanCollide = false; p.CanQuery = false
		end
		for zz = math.min(z0, z1) + 6, math.max(z0, z1) - 6, 16 do
			local ok = true
			for _, s in SLOTS do if math.abs(s[1] - x) < 2 and math.abs(s[2] - zz) < 6 then ok = false end end
			if ok then
				B.Part(ctx, m, "TramPole", Vector3.new(0.3, 7, 0.3), B.CF(ctx, x + 6.4, 7.5, zz), C3(52, 50, 46), Enum.Material.Metal)
				B.Part(ctx, m, "TramArm", Vector3.new(5, 0.15, 0.15), B.CF(ctx, x + 4, 10.8, zz), C3(52, 50, 46), Enum.Material.Metal).CanCollide = false
			end
		end
		for _, o in { -1.7, 1.7 } do
			local w = B.Part(ctx, m, "TramWire", Vector3.new(0.05, 0.05, len), B.CF(ctx, x + o, 10.7, mid), C3(30, 30, 30), Enum.Material.Metal)
			w.CanCollide = false; w.CanQuery = false
		end
		m.Parent = ctx.Props
	end
	-- a torii gate (vermilion lacquer, black top beam with upturned ends)
	function JP.torii(x, z, yaw, s)
		s = s or 1
		local m = Instance.new("Model"); m.Name = "Torii"
		local base = B.CF(ctx, x, 4, z, yaw)
		local red, black = C3(186, 58, 40), C3(30, 28, 28)
		local H, W = 7 * s, 6 * s
		for _, sd in { -1, 1 } do B.Part(ctx, m, "Hashira", Vector3.new(H, 0.7 * s, 0.7 * s), base * CFrame.new(sd * W / 2, H / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), red, Enum.Material.Wood, Enum.PartType.Cylinder) end
		B.Part(ctx, m, "Nuki", Vector3.new(W + 1.2 * s, 0.45 * s, 0.4 * s), base * CFrame.new(0, H * 0.76, 0), red, Enum.Material.Wood)
		B.Part(ctx, m, "Shimaki", Vector3.new(W + 2.2 * s, 0.5 * s, 0.7 * s), base * CFrame.new(0, H + 0.25 * s, 0), red, Enum.Material.Wood)
		B.Part(ctx, m, "Kasagi", Vector3.new(W + 3 * s, 0.45 * s, 0.9 * s), base * CFrame.new(0, H + 0.725 * s, 0), black, Enum.Material.Wood)
		for _, sd in { -1, 1 } do
			B.Part(ctx, m, "KasagiEnd", Vector3.new(0.9 * s, 0.4 * s, 0.9 * s), base * CFrame.new(sd * (W / 2 + 1.95 * s), H + 1.05 * s, 0) * CFrame.Angles(0, 0, sd * math.rad(-14)), black, Enum.Material.Wood)
		end
		m.Parent = ctx.Buildings
		return m
	end
	-- a stone lantern (toro)
	function JP.lantern(x, z)
		local m = Instance.new("Model"); m.Name = "StoneLantern"
		local g = C3(150, 148, 140)
		B.Part(ctx, m, "Base", Vector3.new(1.2, 0.4, 1.2), B.CF(ctx, x, 4.2, z), g, Enum.Material.Granite)
		B.Part(ctx, m, "Post", Vector3.new(0.5, 1.6, 0.5), B.CF(ctx, x, 5.2, z), g, Enum.Material.Granite)
		B.Part(ctx, m, "Box", Vector3.new(0.9, 0.8, 0.9), B.CF(ctx, x, 6.4, z), g, Enum.Material.Granite)
		B.Part(ctx, m, "Cap", Vector3.new(1.5, 0.35, 1.5), B.CF(ctx, x, 6.975, z), g:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Granite)
		m.Parent = ctx.Buildings
	end
	-- a small Shinto shrine: torii on the approach, lanterns, the hall on a stone plinth under a copper roof
	function JP.shrine(x, z, yaw)
		JP.clear(x - 12, x + 12, z - 14, z + 14)
		local base = B.CF(ctx, x, 4, z, yaw or 0)
		local m = Instance.new("Model"); m.Name = "Shrine"
		B.Part(ctx, m, "Plinth", Vector3.new(9, 0.8, 7), base * CFrame.new(0, 0.4, 3), C3(140, 136, 126), Enum.Material.Granite)
		B.Part(ctx, m, "Hall", Vector3.new(7, 3.4, 5), base * CFrame.new(0, 2.5, 3), C3(118, 84, 54), Enum.Material.Wood)
		for sd = -1, 1, 2 do
			B.Part(ctx, m, "Roof", Vector3.new(9, 1.8, 3.6), base * CFrame.new(0, 5.1, 3 + sd * 1.8) * CFrame.Angles(0, sd > 0 and math.pi or 0, 0), C3(66, 92, 80), Enum.Material.Metal, nil, "WedgePart")
		end
		B.Part(ctx, m, "Ridge", Vector3.new(9.6, 0.4, 0.5), base * CFrame.new(0, 6.2, 3), C3(40, 40, 40), Enum.Material.Metal)
		B.Part(ctx, m, "Steps", Vector3.new(2.4, 0.4, 1.2), base * CFrame.new(0, 0.2, -1.1), C3(140, 136, 126), Enum.Material.Granite)
		m.Parent = ctx.Buildings
		local p = (base * CFrame.new(0, 0, -9)).Position - ctx.O
		JP.torii(p.X, p.Z, yaw or 0, 0.8)
		for _, sd in { -1, 1 } do local q = (base * CFrame.new(sd * 3, 0, -4.5)).Position - ctx.O; JP.lantern(q.X, q.Z) end
	end
	-- a red-brick Romanesque cathedral with twin towers (Urakami, Nagasaki)
	function JP.cathedral(x, z)
		JP.clear(x - 16, x + 16, z - 22, z + 22)
		local m = Instance.new("Model"); m.Name = "Cathedral"
		local brick, stone = C3(150, 70, 54), C3(206, 198, 180)
		local base = B.CF(ctx, x, 4, z)
		B.Part(ctx, m, "Nave", Vector3.new(14, 11, 30), base * CFrame.new(0, 5.5, 3), brick, Enum.Material.Brick)
		for sd = -1, 1, 2 do B.Part(ctx, m, "Roof", Vector3.new(31, 4.2, 7.8), base * CFrame.new(sd * 3.9, 13.1, 3) * CFrame.Angles(0, sd > 0 and math.rad(-90) or math.rad(90), 0), C3(80, 84, 90), Enum.Material.Slate, nil, "WedgePart") end
		for sd = -1, 1, 2 do
			B.Part(ctx, m, "Tower", Vector3.new(5, 20, 5), base * CFrame.new(sd * 5, 10, -14.5), brick, Enum.Material.Brick)
			B.Part(ctx, m, "Belfry", Vector3.new(5.4, 1, 5.4), base * CFrame.new(sd * 5, 20.5, -14.5), stone, Enum.Material.Limestone)
			-- the belfry cupola: an open drum and a copper cap (green with age)
			B.Part(ctx, m, "Cupola", Vector3.new(2.6, 4, 4), base * CFrame.new(sd * 5, 22.3, -14.5) * CFrame.Angles(0, 0, math.rad(90)), brick, Enum.Material.Brick, Enum.PartType.Cylinder)
			B.Part(ctx, m, "Cap", Vector3.new(1.4, 4.4, 4.4), base * CFrame.new(sd * 5, 24.3, -14.5) * CFrame.Angles(0, 0, math.rad(90)), C3(86, 120, 104), Enum.Material.Metal, Enum.PartType.Cylinder)
			B.Part(ctx, m, "Cap", Vector3.new(0.8, 2.4, 2.4), base * CFrame.new(sd * 5, 25.4, -14.5) * CFrame.Angles(0, 0, math.rad(90)), C3(86, 120, 104), Enum.Material.Metal, Enum.PartType.Cylinder)
			B.Part(ctx, m, "Cross", Vector3.new(0.25, 2, 0.25), base * CFrame.new(sd * 5, 26.8, -14.5), C3(200, 180, 110), Enum.Material.Metal).CanCollide = false
			for k = 0, 2 do B.Part(ctx, m, "Window", Vector3.new(1.1, 2.4, 0.1), base * CFrame.new(sd * 5, 6 + k * 5, -17.06), C3(60, 70, 110), Enum.Material.Glass).CanCollide = false end
		end
		for k = 0, 4 do for sd = -1, 1, 2 do
			B.Part(ctx, m, "Window", Vector3.new(0.1, 3.6, 1.4), base * CFrame.new(sd * 7.06, 6.5, -8 + k * 5.5), C3(60, 70, 110), Enum.Material.Glass).CanCollide = false
		end end
		B.Part(ctx, m, "Door", Vector3.new(2.4, 4, 0.12), base * CFrame.new(0, 2, -12.06), C3(70, 46, 30), Enum.Material.Wood).CanCollide = false
		B.Part(ctx, m, "RoseWindow", Vector3.new(0.1, 3, 3), base * CFrame.new(0, 8, -12.06) * CFrame.Angles(0, math.rad(90), 0), C3(90, 60, 110), Enum.Material.Glass, Enum.PartType.Cylinder).CanCollide = false
		m.Parent = ctx.Buildings
	end
	-- a castle keep (tenshu): battered stone base, five storeys of black-boarded walls with white plaster above,
	-- each under its own tile eave, gilded shachihoko on the ridge, a moat on two sides
	function JP.castle(x, z)
		JP.clear(x - 22, x + 22, z - 22, z + 22)
		local m = Instance.new("Model"); m.Name = "CastleKeep"
		local base = B.CF(ctx, x, 4, z)
		local stone, black, white, tile = C3(150, 146, 136), C3(34, 32, 30), C3(232, 228, 216), C3(66, 70, 74)
		local bw, y = 26, 0
		for k = 0, 3 do
			B.Part(ctx, m, "Ishigaki", Vector3.new(bw - k * 1.2, 1.6, bw - k * 1.2), base * CFrame.new(0, y + 0.8, 0), stone:Lerp(Color3.new(0, 0, 0), k * 0.03), Enum.Material.Granite)
			y += 1.6
		end
		local w = 18
		for f = 1, 5 do
			local fh = f == 1 and 4.2 or 3.4
			B.Part(ctx, m, "Storey", Vector3.new(w, fh * 0.55, w * 0.85), base * CFrame.new(0, y + fh * 0.275, 0), black, Enum.Material.WoodPlanks)
			B.Part(ctx, m, "Plaster", Vector3.new(w, fh * 0.45, w * 0.85), base * CFrame.new(0, y + fh * 0.775, 0), white, Enum.Material.Plaster)
			for k = -1, 1 do B.Part(ctx, m, "Window", Vector3.new(1.2, 0.9, 0.1), base * CFrame.new(k * w * 0.3, y + fh * 0.75, -w * 0.425 - 0.06), C3(28, 26, 24), Enum.Material.Glass).CanCollide = false end
			y += fh
			B.Part(ctx, m, "Eave", Vector3.new(w + 2.6, 0.5, w * 0.85 + 2.6), base * CFrame.new(0, y + 0.25, 0), tile, Enum.Material.Slate)
			y += 0.5
			w -= 3
		end
		for sd = -1, 1, 2 do B.Part(ctx, m, "Roof", Vector3.new(w + 4, 2.2, (w * 0.85 + 3) / 2), base * CFrame.new(0, y + 1.1, sd * (w * 0.85 + 3) / 4) * CFrame.Angles(0, sd > 0 and math.pi or 0, 0), tile, Enum.Material.Slate, nil, "WedgePart") end
		B.Part(ctx, m, "Ridge", Vector3.new(w + 4.4, 0.5, 0.6), base * CFrame.new(0, y + 2.45, 0), black, Enum.Material.Slate)
		for sd = -1, 1, 2 do B.Part(ctx, m, "Shachihoko", Vector3.new(0.6, 1.4, 0.6), base * CFrame.new(sd * (w / 2 + 1.8), y + 3.4, 0) * CFrame.Angles(0, 0, sd * math.rad(-20)), C3(212, 172, 70), Enum.Material.Metal) end
		m.Parent = ctx.Buildings
		for _, e in { { 0, 17, 40, 5 }, { 17.5, -2, 5, 33 } } do
			local wp = B.Part(ctx, "Props", "Water", Vector3.new(e[3], 0.2, e[4]), B.CF(ctx, x + e[1], 4.15, z + e[2]), C3(70, 90, 84), Enum.Material.Glass)
			wp.CanCollide = false; wp.Transparency = 0.1; wp.Reflectance = 0.18
			local ng = B.Part(ctx, "TankNoGo", "Moat", Vector3.new(e[3], 5, e[4]), B.CF(ctx, x + e[1], 6.5, z + e[2]), Color3.new(), Enum.Material.SmoothPlastic)
			ng.Transparency = 1; ng.CanCollide = false
		end
	end
	-- a long red-brick railway station front (Tokyo Station's Marunouchi side), domed pavilions at both ends
	function JP.station(x, z, len)
		JP.clear(x - len / 2 - 4, x + len / 2 + 4, z - 10, z + 10)
		local m = Instance.new("Model"); m.Name = "Station"
		local brick, stone = C3(156, 74, 56), C3(214, 206, 188)
		local base = B.CF(ctx, x, 4, z)
		B.Part(ctx, m, "Body", Vector3.new(len - 20, 9, 12), base * CFrame.new(0, 4.5, 0), brick, Enum.Material.Brick)
		for f = 1, 2 do B.Part(ctx, m, "Band", Vector3.new(len - 20, 0.4, 12.2), base * CFrame.new(0, 3 * f + 0.2, 0), stone, Enum.Material.Limestone) end
		B.Part(ctx, m, "Roof", Vector3.new(len - 20, 1.4, 11), base * CFrame.new(0, 9.7, 0), C3(70, 74, 80), Enum.Material.Slate)
		for _, sd in { -1, 1 } do
			B.Part(ctx, m, "Pavilion", Vector3.new(10, 12, 13), base * CFrame.new(sd * (len / 2 - 5), 6, 0), brick, Enum.Material.Brick)
			-- the octagonal dome: a drum and two stepped, slate-clad tiers under a lantern
			local dc = base * CFrame.new(sd * (len / 2 - 5), 12, 0)
			B.Part(ctx, m, "DomeDrum", Vector3.new(2.4, 9, 9), dc * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0, math.rad(90)), brick, Enum.Material.Brick, Enum.PartType.Cylinder)
			B.Part(ctx, m, "Dome", Vector3.new(2.2, 7.6, 7.6), dc * CFrame.new(0, 3.5, 0) * CFrame.Angles(0, 0, math.rad(90)), C3(66, 74, 72), Enum.Material.Slate, Enum.PartType.Cylinder)
			B.Part(ctx, m, "Dome", Vector3.new(1.6, 5, 5), dc * CFrame.new(0, 5.4, 0) * CFrame.Angles(0, 0, math.rad(90)), C3(66, 74, 72), Enum.Material.Slate, Enum.PartType.Cylinder)
			B.Part(ctx, m, "Lantern", Vector3.new(1.4, 1.6, 1.6), dc * CFrame.new(0, 6.9, 0) * CFrame.Angles(0, 0, math.rad(90)), C3(150, 140, 110), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
		for k = -math.floor((len - 22) / 6), math.floor((len - 22) / 6) do
			for f = 0, 1 do B.Part(ctx, m, "Window", Vector3.new(1.2, 1.8, 0.1), base * CFrame.new(k * 3, 2.2 + f * 3.4, -6.06), C3(40, 46, 52), Enum.Material.Glass).CanCollide = false end
		end
		m.Parent = ctx.Buildings
	end
	-- a stone double-arch footbridge (the Megane-bashi) across a river at x
	function JP.megane(x, z, w)
		local m = Instance.new("Model"); m.Name = "MeganeBridge"
		local g = C3(160, 156, 146)
		B.Part(ctx, m, "Deck", Vector3.new(5, 0.8, w + 4), B.CF(ctx, x, 6.6, z), g, Enum.Material.Granite)
		B.Part(ctx, m, "Pier", Vector3.new(4.6, 2.2, 1.6), B.CF(ctx, x, 5.1, z), g, Enum.Material.Granite)
		for _, sd in { -1, 1 } do B.Part(ctx, m, "Parapet", Vector3.new(0.4, 0.8, w + 4), B.CF(ctx, x + sd * 2.3, 7.4, z), g, Enum.Material.Granite) end
		m.Parent = ctx.Buildings
	end
	-- an old fortification wall of dressed stone (Intramuros) along a line, with a gate opening
	function JP.wall(a: Vector2, b: Vector2, gateAt)
		local d = b - a; local len = d.Magnitude; local yaw = math.deg(math.atan2(d.X, d.Y))
		local m = Instance.new("Model"); m.Name = "CityWall"
		local stone = C3(122, 112, 94)
		local gt = gateAt or -1
		local segs = { { 0, gt > 0 and gt - 4 or len } }
		if gt > 0 then table.insert(segs, { gt + 4, len }) end
		for _, sg in segs do
			local l = sg[2] - sg[1]
			if l > 1 then
				local c = a + d.Unit * (sg[1] + l / 2)
				B.Part(ctx, m, "Wall", Vector3.new(4, 7, l), B.CF(ctx, c.X, 7.5, c.Y, yaw), stone, Enum.Material.Cobblestone)
				for t = 1, math.floor(l / 2.4) - 1 do
					local cc = a + d.Unit * (sg[1] + t * 2.4)
					if t % 2 == 0 then B.Part(ctx, m, "Merlon", Vector3.new(1.2, 1, 1.2), B.CF(ctx, cc.X, 11.5, cc.Y, yaw) * CFrame.new(-1.4, 0, 0), stone, Enum.Material.Cobblestone) end
				end
			end
		end
		if gt > 0 then
			local c = a + d.Unit * gt
			B.Part(ctx, m, "GateArch", Vector3.new(4, 2.4, 8), B.CF(ctx, c.X, 9.8, c.Y, yaw), stone:Lerp(Color3.new(1, 1, 1), 0.1), Enum.Material.Cobblestone)
		end
		m.Parent = ctx.Buildings
	end
	if th == "City" or th == "SnowTown" or th == "Ruins" then
		local style = th == "City" and "Paris" or (th == "Ruins" and "Ruin" or "Brick")
		-- city blocks between the streets: buildings line every block edge, courtyards inside
		local XS, ZS = { -100, -58, 0, 58, 100 }, { 70, 38, -30, -68, -110 }
		local HW = { [-58] = 5, [0] = 7, [58] = 5 }
		local ZW = { [70] = 5, [38] = 6, [-30] = 6, [-68] = 5, [-110] = 0 }
		for xi = 1, #XS - 1 do
			for zi = 1, #ZS - 1 do
				local xa, xb, za, zb = XS[xi], XS[xi + 1], ZS[zi], ZS[zi + 1]
				local x1 = xa + (HW[xa] or 0) + 3
				local x2 = xb - (HW[xb] or 0) - 3
				local z1 = za - (ZW[za] or 0) - 3
				local z2 = zb + (ZW[zb] or 0) + 3
				if xa == -100 then x1 = -96 end
				if xb == 100 then x2 = 96 end
				if zb == -110 then z2 = -104 end
				local depth = math.min(13, (x2 - x1) / 2 - 1, (z1 - z2) / 2 - 1)
				if depth > 6 then
					local function row(ax, az, bx, bz, nx, nz)
						local len = math.sqrt((bx - ax) ^ 2 + (bz - az) ^ 2)
						local t = 0
						while t < len - 6 do
							local w = math.min(r:NextInteger(11, 17), len - t)
							local cx = ax + (bx - ax) * (t + w / 2) / len - nx * depth / 2
							local cz = az + (bz - az) * (t + w / 2) / len - nz * depth / 2
							local yaw = math.deg(math.atan2(nx, nz))
							local st = style
							if th == "Ruins" and r:NextNumber() < 0.12 then st = "Factory" end
							if not (th == "Ruins" and r:NextNumber() < 0.2) then
								B.Building(ctx, cx, cz, w - 0.6, depth, yaw, st, { Floors = r:NextInteger(2, th == "City" and 5 or 3) })
							end
							t += w + (r:NextNumber() < 0.3 and r:NextInteger(3, 5) or 0.6)
						end
					end
					row(x1, z1, x2, z1, 0, 1)
					row(x1, z2, x2, z2, 0, -1)
					if (z1 - z2) - 2 * depth > 10 then
						row(x1, z1 - depth, x1, z2 + depth, -1, 0)
						row(x2, z1 - depth, x2, z2 + depth, 1, 0)
					end
				end
			end
		end
		for _, s in SLOTS do
			if s[2] < 60 then
				B.Sandbags(ctx, s[1] - 7, s[2] - 8, 5, 0); B.FirePoint(ctx, s[1] - 7, s[2] - 9.6, s[1], s[2] + 40, "Barricade")
				-- the flag's second cover piece (11 Dec 2026): hedgehogs only where they stood (Squads.Hedgehog.ALLOWED, a
				-- short two-row block running away from the flag, Berlin's few kept for its streets); a log wall on the
				-- Japanese and Ardennes fronts, a sandbag wall everywhere else
				local yaw = r:NextInteger(0, 90)
				local allowHog = Hedgehog.Allowed(id)
				if allowHog and not allowHog.Few then B.HedgehogBelt(ctx, s[1] + 11.6, s[2] + 7, s[1] + 5, s[2] + 7, 2)
				elseif id:sub(1, 1) == "J" or id == "Bastogne" or id == "Bulge" then B.Logs(ctx, s[1] + 8, s[2] + 6, 6, yaw)
				else B.Sandbags(ctx, s[1] + 8, s[2] + 6, 4, yaw) end
			end
		end
		if th == "Ruins" then
			for k = 1, 30 do B.Crater(ctx, r:NextNumber(-90, 90), r:NextNumber(-100, 95), r:NextNumber(1.5, 3.5)) end
			for k = 1, 6 do B.Wreck(ctx, r:NextNumber(-80, 80), r:NextNumber(-90, 90), r:NextNumber(0, 360)) end
			if id == "Stalingrad" then B.Building(ctx, 58, 52, 14, 14, 0, "Factory", { Name = "GrainElevator", Floors = 6 }) end
		end
		if id == "Berlin" then
			-- the Reichstag: clear its block and raise the burnt-out parliament with its gutted dome
			for _, b in ctx.Buildings:GetChildren() do
				local lp = b:GetPivot().Position - ctx.O
				if math.abs(lp.X - 32) < 20 and math.abs(lp.Z + 89) < 15 then b:Destroy() end
			end
			local rt = B.Building(ctx, 32, -89, 30, 18, 0, "Block", { Name = "Reichstag", Floors = 4, Color = Color3.fromRGB(150, 140, 120) })
			local dome = Instance.new("Model"); dome.Name = "ReichstagDome"
			for k = 0, 11 do
				local a = k / 12 * math.pi * 2
				B.Part(ctx, dome, "Rib", Vector3.new(0.5, 8, 0.5), B.CF(ctx, 32 + math.cos(a) * 5, 4 + 16.8 + 3, -89 + math.sin(a) * 5) * CFrame.Angles(math.sin(a) * 0.45, 0, -math.cos(a) * 0.45), Color3.fromRGB(60, 58, 56), Enum.Material.CorrodedMetal)
			end
			B.Part(ctx, dome, "Drum", Vector3.new(12, 3, 12), B.CF(ctx, 32, 4 + 16.8 + 1.5, -89), Color3.fromRGB(140, 130, 112), Enum.Material.Limestone)
			dome.Parent = ctx.Buildings
			for _, q in { { 13, -74 }, { 51, -74 } } do B.Building(ctx, q[1], q[2], 4, 4, 0, "Block", { Name = "Column", Floors = 3, Color = Color3.fromRGB(150, 140, 120) }) end
		end
		-- ===== the Japan sub-campaign's cities (the generic blocks are swapped for local buildings by Restyle) =====
		local function landmarkNoCover(x0, x1, z0, z1) JP.clear(x0, x1, z0, z1) end
		if id == "JLuzon" then
			-- Manila, February 1945: the Pasig with its bridges, the old Spanish walls of Intramuros on the west,
			-- San Agustin church, the neoclassical Post Office by the river; Japanese naval troops held it street
			-- by street. Palms in the plazas.
			JP.river(-50, 12, { City = true, Lamps = true, Color = C3(82, 90, 74), Bank = C3(160, 152, 136) })
			JP.clear(-100, -82, -28, 32)
			JP.wall(Vector2.new(-90, -26), Vector2.new(-90, 30), 30)
			JP.clear(-96, -66, 52, 96)
			B.Building(ctx, -80, 74, 12, 22, 0, "Farm", { Name = "SanAgustinChurch", Floors = 3, Color = C3(176, 166, 144) })
			B.Building(ctx, -80, 58, 6, 6, 0, "Farm", { Name = "SanAgustinTower", Floors = 5, Color = C3(170, 160, 138) })
			JP.clear(70, 98, -22, 4)
			B.Building(ctx, 84, -10, 20, 14, 0, "Block", { Name = "ManilaPostOffice", Floors = 3, Color = C3(214, 206, 186) })
			local col = Instance.new("Model"); col.Name = "Colonnade"
			for k = -4, 4 do B.Part(ctx, col, "Column", Vector3.new(1, 9, 1), B.CF(ctx, 84 + k * 2.1, 8.5, -18.2), C3(226, 220, 204), Enum.Material.Limestone, Enum.PartType.Cylinder).CFrame = B.CF(ctx, 84 + k * 2.1, 8.5, -18.2) * CFrame.Angles(0, 0, math.rad(90)) end
			col.Parent = ctx.Buildings
			for _, q in { { -30, 70 }, { 30, 10 }, { -30, -90 } } do for k = 1, 3 do B.Tree(ctx, q[1] + k * 3 - 6, q[2] + r:NextNumber(-2, 2), "Palm", 0.9) end end
			for k = 1, 10 do B.Crater(ctx, r:NextNumber(-90, 90), r:NextNumber(-100, 95), r:NextNumber(1.6, 3)) end
			for k = 1, 3 do B.Wreck(ctx, r:NextNumber(-80, 80), r:NextNumber(-90, 90), r:NextNumber(0, 360)) end
		elseif id == "JNagasaki" then
			-- Nagasaki, December 1945 (had the bomb never fallen): the city fills the valley down to the harbour.
			-- Urakami Cathedral on its rise, the Mitsubishi steel and arms works on the river, the streetcar down
			-- the main road, the Nakashima river crossed by the old stone Megane-bashi, a shrine on the hillside.
			JP.river(-50, 9, { City = true, Color = C3(76, 92, 86), Bank = C3(150, 146, 136) })
			JP.megane(-30, -50, 9); JP.megane(30, -50, 9)
			JP.tram(0, 100, -106)
			JP.cathedral(-78, 66)
			JP.clear(62, 98, 52, 96)
			B.Building(ctx, 80, 74, 30, 20, 0, "Factory", { Name = "MitsubishiSteelWorks", Floors = 3, Color = C3(120, 112, 104) })
			B.Building(ctx, 92, 56, 4, 4, 0, "Factory", { Name = "WorksChimney", Floors = 6, Color = C3(110, 84, 70) })
			JP.shrine(-80, -86, 0)
		elseif id == "JHiroshima" then
			-- Hiroshima, January 1946 (had the bomb never fallen): the castle town of the Chugoku army - the black
			-- keep of Carp Castle in its moat with the barracks round it, the branches of the Ota river crossed by
			-- the streetcar bridges, Hondori's shops, the station on the far side.
			JP.river(-50, 12, { City = true, Lamps = true, Color = C3(74, 92, 90), Bank = C3(156, 150, 140) })
			JP.river(56, 8, { City = true, Color = C3(74, 92, 90), Bank = C3(156, 150, 140) })
			JP.tram(0, 100, -106)
			JP.castle(-74, 76)
			JP.clear(62, 98, 60, 96)
			for k = 0, 1 do B.Building(ctx, 80, 68 + k * 16, 26, 10, 0, "Block", { Name = "ArmyBarracks" .. k, Floors = 2, Color = C3(180, 170, 150) }) end
			JP.shrine(80, -86, 0)
		elseif id == "JTokyo" then
			-- Tokyo, March 1946: a year after the great fire raids most of the wooden city is ash and chimneys;
			-- the concrete blocks of Marunouchi and Ginza stand gutted, the red-brick Station is roofless, the
			-- palace moat and its stone walls still hold the west side; Nihonbashi bridge over the river.
			JP.river(-50, 10, { City = true, Lamps = true, Color = C3(70, 82, 80), Bank = C3(146, 142, 134) })
			JP.station(56, -100, 56)
			-- the palace moat and its sloping stone wall along the west edge
			JP.clear(-104, -84, -28, 96)
			local moat = B.Part(ctx, "Props", "Water", Vector3.new(8, 0.2, 120), B.CF(ctx, -90, 4.15, 34), C3(64, 80, 78), Enum.Material.Glass)
			moat.CanCollide = false; moat.Transparency = 0.1; moat.Reflectance = 0.2
			local ng = B.Part(ctx, "TankNoGo", "Moat", Vector3.new(8, 5, 120), B.CF(ctx, -90, 6.5, 34), Color3.new(), Enum.Material.SmoothPlastic); ng.Transparency = 1; ng.CanCollide = false
			local wall = Instance.new("Model"); wall.Name = "PalaceWall"
			B.Part(ctx, wall, "Ishigaki", Vector3.new(4, 6, 120), B.CF(ctx, -97, 7, 34), C3(132, 128, 120), Enum.Material.Granite)
			for z = -22, 90, 9 do B.Tree(ctx, -100 + r:NextNumber(-0.5, 0.5), z, "Pine", 0.7 + r:NextNumber() * 0.2) end
			wall.Parent = ctx.Buildings
			-- a year after the fire raids: a third of the city blocks are ash - the wooden houses burnt to the
			-- ground, leaving the stone footings, a brick chimney or a safe, charred posts, and the tin roofs in heaps
			for _, b in ctx.Buildings:GetChildren() do
				if b.Name:match("^Paris_%d+$") and r:NextNumber() < 0.38 then
					local cf, sz = b:GetBoundingBox()
					local l = cf.Position - ctx.O
					local _, ry = cf:ToOrientation()
					b:Destroy()
					local m = Instance.new("Model"); m.Name = "BurntPlot_" .. math.floor(l.X) .. "_" .. math.floor(l.Z)
					local base = B.CF(ctx, l.X, 4, l.Z) * CFrame.Angles(0, ry, 0)
					B.Part(ctx, m, "Ash", Vector3.new(sz.X - 0.6, 0.14, sz.Z - 0.6), base * CFrame.new(0, 0.07, 0), C3(54, 50, 48), Enum.Material.Ground)
					for _, e in { { 0, -1, sz.X - 0.6, 0.5 }, { 0, 1, sz.X - 0.6, 0.5 }, { -1, 0, 0.5, sz.Z - 1.6 }, { 1, 0, 0.5, sz.Z - 1.6 } } do
						B.Part(ctx, m, "Footing", Vector3.new(e[3], 0.5, e[4]), base * CFrame.new(e[1] * (sz.X / 2 - 0.55), 0.25, e[2] * (sz.Z / 2 - 0.55)), C3(120, 116, 108), Enum.Material.Granite)
					end
					if r:NextNumber() < 0.6 then B.Part(ctx, m, "Chimney", Vector3.new(1.0, r:NextNumber(3, 6), 1.0), base * CFrame.new(r:NextNumber(-2, 2), 2.2, r:NextNumber(-2, 2)), C3(120, 70, 56), Enum.Material.Brick) end
					for k = 1, r:NextInteger(3, 6) do
						local h = r:NextNumber(1.2, 3.4)
						B.Part(ctx, m, "CharredPost", Vector3.new(0.35, h, 0.35), base * CFrame.new(r:NextNumber(-sz.X / 2 + 1, sz.X / 2 - 1), h / 2 + 0.1, r:NextNumber(-sz.Z / 2 + 1, sz.Z / 2 - 1)) * CFrame.Angles(r:NextNumber(-0.2, 0.2), 0, r:NextNumber(-0.2, 0.2)), C3(30, 26, 24), Enum.Material.Wood)
					end
					for k = 1, r:NextInteger(2, 4) do
						local t = B.Part(ctx, m, "Tin", Vector3.new(r:NextNumber(1.5, 3), 0.08, r:NextNumber(1, 2)), base * CFrame.new(r:NextNumber(-sz.X / 3, sz.X / 3), 0.3, r:NextNumber(-sz.Z / 3, sz.Z / 3)) * CFrame.Angles(r:NextNumber(-0.3, 0.3), r:NextNumber(0, 6), r:NextNumber(-0.3, 0.3)), C3(110, 74, 54), Enum.Material.CorrodedMetal)
						t.CanCollide = false
					end
					m.Parent = ctx.Buildings
				end
			end
			for k = 1, 24 do B.Crater(ctx, r:NextNumber(-80, 90), r:NextNumber(-100, 95), r:NextNumber(1.6, 3.2)) end
			for k = 1, 4 do B.Wreck(ctx, r:NextNumber(-70, 80), r:NextNumber(-80, 90), r:NextNumber(0, 360)) end
		end
		if th == "SnowTown" then lots(30, 6, function(p) if r:NextNumber() < 0.15 then B.Tree(ctx, p.X, p.Y, "SnowPine", 0.8) end end) end
	elseif th == "Snow" then
		lots(18, 7, function(p)
			local roll = r:NextNumber()
			if roll < 0.28 then B.Building(ctx, p.X, p.Y, r:NextInteger(8, 11), r:NextInteger(7, 9), r:NextInteger(0, 1) * 90, "Izba")
			elseif roll < 0.6 then for k = 1, 3 do B.Tree(ctx, p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), r:NextNumber() < 0.5 and "Birch" or "SnowPine", 0.8 + r:NextNumber() * 0.4) end
			elseif roll < 0.72 then cover(p) end
		end)
		-- the hedgehog belt across the approach (3 staggered rows, wired on Moscow), open at the three roads
		-- (11 Dec 2026: was a single file of the old X-shaped hedgehogs)
		for _, seg in { { -88, -65 }, { -51, -9 }, { 9, 51 }, { 65, 88 } } do B.HedgehogBelt(ctx, seg[1], -52, seg[2], -52, 3) end
		B.Building(ctx, -30, -82, 12, 18, 0, "Brick", { Name = "VillageChurch", Floors = 3 })
	elseif th == "Desert" then
		lots(18, 7, function(p)
			local roll = r:NextNumber()
			if roll < 0.22 then B.Building(ctx, p.X, p.Y, r:NextInteger(8, 12), r:NextInteger(8, 12), 0, "Mud")
			elseif roll < 0.42 then
				local m = Instance.new("Model"); m.Name = "Rocks"
				for k = 1, 3 do B.Part(ctx, m, "Rock", Vector3.new(r:NextNumber(4, 9), r:NextNumber(3, 7), r:NextNumber(4, 9)), B.CF(ctx, p.X + r:NextNumber(-4, 4), 5, p.Y + r:NextNumber(-4, 4), r:NextNumber(0, 360)) * CFrame.Angles(r:NextNumber(-0.3, 0.3), 0, r:NextNumber(-0.3, 0.3)), Color3.fromRGB(176, 146, 106), Enum.Material.Sandstone) end
				m.Parent = ctx.Buildings
			elseif roll < 0.55 then cover(p)
			elseif roll < 0.62 then B.Tree(ctx, p.X, p.Y, "Palm", 0.8) end
		end)
		for k = 1, 4 do B.Wreck(ctx, r:NextNumber(-80, 80), r:NextNumber(-90, 90), r:NextNumber(0, 360), Color3.fromRGB(150, 130, 96)) end
	elseif th == "Steppe" then
		if id == "Vienna" then
			for _, g in ctx.Ground:GetDescendants() do
				if g:IsA("BasePart") and g.Material == Enum.Material.Grass then g.Color = Color3.fromRGB(104, 92, 66); g.Material = Enum.Material.Mud end
			end
			for k = 1, 22 do B.Patch(ctx, r:NextNumber(-90, 90), r:NextNumber(-100, 95), r:NextNumber(10, 20), r:NextNumber(8, 16), Color3.fromRGB(86, 74, 52), Enum.Material.Mud) end
		end
		lots(24, 6, function(p)
			local roll = r:NextNumber()
			if roll < 0.35 then B.Patch(ctx, p.X, p.Y, r:NextNumber(14, 22), r:NextNumber(14, 22), Color3.fromRGB(200, 176, 92), Enum.Material.Grass)
			elseif roll < 0.5 then B.Building(ctx, p.X, p.Y, 9, 8, r:NextInteger(0, 1) * 90, "Izba")
			elseif roll < 0.62 then for k = 1, 4 do B.Tree(ctx, p.X + k * 4 - 8, p.Y + r:NextNumber(-2, 2), "Broadleaf", 0.8) end end
		end)
		-- trench lines across the approach, with gaps for the roads
		for _, z in { 20, -48, -82 } do
			for x = -86, 86, 9 do
				if clearOf(Vector2.new(x, z), 2) then B.Sandbags(ctx, x, z, 7, 0, 1.2); B.FirePoint(ctx, x, z - 1.6, x, z + 60, "Barricade") end
			end
		end
		for k = 1, 20 do B.Crater(ctx, r:NextNumber(-90, 90), r:NextNumber(-100, 95), r:NextNumber(1.5, 3)) end
		for k = 1, 5 do B.Wreck(ctx, r:NextNumber(-80, 80), r:NextNumber(-90, 90), r:NextNumber(0, 360)) end
	elseif id == "Okinawa" then
		-- southern Okinawa: rice paddies and sugar cane between coral ridges, hamlets of tile-roofed houses,
		-- family tombs and caves turned into strongpoints, Shuri Castle at the top of the line
		for _, g in ctx.Ground:GetDescendants() do
			if g:IsA("BasePart") and g.Material == Enum.Material.Sand then g.Color = Color3.fromRGB(74, 112, 52); g.Material = Enum.Material.LeafyGrass end
		end
		lots(18, 6, function(p)
			local roll = r:NextNumber()
			if roll < 0.16 then B.Patch(ctx, p.X, p.Y, r:NextNumber(12, 18), r:NextNumber(10, 16), Color3.fromRGB(92, 104, 70), Enum.Material.Mud)
			elseif roll < 0.3 then B.Patch(ctx, p.X, p.Y, r:NextNumber(12, 18), r:NextNumber(12, 18), Color3.fromRGB(118, 148, 62), Enum.Material.Grass)
			elseif roll < 0.44 then B.Building(ctx, p.X, p.Y, r:NextInteger(8, 11), r:NextInteger(7, 9), r:NextInteger(0, 3) * 90, "Farm", { Floors = 1, Color = Color3.fromRGB(196, 186, 160) })
			elseif roll < 0.6 then for k = 1, 3 do B.Tree(ctx, p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), r:NextNumber() < 0.4 and "Palm" or "Broadleaf", 0.8 + r:NextNumber() * 0.3) end
			elseif roll < 0.7 then cover(p)
			elseif roll < 0.76 then B.Building(ctx, p.X, p.Y, 7, 6, 0, "Bunker", { Name = "Tomb_" .. math.floor(p.X) }); B.FirePoint(ctx, p.X, p.Y + 3.4, p.X, p.Y + 60, "Bunker") end
		end)
		for _, x in { -80, -32, 32, 80 } do B.Building(ctx, x, -44, 8, 7, 0, "Bunker", { Name = "Cave_" .. x }); B.FirePoint(ctx, x, -40.2, x, 20, "Bunker") end
		for _, q in { { -24, -92 }, { 24, -92 } } do B.Building(ctx, q[1], q[2], 14, 10, 0, "Farm", { Name = "ShuriCastle", Floors = 2, Color = Color3.fromRGB(150, 60, 48) }) end
		for k = 1, 4 do B.Wreck(ctx, r:NextNumber(-80, 80), r:NextNumber(-90, 90), r:NextNumber(0, 360)) end
	elseif id == "NewGuinea" then
		-- Buna-Gona, Papua, late 1942: a wet coastal flat. Coconut plantations (Duropa) in neat rows, the New
		-- and Old Strip airfields, tidal swamps with black water, kunai grass head-high, jungle everywhere else,
		-- and belts of coconut-log bunkers - the Japanese line the Stuarts had to crack one bunker at a time.
		for _, g in ctx.Ground:GetDescendants() do
			if g:IsA("BasePart") and (g.Material == Enum.Material.Sand) then g.Color = Color3.fromRGB(70, 92, 46); g.Material = Enum.Material.LeafyGrass end
		end
		local KUNAI, MUD, STRIP = Color3.fromRGB(168, 160, 86), Color3.fromRGB(62, 54, 40), Color3.fromRGB(146, 128, 92)
		-- the two airstrips: long cleared bands of packed earth, revetments along them
		B.Patch(ctx, 22, 8, 140, 13, STRIP, Enum.Material.Ground)            -- New Strip
		B.Patch(ctx, -40, -48, 110, 12, STRIP, Enum.Material.Ground)         -- Old Strip
		for _, q in { { -30, 19 }, { 40, 19 }, { 80, -3 }, { -70, -38 }, { -20, -58 } } do
			B.Sandbags(ctx, q[1], q[2], 9, 0, 1.3); B.FirePoint(ctx, q[1], q[2] - 1.6, q[1], q[2] + 60, "Barricade")
		end
		-- tidal swamps: black water among mud and mangroves (tanks steer clear, nobody fights from in it)
		local function swamp(x, z, sx, sz)
			B.Patch(ctx, x, z, sx + 8, sz + 8, MUD, Enum.Material.Mud)
			local w = B.Part(ctx, "Props", "Water", Vector3.new(sx, 0.2, sz), B.CF(ctx, x, 4.15, z, r:NextNumber(0, 40)), Color3.fromRGB(44, 52, 38), Enum.Material.Glass)
			w.CanCollide = false; w.Transparency = 0.15; w.Reflectance = 0.15
			local ng = B.Part(ctx, "TankNoGo", "Swamp", Vector3.new(sx, 5, sz), B.CF(ctx, x, 6.5, z), Color3.new(), Enum.Material.SmoothPlastic)
			ng.Transparency = 1; ng.CanCollide = false
			for k = 1, math.floor(sx * sz / 90) do
				B.Tree(ctx, x + r:NextNumber(-sx / 2 - 3, sx / 2 + 3), z + r:NextNumber(-sz / 2 - 3, sz / 2 + 3), "Broadleaf", 0.55 + r:NextNumber() * 0.25)
			end
		end
		swamp(-80, 74, 22, 30); swamp(-84, -84, 20, 26); swamp(-30, 54, 18, 12); swamp(84, -86, 18, 22)
		-- the Duropa plantation: coconut palms in rows on the coast side
		for x = 16, 94, 9 do
			for z = 20, 96, 9 do
				local p = Vector2.new(x + r:NextNumber(-0.6, 0.6), z + r:NextNumber(-0.6, 0.6))
				if clearOf(p, 1) and r:NextNumber() < 0.86 then B.Tree(ctx, p.X, p.Y, "Palm", 0.85 + r:NextNumber() * 0.25) end
			end
		end
		-- the rest: kunai grass, jungle clumps, native villages of huts on stilts
		lots(16, 6, function(p)
			if p.X > 12 and p.Y > 16 then return end      -- (the plantation)
			local roll = r:NextNumber()
			if roll < 0.24 then B.Patch(ctx, p.X, p.Y, r:NextNumber(12, 20), r:NextNumber(10, 18), KUNAI, Enum.Material.Grass, r:NextNumber(0, 40))
			elseif roll < 0.5 then for k = 1, 4 do B.Tree(ctx, p.X + r:NextNumber(-6, 6), p.Y + r:NextNumber(-6, 6), r:NextNumber() < 0.45 and "Palm" or "Broadleaf", 0.75 + r:NextNumber() * 0.4) end
			elseif roll < 0.58 then B.Building(ctx, p.X, p.Y, r:NextInteger(6, 8), r:NextInteger(6, 8), r:NextInteger(0, 3) * 90, "Hut")
			elseif roll < 0.66 then cover(p) end
		end)
		-- the bunker belts: coconut-log bunkers, covered over and almost invisible, firing down the approaches
		for _, z in { 22, -40, -80 } do
			for x = -84, 84, 21 do
				local px = x + r:NextNumber(-3, 3)
				if clearOf(Vector2.new(px, z), 3) then
					B.Building(ctx, px, z, 7, 6, 0, "Bunker", { Name = "LogBunker_" .. math.floor(px) .. "_" .. z })
					B.FirePoint(ctx, px, z + 3.4, px, z + 60, "Bunker")
				end
			end
		end
		-- Buna Mission and the Government Station: whitewashed buildings among the palms at the far end
		B.Building(ctx, -16, -100, 12, 9, 0, "Farm", { Name = "BunaMission", Floors = 1, Color = Color3.fromRGB(214, 208, 192) })
		B.Building(ctx, 18, -100, 9, 8, 0, "Farm", { Name = "MissionChapel", Floors = 2, Color = Color3.fromRGB(222, 216, 200) })
		B.Building(ctx, 44, -76, 11, 8, 90, "Farm", { Name = "GovernmentStation", Floors = 1, Color = Color3.fromRGB(200, 192, 170) })
		for k = 1, 5 do B.Crater(ctx, r:NextNumber(-90, 90), r:NextNumber(-100, 95), r:NextNumber(1.5, 3)) end
	elseif id == "JPeleliu" then
		-- Peleliu, 15 September 1944: the afternoon of D-Day, when Colonel Nakagawa's tank company came out of
		-- the Umurbrogol and charged across the airfield at the 1st Marine Division. The field is a glaring
		-- flat of crushed white coral: a figure-4 of two runways and their taxiways, earth-and-coral revetments
		-- with wrecked Zeros and a Betty in them, the burnt steel skeletons of the hangars and the two-storey
		-- concrete administration building on the north side. The scrub around it is shredded by the naval
		-- bombardment; mangrove swamp on the east; the coral ridges of the Umurbrogol rise behind the
		-- Japanese (south). The Marines hold the beach side (north) in shell holes, coral foxholes and 37 mm pits.
		local CORAL, CORAL2, STRIP = Color3.fromRGB(184, 180, 164), Color3.fromRGB(170, 166, 148), Color3.fromRGB(236, 234, 224)
		local SCRUB, SCRUB2 = Color3.fromRGB(104, 112, 72), Color3.fromRGB(128, 124, 82)
		for _, g in ctx.Ground:GetDescendants() do
			if g:IsA("BasePart") and g.Material == Enum.Material.Sand then g.Color = CORAL; g.Material = Enum.Material.Sand end
			-- the island's roads were surfaced with the same crushed coral: pale and dusty, not dark earth
			if g:IsA("BasePart") and (g.Name == "Road" or g.Name == "CampRoad") then g.Color = Color3.fromRGB(176, 170, 150); g.Material = Enum.Material.Limestone end
		end
		-- the figure-4: the main runway east-west and the cross runway (crushed coral, rolled hard)
		B.Patch(ctx, 0, -12, 206, 22, STRIP, Enum.Material.Limestone)
		-- where the perimeter roads cross the main runway the strip runs over them: a flush cap of runway
		-- coral laid on the road top (RoadWorks' ruts are cleared off it afterwards), so the runway reads as one
		for _, rd in ROADS do
			if math.abs(rd[1].X - rd[2].X) < 1 and math.min(rd[1].Y, rd[2].Y) < -23 and math.max(rd[1].Y, rd[2].Y) > -1 then
				local cap = B.Part(ctx, "Ground", "RunwayCap", Vector3.new(rd[3], 0.04, 22), B.CF(ctx, rd[1].X, 4.22, -12), STRIP, Enum.Material.Limestone)
				cap.CanCollide = false
			end
		end
		B.Patch(ctx, -6, -24, 176, 17, STRIP, Enum.Material.Limestone, -48)
		B.Patch(ctx, 0, -58, 150, 8, CORAL2, Enum.Material.Limestone)      -- the taxiway along the revetments
		-- runway edge stones every 12 studs, whitewashed (they mark the strip for the pilots)
		for _, side in { -1, 1 } do
			for x = -96, 96, 12 do
				local cf = B.CF(ctx, 0, 0, -12) * CFrame.new(x, 0, side * 11.6)
				local lp = cf.Position - ctx.O
				if clearOf(Vector2.new(lp.X, lp.Z), 0.5) then
					local st = B.Part(ctx, "Props", "EdgeStone", Vector3.new(0.8, 0.35, 0.5), CFrame.new(cf.Position.X, 4.175, cf.Position.Z) * cf.Rotation, Color3.fromRGB(236, 234, 226), Enum.Material.Limestone)
					st.CanCollide = false; st.CanQuery = false
				end
			end
		end
		-- the wrecks of the Japanese air arm: Zeros caught on the ground by the carrier strikes, one Betty
		local ZG, ZB, BURNT, RED = Color3.fromRGB(58, 72, 52), Color3.fromRGB(150, 150, 140), Color3.fromRGB(44, 42, 40), Color3.fromRGB(168, 40, 36)
		local function plane(x, z, yaw, big)
			local s = big and 1.7 or 1
			local m = Instance.new("Model"); m.Name = big and "BettyWreck" or "ZeroWreck"
			local base = B.CF(ctx, x, 4, z, yaw)
			local L, D = 8.6 * s, 1.3 * s
			-- fuselage broken in two behind the cockpit, the tail half sagging to the coral
			local front = B.Part(ctx, m, "Fuselage", Vector3.new(L * 0.55, D, D), base * CFrame.new(0, D / 2 + 0.25, -L * 0.2) * CFrame.Angles(0, math.rad(-90), 0) * CFrame.Angles(0, 0, math.rad(3)), ZG, Enum.Material.Metal, Enum.PartType.Cylinder)
			local rear = B.Part(ctx, m, "Tail", Vector3.new(L * 0.4, D * 0.82, D * 0.82), base * CFrame.new(0.35, D * 0.41 + 0.05, L * 0.3) * CFrame.Angles(0, math.rad(-84), 0) * CFrame.Angles(0, 0, math.rad(-5)), BURNT, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
			-- the Zero's black engine cowling / the Betty's glazed nose (bombardier's window)
			local nose = B.Part(ctx, m, "Cowling", Vector3.new(0.9 * s, big and D * 0.92 or D * 1.08, big and D * 0.92 or D * 1.08), front.CFrame * CFrame.new(-(L * 0.275 + 0.45 * s), 0, 0), big and Color3.fromRGB(150, 170, 176) or Color3.fromRGB(30, 30, 32), big and Enum.Material.Glass or Enum.Material.Metal, Enum.PartType.Cylinder)
			if big then nose.Transparency = 0.35 end
			-- a bent propeller (two blades, one folded back on the coral)
			if not big then
				local hub = front.CFrame * CFrame.new(-(L * 0.275 + 0.9 * s + 0.08), 0, 0)
				B.Part(ctx, m, "Blade", Vector3.new(0.12, 1.5 * s, 0.32), hub * CFrame.new(0, 0.75 * s, 0) * CFrame.Angles(math.rad(10), 0, 0), Color3.fromRGB(60, 54, 46), Enum.Material.Metal)
				B.Part(ctx, m, "Blade", Vector3.new(0.12, 1.2 * s, 0.32), hub * CFrame.new(0.35, -0.5 * s, 0) * CFrame.Angles(0, 0, math.rad(55)), Color3.fromRGB(60, 54, 46), Enum.Material.Metal)
			end
			-- wings: the left one whole, the right one snapped at the root and lying on the coral
			local span = 5.4 * s
			local wy = big and 1.05 or 0.55
			-- the whole wing tapers: a broad root panel and a narrower outer panel
			local wl = B.Part(ctx, m, "Wing", Vector3.new(span * 0.55, 0.2 * s, 2.3 * s), base * CFrame.new(-(D / 2 + span * 0.275), wy, -L * 0.14) * CFrame.Angles(0, 0, math.rad(-4)), ZG, Enum.Material.Metal)
			B.Part(ctx, m, "WingTip", Vector3.new(span * 0.45, 0.16 * s, 1.6 * s), wl.CFrame * CFrame.new(-span * 0.5, 0, -0.2 * s), ZG, Enum.Material.Metal)
			local wr = B.Part(ctx, m, "Wing", Vector3.new(span * 0.86, 0.22 * s, 2.2 * s), base * CFrame.new(D / 2 + span * 0.48, 0.13 * s, -L * 0.1) * CFrame.Angles(0, math.rad(9), math.rad(2)), BURNT, Enum.Material.CorrodedMetal)
			-- hinomaru on top of the whole wing (thin discs lying just proud of the skin)
			local d = B.Part(ctx, m, "Hinomaru", Vector3.new(0.02, 1.4 * s, 1.4 * s), wl.CFrame * CFrame.new(-span * 0.5, 0.08 * s + 0.01, -0.2 * s) * CFrame.Angles(0, 0, math.rad(90)), RED, Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
			d.CanCollide = false; d.CanQuery = false
			-- tail fin and the stub of the tailplane on the sagging rear
			B.Part(ctx, m, "Fin", Vector3.new(0.16, 1.4 * s, 1.3 * s), rear.CFrame * CFrame.new(L * 0.16, D * 0.41 + 0.7 * s, 0) * CFrame.Angles(0, math.rad(-90), 0), BURNT, Enum.Material.CorrodedMetal)
			for _, sd in { -1, 1 } do
				B.Part(ctx, m, "Tailplane", Vector3.new(1.5 * s, 0.14, 0.9 * s), rear.CFrame * CFrame.new(L * 0.15, 0, sd * (D * 0.41 + 0.75 * s)) * CFrame.Angles(0, math.rad(90), 0), ZB, Enum.Material.Metal)
			end
			if big then
				-- the Betty's engine nacelles stand out ahead of the wing's leading edge; the right engine, torn
				-- off with its wing, lies on the coral beside it
				local nl = B.Part(ctx, m, "Nacelle", Vector3.new(2.4, 1.2, 1.2), wl.CFrame * CFrame.new(span * 0.12, 0, -(1.15 * s + 1.2)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(44, 46, 40), Enum.Material.Metal, Enum.PartType.Cylinder)
				B.Part(ctx, m, "Cowl", Vector3.new(0.5, 1.3, 1.3), nl.CFrame * CFrame.new(1.45, 0, 0), Color3.fromRGB(26, 26, 28), Enum.Material.Metal, Enum.PartType.Cylinder)
				B.Part(ctx, m, "Engine", Vector3.new(2.2, 1.2, 1.2), base * CFrame.new(D / 2 + span * 0.7, 0.6, -L * 0.1 - 2.4 * s) * CFrame.Angles(0, math.rad(70), math.rad(8)), BURNT, Enum.Material.CorrodedMetal, Enum.PartType.Cylinder)
			end
			-- burn scar on the coral under the wreck
			-- soot blown along the coral by the fire: a few thin, faded, overlapping smears, not one black disc
			for k = 1, 4 do
				local sc = B.Part(ctx, m, "Scorch", Vector3.new(0.02, L * (0.3 + 0.12 * k), L * (0.18 + 0.06 * k)), base * CFrame.new(r:NextNumber(-1, 1), 0.17 + k * 0.004, L * 0.05 * k) * CFrame.Angles(0, r:NextNumber(-0.6, 0.6), 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(96, 92, 84), Enum.Material.Ground, Enum.PartType.Cylinder)
				sc.CanCollide = false; sc.CanQuery = false; sc.Transparency = 0.55; sc.CastShadow = false
			end
			m.Parent = ctx.Buildings
			return m
		end
		-- revetments: U-shaped pens of bulldozed coral and earth along the taxiway, open to the field
		local function revet(x, z, yaw, w, dpt)
			local m = Instance.new("Model"); m.Name = "Revetment"
			local base = B.CF(ctx, x, 4, z, yaw)
			local h, t = 2.6, 3.6
			local col = CORAL2:Lerp(Color3.fromRGB(150, 140, 116), 0.4)
			JP.berm(m, base * CFrame.new(0, 0, -dpt / 2 + t / 2), w, h, t, col, Enum.Material.Sand)
			for _, sx in { -1, 1 } do
				JP.berm(m, base * CFrame.new(sx * (w / 2 - t / 2), 0, t / 2 + 0.05) * CFrame.Angles(0, math.rad(90), 0), dpt - t - 0.1, h * 0.85, t, col, Enum.Material.Sand)
			end
			m.Parent = ctx.Buildings
			return m
		end
		local pens = { { -82, -76, 0 }, { -38, -88, 0 }, { 20, -90, 0 }, { 82, -76, 0 }, { 40, -44, 180 }, { -30, -44, 180 } }
		for i, q in pens do
			if clearOf(Vector2.new(q[1], q[2]), 4) then
				revet(q[1], q[2], q[3], 18, 12)
				if i % 2 == 1 then plane(q[1], q[2] + (q[3] == 0 and -1 or 1), q[3] + 180 + r:NextNumber(-12, 12), false) end
			end
		end
		plane(-34, -6, 62, true)                           -- the Betty, burnt out where it stood on the runway
		plane(30, -16, 214, false); plane(80, 2, 140, false)
		-- the hangars: steel arches with most of the sheeting blown off, a dump of wreckage inside
		local STEEL = Color3.fromRGB(72, 58, 48)
		local function hangar(x, z, yaw, w, dpt, broken)
			local m = Instance.new("Model"); m.Name = "HangarRuin"
			local base = B.CF(ctx, x, 4, z, yaw)
			local H = 7.5
			local nb = math.floor(dpt / 4)
			for k = 0, nb do
				local zz = -dpt / 2 + k * dpt / nb
				local gone = broken and (k == 2 or k == nb - 1)
				for _, sx in { -1, 1 } do
					local hh = gone and H * 0.45 or H
					B.Part(ctx, m, "Column", Vector3.new(0.45, hh, 0.45), base * CFrame.new(sx * w / 2, hh / 2, zz), STEEL, Enum.Material.CorrodedMetal)
					if not gone then
						-- the roof truss: two rafters meeting at the ridge, each starting where the column stops
						local run = w / 2
						local rise = 2.2
						local len = math.sqrt(run * run + rise * rise)
						local ang = math.atan2(rise, run)
						B.Part(ctx, m, "Rafter", Vector3.new(len, 0.4, 0.4), base * CFrame.new(sx * w / 4, H + rise / 2 + 0.2, zz) * CFrame.Angles(0, 0, sx > 0 and -ang or ang), STEEL, Enum.Material.CorrodedMetal).CanCollide = false
					end
				end
			end
			-- what's left of the corrugated sheeting: a few panels on the back and one side
			for k = 0, 2 do
				B.Part(ctx, m, "Sheeting", Vector3.new(w * 0.28, H * (0.5 + k * 0.15), 0.12), base * CFrame.new(-w / 2 + w * (0.17 + k * 0.33), H * (0.25 + k * 0.075), dpt / 2 + 0.3), Color3.fromRGB(110, 104, 96), Enum.Material.CorrodedMetal)
			end
			B.Part(ctx, m, "Sheeting", Vector3.new(0.12, H * 0.7, dpt * 0.45), base * CFrame.new(-w / 2 - 0.3, H * 0.35, dpt * 0.2), Color3.fromRGB(104, 98, 90), Enum.Material.CorrodedMetal)
			-- a collapsed roof section lying across the floor
			B.Part(ctx, m, "Fallen", Vector3.new(w * 0.45, 0.2, dpt * 0.3), base * CFrame.new(w * 0.15, 1.1, -dpt * 0.15) * CFrame.Angles(math.rad(14), math.rad(8), math.rad(-10)), Color3.fromRGB(96, 88, 80), Enum.Material.CorrodedMetal)
			B.Patch(ctx, x, z, w + 2, dpt + 2, Color3.fromRGB(150, 146, 136), Enum.Material.Concrete, yaw)    -- the concrete floor slab
			m.Parent = ctx.Buildings
			return m
		end
		hangar(-82, -46, 0, 20, 16, false)
		hangar(-82, 10, 0, 18, 14, true)
		-- the administration building (the two-storey concrete Japanese HQ on the north side of the field)
		B.Building(ctx, 80, -50, 18, 11, 0, "Block", { Name = "AdminBuilding", Floors = 2, Color = Color3.fromRGB(188, 182, 168) })
		B.Building(ctx, 84, -97, 9, 7, 0, "Block", { Name = "RadioHut", Floors = 1, Color = Color3.fromRGB(176, 170, 156) })
		-- a Japanese concrete blockhouse at the north edge of the field, taken by the Marines that morning
		B.Building(ctx, -12, -50, 7, 6, 0, "Bunker", { Name = "Blockhouse" }); B.FirePoint(ctx, -12, -46.6, -12, 20, "Bunker")
		-- mangrove swamp along the east side (black water, roots, no way through for a tank)
		local function swamp(x, z, sx, sz)
			B.Patch(ctx, x, z, sx + 8, sz + 8, Color3.fromRGB(78, 70, 50), Enum.Material.Mud)
			local w = B.Part(ctx, "Props", "Water", Vector3.new(sx, 0.2, sz), B.CF(ctx, x, 4.15, z, r:NextNumber(0, 30)), Color3.fromRGB(48, 58, 46), Enum.Material.Glass)
			w.CanCollide = false; w.Transparency = 0.15; w.Reflectance = 0.15
			local ng = B.Part(ctx, "TankNoGo", "Swamp", Vector3.new(sx, 5, sz), B.CF(ctx, x, 6.5, z), Color3.new(), Enum.Material.SmoothPlastic)
			ng.Transparency = 1; ng.CanCollide = false
			for k = 1, math.floor(sx * sz / 70) do
				B.Tree(ctx, x + r:NextNumber(-sx / 2 - 3, sx / 2 + 3), z + r:NextNumber(-sz / 2 - 3, sz / 2 + 3), "Broadleaf", 0.45 + r:NextNumber() * 0.2)
			end
		end
		swamp(86, 64, 16, 30); swamp(88, -104, 14, 10)
		-- the Umurbrogol foothills: grey coral outcrops on the Japanese side (south)
		local function outcrop(x, z, n)
			local m = Instance.new("Model"); m.Name = "CoralOutcrop"
			for k = 1, n do
				local sz = Vector3.new(r:NextNumber(3, 7), r:NextNumber(2.5, 6), r:NextNumber(3, 6))
				B.Part(ctx, m, "Rock", sz, B.CF(ctx, x + (k - n / 2) * 4.2, 4 + sz.Y / 2 - 0.6, z + r:NextNumber(-2, 2), r:NextNumber(0, 360)) * CFrame.Angles(r:NextNumber(-0.2, 0.2), 0, r:NextNumber(-0.2, 0.2)), Color3.fromRGB(168, 164, 150):Lerp(Color3.fromRGB(120, 116, 104), r:NextNumber()), Enum.Material.Limestone)
			end
			m.Parent = ctx.Buildings
		end
		-- the shredded scrub, broken palms and shell holes everywhere off the field
		lots(16, 6, function(p)
			local onField = (math.abs(p.Y + 12) < 15) or (math.abs(p.Y + 58) < 6 and math.abs(p.X) < 76)
				or segDist(p, Vector2.new(-71.4, 34.9), Vector2.new(59.4, -82.9)) < 11
			if onField then
				if r:NextNumber() < 0.2 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.6, 2.6)) end
				return
			end
			if p.X > 74 and p.Y > 44 then return end                    -- (the swamp)
			if p.X < -68 and ((p.Y > -58 and p.Y < -34) or (p.Y > 0 and p.Y < 22)) then return end   -- (the hangars)
			local roll = r:NextNumber()
			if roll < 0.24 then B.Patch(ctx, p.X, p.Y, r:NextNumber(10, 18), r:NextNumber(8, 15), r:NextNumber() < 0.5 and SCRUB or SCRUB2, Enum.Material.Grass, r:NextNumber(0, 60))
			elseif roll < 0.44 then
				-- palms with their crowns blown off stand among bare, splintered trunks (TreeDetail: BareTree)
				for k = 1, 3 do
					local dead = r:NextNumber() < 0.45
					local t = B.Tree(ctx, p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), dead and "Dead" or "Palm", 0.6 + r:NextNumber() * 0.35)
					if dead then t.Name = "BareTree" end
				end
			elseif roll < 0.54 and p.Y > 30 then outcrop(p.X, p.Y, r:NextInteger(2, 3))
			elseif roll < 0.64 and p.Y < 20 then cover(p)
			elseif roll < 0.72 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.8, 3.4)) end
		end)
		-- the Marines' line along the north edge of the field: coral foxholes (you couldn't dig more than a
		-- foot into it - they piled coral and sandbags instead), wire, and two 37 mm pits forward
		local function inPen(x, z) for _, q in pens do if math.abs(x - q[1]) < 11 and math.abs(z - q[2]) < 8 then return true end end return false end
		for x = -90, 90, 12 do
			local z = -80 + r:NextNumber(-2, 2)
			if clearOf(Vector2.new(x, z), 2) and not inPen(x, z) then B.Foxhole(ctx, x, z, x * 0.6, 30) end
		end
		for x = -78, 78, 18 do if clearOf(Vector2.new(x, -76.5), 1) and not inPen(x, -76.5) then B.Wire(ctx, x, -76.5, 9, r:NextNumber(-6, 6)) end end
		for _, q in { { -44, -18 }, { 44, -16 } } do
			if clearOf(Vector2.new(q[1], q[2]), 2) then B.Sandbags(ctx, q[1], q[2], 7, 0, 1.3); B.FirePoint(ctx, q[1], q[2] - 1.6, q[1], q[2] + 60, "Barricade") end
		end
		for k = 1, 16 do
			local x, z = r:NextNumber(-90, 90), r:NextNumber(-100, 95)
			if clearOf(Vector2.new(x, z), 2) then B.Crater(ctx, x, z, r:NextNumber(1.5, 3.2)) end
		end
		for k = 1, 3 do
			local x, z = r:NextNumber(-70, 70), r:NextNumber(-40, 20)
			if clearOf(Vector2.new(x, z), 3) then B.Wreck(ctx, x, z, r:NextNumber(0, 360)) end
		end
	elseif id == "JLeyte" then
		-- Leyte, late October 1944: the Leyte Valley between Dagami and Burauen, in the monsoon. The 16th
		-- Division's light tanks came down the Dagami road against the 7th and 96th Divisions pushing inland
		-- from the beachhead. Flooded rice paddies behind mud dikes, coconut groves planted in rows, nipa-hut
		-- barrios on stilts with banana plants round them, a brown creek with plank bridges, jungle on the
		-- edges, the old Spanish stone church of Dagami, and the Americans' muddy new airstrip at Bayug.
		local MUD, PADW, RICE, RICE2, DIKE = Color3.fromRGB(92, 82, 58), Color3.fromRGB(104, 120, 98), Color3.fromRGB(112, 152, 58), Color3.fromRGB(136, 166, 70), Color3.fromRGB(106, 90, 64)
		local function leafTree(x, z, sc)
			local t = B.Tree(ctx, x, z, "Broadleaf", sc); t.Name = "LeafTree"; return t
		end
		-- a rice paddy: standing water on mud inside a low dike, rows of rice (or flooded and bare)
		local function paddy(x, z, sx, sz, planted)
			B.Patch(ctx, x, z, sx, sz, MUD, Enum.Material.Mud)
			local w = B.Part(ctx, "Props", "PaddyWater", Vector3.new(sx - 1.6, 0.04, sz - 1.6), B.CF(ctx, x, 4.18, z), PADW, Enum.Material.Glass)
			w.Transparency = 0.3; w.Reflectance = 0.12; w.CanCollide = false; w.CanQuery = false
			local m = Instance.new("Model"); m.Name = "Paddy"
			-- the dike (bund) round the edge: knee-high, a tank rolls straight over it
			for _, e in { { 0, -sz / 2 + 0.4, sx, 0.8 }, { 0, sz / 2 - 0.4, sx, 0.8 }, { -sx / 2 + 0.4, 0, 0.8, sz - 1.6 }, { sx / 2 - 0.4, 0, 0.8, sz - 1.6 } } do
				local d = B.Part(ctx, m, "Dike", Vector3.new(e[3], 0.45, e[4]), B.CF(ctx, x + e[1], 4.385, z + e[2]), DIKE, Enum.Material.Mud)
				d.CanCollide = false; d.CanQuery = false
			end
			if planted then
				for k = -sx / 2 + 2, sx / 2 - 2, 1.7 do
					local q = B.Part(ctx, m, "Rice", Vector3.new(0.6, 0.5, sz - 3), B.CF(ctx, x + k, 4.45, z), r:NextNumber() < 0.5 and RICE or RICE2, Enum.Material.Grass)
					q.CanCollide = false; q.CanQuery = false; q.CastShadow = false
				end
			end
			m.Parent = ctx.Props
		end
		-- a barrio: nipa huts on stilts round a yard, banana plants and a mango tree
		local function barrio(x, z)
			for k = 0, r:NextInteger(2, 3) do
				local a = k * 2.1 + r:NextNumber(-0.3, 0.3)
				B.Building(ctx, x + math.cos(a) * 7, z + math.sin(a) * 7, r:NextInteger(6, 8), r:NextInteger(5, 7), r:NextInteger(0, 3) * 90, "Hut")
			end
			leafTree(x + r:NextNumber(-2, 2), z + r:NextNumber(-2, 2), 0.7)
		end
		-- the creek: brown water between muddy banks, plank bridges where the roads cross
		local cz = -50
		local cuts = { { -100, -63.5 }, { -52.5, -7.5 }, { 7.5, 52.5 }, { 63.5, 100 } }
		for _, c in cuts do
			local len, mid = c[2] - c[1], (c[1] + c[2]) / 2
			B.Patch(ctx, mid, cz, len, 13, Color3.fromRGB(96, 80, 56), Enum.Material.Mud)
			local w = B.Part(ctx, "Props", "Water", Vector3.new(len, 0.2, 6.5), B.CF(ctx, mid, 4.15, cz), Color3.fromRGB(104, 96, 70), Enum.Material.Glass)
			w.CanCollide = false; w.Transparency = 0.12; w.Reflectance = 0.1
			local ng = B.Part(ctx, "TankNoGo", "Creek", Vector3.new(len, 5, 7), B.CF(ctx, mid, 6.5, cz), Color3.new(), Enum.Material.SmoothPlastic)
			ng.Transparency = 1; ng.CanCollide = false
		end
		for _, rd in { { 0, 14 }, { -58, 10 }, { 58, 10 } } do
			local m = Instance.new("Model"); m.Name = "PlankBridge"
			for _, sd in { -1, 1 } do
				local x = rd[1] + sd * (rd[2] / 2 + 0.25)
				for zz = -5, 5, 2.5 do B.Part(ctx, m, "Post", Vector3.new(0.35, 1.5, 0.35), B.CF(ctx, x, 4.95, cz + zz), Color3.fromRGB(88, 66, 44), Enum.Material.Wood) end
				B.Part(ctx, m, "Rail", Vector3.new(0.25, 0.25, 10.4), B.CF(ctx, x, 5.83, cz), Color3.fromRGB(100, 76, 50), Enum.Material.Wood)
			end
			m.Parent = ctx.Buildings
		end
		-- Dagami church: Spanish coral-stone nave and its bell tower, on the plaza at the east crossroads
		B.Building(ctx, 80, -10, 13, 24, 0, "Farm", { Name = "DagamiChurch", Floors = 3, Color = Color3.fromRGB(176, 166, 146) })
		B.Building(ctx, 80, 7, 7, 7, 0, "Farm", { Name = "BellTower", Floors = 5, Color = Color3.fromRGB(168, 158, 138) })
		B.Patch(ctx, 78, -10, 26, 40, Color3.fromRGB(150, 138, 116), Enum.Material.Cobblestone)    -- the plaza
		-- the Bayug airstrip the engineers were laying: a mud strip with pierced-steel planking on half of it
		B.Patch(ctx, -40, -88, 96, 13, Color3.fromRGB(112, 92, 66), Enum.Material.Mud)
		B.Patch(ctx, -62, -88, 50, 11, Color3.fromRGB(96, 98, 92), Enum.Material.DiamondPlate)
		-- fields, groves, barrios and the jungle edges
		lots(17, 6, function(p)
			if math.abs(p.Y - cz) < 10 then return end
			if p.X > 64 and p.Y > -28 and p.Y < 16 then return end                 -- (church and plaza)
			if p.X < 12 and p.X > -92 and math.abs(p.Y + 88) < 10 then return end   -- (the airstrip)
			local edge = math.abs(p.X) > 80
			local roll = r:NextNumber()
			if edge and roll < 0.55 then
				for k = 1, 4 do
					local x, z = p.X + r:NextNumber(-6, 6), p.Y + r:NextNumber(-6, 6)
					if r:NextNumber() < 0.65 then leafTree(x, z, 0.75 + r:NextNumber() * 0.4) else B.Tree(ctx, x, z, "Palm", 0.8 + r:NextNumber() * 0.3) end
				end
			elseif roll < 0.36 then paddy(p.X, p.Y, r:NextInteger(12, 16), r:NextInteger(11, 14), r:NextNumber() < 0.7)
			elseif roll < 0.5 then
				-- a coconut grove: palms in planted rows
				for gx = -1, 1 do for gz = -1, 1 do if r:NextNumber() < 0.8 then B.Tree(ctx, p.X + gx * 4.5, p.Y + gz * 4.5, "Palm", 0.85 + r:NextNumber() * 0.25) end end end
			elseif roll < 0.58 then barrio(p.X, p.Y)
			elseif roll < 0.66 then for k = 1, 3 do leafTree(p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), 0.7 + r:NextNumber() * 0.4) end
			elseif roll < 0.75 then cover(p)
			elseif roll < 0.8 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.5, 2.8)) end
		end)
		-- the Americans' line along the north: foxholes in the paddy dikes, coconut-log MG nests, two 37 mm pits
		for x = -88, 88, 13 do
			local z = -80 + r:NextNumber(-2, 2)
			if clearOf(Vector2.new(x, z), 2) and not (x < 12 and x > -92) then B.Foxhole(ctx, x, z, x * 0.6, 30) end
		end
		for _, q in { { -74, -100 }, { 30, -102 }, { 76, -84 } } do
			if clearOf(Vector2.new(q[1], q[2]), 2) then B.Logs(ctx, q[1], q[2], 7, 0); B.FirePoint(ctx, q[1], q[2] - 1.4, q[1], q[2] + 60, "Barricade") end
		end
		for _, q in { { -28, -38 }, { 34, -40 } } do
			if clearOf(Vector2.new(q[1], q[2]), 2) then B.Sandbags(ctx, q[1], q[2], 7, 0, 1.3); B.FirePoint(ctx, q[1], q[2] - 1.6, q[1], q[2] + 60, "Barricade") end
		end
		for k = 1, 3 do
			local x, z = r:NextNumber(-70, 70), r:NextNumber(-30, 30)
			if clearOf(Vector2.new(x, z), 3) then B.Wreck(ctx, x, z, r:NextNumber(0, 360)) end
		end
	elseif id == "JIwoJima" then
		-- Iwo Jima, early March 1945: the Motoyama plateau round Airfield No. 2, where Baron Nishi's 26th Tank
		-- Regiment fought its Chi-Ha to the end - most of them dug in to the turret ring as pillboxes. Black
		-- volcanic sand and ash, almost nothing growing, dark basalt outcrops, steaming sulphur vents stained
		-- yellow, concrete blockhouses everywhere, the shattered huts of Motoyama village and the sugar mill.
		-- The Marines hold the airfield side (north); Suribachi stands far off behind them.
		local ASH, ASH2, STRIP, ROCK = Color3.fromRGB(46, 44, 42), Color3.fromRGB(52, 48, 46), Color3.fromRGB(136, 128, 116), Color3.fromRGB(52, 50, 50)
		-- Airfield No. 2: two strips crossing in an X, rolled volcanic ash
		B.Patch(ctx, 0, -40, 200, 18, STRIP, Enum.Material.Ground, 22)
		B.Patch(ctx, 0, -40, 190, 16, STRIP, Enum.Material.Ground, -26)
		-- dug-in tanks: a Chi-Ha in a pit of banked sand, only the turret showing over the berm
		local function dugIn(x, z, yaw)
			local m = Instance.new("Model"); m.Name = "TankPit"
			local base = B.CF(ctx, x, 4, z, yaw)
			JP.berm(m, base * CFrame.new(0, 0, -5.2), 10.4, 2.0, 3.0, ASH2, Enum.Material.Sand)
			for _, sx in { -1, 1 } do JP.berm(m, base * CFrame.new(sx * 4.7, 0, 0.9) * CFrame.Angles(0, math.rad(90), 0), 9.0, 1.7, 2.4, ASH2, Enum.Material.Sand) end
			m.Parent = ctx.Buildings
			local c = (base * CFrame.new(0, 0, 0.6)).Position - ctx.O
			B.Wreck(ctx, c.X, c.Z, yaw)
		end
		-- concrete blockhouses (the Marines took them one by one; now they fire on the counter-attack)
		local function blockhouse(x, z)
			B.Building(ctx, x, z, 8, 7, 0, "Bunker", { Name = "Blockhouse_" .. math.floor(x) .. "_" .. math.floor(z), Color = Color3.fromRGB(128, 124, 116) })
			B.FirePoint(ctx, x, z + 3.9, x, z + 60, "Bunker")
		end
		-- basalt outcrops and boulder fields
		local function outcrop(x, z, n)
			local m = Instance.new("Model"); m.Name = "BasaltOutcrop"
			for k = 1, n do
				local sz = Vector3.new(r:NextNumber(3, 8), r:NextNumber(2.5, 6.5), r:NextNumber(3, 7))
				B.Part(ctx, m, "Rock", sz, B.CF(ctx, x + (k - n / 2) * 4.6, 4 + sz.Y / 2 - 0.5, z + r:NextNumber(-2.5, 2.5), r:NextNumber(0, 360)) * CFrame.Angles(r:NextNumber(-0.25, 0.25), 0, r:NextNumber(-0.25, 0.25)), ROCK:Lerp(Color3.fromRGB(88, 80, 72), r:NextNumber()), Enum.Material.Basalt)
			end
			m.Parent = ctx.Buildings
		end
		-- sulphur vents: yellow-crusted ground with steam drifting off it (the whole island stank of it)
		local function vent(x, z)
			local p = B.Patch(ctx, x, z, r:NextNumber(5, 9), r:NextNumber(4, 7), Color3.fromRGB(186, 170, 84), Enum.Material.Slate, r:NextNumber(0, 90))
			local a = Instance.new("Attachment"); a.Parent = p
			local e = Instance.new("ParticleEmitter"); e.Name = "Steam"
			e.Texture = "rbxasset://textures/particles/smoke_main.dds"
			e.Color = ColorSequence.new(Color3.fromRGB(236, 234, 222)); e.LightEmission = 0.1
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.75), NumberSequenceKeypoint.new(1, 1) })
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 5) })
			e.Lifetime = NumberRange.new(4, 7); e.Rate = 3; e.Speed = NumberRange.new(1, 2.5); e.SpreadAngle = Vector2.new(20, 20)
			e.Acceleration = Vector3.new(0.6, 0.4, 0); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-10, 10)
			e.EmissionDirection = Enum.NormalId.Top; e.Parent = a
		end
		for _, q in { { -78, 60 }, { 84, 10 }, { -30, 92 }, { 40, -96 }, { -88, -60 } } do vent(q[1], q[2]) end
		-- Motoyama village: concrete footings and broken walls of the huts, the sugar mill's ruined shell
		for _, q in { { -82, -4 }, { -74, 12 }, { -90, 16 }, { -76, -18 } } do
			if clearOf(Vector2.new(q[1], q[2]), 3) then B.Building(ctx, q[1], q[2], r:NextInteger(7, 10), r:NextInteger(6, 8), r:NextInteger(0, 3) * 90, "Ruin", { Floors = 1, Color = Color3.fromRGB(132, 126, 116) }) end
		end
		B.Building(ctx, 82, -50, 16, 12, 0, "Ruin", { Name = "SugarMill", Floors = 3, Color = Color3.fromRGB(120, 112, 104) })
		B.Building(ctx, 76, -66, 4, 4, 0, "Ruin", { Name = "MillChimney", Floors = 4, Color = Color3.fromRGB(110, 80, 64) })
		-- the ground: ash, craters, rocks, a little burnt scrub; dug-in tanks and blockhouses on the Japanese side
		lots(16, 6, function(p)
			local onStrip = math.abs((p.X * math.sin(math.rad(22)) + (p.Y + 40) * math.cos(math.rad(22)))) < 11
				or math.abs((p.X * math.sin(math.rad(-26)) + (p.Y + 40) * math.cos(math.rad(-26)))) < 10
			if onStrip then if r:NextNumber() < 0.3 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.6, 3)) end return end
			if p.X < -66 and p.Y > -26 and p.Y < 24 then return end         -- (Motoyama)
			if p.X > 66 and p.Y > -76 and p.Y < -40 then return end         -- (the mill)
			local roll = r:NextNumber()
			if roll < 0.2 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.8, 3.6))
			elseif roll < 0.34 then outcrop(p.X, p.Y, r:NextInteger(2, 4))
			elseif roll < 0.44 then B.Patch(ctx, p.X, p.Y, r:NextNumber(8, 14), r:NextNumber(6, 12), Color3.fromRGB(88, 84, 62), Enum.Material.Grass, r:NextNumber(0, 60))
			elseif roll < 0.5 then local t = B.Tree(ctx, p.X, p.Y, "Dead", 0.5 + r:NextNumber() * 0.3); t.Name = "BareTree"
			elseif roll < 0.6 and p.Y > 20 then dugIn(p.X, p.Y, r:NextNumber(-25, 25))
			elseif roll < 0.68 then cover(p)
			elseif roll < 0.73 then blockhouse(p.X, p.Y) end
		end)
		-- the Marines' line along the airfield: shell-hole foxholes, sandbags, wire
		for x = -90, 90, 12 do
			local z = -82 + r:NextNumber(-2, 2)
			if clearOf(Vector2.new(x, z), 2) then B.Foxhole(ctx, x, z, x * 0.6, 30) end
		end
		for x = -80, 80, 20 do if clearOf(Vector2.new(x, -77.5), 1) then B.Wire(ctx, x, -77.5, 10, r:NextNumber(-8, 8)) end end
		for k = 1, 14 do
			local x, z = r:NextNumber(-90, 90), r:NextNumber(-100, 95)
			if clearOf(Vector2.new(x, z), 2) then B.Crater(ctx, x, z, r:NextNumber(1.6, 3.4)) end
		end
	elseif id == "JKyushu" then
		-- Kyushu, November 1945 (Operation Olympic, had it gone ahead): the coastal plain behind the Miyazaki
		-- beaches. Rice paddies just harvested - stubble, and the sheaves hung to dry on bamboo racks - farm
		-- hamlets of big thatched minka with white storehouses, bamboo groves and black pines, a village shrine
		-- on its knoll, the Nippo railway on its embankment. The Americans are ashore to the north.
		for _, g in ctx.Ground:GetDescendants() do
			if g:IsA("BasePart") and g.Material == Enum.Material.Sand then g.Color = C3(104, 112, 64); g.Material = Enum.Material.Grass end
		end
		local STUB, STUB2, MUD = C3(170, 150, 96), C3(150, 136, 88), C3(104, 90, 66)
		local function leafTree(x, z, sc) local t = B.Tree(ctx, x, z, "Broadleaf", sc); t.Name = "LeafTree" end
		-- a harvested paddy: stubble rows on mud inside a low earth dike, a drying rack (hazakake) of sheaves
		local function paddy(x, z, sx, sz)
			B.Patch(ctx, x, z, sx, sz, MUD, Enum.Material.Mud)
			local m = Instance.new("Model"); m.Name = "Paddy"
			for _, e in { { 0, -sz / 2 + 0.4, sx, 0.8 }, { 0, sz / 2 - 0.4, sx, 0.8 }, { -sx / 2 + 0.4, 0, 0.8, sz - 1.6 }, { sx / 2 - 0.4, 0, 0.8, sz - 1.6 } } do
				local d = B.Part(ctx, m, "Dike", Vector3.new(e[3], 0.35, e[4]), B.CF(ctx, x + e[1], 4.335, z + e[2]), C3(96, 112, 60), Enum.Material.Grass)
				d.CanCollide = false
			end
			for k = -sx / 2 + 2, sx / 2 - 2, 1.4 do
				local q = B.Part(ctx, m, "Stubble", Vector3.new(0.5, 0.18, sz - 3), B.CF(ctx, x + k, 4.25, z), r:NextNumber() < 0.5 and STUB or STUB2, Enum.Material.Grass)
				q.CanCollide = false; q.CanQuery = false; q.CastShadow = false
			end
			if r:NextNumber() < 0.6 then
				local rx = x + r:NextNumber(-sx / 4, sx / 4)
				for _, e in { -1, 1 } do B.Part(ctx, m, "RackPole", Vector3.new(0.18, 2.4, 0.18), B.CF(ctx, rx, 5.6, z + e * (sz / 2 - 2.5)), C3(120, 110, 70), Enum.Material.Wood).CanCollide = false end
				B.Part(ctx, m, "RackBar", Vector3.new(0.14, 0.14, sz - 5), B.CF(ctx, rx, 6.6, z), C3(120, 110, 70), Enum.Material.Wood).CanCollide = false
				local sh = B.Part(ctx, m, "Sheaves", Vector3.new(0.7, 1.4, sz - 5.4), B.CF(ctx, rx, 5.9, z), C3(196, 170, 100), Enum.Material.Grass)
				sh.CanCollide = false
			end
			m.Parent = ctx.Props
		end
		-- a bamboo grove: tall pale-green canes, close together
		local function bamboo(x, z)
			local m = Instance.new("Model"); m.Name = "Bamboo"
			for k = 1, 14 do
				local h = r:NextNumber(9, 14)
				local c = B.Part(ctx, m, "Cane", Vector3.new(h, 0.3, 0.3), B.CF(ctx, x + r:NextNumber(-3, 3), 4 + h / 2, z + r:NextNumber(-3, 3)) * CFrame.Angles(r:NextNumber(-0.08, 0.08), 0, math.rad(90) + r:NextNumber(-0.08, 0.08)), C3(120, 150, 80), Enum.Material.Wood, Enum.PartType.Cylinder)
				c.CanCollide = k <= 3
				-- the leaves: narrow blades fanning out from the upper third of the cane, not a block
				for j = 1, 7 do
					local t = h * (0.62 + j * 0.05)
					local bl = B.Part(ctx, m, "Leaf", Vector3.new(0.06, 0.28, r:NextNumber(1.2, 2.0)), c.CFrame * CFrame.new(t - h / 2, 0, 0) * CFrame.Angles(r:NextNumber(0, math.pi * 2), 0, 0) * CFrame.new(0, 0, -0.8) * CFrame.Angles(math.rad(r:NextNumber(10, 35)), 0, 0), C3(96, 130, 60):Lerp(C3(140, 160, 80), r:NextNumber() * 0.5), Enum.Material.Grass)
					bl.CanCollide = false; bl.CanQuery = false; bl.CastShadow = false
				end
			end
			m.Parent = ctx.Props
		end
		-- the railway on a low embankment right across the map, with a halt
		local rz = -46
		local emb = Instance.new("Model"); emb.Name = "Embankment"
		JP.berm(emb, B.CF(ctx, -80, 4, rz), 32, 1.2, 6, C3(112, 104, 82), Enum.Material.Ground)
		JP.berm(emb, B.CF(ctx, -32.5, 4, rz), 37, 1.2, 6, C3(112, 104, 82), Enum.Material.Ground)
		JP.berm(emb, B.CF(ctx, 32.5, 4, rz), 37, 1.2, 6, C3(112, 104, 82), Enum.Material.Ground)
		JP.berm(emb, B.CF(ctx, 80, 4, rz), 32, 1.2, 6, C3(112, 104, 82), Enum.Material.Ground)
		emb.Parent = ctx.Props
		-- the rails on sleepers along the top of each stretch of embankment (the line is cut where the roads cross)
		for _, sg in { { -80, 32 }, { -32.5, 37 }, { 32.5, 37 }, { 80, 32 } } do
			for _, x in { -0.55, 0.55 } do
				local rail = B.Part(ctx, "Props", "Rail", Vector3.new(sg[2], 0.14, 0.14), B.CF(ctx, sg[1], 5.27, rz + x), C3(74, 62, 54), Enum.Material.CorrodedMetal)
				rail.CanCollide = false
			end
			for x = sg[1] - sg[2] / 2 + 0.8, sg[1] + sg[2] / 2 - 0.8, 1.6 do
				local sl = B.Part(ctx, "Props", "Sleeper", Vector3.new(0.4, 0.06, 1.7), B.CF(ctx, x, 5.23, rz), C3(70, 56, 42), Enum.Material.Wood)
				sl.CanCollide = false; sl.CanQuery = false
			end
		end
		B.Building(ctx, 30, rz - 9, 12, 6, 0, "Farm", { Name = "RailwayHalt", Floors = 1, Color = C3(150, 120, 90) })
		-- the village shrine on its knoll, among cedars
		JP.shrine(-78, 64, 0)
		for k = 1, 6 do B.Tree(ctx, -78 + r:NextNumber(-12, 12), 76 + r:NextNumber(-3, 6), "Pine", 0.9 + r:NextNumber() * 0.3) end
		lots(17, 6, function(p)
			if math.abs(p.Y - rz) < 7 then return end
			if p.X < -64 and p.Y > 48 then return end
			local roll = r:NextNumber()
			if roll < 0.34 then paddy(p.X, p.Y, r:NextInteger(12, 16), r:NextInteger(11, 14))
			elseif roll < 0.46 then
				-- a farm: the house and its storehouse
				B.Building(ctx, p.X, p.Y, r:NextInteger(9, 11), r:NextInteger(7, 9), r:NextInteger(0, 3) * 90, "Farm", { Floors = 1 })
			elseif roll < 0.54 then bamboo(p.X, p.Y)
			elseif roll < 0.62 then for k = 1, 3 do B.Tree(ctx, p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), "Pine", 0.8 + r:NextNumber() * 0.35) end
			elseif roll < 0.67 then for k = 1, 2 do leafTree(p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), 0.8) end
			elseif roll < 0.76 then cover(p)
			elseif roll < 0.8 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.6, 3)) end
		end)
		-- the American beachhead line to the north: foxholes, wire, a 57 mm gun pit and sandbagged MGs
		for x = -88, 88, 12 do
			local z = -80 + r:NextNumber(-2, 2)
			if clearOf(Vector2.new(x, z), 2) then B.Foxhole(ctx, x, z, x * 0.6, 30) end
		end
		for x = -80, 80, 20 do if clearOf(Vector2.new(x, -76.5), 1) then B.Wire(ctx, x, -76.5, 10, r:NextNumber(-8, 8)) end end
		for k = 1, 3 do local x, z = r:NextNumber(-70, 70), r:NextNumber(-30, 30); if clearOf(Vector2.new(x, z), 3) then B.Wreck(ctx, x, z, r:NextNumber(0, 360)) end end
	elseif id == "JSaipan" then
		-- Saipan, the night of 16-17 June 1944: the 9th Tank Regiment's attack on the Marine beachhead. Inland
		-- (the Japanese side, south) the ground climbs toward Hill 500 through head-high sugar cane cut by the
		-- narrow-gauge sugar railway; Lake Susupe's marsh on the west; villages of the Japanese sugar planters
		-- with tin and tile roofs; the Marines dug in along the coastal road and in Charan Kanoa to the north.
		for _, g in ctx.Ground:GetDescendants() do
			if g:IsA("BasePart") and g.Material == Enum.Material.Sand then g.Color = Color3.fromRGB(96, 118, 58); g.Material = Enum.Material.Grass end
		end
		local CANE, CANE2, RED = Color3.fromRGB(150, 168, 74), Color3.fromRGB(122, 146, 62), Color3.fromRGB(140, 96, 64)
		-- cane fields: rows of head-high cane (it hides a tank but stops nothing - no collision, no cover)
		local function cane(x, z, sx, sz, yaw)
			B.Patch(ctx, x, z, sx, sz, RED, Enum.Material.Ground, yaw)
			local m = Instance.new("Model"); m.Name = "CaneField"
			for k = -sx / 2 + 1, sx / 2 - 1, 2.2 do
				local h = 2.6 + r:NextNumber() * 0.6
				local p = B.Part(ctx, m, "Cane", Vector3.new(1.1, h, sz - 1.5), B.CF(ctx, x, 4 + h / 2, z, yaw) * CFrame.new(k, 0, 0), r:NextNumber() < 0.5 and CANE or CANE2, Enum.Material.Grass)
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
			end
			m.Parent = ctx.Props
		end
		-- the sugar railway: a narrow-gauge line on a ballast bed right across the map (tanks cross it anywhere)
		local rz = -48
		B.Patch(ctx, 0, rz, 214, 3.2, Color3.fromRGB(110, 104, 96), Enum.Material.Pebble)
		for _, x in { -0.55, 0.55 } do
			local rail = B.Part(ctx, "Props", "Rail", Vector3.new(214, 0.16, 0.14), B.CF(ctx, 0, 4.25, rz + x), Color3.fromRGB(74, 62, 54), Enum.Material.CorrodedMetal)
			rail.CanCollide = false
		end
		for x = -104, 104, 1.6 do
			local sl = B.Part(ctx, "Props", "Sleeper", Vector3.new(0.4, 0.12, 1.8), B.CF(ctx, x, 4.17, rz), Color3.fromRGB(70, 56, 42), Enum.Material.Wood)
			sl.CanCollide = false; sl.CanQuery = false
		end
		-- a cane train left on the line: a little tank engine and flat cars of cut cane
		local train = Instance.new("Model"); train.Name = "CaneTrain"
		B.Part(ctx, train, "Engine", Vector3.new(5.6, 2.6, 2.2), B.CF(ctx, -24, 5.6, rz), Color3.fromRGB(46, 48, 50), Enum.Material.Metal)
		B.Part(ctx, train, "Cab", Vector3.new(1.8, 1.8, 2.2), B.CF(ctx, -21.6, 7.8, rz), Color3.fromRGB(46, 48, 50), Enum.Material.Metal)
		B.Part(ctx, train, "Stack", Vector3.new(0.6, 1.6, 0.6), B.CF(ctx, -26, 7.6, rz), Color3.fromRGB(30, 30, 30), Enum.Material.Metal, Enum.PartType.Cylinder).CFrame = B.CF(ctx, -26, 7.6, rz) * CFrame.Angles(0, 0, math.rad(90))
		for k = 1, 3 do
			B.Part(ctx, train, "Flatcar", Vector3.new(5, 0.5, 2), B.CF(ctx, -24 + k * 6, 4.9, rz), Color3.fromRGB(70, 56, 42), Enum.Material.Wood)
			B.Part(ctx, train, "CutCane", Vector3.new(4.6, 1.1, 1.8), B.CF(ctx, -24 + k * 6, 5.7, rz), CANE2, Enum.Material.Grass)
		end
		train.Parent = ctx.Buildings
		-- Lake Susupe: marsh and open water on the west (tanks keep out of it)
		local function swamp(x, z, sx, sz)
			B.Patch(ctx, x, z, sx + 8, sz + 8, Color3.fromRGB(70, 66, 44), Enum.Material.Mud)
			local w = B.Part(ctx, "Props", "Water", Vector3.new(sx, 0.2, sz), B.CF(ctx, x, 4.15, z, r:NextNumber(0, 30)), Color3.fromRGB(52, 66, 52), Enum.Material.Glass)
			w.CanCollide = false; w.Transparency = 0.15; w.Reflectance = 0.15
			local ng = B.Part(ctx, "TankNoGo", "Swamp", Vector3.new(sx, 5, sz), B.CF(ctx, x, 6.5, z), Color3.new(), Enum.Material.SmoothPlastic)
			ng.Transparency = 1; ng.CanCollide = false
			for k = 1, math.floor(sx * sz / 120) do
				B.Tree(ctx, x + r:NextNumber(-sx / 2 - 3, sx / 2 + 3), z + r:NextNumber(-sz / 2 - 3, sz / 2 + 3), "Broadleaf", 0.5 + r:NextNumber() * 0.25)
			end
		end
		swamp(-82, 6, 20, 34); swamp(-84, -88, 16, 20)
		-- fields, villages, the odd stand of palms and flame trees
		lots(18, 6, function(p)
			if math.abs(p.Y - rz) < 6 then return end
			if p.X < -66 and p.Y > -20 and p.Y < 30 then return end      -- (the lake)
			local roll = r:NextNumber()
			if roll < 0.34 then cane(p.X, p.Y, r:NextInteger(12, 17), r:NextInteger(11, 15), r:NextInteger(0, 1) * 90)
			elseif roll < 0.48 then B.Building(ctx, p.X, p.Y, r:NextInteger(8, 11), r:NextInteger(7, 9), r:NextInteger(0, 3) * 90, "Farm", { Floors = 1, Color = Color3.fromRGB(176, 164, 140) })
			elseif roll < 0.62 then for k = 1, 3 do B.Tree(ctx, p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), r:NextNumber() < 0.55 and "Palm" or "Broadleaf", 0.8 + r:NextNumber() * 0.3) end
			elseif roll < 0.74 then cover(p) end
		end)
		-- the Marines' line along the coastal road: foxholes, sandbagged 37 mm positions, wire
		for x = -88, 88, 11 do
			if clearOf(Vector2.new(x, -84), 2) then B.Foxhole(ctx, x, -84, x, -20) end
		end
		for x = -80, 80, 16 do if clearOf(Vector2.new(x, -78), 2) then B.Wire(ctx, x, -78, 9, 0) end end
		for _, q in { { -40, -92 }, { 40, -92 } } do B.Sandbags(ctx, q[1], q[2], 8, 0, 1.3); B.FirePoint(ctx, q[1], q[2] + 1.6, q[1], q[2] + 60, "Barricade") end
		-- the radio station and the hospital: the only concrete buildings inland
		B.Building(ctx, 74, -40, 12, 9, 0, "Block", { Name = "RadioStation", Floors = 2, Color = Color3.fromRGB(196, 190, 176) })
		B.Building(ctx, 44, -84, 16, 10, 0, "Block", { Name = "JapaneseHospital", Floors = 2, Color = Color3.fromRGB(204, 198, 184) })
		for k = 1, 10 do B.Crater(ctx, r:NextNumber(-90, 90), r:NextNumber(-100, 95), r:NextNumber(1.5, 3.2)) end
		for k = 1, 3 do B.Wreck(ctx, r:NextNumber(-80, 80), r:NextNumber(-90, 60), r:NextNumber(0, 360)) end
	elseif th == "Beach" then
		-- D-Day: tidal flat + obstacles in the south, the bluff line with draws, a village up top
		B.Patch(ctx, 0, 80, 214, 50, Color3.fromRGB(196, 182, 140), Enum.Material.Sand)
		-- (the landward band of the tidal obstacles: Omaha hedgehogs, staggered and not continuous - Squads.Hedgehog)
		for x = -90, 90, 9 do for _, z in { 92, 80 } do if clearOf(Vector2.new(x, z), 1) then B.Hedgehog(ctx, x + r:NextNumber(-2, 2), z, r:NextInteger(0, 90), { Single = true }) end end end
		for x = -96, 96, 12 do
			if clearOf(Vector2.new(x, 50), 4) then
				local m = Instance.new("Model"); m.Name = "Bluff"
				B.Part(ctx, m, "Bank", Vector3.new(12.4, 5, 8), B.CF(ctx, x, 6.5, 50), Color3.fromRGB(110, 120, 70), Enum.Material.Grass)
				m.Parent = ctx.Buildings
			end
		end
		for _, x in { -80, -32, 32, 80 } do B.Building(ctx, x, 40, 8, 7, 0, "Bunker", { Name = "WN_" .. x }); B.FirePoint(ctx, x, 43.8, x, 90, "Bunker") end
		lots(22, 8, function(p)
			if p.Y < 30 then
				local roll = r:NextNumber()
				if roll < 0.4 then B.Building(ctx, p.X, p.Y, r:NextInteger(10, 14), r:NextInteger(9, 12), r:NextInteger(0, 1) * 90, "Farm")
				elseif roll < 0.62 then B.Hedge(ctx, Vector2.new(p.X - 8, p.Y), Vector2.new(p.X + 8, p.Y))
				elseif roll < 0.72 then cover(p) end
			end
		end)
		ctx.WaterNoGo = true
		local sea = B.Part(ctx, "Props", "Sea", Vector3.new(500, 1, 260), B.CF(ctx, 0, 1.5, 330), Color3.fromRGB(60, 84, 96), Enum.Material.Glass); sea.CanCollide = false; sea.Transparency = 0.2
	elseif th == "Bocage" then
		lots(26, 8, function(p)
			local roll = r:NextNumber()
			-- field boundaries: a hedge on two sides with gaps
			if roll < 0.55 then
				B.Hedge(ctx, Vector2.new(p.X - 11, p.Y - 9), Vector2.new(p.X + 4, p.Y - 9))
				B.Hedge(ctx, Vector2.new(p.X - 11, p.Y - 9), Vector2.new(p.X - 11, p.Y + 4))
				if r:NextNumber() < 0.5 then cover(Vector2.new(p.X - 4, p.Y - 7)) end
			elseif roll < 0.72 then B.Building(ctx, p.X, p.Y, r:NextInteger(10, 14), r:NextInteger(8, 11), r:NextInteger(0, 1) * 90, "Farm")
			elseif roll < 0.85 then for k = 1, 4 do B.Tree(ctx, p.X + (k % 2) * 6 - 3, p.Y + math.floor(k / 3) * 6 - 3, "Broadleaf", 0.7) end end
		end)
		B.Building(ctx, 18, -88, 10, 18, 0, "Farm", { Name = "Church", Floors = 3 })
	elseif th == "Forest" then
		lots(9, 4, function(p)
			local roll = r:NextNumber()
			if roll < 0.62 then B.Tree(ctx, p.X, p.Y, "SnowPine", 0.8 + r:NextNumber() * 0.5)
			elseif roll < 0.68 then cover(p)
			elseif roll < 0.71 then B.Logs(ctx, p.X, p.Y, 7, r:NextInteger(0, 90)); B.FirePoint(ctx, p.X, p.Y - 1.4, p.X, p.Y + 50, "Barricade") end
		end)
		for _, s in { 2, 4, 9 } do local q = SLOTS[s]; B.Building(ctx, q[1] + 16, q[2] + 4, 10, 8, 0, "Izba", { Name = "Cabin" .. s }) end
	end
	for i, s in SLOTS do
		local nm = BO.NAMES[id] and BO.NAMES[id][i] or ("Sector " .. i)
		B.Zone(ctx, nm:gsub("[^%w]", ""), nm, s[1], s[2], { troops = (i == 1 or i == 9) and 4 or ((i % 2 == 0) and 3 or 2) })
	end
	local water = (th == "Beach" and id ~= "Okinawa" and id ~= "NewGuinea" and id ~= "JSaipan" and id ~= "JPeleliu" and id ~= "JKyushu") and { } or nil
	B.Finish(ctx, { Water = water })
	return ctx
end
return BO
