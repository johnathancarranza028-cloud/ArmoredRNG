--[[
	AreaExpand2 — second ring: grows an existing battlefield outward (keeps everything already built, Leningrad's hand detail
	included): new ground on the west/east flanks (and the north for most areas), new zones there with themed
	fill (buildings, trees, cover, foxholes with FirePoints), ring roads joining the old network, the boundary
	and backdrop moved out, the exit gate moved to the new edge, and the Maps.<Id> module re-baked (the old grid
	is kept cell for cell; the new ground is shared out between the new zones).
	X.Expand(id) -> summary string. Idempotent per area: an area already expanded (attribute "Expanded") is skipped
	unless force = true.
]]
local X = {}
local B = require(script.Parent.AreaBuilder)
local Arch = require(script.Parent.Architect)
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local GY = 4

local NAMES = {
	Pacific    = { "Matanikau River", "Point Cruz", "Gifu Strongpoint", "Galloping Horse", "Sea Horse", "Henderson Field" },
	Leningrad  = { "Pulkovo Heights", "Nevsky Pyatachok", "Narva Gate", "Putilov Yard" },
	Paris      = { "Montparnasse", "Notre-Dame", { id = "Trocadero", name = "Trocadéro" }, "Gare Saint-Lazare", "Tour Eiffel", "Panthéon" },
	Moscow     = { { id = "VolokolamskRoad", name = "Peshki" }, "Dubosekovo", "Klin", "Khimki", "Lenino", "Nara River" },
	Stalingrad = { { id = "MamayevKurgan", name = "Orlovka Salient" }, { id = "RedOctoberPlant", name = "Beketovka" }, { id = "BarrikadyPlant", name = "Gorodishche" }, { id = "PavlovsHouse", name = "Yelshanka" }, { id = "TractorFactory", name = "Spartakovka" }, "Central Station" },
	Tunisia    = { { id = "Sbeitla", name = "Sened Station" }, "Djebel Chambi", { id = "FaidPassEast", name = "Maknassy" }, "Djebel Lessouda", "Fériana", "Hadjeb el Aioun" },
	Kursk      = { { id = "Prokhorovka", name = "Ponyri" }, { id = "Hill2522", name = "Samodurovka" }, { id = "OktyabrskyFarm", name = "Teterevino" }, "Psel River", "Ponyri Embankment", "Snova Bridge" },
	DDay       = { { id = "EasyRed", name = "Easy Green" }, { id = "DogGreen", name = "Dog White" }, { id = "ViervilleDraw", name = "Ruquet Valley" }, "Colleville", "Les Moulins", { id = "SaintLaurent", name = "Cabourg Draw" } },
	Normandy   = { { id = "SaintL", name = "Coutances" }, "Hill 122", "Martinville Ridge", "La Madeleine", "Carentan Road", "Marigny" },
	Bastogne   = { "Foy", "Noville", "Marvie", "Senonchamps", "Hemroulle", "Savy" },
	Bulge      = { "Elsenborn Ridge", { id = "Lanzerath", name = "Wirtzfeld" }, { id = "LosheimGap", name = "Bütgenbach" }, "Stavelot", "Trois-Ponts", "Cheneux" },
	Berlin     = { "Brandenburg Gate", "Voss-Strasse", "Prinz-Albrecht-Strasse", "Kaiser Wilhelm Church", "Schlesischer Bahnhof", "Oranienburg Road" },
	Okinawa    = { "Maeda Escarpment", "Hacksaw Ridge", "Ishimmi Ridge", "Kunishi Ridge", "Oroku Peninsula", "Mabuni" },
	JSaipan    = { "Hill 500", "Aslito Airfield", "Agingan Point", "Garapan Road", "Red Beach", "Green Beach" },
	NewGuinea  = { "Kokoda Track", "Popondetta", "Cape Killerton", "Sanananda Point", "Musita Island", "Tarakena" },
	Vienna     = { "Szekesfehervar", "Lake Balaton Shore", "Siofok", "Balatonfokajar", "Kaloz", "Saregres" },
}
NAMES.JLuzon = { "Ermita", "Pasay", "Nichols Field", "Fort McKinley", "Rizal Stadium", "Provisor Island" }
NAMES.JKyushu = { "Miyakonojo", "Kirishima Foothills", "Shibushi", "Ariake Bay", "Kanoya", "Kushikino" }
NAMES.JNagasaki = { "Michino-o", "Togitsu", "Nishiyama", "Kazagashira", "Mogi Road", "Isahaya Road" }
NAMES.JHiroshima = { "Kaita", "Mitaki", "Gion", "Ninoshima", "Kusatsu", "Saijo Road" }
NAMES.JTokyo = { "Yokohama Road", "Kawasaki", "Chiba Road", "Omiya Road", "Haneda", "Edogawa" }
NAMES.JIwoJima = { "Hill 362B", "Hill Peter", "Mount Suribachi", "Quarry", "Red Beach", "Yellow Beach" }
NAMES.JLeyte = { "Breakneck Ridge", "Kilay Ridge", "Ormoc Road", "Jaro", "Carigara", "Limon" }
NAMES.JPeleliu = { "Walt Ridge", "Boyd Ridge", "Death Valley", "Purple Beach", "Scarlet Beach", "Ngesebus Causeway" }
local XN = 240
local ZN = -290
local OX = 160
local OZ = -200
local CAMP_Z = 104

