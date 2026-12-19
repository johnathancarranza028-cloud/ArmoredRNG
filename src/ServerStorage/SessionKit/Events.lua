--[[
  Events (session) - battlefield events on every front from Leningrad on (never the Guadalcanal tutorial).
  Every half day/night cycle (DayNight.CYCLE / 2 = 7 min) each event rolls its chance; the harder ones are
  rarer, and Invasion / Advance only roll once per full cycle. At most one event runs at a time; if several
  roll, one of them is picked.
    ARTILLERY  6 salvos over ~45 s. Each target gets a red circle 5 s before the shells land. A direct hit
               (within 4 studs) kills light / open-topped vehicles outright; anything heavier takes a 150 mm
               roof hit and is SHELLSHOCKED for 6 s (can't move, aim or fire). Near misses: light damage.
    CAS        60 s of enemy aircraft (Ju 87 / Il-2): strafing runs and dive bombs on your tanks, and every
               tank of yours that's moving (or parked without camouflage) is spotted for the enemy's tanks.
               A parked tank with a camouflage upgrade is left alone.
    CONVOY     trucks with a tank escort drive across the far side of the map along a route you're shown.
               Kill every truck: +500 bonus (on top of the bounties). A truck that gets through unloads
               fresh infantry into the last point; escorts that get through dig in there.
    INVASION   the enemy counterattacks one or two points you hold with tanks and assault teams. Hold them
               for 2:30 (or wipe the attack out): +500 (+250 if you hold only part of it).
    ADVANCE    friendly infantry (riflemen + anti-tank men) and two friendly tanks push from your camp down the
               middle of the map, point by point (10 min). At each enemy point they stop at the point before it
               and give covering fire; once YOUR tanks capture it, they move up onto it. Reaching the middle
               point: +500. Every point past it: +150. Reaching the far end: +1000 more.
    WEATHER    (owner, 10 Dec 2026) the front's weather follows FrontLight's shared clock (changes at 12:00 and 00:00,
               90 s blend). Each change of weather CLASS is announced like an event: card "wx" + feed line 105 s
               before the boundary with a 60 s countdown to when it starts to bite, the card again without a clock
               while it blends, gone 75 s after. Enemy air events never start into grounded weather (now or within
               120 s); one already up turns back when a grounded blend starts. In poor sight (Vis < 0.8) the enemy
               barrage fires only at tanks his units can see, otherwise at the ground you hold.
  Studio testing: session folder attribute ForceEvent = "Artillery" | "CAS" | "Carpet" | "CarpetLight" | "CarpetHeavy" | "Convoy" | "Invasion" | "Advance",
  or a weather class ("Fog", "Sandstorm", "Storm", "Snowstorm", "Rain", "Clear": sets workspace WeatherOverride).
]]
local Kit = require(script.Parent.Kit)
local TextCase = require(game.ReplicatedStorage.Squads:WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
local Tracers = require(game.ReplicatedStorage.Squads:WaitForChild("Tracers"))
local ZoneMap = require(script.Parent.ZoneMap)
local Battle = require(script.Parent.Battle)
local EA = require(script.Parent.EnemyArmor)
local TC = require(script.Parent.TankCombat)
local Destruction = require(script.Parent.Destruction)
local AirWar = require(script.Parent.AirWar)
local Fighters = require(script.Parent.Fighters)
local C = require(game.ReplicatedStorage.Squads.TankCatalog)
local S = require(game.ReplicatedStorage.Squads.Support)
local DN = require(game.ReplicatedStorage.Squads.DayNight)
local FL = require(game.ReplicatedStorage.Squads.FrontLight)
local WX = require(script.Parent.Weather)
local Profiles = require(game.ServerStorage.Profiles)
local Feed = game.ReplicatedStorage.Squads.SupplyFeed
local FxR = game.ReplicatedStorage.Combat.Fx
local PFS = game:GetService("PathfindingService")
local Debris = game:GetService("Debris")
local player = Kit.Player

-- chance per half cycle (Full: rolled only every other half cycle, i.e. once per full day)
local CHANCE = {
  Artillery = { P = 0.30 },
  Convoy    = { P = 0.25 },
  CAS       = { P = 0.34 },                -- enemy air strikes: common now (light AA / Anti-CAS answer them)
  Carpet    = { P = 0.09, Full = true },   -- still rare, but a real threat
  Invasion  = { P = 0.25, Full = true },
  Advance   = { P = 0.20, Full = true },
  AirRaid   = { P = 0.05, Full = true },   -- the enemy's full-scale air raid: rare
}

local E = {}
local eventGen = 0
local active = nil
local friendlies = {}     -- Advance infantry

-- ---------------- helpers ----------------
local function say(t) Kit.FireAll(Feed, 0, t) end
local function ui(sub, ...) Kit.FireAll(FxR, "Event", sub, ...) end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function yawOf(v) return math.atan2(-v.X, -v.Z) end
local function award(n, why) if n > 0 then Kit.Pay(n, why) end end
local function zname(z) local n = ZoneMap.Data.Zones[z] and ZoneMap.Data.Zones[z].name or ""; return TextCase.upper(n ~= "" and n or "a sector") end
local function running(g) return g == eventGen and Kit.Alive() and not ZoneMap.Cleared() end
-- ---- weather (owner, 10 Dec 2026) ----
-- grounded now or within `ahead` seconds (the director's look-ahead is 120 s; a running raid checks the next 45 s,
-- i.e. whether a grounded blend has started)
local function airGrounded(ahead)
  local t = workspace:GetServerTimeNow()
  local a, b = WX.At(t), WX.At(t + (ahead or 0))
  if a.Grounded then return a.Word or a.Class end
  if b.Grounded then return b.Word or b.Class end
  return nil
end
E.AirGrounded = airGrounded
-- a running enemy air event checks this between sorties: the weather is closing in -> it ends early, escort and all
local turnedBack = {}
local function turnBack(g)
  if not airGrounded(45) then return false end
  if turnedBack[g] ~= true then
    turnedBack[g] = true
    say("Enemy aircraft turning back - the weather is closing in.")
    pcall(Fighters.BreakOff, "Axis")
  end
  return true
end
local function camp()
  local a = Kit.AreaFolder()
  local z = a and a:FindFirstChild("Zones")
  local c = z and z:FindFirstChild("CampAssembly")
  return c and c.Position or Vector3.zero
end
local function axis(z) local zd = ZoneMap.Data.Zones[z]; return zd and not zd.home and ZoneMap.Owner(z) ~= "Allied" end
local function held(z) local zd = ZoneMap.Data.Zones[z]; return zd and not zd.home and ZoneMap.Owner(z) == "Allied" end
local function homeZone() for z = 1, ZoneMap.Count do if ZoneMap.Data.Zones[z].home then return z end end end
local function worldParams()
  local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude
  local ex = { workspace:FindFirstChild("Squads") }
  local A = Kit.AreaFolder(); if A and A:FindFirstChild("Zones") then table.insert(ex, A.Zones) end
  for _, n in { "Enemies_" .. Kit.UserId, "Support_" .. Kit.UserId, "ClientFX" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
  for _, p in game:GetService("Players"):GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
  rp.FilterDescendantsInstances = ex
  return rp
end
local function skyDrop(p) return workspace:Raycast(Vector3.new(p.X, p.Y + 120, p.Z), Vector3.new(0, -170, 0), worldParams()) end
-- the base camp's safe area (nothing is aimed in there)
local function inCamp(p)
  local a = Kit.AreaFolder()
  local b = a and a:FindFirstChild("Zones") and a.Zones:FindFirstChild("BaseCampArea")
  if not b then return false end
  local l = b.CFrame:PointToObjectSpace(p)
  return math.abs(l.X) <= b.Size.X / 2 + 6 and math.abs(l.Z) <= b.Size.Z / 2 + 6
end
-- (EnemyArmor marks our support vehicles safe in here, as SquadServer does the platoon)
EA.InCamp = inCamp
-- our men: the camp box itself, no margin (Fix15, 15 Dec 2026: a man in the camp is safe as a tank is - not
-- seen, not shot at, holding his fire; the tanks' 6-stud margin would also cover dig-in work spots at the edge)
local function inCampMen(p)
  local a = Kit.AreaFolder()
  local b = a and a:FindFirstChild("Zones") and a.Zones:FindFirstChild("BaseCampArea")
  if not b then return false end
  local l = b.CFrame:PointToObjectSpace(p)
  return math.abs(l.X) <= b.Size.X / 2 and math.abs(l.Z) <= b.Size.Z / 2
end
-- your platoon's live tanks (not emplacements, not friendly AI); exposed = only those out of the safe camp
-- (a co-op party: every member's platoon)
local function myTanks(exposed)
  local out = {}
  local folders = Kit.SquadFolders()
  if #folders == 0 then return out end
  for u in Battle.Tanks do
    if u.Side == "Allied" and not u.Destroyed and u.Pos and u.Model and not (exposed and (u.InSafe or inCamp(u.Pos))) then
      for _, f in folders do if u.Model:IsDescendantOf(f) then table.insert(out, u) break end end
    end
  end
  return out
end
local function axisUnits(fighting)
  local out = {}
  for u in Battle.Tanks do
    if u.Side == "Axis" and not u.Destroyed and u.Pos and u.Spec and (not fighting or (not u.Spec.Soft)) then table.insert(out, u) end
  end
  return out
end
-- tanks from the front's own enemy list; never more than one heavy
local function pickArmour(n)
  -- (common workhorses only - a rare tank on the list doesn't keep coming back: C.FillerPool)
  local pool = C.FillerPool((ZoneMap.Def and ZoneMap.Def.Armour) or {}, function(_, t) return not t.Soft and not t.Static and t.Type ~= "AT" and t.Type ~= "Artillery" end)
  if #pool == 0 then return {} end
  local counts = {}   -- (balanced within this column, so it's a mix of the list's tanks)
  local out, heavy = {}, false
  for _ = 1, n do
    local id
    for _ = 1, 12 do id = C.BalancedPick(pool, counts); if C.Tanks[id].Type ~= "Heavy" or not heavy then break end end
    if C.Tanks[id].Type == "Heavy" then heavy = true end
    counts[id] = (counts[id] or 0) + 1
    table.insert(out, id)
  end
  return out
end
-- open ground with a path to goal (somewhere a vehicle can drive off from)
local function spawnSpot(start, goal, used, hullGap)
  local rp = worldParams()
  local op = Kit.OP(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = rp.FilterDescendantsInstances
  local tries = 0
  for ring = 0, 6 do
    local r = ring * 7
    local n = ring == 0 and 1 or ring * 6
    for k = 0, n - 1 do
      local a = k / n * math.pi * 2 + ring * 0.5
      local x, z = start.X + math.cos(a) * r, start.Z + math.sin(a) * r
      local h = workspace:Raycast(Vector3.new(x, start.Y + 30, z), Vector3.new(0, -60, 0), rp)
      if h and h.Instance and h.Instance.CanCollide and math.abs(h.Normal.Y) > 0.9 then
        local g = h.Position
        local spaced = true
        for _, o in used do if flat(o - g).Magnitude < (hullGap and 11 or 9) then spaced = false break end end
        -- (support tanks: 11 studs clear of every hull and emplacement on the field - they used to be set down
        --  inside the platoon waiting at the camp assembly, or inside the tank called a moment before)
        if spaced and hullGap then for t in Battle.Tanks do if not t.Destroyed and t.Pos and flat(t.Pos - g).Magnitude < 11 then spaced = false break end end end
        if spaced and hullGap then for _, t in Battle.PlayerHulls or {} do if not t.Destroyed and t.Pos and flat(t.Pos - g).Magnitude < 11 then spaced = false break end end end
        if spaced then
          local clear = true
          for _, q in workspace:GetPartBoundsInBox(CFrame.new(g + Vector3.new(0, 2.8, 0)), Vector3.new(9, 3.4, 9), op) do
            if q.CanCollide then clear = false break end
          end
          if clear then
            tries += 1
            local path = PFS:CreatePath({ AgentRadius = 3, AgentHeight = 4.5, AgentCanJump = false, WaypointSpacing = 5, Costs = { TankNoGo = 40, TankRiver = math.huge } })
            local ok = pcall(function() path:ComputeAsync(g, goal) end)
            local good = ok and path.Status == Enum.PathStatus.Success
            path:Destroy()   -- (only the answer is needed: the Path used to stay in memory, 13 Dec 2026)
            if good then table.insert(used, g) return g end
            if tries >= 10 then return nil end
          end
        end
      end
    end
  end
end
local function highlight(m, col)
  local h = Instance.new("Highlight"); h.Name = "EventHL"; h.FillTransparency = 1; h.OutlineColor = col; h.OutlineTransparency = 0.3
  h.DepthMode = Enum.HighlightDepthMode.Occluded; h.Adornee = m; h.Parent = m
end
-- send a vehicle on its way; it re-plans if it stalls
local function drive(u, to, yaw)
  EA.MoveTo(u, to, yaw)
  u.Arrived = false
  u.EvGoal, u.EvYaw, u.EvLast, u.EvT = to, yaw, u.Pos, os.clock()
end
local function unstick(u)
  if u.Destroyed or u.Arrived or not u.EvGoal then return end
  if flat(u.Pos - u.EvLast).Magnitude > 4 then u.EvLast, u.EvT = u.Pos, os.clock()
  elseif os.clock() - u.EvT > 12 then u.EvT = os.clock(); EA.MoveTo(u, u.EvGoal, u.EvYaw); u.Arrived = false end
end

-- ================= ARTILLERY =================
local SHELL = { Name = "150 mm shell", Cal = 150, Pen = 38, Drop = 0, Dmg = 60, HE = 2.4, HEAT = true }
local function openTop(u) local sp = u.Spec; return sp and (sp.Type == "Light" or sp.Type == "TD" or sp.Type == "Truck" or sp.OpenTop) end
-- the enemy's shells, bombs and rockets on our men: the same fall-off as ours on his (Battle.BlastDamage, owner
-- 16 Dec 2026 "blast falls off with distance"). r: the old kill radius (everyone inside it died, nobody outside
-- it was touched); a shell's blast radius is 1.6 x that, so it still kills to about r and wounds beyond. big (a
-- bomb): r is its blast radius R. Foxhole cover and the camp's safety (DamageSoldier) count now too.
local function hurtFriends(pos, r, big)
  local R = big and r or r * 1.6
  for _, f in friendlies do
    if not f.Dead and f.Root then
      local d = (f.Root.Position - pos).Magnitude
      if d < R * Battle.BLAST_EDGE then Battle.DamageSoldier(f, Battle.BlastDamage(d, R, big), "blast", d) end
    end
  end
end
local function shellLands(pos, normal, part)
  Battle.Fx("Explosion", pos, normal, 6)
  Battle.Noise(pos, 90)
  -- (the crater from the round, like every other shell: a 150 mm bowl, not one guessed from the blast - 12 Dec 2026)
  if part then pcall(Destruction.Hit, part, pos, normal, Vector3.new(0, -1, 0), 2.2, { Cal = 150 }) end
  hurtFriends(pos, 7)
  local now = os.clock()
  for u in Battle.Tanks do
    if u.Side == "Allied" and not u.Destroyed and u.Pos and u.Spec and u.Spec.Type and not u.InSafe and not Kit.GodMode and math.abs(u.Pos.Y - pos.Y) < 7 then
      local d = flat(u.Pos - pos).Magnitude
      local top = u.Pos + Vector3.new(0, (u.HullSize and u.HullSize.Y or 2.5) * 0.9, 0)
      if d < 4 then
        if openTop(u) then
          Battle.Text(top + Vector3.new(0, 2, 0), "DIRECT HIT!", Color3.fromRGB(255, 80, 60))
          u.Health = 0; u.Model:SetAttribute("Health", 0); u.LastHitDir = Vector3.new(0, -1, 0)
          if u.OnDestroyed then u.OnDestroyed(u) end
        else
          pcall(Battle.ShellHit, u, nil, top, Vector3.new(0, -1, 0), SHELL, 10)
          if not u.Destroyed then
            u.ShockUntil = now + 6
            u.ImmobileUntil = math.max(u.ImmobileUntil or 0, now + 6)
            u.Model:SetAttribute("Immobile", true); u.Model:SetAttribute("Shocked", true)
            Battle.Text(top + Vector3.new(0, 3.6, 0), "SHELLSHOCKED! (6 s)", Color3.fromRGB(255, 220, 120))
          end
        end
      elseif d < 9 then
        local f = 1 - (d - 4) / 5
        -- (the blast's shock damage scales with HE too, so a near miss only rattles the crew: ~5-8)
        local g = table.clone(SHELL); g.Pen = SHELL.Pen * 0.5 * f; g.Dmg = SHELL.Dmg * 0.35 * f; g.HE = SHELL.HE * 0.35 * f
        pcall(Battle.ShellHit, u, nil, top, (top - (pos + Vector3.new(0, 6, 0))).Unit, g, 10)
      end
    end
  end
end
-- (weather: a tank of yours an enemy unit can see right now - in poor sight the guns only get those)
local function axisSees(u)
  local now = os.clock()
  for o in Battle.Tanks do
    if o.Side == "Axis" and not o.Destroyed and o.Known and o.Known[u] and now - o.Known[u] < 6 then return true end
  end
  return false
end
function E.Artillery(g)
  -- (bug batch 1, 10 Dec 2026: this asked for ANY tank of yours, the ones parked in the safe camp included, so the
  --  banner and feed line went up at spawn while every salvo skipped the camp - nothing could be hit. Only tanks
  --  out of the camp can be shelled, so the barrage only starts when at least one is out.)
  if #myTanks(true) == 0 then return false end
  -- (weather, Weather Events Proposal 2.5: Vis < 0.8 - the observers can't see far, so the guns fire on spotted tanks
  --  only, otherwise on the points you hold: registered targets)
  local blind = WX.Now().Vis < 0.8
  ui("Banner", "art", "ENEMY ARTILLERY", blind and "Barrage on your positions - they're firing blind in the fog: keep moving!" or "Barrage incoming - get your tanks out of the red circles!", Color3.fromRGB(255, 90, 70), 48)
  say(blind and "ENEMY ARTILLERY: they can't see you in this weather - they're shelling the ground you hold and any tank they've spotted. Keep moving!"
    or "ENEMY ARTILLERY: they have your positions ranged - watch for red circles and keep moving!")
  for k = 1, 6 do
    if not running(g) then break end
    local tgt
    local mine = myTanks(true)
    if blind then
      local seen = {}
      for _, u in mine do if axisSees(u) then table.insert(seen, u) end end
      mine = seen
    end
    if #mine > 0 and math.random() < 0.8 then
      local u = mine[math.random(#mine)]
      tgt = u.Pos + Vector3.new(math.random(-4, 4), 0, math.random(-4, 4))
    else
      local hz = {}
      for z = 1, ZoneMap.Count do if held(z) then table.insert(hz, z) end end
      if #hz > 0 then tgt = ZoneMap.FlagPos(hz[math.random(#hz)]) + Vector3.new(math.random(-10, 10), 0, math.random(-10, 10)) end
    end
    if tgt and inCamp(tgt) then tgt = nil end
    if tgt then
      local R = 10
      ui("Circle", tgt, R, 5)
      task.spawn(function()
        task.wait(4.4)
        for _ = 1, 5 do
          if not running(g) then return end
          local r = R * math.sqrt(math.random()); local a = math.random() * math.pi * 2
          local h = skyDrop(tgt + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
          if h then
            Battle.Fx("SupportPlane", "Whistle", h.Position)
            task.delay(0.45, function() if Kit.Alive() then shellLands(h.Position, h.Normal, h.Instance) end end)
          end
          task.wait(0.3 + math.random() * 0.25)
        end
      end)
    end
    task.wait(7)
  end
  task.wait(5)
  ui("BannerEnd", "art")
  return true
end

-- ================= CAS =================
-- whose air force flies for the enemy on each front (no entry: that enemy had none to speak of here - France in
-- June 1940 - and no air event is rolled for it)
local ENEMY_AIR = { Germany = "Germany", GermanyWinter = "Germany", GermanyDAK = "Germany", USSR = "USSR", US = "US", Japan = "Japan" }
-- the Pacific's bombers, as they really flew there: the Americans over Japan had B-25s and B-24s until the
-- B-29s came (no B-17s against Japan by 1944: B-25 stands in); the Japanese bombed in G4M "Bettys" (the G5N
-- and G8N were prototypes that never raided anyone)
local function enemyBomber(fac, year, kind)
  if fac == "Japan" then return "G4M" end
  if fac == "US" and ZoneMap.Def and ZoneMap.Def.Player == "Japan" then
    return ((tonumber(year) or 1944) >= 1945 and kind == "Heavy") and "B29" or "B25"
  end
  return S.BomberFor(fac, year, kind)
end
local AIR_EVENTS = { CAS = true, Carpet = true, AirRaid = true }
local DOUBLE_CHANCE = 0.25      -- (how often the director starts a second event alongside the first)
local BOMB = { Name = "250 kg bomb", Cal = 250, Pen = 70, Drop = 0, Dmg = 95, HE = 3, HEAT = true }
local CANNON = { Name = "aircraft cannon", Cal = 20, Pen = 24, Drop = 0, Dmg = 8, HE = 0.25 }
local function camoParked(u) return math.abs(u.Speed or 0) < 0.5 and (u.CamoMul or 1) > 1 end
local function friendlyFromPart(p) for _, f in friendlies do if not f.Dead and p:IsDescendantOf(f.Model) then return f end end end
-- what his bombs weigh, for the crater (as SupportServer's STORE_KG / CARPET_KG: the Support stores' own notes;
-- the carpet classes are estimates)
local STORE_KG = { UK = { Heavy = 454 }, Japan = { Heavy = 250 }, US = { Heavy = 227, Bomb = 227 }, Germany = { Heavy = 500, Light = 50 }, USSR = { Bomb = 250 } }
local CARPET_KG = { Light = 100, Heavy = 500, Z = 1000, Tallboy = 5400 }
local function storeKg(st) local t = st and STORE_KG[st.Nat or ""]; return (st and st.Kg) or (t and t[st.Gun or ""]) or 250 end
local function bombLands(pos, normal, part, R, power, kg)
  R = R or 11
  Battle.Fx("Explosion", pos, normal, R)
  Battle.Noise(pos, 110)
  if part then pcall(Destruction.Hit, part, pos, normal, Vector3.new(0, -1, 0), power or 4, { Kg = kg or 250 }) end
  hurtFriends(pos, R, true)
  for u in Battle.Tanks do
    if u.Side == "Allied" and not u.Destroyed and u.Pos and u.Spec and u.Spec.Type and not u.InSafe then
      local d = flat(u.Pos - pos).Magnitude
      if d < R and math.abs(u.Pos.Y - pos.Y) < 8 then
        local f = 1 - d / R
        local g = table.clone(BOMB); g.Pen = BOMB.Pen * (0.35 + 0.65 * f); g.Dmg = BOMB.Dmg * (0.3 + 0.7 * f); g.HE = BOMB.HE * (0.25 + 0.75 * f)
        local at = u.Pos + Vector3.new(0, (u.HullSize and u.HullSize.Y or 2.5) * 0.9, 0)
        pcall(Battle.ShellHit, u, nil, at, (at - (pos + Vector3.new(0, 6, 0))).Unit, g, 10)
      end
    end
  end
end
local function airStrafe(fac, p, dir)
  local st = S.AttackPlan(fac).Strafe
  local len = (S.ById.Strafe and S.ById.Strafe.Length) or 90
  local a, b = p - dir * len / 2, p + dir * len / 2
  local right = dir:Cross(Vector3.yAxis)
  -- (in the air war: the AA guns can see it and shoot it down; a downed plane stops firing)
  local id = AirWar.NewId()
  local path, total = S.StrafePath(st, p, dir, len, Random.new(tonumber(id)))
  local pl = AirWar.Add({ Id = id, Pos = path, Total = total, HP = 100, Name = AirWar.Names[S.AttackType(fac)], Kind = S.AttackType(fac) })
  Battle.Fx("SupportPlane", "Strafe", p, dir, len, fac, id)
  task.wait(st.Approach)
  if pl.Dead then return end
  local rp = Battle.ShotParams({})
  for r = 1, st.Rockets or 0 do
    task.delay(S.RocketDelay(r) + S.ROCKET_T, function()
      if not Kit.Alive() or (pl.Dead and pl.DeadT < os.clock() - S.ROCKET_T) then return end
      local h = skyDrop(S.RocketPoint(st, a, b, dir, r))
      if h then
        Battle.Fx("Explosion", h.Position, h.Normal, 3.2); hurtFriends(h.Position, 4)
        -- (his rockets leave their craters too, as ours do in SupportServer: a 60-lb / RS-82 class rocket, sized as
        --  114 mm; Destruction only lays one on the ground - 12 Dec 2026)
        pcall(Destruction.CraterAt, h.Position, h.Normal, 1.6, h.Instance, { Cal = 114 }, dir)
      end
    end)
  end
  local n = math.max(st.Rounds, math.floor(len / 1.2))
  rp.RespectCanCollide = true
  -- (paced by the clock so the burst ends when the plane you see stops firing)
  local t0 = os.clock()
  local i = 0
  while i < n do
    if not Kit.Alive() or pl.Dead then return end
    local due = math.min(n, math.floor((os.clock() - t0) / st.Fire * (n - 1)) + 1)
    while i < due do
      i += 1
      local frac = (i - 1) / (n - 1)
      local tgt = a + (b - a) * frac + right * (math.random() - 0.5) * 6
      local from = S.StrafeFrom(st, a, b, dir, frac) + right * ((i % 2 == 0) and 1 or -1) * st.Span * 0.6
      local u = (tgt - from).Unit
      local hit = workspace:Raycast(tgt - u * 10, u * 16, rp)
      local to = hit and hit.Position or tgt
      local hk = "Spark"
      if hit then
        local v = Battle.UnitFromPart(hit.Instance)
        local fr = not v and friendlyFromPart(hit.Instance)
        if v and v.Side == "Allied" and not v.Destroyed and v.Spec and v.Spec.Type then
          if openTop(v) or i % 2 == 0 then pcall(Battle.ShellHit, v, hit.Instance, hit.Position, u, CANNON, 30) end
        elseif fr and not fr.InSafe then fr.Hum:TakeDamage(60 * Battle.CoverMul(fr, "air")); hk = "Body"
        elseif i % 4 == 0 then Battle.Fx("Explosion", to, hit.Normal, 1.2) end
      end
      Battle.Fx("MG", from, to, hk, i % 6 == 1, "Sec", Tracers.Color(fac, 12.7))
    end
    task.wait()
  end
end
local function airBomb(fac, p, dir)
  local bp = S.AttackPlan(fac).Bomb
  local bg = S.BombGeom(bp)
  local id = AirWar.NewId()
  local path, total = S.BombPath(bp, p, dir, Random.new(tonumber(id)))
  local pl = AirWar.Add({ Id = id, Pos = path, Total = total, HP = 100, Name = AirWar.Names[S.AttackType(fac)], Kind = S.AttackType(fac) })
  Battle.Fx("SupportPlane", "Bomb", p, dir, fac, id)
  ui("Circle", p, 12, bg.Release + bg.Fall)
  local t0 = os.clock()
  -- the plane's whole load, each bomb where and when the client's falling bomb lands (Support.BombDrops)
  for _, d in S.BombDrops(S.AttackType(fac), bp, p, dir) do
    task.spawn(function()
      local w = d.Release + d.Fall - (os.clock() - t0)
      if w > 0 then task.wait(w) end
      if not Kit.Alive() then return end
      -- (shot down before it let go: the bombs went down with it)
      if pl.Dead and pl.DeadT - t0 < d.Release then return end
      local h = skyDrop(d.Target)
      if h then bombLands(h.Position, h.Normal, h.Instance, d.Store.R, d.Store.Power, storeKg(d.Store)) end
    end)
  end
  task.wait(bg.Release + bg.Fall + 0.5)
end
local function casTarget()
  local pool, total = {}, 0
  for _, u in myTanks(true) do
    -- (under a settled camouflage net - SessionKit.DigIn: picked 1/15 as often as an uncovered parked tank, owner 14 Dec)
    local w = camoParked(u) and 0 or (u.UnderNet and 1 / 15) or (math.abs(u.Speed or 0) > 1 and 3 or 1)
    if w > 0 then table.insert(pool, { u, w }); total += w end
  end
  if total == 0 then return nil end
  local x = math.random() * total
  for _, e in pool do x -= e[2]; if x <= 0 then return e[1] end end
  return pool[#pool][1]
end
function E.CAS(g)
  local fac = ENEMY_AIR[ZoneMap.Def.Enemy]
  -- (bug batch 1: as the barrage - only when a tank is out of the safe camp; strikes only go at those)
  if not fac or #myTanks(true) == 0 then return false end
  local DUR = 60
  ui("Banner", "cas", "ENEMY AIRCRAFT", "Moving tanks get spotted - park camouflaged tanks", Color3.fromRGB(255, 170, 60), DUR)
  if Fighters.Count("Allied") == 0 and math.random() < 0.15 then
    task.delay(4 + math.random() * 4, function()
      if not running(g) then return end
      say("FIGHTER COVER SCRAMBLED - HQ has sent a flight of fighters up to meet the raid!")
      pcall(Fighters.LaunchFlight, "Allied", 150)
    end)
  end
  if Fighters.Count("Allied") > 0 and math.random() < 0.55 then pcall(Fighters.Launch, "Axis", math.random() < 0.5 and 1 or 2, 55); say("The enemy aircraft have a fighter escort - your cover will have to fight its way through.") end
  say("ENEMY AIRCRAFT overhead! Anything moving is spotted for their guns - parked, camouflaged tanks are left alone.")
  local t0 = os.clock()
  -- the spotters in the air call out every tank they can see
  task.spawn(function()
    while running(g) and os.clock() - t0 < DUR and turnedBack[g] ~= true do
      local foes = axisUnits(true)
      for _, u in myTanks() do
        if not camoParked(u) and not (u.UnderNet and math.random() >= 1 / 15) then for _, e in foes do if e.Known then e.Known[u] = os.clock() end end end
      end
      task.wait(1)
    end
  end)
  task.wait(4)
  while running(g) and os.clock() - t0 < DUR - 6 and not turnBack(g) do
    local u = casTarget()
    if u then
      local look = Vector3.new(-math.sin(u.Yaw or 0), 0, -math.cos(u.Yaw or 0))
      local dir = math.random() < 0.6 and look or Vector3.new(math.cos(math.random() * 6.283), 0, math.sin(math.random() * 6.283)).Unit
      local p = u.Pos + look * (u.Speed or 0) * 2.2
      if math.random() < 0.6 then airStrafe(fac, p, dir) else airBomb(fac, p, dir) end
    end
    task.wait(8 + math.random() * 5)
  end
  ui("BannerEnd", "cas")
  return true
end

-- Studio testing only: player attribute AirTest = "Strafe" | "Bomb" sends one enemy aircraft at your
-- first tank (wherever it is, camp included)
if game:GetService("RunService"):IsStudio() then
  Kit.Bind(player:GetAttributeChangedSignal("AirTest"), function()
    local v = player:GetAttribute("AirTest")
    if typeof(v) ~= "string" or v == "" then return end
    player:SetAttribute("AirTest", nil)
    local fac = ENEMY_AIR[ZoneMap.Def.Enemy] or "Germany"
    local u = myTanks()[1]
    if not u then return end
    local dir = Vector3.new(math.cos(math.random() * 6.28), 0, math.sin(math.random() * 6.28)).Unit
    task.spawn(function()
      local ok, err = pcall(v == "Bomb" and airBomb or airStrafe, fac, u.Pos, dir)
      if not ok then warn("[Events] AirTest: " .. tostring(err)) end
    end)
  end)
end

-- ================= CARPET BOMBING =================
-- Very rare. The enemy's heavy bombers lay a stick of bombs along a strip through the middle of the map, in
-- from one side. They bomb ground, not tanks: whatever of yours is under the strip gets hit; their own tanks
-- and men are never touched. The strip is shown in red before the bombs fall.
function E.Carpet(g, forceKind, inRaid)
  local fac = S.BomberFaction[ZoneMap.Def.Enemy] and ENEMY_AIR[ZoneMap.Def.Enemy]
  if not fac then return false end
  -- the middle of the map: the centre of all the points
  local c, n = Vector3.zero, 0
  for z = 1, ZoneMap.Count do c += ZoneMap.FlagPos(z); n += 1 end
  if n == 0 then return false end
  c /= n
  local h0 = skyDrop(c); if h0 then c = h0.Position end
  local a = math.random() * math.pi * 2
  local dir = Vector3.new(math.cos(a), 0, math.sin(a))
  local len = 250
  local seed = math.random(1, 1e6)
  local kind = forceKind or (math.random() < 0.4 and "Heavy" or "Light")
  local plane = enemyBomber(fac, ZoneMap.Def.Year, kind)
  local plan = S.CarpetPlan(c, dir, len, seed, plane, kind)
  ui("Banner", "carpet", "ENEMY BOMBERS", "Carpet bombing across the middle - get clear of the red strip!", Color3.fromRGB(255, 90, 60), math.ceil(plan.Total))
  -- (part of an air raid: the raid has its own fighters)
  if inRaid then
  elseif Fighters.Count("Allied") == 0 and math.random() < 0.15 then
    task.delay(4 + math.random() * 4, function()
      if not running(g) then return end
      say("FIGHTER COVER SCRAMBLED - HQ has sent a flight of fighters up to meet the raid!")
      pcall(Fighters.LaunchFlight, "Allied", 150)
    end)
  end
  if not inRaid and Fighters.Count("Allied") > 0 and math.random() < 0.55 then pcall(Fighters.Launch, "Axis", math.random() < 0.5 and 1 or 2, 55); say("The raid has a fighter escort - your cover will have to fight its way through.") end
  say("ENEMY BOMBERS inbound! A carpet of bombs is coming down across the middle of the map - get your tanks out of the red strip.")
  local lanes = math.max(1, math.floor(plan.Width / 30 + 0.5))
  for k = 0, 8 do
    for l = 0, lanes - 1 do
      local off = lanes == 1 and 0 or (l / (lanes - 1) - 0.5) * (plan.Width - 20)
      ui("Circle", c - dir * len / 2 + dir * (len * k / 8) + plan.Right * off, 12, S.CARPET.Lead + (len * k / 8) / S.CARPET.Speed)
    end
  end
  -- each bomber of the formation is in the air war on its own
  local id = AirWar.NewId()
  local bombers = {}
  for k = 1, plan.Planes or S.CARPET.Planes do
    bombers[k] = AirWar.Add({ Id = id .. "_" .. k, Pos = function(t) return S.CarpetPlane(plan, dir, k, t) end, Total = plan.Total, HP = plan.HP or 240, Name = AirWar.Names[plane] or "bomber", Kind = plane })
  end
  Battle.Fx("SupportPlane", "Carpet", c, dir, len, seed, plane, kind, id)
  local t0 = os.clock()
  for _, d in plan.Drops do
    if not running(g) then break end
    local w = d.Impact - (os.clock() - t0)
    if w > 0 then task.wait(w) end
    -- (the front may have changed during the wait: no bombs on the next map - Tester v2520)
    if not running(g) then break end
    local bp = bombers[d.Plane]
    local h = not (bp and bp.Dead and (bp.DeadT or -math.huge) - t0 < d.Release) and skyDrop(d.Target)
    if h then bombLands(h.Position, h.Normal, h.Instance, plan.Radius, plan.Power, CARPET_KG[kind] or 250) end
  end
  task.wait(3)
  ui("BannerEnd", "carpet")
  return true
end

-- ================= AIR RAID =================
-- Rare, and the biggest thing the enemy throws at you: three squadrons of his fighters sweep in, then about a
-- minute of strikes on your tanks and the ground you hold - by chance a carpet (light or heavy, at most one),
-- dive bombers, strafing runs and his ground-attack planes (rockets / the Stuka's cannon / kamikazes) - and
-- HQ scrambles five squadrons of your interceptors to meet it.
-- his ground-attack run: a kamikaze from the Japanese; everyone else a rocket / cannon strafe, then the bombs
local function airPound(fac, p, dir)
  local st = S.AttackPlan(fac).Pound
  -- (the kamikaze attacks began at Leyte in October 1944: before that, a Zero strafes and dive-bombs like anyone)
  -- (by front, not by year: Saipan and Peleliu were 1944 but before Leyte)
  if st and st.Kamikaze and S.KamikazeOK(ZoneMap.Def) then
    local h0 = skyDrop(p)
    local aim = h0 and h0.Position or p
    local id = AirWar.NewId()
    local path, total = S.KamikazePath(st, aim, dir, Random.new(tonumber(id)))
    local pl = AirWar.Add({ Id = id, Pos = path, Total = total, HP = 100, Name = AirWar.Names[S.AttackType(fac)] })
    pl.NoGroundCheck = true      -- (it's meant to hit the ground: the impact below is the crash)
    Battle.Fx("SupportPlane", "Kamikaze", aim, dir, fac, id)
    ui("Circle", aim, 14, total)
    local t0 = os.clock()
    while os.clock() - t0 < total do
      if not Kit.Alive() or pl.Dead then return end
      task.wait(0.05)
    end
    pl.Dead = true; pl.DeadT = os.clock()
    local h = skyDrop(aim)
    -- (a kamikaze Zero went in with a 250 kg bomb)
    if h then bombLands(h.Position, h.Normal, h.Instance, st.R or 16, st.Power or 5.8, 250) end
    return
  end
  airStrafe(fac, p, dir)
  airBomb(fac, p + dir * 40, dir)
end
function E.AirRaid(g)
  local fac = ENEMY_AIR[ZoneMap.Def.Enemy]
  -- (bug batch 1: only when a tank is out of the safe camp - nothing is aimed into the camp)
  if not fac or #myTanks(true) == 0 then return false end
  local DUR = 80
  ui("Banner", "raid", "ENEMY AIR RAID", "Bombers, dive bombers and ground attack - scatter your tanks!", Color3.fromRGB(255, 80, 50), DUR)
  say("ENEMY AIR RAID! Three squadrons of enemy fighters are sweeping in ahead of a whole wave of bombers and ground attack.")
  pcall(Fighters.Squadrons, "Axis", 3, 150)
  task.delay(7 + math.random() * 4, function()
    if not running(g) then return end
    say("HQ has scrambled every fighter it has - three squadrons of fighters and three squadrons of interceptors are going up to meet the raid!")
    pcall(Fighters.Squadrons, "Allied", 3, 120)
    task.delay(2 + math.random() * 2, function() if running(g) then pcall(Fighters.Interceptors, "Allied", 3, 3, 120) end end)
  end)
  task.wait(8)
  local carpets = 0
  local canCarpet = S.BomberFaction[ZoneMap.Def.Enemy] ~= nil
  local n = 6 + math.random(0, 1)
  for _ = 1, n do
    if not running(g) or turnBack(g) then break end
    local w = { { "Bomb", 26 }, { "Strafe", 22 }, { "Pound", 24 } }
    if canCarpet and carpets == 0 then table.insert(w, { "Light", 18 }); table.insert(w, { "Heavy", 10 }) end
    local total = 0; for _, m in w do total += m[2] end
    local x, pick = math.random() * total, "Bomb"
    for _, m in w do x -= m[2]; if x <= 0 then pick = m[1] break end end
    if pick == "Light" or pick == "Heavy" then
      carpets += 1
      task.spawn(function() local ok, err = pcall(E.Carpet, g, pick, true); if not ok then warn("[Events] raid carpet: " .. tostring(err)) end end)
      task.wait(9)
    else
      -- on one of your tanks (the moving ones first), or ground you hold
      -- (never one parked in the safe camp: nothing is aimed in there)
      local out = myTanks(true)
      local u = casTarget() or out[math.random(math.max(1, #out))]
      if u then
        local look = Vector3.new(-math.sin(u.Yaw or 0), 0, -math.cos(u.Yaw or 0))
        local dir = math.random() < 0.6 and look or Vector3.new(math.cos(math.random() * 6.283), 0, math.sin(math.random() * 6.283)).Unit
        local p = u.Pos + look * (u.Speed or 0) * 2.2
        task.spawn(function()
          local ok, err = pcall(function()
            if pick == "Strafe" then airStrafe(fac, p, dir) elseif pick == "Pound" then airPound(fac, p, dir) else airBomb(fac, p, dir) end
          end)
          if not ok then warn("[Events] raid " .. pick .. ": " .. tostring(err)) end
        end)
      end
      task.wait(5 + math.random() * 4)
    end
  end
  task.wait(turnedBack[g] == true and 4 or 15)
  ui("BannerEnd", "raid")
  return true
end

-- ================= CONVOY =================
local TRUCK = { Germany = "OpelBlitz", GermanyWinter = "OpelBlitz", GermanyDAK = "OpelBlitz", USSR = "ZiS5Truck", France = "Laffly", Japan = "Truck" }
local PAINT = { Germany = Color3.fromRGB(80, 86, 84), GermanyWinter = Color3.fromRGB(196, 200, 196), GermanyDAK = Color3.fromRGB(178, 154, 106),
  USSR = Color3.fromRGB(80, 94, 58), France = Color3.fromRGB(98, 102, 74) }
local function paint(m, col)
  if not col then return end
  for _, p in m:GetDescendants() do
    if p:IsA("BasePart") and p.Transparency < 1 and p.Material ~= Enum.Material.Glass and p.Material ~= Enum.Material.Neon then
      local c = p.Color
      if (c.R + c.G + c.B) / 3 > 0.2 then p.Color = c:Lerp(col, 0.8) end
    end
  end
end
-- the road across the far half of the map: deep enemy points ordered side to side
local function convoyRoute()
  local cp = camp()
  local zs, sum = {}, Vector3.zero
  for z = 1, ZoneMap.Count do if not ZoneMap.Data.Zones[z].home then table.insert(zs, z); sum += ZoneMap.FlagPos(z) end end
  if #zs < 3 then return {} end
  local centre = sum / #zs
  local fwd = flat(centre - cp); fwd = fwd.Magnitude > 1 and fwd.Unit or Vector3.new(0, 0, -1)
  local lat = fwd:Cross(Vector3.yAxis)
  local projs = {}
  for _, z in zs do table.insert(projs, (ZoneMap.FlagPos(z) - cp):Dot(fwd)) end
  table.sort(projs)
  local median = projs[math.ceil(#projs / 2)]
  local far = {}
  for _, z in zs do if axis(z) and (ZoneMap.FlagPos(z) - cp):Dot(fwd) >= median then table.insert(far, z) end end
  if #far < 2 then return {} end
  table.sort(far, function(a, b) return (ZoneMap.FlagPos(a) - cp):Dot(lat) < (ZoneMap.FlagPos(b) - cp):Dot(lat) end)
  local out, seen = {}, {}
  for _, k in { 1, math.ceil(#far / 3), math.ceil(#far * 2 / 3), #far } do
    local z = far[math.max(1, k)]
    if not seen[z] then seen[z] = true; table.insert(out, z) end
  end
  if math.random() < 0.5 then local r = {}; for i = #out, 1, -1 do table.insert(r, out[i]) end; out = r end
  return out
end
function E.Convoy(g)
  local zs = convoyRoute()
  if #zs < 2 then return false end
  local pts = {}
  for _, z in zs do table.insert(pts, ZoneMap.FlagPos(z)) end
  local nT = #myTanks() >= 4 and 3 or 2
  local escort = pickArmour(nT)
  local truck = TRUCK[ZoneMap.Def.Enemy] or "OpelBlitz"
  local order = { escort[1], truck, truck, escort[2], escort[3] }
  local used, units, trucks = {}, {}, {}
  local dir0 = flat(pts[2] - pts[1]); dir0 = dir0.Magnitude > 1 and dir0.Unit or Vector3.new(1, 0, 0)
  for _, id in order do
    if id then
      local sp = spawnSpot(pts[1] - dir0 * (#units * 4), pts[2], used)
      if sp then
        local u = EA.Spawn(id, CFrame.lookAt(sp, sp + dir0), { Zone = zs[1] })
        if u then
          u.EvConvoy = true; u.Leg = 2
          u.Model:SetAttribute("Convoy", true)
          if u.Spec.Soft then
            paint(u.Model, PAINT[ZoneMap.Def.Enemy]); table.insert(trucks, u)
            -- a truck you knock out burns for a while, then its wreck is cleared off the road (left in the
            -- street it blocked the way for every tank after it)
            local prev = u.OnDestroyed
            u.OnDestroyed = function(self, ...)
              local was = self.Destroyed
              if prev then prev(self, ...) end
              if not was then
                local m = self.Model
                task.delay(25, function() if m and m.Parent then m:Destroy() end end)
              end
            end
          end
          table.insert(units, u)
          -- the column forms up for 15 s before it sets off
          local id2 = u
          task.delay(15, function() if not id2.Destroyed then drive(id2, pts[2] + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3)), yawOf(dir0)) end end)
          u.Arrived = false; u.HaltUntil = os.clock() + 16
        end
      end
    end
  end
  if #trucks == 0 then for _, u in units do u.Model:Destroy(); u.Destroyed = true; pcall(TC.Remove, u) end return false end
  local DUR = 240
  ui("Route", "convoy", pts)
  ui("Banner", "convoy", "ENEMY CONVOY", string.format("Destroy %d trucks: %s to %s", #trucks, zname(zs[1]), zname(zs[#zs])), Color3.fromRGB(255, 150, 50), DUR)
  say(string.format("ENEMY CONVOY spotted at %s, heading for %s - the route is marked. Stop the trucks!", zname(zs[1]), zname(zs[#zs])))
  local t0 = os.clock()
  local escaped = 0
  while running(g) and os.clock() - t0 < DUR do
    local left = 0
    for _, u in units do
      if not u.Destroyed and not u.EvDone then
        if u.Spec.Soft then left += 1 end
        unstick(u)
        if u.Arrived and os.clock() >= (u.HaltUntil or 0) then
          if u.Leg < #pts and not u.Halted then
            -- a halt at every stop on the way (refuelling, checking the road): time for you to catch them
            u.Halted = true; u.HaltUntil = os.clock() + 15
          elseif u.Leg < #pts then
            u.Halted = nil
            u.Leg += 1
            local d = flat(pts[u.Leg] - u.Pos)
            drive(u, pts[u.Leg] + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3)), d.Magnitude > 1 and yawOf(d) or u.Yaw)
          else
            u.EvDone = true
            if u.Spec.Soft then
              escaped += 1
              Battle.Text(u.Pos + Vector3.new(0, 5, 0), "Convoy truck got through!", Color3.fromRGB(255, 150, 90))
              if Kit.SpawnAttackers then pcall(Kit.SpawnAttackers, zs[#zs], zs[#zs], 3) end
              u.Destroyed = true; pcall(TC.Remove, u); Battle.Tanks[u] = nil; u.Model:Destroy()
            else
              u.Zone = zs[#zs]
            end
          end
        end
      end
    end
    if left == 0 then break end
    task.wait(1)
  end
  -- out of time: whatever is still driving reaches its depot
  for _, u in trucks do
    if not u.Destroyed and not u.EvDone then escaped += 1; u.Destroyed = true; pcall(TC.Remove, u); Battle.Tanks[u] = nil; u.Model:Destroy() end
  end
  ui("RouteEnd", "convoy"); ui("BannerEnd", "convoy")
  if escaped == 0 then
    award(300, "Convoy destroyed")
    ui("Result", "CONVOY DESTROYED  +500", Color3.fromRGB(140, 240, 120))
  else
    ui("Result", escaped .. " CONVOY TRUCK" .. (escaped > 1 and "S" or "") .. " GOT THROUGH", Color3.fromRGB(255, 150, 90))
    say("The convoy reached " .. zname(zs[#zs]) .. " - fresh enemy infantry unloaded there.")
  end
  return true
end

-- ================= INVASION =================
function E.Invasion(g)
  local front = {}
  for z = 1, ZoneMap.Count do
    if held(z) then
      for _, n in ZoneMap.Neighbors[z] do if axis(n) then table.insert(front, z) break end end
    end
  end
  if #front == 0 then return false end
  for k = #front, 2, -1 do local j = math.random(k); front[k], front[j] = front[j], front[k] end
  local targets = { front[1] }
  local best, bd = nil, 40
  for k = 2, #front do
    local d = flat(ZoneMap.FlagPos(front[k]) - ZoneMap.FlagPos(front[1])).Magnitude
    if d > bd then best, bd = front[k], d end
  end
  if best then table.insert(targets, best) end
  local ids = pickArmour(#myTanks() >= 4 and 3 or 2)
  local DUR = 150
  Kit.EventActive = "Invasion"
  local names = {}
  for _, z in targets do table.insert(names, zname(z)) end
  ui("Banner", "inv", "ENEMY COUNTEROFFENSIVE", "Hold " .. table.concat(names, " and ") .. "!", Color3.fromRGB(255, 70, 60), DUR)
  say("ENEMY COUNTEROFFENSIVE! Tanks and assault teams are moving on " .. table.concat(names, " and ") .. " - hold for 2:30!")
  local cp = camp()
  local tanks, men, used, holds = {}, {}, {}, {}
  for i, tz in targets do
    local tflag = ZoneMap.FlagPos(tz)
    local from, fd
    for _, n in ZoneMap.Neighbors[tz] do
      if axis(n) then local d = flat(ZoneMap.FlagPos(n) - tflag).Magnitude; if not fd or d < fd then from, fd = n, d end end
    end
    if from then
      local threat = flat(cp - tflag); threat = threat.Magnitude > 1 and threat.Unit or Vector3.new(0, 0, 1)
      for k = i, #ids, #targets do
        local sp = spawnSpot(ZoneMap.FlagPos(from), tflag, used)
        if sp then
          local toward = flat(tflag - sp)
          local u = EA.Spawn(ids[k], CFrame.new(sp) * CFrame.Angles(0, toward.Magnitude > 1 and yawOf(toward) or 0, 0), { Zone = tz, Threat = threat })
          if u then
            local hp, hy = EA.FindPosition(tflag, threat, tz, holds, 20)
            hp = hp or (tflag + Vector3.new(math.random(-6, 6), 0, math.random(-6, 6)))
            table.insert(holds, hp)
            u.Model:SetAttribute("State", "Repositioning")
            drive(u, hp, (hy or yawOf(threat)) + math.rad(28) * (math.random() < 0.5 and -1 or 1))
            table.insert(tanks, u)
          end
        end
      end
      if Kit.SpawnAttackers then
        local ok, list = pcall(Kit.SpawnAttackers, from, tz, 5)
        if ok then for _, s in list do table.insert(men, s) end end
      end
      Battle.Text(tflag + Vector3.new(0, 8, 0), "Enemy attack on " .. zname(tz) .. "!", Color3.fromRGB(255, 90, 70))
    end
  end
  local t0 = os.clock()
  local lost = {}
  local wiped = false
  while running(g) and os.clock() - t0 < DUR do
    for _, tz in targets do if not held(tz) then lost[tz] = true end end
    local any = false
    for _, u in tanks do unstick(u); if not u.Destroyed then any = true end end
    for _, s in men do if not s.Dead then any = true end end
    if not any then wiped = true break end
    task.wait(1)
  end
  Kit.EventActive = nil
  ui("BannerEnd", "inv")
  if not running(g) then return true end
  local nl = 0
  for _, tz in targets do if lost[tz] or not held(tz) then nl += 1 end end
  if nl == 0 then
    award(500, wiped and "Counteroffensive wiped out" or "Counteroffensive held")
    ui("Result", (wiped and "ATTACK WIPED OUT" or "LINE HELD") .. "  +500", Color3.fromRGB(140, 240, 120))
  elseif nl < #targets then
    award(250, "Counteroffensive partly held")
    ui("Result", "PARTLY HELD  +250", Color3.fromRGB(255, 210, 110))
  else
    ui("Result", "THE ENEMY TOOK BACK GROUND", Color3.fromRGB(255, 110, 90))
  end
  return true
end

-- ================= ADVANCE =================
-- (US troops wear their own uniforms - EnemyTemplates.US: M1 helmet, khaki field jacket, OD trousers and
--  canvas leggings - and their tank-hunters carry the M1A1 bazooka)
local FRIEND_TPL = { USSR = "USSR", Germany = "Germany", US = "US", Japan = "Japan", France = "France", UK = "UK" }
local BAZOOKA = { Name = "M1 Bazooka", Cal = 60, Pen = 90, Drop = 0, Dmg = 45, HE = 0.6, HEAT = true }
-- the British PIAT: a spring-fired 3 lb hollow-charge bomb, ~100 mm of armour at up to ~100 m
local PIAT = { Name = "PIAT", Cal = 89, Pen = 100, Drop = 0, Dmg = 50, HE = 0.7, HEAT = true }
local function atWeapon()
  local fac = ZoneMap.Def.Player
  if fac == "US" then return BAZOOKA end
  if fac == "UK" then return PIAT end
  if fac == "Germany" then return (tonumber(ZoneMap.Def.Year) or 1944) >= 1944 and C.Guns.Panzerfaust or C.Guns.PzB39 end
  if fac == "Japan" then return C.Guns.Type97AT or C.Guns.PTRD end
  return C.Guns.PTRD
end
local function setPose(f, p) if f.Pose ~= p then f.Pose = p; f.Model:SetAttribute("Pose", p) end end
-- (each group's man 1 is its SMG leader; his fire, the leaderless rule and the enemy's SMG men: SessionKit.InfantryRoles,
--  15 Dec 2026)
local IR = require(script.Parent.InfantryRoles)
IR.Init(say)
local function spawnFriend(role, cf)
  local T = game.ServerStorage.EnemyTemplates
  local fac = ZoneMap.Def.Player
  local ft = T:FindFirstChild(FRIEND_TPL[fac] or "USSR") or T.USSR
  local pick = role
  if role == "AT" and fac == "Germany" and (tonumber(ZoneMap.Def.Year) or 1944) < 1944 and ft:FindFirstChild("AT_Early") then pick = "AT_Early" end
  if role == "SMG" then pick = IR.Template(ft, fac, role, ZoneMap.Def.Year) end
  local m = (ft:FindFirstChild(pick) or ft:FindFirstChild(role) or ft.Rifleman):Clone()
  m.Name = "Friendly" .. role
  m:PivotTo(cf + Vector3.new(0, 1.75, 0))
  for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.CollisionGroup = Kit.I end end
  m:SetAttribute("Friendly", true); m:SetAttribute("Role", role)
  highlight(m, Color3.fromRGB(110, 255, 110))
  m.Parent = workspace:FindFirstChild("Enemies_" .. Kit.UserId) or workspace
  m.HumanoidRootPart:SetNetworkOwner(nil)
  local f = { Model = m, Hum = m.Humanoid, Root = m.HumanoidRootPart, Role = role, NextShot = os.clock() + math.random() * 2, Gen = 0, Side = "Allied" }
  IR.Equip(f)
  setPose(f, "Idle")
  f.Hum.WalkSpeed = 9
  -- real targets: enemy tanks see, hunt and shell them like any soldier
  Battle.Allies[f] = true; Battle.SoldierByModel[m] = f
  m.Destroying:Connect(function() Battle.Allies[f] = nil; Battle.SoldierByModel[m] = nil end)
  f.Hum.Died:Connect(function()
    f.Dead = true
    Battle.Allies[f] = nil
    pcall(IR.Died, f)
    m:SetAttribute("Pose", "Dead")
    local hrp = m:FindFirstChild("HumanoidRootPart")
    if hrp then hrp.Anchored = true end
    Debris:AddItem(m, 12)
  end)
  table.insert(friendlies, f)
  return f
end
-- (G4, 11 Dec 2026: our infantry take shell holes too - ringPoints hands out a crater's slots first; a man sent
--  to one walks to the old ground over it, then is set down into the bowl, CraterUse.Sink, and lifted out to move)
local GroundSys = require(script.Parent.Ground)
local CraterUse = require(script.Parent.CraterUse)
-- (our men in the player's foxholes duck and come back up: SessionKit.FoxholeAI, 15 Dec 2026)
local FoxAI = require(script.Parent.FoxholeAI)
FoxAI.Init(setPose)
FoxAI.PopExtra = IR.PopDelay   -- (a leaderless group comes up from its holes 0.5 s later)
local slotByKey = {}
local function pkey(p) return string.format("%.2f|%.2f|%.2f", p.X, p.Y, p.Z) end
local nKeys = 0
local function fMove(f, pos, run)
  -- (a man in a foxhole climbs out first, 1.4 s - CraterUse.Lift yields; a newer order made meanwhile wins)
  f.Gen += 1
  local g = f.Gen
  CraterUse.Lift(f)
  if f.Dead or f.Gen ~= g then return end
  local slot = slotByKey[pkey(pos)]
  if slot and slot.Rec.M.Parent then CraterUse.Reserve(slot, f); pos = slot.Walk else slot = nil end
  f.Moving = true; f.Hum.WalkSpeed = run and 12 or 7.5; setPose(f, run and "Run" or "Walk")
  local wps = { { Position = pos } }
  local path = PFS:CreatePath({ AgentRadius = 0.8, AgentHeight = 3.2, AgentCanJump = false, WaypointSpacing = 3 })
  local ok = pcall(function() path:ComputeAsync(f.Root.Position, pos) end)
  if ok and path.Status == Enum.PathStatus.Success then wps = path:GetWaypoints() end
  path:Destroy()   -- (the waypoints are a copy: the Path used to stay in memory, 13 Dec 2026)
  for i, w in wps do
    if f.Dead or f.Gen ~= g then return end
    if i > 1 or #wps == 1 then
      f.Hum:MoveTo(w.Position)
      local t0, last, lastT = os.clock(), f.Root.Position, os.clock()
      while not f.Dead and f.Gen == g do
        if flat(f.Root.Position - w.Position).Magnitude < 1.6 then break end
        if (f.Root.Position - last).Magnitude > 0.4 then last = f.Root.Position; lastT = os.clock() end
        if os.clock() - lastT > 2 then break end
        if os.clock() - t0 > 8 then f.Hum:MoveTo(w.Position); t0 = os.clock() end
        task.wait(0.1)
      end
    end
  end
  if f.Gen == g and not f.Dead then
    f.Moving = false; setPose(f, "Idle")
    -- (a foxhole: he watches over the parapet once in - Idle - unless he dived in under fire, FoxholeAI)
    if slot and flat(f.Root.Position - slot.Walk).Magnitude < 2.5 and CraterUse.Sink(f, slot) then
      if not slot.Foxhole then setPose(f, "Cover") end
    elseif slot and slot.Want == f then
      -- (didn't get there: give the slot back, or it stays promised to him and nobody - him included - takes it)
      slot.Want = nil
    end
  end
end
-- the line of points from your camp to the far end, down the middle of the map
local function advanceRoute()
  local home = homeZone()
  if not home then return {} end
  local cp = camp()
  local sum, n = Vector3.zero, 0
  for z = 1, ZoneMap.Count do if z ~= home then sum += ZoneMap.FlagPos(z); n += 1 end end
  if n == 0 then return {} end
  local fwd = flat(sum / n - cp); fwd = fwd.Magnitude > 1 and fwd.Unit or Vector3.new(0, 0, -1)
  local lat = fwd:Cross(Vector3.yAxis)
  local far, fs
  for z = 1, ZoneMap.Count do
    if z ~= home then
      local v = ZoneMap.FlagPos(z) - cp
      local s = v:Dot(fwd) - 0.6 * math.abs(v:Dot(lat))
      if not fs or s > fs then far, fs = z, s end
    end
  end
  local prev, q, seen = {}, { home }, { [home] = true }
  while #q > 0 do
    local z = table.remove(q, 1)
    if z == far then break end
    -- prefer neighbours nearest the centre line
    local ns = table.clone(ZoneMap.Neighbors[z])
    table.sort(ns, function(a, b) return math.abs((ZoneMap.FlagPos(a) - cp):Dot(lat)) < math.abs((ZoneMap.FlagPos(b) - cp):Dot(lat)) end)
    for _, nz in ns do if not seen[nz] then seen[nz] = true; prev[nz] = z; table.insert(q, nz) end end
  end
  local route = {}
  local z = far
  while z and z ~= home do table.insert(route, 1, z); z = prev[z] end
  return route
end
-- (coverR, DigIn Slice 2: the player's finished foxholes within it come first - an infantry group on DEFEND
--  takes those within 25 studs of its spot, one on FOLLOW those within 20 of where it walks; CraterUse.ShellHoles)
local function ringPoints(centre, n, coverR)
  local rp = worldParams()
  local out = {}
  -- shell holes near the spot first, on their wall facing the nearest point the enemy holds
  local face, bd = Vector3.new(0, 0, -1), nil
  for z = 1, ZoneMap.Count do
    if ZoneMap.Owner(z) ~= "Allied" then
      local d = flat(ZoneMap.FlagPos(z) - centre)
      if d.Magnitude > 4 and (not bd or d.Magnitude < bd) then face, bd = d.Unit, d.Magnitude end
    end
  end
  for _, slot in CraterUse.ShellHoles(centre, 16, face, "Allied", coverR) do
    if #out >= n then break end
    nKeys += 1
    if nKeys > 400 then table.clear(slotByKey); nKeys = 0 end
    slotByKey[pkey(slot.Pos)] = slot
    table.insert(out, slot.Pos)
  end
  for k = #out + 1, n do
    local a = k / n * math.pi * 2 + math.random() * 0.4
    local r = 6 + (k % 3) * 3
    local p = centre + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
    local h = workspace:Raycast(p + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), rp)
    table.insert(out, h and h.Position or p)
  end
  return out
end
-- send the men of a group who aren't settled to the group's points: holes and shell holes first, each point to the
-- nearest man still free. (Each man used to take point k by his place in the group; ringPoints lists only FREE
-- slots, so once four men sat in a 5-hole site the free hole came first and went to man 1 - already in a hole -
-- while the fifth got a ring point, or stayed put if he was within 7 studs of it: Animator, 15 Dec.)
-- keepFn(f): he stays where he is. A man already at a slot's lip drops straight in.
local function sendMen(men, centre, coverR, keepFn, runFar)
  local need = {}
  for _, f in men do
    if not f.Dead and f.Root and not f.Moving and not keepFn(f) then table.insert(need, f) end
  end
  if #need == 0 then return end
  for _, p in ringPoints(centre, #need, coverR) do
    local bi, bd
    for i, f in need do local d = flat(f.Root.Position - p).Magnitude; if not bd or d < bd then bi, bd = i, d end end
    if not bi then break end
    local f = table.remove(need, bi)
    local slot = slotByKey[pkey(p)]
    if slot and slot.Rec.M.Parent then
      if f.Sunk ~= slot then
        if flat(f.Root.Position - slot.Walk).Magnitude < 2.5 and not f.Sunk then
          if CraterUse.Sink(f, slot) and not slot.Foxhole then setPose(f, "Cover") end
        else
          task.spawn(fMove, f, p, bd > runFar)
        end
      end
    elseif bd > 7 then
      task.spawn(fMove, f, p, bd > runFar)
    end
  end
end
function E.Advance(g)
  local fac = ZoneMap.Def.Player
  local route = advanceRoute()
  if #route < 2 then return false end
  local mid = math.ceil(#route / 2)
  local area = ZoneMap.Area
  local pool = {}
  local cr = C.AreaCrates[area]
  if cr and cr.Faction == fac then
    for _, id in cr.Pool do local r = C.RarityIn(area, id); if r == "Common" or r == "Uncommon" then table.insert(pool, id) end end
  end
  if #pool == 0 then pool = { C.Defaults[fac] or "T26" } end
  -- an area can name its own advance (Vienna: Hungarian Zrinyis and Turans with German support)
  if ZoneMap.Def.AdvanceTanks then pool = ZoneMap.Def.AdvanceTanks end
  local cp = camp()
  local first = ZoneMap.FlagPos(route[1])
  local sf = Kit.SupportUnits()      -- (Squads._Support_<id>: the client animates what's under Squads)
  local tanks, used = {}, {}
  for _ = 1, (ZoneMap.Def.AdvanceCount or 2) do
    local sp = spawnSpot(cp, first, used)
    if sp then
      local d = flat(first - sp)
      local u = EA.Spawn(pool[math.random(#pool)], CFrame.new(sp) * CFrame.Angles(0, d.Magnitude > 1 and yawOf(d) or 0, 0), { Side = "Allied", Folder = sf })
      if u then highlight(u.Model, Color3.fromRGB(110, 255, 110)); u.Model:SetAttribute("Friendly", true); table.insert(tanks, u) end
    end
  end
  local rpg = worldParams()
  local squad = {}
  for k = 1, 8 do
    local off = Vector3.new(((k - 1) % 4 - 1.5) * 3, 0, math.floor((k - 1) / 4) * 3)
    local h = workspace:Raycast(cp + off + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), rpg)
    local f = spawnFriend(IR.RoleAt(k, 8) or ((k == 3 or k == 7) and "AT" or "Rifleman"), CFrame.lookAt(h and h.Position or cp + off, first))
    table.insert(squad, f)
  end
  IR.Group(squad)
  local DUR = 600
  local rpts = { cp }
  for _, z in route do table.insert(rpts, ZoneMap.FlagPos(z)) end
  ui("Route", "adv", rpts, Color3.fromRGB(120, 235, 110))
  ui("Banner", "adv", "FRIENDLY ADVANCE", "Reach " .. zname(route[mid]) .. " (+500), more for each point past it", Color3.fromRGB(120, 235, 110), DUR)
  say("FRIENDLY ADVANCE! Infantry and " .. #tanks .. " tanks will push toward " .. zname(route[#route]) .. ". They stop short of each enemy point and give covering fire - take it with your tanks and they move up.")
  local t0 = os.clock()
  local reached = 0
  local function alive()
    local n = 0
    for _, f in squad do if not f.Dead then n += 1 end end
    for _, u in tanks do if not u.Destroyed then n += 1 end end
    return n
  end
  local function moveAll(at, face, zone)
    local pts = ringPoints(at, #squad)
    for k, f in squad do
      -- (a man already down in a shell hole by the spot stays in it)
      if not f.Dead and not (f.Sunk and flat(f.Sunk.Pos - at).Magnitude < 18) and flat(f.Root.Position - pts[k]).Magnitude > 4 then task.spawn(fMove, f, pts[k], false) end
    end
    for k, u in tanks do
      if not u.Destroyed then
        if zone then u.Zone = zone end
        drive(u, at + Vector3.new((k - 1.5) * 8, 0, 0), face.Magnitude > 1 and yawOf(face) or u.Yaw)
      end
    end
  end
  for i, z in route do
    if not running(g) or os.clock() - t0 > DUR or alive() == 0 then break end
    local flag = ZoneMap.FlagPos(z)
    -- an enemy point ahead: stop at the point before it (the edge of camp for the first) and give covering
    -- fire; they move up only once your tanks have captured it
    if not held(z) then
      local holdAt = i > 1 and ZoneMap.FlagPos(route[i - 1]) or (cp + flat(flag - cp) * 0.45)
      moveAll(holdAt, flat(flag - holdAt), i > 1 and route[i - 1] or nil)
      ui("Banner", "adv", "FRIENDLY ADVANCE - TAKE " .. zname(z), "Capture it with your tanks: the infantry are holding short and will move up once it's yours",
        Color3.fromRGB(120, 235, 110), math.max(0, DUR - (os.clock() - t0)))
      say("The advance is holding short of " .. zname(z) .. " - capture it with your tanks and they'll move up.")
      Battle.Text(flag + Vector3.new(0, 8, 0), "Take " .. zname(z) .. " - the infantry will follow", Color3.fromRGB(150, 240, 130))
      local tw = os.clock()
      -- your tanks pushing on the point: the infantry (and their tanks) go in WITH them, a few studs behind
      -- your lead tanks, so they share the fight for it instead of waiting for you to finish it
      local pushAt, told = holdAt, false
      local holdD = flat(holdAt - flag).Magnitude
      while running(g) and not held(z) and alive() > 0 and os.clock() - t0 < DUR do
        for _, u in tanks do unstick(u) end
        local c, n = Vector3.zero, 0
        for _, u in myTanks(true) do
          if flat(u.Pos - flag).Magnitude < holdD - 6 then c += u.Pos; n += 1 end
        end
        if n > 0 then
          c /= n
          local toFlag = flat(flag - c)
          local behind = c - (toFlag.Magnitude > 1 and toFlag.Unit or Vector3.zero) * 8
          -- (only forward: they don't fall back just because your tanks reverse a little)
          if flat(behind - flag).Magnitude < flat(pushAt - flag).Magnitude - 5 then
            pushAt = behind
            moveAll(behind, toFlag, nil)
            if not told then
              told = true
              Battle.Text(behind + Vector3.new(0, 6, 0), "Infantry moving up with your tanks!", Color3.fromRGB(150, 240, 130))
            end
          end
        end
        task.wait(1.5)
      end
      if not held(z) then break end
    end
    -- yours: move up onto it
    local nextP = route[i + 1] and ZoneMap.FlagPos(route[i + 1]) or (flag + flat(flag - cp))
    moveAll(flag, flat(nextP - flag), z)
    ui("Banner", "adv", "FRIENDLY ADVANCE", "Moving up to " .. zname(z) .. (i < mid and (" - reach " .. zname(route[mid]) .. " for +500") or ""),
      Color3.fromRGB(120, 235, 110), math.max(0, DUR - (os.clock() - t0)))
    local ts, made = os.clock(), false
    while running(g) do
      local n, near = 0, 0
      for _, f in squad do if not f.Dead then n += 1; if flat(f.Root.Position - flag).Magnitude < 22 then near += 1 end end end
      for _, u in tanks do if not u.Destroyed then n += 1; unstick(u); if flat(u.Pos - flag).Magnitude < 22 then near += 1 end end end
      if n == 0 then break end
      if near >= math.max(1, math.ceil(n / 2)) then made = true break end
      if os.clock() - ts > 60 then break end
      task.wait(1)
    end
    if not made then break end
    reached = i
    Battle.Text(flag + Vector3.new(0, 7, 0), "Our infantry reached " .. zname(z) .. "!", Color3.fromRGB(150, 240, 130))
    if i == mid then
      award(500, "Advance reached " .. zname(z))
      ui("Result", "ADVANCE SUCCEEDED  +500", Color3.fromRGB(140, 240, 120))
    elseif i > mid and i < #route then
      award(150, "Advance pushed on to " .. zname(z))
    end
    if i == #route then
      award(1000, "Advance broke through to " .. zname(z))
      ui("Result", "BREAKTHROUGH!  +1000", Color3.fromRGB(255, 220, 90))
      break
    end
    -- consolidate a moment before moving on
    local th = os.clock()
    while running(g) and os.clock() - th < 8 and alive() > 0 do task.wait(1) end
  end
  ui("BannerEnd", "adv"); ui("RouteEnd", "adv")
  if running(g) and reached < mid then
    ui("Result", "THE ADVANCE STALLED", Color3.fromRGB(255, 150, 90))
    say("The friendly advance stalled" .. (reached > 0 and (" at " .. zname(route[reached])) or " short of the first point") .. ".")
  end
  -- the event is over: the advance's men and tanks withdraw (fade out) a few seconds later
  task.delay(6, function()
    local models = {}
    for _, f in squad do f.Gen += 1; f.Dead = true; Battle.Allies[f] = nil; if f.Model and f.Model.Parent then table.insert(models, f.Model) end end
    for _, u in tanks do
      if not u.Destroyed then TC.Remove(u); u.Destroyed = true end
      Battle.Tanks[u] = nil
      local k = table.find(EA.Units, u); if k then table.remove(EA.Units, k) end
      if u.Model and u.Model.Parent then table.insert(models, u.Model) end
    end
    for k = 1, 10 do
      for _, m in models do
        for _, q in m:GetDescendants() do
          if q:IsA("BasePart") or q:IsA("Decal") then q.Transparency = math.max(q.Transparency, k / 10) end
          if q:IsA("Highlight") then q.Enabled = false end
        end
      end
      task.wait(0.1)
    end
    for _, m in models do m:Destroy() end
  end)
  return true
end

-- friendly infantry fight (a light simulation: real tracers, real hits on the enemy, chance-based losses)
local FOX_YAW = math.rad(50)
local function simStep()
  local now = os.clock()
  for i = #friendlies, 1, -1 do if friendlies[i].Dead or not friendlies[i].Model.Parent then table.remove(friendlies, i) end end
  if #friendlies == 0 then return end
  local rp = Battle.ShotParams({})
  local foes = {}
  for s in Battle.Soldiers do if not s.Dead and s.Root then table.insert(foes, s) end end
  local vehicles = axisUnits(false)
  local AT = atWeapon()
  for _, f in friendlies do
    -- (men still riding a vehicle hold their fire - and turning one would drag the vehicle round with him)
    -- (Fix15: in the base camp a man is safe - TankCombat drops him from its targets, Battle.DamageSoldier spares
    --  him, and here he neither fires nor takes the incoming-fire roll. Before, enemy tanks watched sappers walk
    --  through the camp, machine-gunned them there and had them in the sights the moment they stepped out)
    if f.Root then f.InSafe = inCampMen(f.Root.Position) or nil end
    if f.Root and not f.Riding and not f.InSafe then
      local p = f.Root.Position
      local eye = p + Vector3.new(0, 1.2, 0)
      local function los(q, model)
        local h = GroundSys.Cast(eye, q - eye, rp)
        if not h then return true end
        if h.Instance:IsDescendantOf(f.Model) then return true end
        return (model and h.Instance:IsDescendantOf(model)) or (h.Position - q).Magnitude < 2
      end
      local function faceTo(q)
        local d = flat(q - p)
        if d.Magnitude <= 0.1 or f.Moving then return end
        -- (in a foxhole he turns at most FOX_YAW from the way the hole faces: further, the rifle would go through its walls)
        local sl = f.Sunk
        if sl and sl.Foxhole then
          local fc = flat(sl.CF.LookVector)
          local a = math.atan2(fc:Cross(d).Y, fc:Dot(d))
          a = math.clamp(a, -FOX_YAW, FOX_YAW)
          d = CFrame.fromAxisAngle(Vector3.yAxis, a):VectorToWorldSpace(fc)
        end
        f.Root.CFrame = CFrame.lookAt(p, p + d)
      end
      -- (reloads: an empty magazine, or the end of a reload - InfantryRoles; in a foxhole FoxholeAI starts it)
      IR.Tick(f, now, f.Sunk and f.Sunk.Foxhole)
      local down = FoxAI.Down(f)
      -- (dig-in sappers - NoFire - are builders only: they never shoot, so they never earn kill pay; they can
      --  still be hit, below. Owner, 14 Dec 2026)
      if now >= f.NextShot and not f.NoFire and not down and IR.Ready(f) then
        if f.Role == "AT" then
          local best, bd
          for _, v in vehicles do
            local d = (v.Pos - p).Magnitude
            if d < 45 and (not bd or d < bd) and los(v.Pos + Vector3.new(0, 1.5, 0), v.Model) then best, bd = v, d end
          end
          if best then
            f.NextShot = now + 9 + math.random() * 3
            faceTo(best.Pos); if not f.Moving then setPose(f, "Prep") end
            local at = best.Pos + Vector3.new(0, 1.4, 0)
            Battle.Noise(p, 50)
            if AT.HEAT then
              -- a bazooka / Panzerfaust: the rocket flies, the hit lands when it gets there
              local mz = f.Model:FindFirstChild("Muzzle", true)
              local from = mz and mz.WorldPosition or eye
              local t = (at - from).Magnitude / 70
              f.Model:SetAttribute("ShotT", workspace:GetServerTimeNow())
              IR.LauncherFired(f, 1, now)   -- (the next one readied: ReloadT; our men are kept supplied)
              Battle.Fx("Rocket", from, at, t)
              task.delay(t, function()
                if not best.Destroyed then
                  Battle.Fx("Explosion", at, Vector3.yAxis, 1.0)
                  pcall(Battle.ShellHit, best, nil, at, (at - from).Unit, AT, bd)
                end
              end)
            else
              Battle.Fx("MG", eye, at, "Spark", true, "Sec", Tracers.Color(ZoneMap.Def and ZoneMap.Def.Player, 7.62))
              task.delay(0.25, function() if not best.Destroyed then pcall(Battle.ShellHit, best, nil, at, (at - eye).Unit, AT, bd) end end)
            end
          end
        else
          -- (an SMG leader reaches 25 studs, a rifle 55; a Garand fires faster: InfantryRoles)
          local best, bd
          local reach, smg = IR.Reach(f), IR.IsSMG(f)
          for _, s in foes do
            local d = (s.Root.Position - p).Magnitude
            if d < reach and (not bd or d < bd) and los(s.Root.Position + Vector3.new(0, 0.5, 0), s.Model) then best, bd = s, d end
          end
          if not best then
            for _, v in vehicles do
              if v.Spec.Soft or v.Spec.Type == "AT" then
                local d = (v.Pos - p).Magnitude
                if d < reach and (not bd or d < bd) and los(v.Pos + Vector3.new(0, 1, 0), v.Model) then best, bd = v, d end
              end
            end
          end
          if best then
            f.NextShot = now + IR.Every(f)
            local tp = best.Root and best.Root.Position or best.Pos + Vector3.new(0, 1, 0)
            faceTo(tp); if not f.Moving then setPose(f, "Aim") end
            FoxAI.Shot(f)
            if smg then
              if best.Root then IR.Burst(f, best, bd, eye, tp) else IR.BurstSoft(f, best, eye, tp) end
            elseif best.Root then
              IR.Shot(f)
              local hit = math.random() < ((best.Pose == "Cover" or best.InBuilding) and 0.12 or 0.25)
              Battle.Fx("MG", eye, hit and tp or tp + Vector3.new(math.random() * 3 - 1.5, math.random() * 2, math.random() * 3 - 1.5), hit and "Body" or "Spark", false, "Sec", Tracers.Color(ZoneMap.Def and ZoneMap.Def.Player, 7.62))
              if hit then Battle.DamageSoldier(best, 55) end
            else
              IR.Shot(f)
              Battle.Fx("MG", eye, tp, "Spark", false, "Sec", Tracers.Color(ZoneMap.Def and ZoneMap.Def.Player, 7.62))
              if math.random() < 0.3 then
                best.Health = math.max(0, best.Health - 3); best.Model:SetAttribute("Health", math.floor(best.Health + 0.5))
                if best.Health <= 0 and best.OnDestroyed then best.OnDestroyed(best) end
              end
            end
            if not smg then Battle.Noise(p, 45) end
          elseif not f.Moving and f.Pose ~= "Idle" then setPose(f, "Idle") end
        end
      end
      -- incoming fire: every enemy gun in sight adds to the chance of being hit (a tank counts 1.5); men who
      -- have stopped and gone to ground are harder to hit
      local threat, src = 0, nil
      for _, s in foes do
        if threat >= 5 then break end
        local sd = (s.Root.Position - p).Magnitude
        if sd < 60 and los(s.Root.Position + Vector3.new(0, 0.8, 0), s.Model) then threat += IR.Threat(s, sd); src = s.Root.Position + Vector3.new(0, 0.8, 0) end
      end
      for _, v in vehicles do
        if not v.Spec.Soft and (v.Pos - p).Magnitude < 70 and los(v.Pos + Vector3.new(0, 1.5, 0), v.Model) then threat += 1.5; src = v.Pos + Vector3.new(0, 1.8, 0) end
      end
      local fox = f.Sunk and f.Sunk.Foxhole
      local chance = 0
      if threat > 0 then
        -- (a man in a foxhole ducks by FoxholeAI's rules, not at random)
        if not fox and not f.NoFire and not f.Moving and (f.Pose == "Idle" or f.Pose == "Aim") and now >= f.NextShot - 0.6 then setPose(f, math.random() < 0.5 and "Cover" or "Peek") end
        chance = math.min(0.18, 0.025 * threat) * (f.Moving and 1 or 0.6)
        if math.random() < chance then
          -- (a man in one of the player's foxholes takes a quarter, and nothing while ducked: Battle.CoverMul)
          local mul = Battle.CoverMul(f, "small")
          f.Hum:TakeDamage(45 * mul)
          if mul < 1 and workspace:GetAttribute("FoxLog") then print("[DmgLog] incoming fire on", f.Model and f.Model.Name, "-", 45 * mul, "foxhole x" .. mul, "hp", f.Hum.Health) end
          if src then Battle.Fx("MG", src, mul > 0 and p or p + Vector3.new(0, 0.9, 0), mul > 0 and "Body" or "Spark", false, "Sec", Tracers.Color(ZoneMap.Def and ZoneMap.Def.Enemy, 7.62)) end
        end
      end
      f.Threat = threat
      if fox then FoxAI.Step(f, now, threat, chance) end
    end
  end
end
task.spawn(function()
  while Kit.Alive() do
    task.wait(0.5)
    local ok, err = pcall(simStep)
    if not ok then warn("[Events] infantry: " .. tostring(err)) end
  end
end)

-- ================= ARMOURED INFANTRY ASSAULT (the Offensive order) =================
-- A carrier from camp (Squads.Support.AssaultVehicle: M3 half-track / Sd.Kfz. 251 / T-60 or T-70 with tank riders /
-- Type 94 truck or Ho-Ha) drives the squad to the spot picked, they dismount and fight there for ASSAULT_T seconds
-- - and help take the point (ZoneServer: three men at the flag count as a tank) - while the carrier covers them
-- (a tank with its own guns; a carrier with its machine gun, the truck with nothing). Then they pull out.
local ASSAULT_T = 180
local function seatRiders(u, squad)
  -- the men ride on (or in) the vehicle: on top of whatever is under each seat, held there by a weld
  local m = u.Model
  local root = m:FindFirstChild("Root") or m.PrimaryPart
  local hs = m:GetAttribute("HullSize") or Vector3.new(3, 2.5, 7)
  local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { m }
  local tank = not (u.Spec and u.Spec.Soft)
  for k, f in squad do
    -- (a tank: round the back deck; a carrier / truck: two rows down its bed)
    local row = math.floor((k - 1) / 2)
    local x = ((k - 1) % 2 == 0 and -1 or 1) * hs.X * (tank and 0.3 or 0.22)
    local zz = tank and (hs.Z * (0.12 + row * 0.12)) or (hs.Z * (0.05 + row * 0.13))
    local top = root.CFrame:PointToWorldSpace(Vector3.new(x, hs.Y + 4, zz))
    local h = workspace:Raycast(top, Vector3.new(0, -(hs.Y + 6), 0), rp)
    local at = h and h.Position or root.CFrame:PointToWorldSpace(Vector3.new(x, hs.Y * 0.7, zz))
    f.Riding = true
    f.Hum.PlatformStand = true
    for _, q in f.Model:GetDescendants() do if q:IsA("BasePart") then q.Massless = true; q.CanCollide = false end end
    f.Model:PivotTo(CFrame.lookAt(at + Vector3.new(0, 1.0, 0), at + Vector3.new(0, 1.0, 0) + root.CFrame.LookVector * (x < 0 and 1 or 1)) )
    local w = Instance.new("WeldConstraint"); w.Name = "RideWeld"; w.Part0 = root; w.Part1 = f.Root; w.Parent = f.Root
    setPose(f, "Cover")
  end
end
local function dismount(u, squad, at)
  local rpg = worldParams()
  local back = u.Root and -u.Root.CFrame.LookVector or Vector3.new(0, 0, 1)
  local right = back:Cross(Vector3.yAxis)
  for k, f in squad do
    if not f.Dead and f.Root then
      local w = f.Root:FindFirstChild("RideWeld"); if w then w:Destroy() end
      local off = (u.Pos or f.Root.Position) + back * (4 + math.floor((k - 1) / 3) * 2) + right * (((k - 1) % 3) - 1) * 2.5
      local h = workspace:Raycast(off + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), rpg)
      f.Model:PivotTo(CFrame.new((h and h.Position or off) + Vector3.new(0, 1.75, 0)))
      for _, q in f.Model:GetDescendants() do if q:IsA("BasePart") and q.Name ~= "HumanoidRootPart" then q.Massless = false end end
      f.Hum.PlatformStand = false
      f.Riding = nil
      setPose(f, "Idle")
    end
  end
end
function E.InfantryAssault(target: Vector3, owner)
  local fac = ZoneMap.Def and ZoneMap.Def.Player or "US"
  local year = ZoneMap.Def and ZoneMap.Def.Year
  local id = S.AssaultVehicle(fac, year)
  if not C.Tanks[id] then return false, "No carrier for your nation here" end
  local cp = camp()
  local sf = Kit.SupportUnits()
  local sp = spawnSpot(cp, target, {})
  if not sp then return false, "There's no way through to there from camp" end
  local d0 = flat(target - sp)
  local u = EA.Spawn(id, CFrame.new(sp) * CFrame.Angles(0, d0.Magnitude > 1 and yawOf(d0) or 0, 0), { Side = "Allied", Folder = sf })
  if not u then return false, "The carrier couldn't be brought up" end
  local name = S.AssaultName[id] or u.Short or "carrier"
  highlight(u.Model, Color3.fromRGB(110, 255, 110)); u.Model:SetAttribute("Friendly", true); u.Model:SetAttribute("Short", name)
  -- the squad: five riflemen and an anti-tank man, riding
  local squad = {}
  local rpg = worldParams()
  for k = 1, 6 do
    local f = spawnFriend(IR.RoleAt(k, 6) or (k == 3 and "AT" or "Rifleman"), CFrame.new(sp + Vector3.new(0, 4, 0)))
    table.insert(squad, f)
  end
  IR.Group(squad)
  seatRiders(u, squad)
  -- (the vehicle knocked out under them: some go down with it, the rest bail out and carry on on foot)
  local prevDie = u.OnDestroyed
  u.OnDestroyed = function(self, ...)
    for _, f in squad do if f.Riding and not f.Dead and math.random() < 0.4 then f.Hum.Health = 0 end end
    pcall(dismount, self, squad)
    if prevDie then return prevDie(self, ...) end
  end
  say("INFANTRY ASSAULT - a " .. name .. " is taking a squad up to " .. zname(math.max(ZoneMap.ZoneAt(target), 1)) .. ".")
  -- drive up to just short of the spot (on the camp side), then let them off
  local toT = flat(target - sp)
  -- (they get off a little way short, on the camp side, and go in on foot)
  local drop = target - (toT.Magnitude > 1 and toT.Unit or Vector3.zero) * 18
  drive(u, drop, toT.Magnitude > 1 and yawOf(toT) or u.Yaw)
  local t0 = os.clock()
  local tries = 0
  while Kit.Alive() and not u.Destroyed and os.clock() - t0 < 120 do
    unstick(u)
    local dist = flat(u.Pos - drop).Magnitude
    if dist < 8 then break end
    -- (its path ran out short of the spot: plan again from here, a few times, then let them off where it is)
    if u.Arrived then
      tries += 1
      if tries > 3 or dist < 20 then break end
      task.wait(1)
      drive(u, drop, toT.Magnitude > 1 and yawOf(toT) or u.Yaw)
    end
    task.wait(0.5)
  end
  if not Kit.Alive() then return true end
  if u.Destroyed then
    say("The " .. name .. " was knocked out on the way - the survivors are going in on foot!")
  else
    EA.MoveTo(u, u.Pos, u.Yaw)
    dismount(u, squad, target)
    say("The squad is off the " .. name .. " and going in!")
  end
  Battle.Text(target + Vector3.new(0, 7, 0), "Infantry assault going in", Color3.fromRGB(150, 240, 130))
  local pts = ringPoints(target, #squad)
  for k, f in squad do if not f.Dead then task.spawn(fMove, f, pts[k], true) end end
  -- three minutes: the squad fights (simStep), the carrier gives covering fire
  local soft = u.Spec and u.Spec.Soft
  local hasMG = soft and id ~= "Truck"
  local tEnd = os.clock() + ASSAULT_T
  local nextMG = 0
  while Kit.Alive() and os.clock() < tEnd do
    local any = false
    for _, f in squad do if not f.Dead then any = true break end end
    if not any then break end
    if hasMG and not u.Destroyed and os.clock() >= nextMG then
      nextMG = os.clock() + 0.45
      local eye = u.Pos + Vector3.new(0, 2.8, 0)
      local rp = Battle.ShotParams({ u.Model })
      local best, bd
      for s2 in Battle.Soldiers do
        if not s2.Dead and s2.Root then
          local dd = (s2.Root.Position - eye).Magnitude
          if dd < 70 and (not bd or dd < bd) then
            local h = workspace:Raycast(eye, s2.Root.Position - eye, rp)
            if not h or h.Instance:IsDescendantOf(s2.Model) then best, bd = s2, dd end
          end
        end
      end
      if best then
        local tp = best.Root.Position
        local hit = math.random() < ((best.Pose == "Cover" or best.InBuilding) and 0.1 or 0.22)
        Battle.Fx("MG", eye, hit and tp or tp + Vector3.new(math.random() * 3 - 1.5, math.random() * 2, math.random() * 3 - 1.5), hit and "Body" or "Spark", false, "Sec", Tracers.Color(fac, 7.92))
        Battle.Noise(eye, 60)
        if hit then Battle.DamageSoldier(best, 45) end
      end
    end
    if not u.Destroyed then unstick(u) end
    task.wait(0.15)
  end
  if not Kit.Alive() then return true end
  local left = 0
  for _, f in squad do if not f.Dead then left += 1 end end
  say(left > 0 and ("The infantry assault is pulling out (" .. left .. " of 6 men came back).") or "The infantry assault squad was wiped out.")
  -- they pull out: fade away like the Advance
  task.delay(4, function()
    local models = {}
    for _, f in squad do f.Gen += 1; f.Dead = true; Battle.Allies[f] = nil; if f.Model and f.Model.Parent then table.insert(models, f.Model) end end
    if not u.Destroyed then pcall(TC.Remove, u); u.Destroyed = true end
    Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil
    local k = table.find(EA.Units, u); if k then table.remove(EA.Units, k) end
    if u.Model and u.Model.Parent then table.insert(models, u.Model) end
    for k2 = 1, 10 do
      for _, m in models do
        for _, q in m:GetDescendants() do
          if q:IsA("BasePart") or q:IsA("Decal") then q.Transparency = math.max(q.Transparency, k2 / 10) end
        end
      end
      task.wait(0.15)
    end
    for _, m in models do if m.Parent then m:Destroy() end end
  end)
  return true
end

-- ================= UNITS: light tank support / infantry groups (the Offensive "Unit" orders) =================
-- Each commander can have up to Support Max of each out: a support tank (Support.SupportTankFor) or a group of
-- five men. Order FOLLOW (no spot): they trail his platoon; DEFEND (a spot): they go and hold it. Calling one
-- more at the limit re-tasks those already out.
-- (Support-drive fix, 6 Dec 2026: one slot pool for every tank kind - a light and a medium used to share slot 1
--  and the same spot; FOLLOW now forms up behind the platoon's REAR tank along its heading, not 12 studs behind
--  the middle of every tank it has (which put slots inside the rear wing); DEFEND stands on our side of the
--  spot facing the enemy; every spot is snapped clear of hulls, our gun positions and walls (EA.FindSpot); a
--  tank that stalls escalates instead of re-planning the same route for ever.)
local units = {}      -- list of { Kind, Owner, Order = "Follow"|"Defend", At, Tank = u, Men = { f }, Slot }
-- (the tank orders: light, medium, heavy, experimental - Support.TankUnit)
local TANK_UNIT = S.TankUnit or { LightTank = true }
local TANK_WORD = { LightTank = "LIGHT TANK", MediumTank = "MEDIUM TANK", HeavyTank = "HEAVY TANK", ExpTank = "EXPERIMENTAL TANK" }
-- (heavier tanks keep further back: overwatch over the platoon's heads)
local KIND_BACK = { LightTank = 0, MediumTank = 0, HeavyTank = 6, ExpTank = 8 }
local ROW_GAP = 12          -- studs between rows of the echelon (about 85-100 m on the map's scale)
local SIDE_GAP = 5.5        -- each side of the platoon's track
local REGOAL = 15           -- a new spot only when the wanted one has moved this far
local function unitAlive(x)
  if TANK_UNIT[x.Kind] then return x.Tank and not x.Tank.Destroyed end
  for _, f in x.Men do if not f.Dead then return true end end
  return false
end
local function ownerTanks(owner)
  local out = {}
  local sq = workspace:FindFirstChild("Squads")
  local f = sq and sq:FindFirstChild(((owner and owner.Parent) and owner or player).Name)
  if not f then return out end
  for u in Battle.Tanks do
    if u.Side == "Allied" and not u.Destroyed and u.Pos and u.Model and u.Model:IsDescendantOf(f) then table.insert(out, u) end
  end
  return out
end
function E.UnitCount(kind, owner)
  local n = 0
  for _, x in units do if x.Kind == kind and x.Owner == owner and unitAlive(x) then n += 1 end end
  return n
end
-- the spot the ones of this kind out are holding (nil: they follow, or none are out) - for +1 MORE
function E.UnitOrder(kind, owner)
  for _, x in units do
    if x.Kind == kind and x.Owner == owner and unitAlive(x) then return x.Order == "Defend" and x.At or nil end
  end
  return nil
end
-- what the HQ unit cards show (MenuClient.UnitCard): player attributes U_<kind> = how many are out, UO_<kind> =
-- their order ("" following, else the name of the point they hold)
local UNIT_KINDS = { "Infantry", "LightTank", "MediumTank", "HeavyTank", "ExpTank" }
local function syncUnits()
  for _, q in Kit.Each() do
    for _, kind in UNIT_KINDS do
      local n, ord = 0, nil
      for _, x in units do
        if x.Kind == kind and x.Owner == q and unitAlive(x) then
          n += 1
          if not ord then
            local zd = x.Order == "Defend" and x.At and ZoneMap.Data.Zones[ZoneMap.ZoneAt(x.At)]
            ord = (x.Order == "Defend" and x.At) and ((zd and zd.name) or "a point") or ""
          end
        end
      end
      if q:GetAttribute("U_" .. kind) ~= n then q:SetAttribute("U_" .. kind, n) end
      if n == 0 then ord = nil end
      if q:GetAttribute("UO_" .. kind) ~= ord then q:SetAttribute("UO_" .. kind, ord) end
    end
  end
end
-- what the support follows: the commander's own tank if he's driving one, otherwise the biggest knot of his
-- tanks out of camp (all of them when they're all home). Its heading: where the moving ones are going, or from
-- the camp toward it. Rear: the rearmost tank of the knot, measured along that heading.
local function platoonFrame(owner)
  local tk = ownerTanks(owner)
  if #tk == 0 then return nil end
  local out = {}
  for _, t in tk do if not (t.InSafe or inCamp(t.Pos)) then table.insert(out, t) end end
  local set = #out > 0 and out or tk
  local lead
  for _, t in set do if t.Possessed then lead = t end end
  if not lead then
    local bn = -1
    for _, a in set do
      local n = 0
      for _, b in set do if flat(a.Pos - b.Pos).Magnitude < 40 then n += 1 end end
      if n > bn then lead, bn = a, n end
    end
  end
  local knot, c = {}, Vector3.zero
  for _, b in set do if flat(lead.Pos - b.Pos).Magnitude < 40 then table.insert(knot, b); c += b.Pos end end
  c /= #knot
  local h = Vector3.zero
  for _, b in knot do if math.abs(b.Speed or 0) > 1 then h += Vector3.new(-math.sin(b.Yaw), 0, -math.cos(b.Yaw)) end end
  -- (all home in camp: the platoon parks BEHIND the assembly point, so camp -> platoon pointed back into the
  --  camp and put the follow slots in front of it, in its way out. At home it faces the nearest flag the
  --  enemy holds, as DEFEND does.)
  if h.Magnitude < 0.5 and #out == 0 then
    local bd
    for i = 1, ZoneMap.Count do
      if ZoneMap.Owner(i) ~= "Allied" then
        local d = flat(ZoneMap.FlagPos(i) - c)
        if d.Magnitude > 4 and (not bd or d.Magnitude < bd) then h, bd = d, d.Magnitude end
      end
    end
  end
  if h.Magnitude < 0.5 then h = flat(c - camp()) end
  if h.Magnitude < 1 then h = Vector3.new(-math.sin(lead.Yaw or 0), 0, -math.cos(lead.Yaw or 0)) end
  h = h.Unit
  local rear, wide = math.huge, 0
  local right = h:Cross(Vector3.yAxis)
  for _, b in knot do rear = math.min(rear, flat(b.Pos - c):Dot(h)); wide = math.max(wide, math.abs(flat(b.Pos - c):Dot(right))) end
  return { C = c, H = h, Right = right, Rear = c + h * rear, Y = lead.Pos.Y, Home = #out == 0, Wide = wide }
end
-- slot k of the echelon behind the platoon: pairs, one each side of its track, a row every ROW_GAP studs
function E.FollowSpot(owner, k, extraBack)
  local F = platoonFrame(owner)
  if not F then return camp(), nil end
  local row = math.floor((k - 1) / 2)
  local side = (k % 2 == 1) and -1 or 1
  local p = F.Rear - F.H * (13 + row * ROW_GAP + (extraBack or 0)) + F.Right * side * SIDE_GAP
  -- (the platoon parked at home: behind it is the back of the camp, and in front is its way out - wait on its
  --  flanks, level with it, until it moves out)
  if F.Home then p = F.C + F.Right * side * (F.Wide + 9) - F.H * row * 10 end
  return Vector3.new(p.X, F.Y, p.Z), F.H
end
-- the highest tank slot this commander has out (the mobile AA forms up behind them)
function E.TankSlots(owner)
  local n = 0
  for _, x in units do if x.Owner == owner and TANK_UNIT[x.Kind] and unitAlive(x) then n = math.max(n, x.Slot or 1) end end
  return n
end
-- DEFEND: our side of the spot, facing the nearest ground the enemy holds; side by side, 12 studs apart, the
-- second pair a little further back and out
local DEF = { { -1, 0 }, { 1, 0 }, { -2, 0.9 }, { 2, 0.9 }, { 0, 1.6 }, { -3, 1.8 }, { 3, 1.8 }, { 0, 2.8 } }
-- from a spot toward the nearest ground the enemy holds (from the camp, if he holds none)
local function enemyDir(at)
  local best, bd
  for i = 1, ZoneMap.Count do
    if ZoneMap.Owner(i) ~= "Allied" then
      local d = flat(ZoneMap.FlagPos(i) - at).Magnitude
      if d > 4 and (not bd or d < bd) then best, bd = i, d end
    end
  end
  local h = best and flat(ZoneMap.FlagPos(best) - at) or flat(at - camp())
  return h.Magnitude > 0.1 and h.Unit or Vector3.new(0, 0, -1)
end
local function defendSpot(at, k)
  local h = enemyDir(at)
  local o = DEF[(k - 1) % #DEF + 1]
  return at + h:Cross(Vector3.yAxis) * o[1] * 6 - h * o[2] * 7, h
end
-- infantry groups holding one spot: each on its own patch, side by side across the enemy's way in (the
-- first on the spot, then left, right, and a little back) - five groups sent to one point used to share one
-- 6-12 stud ring, 25 men on top of each other (16 Dec 2026)
local INF_SPREAD = { { 0, 0 }, { -1, 0.3 }, { 1, 0.3 }, { -2, 0.8 }, { 2, 0.8 } }
local INF_GAP = 16
-- where unit x should be right now (the raw spot; snapped clear by unitStep)
local function unitGoal(x)
  local k = x.Slot or 1
  if x.Order == "Defend" and x.At then
    if TANK_UNIT[x.Kind] then return defendSpot(x.At, k) end
    -- (infantry: round the spot itself, or a patch beside it when other groups hold it too)
    local i, n = 0, 0
    for _, y in units do
      if y ~= x and not TANK_UNIT[y.Kind] and y.Owner == x.Owner and y.Order == "Defend" and y.At == x.At and unitAlive(y) then
        n += 1
        if (y.Slot or 0) < k then i += 1 end
      end
    end
    if n == 0 then return x.At, nil end
    local h = enemyDir(x.At)
    local o = INF_SPREAD[i % #INF_SPREAD + 1]
    local p = x.At + h:Cross(Vector3.yAxis) * o[1] * INF_GAP - h * o[2] * INF_GAP
    local hit = workspace:Raycast(p + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), worldParams())
    return hit and hit.Position or p, h
  end
  if TANK_UNIT[x.Kind] then return E.FollowSpot(x.Owner, k, KIND_BACK[x.Kind]) end
  -- infantry groups walk on the platoon's flanks, a little behind its rear
  local F = platoonFrame(x.Owner)
  if not F then return camp(), nil end
  local side = (k % 2 == 1) and -1 or 1
  local p = F.Rear - F.H * 8 + F.Right * side * (15 + math.floor((k - 1) / 2) * 6)
  return Vector3.new(p.X, F.Y, p.Z), F.H
end
-- the spots the other support tanks have taken (so two never snap onto the same ground)
local function takenSpots(x)
  local t = {}
  for _, y in units do
    if y ~= x and TANK_UNIT[y.Kind] and y.Tank and not y.Tank.Destroyed and y.Goal then table.insert(t, { Pos = y.Goal, Yaw = y.GoalYaw or 0 }) end
  end
  return t
end
-- stalled: 8 s without getting anywhere -> re-plan along the path-finder's own waypoints (no short cuts);
-- 16 s -> a different spot; 24 s -> back off, swing away, and plan again
local function unitUnstick(x, u)
  local now = os.clock()
  if u.Destroyed or not u.EvGoal then return end
  if (u.Arrived and not u.RetryGoal) or (u.MakeWayUntil or 0) > now or u.Yielding then u.EvLast, u.EvT = u.Pos, now return end
  if flat(u.Pos - u.EvLast).Magnitude > 4 then u.EvLast, u.EvT, u.EvTries = u.Pos, now, 0 return end
  if now - u.EvT < 8 then return end
  u.EvT = now
  u.EvTries = (u.EvTries or 0) + 1
  if u.EvTries == 1 then
    u.NoPullUntil = now + 20
    EA.MoveTo(u, u.EvGoal, u.EvYaw); u.Arrived = false
  elseif u.EvTries == 2 then
    x.Bump = (x.Bump or 0) + 1; x.Goal = nil
  else
    u.ReverseUntilE = now + 1.5; u.RevTurn = math.random() < 0.5 and 1 or -1; u.NoPullUntil = now + 20
    u.EvTries = 0
  end
end
local function unitStep(x)
  if not unitAlive(x) then return end
  local goal, face = unitGoal(x)
  if TANK_UNIT[x.Kind] then
    local u = x.Tank
    local now = os.clock()
    unitUnstick(x, u)
    -- (pulling aside for a platoon tank, or repositioning after a hit from the flank: let it finish)
    if (u.MakeWayUntil or 0) > now then return end
    if u.RelocT and now - u.RelocT < 25 then return end
    local yaw = (face and face.Magnitude > 0.5) and yawOf(face) or u.Yaw
    local far = not x.Raw or flat(goal - x.Raw).Magnitude > REGOAL
    if far or not x.Goal then
      -- (snapped clear of hulls, our gun positions and walls; a stalled tank's `Bump` widens the search)
      local spot = EA.FindSpot(u, goal, yaw, takenSpots(x), 10 + (x.Bump or 0) * 6) or goal
      x.Raw = goal
      if not x.Goal or flat(spot - x.Goal).Magnitude > 3 then
        x.Goal, x.GoalYaw = spot, yaw
        drive(u, spot, yaw)
      end
    elseif u.Arrived and not u.Path and not u.RetryGoal and flat(x.Goal - u.Pos).Magnitude > 6 then
      drive(u, x.Goal, x.GoalYaw)
    end
    local st = (u.MakeWayUntil or 0) > now and "Giving way" or (u.Arrived and not u.Path) and (x.Order == "Defend" and "Holding" or "Following") or (u.Yielding and "Giving way") or "Moving up"
    if u.Model:GetAttribute("State") ~= st and u.Model:GetAttribute("State") ~= "Repositioning" then u.Model:SetAttribute("State", st) end
  else
    local coverR = x.Order == "Defend" and 25 or 20
    -- (a man down in a foxhole stays while it's within coverR of the group's spot, a shell hole within 18)
    sendMen(x.Men, goal, coverR, function(f) return f.Sunk and flat(f.Sunk.Pos - goal).Magnitude < (f.Sunk.Foxhole and coverR + 2 or 18) end, 25)
  end
end
function E.RetaskUnits(kind, owner, at)
  local n = 0
  for _, x in units do
    if x.Kind == kind and x.Owner == owner and unitAlive(x) then
      n += 1
      x.Order = at and "Defend" or "Follow"; x.At = at; x.Goal = nil; x.Raw = nil; x.Bump = nil
      if x.Men then for _, f in x.Men do f.Gen += 1; f.Moving = false end end
      -- (a tank backing off after a hit from the flank sat out every order for 25 s: the new one wins)
      if x.Tank then x.Tank.RelocT = nil end
    end
  end
  -- (every goal set first, so groups sharing the new spot each take their own patch of it)
  for _, x in units do
    if x.Kind == kind and x.Owner == owner and unitAlive(x) then pcall(unitStep, x) end
  end
  pcall(syncUnits)
  return n
end
-- (spots tanks were set down on in the last 20 s: two called back to back used to appear inside each other)
local recentSpawns = {}
function E.CallUnit(kind, at, owner)
  local fac = ZoneMap.Def and ZoneMap.Def.Player or "US"
  local cp = camp()
  local goalFor = at or cp
  local sf = Kit.SupportUnits()
  -- a free slot: one pool for every tank kind (a light and a medium used to both be slot 1, on the same spot)
  local used = {}
  local tankKind = TANK_UNIT[kind] ~= nil
  for _, x in units do
    if x.Owner == owner and unitAlive(x) and ((TANK_UNIT[x.Kind] ~= nil) == tankKind) then used[x.Slot or 0] = true end
  end
  local slot = 1; while used[slot] do slot += 1 end
  local x = { Kind = kind, Owner = owner, Order = at and "Defend" or "Follow", At = at, Slot = slot, Men = {} }
  if TANK_UNIT[kind] then
    local id = S.SupportTankFor(kind, fac, ZoneMap.Def and ZoneMap.Def.Year)
    if not (id and C.Tanks[id]) then return false, "No " .. (TANK_WORD[kind] or "tank"):lower() .. " in reserve here" end
    local now = os.clock()
    for i = #recentSpawns, 1, -1 do if now - recentSpawns[i].T > 20 then table.remove(recentSpawns, i) end end
    local taken = {}
    for _, r in recentSpawns do table.insert(taken, r.P) end
    local sp = spawnSpot(cp, goalFor, taken, true)
    if not sp then return false, "No way out of camp for it" end
    table.insert(recentSpawns, { P = sp, T = now })
    local d0 = flat(goalFor - sp)
    local u = EA.Spawn(id, CFrame.new(sp) * CFrame.Angles(0, d0.Magnitude > 1 and yawOf(d0) or 0, 0), { Side = "Allied", Folder = sf })
    if not u then return false, "The " .. (TANK_WORD[kind] or "tank"):lower() .. " couldn't be brought up" end
    highlight(u.Model, Color3.fromRGB(110, 255, 110)); u.Model:SetAttribute("Friendly", true)
    u.Model:SetAttribute("SupportUnit", kind)     -- (ZoneServer: a support tank counts at the flag)
    u.Buyer = owner
    u.Convoy = true          -- (EnemyArmor: road manners - Convoy, KeepOut)
    x.Tank = u
    say((TANK_WORD[kind] or "TANK") .. " - a " .. (u.Short or id) .. (at and " is moving up to hold the point." or " is falling in with your platoon."))
  else
    local rpg = worldParams()
    for k = 1, 5 do
      local off = Vector3.new(((k - 1) % 3 - 1) * 3, 0, math.floor((k - 1) / 3) * 3)
      local h = workspace:Raycast(cp + off + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), rpg)
      local f = spawnFriend(IR.RoleAt(k, 5) or (k == 3 and "AT" or "Rifleman"), CFrame.lookAt(h and h.Position or cp + off, goalFor))
      table.insert(x.Men, f)
    end
    IR.Group(x.Men)
    say("INFANTRY - a group of five" .. (at and " is going up to hold the point." or " is following your tanks."))
  end
  table.insert(units, x)
  pcall(unitStep, x)
  pcall(syncUnits)
  return true
end
task.spawn(function()
  while Kit.Alive() do
    task.wait(3)
    for i = #units, 1, -1 do
      local x = units[i]
      if not unitAlive(x) or not (x.Owner and x.Owner.Parent) then
        table.remove(units, i)
      else
        local ok, err = pcall(unitStep, x)
        if not ok then warn("[Events] unit: " .. tostring(err)) end
      end
    end
    pcall(syncUnits)
  end
end)
-- (a new front: what was out stays behind)
local function clearUnits()
  for _, x in units do
    if x.Tank and x.Tank.Model then
      if not x.Tank.Destroyed then pcall(TC.Remove, x.Tank); x.Tank.Destroyed = true end
      Battle.Tanks[x.Tank] = nil; Battle.TankByModel[x.Tank.Model] = nil
      local k = table.find(EA.Units, x.Tank); if k then table.remove(EA.Units, k) end
      x.Tank.Model:Destroy()
    end
  end
  table.clear(units)
end

-- ================= director =================
-- what's running now (the admin panel can stack several at once; the director only ever starts one)
local runningEv = {}
-- (challenge, Support.Locks.ProjectZ) an enemy bombing run - an air strike, a carpet bombing, an air raid - that a
-- commander comes through without losing a single one of the tanks he had out when it began
local BOMBING_RUN = { CAS = true, Carpet = true, CarpetLight = true, CarpetHeavy = true, AirRaid = true }
local function tanksOutOf(q)
  local sq = workspace:FindFirstChild("Squads"); sq = sq and sq:FindFirstChild(q.Name)
  local out = {}
  if not sq then return out end
  for u in Battle.Tanks do if u.Side == "Allied" and not u.Destroyed and u.Model and u.Model:IsDescendantOf(sq) then table.insert(out, u) end end
  return out
end
local function start(name, stack)
  if (active and not stack) or not E[name] then return false end
  -- (weather: no enemy aircraft take off into grounded weather, now or within 120 s)
  if BOMBING_RUN[name] then
    local gw = airGrounded(120)
    if gw then print("[Events] " .. name .. " grounded by the weather (" .. gw .. ")"); return false, gw end
  end
  if not active then active = name; Kit.EventActive = name end
  runningEv[name] = (runningEv[name] or 0) + 1
  local g = eventGen
  print(string.format("[Events] %s / %s: %s", player.Name, ZoneMap.Area, name))
  local before
  if BOMBING_RUN[name] then
    before = {}
    for _, q in Kit.Each() do before[q] = tanksOutOf(q) end
  end
  task.spawn(function()
    local ok, res = pcall(E[name], g)
    if before and ok and res ~= false then
      task.delay(6, function()      -- (the last bombs still falling)
        if g ~= eventGen then return end
        for q, list in before do
          if q.Parent and #list > 0 then
            local lost = false
            for _, u in list do if u.Destroyed then lost = true break end end
            if not lost then
              for _, u2 in Profiles.UnlockProgress(q, "RaidSurvived", 1) or {} do
                local dd = S.ById[u2]
                if dd then Feed:FireClient(q, 0, "UNLOCKED: " .. dd.Name:upper() .. " - it's in your Support menu now") end
              end
            end
          end
        end
      end)
    end
    if not ok then warn("[Events] " .. name .. ": " .. tostring(res)) end
    if ok and res == false then print("[Events] " .. name .. " couldn't run here (no target)") end
    if g == eventGen and runningEv[name] then
      runningEv[name] -= 1
      if runningEv[name] <= 0 then runningEv[name] = nil end
    end
    -- (the "active" event is whichever is still going, if any)
    if active == name and not runningEv[name] then active = next(runningEv) end
    Kit.EventActive = active
  end)
  return true
end
local function eligible()
  return ZoneMap.Def and not ZoneMap.Def.Tutorial and not ZoneMap.Cleared() and not active
end
local function roll(half)
  if not eligible() then return end
  local hits = {}
  -- (weather: grounded now or within 120 s - the air events don't roll, and their chance isn't handed on)
  local hasAir = ZoneMap.Def and ENEMY_AIR[ZoneMap.Def.Enemy] ~= nil and not airGrounded(120)
  for name, c in CHANCE do
    -- (an enemy with no air force here never rolls an air event)
    if (not c.Full or half % 2 == 0) and math.random() < c.P and (hasAir or not AIR_EVENTS[name]) then table.insert(hits, name) end
  end
  if #hits > 0 then
    local first = hits[math.random(#hits)]
    start(first)
    -- now and then two at once: a second, different event joins a few seconds later (an Air Raid is already
    -- everything at once - it never gets a partner, and is never one)
    if first ~= "AirRaid" and math.random() < DOUBLE_CHANCE then
      local rest = {}
      for name, c in CHANCE do
        if name ~= first and name ~= "AirRaid" and (not c.Full or half % 2 == 0) and (hasAir or not AIR_EVENTS[name]) then table.insert(rest, name) end
      end
      if #rest > 0 then
        local second = rest[math.random(#rest)]
        local g = eventGen
        task.delay(4 + math.random() * 8, function()
          if g == eventGen and not ZoneMap.Cleared() and runningEv[first] then start(second, true) end
        end)
      end
    end
  end
end
ZoneMap.Changed:Connect(function()
  eventGen += 1
  table.clear(runningEv)
  active = nil
  Kit.EventActive = nil
  for _, id in { "art", "cas", "convoy", "inv", "adv", "carpet", "raid", "wx" } do ui("BannerEnd", id) end
  ui("RouteEnd", "convoy"); ui("RouteEnd", "adv")
  table.clear(turnedBack)
  for _, f in friendlies do Battle.Allies[f] = nil; if f.Model then f.Model:Destroy() end end
  table.clear(friendlies)
  pcall(clearUnits)
end)
task.spawn(function()
  local last
  while Kit.Alive() do
    task.wait(2)
    local half = math.floor(workspace:GetServerTimeNow() / (DN.CYCLE / 2))
    if last == nil then last = half end      -- (no roll the moment you join)
    if half ~= last then last = half; roll(half) end
  end
end)
-- ================= weather announcer =================
-- (owner, 10 Dec 2026; Weather Events Proposal 1.3) B = the boundary (12:00 / 00:00, or a scheduled override):
-- B - 105 s the card + feed line with a 60 s countdown to the blend; B - 45 s the card without a clock while it
-- blends; B + 75 s gone. Only a change of CLASS is announced (Clear -> Overcast is just the light changing).
-- A change nobody could see coming (the admin pinned the weather) gets the card at once, without a countdown.
-- (Pin: the WeatherOverride already announced through the instant path. A pin is announced once while it
--  stands, however many steps see the change; a new WeatherOverride value, or a move to another front, clears it.)
local wx = { Pending = nil, Last = nil, Done = nil, Pin = nil, PinWarned = nil }
local function wxEnd() if wx.Pending then ui("BannerEnd", "wx") end; wx.Pending = nil end
local function wxAnnounce(fid, fromS, toS, B, t)
  local title, sub, col, feed = FL.BannerFor(fid, fromS, toS)
  wx.Pending = { B = B, Title = title, Sub = sub, Col = col, Stage = 1, To = FL.ClassOf(toS) }
  local left = B - 45 - t
  if left > 1 then
    ui("Banner", "wx", title, sub, col, math.ceil(left))
  else
    wx.Pending.Stage = 2
    ui("Banner", "wx", title, sub, col)
  end
  say(feed)
  print(string.format("[Events] %s / %s: weather %s -> %s (%s)", player.Name, tostring(fid), FL.ClassOf(fromS), FL.ClassOf(toS), title))
end
local function wxStep()
  if workspace:GetAttribute("FidOff_Weather") or not ZoneMap.Def or ZoneMap.Def.Tutorial then wxEnd(); wx.Last = nil return end
  local t = workspace:GetServerTimeNow()
  local fid, row = WX.Front()
  if not fid then return end
  local cur = FL.Gameplay(fid, t, row)
  local p = wx.Pending
  -- (a change coming up replaces whatever card is up: a scheduled one can follow straight after an instant one)
  local B, fc, tc, fs, ts = FL.NextChange(fid, t, row)
  -- (the same boundary within a second counts as the same change: compared exactly, float wobble in B re-announced it)
  local function same(x) return x ~= nil and math.abs(x - B) < 1 end
  if B and fc ~= tc and t >= B - 105 and t < B + 30 and not same(wx.Done) and not (p and same(p.B)) then
    wx.Done = B
    wxAnnounce(fid, fs, ts, B, t)
  elseif wx.Last and cur.Class ~= wx.Last and not (p and p.To == cur.Class) then
    -- (pinned by the admin / a test: no warning was possible. Replaces any card still up.)
    local pin = workspace:GetAttribute("WeatherOverride")
    if pin == nil or wx.Pin ~= pin then
      wx.Pin = pin
      local A, Bs, mix = FL.StateAt(row, fid, t)
      local dom = mix < 0.5 and A or Bs
      wxAnnounce(fid, { Class = wx.Last }, dom, t + 45, t)
    elseif not wx.PinWarned then
      -- (the same pin seen changing again: say so once, so the cause shows in the Output, but no second card)
      wx.PinWarned = true
      warn(string.format("[Events] weather: %s already announced for pin %s (was %s) - not repeated", cur.Class, tostring(pin), tostring(wx.Last)))
    end
  elseif p then
    if p.Stage == 1 and t >= p.B - 45 then p.Stage = 2; ui("Banner", "wx", p.Title, p.Sub, p.Col) end
    if t >= p.B + 75 then wxEnd() end
  end
  wx.Last = cur.Class
end
task.spawn(function()
  while Kit.Alive() do
    task.wait(2)
    local ok, err = pcall(wxStep)
    if not ok then warn("[Events] weather: " .. tostring(err)) end
  end
end)
ZoneMap.Changed:Connect(function() wx.Pending = nil; wx.Last = nil; wx.Done = nil; wx.Pin = nil; wx.PinWarned = nil end)
Kit.Bind(workspace:GetAttributeChangedSignal("WeatherOverride"), function() wx.Pin = nil; wx.PinWarned = nil; task.defer(function() pcall(wxStep) end) end)
-- admin panel
-- (admin: a carpet raid of a chosen weight)
function E.CarpetLight(g) return E.Carpet(g, "Light") end
function E.CarpetHeavy(g) return E.Carpet(g, "Heavy") end
function E.Start(name)
  -- (the admin panel: events stack - summon as many as you like, on top of whatever's running)
  if not E[name] then return false, "unknown event" end
  if ZoneMap.Cleared() then return false, "this front is already cleared" end
  if BOMBING_RUN[name] then
    local gw = airGrounded(120)
    if gw then return false, "Enemy aircraft are grounded by the weather (" .. gw .. ")" end
  end
  local before = runningEv[name] or 0
  start(name, true)
  task.wait(0.25)
  if (runningEv[name] or 0) <= before then return false, name .. " couldn't run here - deploy your platoon first" end
  return true, name
end
function E.Stop()
  eventGen += 1
  local was = E.Active()
  table.clear(runningEv)
  active = nil
  Kit.EventActive = nil
  for _, id in { "art", "cas", "convoy", "inv", "adv", "carpet", "raid" } do ui("BannerEnd", id) end
  ui("RouteEnd", "convoy"); ui("RouteEnd", "adv")
  return was
end
function E.Active()
  -- every event running, with a count where one's stacked ("AirRaid x2 + Artillery")
  local parts = {}
  for n, c in runningEv do table.insert(parts, c > 1 and (n .. " x" .. c) or n) end
  table.sort(parts)
  return #parts > 0 and table.concat(parts, " + ") or nil
end
if game:GetService("RunService"):IsStudio() then
  Kit.Folder:GetAttributeChangedSignal("ForceEvent"):Connect(function()
    local n = Kit.Folder:GetAttribute("ForceEvent")
    if typeof(n) == "string" and n ~= "" then
      Kit.Folder:SetAttribute("ForceEvent", nil)
      -- (a weather class: pins the weather for the whole server, like the admin panel)
      if FL.Classes[string.upper(n)] then workspace:SetAttribute("WeatherOverride", string.upper(n)) return end
      start(n, true)
    end
  end)
end
-- (dig-in sappers, SessionKit.DigIn, 14 Dec 2026: friendly riflemen who never count toward a capture; and the enemy
--  air's target pick, for its Studio test)
function E.SpawnHelper(role, cf) local f = spawnFriend(role, cf); f.NoCapture = true; return f end
function E.MoveMan(f, pos, run) fMove(f, pos, run) end
E.SetPose = setPose
E.Camp = camp
function E.CasPick() return casTarget() end
return E
