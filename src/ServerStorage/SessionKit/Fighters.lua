--[[
	Fighters (session) - fighter cover and the dogfights.
	  F.Launch(side, n, dur, fac?)  -> a flight of n fighters for `dur` seconds over the battlefield
	      side "Allied": yours (Anti-CAS); "Axis": the enemy's (intercepting your aircraft / contesting your cover)
	Each fighter is an AirWar plane (so the other side's AA can shoot it down, and AirWar.Hit brings it down),
	flown here: a 10 Hz simulation of a real fighter (a fixed speed band, a turn-rate limit, energy lost in hard
	turns and won back in dives), and the client draws it from the state sent every step.
	  * no target: a racetrack patrol over the middle of the map at height
	  * a target (any of the other side's aircraft - attack planes and bombers first, for the cover fighters):
	    lead pursuit; a short burst when the gunsight is on and it is close (a hit takes a chunk off it)
	  * one of theirs on its tail: a hard break turn (and a dive or climb), then it comes back round
	  * time up: it climbs away off the map
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local AirWar = require(script.Parent.AirWar)
local S = require(game.ReplicatedStorage.Squads.Support)
local F = {}
local live = {}
-- (counters for tuning: bursts fired, bursts that hit, kills by fighters, reversals, scissors, overshoots)
F.Stats = { Bursts = 0, Hits = 0, Kills = 0, Reversals = 0, Scissors = 0, Overshoots = 0, Escapes = 0 }
local radio       -- (below: the camp radio's calls)
F.Live = live

local SPEED = 100          -- studs/s cruise (map scale: the attack planes do ~90)
local TURN = 1.35          -- rad/s at cruise
-- The fighters fight their own war up high, out of reach of every LIGHT AA gun on the field (yours and the
-- enemy's: the 12.7 mm, 20-25 mm and 37-40 mm guns - S.AAGuns without a time fuze), with a margin: only the
-- heavy flak (75-88 mm) can still reach them. Each pair flies stacked: the wingman a good way above his leader.
local LIGHT_REACH = 0
for _, g in S.AAGuns do if not g.Prox and g.Range > LIGHT_REACH then LIGHT_REACH = g.Range end end
local DECK = LIGHT_REACH + 45          -- the floor, above the highest point of the battlefield (~465)
local ALT = DECK + 35                  -- the leaders' patrol height
local STACK = 45                       -- the wingman flies this much higher than his leader
local CEILING = ALT + STACK + 45       -- (and never much above that: the fight stays where you can see it)
local GUN_RANGE = 170
local DT = 0.1

-- the middle of the battlefield - at the height of its HIGHEST point (every height here is measured from that,
-- so a gun on a hilltop is as far below the fighters as one in the valley)
local function centre()
	local c, n, top = Vector3.zero, 0, -math.huge
	for z = 1, ZoneMap.Count do local p = ZoneMap.FlagPos(z); c += p; n += 1; top = math.max(top, p.Y) end
	if n == 0 then return Vector3.zero end
	c /= n
	return Vector3.new(c.X, top, c.Z)
end
local function rotateToward(v, want, maxAng)
	local a = v.Unit
	local b = want.Unit
	local d = math.clamp(a:Dot(b), -1, 1)
	local ang = math.acos(d)
	if ang < 1e-4 then return b end
	if ang <= maxAng then return b end
	local axis = a:Cross(b)
	if axis.Magnitude < 1e-4 then axis = Vector3.yAxis end
	return CFrame.fromAxisAngle(axis.Unit, maxAng):VectorToWorldSpace(a)
end
local function isFighter(pl) return pl.Fighter == true end

-- ---------- the deck run ----------
-- Now and then, for the people on the ground: a fighter with an enemy on its tail dives for the deck and
-- races low and fast across the battlefield - weaving over the rooftops and the tanks - with the enemy
-- hanging on behind it, guns going; then both zoom-climb back up to the fight. (One at a time, every minute
-- or so. Down there they come and go too fast for the light flak to get on to them - AirWar's LowUntil.)
local DECK_CLEAR = 26          -- studs above whatever's under it (ground, rooftops) on a deck run
local nextDeckRun = os.clock() + (game:GetService("RunService"):IsStudio() and workspace:GetAttribute("FighterLog") and 0 or 25)
local function groundUnder(p)
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { workspace:FindFirstChild("Squads"), workspace:FindFirstChild("ClientFX"), workspace:FindFirstChild("Enemies_" .. Kit.UserId) }
	for _, q in game:GetService("Players"):GetPlayers() do if q.Character then table.insert(ex, q.Character) end end
	-- (not the area's invisible border - its lid is a ceiling for the players, not the ground)
	local A = Battle.Area(); local bd = A and A:FindFirstChild("Border"); if bd then table.insert(ex, bd) end
	rp.FilterDescendantsInstances = ex
	rp.RespectCanCollide = true
	local h = workspace:Raycast(Vector3.new(p.X, p.Y + 10, p.Z), Vector3.new(0, -1200, 0), rp)
	return h and h.Position.Y or nil
end
-- How each type really flew, DOWN LOW where these fights happen (the deck here is a few hundred metres up, not
-- the 5-8 km most "top speeds" are quoted at): V = top speed near sea level (km/h, with the war emergency boost it
-- really had), T = sustained 360° turn (s), C = initial climb at sea level (m/s), D = how fast it gathers speed in a
-- dive (heavy, clean airframes - P-47, Corsair, Fw 190 - ran away from anything downhill; the light Japanese and
-- Soviet fighters couldn't follow), R = roll (how quickly it can reverse a turn: the Fw 190's was famous, the
-- Zero's stiffened up at speed). Speeds are scaled from a 530 km/h, 19 s fighter = the game's SPEED / TURN.
-- (Dec 2026: changed from top speed at best height to low-level speed - at best height the P-47 out-ran the
-- Fw 190 and the Tempest; on the deck it was the other way round. Sources: the wartime test reports collected
-- at wwiiaircraftperformance.org, the makers' and air forces' figures, War Thunder's 0 m figures.)
local REAL = {
	-- US Navy / Marines
	F4F = { V = 460, T = 20, C = 10.5, D = 1.0, R = 0.9 },     -- F4F-4: 512 km/h only at 5.9 km
	F6F = { V = 530, T = 19.5, C = 15, D = 1.15, R = 0.95 },   -- F6F-5: 610 at 7 km
	F4U = { V = 560, T = 21, C = 16, D = 1.3, R = 1.0 },       -- F4U-1D: 671 at 6 km
	-- USAAF
	P40 = { V = 495, T = 20, C = 11, D = 1.15, R = 1.0 },      -- P-40E: 539 at 4.6 km
	P47 = { V = 565, T = 23.5, C = 14, D = 1.45, R = 0.95 },   -- P-47D: 690 at 9 km - its turbo was for height
	P51 = { V = 595, T = 21, C = 17, D = 1.25, R = 1.0 },      -- P-51D: 703 at 7.6 km
	P38 = { V = 560, T = 22, C = 18, D = 1.0, R = 0.75 },      -- P-38J/L: 667 at 8 km
	-- Luftwaffe
	Bf109 = { V = 530, T = 19, C = 17, D = 1.1, R = 0.9 },     -- G-6 (1943-44): 630 at 6.6 km; E and F by year below
	Fw190 = { V = 560, T = 22, C = 15, D = 1.3, R = 1.3 },     -- A-5 / A-8: fast low down, the best roll of the war
	Fw190D = { V = 612, T = 22, C = 17, D = 1.3, R = 1.2 },    -- D-9 with MW 50
	Me262 = { V = 830, T = 30, C = 20, D = 1.2, R = 0.7 },     -- A-1a: 870 at 6 km
	Me163 = { V = 900, T = 21, C = 37, D = 1.2, R = 0.85 },    -- B-1a under power (held back to fit the game)
	Bf110 = { V = 500, T = 24, C = 11, D = 1.1, R = 0.7 },     -- G-2 (1943); the C/E of 1940-42 by year below
	Me410 = { V = 505, T = 26, C = 11, D = 1.2, R = 0.7 },     -- A-1: 624 at 6.7 km
	-- VVS
	I16 = { V = 445, T = 17, C = 14, D = 0.85, R = 1.25 },     -- type 24: 489 at 4.8 km
	MiG3 = { V = 505, T = 21, C = 13, D = 1.15, R = 0.85 },    -- 640 only at 7.8 km: slow and heavy low down
	La5 = { V = 583, T = 19, C = 18, D = 1.1, R = 1.05 },      -- La-5FN: built for low level - 583 at sea level
	Yak3 = { V = 567, T = 18, C = 20, D = 1.0, R = 1.15 },     -- the lightest, fastest-climbing fighter low down
	Yak9 = { V = 535, T = 19, C = 15, D = 1.0, R = 1.0 },      -- Yak-9: 591 at 3.75 km
	Pe3 = { V = 440, T = 26, C = 9.5, D = 1.1, R = 0.7 },      -- 530 at 5 km
	-- Japan
	A6M2 = { V = 455, T = 15, C = 15, D = 0.75, R = 0.8 },     -- Model 21: 533 at 4.5 km
	A6M2_21 = { V = 455, T = 15, C = 15, D = 0.75, R = 0.8 },
	A6M3 = { V = 475, T = 16, C = 15, D = 0.8, R = 0.8 },      -- Model 22/32: 544 at 6 km
	A6M5 = { V = 495, T = 17, C = 14.5, D = 0.9, R = 0.85 },   -- Model 52: 565 at 6 km
	Ki43 = { V = 470, T = 13, C = 16, D = 0.75, R = 0.9 },     -- Ki-43-II: 530 at 4 km, the tightest turner of all
	Ki61 = { V = 520, T = 20, C = 13, D = 1.15, R = 0.95 },    -- Ki-61-I: 590 at 4.8 km
	Ki44 = { V = 545, T = 20, C = 19, D = 1.2, R = 1.0 },      -- Ki-44-II: 605 at 5.2 km, built to climb
	Ki84 = { V = 585, T = 19, C = 18, D = 1.1, R = 1.0 },      -- Ki-84-Ia: 624-670 at 6 km
	J2M = { V = 530, T = 22, C = 19, D = 1.05, R = 0.9 },      -- J2M3: 596 at 5.4 km
	J7W1 = { V = 650, T = 24, C = 19, D = 1.3, R = 0.85 },     -- (the design's 750 at 8.7 km)
	Ki45 = { V = 470, T = 24, C = 12, D = 1.0, R = 0.75 },     -- Ki-45 Kai: 540 at 6 km
	Ki102 = { V = 505, T = 24, C = 13, D = 1.05, R = 0.75 },   -- Ki-102b: 580 at 6 km
	-- France
	D520 = { V = 470, T = 19, C = 13, D = 1.0, R = 1.0 },      -- 535 at 6 km
	Potez63 = { V = 380, T = 24, C = 10, D = 0.9, R = 0.75 },  -- Potez 631: 442 at 4.5 km
	-- RAF
	SpitfireVb = { V = 535, T = 16.5, C = 18, D = 1.0, R = 0.85 },  -- Merlin 45: 594 at 4 km
	HurricaneII = { V = 470, T = 17, C = 13, D = 0.95, R = 0.9 },   -- Mk IIB: 529 at 5.4 km
	Typhoon = { V = 595, T = 20.6, C = 15, D = 1.3, R = 0.95 },     -- Ib: the Sabre was at its best low down
	TempestV = { V = 625, T = 20.1, C = 19, D = 1.35, R = 1.05 },   -- the fastest thing on the deck in 1944
	Meteor = { V = 735, T = 20, C = 20, D = 1.2, R = 0.75 },        -- F.3
	Mosquito = { V = 530, T = 29.2, C = 13, D = 1.15, R = 0.8 },    -- FB.VI: 612 at 4 km
	Beaufighter = { V = 450, T = 27, C = 8.5, D = 1.2, R = 0.65 },  -- Mk IC: 515 at 4.5 km
}
-- by year: the Bf 109 E (1940) and F (1941-42) before the G; the Bf 110 C / E (1940-42) before the G
local REAL_BY_YEAR = {
	Bf109 = { [1940] = { V = 470, T = 19, C = 15, D = 1.05, R = 0.95 }, [1942] = { V = 535, T = 19, C = 20, D = 1.1, R = 0.9 } },
	Bf110 = { [1942] = { V = 470, T = 24, C = 11, D = 1.1, R = 0.7 } },
}
local function realOf(kind, year)
	local by = REAL_BY_YEAR[kind]
	if by then
		local best, by_y = nil, nil
		for y, r in by do if (year or 1943) <= y and (not by_y or y < by_y) then best, by_y = r, y end end
		if best then return best end
	end
	return REAL[kind] or { V = 600, T = 19, C = 15, D = 1.0, R = 1.0 }
end
local PERF = setmetatable({}, { __index = function(_, kind)
	local r = realOf(kind, tonumber(ZoneMap.Def and ZoneMap.Def.Year))
	return { Speed = r.V / 530, Turn = 19 / r.T, Climb = r.C / 15, Dive = r.D, Roll = r.R }
end })
-- who flies: the fighter that front actually saw (S.FighterFor, by front and then by year); the Germans late in
-- 1944 sometimes get a pair of Me 262s on top of their Fw 190s, and in 1945 more often (the jets were never
-- more than a few in any one fight)
function F.Composition(fac, n, nInt, heavy)
	local year = tonumber(ZoneMap.Def and ZoneMap.Def.Year) or 1943
	local key = S.FighterFaction[fac] or fac
	local list = {}
	local kind = S.FighterFor(fac, year, ZoneMap.Campaign)
	-- a HEAVY FIGHTER squadron: the nation's twin-engined Zerstoerer / heavy fighter of that year
	if heavy then kind = S.HeavyFor(fac, year, ZoneMap.Campaign) or kind end
	nInt = math.clamp(nInt or 0, 0, n)
	-- (the last nInt slots are interceptors: their own type, see S.Interceptors)
	local ik = nInt > 0 and S.InterceptorFor(fac, year, ZoneMap.Campaign) or nil
	for k = 1, n do table.insert(list, k > n - nInt and ik or kind) end
	if nInt == 0 and key == "Germany" and year >= 1944 and not (S.NoJets and S.NoJets[ZoneMap.Campaign]) and math.random() < (year >= 1945 and 0.5 or 0.25) then
		table.insert(list, "Me262"); table.insert(list, "Me262")
	end
	return list
end

function F.Launch(side, n, dur, fac, opts)
	opts = opts or {}
	fac = fac or (side == "Allied" and ZoneMap.Def and ZoneMap.Def.Player) or (ZoneMap.Def and ZoneMap.Def.Enemy) or "Germany"
	local nInt = opts.Interceptors or 0
	local kinds = F.Composition(fac, n, nInt, opts.Heavy)
	local firstInt = n - math.clamp(nInt, 0, n) + 1
	n = #kinds
	local c = centre()
	local a = opts.FromAngle or math.random() * math.pi * 2
	local out = Vector3.new(math.cos(a), 0, math.sin(a))
	local flight = {}
	local flightRec = { NextPass = os.clock() + 25 + math.random() * 20 }
	for k = 1, n do
		local kind = kinds[k]
		local perf = PERF[kind] or {}
		local id = AirWar.NewId()
		local pl
		-- (a pair: the leader, slot 1 / 3, and his wingman stacked above him, slot 2 / 4)
		local stack = (k % 2 == 0) and STACK or 0
		local start = c + out * (720 + k * 30) + Vector3.new(0, ALT + stack + math.random(-8, 8), 0) + out:Cross(Vector3.yAxis) * (k - 1) * 26
		local arms = S.ArmsFor(kind, ZoneMap.Def and ZoneMap.Def.Year)
		pl = AirWar.Add({ Id = id, Total = dur + 60, HP = arms.HP or 160, Name = AirWar.Names[kind] or "fighter", Side = side, Size = 4.5 })
		pl.Fighter = true
		pl.Kind = kind
		-- (a heavy fighter: the nation's twin-engined Zerstoerer of that year, see S.HeavyFighters)
		pl.Heavy = (opts.Heavy and kind == S.HeavyFor(fac, ZoneMap.Def and ZoneMap.Def.Year, ZoneMap.Campaign)) or nil
		-- an INTERCEPTOR: scrambled to climb at the raid and kill what's bombing - not to dogfight
		pl.Interceptor = k >= firstInt and k <= firstInt + nInt - 1 or nil
		pl.Fac = fac
		-- one pilot in ten is an ace
		pl.Ace = math.random() < 0.10
		-- the guns it carries, each group with its own ammunition
		pl.Guns = {}
		for _, g in arms.Guns do
			table.insert(pl.Guns, { Type = g[1], N = g[2], Ammo = g[3], Where = g[4] })
		end
		pl.SP = start
		pl.Cruise = SPEED * (perf.Speed or 1)
		pl.TurnRate = TURN * (perf.Turn or 1)
		pl.Climb = perf.Climb or 1; pl.Dive = perf.Dive or 1; pl.Roll = perf.Roll or 1
		-- (an ace gets more out of the same aeroplane: he flies it right at the edge)
		if pl.Ace then pl.TurnRate *= 1.1; pl.Cruise *= 1.03; pl.Climb *= 1.08 end
		-- (stripped for the climb, flown flat out: faster up and in, a little less nimble once there)
		if pl.Interceptor then pl.Climb *= 1.3; pl.Cruise *= 1.06; pl.TurnRate *= 0.95 end
		pl.SV = -out * pl.Cruise
		pl.Speed = pl.Cruise
		pl.FlightRec = flightRec
		pl.Slot = k
		pl.LastT = os.clock()
		pl.Until = os.clock() + dur
		pl.NextGun = 0
		pl.Lead = flight[1]
		-- the pair: leader and wingman (1 + 2, 3 + 4) look after each other
		if k % 2 == 0 and flight[k - 1] then pl.Mate = flight[k - 1]; flight[k - 1].Mate = pl end
		pl.Orbit = (k % 2 == 0) and 1 or -1
		pl.Stack = stack
		pl.Seed = math.random() * 10
		pl.Pos = function(t)
			local now = pl.T0 + t
			return pl.SP + pl.SV * (now - pl.LastT)
		end
		live[pl] = true
		table.insert(flight, pl)
		if pl.Ace then task.delay(6 + math.random() * 6, function() if not pl.Dead and live[pl] then radio("AceUp", pl) end end) end
	end
	return flight
end

-- ---------- who's flying it: doctrine, and the pilot ----------
-- Each air force taught its pilots its own way to fight, from what its aircraft could and couldn't do:
--   USN    Thach weave (Lt Cdr John Thach, 1941): a pair scissors toward each other whenever one has an enemy
--          on his tail, so the other gets a head-on shot at him; and never turn with a Zero - dive in, shoot,
--          zoom back up, or Split-S out of a fight
--   USAAF  boom and zoom: attack from above at speed, one firing pass, zoom back up for height; get away
--          by diving (the P-47 / P-38 / P-51 outdove anything); "keep your speed up"
--   Germany Rotte / Schwarm, height and the sun: dive on them, zoom away (Boom und Zoom); get out with the
--          Abschwung (Split-S - the Fw 190, which rolled like nothing else) or a climbing spiral the other
--          fighter couldn't follow (the Bf 109's climb)
--   USSR   Pokryshkin's formula "altitude - speed - manoeuvre - fire": the "falcon strike" (sokolinyi udar) -
--          get above, dive on him, zoom back up; on the defence, the hard break and the vertical
--   Japan  the turning fight - and the hineri-komi ("twisting-in", a looping turn the Zero and Ki-43
--          could pull inside anything: up, over and down behind the man who was behind them)
--   France the classic turning fight of 1940, the break and the reversal
-- An ACE (one pilot in ten): sees the enemy sooner, pulls his aircraft harder, shoots straighter, and
-- picks the right manoeuvre every time.
local NAVY = { F4F = true, F6F = true, F4U = true }
local DOCTRINE = {
	USN = { Style = "Energy", Escape = { "Weave", "SplitS", "Break" } },
	USAAF = { Style = "Energy", Escape = { "SplitS", "Break", "Dive" } },
	Germany = { Style = "Energy", Escape = { "Spiral", "SplitS", "Break" } },
	USSR = { Style = "Vertical", Escape = { "Break", "Spiral", "SplitS" } },
	Japan = { Style = "Turn", Escape = { "Hineri", "Break", "Hineri" } },
	France = { Style = "Turn", Escape = { "Break", "Scissors", "SplitS" } },
	-- RAF: the finger-four, and the hard break into the attacker that the Spitfire and Hurricane could pull
	UK = { Style = "Turn", Escape = { "Break", "Spiral", "Break" } },
}
local function doctrineOf(pl)
	local key = S.FighterFaction and S.FighterFaction[pl.Fac] or pl.Fac
	if key == "US" then key = NAVY[pl.Kind] and "USN" or "USAAF" end
	local d = DOCTRINE[key] or DOCTRINE.USAAF
	-- (the aeroplane has a say: a Zero or an I-16 turns, whoever flies it; a P-47 never should)
	local style = d.Style
	if (pl.Dive or 1) >= 1.3 then style = "Energy" elseif (pl.TurnRate or TURN) >= TURN * 1.15 then style = "Turn" end
	local esc = table.clone(d.Escape)
	if pl.Kind == "Fw190" or pl.Kind == "Fw190D" then esc = { "SplitS", "Break", "SplitS" } end
	if pl.Kind == "Bf109" then esc = { "Spiral", "SplitS", "Break" } end
	if pl.Kind == "Me262" then esc = { "Dive", "Dive", "SplitS" }; style = "Energy" end
	-- a heavy fighter (Bf 110, Pe-3, Beaufighter, Potez 631, Ki-45...) never tries to turn with a single-seater: one
	-- fast pass with everything in the nose, then away; jumped, it dives for it (the Bf 110s' defensive circle
	-- and the Beaufighter's 'dive and run' were the same lesson)
	if pl.Heavy then esc = { "Dive", "Break", "Dive" }; style = "Energy" end
	return style, esc, key
end
radio = function(event, pl, extra)
	Battle.Fx("SupportPlane", "Radio", event, { Side = pl.Side, Kind = pl.Kind, Ace = pl.Ace == true, Fac = pl.Fac, Extra = extra })
end

local function pickTarget(pl, now)
	local enemies = AirWar.Active(pl.Side == "Allied" and "Axis" or "Allied")
	local best, bs
	local sight = pl.Ace and 1100 or 900
	-- INTERCEPTORS: bombers first, always. While any bomber (or attack plane) is up within reach they go for
	-- it and nothing else - the escort is ignored, even one in front of them; only when the bombers are down
	-- or gone do they turn on the remaining fighters.
	if pl.Interceptor then
		local ib, is
		for _, e in enemies do
			if e ~= pl and not e.Dead and not isFighter(e) then
				local d = (e.P - pl.SP).Magnitude
				if d < sight * 1.5 then
					local bomber = e.Kind ~= nil and S.BomberNation[e.Kind] ~= nil
					local score = d * (bomber and 0.6 or 1)
					if e == pl.Target then score -= 150 end
					if not is or score < is then ib, is = e, score end
				end
			end
		end
		if ib then return ib end
	end
	for _, e in enemies do
		-- (only what's up where the fighters fly: anything down among the light flak is left to the guns -
		-- unless it's down there on a deck run, when its chaser follows)
		local c = pl.Centre
		-- (a bomber, though, is worth going down for, wherever it is: that's what interceptors were for)
		local bomber = not isFighter(e) and e.Kind ~= nil and S.BomberNation ~= nil and S.BomberNation[e.Kind] ~= nil
		if e ~= pl and not e.Dead and (not c or e.P.Y - c.Y > DECK - GUN_RANGE * 0.6 or bomber) then
			local d = (e.P - pl.SP).Magnitude
			if d < sight then
				-- (cover fighters go for what's attacking the ground first; an interceptor for what's nearest;
				-- everyone prefers the one he's above, and the one that isn't looking - from behind)
				local score = d
				if not isFighter(e) then score *= (pl.Side == "Allied" and 0.6 or 0.8) end
				-- (an interceptor goes for the bombers and attack planes, and leaves the fighters to the escort
				-- unless there's nothing else up - or one is right in front of him)
				if pl.Interceptor then
					if bomber then score *= 0.35 elseif not isFighter(e) then score *= 0.55 else score += 260 end
				end
				if e == pl.Target then score -= 120 end
				score -= math.clamp(pl.SP.Y - e.P.Y, -80, 120) * 0.8
				if e.V and e.V.Magnitude > 1 and (pl.SP - e.P).Unit:Dot(-e.V.Unit) > 0.5 then score -= 60 end
				if pl.Ace and e.Ace then score += 150 end      -- (an ace leaves the other aces alone)
				if not bs or score < bs then best, bs = e, score end
			end
		end
	end
	return best
end

local function threatOnTail(pl)
	local fwd = pl.SV.Unit
	local reach = pl.Ace and 300 or 220
	for _, e in AirWar.Active(pl.Side == "Allied" and "Axis" or "Allied") do
		if isFighter(e) and not e.Dead then
			local rel = pl.SP - e.SP
			local d = rel.Magnitude
			-- behind us, close, and pointing at us
			if d < reach and d > 1 and fwd:Dot(rel.Unit) > 0.25 and e.SV.Unit:Dot(rel.Unit) > 0.8 then return e end
		end
	end
end

-- keeping their distance: away from their own (formation, never into each other) and from enemies they're
-- about to fly into (unless a head-on pass is the attack)
local function separation(pl)
	local push = Vector3.zero
	for _, e in AirWar.Active() do
		if e ~= pl and not e.Dead and e.P then
			local rel = pl.SP - e.P
			local d = rel.Magnitude
			local mine = e.Side == pl.Side
			local keep = mine and 45 or 30
			-- the head-on rule: two coming at each other on a collision course both go right (and the one in
			-- the climb goes up) - they pass port to port, guns blazing, instead of ramming
			if not mine and e.V and d < 140 and pl.SV.Unit:Dot(e.V.Unit) < -0.3 then
				local rv = pl.SV - e.V
				local tc = rv:Dot(rv) > 1 and math.clamp(-rel:Dot(rv) / rv:Dot(rv), 0, 2) or 0
				if tc > 0 and (rel + rv * tc).Magnitude < 14 then
					local right = pl.SV.Unit:Cross(Vector3.yAxis)
					if right.Magnitude > 1e-3 then push += right.Unit * 1.6 + Vector3.new(0, pl.SV.Y > e.V.Y and 0.6 or -0.6, 0) end
				end
			end
			if d < keep and d > 0.1 then
				-- (more and more urgent the closer it gets; sideways and vertical, never just braking)
				local k = (keep - d) / keep
				local away = rel.Unit
				if math.abs(away.Y) < 0.2 then away = (away + Vector3.new(0, (pl.Slot or 1) % 2 == 0 and 0.5 or -0.5, 0)).Unit end
				push += away * k * (mine and 1.2 or 2.2) * (pl.Ace and 1.4 or 1)
			end
		end
	end
	return push
end

-- the defensive manoeuvre, by doctrine: which one, then how it's flown
local function startEscape(pl, threat, now)
	local _, esc = doctrineOf(pl)
	local agl = pl.SP.Y - pl.Centre.Y
	-- (an ace picks the right one; anyone else his training's first answer, most of the time)
	local pickI = pl.Ace and 1 or (math.random() < 0.65 and 1 or math.random(2, #esc))
	local m = esc[pickI]
	if pl.Ace then
		-- the right answer for the situation: no Split-S without the height, no climb without the climb
		for _, c in esc do
			if (c == "SplitS" and agl > DECK + 140) or (c == "Spiral" and (pl.Climb or 1) > (threat.Climb or 1)) or c == "Hineri" or (c == "Weave" and pl.Mate and not pl.Mate.Dead) then m = c break end
		end
	end
	if m == "SplitS" and agl < DECK + 110 then m = "Break" end
	if m == "Spiral" and (pl.Climb or 1) < (threat.Climb or 1) * 0.95 and not pl.Ace then m = "Break" end
	if m == "Weave" and not (pl.Mate and not pl.Mate.Dead and (pl.Mate.SP - pl.SP).Magnitude < 500) then m = "Break" end
	-- the scissors: he's close behind and barely closing - turn into him, then reverse, and reverse again, each
	-- time slowing down, until he flies out in front (the better roller, or a turn fighter, takes it on)
	do
		local rel = threat.SP - pl.SP
		local closing = rel.Magnitude > 1 and -(threat.SV - pl.SV):Dot(rel.Unit) or 0
		local style = doctrineOf(pl)
		if rel.Magnitude < 170 and closing < 45 and m ~= "Weave" and (style == "Turn" or (pl.Roll or 1) >= (threat.Roll or 1) * 0.95)
			and math.random() < (pl.Ace and 0.9 or 0.6) then
			m = "Scissors"
			F.Stats.Scissors += 1
		end
	end
	local side = (threat.SP - pl.SP):Dot(pl.SV:Cross(Vector3.yAxis)) > 0 and 1 or -1
	-- (a break is held until he overshoots or gives up: see the reversal in step)
	pl.Man = { Kind = m, T0 = now, Until = now + ((m == "Hineri" and 3.2) or (m == "SplitS" and 2.6) or (m == "Spiral" and 4) or (m == "Weave" and 3.5) or (m == "Dive" and 5) or (m == "Scissors" and 5.5) or 3.2),
		Side = side, Threat = threat }
	F.Stats.Escapes += 1
	if m == "Weave" then
		-- his wingman turns in on the attacker: a head-on shot at him across the weave
		pl.Mate.Man = { Kind = "WeaveIn", T0 = now, Until = now + 3.5, Threat = threat }
		radio("Weave", pl)
	else
		radio("Break", pl, m)
	end
end
local function flyManoeuvre(pl, now)
	local m = pl.Man
	local fwd = pl.SV.Unit
	local right = fwd:Cross(Vector3.yAxis)
	if right.Magnitude < 1e-3 then right = Vector3.xAxis end
	right = right.Unit
	local th = m.Threat
	local t = now - m.T0
	if m.Kind == "Break" then
		-- the hard break: toward the attacker's side, nose a little down to keep the speed
		return fwd + right * m.Side * 1.7 + Vector3.new(0, -0.15, 0)
	elseif m.Kind == "SplitS" then
		-- Abschwung / Split-S: roll over and pull through - straight down and away, gathering speed
		if t < 0.6 then return fwd + right * m.Side * 0.6 + Vector3.new(0, -0.8, 0) end
		return fwd * 0.4 + Vector3.new(0, -1.4, 0)
	elseif m.Kind == "Dive" then
		-- straight down and away: nothing could follow a P-47 or an Me 262 downhill
		local away = th and Vector3.new(pl.SP.X - th.SP.X, 0, pl.SP.Z - th.SP.Z) or fwd
		return (away.Magnitude > 1 and away.Unit or fwd) + Vector3.new(0, -0.9, 0)
	elseif m.Kind == "Spiral" then
		-- the climbing spiral: up and round, steeper than he can follow
		return fwd + right * m.Side * 1.1 + Vector3.new(0, 1.1, 0)
	elseif m.Kind == "Hineri" then
		-- hineri-komi: pull up into the loop, twist over the top to one side, and come down behind him
		if t < 1.3 then return fwd * 0.5 + Vector3.new(0, 1.6, 0) + right * m.Side * 0.35 end
		if th and not th.Dead then
			local behind = th.SP - (th.SV.Magnitude > 1 and th.SV.Unit or fwd) * 70
			return behind - pl.SP
		end
		return fwd + Vector3.new(0, -0.6, 0)
	elseif m.Kind == "Weave" then
		-- the Thach weave: turn hard toward the wingman, dragging the attacker across his guns
		local mate = pl.Mate
		if mate and not mate.Dead then
			local to = Vector3.new(mate.SP.X - pl.SP.X, 0, mate.SP.Z - pl.SP.Z)
			return (to.Magnitude > 1 and to.Unit or fwd) * 1.4 + fwd * 0.6
		end
		return fwd + right * m.Side * 1.6
	elseif m.Kind == "WeaveIn" then
		-- the other half of the weave: turning in to meet the man on his leader's tail, head-on
		if th and not th.Dead then return (th.P or th.SP) - pl.SP end
		return fwd
	elseif m.Kind == "Scissors" then
		-- the (rolling) scissors: reversal after reversal, nose up and over, throttle back, each one slowing him past
		local flip = math.floor(t / 1.1) % 2 == 0 and 1 or -1
		pl.Throttle = 0.8
		return fwd * 0.8 + right * m.Side * flip * 1.6 + Vector3.new(0, math.sin(t * 2.86) * 0.45, 0)
	elseif m.Kind == "Reverse" then
		-- the reversal: he's flown past - roll the other way and pull hard back round onto him
		if th and not th.Dead and (th.P or th.SP) then
			local to = (th.P or th.SP) - pl.SP
			return fwd * 0.3 + right * m.Side * 1.8 + Vector3.new(0, 0.2, 0) + (to.Magnitude > 1 and to.Unit * 0.5 or Vector3.zero)
		end
		return fwd + right * m.Side * 1.8
	elseif m.Kind == "Zoom" then
		-- after the pass: zoom back up for height, never stay and turn
		return fwd + Vector3.new(0, 1.0, 0)
	elseif m.Kind == "Extend" then
		-- run out, level and a little up, to come back in with speed (keeping his distance)
		local tp = th and (th.SP or th.P)
		local away = tp and Vector3.new(pl.SP.X - tp.X, 0, pl.SP.Z - tp.Z) or fwd
		return (away.Magnitude > 1 and away.Unit or fwd) + Vector3.new(0, 0.18, 0)
	elseif m.Kind == "YoYo" then
		-- the high yo-yo: closing too fast to stay behind him - up out of his plane of turn, then back down
		if t < 0.9 then return fwd + Vector3.new(0, 0.9, 0) end
		if th and not th.Dead and (th.SP or th.P) then return (th.SP or th.P) - pl.SP end
		return fwd
	elseif m.Kind == "Climb" then
		-- falcon strike, first part: get above him first
		local to = th and (th.SP or th.P) and ((th.SP or th.P) - pl.SP) or fwd
		return Vector3.new(to.X, 0, to.Z).Unit * 0.7 + Vector3.new(0, 0.8, 0)
	end
	return fwd
end
-- the attack, by style: boom and zoom (dive, one pass, zoom away), the falcon strike (height first), or the
-- turning fight (stay on him, yo-yo rather than overshoot)
local function attack(pl, tgt, now)
	local style = doctrineOf(pl)
	local to = tgt.P - pl.SP
	local d = to.Magnitude
	local dh = pl.SP.Y - tgt.P.Y
	local tv = tgt.V or Vector3.zero
	local closing = d > 1 and -(tv - pl.SV):Dot(to.Unit) or 0
	-- the lead: where he'll be when the rounds get there (an ace leads it better)
	local tof = d / (pl.Ace and 700 or 650)
	local aim = tgt.P + tv * tof
	-- the overshoot: he's gone behind - a turn fighter reverses onto him at once, an energy fighter half the
	-- time (the rest it zooms and comes back down)
	local ahead = d > 1 and pl.SV.Unit:Dot(to.Unit) or 1
	if ahead < -0.1 and d < 170 and isFighter(tgt) then
		if not pl.OverT or now - pl.OverT > 4 then pl.OverT = now; F.Stats.Overshoots += 1 end
		if style ~= "Energy" or math.random() < 0.5 then
			local side = to:Dot(pl.SV:Cross(Vector3.yAxis)) > 0 and 1 or -1
			pl.Man = { Kind = "Reverse", T0 = now, Until = now + 1.6, Side = side, Threat = tgt }
			F.Stats.Reversals += 1
			return nil
		end
		pl.Man = { Kind = "Zoom", T0 = now, Until = now + 2.5, Threat = tgt }
		return nil
	end
	-- (keeping his distance: closing too fast from behind, throttle back rather than ram or overshoot)
	if d < 80 and closing > 15 and (pl.SP - tgt.P).Unit:Dot(-(tv.Magnitude > 1 and tv.Unit or Vector3.zero)) > 0.5 then
		pl.Throttle = math.clamp(1 - closing / 120, 0.75, 1)
	end
	if style == "Turn" then
		-- stay on him: but not so fast you fly past him - the high yo-yo
		if d < 60 and closing > 30 then pl.Man = { Kind = "YoYo", T0 = now, Until = now + 1.8, Threat = tgt } end
		-- don't follow an energy fighter diving away from you
		if dh > 120 and tv.Y < -40 and (tgt.Dive or 1) > (pl.Dive or 1) + 0.15 then pl.Target = nil; return nil end
		return aim - pl.SP
	end
	-- the energy fighters
	if style == "Vertical" and dh < 50 and d > 220 and isFighter(tgt) then
		pl.Man = { Kind = "Climb", T0 = now, Until = now + 3.5, Threat = tgt }
		return nil
	end
	if dh < -60 and d < 300 and isFighter(tgt) and not pl.Ace then
		-- he's above and close: don't climb into him slow - extend and come back
		pl.Man = { Kind = "Extend", T0 = now, Until = now + 4.5, Threat = tgt }
		return nil
	end
	-- the pass: through him, then zoom (never stay in a turning fight more than a few seconds)
	if (d < 40 and closing > 0) or (pl.TurnT or 0) > (pl.Ace and 9 or 7.5) then
		pl.TurnT = 0
		pl.Man = { Kind = "Zoom", T0 = now, Until = now + 3 + math.random(), Threat = tgt }
		radio("Pass", pl)
		return nil
	end
	return aim - pl.SP
end

-- one burst of about BURST seconds: every gun group that still has rounds fires. Returns the damage the rounds
-- that strike do (hitting decides whether any strike at all; `frac` is how much of the burst lands), and the
-- classes of gun that fired (for the look and sound).
local BURST = 0.6
local function burst(pl, landed, frac, len)
	local dmg, classes, any = 0, {}, false
	for _, g in pl.Guns or {} do
		if g.Ammo > 0 then
			local G = S.Guns[g.Type]
			if G then
				local shots = math.min(g.Ammo, math.ceil(G.Rof * (len or BURST)))
				-- (Dec 2026: ammunition is unlimited - the owner's call: they never break off for want of rounds)
				any = true
				classes[G.Class] = (classes[G.Class] or 0) + g.N
				if landed then dmg += g.N * shots * G.Dmg * G.Acc * frac end
			end
		end
	end
	return dmg, classes, any
end

local function step(pl, now)
	if pl.Dead then live[pl] = nil return end
	-- badly hurt (engine losing power, or burning): it breaks off and tries to limp home
	if (pl.EngineHurt or pl.OnFire or pl.ControlsHurt or pl.Jam) and not pl.Limping then pl.Limping = true; pl.Until = math.min(pl.Until, now) end
	local c = pl.Centre
	local groundY = c.Y
	local want
	local exiting = now > pl.Until
	local tgt
	if exiting then
		local away = Vector3.new(pl.SP.X - c.X, 0, pl.SP.Z - c.Z)
		if away.Magnitude < 1 then away = Vector3.new(1, 0, 0) end
		want = away.Unit + Vector3.new(0, 0.04, 0)
		if (pl.SP - c).Magnitude > 1100 then
			-- gone: off the map
			live[pl] = nil
			pl.Total = now - pl.T0
			Battle.Fx("SupportPlane", "FighterGone", pl.Id)
			return
		end
	elseif pl.LowUntil and now < pl.LowUntil and pl.DeckLine then
		-- the deck run: down to the deck and along the line across the battlefield, jinking as it goes
		local a, b = pl.DeckLine[1], pl.DeckLine[2]
		local ab = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
		local t = math.clamp((pl.SP - a):Dot(ab) / math.max(ab:Dot(ab), 1), 0, 1)
		local ahead = a + ab * math.min(1, t + 0.25)
		local side = ab.Unit:Cross(Vector3.yAxis) * math.sin(now * 1.7 + pl.Seed) * 30
		local g = groundUnder(pl.SP + pl.SV * 0.6) or groundUnder(pl.SP) or c.Y
		local wantY = g + DECK_CLEAR + 8
		local agl0 = pl.SP.Y - g
		if not pl.DeckReached then
			-- first the dive: steeply down toward the start of the run (60 degrees, gathering speed)
			if agl0 < 90 then pl.DeckReached = true; pl.LowUntil = math.max(pl.LowUntil, now + 9); if pl.ChasedBy then pl.ChasedBy.LowUntil = pl.LowUntil end end
			local to = Vector3.new(a.X - pl.SP.X, 0, a.Z - pl.SP.Z)
			if to.Magnitude < 60 then to = ab end
			want = to.Unit * 60 + Vector3.new(0, math.clamp((wantY - pl.SP.Y) * 0.9, -75, 30), 0)
		else
			want = Vector3.new(ahead.X + side.X - pl.SP.X, 0, ahead.Z + side.Z - pl.SP.Z)
			want = want.Unit * 80 + Vector3.new(0, math.clamp((wantY - pl.SP.Y) * 0.9, -60, 40), 0)
			if t >= 0.98 then pl.LowUntil = now end      -- (the far side: up and out)
		end
		pl.DeckGround = g
	elseif pl.Chasing and pl.Chasing.LowUntil and now < pl.Chasing.LowUntil and not pl.Chasing.Dead then
		-- hanging on behind him all the way down
		tgt = pl.Chasing; pl.Target = tgt
		local d = (tgt.P - pl.SP).Magnitude
		local tv = tgt.V or Vector3.zero
		local aim = tgt.P + tv * (d / 650)
		-- (sitting behind him, a little high, not ramming him: inside 70 studs it eases off and holds station)
		if d < 70 and tv.Magnitude > 1 then
			aim = tgt.P - tv.Unit * 50 + Vector3.new(0, 6, 0) + tv * 0.4
			pl.Throttle = math.clamp(tv.Magnitude / math.max(pl.Speed, 1), 0.75, 1)
		end
		want = aim - pl.SP
		pl.DeckGround = groundUnder(pl.SP + pl.SV * 0.6) or groundUnder(pl.SP)
	else
		pl.DeckGround = nil
		local threat = threatOnTail(pl)
		if threat and not pl.SeenThreat then pl.SeenThreat = true; radio("Tail", pl) elseif not threat then pl.SeenThreat = nil end
		-- (bounced from behind: sometimes, instead of turning, it dives for the deck to shake him off)
		if threat and not pl.LowUntil and now > nextDeckRun and not pl.Limping and now < pl.Until - 20 and now < threat.Until - 20
			and not threat.Limping and ZoneMap.Count > 1 and math.random() < 0.4 then
			nextDeckRun = now + 50 + math.random() * 40
			local z1 = math.random(1, ZoneMap.Count)
			local z2 = z1
			local far = 0
			for z = 1, ZoneMap.Count do local dd = (ZoneMap.FlagPos(z) - ZoneMap.FlagPos(z1)).Magnitude; if dd > far then far, z2 = dd, z end end
			-- (in from the side it's nearest)
			local p1, p2 = ZoneMap.FlagPos(z1), ZoneMap.FlagPos(z2)
			if (p2 - pl.SP).Magnitude < (p1 - pl.SP).Magnitude then p1, p2 = p2, p1 end
			local dir = Vector3.new(p2.X - p1.X, 0, p2.Z - p1.Z).Unit
			pl.DeckLine = { p1 - dir * 60, p2 + dir * 60 }
			pl.LowUntil = now + 24; pl.DeckReached = nil; pl.ChasedBy = threat
			pl.Man = nil
			threat.Chasing = pl; threat.LowUntil = pl.LowUntil; threat.Man = nil
			radio("Deck", pl)
			if game:GetService("RunService"):IsStudio() then print(string.format("[Fighters] deck run: %s %s, chased by %s", pl.Side, pl.Kind, threat.Kind)) end
			threat = nil
		end
		-- THE REVERSAL: breaking, and the man behind has flown out in front (overshot) - turn the tables on him
		local M = pl.Man
		if M and M.Threat and not M.Threat.Dead and M.Threat.SP and now - M.T0 > 0.6 and (M.Kind == "Break" or M.Kind == "Scissors"
			or M.Kind == "Spiral" or M.Kind == "Weave" or M.Kind == "Hineri" or M.Kind == "SplitS") then
			local th = M.Threat
			local to = th.SP - pl.SP
			local dd = to.Magnitude
			if dd > 1 and dd < 260 and pl.SV.Unit:Dot(to.Unit) > 0.25 and th.SV.Magnitude > 1 and th.SV.Unit:Dot(-to.Unit) < 0.6 then
				pl.Man = nil; pl.Target = th; pl.TurnT = 0
				F.Stats.Reversals += 1
				radio("Reversal", pl)
			end
		end
		-- a manoeuvre under way runs its course (a new threat cuts an attack manoeuvre short)
		if pl.Man and (now > pl.Man.Until or (threat and (pl.Man.Kind == "Zoom" or pl.Man.Kind == "Extend" or pl.Man.Kind == "Climb" or pl.Man.Kind == "YoYo"))) then pl.Man = nil end
		if threat and not pl.Man then
			-- (an ace reacts at once; anyone else after a moment's look over his shoulder)
			if pl.Ace or not pl.ThreatT or now - pl.ThreatT > 0.4 then startEscape(pl, threat, now) end
			pl.ThreatT = pl.ThreatT or now
		elseif not threat then
			pl.ThreatT = nil
		end
		if pl.Man then
			want = flyManoeuvre(pl, now)
			-- (the guns stay live through the turning: a snap shot if he crosses the nose - in the reversal, the
			-- scissors, the break as he slides past)
			local k = pl.Man.Kind
			if k == "WeaveIn" or k == "YoYo" or k == "Hineri" or k == "Reverse" or k == "Scissors" or k == "Break" or k == "Zoom" then tgt = pl.Man.Threat end
		else
			tgt = pickTarget(pl, now)
			if tgt ~= pl.Target then
				if tgt and not pl.Target then radio("Tally", pl) end
				pl.Target = tgt
				if tgt and tgt.Ace and not pl.AceCalled then pl.AceCalled = true; radio("AceSeen", pl) end
			end
			if tgt then
				want = attack(pl, tgt, now)
				if not want then want = pl.Man and flyManoeuvre(pl, now) or pl.SV end
			elseif pl.PassPoint then
				local to = pl.PassPoint - pl.SP
				want = to
				if Vector3.new(to.X, 0, to.Z).Magnitude < 45 then pl.PassPoint = nil end
				if now > (pl.PassGiveUp or 0) then pl.PassPoint = nil end
			else
				-- the patrol: a wide racetrack round the middle, each fighter of the pair on its own line
				local r = 260 + pl.Orbit * 30
				local rel = Vector3.new(pl.SP.X - c.X, 0, pl.SP.Z - c.Z)
				if rel.Magnitude < 1 then rel = Vector3.new(1, 0, 0) end
				local tangent = Vector3.yAxis:Cross(rel.Unit) * pl.Orbit
				local radial = -rel.Unit * math.clamp((rel.Magnitude - r) / 120, -1, 1)
				local h = (c.Y + ALT + (pl.Stack or 0) + math.sin(now * 0.2 + pl.Seed) * 15) - pl.SP.Y
				want = tangent + radial + Vector3.new(0, math.clamp(h / 80, -0.5, 0.5), 0)
			end
		end
		-- keeping their distance
		local sep = separation(pl)
		if sep.Magnitude > 0.01 then want = want.Unit + sep end
	end
	-- (the whole flight sweeps over a point together, each one a little apart - at its own height: no low
	-- passes down among the light flak)
	local fr = pl.FlightRec
	if fr and not exiting and not pl.Target and now > fr.NextPass then
		fr.NextPass = now + 35 + math.random() * 25
		local z = math.random(1, math.max(1, ZoneMap.Count))
		fr.Point = ZoneMap.FlagPos(z)
	end
	if fr and fr.Point and pl.PassFor ~= fr.Point and not pl.Target and not exiting then
		pl.PassFor = fr.Point
		local side = Vector3.new(((pl.Slot or 1) % 2 == 0) and 1 or -1, 0, 0) * (10 + (pl.Slot or 1) * 6)
		pl.PassPoint = Vector3.new(fr.Point.X, pl.Centre.Y + DECK + 25 + (pl.Stack or 0), fr.Point.Z) + side
		pl.PassGiveUp = now + 20
	end
	-- the fight stays over the battlefield: past its edge (the furthest point + a margin) they turn back in
	if not exiting and pl.Bound and want then
		local rel = Vector3.new(pl.SP.X - c.X, 0, pl.SP.Z - c.Z)
		local over = rel.Magnitude - pl.Bound
		if over > 0 then want = want.Unit + (-rel.Unit) * math.clamp(over / 60, 0.3, 2.5) end
	end
	-- the hard deck and the ceiling
	local agl = pl.SP.Y - groundY
	-- (the wingman's own floor is higher still: the pair never ends up at one height; on a deck run the floor
	-- is the rooftops)
	local floor = DECK + (pl.Stack or 0) * 0.6
	-- (going in at a bomber stream below the deck: down to its height for the pass - quick, like a deck run, so
	-- the light flak can't get on to him either - then back up)
	if tgt and not exiting and not isFighter(tgt) and tgt.P and (tgt.P.Y - groundY) < floor + 20 then
		pl.LowUntil = math.max(pl.LowUntil or 0, now + 1.5)
		pl.BomberRun = math.max(DECK_CLEAR + 20, (tgt.P.Y - groundY) - 25)
	end
	local low = pl.LowUntil and now < pl.LowUntil and not exiting
	if exiting and pl.LowUntil then pl.LowUntil = now end
	if low and pl.DeckGround then agl = pl.SP.Y - pl.DeckGround; floor = DECK_CLEAR
	elseif low and pl.BomberRun then floor = pl.BomberRun
	elseif pl.LowUntil and not low then pl.LowUntil = nil; pl.DeckLine = nil; pl.Chasing = nil; pl.ChasedBy = nil; pl.DeckReached = nil; pl.BomberRun = nil end
	-- (it starts pulling up before the floor, harder the closer it gets: at least 40 studs before it - 6 on the
	-- deck - and, in a dive, early enough to round out at this speed. The height a pull-out takes is the turn
	-- radius (speed / turn rate) times (1 - cos dive angle); without it a steep dive ran through the floor and was
	-- snapped level in one tick, which looked like the aircraft bounced off the ground.)
	local margin = low and 6 or 40
	local sink = pl.SV.Magnitude > 1 and -pl.SV.Unit.Y or 0
	if sink > 0.05 then
		local r = pl.Speed / math.max(0.3, (pl.TurnRate or TURN) * (low and 1.25 or 1) * 0.8)
		margin = math.max(margin, r * (1 - math.sqrt(1 - math.min(sink, 1) ^ 2)) * 1.3 + 6)
	end
	if agl < floor + margin then want = Vector3.new(want.X, math.max(want.Y, 0) + (floor + margin - agl) / 18 * want.Magnitude, want.Z) end
	if agl > CEILING then want = Vector3.new(want.X, math.min(want.Y, -0.2 * want.Magnitude - (agl - CEILING) / 60 * want.Magnitude), want.Z) end
	-- over the battlefield: past the edge of the map it turns back in (not when it's leaving for good)
	if not exiting then
		local A = Battle.Area(); local bd = A and A:FindFirstChild("Border"); local lid = bd and bd:FindFirstChild("Lid")
		if lid then
			local l = lid.CFrame:PointToObjectSpace(pl.SP)
			local hx, hz = lid.Size.X / 2 - 30, lid.Size.Z / 2 - 30
			local ox, oz = math.max(0, math.abs(l.X) - hx), math.max(0, math.abs(l.Z) - hz)
			if ox > 0 or oz > 0 then
				local back = lid.CFrame:VectorToWorldSpace(Vector3.new(-math.sign(l.X) * ox, 0, -math.sign(l.Z) * oz))
				want = want.Unit + back.Unit * math.clamp((ox + oz) / 40, 0.3, 2.5)
			end
		end
	end
	-- damage: a hurt engine can't hold cruise or climb; a torn wing or tail can't pull as hard
	if pl.EngineHurt then want = Vector3.new(want.X, math.min(want.Y, 0.05 * want.Magnitude), want.Z) end
	-- (a jammed elevator: it can barely pull the nose up or push it down - it flies on near level)
	local jm = pl.Jam
	if jm and jm.Elevator then want = Vector3.new(want.X, math.clamp(want.Y, -0.12 * want.Magnitude, 0.1 * want.Magnitude), want.Z) end
	-- the turn: what the airframe can pull at this speed
	local cruise = (pl.Cruise or SPEED) * (pl.EngineHurt and 0.8 or 1)
	-- (a good roll rate gets it into - and out of - a turn quicker)
	local turn = (pl.TurnRate or TURN) * math.clamp(pl.Speed / cruise, 0.7, 1.15) * (0.9 + 0.1 * (pl.Roll or 1))
		* (pl.ControlsHurt and 0.55 or 1)   -- (control cables cut: it answers the stick sluggishly)
		-- (a jammed aileron: it can't roll into a turn - it skids round on the rudder; elevator: it can't pull;
		-- rudder: little loss in the turn, but the guns won't hold on target - below)
		* (jm and jm.Aileron and 0.6 or 1) * (jm and jm.Elevator and 0.5 or 1) * (jm and jm.Rudder and 0.9 or 1)
	-- (low and fast it pulls harder - it has to, with the ground right there)
	if low then turn *= 1.25 end
	if pl.Comp then
		local lw = pl.Comp.LWing / pl.CompMax.LWing; local rw = pl.Comp.RWing / pl.CompMax.RWing; local tl = pl.Comp.Tail / pl.CompMax.Tail
		turn *= math.clamp(0.55 + 0.45 * math.min(lw, rw, tl) * 1.6, 0.55, 1)
	end
	if low and workspace:GetAttribute("FighterLog") and (not pl.LogT or now - pl.LogT > 1) then
		pl.LogT = now
		print(string.format("[Fighters] low %s %s agl %.0f y %.0f ground %s want (%.2f) spd %.0f", pl.Side, pl.Kind, agl, pl.SP.Y, tostring(pl.DeckGround and math.floor(pl.DeckGround)), want.Unit.Y, pl.Speed))
	end
	local nv = rotateToward(pl.SV, want, turn * DT)
	-- (and never goes on down through it, whatever it's chasing)
	-- (below it, it pulls up at a little past the airframe's limit; only right down near the ground is it snapped
	-- level, as a last resort)
	if agl < floor and nv.Y < 0.12 and not pl.Dead then
		local hz = Vector3.new(nv.X, 0, nv.Z)
		if hz.Magnitude < 1e-3 then hz = Vector3.xAxis end
		nv = rotateToward(pl.SV, hz.Unit + Vector3.new(0, 0.25, 0), turn * DT * 1.6)
		F.Stats.BelowFloor = (F.Stats.BelowFloor or 0) + 1
		if agl < floor * 0.4 and nv.Y < 0.05 then nv = Vector3.new(nv.X, 0.05, nv.Z).Unit; F.Stats.FloorSnaps = (F.Stats.FloorSnaps or 0) + 1 end
	end
	local bend = math.acos(math.clamp(nv:Dot(pl.SV.Unit), -1, 1)) / DT
	-- (how long it's been in a hard turn: the energy fighters won't stay in one)
	if bend > turn * 0.7 then pl.TurnT = (pl.TurnT or 0) + DT else pl.TurnT = math.max(0, (pl.TurnT or 0) - DT * 2) end
	-- energy: a hard turn bleeds speed, a dive gains it, the engine pulls it back to cruise
	-- (good climbers lose little going up; heavy, clean airframes gather the most going down)
	local vy = nv.Y > 0 and -nv.Y * 30 / (pl.Climb or 1) or -nv.Y * 34 * (pl.Dive or 1)
	pl.Speed += (vy - bend * 18 + (cruise * (low and 1.15 or 1) * (pl.Throttle or 1) - pl.Speed) * 0.6) * DT
	pl.Throttle = nil
	pl.Speed = math.clamp(pl.Speed, cruise * 0.72, cruise * (1.2 + 0.15 * (pl.Dive or 1)))
	local rdt = math.clamp(now - pl.LastT, 0, 0.3)
	pl.SP = pl.SP + pl.SV * rdt    -- (where the extrapolation said it would be: continuous for the AA and the client)
	pl.SV = nv * pl.Speed
	pl.LastT = now
	-- the guns
	if tgt and not exiting and now >= pl.NextGun then
		local to = tgt.P - pl.SP
		local d = to.Magnitude
		-- (gun discipline: only with the sight right on him - the lead computed - and inside the range the guns
		-- were harmonised for; the guns themselves were precise, it's getting the aim on that's hard)
		local lead = tgt.P + (tgt.V or Vector3.zero) * (d / 650) - pl.SP
		local err = math.acos(math.clamp(pl.SV.Unit:Dot(lead.Unit), -1, 1))
		-- (no rudder: the nose wanders - it can't make the small corrections that hold the sight on him)
		if pl.Jam and pl.Jam.Rudder then err += 0.03 end
		-- the firing solution: the sight right on the lead
		local tight = math.atan2(4, d) + (pl.Ace and 0.03 or 0.02)
		-- and the snap shot: pilots opened up as the target slid through the nose, in the turn, in the reversal,
		-- head-on - most of those rounds went wide, but they fired. A novice opens up early and wide; an ace
		-- waits for something close to a solution (and gets the most out of it)
		local wide = math.atan2(pl.Ace and 8 or 14, d) + (pl.Ace and 0.04 or 0.08)
		local headOn = tgt.V and tgt.V.Magnitude > 1 and pl.SV.Unit:Dot(tgt.V.Unit) < -0.6
		local reach = GUN_RANGE * (headOn and 1.4 or 1.25)
		if d < reach and d > 8 and err < wide then
			local q = err <= tight and 1 or math.clamp(1 - (err - tight) / (wide - tight), 0, 1) * 0.3
			pl.NextGun = now + (q >= 1 and 0.45 or 0.6) + math.random() * 0.35
			-- (a burst's chance: close and dead astern is deadly, a crossing shot at range is hard; at the
			-- harmonisation range, 50-120 studs, the streams converge)
			local astern = math.clamp(tgt.V.Magnitude > 1 and pl.SV.Unit:Dot(tgt.V.Unit) or 0.5, 0, 1)
			local conv = (d > 50 and d < 120) and 1.15 or 1
			local p = (0.24 + 0.34 * astern) * math.max(0.04, 1 - d / (GUN_RANGE * 1.3)) * conv * (pl.Ace and 1.4 or 1) * q
			-- (head-on: a second's chance at a closing speed of 500 km/h and more)
			if headOn then p *= 0.55 end
			local hit = math.random() < p
			-- (of a burst that connects, a quarter to nearly half the rounds strike: more when close and astern)
			local frac = (0.24 + 0.2 * astern * (1 - d / GUN_RANGE) + math.random() * 0.06) * (pl.Ace and 1.2 or 1)
			-- (a snap shot is a short squirt; a solution gets the full burst)
			local dmg, classes, any = burst(pl, hit, frac, q >= 1 and BURST or BURST * 0.5)
			if not any then
				-- Winchester: out of ammunition, it breaks off and heads home
				pl.Until = math.min(pl.Until, now)
			else
				F.Stats.Bursts += 1
				if hit then F.Stats.Hits += 1 end
				Battle.Fx("SupportPlane", "FighterGuns", pl.Id, tgt.Id, hit, classes)
				if hit and dmg > 0 then
					tgt.HitBy = "Fighter"
					-- the heaviest gun that fired decides the kind of damage; the angle, where the rounds go
					local cls = (classes.heavy and "heavy") or (classes.cannon and "cannon") or (classes.hmg and "hmg") or "mg"
					local rel = tgt.V and tgt.V.Magnitude > 1 and pl.SV.Unit:Dot(tgt.V.Unit) or 0
					local aspect = (rel > 0.65 and "Tail") or (rel < -0.4 and "Front") or "Side"
					local wasDead = tgt.Dead
					AirWar.Hit(tgt, dmg, nil, { Class = cls, Aspect = aspect })
					if tgt.Dead and not wasDead then F.Stats.Kills += 1; if F.OnKill then pcall(F.OnKill, pl, tgt) end end
				end
			end
		end
	end
end

-- ---------------- the bombers' gunners ----------------
-- Every bomber and two-seater (S.Defence: the real stations, guns and fields of fire) fights back: each gunner
-- whose arc a fighter of the other side is in, within range, fires a burst at it. They lead by eye from a
-- moving, bucking platform, so a burst rarely connects - least of all at a fighter crossing fast - but one
-- sitting dead astern, closing in a straight line, is the easiest shot there is (which is why fighters came
-- in head-on, or high from the side, and didn't hang on a bomber's tail). An ace knows where the guns can't reach.
local SIZE = {}
local function sizeOf(kind)
	if SIZE[kind] == nil then
		local m = game.ReplicatedStorage.Squads:FindFirstChild("Aircraft") and game.ReplicatedStorage.Squads.Aircraft:FindFirstChild(kind)
		SIZE[kind] = m and select(2, m:GetBoundingBox()) or false
	end
	return SIZE[kind]
end
local function gunners(all, now)
	local shots
	for _, b in all do
		local def = not b.Fighter and b.Kind and S.Defence and S.Defence[b.Kind]
		if def and not b.Dead and b.P and b.V and b.V.Magnitude > 5 and not (b.DeadT) then
			local size = sizeOf(b.Kind)
			local hs = size and size / 2 or Vector3.new(15, 4, 12)
			local fwd = b.V.Unit
			local right = fwd:Cross(Vector3.yAxis)
			right = right.Magnitude > 0.01 and right.Unit or Vector3.xAxis
			local up = right:Cross(fwd).Unit
			b.GunT = b.GunT or {}
			for si, g in def do
				if (b.GunT[si] or 0) <= now and not (b.GunnerDown and b.GunnerDown[si]) then
					local pos = b.P + right * (g.Pos.X * hs.X) + up * (g.Pos.Y * hs.Y) + fwd * (g.Pos.Z * hs.Z)
					local aim = (right * g.Dir.X + up * g.Dir.Y + fwd * g.Dir.Z).Unit
					local cosArc = math.cos(math.rad(g.Arc))
					local best, bd
					for _, f in all do
						if f.Fighter and f.Side ~= b.Side and not f.Dead and f.P then
							local to = f.P - pos
							local d = to.Magnitude
							if d < S.GUNNER_RANGE and d > 6 and to.Unit:Dot(aim) > cosArc and (not bd or d < bd) then best, bd = f, d end
						end
					end
					if best then
						local G = S.Guns[g.Gun]
						b.GunT[si] = now + 0.9 + math.random() * 0.9
						-- how hard the shot is: the fighter's sideways speed across the gunner's line of sight
						local los = (best.P - pos).Unit
						local rel = (best.V or Vector3.zero) - b.V
						local across = (rel - los * rel:Dot(los)).Magnitude / bd       -- rad/s
						local ease = math.clamp(1 - across / 0.9, 0.15, 1)
						local p = 0.26 * ease * (1 - bd / (S.GUNNER_RANGE * 1.15)) * (best.Ace and 0.55 or 1) * (b.OnFire and 0.6 or 1)
						local hit = math.random() < p
						shots = shots or {}
						table.insert(shots, { b.Id, si, best.Id, hit })
						if hit and G then
							local rounds = math.ceil(G.Rof * 0.6) * g.N
							local dmg = rounds * G.Dmg * G.Acc * (0.12 + math.random() * 0.1)
							best.HitBy = "Gunner"
							-- (from where on the fighter they land: the gunner sees it from his side)
							local fv = best.V and best.V.Magnitude > 1 and best.V.Unit or los
							local aspect = (fv:Dot(los) > 0.6 and "Tail") or (fv:Dot(los) < -0.5 and "Front") or "Side"
							AirWar.Hit(best, dmg, nil, { Class = G.Class, Aspect = aspect })
						end
					end
				end
			end
		end
	end
	if shots then Battle.Fx("SupportPlane", "BomberGuns", shots) end
end

task.spawn(function()
	while Kit.Alive() do
		local now = os.clock()
		local state = {}
		local c
		for pl in live do
			if not pl.Centre then
				c = c or centre(); pl.Centre = c
				-- (how far out the battlefield goes: its furthest point from the middle, plus a turning margin)
				local r = 0
				for z = 1, ZoneMap.Count do local fp = ZoneMap.FlagPos(z); r = math.max(r, Vector3.new(fp.X - c.X, 0, fp.Z - c.Z).Magnitude) end
				pl.Bound = math.max(260, r + 90)
			end
			local ok, err = pcall(step, pl, now)
			if not ok and not pl.Warned then pl.Warned = true; warn("[Fighters] " .. tostring(err)) end
			if live[pl] and not pl.Dead then
				table.insert(state, { pl.Id, pl.Kind, pl.SP, pl.SV, pl.Side })
			end
		end
		-- mid-air collisions: two aircraft whose paths crossed within a wingspan's half this step (the closest
		-- approach over the step, so a head-on pass at 250 studs/s can't skip through)
		local all = AirWar.Active()
		for i = 1, #all do
			local a = all[i]
			for j = i + 1, #all do
				local b = all[j]
				if (a.Fighter or b.Fighter) and not a.Dead and not b.Dead and a.P and b.P and a.V and b.V then
					local p, v = a.P - b.P, a.V - b.V
					if p.Magnitude < 40 then
						local vv = v:Dot(v)
						local tm = vv > 1e-3 and math.clamp(-p:Dot(v) / vv, -DT, 0) or 0
						local dmin = (p + v * tm).Magnitude
						local reach = ((a.Size or 4.5) + (b.Size or 4.5)) * 0.4
						-- (two of the same side flying in formation and watching each other touch far less often)
						if a.Side == b.Side then reach *= 0.6 end
						-- (pilots saw each other and dodged: most near things stay near things - collisions were rare)
						if dmin < reach * 0.8 and math.random() < (a.Side ~= b.Side and 0.35 or 0.12) then
							a.HitBy = "Collision"; b.HitBy = "Collision"
							local function how() local r = math.random(); return r < 0.4 and "Burst" or (r < 0.7 and "LWing" or "RWing") end
							AirWar.Hit(a, 1e5, how()); AirWar.Hit(b, 1e5, how())
							Battle.Fx("SupportPlane", "Collision", (a.P + b.P) / 2)
							radio("Collision", a.Fighter and a or b)
							if game:GetService("RunService"):IsStudio() then print("[Fighters] mid-air collision: " .. tostring(a.Name) .. " / " .. tostring(b.Name)) end
						end
					end
				end
			end
		end
		local okG, errG = pcall(gunners, all, now)
		if not okG and not F.GunWarned then F.GunWarned = true; warn("[Fighters] gunners: " .. tostring(errG)) end
		if #state > 0 then Battle.Fx("SupportPlane", "FighterState", state, workspace:GetServerTimeNow()) end
		task.wait(DT)
	end
end)

function F.LaunchFlight(side, dur, fac) return F.Launch(side, 4, dur, fac) end
-- several squadrons of four (an air raid's escort, or the interceptors scrambled against it), each from
-- a slightly different direction and a few seconds apart
-- (opts.Size: aircraft per squadron, 4 by default; opts.Interceptor: every one of them an interceptor)
function F.Squadrons(side, n, dur, fac, fromAngle, opts)
	opts = opts or {}
	local base = fromAngle or math.random() * math.pi * 2
	local size = opts.Size or 4
	local all = {}
	-- (Dec 2026) a big escort (three squadrons or more: the air raids, both sides) brings one squadron of the
	-- nation's heavy fighters that year - the last one in - if it had any: Bf 110 / Me 410, Pe-3 (1941-42),
	-- Beaufighter (1941-42) / Mosquito, P-38, Ki-45 / Ki-102, Potez 631 (1940)
	local heavyK
	if not opts.Interceptor and opts.Heavy == nil and n >= 3 then
		local f2 = fac or (side == "Allied" and ZoneMap.Def and ZoneMap.Def.Player) or (ZoneMap.Def and ZoneMap.Def.Enemy) or "Germany"
		if S.HeavyFor(f2, ZoneMap.Def and ZoneMap.Def.Year, ZoneMap.Campaign) then heavyK = n end
	end
	for k = 1, n do
		task.delay((k - 1) * (2 + math.random() * 2), function()
			if not Kit.Alive() then return end
			local fl = F.Launch(side, size, dur, fac, { FromAngle = base + (k - (n + 1) / 2) * 0.35, Interceptors = opts.Interceptor and size or 0, Heavy = opts.Heavy or (k == heavyK) or nil })
			for _, pl in fl do table.insert(all, pl) end
		end)
	end
	return all
end
-- interceptor squadrons (n of `size`), scrambled from one side of the map
function F.Interceptors(side, n, size, dur, fac, fromAngle, heavy)
	return F.Squadrons(side, n, dur, fac, fromAngle, { Size = size, Interceptor = true, Heavy = heavy })
end
function F.Count(side)
	local n = 0
	for pl in live do if pl.Side == side and not pl.Dead and os.clock() < pl.Until then n += 1 end end
	return n
end
-- (weather, owner 10 Dec 2026: the weather is closing in - this side's fighters break off and fly out the way they
--  leave at the end of a patrol)
function F.BreakOff(side)
	local now, n = os.clock(), 0
	for pl in live do
		if pl.Side == side and not pl.Dead and pl.Until > now then pl.Until = now; n += 1 end
	end
	return n
end
function F.Clear()
	for pl in live do pl.Dead = true; Battle.Fx("SupportPlane", "FighterGone", pl.Id) end
	table.clear(live)
end
return F