local function ctxFor(id)
	local def = Defs.Get(id)
	local A = workspace.Areas:FindFirstChild(id)
	local ctx = { Id = id, Def = def, O = def.Origin, F = A, Theme = B.THEMES[def.Theme] or B.THEMES.City, ZoneList = {}, Seed = #id * 7919 + 31 }
	for _, n in { "Ground", "Buildings", "Barricades", "Props", "FirePoints", "Zones", "TankNoGo", "TankWalls", "Boundary" } do
		local f = A:FindFirstChild(n)
		if not f then f = Instance.new("Folder"); f.Name = n; f.Parent = A end
		ctx[n] = f
	end
	ctx.Rng = Random.new(ctx.Seed)
	return ctx, A, def
end
local function L(ctx, p) return p - ctx.O end

local function groundLook(A)
	local best, area = nil, 0
	for _, g in A.Ground:GetChildren() do
		if g:IsA("BasePart") and g.Size.Y >= 1 and g.Size.X * g.Size.Z > area and g.Position.Y + g.Size.Y / 2 > 3.5 then best, area = g, g.Size.X * g.Size.Z end
	end
	return best and best.Color or Color3.fromRGB(110, 120, 80), best and best.Material or Enum.Material.Grass
end

local function planFor(id)
	if id == "Leningrad" then
		return { North = false, ZTop = -121, OZ = -121, Zones = { { -206, 40 }, { 206, 40 }, { -206, -96 }, { 206, -96 } }, River = { z = -75 } }
	end
	return { North = true, ZTop = ZN, OZ = OZ, Zones = { { -206, 36 }, { 206, 36 }, { -206, -128 }, { 206, -128 }, { -112, -254 }, { 112, -254 } } }
end

local function segDist(p, a, b)
	local ab = b - a
	local t = math.clamp((p - a):Dot(ab) / ab:Dot(ab), 0, 1)
	return (p - (a + ab * t)).Magnitude
end

function X.Expand(id, force)
	local ctx, A, def = ctxFor(id)
	if not A then return id .. ": no area" end
	if A:GetAttribute("Expanded2") and not force then return id .. ": already expanded (ring 2)" end
	if (A:GetAttribute("FieldXN") or 0) ~= OX then return id .. ": unexpected field size " .. tostring(A:GetAttribute("FieldXN")) end
	local plan = planFor(id)
	local O = ctx.O
	local r = ctx.Rng
	local th = def.Theme
	local gCol, gMat = groundLook(A)
	local zTop = plan.ZTop

	-- 1. clear the old edge: boundary walls / backdrop that now sit inside (or right on) the bigger field
	local oz = plan.OZ
	local removed = 0
	for _, b in A.Boundary:GetDescendants() do
		if b:IsA("BasePart") then
			local p = L(ctx, b.Position)
			local campSide = p.Z > CAMP_Z - 2 and math.abs(p.X) < OX - 50
			local inGrowth = plan.North or math.abs(p.X) > OX - 70
			if not campSide and inGrowth and math.abs(p.X) < XN + 80 and p.Z > zTop - 80 and p.Z < CAMP_Z + 6 then b:Destroy(); removed += 1 end
		end
	end
	for _, m in A.Boundary:GetDescendants() do if m:IsA("Model") and #m:GetDescendants() == 0 then m:Destroy() end end

	-- 2. ground: flanks (and north), a hair lower than the ground already there so seams never z-fight
	local function slab(name, x1, x2, z1, z2)
		return B.Part(ctx, "Ground", name, Vector3.new(x2 - x1, 4, z2 - z1), B.CF(ctx, (x1 + x2) / 2, GY - 2.04, (z1 + z2) / 2), gCol, gMat)
	end
	local zBot = CAMP_Z + 6
	if not plan.River then
		slab("Expansion2", -XN - 8, -OX - 6, zTop - 8, zBot)
		slab("Expansion2", OX + 6, XN + 8, zTop - 8, zBot)
	end
	if plan.North then slab("Expansion2", -OX - 6, OX + 6, zTop - 8, oz - 6) end
	if plan.River then
		local rz = plan.River.z
		for _, s in { -1, 1 } do
			local x1, x2 = (s < 0) and (-XN - 8) or (OX + 6), (s < 0) and (-OX - 6) or (XN + 8)
			local cx, w = (x1 + x2) / 2, x2 - x1
			B.Part(ctx, "Ground", "Riverbed", Vector3.new(w, 1, 19), B.CF(ctx, cx, 0.5, rz), Color3.fromRGB(70, 62, 52), Enum.Material.Mud)
			local ice = B.Part(ctx, "Ground", "RiverIce", Vector3.new(w, 0.5, 18), B.CF(ctx, cx, 1.25, rz), Color3.fromRGB(196, 214, 226), Enum.Material.Ice)
			ice.Transparency = 0.1
			slab("Expansion2", x1, x2, zTop - 8, rz - 9.5)
			slab("Expansion2", x1, x2, rz + 9.5, zBot)
			local bx = s * 206
			B.Part(ctx, "Ground", "BridgeDeck", Vector3.new(14, 0.6, 24), B.CF(ctx, bx, GY - 0.3, rz), Color3.fromRGB(120, 116, 110), Enum.Material.Concrete)
			for _, dx in { -7.2, 7.2 } do B.Part(ctx, "Barricades", "Parapet", Vector3.new(0.6, 1.4, 24), B.CF(ctx, bx + dx, GY + 0.7, rz), Color3.fromRGB(110, 106, 100), Enum.Material.Concrete) end
			for _, dz in { -6, 6 } do B.Part(ctx, "Ground", "Pier", Vector3.new(10, 3, 2), B.CF(ctx, bx, 1.5, rz + dz), Color3.fromRGB(100, 96, 90), Enum.Material.Concrete) end
		end
	end

	-- 3. roads: an outer ring through the new ground, tied into the ring built last time (x = ±134)
	local roads = {}
	local function road(a, b, w) table.insert(roads, { a, b, w }); B.Road(ctx, a, b, w, { Name = "Road" }) end
	for _, s in { -1, 1 } do
		road(Vector2.new(s * 206, 96), Vector2.new(s * 206, zTop + 16), 12)
		road(Vector2.new(s * 140, plan.Zones[1][2]), Vector2.new(s * 212, plan.Zones[1][2]), 11)
		road(Vector2.new(s * 140, plan.Zones[3][2]), Vector2.new(s * 212, plan.Zones[3][2]), 10)
		if plan.North then road(Vector2.new(s * 134, oz + 16), Vector2.new(s * 134, zTop + 30), 11) end
	end
	if plan.North then
		road(Vector2.new(-206, zTop + 30), Vector2.new(206, zTop + 30), 12)
		road(Vector2.new(0, oz + 30), Vector2.new(0, zTop + 30), 14)
	end
	local flags = {}
	for _, z in plan.Zones do table.insert(flags, Vector2.new(z[1], z[2])) end
	local function inRing(p)
		if math.abs(p.X) > XN - 4 or p.Y < zTop + 6 or p.Y > CAMP_Z - 8 then return false end
		if math.abs(p.X) > OX + 8 then return true end
		return plan.North and p.Y < oz - 4
	end
	local function clearOf(p, pad)
		if not inRing(p) then return false end
		for _, rd in roads do if segDist(p, rd[1], rd[2]) < rd[3] / 2 + pad then return false end end
		for _, f in flags do if (p - f).Magnitude < 14 + pad then return false end end
		if plan.River and math.abs(p.Y - plan.River.z) < 12 + pad then return false end
		return true
	end

	-- 4. themed fill: Architect buildings that belong on this front, plus the front's own cover and growth
	local buildingsBefore = {}
	for _, b in A.Buildings:GetChildren() do buildingsBefore[b] = true end
	local kinds = Arch.KindsFor(id)
	local landmarks = {}
	local ONEOFF = { Chapel = 1, WoodChurch = 1, Windmill = 1, WaterTower = 1, Koubba = 1, RomanRuin = 1, RadioShack = 1 }
	local function house(p, sx, sz, yaw)
		local kind = Arch.Pick(kinds, sx, sz, r)
		for _ = 1, 8 do
			if (landmarks[kind] or 0) < 2 or not ONEOFF[kind] then break end
			kind = Arch.Pick(kinds, sx, sz, r)
		end
		landmarks[kind] = (landmarks[kind] or 0) + 1
		local m = Arch.Build(kind, B.CF(ctx, p.X, GY, p.Y, yaw), sx, sz, r)
		m.Name = kind .. "_R2_" .. #A.Buildings:GetChildren()
		m.Parent = ctx.Buildings
		return m
	end
	local function lots(step, pad, fn)
		for x = -XN + 4, XN - 4, step do
			for z = zTop + 8, CAMP_Z - 10, step do
				local p = Vector2.new(x + r:NextNumber(-step * 0.25, step * 0.25), z + r:NextNumber(-step * 0.25, step * 0.25))
				if clearOf(p, pad) then fn(p) end
			end
		end
	end
	local function cover(p, toward)
		local face = toward or Vector2.new(p.X * 0.6, p.Y + 60)
		B.Foxhole(ctx, p.X, p.Y, face.X, face.Y)
	end
	local snowy = th == "Snow" or th == "SnowTown" or th == "Forest"
	local function yaw90() return r:NextInteger(0, 3) * 90 end
	if th == "City" or th == "SnowTown" or th == "Ruins" or id == "Leningrad" then
		lots(22, 8, function(p)
			local roll = r:NextNumber()
			if roll < 0.55 then house(p, r:NextInteger(11, 17), r:NextInteger(10, 14), r:NextInteger(0, 1) * 90)
			elseif roll < 0.7 then cover(p)
			elseif roll < 0.78 then B.Sandbags(ctx, p.X, p.Y, 6, r:NextInteger(0, 1) * 90); B.FirePoint(ctx, p.X, p.Y - 1.6, p.X, p.Y + 50, "Barricade")
			elseif roll < 0.86 then B.Hedgehog(ctx, p.X, p.Y, r:NextInteger(0, 90))
			elseif roll < 0.92 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.5, 3))
			elseif snowy then B.Tree(ctx, p.X, p.Y, "SnowPine", 0.8) end
		end)
	elseif th == "Snow" then
		lots(18, 7, function(p)
			local roll = r:NextNumber()
			if roll < 0.2 then house(p, r:NextInteger(8, 12), r:NextInteger(7, 10), yaw90())
			elseif roll < 0.6 then for k = 1, 3 do B.Tree(ctx, p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), r:NextNumber() < 0.5 and "Birch" or "SnowPine", 0.8 + r:NextNumber() * 0.4) end
			elseif roll < 0.74 then cover(p) end
		end)
	elseif th == "Desert" then
		lots(18, 7, function(p)
			local roll = r:NextNumber()
			if roll < 0.16 then house(p, r:NextInteger(8, 12), r:NextInteger(8, 12), yaw90())
			elseif roll < 0.42 then
				local m = Instance.new("Model"); m.Name = "Rocks"
				for k = 1, 3 do B.Part(ctx, m, "Rock", Vector3.new(r:NextNumber(4, 9), r:NextNumber(3, 7), r:NextNumber(4, 9)), B.CF(ctx, p.X + r:NextNumber(-4, 4), 5, p.Y + r:NextNumber(-4, 4), r:NextNumber(0, 360)) * CFrame.Angles(r:NextNumber(-0.3, 0.3), 0, r:NextNumber(-0.3, 0.3)), Color3.fromRGB(176, 146, 106), Enum.Material.Sandstone) end
				m.Parent = ctx.Buildings
			elseif roll < 0.56 then cover(p)
			elseif roll < 0.62 then B.Tree(ctx, p.X, p.Y, "Palm", 0.8) end
		end)
	elseif th == "Steppe" then
		lots(24, 6, function(p)
			local roll = r:NextNumber()
			if roll < 0.35 then B.Patch(ctx, p.X, p.Y, r:NextNumber(14, 22), r:NextNumber(14, 22), Color3.fromRGB(200, 176, 92), Enum.Material.Grass)
			elseif roll < 0.5 then house(p, r:NextInteger(8, 12), r:NextInteger(7, 10), yaw90())
			elseif roll < 0.62 then for k = 1, 4 do B.Tree(ctx, p.X + k * 4 - 8, p.Y + r:NextNumber(-2, 2), "Broadleaf", 0.8) end
			elseif roll < 0.75 then cover(p) end
		end)
		for x = -XN + 6, XN - 6, 9 do
			if clearOf(Vector2.new(x, -230), 2) then B.Sandbags(ctx, x, -230, 7, 0, 1.2); B.FirePoint(ctx, x, -231.6, x, -170, "Barricade") end
		end
	elseif id == "JLeyte" then
		-- the Leyte Valley's edges: paddies, coconut groves, barrios of nipa huts, jungle, foxhole lines
		local function leafTree(x, z, sc) local t = B.Tree(ctx, x, z, "Broadleaf", sc); t.Name = "LeafTree" end
		lots(15, 5, function(p)
			local roll = r:NextNumber()
			if roll < 0.2 then
				B.Patch(ctx, p.X, p.Y, r:NextInteger(12, 16), r:NextInteger(11, 14), Color3.fromRGB(92, 82, 58), Enum.Material.Mud)
				local w = B.Part(ctx, "Props", "PaddyWater", Vector3.new(10, 0.04, 9), B.CF(ctx, p.X, 4.18, p.Y), Color3.fromRGB(104, 120, 98), Enum.Material.Glass)
				w.Transparency = 0.3; w.Reflectance = 0.12; w.CanCollide = false; w.CanQuery = false
			elseif roll < 0.36 then for gx = -1, 1 do for gz = -1, 1 do if r:NextNumber() < 0.75 then B.Tree(ctx, p.X + gx * 4.5, p.Y + gz * 4.5, "Palm", 0.85 + r:NextNumber() * 0.25) end end end
			elseif roll < 0.56 then for k = 1, 4 do leafTree(p.X + r:NextNumber(-6, 6), p.Y + r:NextNumber(-6, 6), 0.75 + r:NextNumber() * 0.4) end
			elseif roll < 0.62 then house(p, r:NextInteger(6, 8), r:NextInteger(5, 7), yaw90())
			elseif roll < 0.7 then cover(p)
			elseif roll < 0.74 then B.Logs(ctx, p.X, p.Y, 7, r:NextInteger(0, 90)); B.FirePoint(ctx, p.X, p.Y - 1.4, p.X, p.Y + 50, "Barricade") end
		end)
	elseif id == "JIwoJima" then
		-- the rest of the plateau: black ash, basalt boulders, shell holes, burnt scrub, blockhouses
		lots(15, 5, function(p)
			local roll = r:NextNumber()
			if roll < 0.22 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.8, 3.6))
			elseif roll < 0.38 then
				local m = Instance.new("Model"); m.Name = "BasaltOutcrop"
				for k = 1, r:NextInteger(2, 3) do
					local sz = Vector3.new(r:NextNumber(3, 8), r:NextNumber(2.5, 6), r:NextNumber(3, 7))
					B.Part(ctx, m, "Rock", sz, B.CF(ctx, p.X + k * 4.6 - 7, 4 + sz.Y / 2 - 0.5, p.Y + r:NextNumber(-2.5, 2.5), r:NextNumber(0, 360)) * CFrame.Angles(r:NextNumber(-0.25, 0.25), 0, r:NextNumber(-0.25, 0.25)), Color3.fromRGB(52, 50, 50):Lerp(Color3.fromRGB(88, 80, 72), r:NextNumber()), Enum.Material.Basalt)
				end
				m.Parent = ctx.Buildings
			elseif roll < 0.48 then B.Patch(ctx, p.X, p.Y, r:NextNumber(8, 14), r:NextNumber(6, 12), Color3.fromRGB(88, 84, 62), Enum.Material.Grass, r:NextNumber(0, 60))
			elseif roll < 0.53 then local t = B.Tree(ctx, p.X, p.Y, "Dead", 0.5 + r:NextNumber() * 0.3); t.Name = "BareTree"
			elseif roll < 0.62 then cover(p)
			elseif roll < 0.66 then
				B.Building(ctx, p.X, p.Y, 8, 7, 0, "Bunker", { Name = "Blockhouse_" .. math.floor(p.X) .. "_" .. math.floor(p.Y), Color = Color3.fromRGB(128, 124, 116) })
				B.FirePoint(ctx, p.X, p.Y + 3.9, p.X, p.Y + 60, "Bunker")
			end
		end)
	elseif id == "JKyushu" then
		-- the Miyazaki plain: harvested paddies, farms with their storehouses, black pines and bamboo, foxholes
		lots(15, 5, function(p)
			local roll = r:NextNumber()
			if roll < 0.26 then B.Patch(ctx, p.X, p.Y, r:NextInteger(12, 16), r:NextInteger(11, 14), Color3.fromRGB(160, 142, 92), Enum.Material.Grass)
			elseif roll < 0.38 then house(p, r:NextInteger(9, 12), r:NextInteger(7, 9), yaw90())
			elseif roll < 0.52 then for k = 1, 3 do B.Tree(ctx, p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), "Pine", 0.8 + r:NextNumber() * 0.35) end
			elseif roll < 0.58 then for k = 1, 2 do local t = B.Tree(ctx, p.X + r:NextNumber(-5, 5), p.Y + r:NextNumber(-5, 5), "Broadleaf", 0.8); t.Name = "LeafTree" end
			elseif roll < 0.67 then cover(p)
			elseif roll < 0.7 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.6, 3)) end
		end)
	elseif id == "JPeleliu" then
		-- Peleliu off the airfield: crushed-coral ground under shredded scrub, crownless palms and bare splintered
		-- trunks, grey coral outcrops, shell holes, Marine foxholes, and the odd captured Japanese pillbox
		local function outcrop(p)
			local m = Instance.new("Model"); m.Name = "CoralOutcrop"
			local n = r:NextInteger(2, 3)
			for k = 1, n do
				local sz = Vector3.new(r:NextNumber(3, 7), r:NextNumber(2.5, 6), r:NextNumber(3, 6))
				B.Part(ctx, m, "Rock", sz, B.CF(ctx, p.X + (k - n / 2) * 4.2, 4 + sz.Y / 2 - 0.6, p.Y + r:NextNumber(-2, 2), r:NextNumber(0, 360)) * CFrame.Angles(r:NextNumber(-0.2, 0.2), 0, r:NextNumber(-0.2, 0.2)), Color3.fromRGB(168, 164, 150):Lerp(Color3.fromRGB(120, 116, 104), r:NextNumber()), Enum.Material.Limestone)
			end
			m.Parent = ctx.Buildings
		end
		lots(14, 5, function(p)
			local roll = r:NextNumber()
			if roll < 0.22 then B.Patch(ctx, p.X, p.Y, r:NextNumber(10, 18), r:NextNumber(8, 15), r:NextNumber() < 0.5 and Color3.fromRGB(104, 112, 72) or Color3.fromRGB(128, 124, 82), Enum.Material.Grass, r:NextNumber(0, 60))
			elseif roll < 0.44 then
				for k = 1, 2 do
					local dead = r:NextNumber() < 0.45
					local t = B.Tree(ctx, p.X + r:NextNumber(-4, 4), p.Y + r:NextNumber(-4, 4), dead and "Dead" or "Palm", 0.6 + r:NextNumber() * 0.35)
					if dead then t.Name = "BareTree" end
				end
			elseif roll < 0.52 then outcrop(p)
			elseif roll < 0.6 then cover(p)
			elseif roll < 0.68 then B.Crater(ctx, p.X, p.Y, r:NextNumber(1.6, 3.2))
			elseif roll < 0.7 then
				B.Building(ctx, p.X, p.Y, 7, 6, 0, "Bunker", { Name = "Pillbox_" .. math.floor(p.X) .. "_" .. math.floor(p.Y) })
				B.FirePoint(ctx, p.X, p.Y + 3.4, p.X, p.Y + 60, "Bunker")
			end
		end)
	elseif th == "Beach" and (id == "Pacific" or id == "Okinawa" or id == "NewGuinea" or id == "JSaipan") then
		lots(12, 4, function(p)
			local roll = r:NextNumber()
			if roll < 0.42 then B.Tree(ctx, p.X, p.Y, "Palm", 0.8 + r:NextNumber() * 0.4)
			elseif roll < 0.58 then B.Tree(ctx, p.X, p.Y, "Broadleaf", 0.8 + r:NextNumber() * 0.3)
			elseif roll < 0.63 then house(p, r:NextInteger(7, 10), r:NextInteger(6, 9), yaw90())
			elseif roll < 0.69 then B.Logs(ctx, p.X, p.Y, 7, r:NextInteger(0, 90)); B.FirePoint(ctx, p.X, p.Y - 1.4, p.X, p.Y + 50, "Barricade")
			elseif roll < 0.75 then cover(p) end
		end)
	elseif th == "Beach" then
		lots(22, 8, function(p)
			local roll = r:NextNumber()
			if roll < 0.32 then house(p, r:NextInteger(10, 14), r:NextInteger(8, 11), r:NextInteger(0, 1) * 90)
			elseif roll < 0.58 then B.Hedge(ctx, Vector2.new(p.X - 8, p.Y), Vector2.new(p.X + 8, p.Y))
			elseif roll < 0.7 then cover(p)
			elseif roll < 0.76 then B.Building(ctx, p.X, p.Y, 8, 7, 0, "Bunker"); B.FirePoint(ctx, p.X, p.Y + 3.8, p.X, p.Y + 60, "Bunker") end
		end)
	elseif th == "Bocage" then
		lots(26, 8, function(p)
			local roll = r:NextNumber()
			if roll < 0.55 then
				B.Hedge(ctx, Vector2.new(p.X - 11, p.Y - 9), Vector2.new(p.X + 4, p.Y - 9))
				B.Hedge(ctx, Vector2.new(p.X - 11, p.Y - 9), Vector2.new(p.X - 11, p.Y + 4))
				if r:NextNumber() < 0.5 then cover(Vector2.new(p.X - 4, p.Y - 7)) end
			elseif roll < 0.72 then house(p, r:NextInteger(10, 14), r:NextInteger(8, 11), r:NextInteger(0, 1) * 90)
			elseif roll < 0.85 then for k = 1, 4 do B.Tree(ctx, p.X + (k % 2) * 6 - 3, p.Y + math.floor(k / 3) * 6 - 3, "Broadleaf", 0.7) end end
		end)
	elseif th == "Forest" then
		lots(9, 4, function(p)
			local roll = r:NextNumber()
			if roll < 0.6 then B.Tree(ctx, p.X, p.Y, "SnowPine", 0.8 + r:NextNumber() * 0.5)
			elseif roll < 0.66 then cover(p)
			elseif roll < 0.69 then B.Logs(ctx, p.X, p.Y, 7, r:NextInteger(0, 90)); B.FirePoint(ctx, p.X, p.Y - 1.4, p.X, p.Y + 50, "Barricade")
			elseif roll < 0.7 then house(p, r:NextInteger(9, 12), r:NextInteger(8, 10), yaw90()) end
		end)
	end
	for _, z in plan.Zones do
		for k = 1, 3 do
			local a = (k / 3) * math.pi * 2 + r:NextNumber(-0.4, 0.4)
			local p = Vector2.new(z[1] + math.cos(a) * 15, z[2] + math.sin(a) * 15)
			if inRing(p) then cover(p, Vector2.new(z[1] * 0.6, z[2] + 60)) end
		end
	end

	-- 5. new boundary: berms at the new edge (gate gap), outer backdrop
	local edge = gCol:Lerp(Color3.new(0, 0, 0), 0.25)
	local function berm(x, z, sx, sz) B.Part(ctx, "Boundary", "Berm", Vector3.new(sx, 8, sz), B.CF(ctx, x, GY + 2, z), edge, gMat) end
	local zSpan = CAMP_Z + 10 - (zTop - 8)
	local zMid = (CAMP_Z + 10 + zTop - 8) / 2
	local gateOnSide = id == "Leningrad"
	if gateOnSide then
		local gz = L(ctx, A.ExitGate:GetPivot().Position).Z
		berm(-XN - 6, zMid, 6, zSpan)
		berm(XN + 6, (gz - 11 + zTop - 8) / 2, 6, (gz - 11) - (zTop - 8))
		berm(XN + 6, (gz + 11 + CAMP_Z + 10) / 2, 6, (CAMP_Z + 10) - (gz + 11))
		berm(0, zTop - 6, 2 * XN + 18, 6)
	else
		berm(-XN - 6, zMid, 6, zSpan)
		berm(XN + 6, zMid, 6, zSpan)
		berm((-XN - 9 - 11) / 2, zTop - 6, XN - 2, 6)
		berm((XN + 9 + 11) / 2, zTop - 6, XN - 2, 6)
	end
	berm(-(XN + OX + 6) / 2 - 2, CAMP_Z + 8, XN - OX + 6, 6)
	berm((XN + OX + 6) / 2 + 2, CAMP_Z + 8, XN - OX + 6, 6)
	local sil = Color3.fromRGB(96, 104, 118)
	for _, b in A.Boundary:GetChildren() do if b:IsA("BasePart") and b.Name == "Silhouette" then sil = b.Color break end end
	if snowy then sil = Color3.fromRGB(150, 160, 172) elseif th == "Desert" then sil = Color3.fromRGB(180, 150, 110) end
	local rs = Random.new(ctx.Seed + 11)
	for k = 1, 30 do
		local a = k / 30 * math.pi * 2
		local d = 1 + rs:NextNumber() * 0.12
		local x, z = math.cos(a) * (XN + 60) * d, math.sin(a) * (math.abs(zTop) + 60) * d - 20
		if z > CAMP_Z + 30 and math.abs(x) < XN then z = CAMP_Z + 150 end
		if math.abs(x) < XN + 30 and z < CAMP_Z + 30 and z > zTop - 40 then z = zTop - 40 - rs:NextNumber() * 30 end
		local h = 18 + rs:NextNumber() * 28
		B.Part(ctx, "Boundary", "Silhouette", Vector3.new(44 + rs:NextNumber() * 40, h, 28 + rs:NextNumber() * 24), B.CF(ctx, x, GY + h / 2 - 1, z, rs:NextNumber() * 90), sil, Enum.Material.Concrete)
	end

	-- 6. the exit gate moves out to the new edge
	local gate = A:FindFirstChild("ExitGate")
	if gate then
		local gp = L(ctx, gate:GetPivot().Position)
		if gateOnSide then gate:PivotTo(gate:GetPivot() + Vector3.new(XN + 6 - gp.X, 0, 0))
		else gate:PivotTo(gate:GetPivot() + Vector3.new(0, 0, (zTop - 6) - gp.Z)) end
	end

	local maps = game.ReplicatedStorage.Squads.Maps
	local mod = maps:FindFirstChild(id)
	local old = require(mod:Clone())
	local names = NAMES[id] or {}
	local zones = table.clone(old.Zones)
	local firstNew = #zones + 1
	for k, z in plan.Zones do
		-- An entry is a name, or { id = ..., name = ... } where a zone was renamed after the bake (ids never change).
		local e = names[k]
		local nm = (type(e) == "table" and e.name) or e or ("Sector " .. (#zones + 1))
		local zid = (type(e) == "table" and e.id) or (nm:gsub("[^%w]", ""))
		table.insert(zones, { id = zid, name = nm, x = O.X + z[1], y = GY + 0.1, z = O.Z + z[2], home = false, troops = (k >= 3) and 4 or 3 })
	end
	for i = firstNew, #zones do
		local zd = zones[i]
		local m = Instance.new("Model"); m.Name = "Zone_" .. i
		m:SetAttribute("Index", i); m:SetAttribute("Id", zd.id); m:SetAttribute("DisplayName", zd.name)
		m:SetAttribute("Home", false); m:SetAttribute("Owner", "Axis"); m:SetAttribute("Capture", 0)
		local base = Vector3.new(zd.x, GY, zd.z)
		local anchor = B.Part(ctx, m, "Anchor", Vector3.new(1, 1, 1), CFrame.new(base)); anchor.Transparency = 1; anchor.CanCollide = false; anchor.CanQuery = false
		local RED = Color3.fromRGB(176, 42, 36)
		local pole = B.Part(ctx, m, "Pole", Vector3.new(10, 0.3, 0.3), CFrame.new(base + Vector3.new(0, 5, 0)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 70, 50), Enum.Material.Wood, Enum.PartType.Cylinder)
		local flag = B.Part(ctx, m, "Flag", Vector3.new(3.2, 2, 0.08), CFrame.new(base + Vector3.new(1.75, 8.8, 0)), RED, Enum.Material.Fabric)
		local foot = B.Part(ctx, m, "Foot", Vector3.new(0.2, 6, 6), CFrame.new(base + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.rad(90)), RED, Enum.Material.Neon, Enum.PartType.Cylinder)
		foot.Transparency = 0.55
		for _, q in { pole, flag, foot } do q.CanCollide = false; q.CanQuery = false end
		local bb = Instance.new("BillboardGui"); bb.Name = "Label"; bb.Size = UDim2.fromOffset(180, 40); bb.StudsOffset = Vector3.new(0, 11.5, 0)
		bb.MaxDistance = 220; bb.Parent = anchor
		local t = Instance.new("TextLabel"); t.Name = "Text"; t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Font = Enum.Font.GothamBold
		t.TextScaled = true; t.TextColor3 = Color3.fromRGB(240, 235, 220); t.TextStrokeTransparency = 0.4; t.Text = zd.name; t.Parent = bb
		m.PrimaryPart = anchor
		m.Parent = ctx.Zones
	end
	local CH = old.CH
	local CELL = old.CELL
	local X0 = O.X - (XN + 8)
	local Z0 = O.Z + zTop - 8
	local oldZ1 = old.Z0 + old.ROWS * CELL
	local Z1 = math.max(oldZ1, O.Z + CAMP_Z + 6)
	local COLS = math.ceil((2 * (XN + 8)) / CELL)
	local ROWS = math.ceil((Z1 - Z0) / CELL)
	local grid = {}
	for rr = 1, ROWS do
		local row = {}
		for c = 1, COLS do
			local x = X0 + (c - 0.5) * CELL
			local z = Z0 + (rr - 0.5) * CELL
			local v = "."
			local oc = math.floor((x - old.X0) / CELL) + 1
			local orr = math.floor((z - old.Z0) / CELL) + 1
			local inOld = oc >= 1 and oc <= old.COLS and orr >= 1 and orr <= old.ROWS
			if inOld then v = old.Grid[orr]:sub(oc, oc) end
			local lx, lz = x - O.X, z - O.Z
			local inField = math.abs(lx) < XN + 4 and lz > zTop - 4 and lz < CAMP_Z - 2
			if v == "." and inField and (not inOld or math.abs(lx) > OX + 1 or lz < plan.OZ - 2) and not (plan.River and math.abs(lz - plan.River.z) < 9 and math.abs(lx) > OX and math.abs(math.abs(lx) - 206) > 7) then
				local best, bd
				for i = firstNew, #zones do
					local d = (x - zones[i].x) ^ 2 + (z - zones[i].z) ^ 2
					if not bd or d < bd then best, bd = i, d end
				end
				v = CH:sub(best, best)
			end
			row[c] = v
		end
		grid[rr] = table.concat(row)
	end
	local idx = {}; for i = 1, #CH do idx[CH:sub(i, i)] = i end
	local seen, adj = {}, {}
	for rr = 1, ROWS do for c = 1, COLS do
		local a = idx[grid[rr]:sub(c, c)]
		if a then
			for _, d in { { 0, 1 }, { 1, 0 } } do
				local b = grid[rr + d[1]] and idx[grid[rr + d[1]]:sub(c + d[2], c + d[2])]
				if b and b ~= a then
					local k = math.min(a, b) .. "," .. math.max(a, b)
					if not seen[k] then seen[k] = true; table.insert(adj, "{" .. math.min(a, b) .. "," .. math.max(a, b) .. "}") end
				end
			end
		end
	end end
	local Ls = { "-- " .. def.Name .. " map data (baked by AreaBuilder, grown by AreaExpand + AreaExpand2). Grid cell = " .. CELL .. " studs; char index into CH = zone index; '.' = off-map.", "return {" }
	table.insert(Ls, string.format('CH = "%s",', CH))
	table.insert(Ls, string.format("CELL = %d, X0 = %d, Z0 = %d, COLS = %d, ROWS = %d,", CELL, X0, Z0, COLS, ROWS))
	table.insert(Ls, "Grid = {")
	for rr, row in grid do table.insert(Ls, '\t"' .. row .. '"' .. (rr < ROWS and "," or "")) end
	table.insert(Ls, "},\nZones = {")
	for i, zd in zones do
		local tr = zd.troops and (", troops = " .. zd.troops) or ""
		table.insert(Ls, string.format('\t{ id = "%s", name = "%s", x = %.1f, y = %.2f, z = %.1f, home = %s%s }%s', zd.id, zd.name, zd.x, zd.y or GY + 0.1, zd.z, tostring(zd.home), tr, i < #zones and "," or ""))
	end
	table.insert(Ls, "},")
	table.insert(Ls, "Adjacent = { " .. table.concat(adj, ", ") .. " },")
	table.insert(Ls, "Buildings = {")
	local blist = {}
	for _, b in old.Buildings or {} do table.insert(blist, string.format('\t{%.1f,%.1f,%.1f,%.1f,%.3f,"%s"}', b[1], b[2], b[3], b[4], b[5], b[6] or "")) end
	for _, b in A.Buildings:GetChildren() do
		if b:IsA("Model") and not buildingsBefore[b] then
			local cf, size = b:GetBoundingBox()
			local _, ry = cf:ToOrientation()
			table.insert(blist, string.format('\t{%.1f,%.1f,%.1f,%.1f,%.3f,"%s"}', cf.X, cf.Z, size.X, size.Z, ry, b.Name))
			local p = Instance.new("Part"); p.Name = "B_" .. b.Name; p.Anchored = true; p.CanCollide = false; p.CanQuery = true; p.CanTouch = false
			p.Transparency = 1; p.CFrame = CFrame.new(cf.Position.X, 6, cf.Position.Z) * cf.Rotation; p.Size = Vector3.new(size.X + 5, 12, size.Z + 5); p.CollisionGroup = "NoGoVolume"
			local pm = Instance.new("PathfindingModifier"); pm.Label = "TankNoGo"; pm.Parent = p
			p.Parent = ctx.TankNoGo
		end
	end
	table.insert(Ls, table.concat(blist, ",\n"))
	table.insert(Ls, "},\n}")
	mod.Source = table.concat(Ls, "\n")
	if plan.River then
		for _, s in { -1, 1 } do
			for _, half in { { OX + 6, 199 }, { 213, XN + 8 } } do
				local x1, x2 = half[1], half[2]
				local p = Instance.new("Part"); p.Name = "Water"; p.Anchored = true; p.CanCollide = false; p.CanQuery = true; p.CanTouch = false; p.Transparency = 1
				p.CFrame = B.CF(ctx, s * (x1 + x2) / 2, 2.5, plan.River.z); p.Size = Vector3.new(x2 - x1, 5, 19); p.CollisionGroup = "NoGoVolume"
				local pm = Instance.new("PathfindingModifier"); pm.Label = "TankRiver"; pm.Parent = p
				p.Parent = ctx.TankNoGo
			end
		end
	end
	A:SetAttribute("Expanded2", true)
	A:SetAttribute("FieldXN", XN); A:SetAttribute("FieldZN", zTop)
	local nb = 0; for _, b in A.Buildings:GetChildren() do if not buildingsBefore[b] then nb += 1 end end
	return string.format("%s: removed %d edge parts, +%d zones (%d total), +%d buildings, grid %dx%d", id, removed, #plan.Zones, #zones, nb, COLS, ROWS)
end
return X
