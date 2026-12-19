--[[
	Crew - the men inside every armoured vehicle, War Thunder style.
	Each vehicle carries its historical crew. They sit in seats, manned in this order of importance:
	  D  driver            - without him the tank can't move
	  G  gunner            - without him the main gun (and its coax) can't fire
	  C  commander         - without him the crew spots slower, and nobody rides head-out
	  L  loader            - without him the gunner loads for himself: the reload is much slower
	  S# sub-turret gunner - one per extra turret (T-28, T-35, M3 Lee, SMK, LVT...); unmanned, that turret is dead
	     (a pintle MG on the main turret is the commander's; the Char B1's hull 75 is the driver's)
	  R  radio operator / bow machine-gunner - without him the hull MG is silent
	  extra men beyond the seats are spares.
	A penetrating hit knocks out the men near where it went in (turret / hull front / hull). When a seat is lost,
	the least important man still standing climbs into it - that takes a few seconds, and his own seat is empty
	meanwhile and after. So a crew running short loses its least important jobs first: a multi-turreted tank stops
	manning its sub-turrets before it loses its driver or gunner. With fewer than two men left (or none) the
	vehicle is knocked out - and once more than half the crew are down, the survivors bail out (5 men: 3 down;
	4: 3; 6: 4). Allied tanks get a fresh crew back in base camp.
	Model attributes (for the HUD and the hatch commander): Crew, CrewMax, CrewMiss ("Gunner, Loader"), CrewC.
]]
local Crew = {}
-- historical crews
Crew.COUNT = {
	BT5 = 3, BT7 = 3, T26 = 3, T60 = 2, T28 = 6, T35 = 11, SMK = 7, T34_1940 = 4, T34 = 4, T34_1942 = 4, T34_1943 = 4, T3485 = 5,
	KV1 = 5, KV1Z = 5, KV2 = 6, KV85 = 4, IS2 = 4, ISU152 = 5, SU76M = 4, SU100Y = 6, MatildaII = 4, Valentine = 3, BM13 = 3,
	MatildaUK = 4, ValentineUK = 3, StuartUK = 4, ShermanUK = 5, Cromwell = 5, ChurchillVII = 5, Crocodile = 5, Firefly = 4, Comet = 5, TOGII = 8, BlackPrince = 5,
	PzII = 3, Pz38t = 4, PzIIIE = 5, PzIIIJ1 = 5, PzIIIL = 5, PzIIIM = 5, PzIIIN = 5, PzIV = 5, PzIVF2 = 5, PzIVG = 5, PzIVH = 5,
	PzIVJ = 5, Tiger = 5, TigerE = 5, TigerH = 5, TigerII = 5, Panther = 5, PantherA = 5, PantherG = 5, PantherSperber = 5,
	StuG = 4, StuGF = 4, StuGG = 4, StuH42 = 4, Sturmtiger = 5, Ferdinand = 6, Jagdpanther = 5, Jagdtiger = 6, JgPzIV = 4,
	PzIV70 = 4, Hetzer = 4, Marder2 = 4, Marder3 = 4, Marder3H = 4, Nashorn = 5, PzJgI = 3, Wespe = 5, Bison = 4, PW42 = 3,
	Maus = 6, PantherII = 5, TigerP = 5, Brummbar = 5, Hummel = 6, Pz35t = 4, Sdkfz222 = 3, KV220 = 6, T50 = 4, T3457 = 4, SU122 = 5, SU100 = 4,
	SU85M = 4, IS3 = 4, M6A1 = 6, T95 = 4, M8LAC = 4, NbFz = 6, PzIIIF = 5, M5A1 = 4, M4A2_76 = 5, Calliope = 5, HoNiII = 5, HaTo = 7,
	Puma = 4, TuranII = 5, ZrinyiII = 4, Sdkfz251_22 = 6,
	M2A4 = 4, M3Stuart = 4, M24 = 5, LVT = 6, M3Lee = 6, M4S = 5, M4A1 = 5, M4A2 = 5, M4A1_76W = 5, M4A3_76W = 5, M4A3E8 = 5,
	Jumbo = 5, Jumbo75 = 5, M10 = 5, M18 = 5, M36 = 5, M3GMC = 5, M7 = 7, M26 = 5, T26E4 = 5,
	SU152 = 5, StuIG33B = 5, M4A1DD = 5, PzIVC = 5, PzI = 2, T70 = 2, PzIIC = 3,
	ChiHa = 4, HaGo = 3, KeNi = 3, Type89 = 4, HoNi = 5, HoRo = 5,
	FT17 = 2, H39 = 2, R35 = 2, S35 = 3, CharB1 = 4,
}
Crew.DEFAULT = { Light = 3, Medium = 5, Heavy = 5, TD = 4, SPG = 4, Artillery = 5 }
Crew.SWAP = 5            -- seconds for a man to climb into another seat (longer with the commander gone)
local NAME = { D = "Driver", G = "Gunner", C = "Commander", L = "Loader", R = "Radio operator" }
local function roleName(r) return NAME[r] or (r:sub(1, 1) == "S" and "Turret gunner" or "Crewman") end
Crew.RoleName = roleName

-- which seat works secondary mount i of the spec
local function secSeat(sd, i)
	if sd.Kind == "HullGun" then return "D" end
	if sd.Kind == "MGTurret" and sd.OnTurret then return "C" end
	if sd.Kind == "MGTurret" then return "S" .. i end
	return nil
end
Crew.SecSeat = secSeat

function Crew.Init(u)
	local spec = u.Spec
	if not spec or spec.Static or spec.Soft then u.Crew = nil return end
	local n = Crew.COUNT[u.TankId or spec.Id or ""] or Crew.COUNT[(u.Model and u.Model:GetAttribute("TankId")) or ""] or Crew.DEFAULT[spec.Type or ""] or 4
	local seats = { "D", "G" }
	if n >= 3 then table.insert(seats, "C") end
	if n >= 4 then table.insert(seats, "L") end
	local secs = {}
	for i, sd in spec.Secondary or {} do
		local s = secSeat(sd, i)
		if s and s:sub(1, 1) == "S" then table.insert(seats, s) end
		secs[i] = s
	end
	if n > #seats then table.insert(seats, "R") end
	local c = { N = n, Seats = {}, Men = {}, Swaps = {}, SecSeat = secs, HasR = table.find(seats, "R") ~= nil }
	for i = 1, n do c.Men[i] = { Alive = true, Seat = seats[i] } end
	for i, r in seats do c.Seats[i] = { Role = r, Man = i <= n and i or nil } end
	u.Crew = c
	Crew.Publish(u)
end

local function seatOf(c, role) for _, s in c.Seats do if s.Role == role then return s end end end
-- is this job being done right now?
function Crew.Has(u, role)
	local c = u.Crew
	if not c then return true end
	if role == "R" and not c.HasR then return true end      -- no radio operator aboard: the hull MG is the driver's / commander's
	local s = seatOf(c, role)
	if not s then return role ~= "D" and role ~= "G" end
	return s.Man ~= nil
end
-- a secondary mount (spec index) is worked only while its seat is manned
function Crew.SecManned(u, i)
	local c = u.Crew
	if not c then return true end
	local s = c.SecSeat[i]
	if not s then return true end
	return Crew.Has(u, s)
end
-- the reload: the loader's seat (empty: the gunner loads for himself) and the breech (damaged: Modules)
local Modules = require(script.Parent.Modules)
function Crew.ReloadMul(u)
	local k = Modules.ReloadMul(u)
	local c = u.Crew
	if not c or not seatOf(c, "L") then return k end
	return (Crew.Has(u, "L") and 1 or 1.6) * k
end
function Crew.Alive(u)
	local c = u.Crew
	if not c then return 0, 0 end
	local a = 0
	for _, m in c.Men do if m.Alive then a += 1 end end
	return a, c.N
end
function Crew.Publish(u)
	local c, m = u.Crew, u.Model
	if not c or not m or not m.Parent then return end
	local a = Crew.Alive(u)
	local miss = {}
	for _, s in c.Seats do if not s.Man then table.insert(miss, roleName(s.Role)) end end
	m:SetAttribute("Crew", a); m:SetAttribute("CrewMax", c.N)
	m:SetAttribute("CrewMiss", #miss > 0 and table.concat(miss, ", ") or nil)
	m:SetAttribute("CrewC", Crew.Has(u, "C"))
end

-- refill empty seats: the least important man left (a spare first) climbs into the most important empty seat
local function plan(u, now)
	local c = u.Crew
	for i, s in c.Seats do
		if not s.Man and not s.Incoming then
			-- who can come: a spare, or the man in the lowest seat below this one
			local from
			for mi, m in c.Men do if m.Alive and m.Seat == nil and not m.Moving then from = mi break end end
			if not from then
				for j = #c.Seats, i + 1, -1 do
					local sj = c.Seats[j]
					if sj.Man and not c.Men[sj.Man].Moving then from = sj.Man; sj.Man = nil break end
				end
			end
			if not from then break end
			local m = c.Men[from]
			m.Seat = nil; m.Moving = true
			s.Incoming = from
			local t = Crew.SWAP * (Crew.Has(u, "C") and 1 or 1.4)
			table.insert(c.Swaps, { Man = from, Seat = i, At = now + t })
		end
	end
end

local ZONES = { Turret = { G = true, C = true, L = true }, HullFront = { D = true, R = true }, Driver = { D = true } }
-- a penetration: knock out up to `n` men near where it went in. zone: "Turret" / "HullFront" / "Driver" / "Hull",
-- or a list of the seats (roles) the fragments reached (Combat.Interior) - those men exactly
function Crew.Hit(u, zone, n, textAt, Battle)
	local c = u.Crew
	if not c or u.Destroyed or (u.Health or 1) <= 0 then return 0 end
	local now = os.clock()
	local pool = {}
	local roles = type(zone) == "table" and {} or nil
	if roles then for _, r in zone do roles[r] = true end end
	for _, s in c.Seats do
		local ok = roles and roles[s.Role] or (not roles and (zone == "Hull" or (ZONES[zone] and ZONES[zone][s.Role])))
		-- sub-turret gunners on a turret hit: the sub-turrets sit round the main one
		if zone == "Turret" and s.Role:sub(1, 1) == "S" then ok = true end
		if ok and s.Man then table.insert(pool, s) end
	end
	-- the hull side also catches spares and men changing seats
	if zone == "Hull" then for mi, m in c.Men do if m.Alive and m.Seat == nil then table.insert(pool, { Spare = mi }) end end end
	local hit = 0
	local names = {}
	for _ = 1, n do
		if #pool == 0 then break end
		local k = math.random(#pool)
		local s = table.remove(pool, k)
		local mi = s.Spare or s.Man
		local m = c.Men[mi]
		m.Alive = false; m.Seat = nil; m.Moving = false
		if not s.Spare then s.Man = nil; table.insert(names, roleName(s.Role)) else table.insert(names, "Crewman") end
		-- a man killed on his way to another seat never gets there
		for i = #c.Swaps, 1, -1 do
			local sw = c.Swaps[i]
			if sw.Man == mi then c.Seats[sw.Seat].Incoming = nil; table.remove(c.Swaps, i) end
		end
		hit += 1
	end
	if hit == 0 then return 0 end
	local alive = Crew.Alive(u)
	if Battle and textAt then
		Battle.Text(textAt, table.concat(names, ", ") .. " knocked out!  (crew " .. alive .. "/" .. c.N .. ")", Color3.fromRGB(255, 190, 110))
	end
	-- (with more than half of them down - a 5-man crew left with 2 - the survivors bail out: knocked out)
	if alive == 0 or (c.N >= 3 and alive < math.max(2, math.ceil(c.N / 2))) then
		u.CrewLost = true
		if Battle and textAt then Battle.Text(textAt + Vector3.new(0, 1.2, 0), "CREW KNOCKED OUT", Color3.fromRGB(255, 90, 70)) end
		Crew.Publish(u)
		return hit, true
	end
	plan(u, now)
	Crew.Publish(u)
	return hit, false
end

-- per frame: men reaching their new seats
function Crew.Step(u, now, Battle)
	local c = u.Crew
	if not c or #c.Swaps == 0 then return end
	local changed = false
	for i = #c.Swaps, 1, -1 do
		local sw = c.Swaps[i]
		if now >= sw.At then
			table.remove(c.Swaps, i)
			local m = c.Men[sw.Man]
			local s = c.Seats[sw.Seat]
			s.Incoming = nil
			if m.Alive then
				m.Moving = false; m.Seat = s.Role; s.Man = sw.Man
				changed = true
				if Battle and u.Pos and u.Side ~= "Axis" then
					Battle.Text(u.Pos + Vector3.new(0, 4.5, 0), string.format("%s #%s: %s replaced", u.Short or "Tank", tostring(u.Index or ""), roleName(s.Role)), Color3.fromRGB(200, 230, 255))
				end
			end
		end
	end
	if changed then plan(u, now); Crew.Publish(u) end
end
function Crew.Missing(u) local a, n = Crew.Alive(u); return u.Crew ~= nil and a < n end
function Crew.Refill(u)
	if not u.Crew then return end
	u.CrewLost = nil
	Crew.Init(u)
end
return Crew
