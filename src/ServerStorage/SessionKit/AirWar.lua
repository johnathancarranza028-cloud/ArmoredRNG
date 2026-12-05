--[[
	AirWar (session) - the enemy's aircraft over the battlefield, for the AA guns to find and shoot down.
	The aircraft fly the shared paths in ReplicatedStorage.Squads.Support (StrafePath / BombPath / CarpetPlane),
	so where the server thinks a plane is, is where the client draws it.
	  A.NewId()                -> a numeric string: seeds the path's random choices on both sides
	  A.Add{ Id, Pos = f(t), Total, HP, Name, Side }  -> the plane record (t = seconds since Add)
	  A.Active(side)           -> live planes on that side, each with .P (position now) and .V (velocity)
	  A.Hit(plane, dmg, how?)  -> true if that brought it down (the client gets PlaneHit / PlaneDown)
	Attack code checks plane.Dead / plane.DeadT: a plane shot down stops firing and never drops its bombs.
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local Feed = game.ReplicatedStorage.Squads:WaitForChild("SupplyFeed")
local A = {}
local list = {}
local n = 0
A.Names = { Ju87 = "Ju 87 Stuka", IL2 = "Il-2", P47 = "P-47", Ju88 = "Ju 88", He111 = "He 111", Ar234 = "Ar 234",
	Pe8 = "Pe-8", Pe2 = "Pe-2", G4M = "G4M Betty", G5N = "G5N Shinzan", G8N = "G8N Renzan", G10N = "G10N Fugaku", H8K = "H8K Emily", B17 = "B-17", B25 = "B-25", B29 = "B-29", PBY = "PBY Catalina", Fi156 = "Fi 156 Storch", R10 = "R-10",
	Bf109 = "Bf 109", Me262 = "Me 262", Fw190 = "Fw 190", Yak9 = "Yak-9", P40 = "P-40", P51 = "P-51 Mustang", A6M2 = "A6M Zero",
	F4F = "F4F Wildcat", F6F = "F6F Hellcat", F4U = "F4U Corsair", P38 = "P-38 Lightning", A6M2_21 = "A6M2 Zero", A6M3 = "A6M3 Zero",
	A6M5 = "A6M5 Zero", Ki43 = "Ki-43 Hayabusa", Ki61 = "Ki-61 Hien", Ki84 = "Ki-84 Hayate", J2M = "J2M Raiden", J7W1 = "J7W1 Shinden", I16 = "I-16",
	La5 = "La-5FN", Yak3 = "Yak-3", Fw190D = "Fw 190 D-9", D520 = "Dewoitine D.520",
	SpitfireVb = "Spitfire Mk Vb", Typhoon = "Typhoon Mk Ib", TempestV = "Tempest Mk V", Lancaster = "Lancaster B.I",
	HurricaneII = "Hurricane Mk IIB/Trop", Meteor = "Meteor F.3", Mosquito = "Mosquito FB.VI", Me163 = "Me 163 Komet",
	Bf110 = "Bf 110 G-2", Me410 = "Me 410 Hornisse", Ki45 = "Ki-45 Toryu", Ki102 = "Ki-102 Otsu" }
function A.NewId()
	n += 1
	return tostring(math.random(100, 999) * 1000 + n)
end
-- ---------------- the damage model ----------------
-- Every aircraft is a set of components, each with its share of the airframe's strength. A hit lands on one
-- of them (which one depends on the angle it's hit from) and does to it what that kind of damage did:
--   Engine: smoke, then it loses power (slower, can't climb), then it fails or catches fire
--   Fuel:   a leak (a white vapour trail); incendiary / HE rounds can set it alight; a fire that isn't
--           blown out burns through to the tank and blows it apart, or burns the wing off
--   LWing / RWing: shredded, then the spar goes and the wing folds off: the plane snap-rolls in
--   Tail:   the controls go, then the whole tail section breaks away: it tumbles in nose-first
--   Pilot:  he's hit; killed, the plane just flies on, slowly rolls over and dives in
local COMP = { Engine = 0.42, Fuel = 0.4, LWing = 0.5, RWing = 0.5, Tail = 0.38, Pilot = 0.3 }
local ASPECT = {
	-- where the rounds go from dead astern / from the side / head-on
	Tail  = { Tail = 0.3, Pilot = 0.12, Fuel = 0.16, Engine = 0.1, LWing = 0.16, RWing = 0.16 },
	Side  = { Tail = 0.12, Pilot = 0.1, Fuel = 0.18, Engine = 0.16, LWing = 0.22, RWing = 0.22 },
	Front = { Tail = 0.04, Pilot = 0.14, Fuel = 0.16, Engine = 0.34, LWing = 0.16, RWing = 0.16 },
}
-- how likely a hit in the tanks is to start a fire, by what hit it (incendiary .50s, HE cannon shells)
local FIRE = { mg = 0.05, hmg = 0.14, cannon = 0.32, heavy = 0.55, flak = 0.25 }
local function pick(t)
	local tot = 0
	for _, w in t do tot += w end
	local r = math.random() * tot
	for k, w in t do r -= w; if r <= 0 then return k end end
	return "Fuel"
end
local function stateOf(pl, c)
	local f = pl.Comp[c] / pl.CompMax[c]
	return f <= 0 and 2 or (f < 0.55 and 1 or 0)
end
local function tell(pl, c, what)
	Battle.Fx("SupportPlane", "PlaneDamage", pl.Id, c, what)
end
local down   -- (forward: the kill)
-- a fire in the tanks: it burns for a while; some are blown out by the slipstream (or the self-sealing tanks
-- work); the rest burn through - the tank goes up, or the wing burns off at the root
local function startFire(pl)
	if pl.OnFire or pl.Dead then return end
	pl.OnFire = true
	tell(pl, "Fuel", "Fire")
	task.delay(3 + math.random() * 7, function()
		if pl.Dead then return end
		if math.random() < (pl.Protected and 0.45 or 0.2) then
			pl.OnFire = false; tell(pl, "Fuel", "FireOut")
		else
			down(pl, math.random() < 0.55 and "Burst" or (math.random() < 0.5 and "LWing" or "RWing"))
		end
	end)
end
function A.Add(pl)
	pl.T0 = os.clock()
	pl.MaxHP = pl.HP or 100
	pl.HP = pl.MaxHP
	pl.Comp, pl.CompMax = {}, {}
	for c, f in COMP do pl.Comp[c] = pl.MaxHP * f; pl.CompMax[c] = pl.MaxHP * f end
	-- (armour plate and self-sealing tanks: the sturdy types shrug off more, and their fires go out)
	pl.Protected = (pl.MaxHP >= 180)
	pl.Side = pl.Side or "Axis"
	pl.Total = pl.Total or 20
	list[pl] = true
	-- (Pos / Total may be filled in right after Add: the record leaves the list once its flight is over)
	task.spawn(function()
		repeat task.wait(1) until os.clock() - pl.T0 > (pl.Total or 20) + 1
		list[pl] = nil
	end)
	return pl
end
function A.Where(pl, t)
	t = t or (os.clock() - pl.T0)
	return pl.Pos(t), (pl.Pos(t + 0.05) - pl.Pos(t - 0.05)) / 0.1
end
function A.Active(side)
	local out = {}
	local now = os.clock()
	for pl in list do
		if not pl.Dead and (side == nil or pl.Side == side) and pl.Pos then
			local t = now - pl.T0
			if t >= 0 and t <= pl.Total then
				pl.P, pl.V = A.Where(pl, t)
				table.insert(out, pl)
			end
		end
	end
	return out
end
-- opts: { Class = "mg"/"hmg"/"cannon"/"heavy"/"flak", Aspect = "Tail"/"Side"/"Front" }
function A.Hit(pl, dmg, how, opts)
	if pl.Dead then return false end
	opts = opts or {}
	-- (AA fire, which has no shooter the client draws: a scatter of shrapnel holes; a heavy shell, a big one too)
	if not opts.Class and not how then
		Battle.Fx("SupportPlane", "PlaneHoles", pl.Id, nil, math.clamp(math.floor(dmg / 6), 2, 7), dmg >= 30 and "cannon" or "flak")
	end
	if pl.Comp and not how then
		local cls = opts.Class or "flak"
		-- the rounds land on one component (most of the burst) and a little everywhere else
		local c = pick(ASPECT[opts.Aspect or "Side"])
		local armour = (c == "Pilot" and pl.Protected and (cls == "mg" or cls == "hmg")) and 0.35 or 1
		local before = stateOf(pl, c)
		pl.Comp[c] -= dmg * 0.8 * armour
		local after = stateOf(pl, c)
		if after ~= before then
			if c == "Engine" then
				if after == 1 then tell(pl, c, "Damaged"); pl.EngineHurt = true
				else
					-- the engine's finished: a fire (from cannon especially) or it just seizes
					if math.random() < (FIRE[cls] or 0.2) * 1.3 then tell(pl, c, "Fire"); startFire(pl)
					else tell(pl, c, "Dead"); pl.EngineDead = true end
				end
			elseif c == "Fuel" then
				tell(pl, c, "Leak")
			elseif c == "LWing" or c == "RWing" or c == "Tail" then
				if after == 1 then tell(pl, c, "Damaged") end
			elseif c == "Pilot" and after == 1 then
				tell(pl, c, "Wounded")
			end
		end
		-- any hit in the tanks can start a fire, whether or not they were already leaking
		if c == "Fuel" and math.random() < (FIRE[cls] or 0.15) * (pl.Protected and 0.5 or 1.3) then startFire(pl) end
		pl.HP -= dmg
		-- a component shot away brings it down now, the way it would
		if after == 2 then
			if c == "LWing" or c == "RWing" or c == "Tail" then down(pl, c) return true
			elseif c == "Pilot" then down(pl, "Pilot") return true
			elseif c == "Fuel" then startFire(pl) end
		end
		if pl.EngineDead and not pl.Dead then down(pl, "Engine") return true end
	else
		pl.HP -= dmg
	end
	if pl.HP > 0 then
		Battle.Fx("SupportPlane", "PlaneHit", pl.Id, pl.HP / pl.MaxHP)
		return false
	end
	-- shot to pieces overall: the component that's worst off decides how it goes down
	if not how and pl.Comp then
		local worst, wf = nil, 2
		for c, v in pl.Comp do local f = v / pl.CompMax[c]; if f < wf then worst, wf = c, f end end
		how = (worst == "Fuel" and "Burst") or (worst == "Engine" and "Spiral") or worst
	end
	down(pl, how)
	return true
end
down = function(pl, how)
	if pl.Dead then return end
	pl.Dead = true
	pl.DeadT = os.clock()
	pl.HP = math.min(pl.HP, 0)
	Battle.Fx("SupportPlane", "PlaneDown", pl.Id, how)
	-- (the camp radio: one of ours going down - his last call - or one of theirs: a whoop from the man who got him)
	Battle.Fx("SupportPlane", "Radio", pl.Side == "Allied" and "Down" or "Splash", { How = how, Fighter = pl.Fighter == true, Ace = pl.Ace == true })
	local p = A.Where(pl)
	if pl.Side == "Allied" then
		-- one of YOUR aircraft, brought down by the enemy's flak: whatever it hadn't done yet, it never does
		Battle.Text(p - Vector3.new(0, 4, 0), "Our " .. (pl.Name or "aircraft") .. " is hit - going down!", Color3.fromRGB(255, 150, 110))
		local by = (pl.HitBy == "Collision" and "in a mid-air collision") or (pl.HitBy == "Fighter" and "by enemy fighters") or (pl.HitBy == "Gunner" and "by an enemy bomber's gunners") or "by enemy flak"
		pcall(function() Kit.FireAll(Feed, 0, "Your " .. (pl.Name or "aircraft") .. " was shot down " .. by) end)
	else
		Battle.Text(p - Vector3.new(0, 4, 0), (pl.Name or "Enemy aircraft") .. " shot down!", Color3.fromRGB(150, 240, 130))
		local by = (pl.HitBy == "Collision" and "in a mid-air collision!") or (pl.HitBy == "Fighter" and "by your fighters!") or (pl.HitBy == "Gunner" and "by your bombers' gunners!") or "by your AA!"
		pcall(function() Kit.FireAll(Feed, 0, "Enemy " .. (pl.Name or "aircraft") .. " shot down " .. by) end)
	end
end
function A.Clear()
	for pl in list do pl.Dead = true end
	table.clear(list)
end

-- ---------------- flying into the ground ----------------
-- A plane still flying that meets the ground, a hillside, a building or a tree is destroyed on the spot, the
-- way it would be: a fireball where it went in. (Checked 5 times a second along the bit of path it flew since
-- the last check, so a fast one can't slip through a ridge between two checks. The first and last moments of
-- a flight, out beyond the map's edge, aren't checked.)
local groundParams = nil
local function groundRP()
	if groundParams then return groundParams end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.IgnoreWater = false
	local ex = {}
	-- (the scenery past the map's edge - distant hills, the outskirts - is set dressing, not something to fly into)
	for _, n in { "Squads", "Effects", "Debris", "FX", "Outskirts", "AreaBackdrop", "DistantWar" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
	for _, pl in game:GetService("Players"):GetPlayers() do if pl.Character then table.insert(ex, pl.Character) end end
	local ok, A2 = pcall(Battle.Area)
	if ok and A2 then for _, n in { "Zones", "Border", "Boundary", "TankWalls", "TankNoGo" } do local f = A2:FindFirstChild(n); if f then table.insert(ex, f) end end end
	rp.FilterDescendantsInstances = ex
	groundParams = rp
	task.delay(10, function() groundParams = nil end)       -- (rebuilt now and then: characters respawn)
	return rp
end
local function crashed(pl, p)
	pl.HitBy = "Ground"
	Battle.Fx("Explosion", p, Vector3.yAxis, math.clamp((pl.MaxHP or 100) / 25, 4, 14))
	pl.Dead = true; pl.DeadT = os.clock(); pl.HP = 0
	Battle.Fx("SupportPlane", "PlaneDown", pl.Id, "Burst")
	local msg = (pl.Side == "Allied" and "Your " or "Enemy ") .. (pl.Name or "aircraft") .. " flew into the ground"
	Battle.Text(p + Vector3.new(0, 6, 0), msg .. "!", pl.Side == "Allied" and Color3.fromRGB(255, 150, 110) or Color3.fromRGB(150, 240, 130))
	pcall(function() Kit.FireAll(Feed, 0, msg) end)
end
task.spawn(function()
	while Kit.Alive() do
		task.wait(0.2)
		local now = os.clock()
		for pl in list do
			if not pl.Dead and pl.Pos and not pl.NoGroundCheck then
				local t = now - pl.T0
				if t > 1.5 and t < (pl.Total or 20) - 1 then
					local ok, p = pcall(pl.Pos, t)
					if ok and typeof(p) == "Vector3" then
						local prev = pl.LastGroundP or p
						pl.LastGroundP = p
						local seg = p - prev
						local hit
						if seg.Magnitude > 0.5 and seg.Magnitude < 200 then hit = workspace:Raycast(prev, seg, groundRP()) end
						-- (and straight under it: the belly on the ground)
						hit = hit or workspace:Raycast(p + Vector3.new(0, 1.5, 0), Vector3.new(0, -3.5, 0), groundRP())
						if hit then crashed(pl, hit.Position) end
					end
				end
			end
		end
	end
end)
return A
