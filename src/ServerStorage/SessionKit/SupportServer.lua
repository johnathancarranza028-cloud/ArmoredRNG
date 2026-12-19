--[[
	SupportServer (session) — what the player calls in with MANPOWER in the field (ReplicatedStorage.Squads.Support).
	  SupportCmd:FireServer("Use", id, pos, dir?)
	  Defensive
	    MGNest     sandbagged MG: rakes enemy infantry (and trucks) within 80 studs; a soft target the enemy can kill
	    ATGun      the nation's towed AT gun, dug in where placed (an Allied unit run by EnemyArmor/TankCombat)
	    AAGun      a 40 mm Bofors-pattern AA gun and crew: shoots at enemy aircraft (AirWar) within ~400 studs
	    MobileAA   the nation's self-propelled AA half-track: rolls out of camp, keeps a little behind your tanks
	               and shoots at enemy aircraft (an Allied soft vehicle driven by EnemyArmor)
	  Offensive
	    Recon      a spotter circles the zone 60 s: everything in it is marked and fed to the platoon
	    Strafe     a fighter rakes a 64-stud line, flying in from the player's side
	    Bomb       three heavy bombs on the spot (blast, buildings, roof hits on tanks)
	    Artillery  16 shells over ~10 s scattered across a 24-stud circle
	Emplacements go only in ground you hold (or the base camp); strikes anywhere on the map. Supplies are
	taken when the order is accepted. Cooldowns are published as player attributes CD_<id> (server time).
]]
local Kit = require(script.Parent.Kit)
local TextCase = require(game.ReplicatedStorage.Squads:WaitForChild("TextCase"))   -- UTF-8-aware upper (accented place names)
local Tracers = require(game.ReplicatedStorage.Squads:WaitForChild("Tracers"))
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local EA = require(script.Parent.EnemyArmor)
-- (our gun positions: every self-driving tank of ours drives round them - support-drive fix, 6 Dec 2026)
local KeepOut = require(script.Parent.KeepOut)
-- (dig-in defences, slice 1, 14 Dec 2026: the tank pits and camouflage nets your sappers build - SessionKit.DigIn)
local DigIn = require(script.Parent.DigIn)
local Profiles = require(game.ServerStorage.Profiles)
local Catalog = require(game.ReplicatedStorage.Squads.TankCatalog)
local S = require(game.ReplicatedStorage.Squads.Support)
local Destruction = require(script.Parent.Destruction)
local AirWar = require(script.Parent.AirWar)
local Fighters = require(script.Parent.Fighters)
-- (weather, owner 10 Dec 2026: the air calls are grounded in fog, sandstorms, storms and snowstorms)
local Weather = require(script.Parent.Weather)
local FL = require(game.ReplicatedStorage.Squads:WaitForChild("FrontLight"))
local CS = game:GetService("CollectionService")
local Cmd = game.ReplicatedStorage.Squads:WaitForChild("SupportCmd")
local Feed = game.ReplicatedStorage.Squads:WaitForChild("SupplyFeed")
local RunService = game:GetService("RunService")
local player = Kit.Player

local folder = Instance.new("Folder"); folder.Name = "Support_" .. Kit.UserId; folder.Parent = workspace
local nests, guns, aaGuns = {}, {}, {}
local vehicles = {}      -- the self-propelled AA out: vehicles.MobileAA / vehicles.HeavyAA
local inAir = {}

-- (a party: each member calls in support with his own Supplies and cooldowns; `current` is whoever's order
-- is being handled - his replies go to him, the battle's news to everyone)
local current = nil
local function say(t) if current then Feed:FireClient(current, 0, t) else Kit.FireAll(Feed, 0, t) end end
local function now() return workspace:GetServerTimeNow() end
local function onCD(id) local who = current or player; return (who:GetAttribute("CD_" .. id) or 0) > now() end
local Ranks = require(game.ReplicatedStorage.Squads:WaitForChild("Ranks"))
local function setCD(id, s, who) who = who or current or player; who:SetAttribute("CD_" .. id, now() + s * Ranks.CooldownMul(who:GetAttribute("Rebirths") or 0)) end
-- (a party's defences go further: double for two, double + 1 for three - Ranks.MaxFor)
local function maxOf(def) local who = current or player; return Ranks.MaxFor(def, who:GetAttribute("Rebirths") or 0, #Kit.Each()) end
-- offensive support is each member's own: "already under way" is per commander
local function airKey(id, who) return id .. "_" .. (who or current or player).UserId end
-- the self-propelled AA / fighter cover out, of one kind (a party may have several)
local mobileKey = nil      -- (the key spawnMobile files the next vehicle under)
local function flat(v) return Vector3.new(v.X, 0, v.Z) end

-- what the world is made of (not units, men, markers or players)
local function worldParams()
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local A = Battle.Area()
	local ex = { workspace:FindFirstChild("Squads"), folder, A and A:FindFirstChild("Zones") }
	local en = workspace:FindFirstChild("Enemies_" .. Kit.UserId); if en then table.insert(ex, en) end
	for _, p in game:GetService("Players"):GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
	local fx = workspace:FindFirstChild("ClientFX"); if fx then table.insert(ex, fx) end
	rp.FilterDescendantsInstances = ex
	return rp
end
local function groundBelow(p: Vector3, up: number?)
	local h = workspace:Raycast(p + Vector3.new(0, up or 3, 0), Vector3.new(0, -((up or 3) + 8), 0), worldParams())
	return h
end
local function skyDrop(p: Vector3)
	-- a shell or bomb coming down: the first thing it meets from above (a roof, a tree, the street)
	return workspace:Raycast(Vector3.new(p.X, p.Y + 120, p.Z), Vector3.new(0, -160, 0), worldParams())
end
local function clearFor(p: Vector3, size: Vector3, yaw: number)
	local op = Kit.OP(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = worldParams().FilterDescendantsInstances
	local cf = CFrame.new(p + Vector3.new(0, size.Y / 2 + 0.35, 0)) * CFrame.Angles(0, yaw, 0)
	for _, q in workspace:GetPartBoundsInBox(cf, size, op) do if q.CanCollide and q.Transparency < 1 then return false end end
	return true
end
local function yawOf(v) return math.atan2(-v.X, -v.Z) end
-- which way the enemy is: toward the nearest enemy-held zone's flag
local function threatYaw(p: Vector3)
	local best, bd
	for i = 1, ZoneMap.Count do
		if ZoneMap.Owner(i) ~= "Allied" then
			local d = flat(ZoneMap.FlagPos(i) - p).Magnitude
			if d > 4 and (not bd or d < bd) then best, bd = i, d end
		end
	end
	if best then return yawOf(flat(ZoneMap.FlagPos(best) - p)) end
	return 0
end
local function axisTanks()
	local t = {}
	for u in Battle.Tanks do if u.Side == "Axis" and not u.Destroyed then table.insert(t, u) end end
	return t
end

-- ================= Defensive =================
local function part(props, parent)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.CollisionGroup = Kit.U
	for k, v in props do p[k] = v end
	p.Parent = parent
	return p
end
-- the nest: a copy of the shared template (the placement ghost on the client shows the same model)
local NEST = game.ReplicatedStorage.Squads:WaitForChild("SupportModels"):WaitForChild("MGNest")
local function buildNest(p: Vector3, yaw: number)
	local m = NEST:Clone()
	local base = CFrame.new(p) * CFrame.Angles(0, yaw, 0)
	m:PivotTo(base)
	for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.CollisionGroup = Kit.U end end
	m:SetAttribute("Side", "Allied"); m:SetAttribute("Support", true)
	m.Parent = folder
	return m, m.PrimaryPart, base * CFrame.new(0, 1.3, -0.9)
end

local function killNest(u)
	if u.Destroyed then return end
	u.Destroyed = true
	Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil
	Battle.Fx("Explosion", u.Pos + Vector3.new(0, 1, 0), Vector3.yAxis, 2.5)
	Battle.Text(u.Pos + Vector3.new(0, 3.5, 0), "Our MG nest has been knocked out!", Color3.fromRGB(255, 150, 110))
	for _, q in u.Model:GetDescendants() do
		if q:IsA("BasePart") then
			if q.Name == "Sandbag" then q.Color = q.Color:Lerp(Color3.fromRGB(40, 36, 30), 0.6); if math.random() < 0.4 then q:Destroy() end
			elseif q.Name ~= "Root" then q.Anchored = false; q.CanCollide = true; q.AssemblyLinearVelocity = Vector3.new(math.random(-8, 8), 14, math.random(-8, 8)) end
		end
	end
	u.Model:SetAttribute("Destroyed", true)
	-- the gunner goes down with it
	if u.Gunner and u.Gunner.Parent then
		u.Gunner:SetAttribute("Pose", "Dead")
		local g = u.Gunner
		task.delay(12, function() if g.Parent then g:Destroy() end end)
	end
	task.delay(40, function() if u.Model then u.Model:Destroy() end end)
end

-- the nest's gunner: one of your own men, kneeling behind the gun (animated by SoldierAnim like any soldier,
-- so he lives in the session's soldier folder); he turns with the gun and goes down with the nest
local GUNNER_TPL = { USSR = "USSR", Germany = "Germany", US = "USSR", UK = "UK", Japan = "Japan", France = "France", Hungary = "Germany" }
local function gunnerCF(u, look: Vector3)
	local f = Vector3.new(look.X, 0, look.Z); f = f.Magnitude > 0.05 and f.Unit or Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))
	local at = u.SwivelPos - f * 2.0 + Vector3.new(0, 0.68, 0)
	return CFrame.lookAt(at, at + f)
end
local function addGunner(u)
	local T = game.ServerStorage:FindFirstChild("EnemyTemplates"); if not T then return end
	local fac = ZoneMap.Def and ZoneMap.Def.Player or "USSR"
	local ft = T:FindFirstChild(GUNNER_TPL[fac] or "USSR") or T:FindFirstChild("USSR")
	local src = ft and ft:FindFirstChild("Rifleman"); if not src then return end
	local g = src:Clone(); g.Name = "NestGunner"
	for _, q in g:GetDescendants() do
		if q:IsA("BasePart") then q.CanCollide = false; q.CanTouch = false; q.CollisionGroup = Kit.U end
	end
	local hum = g:FindFirstChildOfClass("Humanoid")
	if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff end
	local hrp = g:FindFirstChild("HumanoidRootPart"); if hrp then hrp.Anchored = true end
	g:SetAttribute("Friendly", true); g:SetAttribute("Pose", "Peek"); g:SetAttribute("Role", "Gunner")
	g:PivotTo(gunnerCF(u, Vector3.new(-math.sin(u.Yaw), 0, -math.cos(u.Yaw))))
	g.Parent = workspace:FindFirstChild("Enemies_" .. Kit.UserId) or u.Model
	u.Gunner = g
end
-- Our gun positions in the base camp are in the safe zone, like the tanks there (owner, 6 Dec 2026): nothing
-- targets or damages them (InSafe: Battle.ShellHit / Explode / DamageTank, TankCombat and EnemyServer target
-- lists), and the AT gun and MG nest hold their fire as the platoon does (TankCombat.step, nestStep). The AA gun
-- still shoots at aircraft. They used to be shelled in the camp by enemy tanks 90-115 studs out. Emplacements
-- never move, so this is decided once, when one is placed. A small label over the gun says so (seen within 70 studs).
local function campSafe(u)
	if not (u and u.Pos and EA.InCamp and EA.InCamp(u.Pos) == true) then return false end
	u.InSafe = true
	local m = u.Model
	if not m then return true end
	m:SetAttribute("Safe", true)
	local at = u.Root or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	if at then
		local aa = table.find(aaGuns, u) ~= nil
		local bb = Instance.new("BillboardGui"); bb.Name = "SafeTag"
		bb.Size = UDim2.fromOffset(aa and 140 or 170, 22); bb.StudsOffsetWorldSpace = Vector3.new(0, (u.HullSize and u.HullSize.Y or 2) + 3 + ((aa or table.find(nests, u)) and 0 or 1.5), 0)   -- (the AT gun's a little higher: clear of the camp sign)
		bb.MaxDistance = 70; bb.LightInfluence = 0; bb.AlwaysOnTop = false; bb.Adornee = at
		local f = Instance.new("TextLabel"); f.Size = UDim2.fromScale(1, 1)
		f.BackgroundColor3 = Color3.fromRGB(22, 48, 28); f.BackgroundTransparency = 0.2
		f.Font = Enum.Font.GothamBold; f.TextSize = 12; f.TextColor3 = Color3.fromRGB(176, 236, 160)
		f.Text = aa and "SAFE · ANTI-AIR ONLY" or "SAFE · HOLDING FIRE"
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 4); c.Parent = f
		local st = Instance.new("UIStroke"); st.Color = Color3.fromRGB(96, 150, 84); st.Thickness = 1; st.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; st.Parent = f
		f.Parent = bb; bb.Parent = m
	end
	return true
end
local function placeNest(p: Vector3, yaw: number)
	local m, root, pivot = buildNest(p, yaw)
	local spec = { Name = "MG nest", Short = "MG nest", Soft = true, Static = true, Type = "Emplacement", Health = 140, Faction = "" }
	local u = { Model = m, Root = root, Pos = p, Yaw = yaw, Pitch = 0, Speed = 0, Side = "Allied", Health = 140, MaxHealth = 140,
		Spec = spec, HullSize = Vector3.new(4.6, 1.5, 4.6), EyeH = 1.3, TurretYaw = 0, RingC0 = CFrame.identity, Short = "MG nest", Index = 0,
		Known = {}, Visible = {}, Arrived = true, Static = true, TankId = "MGNest",
		Muzzle = pivot, Aim = yaw, NextFire = 0 }
	u.OnDestroyed = killNest
	m:SetAttribute("Health", 140); m:SetAttribute("MaxHealth", 140)
	Battle.Tanks[u] = true; Battle.TankByModel[m] = u
	local sw = m:FindFirstChild("Swivel")
	u.SwivelPos = sw and sw:GetPivot().Position or (CFrame.new(p) * CFrame.Angles(0, yaw, 0) * CFrame.new(0.15, 1.07, -1.3)).Position
	pcall(addGunner, u)
	table.insert(nests, u)
	KeepOut.Add(u, p, 3.6, { Crew = true, Model = m })
	campSafe(u)
	return u
end

-- ================= anti-aircraft =================
-- a man of yours standing (or kneeling) on the ground at cf, animated like any soldier
local function addCrewman(parentModel, cf: CFrame, pose: string, enemy: boolean?)
	local T = game.ServerStorage:FindFirstChild("EnemyTemplates"); if not T then return end
	local fac = ZoneMap.Def and (enemy and ZoneMap.Def.Enemy or ZoneMap.Def.Player) or "USSR"
	local ft = T:FindFirstChild(GUNNER_TPL[fac] or "USSR") or T:FindFirstChild("USSR")
	local src = ft and ft:FindFirstChild("Rifleman"); if not src then return end
	local g = src:Clone(); g.Name = "AACrew"
	for _, q in g:GetDescendants() do
		if q:IsA("BasePart") then q.CanCollide = false; q.CanTouch = false; q.CollisionGroup = Kit.U end
	end
	local hum = g:FindFirstChildOfClass("Humanoid")
	if hum then hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None; hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff end
	local hrp = g:FindFirstChild("HumanoidRootPart"); if hrp then hrp.Anchored = true end
	if not enemy then g:SetAttribute("Friendly", true) end
	g:SetAttribute("Pose", pose or "Idle"); g:SetAttribute("Role", "Gunner")
	g:PivotTo(cf + Vector3.new(0, 1.76, 0))
	g.Parent = workspace:FindFirstChild("Enemies_" .. Kit.UserId) or parentModel
	return g
end
local AA_TPL = game.ReplicatedStorage.Squads:WaitForChild("SupportModels"):WaitForChild("AAGun")
-- the gun pit: a ring of sandbags three high round the gun (open at the back, where the crew and the ammunition
-- come in), the ready-use ammunition boxes stacked inside against the wall. A bag that would run into anything
-- already there (a wall, a tree, a ring the map already has) is left out. Skipped where the map has built one.
local BAG_COLS = { Color3.fromRGB(118, 104, 76), Color3.fromRGB(106, 94, 68), Color3.fromRGB(126, 112, 82) }
local function gunPit(m, base: CFrame)
	local pit = Instance.new("Model"); pit.Name = "Pit"
	local op = OverlapParams.new(); op.FilterType = Enum.RaycastFilterType.Exclude
	local ex = { m }
	for _, n in { "Squads", "SupportFX", "HatchCrew", "GunCrews", "AACrews" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
	for _, p in game:GetService("Players"):GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
	local en = workspace:FindFirstChild("Enemies_" .. Kit.UserId); if en then table.insert(ex, en) end
	op.FilterDescendantsInstances = ex
	op.RespectCanCollide = false
	-- (a map pit already here: leave it be)
	local nearBags = workspace:GetPartBoundsInRadius(base.Position, 8, op)
	local bagN = 0
	for _, q in nearBags do if q.Name == "Bag" or (q.Parent and q.Parent.Name == "Sandbags") then bagN += 1 end end
	if bagN >= 6 then pit:Destroy() return end
	local R, N = 6.1, 38
	local placed = {}
	for layer = 0, 2 do
		for i = 0, N - 1 do
			local a = (i + (layer % 2) * 0.5) / N * math.pi * 2
			-- the way in, at the back (+Z of the gun's frame)
			if math.abs(math.atan2(math.sin(a), math.cos(a))) > math.rad(150) then continue end
			local r = R - layer * 0.12
			local cf = base * CFrame.Angles(0, a, 0) * CFrame.new(0, 0.25 + layer * 0.42, -r) * CFrame.Angles(0, math.rad(90), 0)
			local size = Vector3.new(0.95, 0.42, 0.6)
			local g = workspace:Raycast(cf.Position + Vector3.new(0, 3, 0), Vector3.new(0, -8, 0), (function() local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.FilterDescendantsInstances = ex; return rp end)())
			local gy = g and g.Position.Y or base.Position.Y
			cf = cf - Vector3.new(0, cf.Position.Y - (gy + 0.21 + layer * 0.42), 0)
			if #workspace:GetPartBoundsInBox(cf, size * 0.9, op) > 0 then continue end
			local b = Instance.new("Part"); b.Name = "Bag"; b.Size = size; b.CFrame = cf
			b.Color = BAG_COLS[(i + layer) % 3 + 1]; b.Material = Enum.Material.Fabric
			b.Anchored = true; b.CanCollide = true; b.CanTouch = false; b.CanQuery = false; b.CastShadow = true
			b.TopSurface = Enum.SurfaceType.Smooth; b.BottomSurface = Enum.SurfaceType.Smooth
			b.Parent = pit
			table.insert(placed, b)
		end
	end
	-- the ready-use ammunition: two stacks of boxes against the inside of the wall, either side of the gun
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			local cf = base * CFrame.new(s * 4.3, 0.3 + (k == 2 and 0.6 or 0), 1.6 + (k == 1 and 0.9 or 0) - (k == 2 and 0.45 or 0)) * CFrame.Angles(0, math.rad(s * 70), 0)
			local size = Vector3.new(1.3, 0.6, 0.75)
			if #workspace:GetPartBoundsInBox(cf, size * 0.9, op) > 0 then continue end
			local b = Instance.new("Part"); b.Name = "AmmoBox"; b.Size = size; b.CFrame = cf
			b.Color = Color3.fromRGB(78, 84, 60); b.Material = Enum.Material.WoodPlanks
			b.Anchored = true; b.CanCollide = true; b.CanTouch = false; b.CanQuery = false
			b.Parent = pit
		end
	end
	pit.Parent = m
	return pit
end
local function killAA(u)
	if u.Destroyed then return end
	u.Destroyed = true
	Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil
	Battle.Fx("Explosion", u.Pos + Vector3.new(0, 1.5, 0), Vector3.yAxis, 3)
	Battle.Text(u.Pos + Vector3.new(0, 4, 0), "Our AA gun has been knocked out!", Color3.fromRGB(255, 150, 110))
	local m = u.Model
	m:SetAttribute("Destroyed", true); m:SetAttribute("AimDir", nil)
	CS:RemoveTag(m, "AAMount")
	-- the mount is torn off its pedestal and the gun is blackened
	local yj = m.Root:FindFirstChild("AAYawJoint")
	if yj then yj:Destroy() end
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Color = q.Color:Lerp(Color3.fromRGB(30, 28, 26), 0.6)
			if q:GetAttribute("AAMount") then q.CanCollide = true; q.AssemblyLinearVelocity = Vector3.new(math.random(-6, 6), 12, math.random(-6, 6)) end
		end
	end
	for _, g in u.Crew or {} do
		if g.Parent then g:SetAttribute("Pose", "Dead"); task.delay(12, function() if g.Parent then g:Destroy() end end) end
	end
	task.delay(40, function() if m.Parent then m:Destroy() end end)
end
-- weight "Light" | "Heavy": the nation's light or heavy AA gun (Support.AAEmplacement)
local function placeAA(p: Vector3, yaw: number, weight: string?)
	weight = weight or "Light"
	local fac = ZoneMap.Def and ZoneMap.Def.Player or "US"
	local mname, gunId, gname = S.AAEmplacementFor(weight, fac, ZoneMap.Def and ZoneMap.Def.Year)
	local SMOD = game.ReplicatedStorage.Squads.SupportModels
	local m = (SMOD:FindFirstChild(mname) or AA_TPL):Clone()
	m:SetAttribute("TankId", mname)
	local base = CFrame.new(p) * CFrame.Angles(0, yaw, 0)
	m:PivotTo(base)
	for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.CollisionGroup = Kit.U; q.CanQuery = true end end
	m:SetAttribute("Side", "Allied"); m:SetAttribute("Support", true); m:SetAttribute("Traverse", 1.5)
	m:SetAttribute("CrewFaction", ZoneMap.Def and ZoneMap.Def.Player or "US")
	m.Parent = folder
	pcall(gunPit, m, base)
	CS:AddTag(m, "AAMount")
	local H = weight == "Heavy" and 240 or 160
	local spec = { Name = gname or "AA gun", Short = gname or "AA gun", Soft = true, Static = true, Type = "Emplacement", Health = H, Faction = "" }
	local u = { Model = m, Root = m.Root, Pos = p, Yaw = yaw, Pitch = 0, Speed = 0, Side = "Allied", Health = H, MaxHealth = H,
		Spec = spec, HullSize = weight == "Heavy" and Vector3.new(7, 3, 9) or Vector3.new(5.5, 2.4, 7), EyeH = 2, TurretYaw = 0, RingC0 = CFrame.identity, Short = gname or "AA gun", Index = 0,
		Known = {}, Visible = {}, Arrived = true, Static = true, TankId = mname, Gun = S.AAGuns[gunId] or S.AAGuns.Bofors, NextFire = 0, Weight = weight }
	if weight == "Heavy" then u.Gun = table.clone(u.Gun); u.Gun.Range = math.floor(u.Gun.Range * 1.35) end
	u.Rounds = u.Gun.Clip
	u.OnDestroyed = killAA
	m:SetAttribute("Health", H); m:SetAttribute("MaxHealth", H)
	Battle.Tanks[u] = true; Battle.TankByModel[m] = u
	-- the crew are drawn and animated on each client (AACrewClient: the layer on the gun, the loader with the
	-- clips), in our own uniform
	u.Crew = {}
	m:SetAttribute("CrewFaction", ZoneMap.Def and ZoneMap.Def.Player or "US")
	table.insert(aaGuns, u)
	-- (the sandbag ring is 6.1 studs out, a bag thick; the crew work inside it)
	KeepOut.Add(u, p, weight == "Heavy" and 7.2 or 6.8, { Crew = true, Model = m })
	campSafe(u)
	return u
end

-- ================= the enemy's flak =================
-- Two or three AA guns of the enemy's dug in round the points they hold, well back from the front (a point
-- named for its AA emplacement first). They fire at YOUR aircraft - strafers, dive bombers, the recon plane,
-- carpet bombers - and can bring them down before they've done their job. Your tanks can knock them out.
local enemyAA = {}
local function enemyFolder()
	local sq = workspace:FindFirstChild("Squads")
	local f = sq and sq:FindFirstChild("_Axis_" .. Kit.UserId)
	return f or folder
end
local function killEnemyAA(u, shooter)
	if u.Destroyed then return end
	u.Destroyed = true
	Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil
	Battle.Fx("Explosion", u.Pos + Vector3.new(0, 1.5, 0), Vector3.yAxis, 3)
	Battle.Text(u.Pos + Vector3.new(0, 4, 0), (u.Short or "Flak gun") .. " destroyed!", Color3.fromRGB(150, 240, 130))
	for _, q in Kit.Each() do pcall(Profiles.Award, q, 120, "Flak gun destroyed") end
	local m = u.Model
	m:SetAttribute("Destroyed", true); m:SetAttribute("AimDir", nil)
	CS:RemoveTag(m, "AAMount")
	local yj = m.Root:FindFirstChild("AAYawJoint"); if yj then yj:Destroy() end
	for _, q in m:GetDescendants() do
		if q:IsA("BasePart") then
			q.Color = q.Color:Lerp(Color3.fromRGB(30, 28, 26), 0.6)
			if q:GetAttribute("AAMount") then q.CanCollide = true; q.AssemblyLinearVelocity = Vector3.new(math.random(-6, 6), 12, math.random(-6, 6)) end
		end
	end
	for _, g in u.Crew or {} do
		if g.Parent then g:SetAttribute("Pose", "Dead"); task.delay(12, function() if g.Parent then g:Destroy() end end) end
	end
	task.delay(60, function() if m.Parent then m:Destroy() end end)
end
local function placeEnemyAA(p: Vector3, yaw: number)
	-- (the enemy's own light AA gun: the German 3.7 cm Flak 36, the Soviet 61-K, the American quad .50;
	--  1940 France the 40 mm Bofors pattern)
	local ef = ZoneMap.Def and ZoneMap.Def.Enemy or "Germany"
	local mname, gunId, gname = S.AAEmplacementFor("Light", ef, ZoneMap.Def and ZoneMap.Def.Year)
	local m = (game.ReplicatedStorage.Squads.SupportModels:FindFirstChild(mname) or AA_TPL):Clone()
	m:SetAttribute("TankId", mname)
	local base = CFrame.new(p) * CFrame.Angles(0, yaw, 0)
	m:PivotTo(base)
	for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.CollisionGroup = Kit.U; q.CanQuery = true end end
	local name = gname or S.EnemyAAName[ef] or "Flak gun"
	m.Name = "EnemyAA"
	m:SetAttribute("Side", "Axis"); m:SetAttribute("Traverse", 1.5); m:SetAttribute("Short", name)
	m.Parent = enemyFolder()
	pcall(gunPit, m, base)
	CS:AddTag(m, "AAMount")
	local H = 150
	local spec = { Name = name, Short = name, Soft = true, Static = true, Type = "Emplacement", Health = H, Faction = ef }
	local u = { Model = m, Root = m.Root, Pos = p, Yaw = yaw, Pitch = 0, Speed = 0, Side = "Axis", Health = H, MaxHealth = H,
		Spec = spec, HullSize = Vector3.new(5.5, 2.4, 7), EyeH = 2, TurretYaw = 0, RingC0 = CFrame.identity, Short = name, Index = 0,
		Known = {}, Visible = {}, Arrived = true, Static = true, TankId = "EnemyAA", Gun = S.AAGuns[gunId] or S.AAGuns.Bofors, NextFire = 0 }
	u.Rounds = u.Gun.Clip
	u.OnDestroyed = killEnemyAA
	m:SetAttribute("Health", H); m:SetAttribute("MaxHealth", H)
	Battle.Tanks[u] = true; Battle.TankByModel[m] = u
	-- (the crew: drawn and animated on each client, AACrewClient, in the enemy's uniform)
	u.Crew = {}
	m:SetAttribute("CrewFaction", ef)
	table.insert(enemyAA, u)
	return u
end
local function clearEnemyAA()
	for _, u in enemyAA do
		if not u.Destroyed then u.Destroyed = true; Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil end
		for _, g in u.Crew or {} do g:Destroy() end
		if u.Model then u.Model:Destroy() end
	end
	table.clear(enemyAA)
end
local TankNav = require(game.ServerStorage.Combat.TankNav)
local function deployEnemyAA()
	clearEnemyAA()
	if not ZoneMap.Def or ZoneMap.Def.Tutorial or not Kit.Alive() then return end
	local Z = Battle.Area() and Battle.Area():FindFirstChild("Zones")
	local ca = Z and (Z:FindFirstChild("CampAssembly") or Z:FindFirstChild("RallyPoint"))
	local home = ca and ca.Position or Vector3.zero
	-- a map's built AA emplacements (AASite markers - a sandbagged gun pit) get the gun first, set in the pit
	local want = ZoneMap.Count >= 15 and 3 or 2
	local placed = 0
	local taken = {}
	for _, s in Battle.Area() and Battle.Area():GetDescendants() or {} do
		if s:IsA("BasePart") and s.Name == "AASite" and placed < want then
			local z = ZoneMap.ZoneAt(s.Position)
			if z > 0 and not ZoneMap.Data.Zones[z].home and ZoneMap.Owner(z) ~= "Allied" then
				local _, yaw = s.CFrame:ToOrientation()
				if pcall(placeEnemyAA, s.Position, yaw) then placed += 1; taken[z] = true end
			end
		end
	end
	local cands = {}
	for i = 1, ZoneMap.Count do
		local zd = ZoneMap.Data.Zones[i]
		if not zd.home and not taken[i] and ZoneMap.Owner(i) ~= "Allied" then
			local named = (zd.name or ""):lower():find("aa") ~= nil or (zd.id or ""):lower():find("aa") ~= nil
			local front = ZoneMap.CanOrder(i, "Allied")
			table.insert(cands, { i = i, score = (named and 1000 or 0) + (front and -300 or 0) + flat(ZoneMap.FlagPos(i) - home).Magnitude + math.random() * 60 })
		end
	end
	table.sort(cands, function(a, b) return a.score > b.score end)
	for _, c in cands do
		if placed >= want then break end
		local flag = ZoneMap.FlagPos(c.i)
		for _ = 1, 16 do
			local a, r = math.random() * math.pi * 2, 8 + math.random() * 14
			local q = flag + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
			local g = groundBelow(q + Vector3.new(0, 4, 0), 8)
			if g and g.Normal.Y > 0.9 and math.abs(g.Position.Y - flag.Y) < 3 and not TankNav.InRiver(g.Position, 3) then
				local yaw = yawOf(flat(home - g.Position))
				if clearFor(g.Position, Vector3.new(6, 1.8, 7.5), yaw) then
					local ok = pcall(placeEnemyAA, g.Position, yaw)
					if ok then placed += 1 end
					break
				end
			end
		end
	end
end
-- the enemy's own self-propelled AA (Flakpanzer, ZSU / GAZ-AA quad Maxim, M16 half-track, Type 98 on a
-- truck): one - two on a big map - out among his armour, holding a point behind the front and shooting at
-- your aircraft; an armoured unit like any other, so your tanks can hunt it down
local function deployEnemyMobileAA()
	if not ZoneMap.Def or ZoneMap.Def.Tutorial or not Kit.Alive() then return end
	local ef = ZoneMap.Def.Enemy or "Germany"
	local id = S.AAVehicle("MobileAA", ef, ZoneMap.Def.Year)
	if not id or not Catalog.Tanks[id] then return end
	local Z = Battle.Area() and Battle.Area():FindFirstChild("Zones")
	local ca = Z and (Z:FindFirstChild("CampAssembly") or Z:FindFirstChild("RallyPoint"))
	local home = ca and ca.Position or Vector3.zero
	-- (behind his front: the points he holds that you can't order onto yet, the deepest first)
	local cands = {}
	for i = 1, ZoneMap.Count do
		local zd = ZoneMap.Data.Zones[i]
		if not zd.home and ZoneMap.Owner(i) ~= "Allied" then
			table.insert(cands, { i = i, score = (ZoneMap.CanOrder(i, "Allied") and -400 or 0) + flat(ZoneMap.FlagPos(i) - home).Magnitude + math.random() * 80 })
		end
	end
	table.sort(cands, function(a, b) return a.score > b.score end)
	local want = ZoneMap.Count >= 15 and 2 or 1
	local made = 0
	for _, c in cands do
		if made >= want then break end
		local flag = ZoneMap.FlagPos(c.i)
		for _ = 1, 12 do
			local a, r = math.random() * math.pi * 2, 10 + math.random() * 16
			local g = groundBelow(flag + Vector3.new(math.cos(a) * r, 4, math.sin(a) * r), 8)
			if g and g.Normal.Y > 0.9 and not TankNav.InRiver(g.Position, 3) then
				local yaw = yawOf(flat(home - g.Position))
				if clearFor(g.Position, Vector3.new(5, 2, 8), yaw) then
					local u = EA.Spawn(id, CFrame.new(g.Position + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, yaw, 0), { Side = "Axis", Zone = c.i })
					if u then
						local m = u.Model
						local name = S.AAName[id] or u.Short
						u.Short = name; m:SetAttribute("Short", name); m:SetAttribute("Type", "SPAA")
						u.AAKind = "MobileAA"
						u.Gun = S.AAGuns[S.AAGunFor[id]] or S.AAGuns.Quad50
						u.Rounds = u.Gun.Clip; u.NextFire = 0
						m:SetAttribute("Traverse", (u.Gun.Cal or 20) >= 70 and 0.8 or (u.Gun.Flak and 1.4 or 2.2))
						CS:AddTag(m, "AAMount")
						u.MobileEnemyAA = true
						table.insert(enemyAA, u)
						made += 1
						break
					end
				end
			end
		end
	end
end
-- (once the battle is laid out, and again on every new front: once per arrival - it used to run from load and
--  again from the start-up Changed, so the enemy AA could be placed twice)
ZoneMap.OnArrive(function()
	task.wait(12)
	if Kit.Alive() then pcall(deployEnemyAA); local ok, err = pcall(deployEnemyMobileAA); if not ok then warn("[Support] enemy mobile AA: " .. tostring(err)) end end
end)

-- the mobile AA: out of the camp, then station-keeping a little behind the middle of your platoon
local function campPos()
	local Z = Battle.Area() and Battle.Area():FindFirstChild("Zones")
	local a = Z and (Z:FindFirstChild("CampAssembly") or Z:FindFirstChild("RallyPoint"))
	return a and (a.Position - Vector3.new(0, a.Size.Y / 2, 0)) or Vector3.zero
end
-- (in a party, the platoon of whoever bought it)
local function myTanks(owner)
	local out = {}
	if owner and not (owner.Parent and Kit.IsMember(owner)) then owner = nil end
	local f = workspace:FindFirstChild("Squads") and workspace.Squads:FindFirstChild((owner or player).Name)
	if not f then return out end
	for u in Battle.Tanks do
		if u.Side == "Allied" and not u.Destroyed and u.Pos and u.Model and u.Model:IsDescendantOf(f) then table.insert(out, u) end
	end
	return out
end
local function aaFolder()
	local sq = workspace:FindFirstChild("Squads")
	if not sq then sq = Instance.new("Folder"); sq.Name = "Squads"; sq.Parent = workspace end
	local f = sq:FindFirstChild("_SupportAA_" .. Kit.UserId)
	if not f then f = Instance.new("Folder"); f.Name = "_SupportAA_" .. Kit.UserId; f.Parent = sq end
	return f
end
local function removeMobile(u)
	local k = table.find(EA.Units, u); if k then table.remove(EA.Units, k) end
	Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil
end
local function spawnMobile(kind, forceId)
	kind = kind or "MobileAA"
	local fac = ZoneMap.Def and ZoneMap.Def.Player or "US"
	local id = forceId or S.AAVehicle(kind, fac, ZoneMap.Def and ZoneMap.Def.Year)
	if not id then return nil, "Your nation has no self-propelled AA" end
	local home = campPos()
	local g = groundBelow(home, 6); if g then home = g.Position end
	local tk = myTanks(current)
	local d = Vector3.new(0, 0, -1)
	if #tk > 0 then local c = Vector3.zero; for _, t in tk do c += t.Pos end; c /= #tk; d = flat(c - home); d = d.Magnitude > 1 and d.Unit or Vector3.new(0, 0, -1) end
	-- (open ground clear of every hull: it used to be set down right on the camp assembly, inside the platoon)
	home = EA.FindSpot(nil, home, math.atan2(-d.X, -d.Z), nil, 24) or home
	local u = EA.Spawn(id, CFrame.lookAt(home, home + d), { Side = "Allied", Folder = aaFolder() })
	if not u then return nil, "Couldn't bring it up" end
	local m = u.Model
	local name = S.AAName[id] or u.Short
	u.Short = name; m:SetAttribute("Short", name)
	u.AAKind = kind
	m:SetAttribute("Friendly", true); m:SetAttribute("State", "Driving"); m:SetAttribute("Type", "SPAA")
	m:SetAttribute("CrewFaction", fac)
	m:SetAttribute("Lights", workspace:GetAttribute("Night") == true)
	u.Gun = S.AAGuns[S.AAGunFor[id]] or S.AAGuns.Quad50
	if kind == "HeavyAA" then u.Gun = table.clone(u.Gun); u.Gun.Range = math.floor(u.Gun.Range * 1.35) end
	u.Rounds = u.Gun.Clip; u.NextFire = 0
	m:SetAttribute("Traverse", (u.Gun.Cal or 20) >= 70 and 0.8 or (u.Gun.Flak and 1.4 or 2.2))
	CS:AddTag(m, "AAMount")
	local hl = Instance.new("Highlight"); hl.Name = "SupportHL"; hl.FillTransparency = 1; hl.OutlineColor = Color3.fromRGB(120, 200, 255)
	hl.DepthMode = Enum.HighlightDepthMode.Occluded; hl.Adornee = m; hl.Parent = m
	local prev = u.OnDestroyed
	u.OnDestroyed = function(self, shooter)
		if self.Destroyed then return end
		if prev then prev(self, shooter) end
		m:SetAttribute("AimDir", nil); CS:RemoveTag(m, "AAMount")
		local h2 = m:FindFirstChild("SupportHL"); if h2 then h2:Destroy() end
		m:SetAttribute("ScrapValue", nil); m:SetAttribute("ScrapName", nil)
		say("Our " .. name .. " has been knocked out!")
		removeMobile(self)
		if vehicles[self.VKey or kind] == self then vehicles[self.VKey or kind] = nil end
		task.delay(45, function() if m.Parent then m:Destroy() end end)
	end
	u.VKey = mobileKey or kind
	u.Buyer = current     -- (it keeps with this commander's tanks)
	u.Convoy = true       -- (EnemyArmor: road manners - Convoy, KeepOut)
	vehicles[u.VKey] = u
	return u
end
local EvMod
local function followStep(u, now)
	if u.Destroyed or now < (u.NextFollow or 0) then return end
	u.NextFollow = now + 2
	-- (pulling aside for a platoon tank: let it finish)
	if (u.MakeWayUntil or 0) > now then return end
	-- (Convoy.MakeWay labels it "Giving way" while it pulls aside; back to its own label after)
	if u.Model and u.Model:GetAttribute("State") == "Giving way" then u.Model:SetAttribute("State", "Driving") end
	EvMod = EvMod or require(script.Parent.Events)
	-- the row behind the support tanks in the echelon trailing the platoon (Events.FollowSpot): the light AA
	-- on one side of the track, the heavy gun on the other, a little further back. (It used to aim 20 studs
	-- behind the middle of every platoon tank, which put it in among the rear wing.)
	local row = math.floor(EvMod.TankSlots(u.Buyer) / 2) + 1
	local k = row * 2 + (u.AAKind == "HeavyAA" and 2 or 1)
	local goal, h = EvMod.FollowSpot(u.Buyer, k, u.AAKind == "HeavyAA" and 6 or 2)
	local face = h and math.atan2(-h.X, -h.Z) or u.Yaw
	if u.FollowRaw and u.FollowGoal and flat(goal - u.FollowRaw).Magnitude < 15 then
		-- (where it was going still stands: only a nudge if it stopped short)
		if u.Arrived and not u.Path and not u.RetryGoal and flat(u.FollowGoal - u.Pos).Magnitude > 6 then pcall(EA.MoveTo, u, u.FollowGoal, face) end
		return
	end
	u.FollowRaw = goal
	local spot = EA.FindSpot(u, goal, face, nil, 12) or goal
	if not u.FollowGoal or flat(spot - u.FollowGoal).Magnitude > 3 then
		u.FollowGoal = spot
		pcall(EA.MoveTo, u, spot, face)
	end
end
-- one AA gun's turn: pick the nearest enemy aircraft it can reach, lead it by the shell's time of flight,
-- traverse onto it, and fire (clips for the 37 / 40 mm, four barrels at a time for the quad .50). Whether a
-- round hits is the spread at that range against the aircraft's size - harder against a fast crossing target.
local function aaStep(u, now)
	if u.Destroyed or not u.Model or not u.Model.Parent then return end
	local G = u.Gun
	local m = u.Model
	local rootCF = u.Root.CFrame
	local origin = (rootCF * CFrame.new(0, 2.2, 0)).Position
	local best, bd, beff
	-- (ours shoot at the enemy's aircraft; the enemy's flak at ours)
	-- (the layers stay on the plane they're tracking unless another is clearly closer: in a tight bomber
	--  formation every plane is about as far as the next, and swapping between them meant the layers were
	--  forever getting back on to a new one and hardly ever fired)
	for _, pl in AirWar.Active(u.Side == "Axis" and "Allied" or "Axis") do
		local d = (pl.P - origin).Magnitude
		local eff = d - (pl == u.AATarget and 60 or 0)
		-- (a fighter on a deck run, low and flat out, is across and gone before light flak can get on to it)
		local skim = pl.Fighter and not G.Prox and pl.LowUntil and os.clock() < pl.LowUntil
		if not skim and d < G.Range and pl.P.Y > origin.Y + 6 and (not beff or eff < beff) then best, bd, beff = pl, d, eff end
	end
	-- (own fields for the AA crew: a mobile AA vehicle is also an armour unit, whose driving / ground-combat
	--  code uses Target / NextFire / Rounds for itself - sharing them meant the 4M and friends never fired)
	if not best then
		u.AATarget = nil
		if m:GetAttribute("AimDir") then m:SetAttribute("AimDir", nil) end
		return
	end
	if best ~= u.AATarget then u.AATarget = best; u.TgtSince = now end
	local tof = bd / G.Speed
	local aimP = AirWar.Where(best, now - best.T0 + tof)
	local dir = (aimP - origin).Unit
	local last = m:GetAttribute("AimDir")
	if typeof(last) ~= "Vector3" or last:Dot(dir) < 0.9995 then m:SetAttribute("AimDir", dir) end
	-- (the layers need a moment to get on to it)
	if now - u.TgtSince < (G.Flak and 1.1 or 0.7) or now < (u.AANext or 0) then return end
	local group = G.Group or (G.Flak and 1 or 4)
	u.AANext = now + group / G.Rate
	u.AARounds = (u.AARounds or G.Clip) - group
	-- (a single-shot heavy gun has no clip: the next round still waits the full rate - Reload 0 used to
	--  let the 76 / 88 fire every tick)
	if u.AARounds <= 0 then
		u.AARounds = G.Clip
		local rl = math.max(G.Reload or 0, group / G.Rate)
		u.AANext = now + rl
		-- (the crew's reload: the loader's animation runs for this long)
		if (G.Reload or 0) > 0 then m:SetAttribute("AAReload", workspace:GetServerTimeNow() + rl) end
	end
	m:SetAttribute("AAShot", workspace:GetServerTimeNow())
	local _, _, pcf = S.AAMount(m, dir, rootCF)
	local mz = S.AAMuzzles(m)
	local speedK = 1 + math.clamp(best.V.Magnitude / 120, 0, 1.5) * 0.5
	-- (a four-engined bomber is a big target: ~30 m of wing)
	local size = best.Size or (best.MaxHP >= 200 and 14 or best.MaxHP > 150 and 10 or 4)
	local rounds = {}
	for _ = 1, group do
		u.Barrel = (u.Barrel or 0) + 1
		local from = (pcf and #mz > 0) and (pcf * mz[(u.Barrel - 1) % #mz + 1]) or origin
		local a = math.rad(G.Spread) * speedK * math.sqrt(math.random())
		local th = math.random() * 2 * math.pi
		local rdir = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(a * math.cos(th), a * math.sin(th), 0)).LookVector
		local miss = bd * math.tan(a)
		local hit = miss < size
		local to = hit and (aimP + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * size * 0.6) or (from + rdir * (bd + (G.Flak and 0 or 90)))
		table.insert(rounds, { from, to, G.Flak == true })
		if hit then
			best.HitBy = "AA"
			if AirWar.Hit(best, G.Dmg) then break end
		elseif G.Flak and miss < size * (G.Prox or 1.8) then
			-- a near burst: splinters
			best.HitBy = "AA"
			if AirWar.Hit(best, G.Dmg * (G.ProxDmg or 0.25)) then break end
		end
	end
	Battle.Fx("SupportPlane", "AAFire", m, G.Cal, rounds)
	Battle.Noise(origin, 90)
end

local function placeGun(p: Vector3, yaw: number)
	local fac = ZoneMap.Def and ZoneMap.Def.Player or "Germany"
	local id = S.ATGunFor[fac] or "Pak38"
	local u = EA.Spawn(id, CFrame.new(p) * CFrame.Angles(0, yaw, 0), { Side = "Allied", Folder = Kit.SupportUnits(), Threat = Vector3.new(-math.sin(yaw), 0, -math.cos(yaw)) })
	if u then
		table.insert(guns, u)
		-- (the gun, its spread trail and the two men behind the shield)
		KeepOut.Add(u, p, 4.6, { Crew = true, Model = u.Model })
		campSafe(u)
	end
	return u
end

-- the MG nests' gunners: nearest enemy man (or truck) in sight within 80 studs, short bursts
local MG_RANGE = 80
local function nestStep(u, t)
	if u.Destroyed or t < u.NextFire then return end
	if u.InSafe then return end      -- in the base camp: safe, and holding its fire like the tanks there
	local from = u.Muzzle.Position
	local rp = Battle.ShotParams({ u.Model })
	local best, bd
	for s in Battle.Soldiers do
		if not s.Dead and s.Root then
			local d = (s.Root.Position - from).Magnitude
			if d < MG_RANGE and (not bd or d < bd) then
				local h = workspace:Raycast(from, s.Root.Position - from, rp)
				if not h or Battle.SoldierFromPart(h.Instance) == s then best, bd = s, d end
			end
		end
	end
	if not best then
		for _, v in axisTanks() do
			if v.Spec and v.Spec.Soft then
				local aim = v.Pos + Vector3.new(0, 1.4, 0)
				local d = (aim - from).Magnitude
				if d < MG_RANGE and (not bd or d < bd) then
					local h = workspace:Raycast(from, aim - from, rp)
					if not h or Battle.UnitFromPart(h.Instance) == v then best, bd = v, d end
				end
			end
		end
	end
	if not best then u.NextFire = t + 0.6 return end
	u.NextFire = t + 1.5 + math.random() * 0.6
	local target = best
	local function aimPt() return target.Root and target.Root.Position + Vector3.new(0, 0.2, 0) or (target.Pos + Vector3.new(0, 1.4, 0)) end
	-- swing the gun round
	local sw = u.Model:FindFirstChild("Swivel")
	local want = CFrame.lookAt(u.Muzzle.Position, aimPt())
	if sw and sw.PrimaryPart then sw:PivotTo(want) end
	-- the gunner swings round behind it, and comes up to fire
	if u.Gunner and u.Gunner.Parent then
		u.Gunner:PivotTo(gunnerCF(u, want.LookVector))
		u.Gunner:SetAttribute("Pose", "Aim")
		u.Gunner:SetAttribute("ShotT", workspace:GetServerTimeNow())
		local g = u.Gunner
		task.delay(1.3, function() if g.Parent and not u.Destroyed then g:SetAttribute("Pose", "Peek") end end)
	end
	Battle.Noise(from, 70)
	task.spawn(function()
		for i = 1, 8 do
			if u.Destroyed or (target.Dead or target.Destroyed) then break end
			local muzzle = want * Vector3.new(0, 0.02, -1.6)
			local dir = (aimPt() - muzzle).Unit
			local r = math.rad(1.3) * math.sqrt(math.random()); local a = math.random() * 2 * math.pi
			dir = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(r * math.cos(a), r * math.sin(a), 0)).LookVector
			local hit = workspace:Raycast(muzzle, dir * (MG_RANGE + 10), rp)
			local to = hit and hit.Position or muzzle + dir * (MG_RANGE + 10)
			local hk = hit and "Spark" or "None"
			if workspace:GetAttribute("NestLog") then print("[NestLog] hit", hit and hit.Instance:GetFullName() or "nothing", "target", target.Model and target.Model.Name) end
			if hit then
				local s = Battle.SoldierFromPart(hit.Instance)
				local v = not s and Battle.UnitFromPart(hit.Instance)
				if s then Battle.DamageSoldier(s, 42); hk = "Body"
				elseif v and v.Side ~= "Allied" and v.Spec and v.Spec.Soft and not v.Spec.BulletProof and not v.Destroyed then
					v.Health = math.max(0, v.Health - 2.5); v.Model:SetAttribute("Health", math.floor(v.Health + 0.5))
					if v.Health <= 0 and v.OnDestroyed then v.OnDestroyed(v) end
				end
			end
			Battle.Fx("MG", muzzle, to, hk, i == 1, "Sec", Tracers.Color(ZoneMap.Def and ZoneMap.Def.Player, 7.62))
			task.wait(0.09)
		end
	end)
end

-- ================= Offensive =================
-- (strikes never hurt our own tanks or emplacements: the pilots and gunners know where they are)
local BOMB = { Name = "250 kg bomb", Cal = 250, Pen = 70, Drop = 0, Dmg = 95, HE = 3, HEAT = true }
local LIGHT_BOMB = { Name = "100 kg bomb", Cal = 100, Pen = 40, Drop = 0, Dmg = 60, HE = 2, HEAT = true }
local HEAVY_BOMB = { Name = "1000 kg bomb", Cal = 500, Pen = 110, Drop = 0, Dmg = 150, HE = 4.5, HEAT = true }
local SHELL = { Name = "105 mm shell", Cal = 105, Pen = 32, Drop = 0, Dmg = 42, HE = 2, HEAT = true }
local CANNON = { Name = "20 mm aircraft cannon", Cal = 20, Pen = 22, Drop = 0, Dmg = 7, HE = 0.25 }
local function blastTanks(pos: Vector3, radius: number, gun)
	for _, v in axisTanks() do
		local d = flat(v.Pos - pos).Magnitude
		if d < radius and math.abs(v.Pos.Y - pos.Y) < 8 then
			if v.Spec and v.Spec.Soft then
				local dmg = gun.Dmg * (1 - d / radius) * 1.6
				-- a gun pit, flak position or nest is open-topped and its crew stands in the open: a bomb or rocket that
				-- lands close wrecks it outright (a near-miss still hurts, but farther out it falls off fast)
				if v.Static then dmg = gun.Dmg * 4 * (1 - (d / radius) ^ 2) end
				v.Health = math.max(0, v.Health - dmg); v.Model:SetAttribute("Health", math.floor(v.Health + 0.5))
				if v.Health <= 0 and v.OnDestroyed then v.OnDestroyed(v) end
			else
				-- the blast and splinters come down onto the roof / engine deck; farther off, a weaker hit
				local g = table.clone(gun)
				local f = 1 - d / radius
				g.Pen = gun.Pen * (0.35 + 0.65 * f); g.Dmg = gun.Dmg * (0.3 + 0.7 * f)
				local at = v.Pos + Vector3.new(0, (v.HullSize and v.HullSize.Y or 2.5) * 0.9, 0)
				local dir = (at - (pos + Vector3.new(0, 6, 0))).Unit
				pcall(Battle.ShellHit, v, nil, at, dir, g, 10)
			end
		end
	end
end
-- what each strike drops, for the crater's size (Squads.CraterShape, 11 Dec 2026). Bomb weights from the Support
-- stores' own notes: Typhoon 1000 lb, Ju 87 SC 500 + SC 50, Il-2 FAB-250, Zero 250 kg; the P-47's 500 lb and the
-- carpet classes are ESTIMATES (Support.CarpetKinds says "100 kg-class" / "500-1000 kg-class"; Tallboy 5.4 t)
local STORE_KG = { UK = { Heavy = 454 }, Japan = { Heavy = 250 }, US = { Heavy = 227, Bomb = 227 }, Germany = { Heavy = 500, Light = 50 }, USSR = { Bomb = 250 } }
local CARPET_KG = { Light = 100, Heavy = 500, Z = 1000, Tallboy = 5400 }
local function storeRound(st)
	local t = st and STORE_KG[st.Nat or ""]
	return { Kg = (st and st.Kg) or (t and t[st.Gun or ""]) or 250 }
end
local function impact(pos: Vector3, normal: Vector3, part: BasePart?, radius: number, power: number, gun, round)
	Battle.Explode(pos, normal, radius, part, Vector3.new(0, -1, 0), power, round)
	blastTanks(pos, radius * 0.75, gun)
end

-- our own aircraft are in the air war too: the enemy's flak can bring them down (AirWar, Side "Allied")
local function ourPlane(path, total, hp, kind)
	local id = AirWar.NewId()
	local set = S.Aircraft[ZoneMap.Def and ZoneMap.Def.Player or "US"] or S.Aircraft.US
	local pl = AirWar.Add({ Id = id, Pos = path, Total = total, HP = hp or 100, Name = AirWar.Names[kind or set.Attack] or "aircraft", Kind = kind or set.Attack, Side = "Allied" })
	return pl, id
end
local function recon(zone: number, dur: number)
	local flag = ZoneMap.FlagPos(zone)
	local set = S.Aircraft[ZoneMap.Def and ZoneMap.Def.Player or "US"] or S.Aircraft.US
	local pl, id = ourPlane(S.ReconPath(flag, dur), dur, 80, set.Recon)
	Battle.Fx("SupportPlane", "Recon", flag, dur, id)
	local t0 = os.clock()
	while os.clock() - t0 < dur and Kit.Alive() and not pl.Dead do
		local st = now()
		local mates = {}
		for u in Battle.Tanks do if u.Side == "Allied" and not u.Destroyed and u.Known then table.insert(mates, u) end end
		for s in Battle.Soldiers do
			if not s.Dead and s.Root and ZoneMap.ZoneAt(s.Root.Position) == zone then
				s.Model:SetAttribute("SpottedAt", st); s.Model:SetAttribute("ReconUntil", st + 1.5)
				for _, u in mates do u.Known[s] = os.clock() end
			end
		end
		for _, v in axisTanks() do
			if ZoneMap.ZoneAt(v.Pos) == zone then
				v.Model:SetAttribute("SpottedAt", st); v.Model:SetAttribute("ReconUntil", st + 1.5)
				for _, u in mates do u.Known[v] = os.clock() end
			end
		end
		task.wait(0.5)
	end
end

-- gun run: flown to the shared plan (Support.Attack): the rounds leave the plane's wing guns, alternating
-- left / right and converging on the line, walking from the near end to the far end. The rounds are paced by
-- the clock, not one per frame wait (a frame-quantised wait ran the burst ~25% long, so the guns were still
-- hitting the ground after the plane you saw had pulled off): the last round goes when the plane stops firing.
local ROCKET = { Name = "air-to-ground rocket", Cal = 114, Pen = 30, Drop = 0, Dmg = 38, HE = 1.6, HEAT = true }
local BK37 = { Name = "3.7 cm BK 3.7 (tungsten core)", Cal = 37, Pen = 62, Drop = 0, Dmg = 26, HE = 0.3 }
local GUNS = {}
-- The air rounds' hit test: the world ray respects CanCollide (so grass, leaves and decals don't eat the burst)
-- - but tank hulls are CanCollide off, so that ray went straight through every tank and the cannon / gun runs
-- never hit one. A second ray against the vehicles alone (CanQuery) catches them; the nearer hit wins.
local function airRay(origin: Vector3, vec: Vector3, rp)
	local hit = workspace:Raycast(origin, vec, rp)
	local sq = workspace:FindFirstChild("Squads")
	if sq then
		local tp = RaycastParams.new(); tp.FilterType = Enum.RaycastFilterType.Include
		tp.FilterDescendantsInstances = { sq }
		local th = workspace:Raycast(origin, vec, tp)
		if th and Battle.UnitFromPart(th.Instance) and (not hit or (th.Position - origin).Magnitude <= (hit.Position - origin).Magnitude + 0.05) then
			hit = th
		end
	end
	return hit
end
local function faction() return ZoneMap.Def and ZoneMap.Def.Player or "US" end
local function planFor() return S.AttackPlan(faction()) end
local function rockets(st, a, b, dir, pl)
	for r = 1, st.Rockets or 0 do
		task.delay(S.RocketDelay(r) + S.ROCKET_T, function()
			if not Kit.Alive() or (pl and pl.Dead and pl.DeadT < os.clock() - S.ROCKET_T) then return end
			local h = skyDrop(S.RocketPoint(st, a, b, dir, r))
			if h then
				Battle.Explode(h.Position, h.Normal, 3.4, h.Instance, dir, 1.1, { Cal = ROCKET.Cal or 114 })
				blastTanks(h.Position, 3.2, ROCKET)
			end
		end)
	end
end
local function gunRun(p: Vector3, dir: Vector3, def, st, pl)
	local len = def.Length
	local a, b = p - dir * len / 2, p + dir * len / 2
	local right = dir:Cross(Vector3.yAxis)
	local rp = Battle.ShotParams({ folder, Kit.SupportUnits() })
	rp.RespectCanCollide = true
	-- (the burst covers the whole marked strip, end to end: about one round every 1.2 studs)
	local n = math.max(st.Rounds, math.floor(len / 1.2))
	local t0 = os.clock()
	local i = 0
	while i < n do
		if not Kit.Alive() or (pl and pl.Dead) then return end
		local due = math.min(n, math.floor((os.clock() - t0) / st.Fire * (n - 1)) + 1)
		while i < due do
			i += 1
			local frac = (i - 1) / (n - 1)
			local along = a + (b - a) * frac
			local side = right * (math.random() - 0.5) * 2 * def.Radius
			local tgt = along + side
			local from = S.StrafeFrom(st, a, b, dir, frac) + right * ((i % 2 == 0) and 1 or -1) * st.Span * 0.6
			local u = (tgt - from).Unit
			-- the hit test only covers the last stretch, so trees and walls between the plane and the line don't
			-- eat the burst: the rounds land on the line they were aimed at
			local hit = airRay(tgt - u * 10, u * 16, rp)
			local to = hit and hit.Position or tgt
			local hk = "Spark"
			if hit then
				local s = Battle.SoldierFromPart(hit.Instance)
				local v = not s and Battle.UnitFromPart(hit.Instance)
				if s then Battle.DamageSoldier(s, 70); hk = "Body"
				elseif v and v.Side ~= "Allied" and not v.Destroyed then
					if v.Spec and v.Spec.Soft and not v.Spec.BulletProof then
						v.Health = math.max(0, v.Health - 6); v.Model:SetAttribute("Health", math.floor(v.Health + 0.5))
						if v.Health <= 0 and v.OnDestroyed then v.OnDestroyed(v) end
					elseif i % 3 == 0 then
						pcall(Battle.ShellHit, v, hit.Instance, hit.Position, u, CANNON, 30)
					end
				end
			end
			-- machine-gun rounds: no cannon-shell blasts - each one is a quick kick of dust / chips / sparks at the
			-- point of impact, with the bullet's crack, the material it hits, and a whizz if it passes close by you
			Battle.Fx("AirRound", from, to, hit and hit.Normal or Vector3.yAxis, hk, i % 3 == 0, Tracers.Color(faction(), 12.7))
			-- the cannon rounds in the belt burst on impact: little HE pops all the way down the line
			if hit and i % 4 == 0 then pcall(Battle.Explode, to, hit.Normal, 1.7, hit.Instance, u, 0.5) end
		end
		task.wait()
	end
end
local function strafe(p: Vector3, dir: Vector3, def)
	local st = planFor().Strafe
	local pl, id = ourPlane(nil, 0)
	local path, total = S.StrafePath(st, p, dir, def.Length, Random.new(tonumber(id)))
	pl.Pos = path; pl.Total = total
	Battle.Fx("SupportPlane", "Strafe", p, dir, def.Length, faction(), id)
	task.wait(st.Approach)  -- the roll-in (SupportClient flies the same path)
	if pl.Dead then return end
	rockets(st, p - dir * def.Length / 2, p + dir * def.Length / 2, dir, pl)
	gunRun(p, dir, def, st, pl)
end
local GUNOF = { Heavy = HEAVY_BOMB, Bomb = BOMB, Light = LIGHT_BOMB }
-- the bombs land where and when the client's falling bombs do (Support.PoundDrops / BombDrops)
local function dropAll(drops, t0, pl)
	for _, d in drops do
		task.spawn(function()
			local w = d.Release + d.Fall - (os.clock() - t0)
			if w > 0 then task.wait(w) end
			if not Kit.Alive() then return end
			-- (shot down before it let them go: the bombs went down with it)
			if pl and pl.Dead and pl.DeadT - t0 < d.Release then return end
			local h = skyDrop(d.Target)
			if h then impact(h.Position, h.Normal, h.Instance, d.Store.R or 11, d.Store.Power or 4, GUNOF[d.Store.Gun] or BOMB, storeRound(d.Store)) end
		end)
	end
end
-- Ju 87 G "Kanonenvogel": dives along the line on the enemy tank nearest its centre; the two BK 3.7 fire in
-- turn, each round aimed at where the tank is at that moment (roof / engine deck from the dive)
local function kanonenvogel(p: Vector3, dir: Vector3, def, st)
	local best, bd
	for _, v in axisTanks() do
		local d = flat(v.Pos - p).Magnitude
		if d < 32 and (not bd or d < bd) then best, bd = v, d end
	end
	local aim = best and best.Pos or p
	local len = 30
	local a, b = aim - dir * len / 2, aim + dir * len / 2
	local pl, id = ourPlane(nil, 0)
	local path, total = S.CannonPath(st, aim, dir, len, Random.new(tonumber(id)))
	pl.Pos = path; pl.Total = total
	Battle.Fx("SupportPlane", "Pound", aim, dir, len, faction(), best and best.Model or nil, id)
	task.wait(st.Approach)
	if pl.Dead then return end
	local n = st.Cannon or 12
	local right = dir:Cross(Vector3.yAxis)
	local rp = Battle.ShotParams({ folder, Kit.SupportUnits() }); rp.RespectCanCollide = true
	local t0 = os.clock()
	for i = 1, n do
		local w = (i - 1) / (n - 1) * st.Fire - (os.clock() - t0)
		if w > 0 then task.wait(w) end
		if not Kit.Alive() or pl.Dead then return end
		local frac = (i - 1) / (n - 1)
		local from = S.StrafeFrom(st, a, b, dir, frac) + right * ((i % 2 == 0) and 1 or -1) * st.Span * 0.5
		local tgt
		if best and not best.Destroyed then
			tgt = best.Pos + Vector3.new(0, (best.HullSize and best.HullSize.Y or 2.5) * 0.7, 0) + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.6
		else
			tgt = a:Lerp(b, frac) + right * (math.random() - 0.5) * 3
		end
		local u = (tgt - from).Unit
		local hit = airRay(tgt - u * 14, u * 22, rp)
		local to = hit and hit.Position or tgt
		local hk = "Spark"
		if hit then
			local s = Battle.SoldierFromPart(hit.Instance)
			local v = not s and Battle.UnitFromPart(hit.Instance)
			if s then Battle.DamageSoldier(s, 100); hk = "Body"
			elseif v and v.Side ~= "Allied" and not v.Destroyed then
				local okH, eH = pcall(Battle.ShellHit, v, hit.Instance, hit.Position, u, BK37, 30)
				if not okH then warn("[Support] Kanonenvogel hit: " .. tostring(eH)) end
			else
				pcall(Battle.Explode, to, hit.Normal, 1.4, hit.Instance, u, 0.4)
			end
		end
		Battle.Fx("AirRound", from, to, hit and hit.Normal or Vector3.yAxis, hk, true, Tracers.Color(faction(), 20))
	end
end
-- Kamikaze (Japan's ground pound): the Zero dives straight into the marked spot with its bomb; shot down on
-- the way in, it goes down short and the bomb with it
local function kamikaze(p: Vector3, dir: Vector3, def, st)
	local h0 = skyDrop(p)
	local aim = h0 and h0.Position or p
	local pl, id = ourPlane(nil, 0)
	pl.NoGroundCheck = true      -- (it's meant to hit the ground: the impact below is the crash)
	local path, total = S.KamikazePath(st, aim, dir, Random.new(tonumber(id)))
	pl.Pos = path; pl.Total = total
	Battle.Fx("SupportPlane", "Kamikaze", aim, dir, faction(), id)
	local t0 = os.clock()
	while os.clock() - t0 < total do
		if not Kit.Alive() then return end
		if pl.Dead then return end
		task.wait(0.05)
	end
	pl.Dead = true; pl.DeadT = os.clock()
	local h = skyDrop(aim)
	if h then impact(h.Position, h.Normal, h.Instance, st.R or 16, st.Power or 5.8, HEAVY_BOMB, { Kg = 250 }) end
end
local bomb   -- (defined below)
local function pound(p: Vector3, dir: Vector3, def)
	local fac = faction()
	local st = planFor().Pound
	local ptype = S.AttackType(fac)
	if st.Cannon then kanonenvogel(p, dir, def, st) return end
	-- (no kamikaze before Leyte: the Zero glide-bombs the spot instead - Support.KamikazeOK)
	if st.Kamikaze then
		if S.KamikazeOK(ZoneMap.Def) then kamikaze(p, dir, def, st) else bomb(p, dir, def) end
		return
	end
	local len = def.Length
	local a, b = p - dir * len / 2, p + dir * len / 2
	local t0 = os.clock()
	local pl, id = ourPlane(nil, 0)
	local path, total = S.StrafePath(st, p, dir, len, Random.new(tonumber(id)))
	pl.Pos = path; pl.Total = total
	Battle.Fx("SupportPlane", "Pound", p, dir, len, fac, nil, id)
	dropAll(S.PoundDrops(ptype, st, a, b, dir), t0, pl)
	task.wait(st.Approach)
	if pl.Dead then return end
	rockets(st, a, b, dir, pl)
	gunRun(p, dir, def, st, pl)
	task.wait(st.Fall + 0.5)
end
function bomb(p: Vector3, dir: Vector3, def)
	local fac = faction()
	local bp = planFor().Bomb
	local bg = S.BombGeom(bp)
	local t0 = os.clock()
	local pl, id = ourPlane(nil, 0)
	local path, total = S.BombPath(bp, p, dir, Random.new(tonumber(id)))
	pl.Pos = path; pl.Total = total
	Battle.Fx("SupportPlane", "Bomb", p, dir, fac, id)
	-- in, the dive, the release, the fall (the client flies the same plan and drops the same bombs)
	dropAll(S.BombDrops(S.AttackType(fac), bp, p, dir), t0, pl)
	task.wait(bg.Release + bg.Fall + 0.5)
end
-- carpet bombing: a formation of the nation's bombers lays a stick of bombs the length of the strip
local function carpet(p: Vector3, dir: Vector3, def, single: boolean?)
	-- the follow-up pass(es): another chevron down the same line a little later (not in an air raid)
	if not single and (def.Passes or 1) > 1 then
		for k = 2, def.Passes do
			task.delay(16 * (k - 1), function()
				if Kit.Alive() then pcall(carpet, p + dir * (math.random() - 0.5) * 30, dir, def, true) end
			end)
		end
	end
	local len = def.Length
	local seed = math.random(1, 1e6)
	local fac = ZoneMap.Def and ZoneMap.Def.Player or "US"
	local kind = def.Carpet or "Light"
	local plane = S.BomberFor(fac, ZoneMap.Def and ZoneMap.Def.Year, kind)
	local plan = S.CarpetPlan(p, dir, len, seed, plane, kind)
	local id = AirWar.NewId()
	local bombers = {}
	for k = 1, plan.Planes or S.CARPET.Planes do
		bombers[k] = AirWar.Add({ Id = id .. "_" .. k, Pos = function(t) return S.CarpetPlane(plan, dir, k, t) end, Total = plan.Total, HP = plan.HP or 240, Name = AirWar.Names[plane] or "bomber", Kind = plane, Side = "Allied" })
	end
	Battle.Fx("SupportPlane", "Carpet", p, dir, len, seed, plane, kind, id)
	local t0 = os.clock()
	for _, d in plan.Drops do
		local wait = d.Impact - (os.clock() - t0)
		if wait > 0 then task.wait(wait) end
		if not Kit.Alive() then return end
		local bp = bombers[d.Plane]
		-- (the front changed under it - AirWar.Clear: the run is over, nothing lands on the next map)
		if bp and bp.Cleared then return end
		local h = not (bp and bp.Dead and (bp.DeadT or -math.huge) - t0 < d.Release) and skyDrop(d.Target)
		if h then
			Battle.Explode(h.Position, h.Normal, plan.Radius, h.Instance, Vector3.new(0, -1, 0), plan.Power, { Kg = CARPET_KG[kind] or 250 })
			blastTanks(h.Position, plan.Radius * 0.8, (kind == "Heavy" or kind == "Z" or kind == "Tallboy") and HEAVY_BOMB or LIGHT_BOMB)
		end
	end
end
local function barrage(p: Vector3, def)
	local R = def.Radius
	Battle.Fx("SupportPlane", "Barrage", p, R)
	task.wait(2.4)          -- time of flight from the battery
	for k = 1, 16 do
		if not Kit.Alive() then return end
		local r = R * math.sqrt(math.random()); local a = math.random() * 2 * math.pi
		local q = p + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local h = skyDrop(q)
		if h then
			Battle.Fx("SupportPlane", "Whistle", h.Position)
			task.delay(0.45, function() if Kit.Alive() then impact(h.Position, h.Normal, h.Instance, 6.5, 2.2, SHELL, { Cal = 105 }) end end)
		end
		task.wait(0.45 + math.random() * 0.4)
	end
end

-- ---------- KARL-GERAET ----------
-- Two 60 cm rounds from the siege mortar, each a few seconds apart and a few studs off the aim point: a long
-- flight, the shriek of the falling shell, then a blast that brings down buildings and throws tanks about.
local KARL_SHELL = { Name = "60 cm Karl shell", Cal = 600, Pen = 160, Drop = 0, Dmg = 260, HE = 9, HEAT = true }
local function karl(p: Vector3, def)
	local R = def.Radius
	for k = 1, 2 do
		Battle.Fx("SupportPlane", "KarlFire", p)
		task.wait(6)        -- (a 60 cm shell climbs for a long time before it comes down)
		if not Kit.Alive() then return end
		local r = 5 * math.sqrt(math.random()); local a = math.random() * 2 * math.pi
		local h = skyDrop(p + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
		if h then
			Battle.Fx("SupportPlane", "KarlShell", h.Position, 0.9)
			task.wait(0.9)
			if not Kit.Alive() then return end
			impact(h.Position, h.Normal, h.Instance, R, 9, KARL_SHELL, { Cal = 600, Fuze = "delay" })
			Battle.Fx("Explosion", h.Position, h.Normal, 9)
		end
	end
end

-- ================= orders =================
local function alive(list) local n = 0; for _, u in list do if not u.Destroyed then n += 1 end end; return n end
-- ---------- AIR RAID ----------
-- Three squadrons of escorting fighters, then about a minute of strikes over the area - each one, by chance,
-- a carpet (light or heavy: at most one), a dive bomber, a strafing run or the nation's ground-attack plane
-- (rockets / the Ju 87 G's cannon / a kamikaze) - each on its own spot and line through the area. The enemy
-- scrambles five squadrons of interceptors a few seconds in.
local RAID_MIX = { { "Bomb", 26 }, { "Strafe", 22 }, { "GroundPound", 24 }, { "Carpet", 18 }, { "CarpetHeavy", 10 } }
local function airRaid(p: Vector3, d: Vector3, def)
	local fac = faction()
	say("AIR RAID - three squadrons of fighters and two squadrons of interceptors are going in ahead of the strikes!")
	pcall(Fighters.Squadrons, "Allied", 3, 150)
	task.delay(3 + math.random() * 2, function() if Kit.Alive() then pcall(Fighters.Interceptors, "Allied", 2, 3, 150) end end)
	task.delay(8 + math.random() * 4, function()
		if not Kit.Alive() then return end
		say("The enemy is scrambling interceptors - five squadrons coming up to meet the raid!")
		pcall(Fighters.Squadrons, "Axis", 5, 120)
	end)
	local right = d:Cross(Vector3.yAxis)
	local carpets = 0
	local n = (def.Waves or 6) + math.random(0, 1)
	task.wait(6)
	for k = 1, n do
		if not Kit.Alive() then return end
		-- what goes in next
		local total = 0
		for _, m in RAID_MIX do
			local ok = not (S.ById[m[1]].Carpet and (carpets >= 1 or not S.Available(S.ById[m[1]], fac, ZoneMap.Def and ZoneMap.Def.Year)))
			if ok then total += m[2] end
		 end
		local x, pick = math.random() * total, "Bomb"
		for _, m in RAID_MIX do
			local ok = not (S.ById[m[1]].Carpet and (carpets >= 1 or not S.Available(S.ById[m[1]], fac, ZoneMap.Def and ZoneMap.Def.Year)))
			if ok then x -= m[2]; if x <= 0 then pick = m[1] break end end
		end
		local sd = S.ById[pick]
		if sd.Carpet then carpets += 1 end
		-- its own spot in the area, and its own line (within 25 degrees of the raid's)
		local at = p + d * (math.random() - 0.5) * 160 + right * (math.random() - 0.5) * 90
		if sd.Carpet then at = p end
		local h = groundBelow(at, 60); if h then at = h.Position end
		local ang = (math.random() - 0.5) * math.rad(50)
		local d2 = CFrame.Angles(0, ang, 0):VectorToWorldSpace(d)
		task.spawn(function()
			local ok, err = pcall(function()
				if pick == "Strafe" then strafe(at, d2, sd)
				elseif pick == "GroundPound" then pound(at, d2, sd)
				elseif pick == "Bomb" then bomb(at, d2, sd)
				else carpet(p, d, sd, true) end
			end)
			if not ok then warn("[Support] air raid " .. pick .. ": " .. tostring(err)) end
		end)
		task.wait(sd.Carpet and 9 or (5 + math.random() * 4))
	end
	task.wait(20)
end

-- (challenge locks, Support.Locks) a strike that has just been earned: tell that player
local function announceUnlocks(who, list)
	for _, u in list or {} do
		local dd = S.ById[u]
		if dd and who and who.Parent then Feed:FireClient(who, 0, "UNLOCKED: " .. dd.Name:upper() .. " - it's in your Support menu now") end
	end
end
-- fighter cover against an enemy air strike: the first enemy strike plane (not a fighter) a cover flight brings
-- down counts once for that call
Fighters.OnKill = function(pl, tgt)
	local tag = pl and pl.CoverOf
	if tag and not tag.Done and tgt and not tgt.Fighter and tag.Player and tag.Player.Parent then
		tag.Done = true
		announceUnlocks(tag.Player, Profiles.UnlockProgress(tag.Player, "CoverKills", 1))
	end
end
-- ---- support units (infantry groups, support tanks): orders to the ones already out ----
-- (16 Dec 2026, owner: "they just dont move after i select defend an area". DEFEND on a unit card only ever
--  re-ordered the units out when the player already had the most of that kind; below that, it bought ANOTHER
--  unit and the ones out stayed where they were - and at the most, the free re-order was refused by the
--  cooldown and greyed out by Manpower. Now the card sends "Order" (free) whenever some are out, and "Use"
--  only to call one in. MenuClient.UnitCard, SupportClient.)
local UNIT_WORD = { Infantry = { "infantry group is", "infantry groups are" }, LightTank = { "light tank is", "light tanks are" },
	MediumTank = { "medium tank is", "medium tanks are" }, HeavyTank = { "heavy tank is", "heavy tanks are" }, ExpTank = { "experimental tank is", "experimental tanks are" } }
-- a DEFEND spot from the client: a finite point on this battle's map (nil = FOLLOW); a height far off the
-- ground (a bad client) is put back on whatever is there
local function unitSpot(p)
	if p == nil then return nil end
	if typeof(p) ~= "Vector3" or p.X ~= p.X or p.Y ~= p.Y or p.Z ~= p.Z or p.Magnitude > 1e5 then return nil, "That's no place to send them" end
	local z = ZoneMap.ZoneAt(p)
	if z <= 0 then return nil, "That's off the map" end
	local fy = ZoneMap.FlagPos(z).Y
	if math.abs(p.Y - fy) > 60 then
		local h = workspace:Raycast(Vector3.new(p.X, fy + 80, p.Z), Vector3.new(0, -160, 0), worldParams())
		p = h and h.Position or Vector3.new(p.X, fy, p.Z)
	end
	return p
end
local function orderUnits(id, at)
	local Ev = require(script.Parent.Events)
	local w = UNIT_WORD[id] or { "unit is", "units are" }
	local n = Ev.RetaskUnits(id, current or player, at)
	if n == 0 then say("You have no " .. w[2]:gsub(" %w+$", "") .. " out") return end
	local zd = at and ZoneMap.Data.Zones[ZoneMap.ZoneAt(at)]
	say("Your " .. (n == 1 and w[1] or (n .. " " .. w[2])) .. (at and (" moving up to hold " .. ((zd and zd.name) or "that point")) or " falling in behind your tanks"))
end
-- (at most one order a second each: every order re-plans a path for up to 25 men)
local ORDER_GAP = 1
local lastOrder = setmetatable({}, { __mode = "k" })
local function order(id, p)
	local def = S.ById[id]
	if not (def and def.Kind == "Unit") then return end
	local who = current or player
	local t = os.clock()
	if t - (lastOrder[who] or -10) < ORDER_GAP then return end
	lastOrder[who] = t
	local at, bad = unitSpot(p)
	if bad then say(bad) return end
	orderUnits(id, at)
end

local function use(id, p, dir, kind)
	local player = current or player
	local def = S.ById[id]
	if not def then return end
	if id == "DigIn" then DigIn.Use(player, p, dir, kind) return end
	-- (a challenge-locked strike: not until it's been earned)
	if S.Locks[id] and not S.LockOpen(id, function(k) return Profiles.Flag(player, k) end) then
		say(S.LockText(id, function(k) return Profiles.Flag(player, k) end, true))
		return
	end
	-- (a unit: its spot checked; at the most of that kind, an order to the ones out - free, so before the
	--  cooldown; +1 MORE on the card (kind "Join") gives the new one the order the others have)
	local unitAt
	if def.Kind == "Unit" then
		local bad
		unitAt, bad = unitSpot(p)
		if bad then say(bad) return end
		local Ev = require(script.Parent.Events)
		local full = Ev.UnitCount(id, player) >= (def.Max or 4)
		if kind == "Join" then
			-- (+1 MORE pressed once too often: no new one, and the ones out keep their order)
			if full then say("You have the most out already (" .. (def.Max or 4) .. ")") return end
			unitAt = Ev.UnitOrder(id, player)
		elseif full then orderUnits(id, unitAt) return end
	end
	if onCD(id) then say(def.Name:upper() .. " — not ready yet") return end
	-- grounded by the weather: refused before anything is charged (cooldowns keep running; planes already up finish)
	if FL.AIR_CALLS[id] then
		local w = Weather.At()
		if w.Grounded then say(def.Name:upper() .. " — GROUNDED · " .. (w.Word or w.Class) .. ": no aircraft can fly in this weather") return end
	end
	if id == "AntiCAS" then
		-- fighter cover: a pair on patrol; the enemy may well send his own to contest it
		-- (no limit on how many are up: like the offensive support, it's only the commander's own cooldown -
		-- and his own flight can't be called again while it's still up)
		if inAir[airKey(id, player)] then say("Your fighters are already up") return end
		if not Kit.SpendManpower(player, def.Cost) then say("Not enough Manpower (" .. def.Cost .. ")") return end
		setCD(id, def.Cooldown, player)
		local key = airKey(id, player)
		inAir[key] = true
		local kind = S.FighterFor(faction(), ZoneMap.Def and ZoneMap.Def.Year, ZoneMap.Campaign)
		-- (every flight has one or two interceptors in it, to go for the enemy's bombers and attack planes)
		local nInt = math.random(1, 2)
		local ik = S.InterceptorFor(faction(), ZoneMap.Def and ZoneMap.Def.Year, ZoneMap.Campaign)
		say("FIGHTER COVER - a flight of " .. (AirWar.Names[kind] or "fighters") .. "s (" .. S.ArmsText(kind, ZoneMap.Def and ZoneMap.Def.Year) .. ") with " .. nInt .. " " .. (AirWar.Names[ik] or ik) .. " interceptor" .. (nInt > 1 and "s" or "") .. ", on patrol for " .. math.floor(def.Duration / 60) .. " min " .. def.Duration % 60 .. " s")
		local ok, err = pcall(Fighters.Launch, "Allied", 4, def.Duration, nil, { Interceptors = nInt })
		if not ok then warn("[Support] AntiCAS: " .. tostring(err)) end
		-- (whose cover this is: for the Air Raid challenge, Support.Locks)
		if ok and type(err) == "table" then local tag = { Player = player }; for _, pl in err do pl.CoverOf = tag end end
		task.spawn(function()
			task.wait(12 + math.random() * 18)
			if Kit.Alive() and math.random() < 0.6 and Fighters.Count("Allied") > 0 then
				say("ENEMY FIGHTERS inbound - your cover is going after them")
				pcall(Fighters.Launch, "Axis", math.random(2, 4), 100)
			end
		end)
		task.delay(def.Duration + 6, function() inAir[key] = nil end)
		return
	end
	-- units: a light tank or an infantry group, following your platoon (no spot given) or holding the spot picked.
	-- At the limit, the order re-tasks the ones already out instead (free).
	if def.Kind == "Unit" then
		local Ev = require(script.Parent.Events)
		local at = unitAt
		if not S.Available(def, faction(), ZoneMap.Def and ZoneMap.Def.Year) then say("Your nation has no " .. def.Name:lower() .. " this year") return end
		-- (the experimental tank: the WHOLE Manpower bar - it must be full - and Manpower comes back at half speed
		--  for the rest of the front)
		local price = def.Cost
		if def.AllManpower then
			local full = S.MANPOWER.Max + (player:GetAttribute("MPBonus") or 0)
			local have = player:GetAttribute("Manpower") or 0
			if have < full - 0.5 then say("The experimental tank needs a FULL Manpower bar (" .. math.floor(have) .. " / " .. full .. ")") return end
			price = have
		end
		if not Kit.SpendManpower(player, price) then say("Not enough Manpower (" .. price .. ")") return end
		setCD(id, def.Cooldown, player)
		local who = player
		task.spawn(function()
			local ok, ok2, why = pcall(Ev.CallUnit, id, at, who)
			if ok and ok2 then
				-- (the challenge counter for the experimental tank; and its price: Manpower at half speed from now on)
				if id == "LightTank" or id == "MediumTank" or id == "HeavyTank" then
					announceUnlocks(who, Profiles.UnlockProgress(who, "TankCalls", 1))
				elseif def.AllManpower then
					who:SetAttribute("MPRegenPenalty", 0.5)
					Feed:FireClient(who, 0, "Your Manpower now comes back at HALF SPEED until this front is over")
				end
			end
			if not ok or not ok2 then
				Kit.AddManpower(who, price); who:SetAttribute("CD_" .. id, 0)
				if not ok then warn("[Support] unit: " .. tostring(ok2)) end
				say((ok and why) or "They couldn't be brought up")
			end
		end)
		return
	end
	if def.Kind == "Call" then
		if not S.Available(def, faction(), ZoneMap.Def and ZoneMap.Def.Year) then say("Your nation has no " .. def.Name:lower()) return end
		-- (a party may have more out: double for two, double + 1 for three)
		local have, freeKey = 0, nil
		for k = 1, maxOf(def) do
			local key = k == 1 and id or (id .. "#" .. k)
			local cur = vehicles[key]
			if cur and not cur.Destroyed then have += 1 elseif not freeKey then freeKey = key end
		end
		if not freeKey then say(maxOf(def) == 1 and "Your AA vehicle is already out" or ("You already have " .. have .. " of those out")) return end
		if not Kit.SpendManpower(player, def.Cost) then say("Not enough Manpower (" .. def.Cost .. ")") return end
		mobileKey = freeKey
		local ok, u, why = pcall(spawnMobile, id)
		mobileKey = nil
		if not ok or not u then Kit.AddManpower(player, def.Cost); warn("[Support] mobile AA: " .. tostring(ok and why or u)); say(ok and why or "Couldn't bring it up") return end
		setCD(id, def.Cooldown, player)
		say((u.Short or "Mobile AA"):upper() .. " rolling out - it will follow your tanks")
		return
	end
	if typeof(p) ~= "Vector3" then return end
	local z = ZoneMap.ZoneAt(p)
	if z <= 0 then say("That's off the map") return end
	if def.Kind == "Place" then
		if ZoneMap.Owner(z) ~= "Allied" then say("Emplacements go in ground you hold") return end
		local list = id == "MGNest" and nests or (id == "AAGun" or id == "AAHeavyGun") and aaGuns or guns
		local isAA = id == "AAGun" or id == "AAHeavyGun"
		local weight = id == "AAHeavyGun" and "Heavy" or "Light"
		local have = 0
		if isAA then for _, a in aaGuns do if not a.Destroyed and (a.Weight or "Light") == weight then have += 1 end end else have = alive(list) end
		if have >= maxOf(def) then say("You already have " .. maxOf(def) .. " of those out") return end
		local g = groundBelow(p)
		if not g or math.abs(g.Position.Y - p.Y) > 2.5 then say("Put it on the ground") return end
		p = g.Position
		-- the player turns the emplacement while placing it (scroll wheel / shoulder buttons / on-screen arrows);
		-- without that it faces the nearest ground the enemy holds
		local yaw = (typeof(dir) == "Vector3" and flat(dir).Magnitude > 0.1) and yawOf(flat(dir)) or threatYaw(p)
		local room = id == "MGNest" and Vector3.new(5, 1.6, 5) or id == "AAGun" and Vector3.new(5.5, 1.8, 7) or id == "AAHeavyGun" and Vector3.new(7, 1.8, 9) or Vector3.new(3.4, 1.8, 5.6)
		if not clearFor(p, room, yaw) then say("No room there") return end
		if not Kit.SpendManpower(player, def.Cost) then say("Not enough Manpower (" .. def.Cost .. ")") return end
		local ok, u = pcall(id == "MGNest" and placeNest or isAA and placeAA or placeGun, p, yaw, isAA and weight or nil)
		if not ok or not u then Kit.AddManpower(player, def.Cost); warn("[Support] " .. tostring(u)); say("Couldn't set it up there") return end
		setCD(id, def.Cooldown, player)
		if u.InSafe then
			local how = isAA and "safe in the base camp - fires at aircraft only" or "safe in the base camp - holding fire"
			Battle.Text(p + Vector3.new(0, 3.5, 0), def.Name .. " in position · " .. how, Color3.fromRGB(150, 235, 140))
			say(def.Name:upper() .. " - " .. how .. (isAA and "" or " (put it in ground you hold to fight)"))
		else
			Battle.Text(p + Vector3.new(0, 3.5, 0), def.Name .. " in position", Color3.fromRGB(150, 235, 140))
		end
		return
	end
	-- strikes
	if not S.Available(def, faction(), ZoneMap.Def and ZoneMap.Def.Year) then say("Your nation has no " .. def.Name:lower()) return end
	local key = airKey(id, player)
	if inAir[key] then say(def.Name:upper() .. " — already under way") return end
	if not Kit.SpendManpower(player, def.Cost) then say("Not enough Manpower (" .. def.Cost .. ")") return end
	setCD(id, def.Cooldown, player)
	inAir[key] = true
	-- (the challenge counters: carpet bombings and artillery barrages called in)
	if id == "Carpet" or id == "CarpetHeavy" then
		announceUnlocks(player, Profiles.UnlockProgress(player, "Carpet", 1))
		announceUnlocks(player, Profiles.UnlockProgress(player, id == "Carpet" and "LightCarpet" or "HeavyCarpet", 1))
	elseif id == "Artillery" then
		announceUnlocks(player, Profiles.UnlockProgress(player, "Artillery", 1))
	end
	local d = typeof(dir) == "Vector3" and flat(dir).Magnitude > 0.1 and flat(dir).Unit or Vector3.new(0, 0, -1)
	-- the enemy's fighters may be up to meet your aircraft (your own fighter cover, if it's up, takes them on)
	if id ~= "Artillery" and id ~= "Karl" and id ~= "AirRaid" and id ~= "Assault" and math.random() < 0.22 and Fighters.Count("Axis") == 0 then
		task.delay(3 + math.random() * 3, function()
			if not Kit.Alive() then return end
			say("ENEMY FIGHTERS are going after your aircraft!")
			pcall(Fighters.Launch, "Axis", math.random() < 0.4 and 2 or 1, 45)
		end)
	end
	task.spawn(function()
		local ok, err = pcall(function()
			if id == "Recon" then say("RECON PLANE over " .. TextCase.upper(ZoneMap.Data.Zones[z].name or "the zone") .. " for " .. def.Duration .. " s"); recon(z, def.Duration)
			elseif id == "Strafe" then say("STRAFING RUN inbound"); strafe(p, d, def)
			elseif id == "GroundPound" then say((S.Describe(def, faction())):upper() .. " inbound"); pound(p, d, def)
			elseif id == "Bomb" then say("DIVE BOMBER inbound"); bomb(p, d, def)
			elseif id == "Artillery" then say("ARTILLERY — shot, over!"); barrage(p, def)
			elseif id == "Karl" then say("KARL-GERAET — two 60 cm shells on the way, keep well clear!"); karl(p, def)
			elseif id == "AirRaid" then airRaid(p, d, def)
			elseif id == "Assault" then
				local Ev = require(script.Parent.Events)
				local ok2, why = Ev.InfantryAssault(p, player)
				if not ok2 then Kit.AddManpower(player, def.Cost); player:SetAttribute("CD_" .. id, 0); say(why or "The assault couldn't go in") end
			elseif def.Carpet == "Tallboy" then say("TALLBOY — a 617 Squadron Lancaster is inbound with a 12,000 lb bomb, keep well clear!"); carpet(p, d, def)
			elseif def.Carpet == "Z" then say("PROJECT Z — the Fugaku is inbound, keep well clear of the strip!"); carpet(p, d, def)
			elseif def.Carpet then say((def.Carpet == "Heavy" and "HEAVY " or "") .. "CARPET BOMBING — bombers inbound, keep clear of the strip!"); carpet(p, d, def) end
		end)
		if not ok then warn("[Support] " .. id .. ": " .. tostring(err)) end
		inAir[key] = nil
	end)
end
-- ---------- MANPOWER ----------
-- every member of the battle starts each front on Support.MANPOWER.Start and gets Regen a second back (up to
-- Max); Kit.Pay and the kill bounties add their share. Never saved.
do
	local MPC = S.MANPOWER
	for _, q in Kit.Each() do Kit.ResetManpower(q); q:SetAttribute("MPRegenPenalty", nil) end
	Kit.Bind(Kit.MembersChanged.Event, function(q, joined) if joined and q.Parent then Kit.ResetManpower(q); q:SetAttribute("MPRegenPenalty", nil) end end)
	Kit.Bind(ZoneMap.Changed, function() for _, q in Kit.Each() do Kit.ResetManpower(q); q:SetAttribute("MPRegenPenalty", nil) end end)
	task.spawn(function()
		while Kit.Alive() do
			task.wait(1)
			for _, q in Kit.Each() do
				if (q:GetAttribute("Manpower") or 0) < MPC.Max + (q:GetAttribute("MPBonus") or 0) then Kit.AddManpower(q, MPC.Regen * (q:GetAttribute("MPRegenMul") or 1) * (q:GetAttribute("MPRegenPenalty") or 1)) end
			end
		end
	end)
end
-- (14 Dec 2026: at most one order every CMD_GAP seconds per player - the extra ones are dropped. There was no limit,
-- so a client could flood the server with placement checks.)
local CMD_GAP = 0.2
local lastCmd = setmetatable({}, { __mode = "k" })
local lastTooFast = setmetatable({}, { __mode = "k" })
Kit.Bind(Cmd.OnServerEvent, function(pl, action, id, p, dir, kind)
	if not Kit.IsMember(pl) then return end
	local t = os.clock()
	if t - (lastCmd[pl] or -1) < CMD_GAP then
		-- (one short reply per burst, so a dropped order isn't a silent one)
		if t - (lastTooFast[pl] or -10) > 3 then lastTooFast[pl] = t; Feed:FireClient(pl, 0, "Too fast - one order at a time") end
		return
	end
	lastCmd[pl] = t
	if action == "Use" and typeof(id) == "string" then
		current = pl
		local ok, err = pcall(use, id, p, dir, kind)
		current = nil
		if not ok then warn("[Support] " .. tostring(err)) end
	elseif action == "Order" and typeof(id) == "string" then
		-- (an order to the support units already out: p = the spot to DEFEND, nil = FOLLOW)
		current = pl
		local ok, err = pcall(order, id, p)
		current = nil
		if not ok then warn("[Support] order: " .. tostring(err)) end
	elseif action == "DigInSite" then
		local ok, err = pcall(DigIn.Site, pl, id, p)
		if not ok then warn("[Support] dig-in site: " .. tostring(err)) end
	end
end)

-- new area: emplacements are left behind
ZoneMap.Changed:Connect(function()
	for _, u in nests do
		if not u.Destroyed then u.Destroyed = true; Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil end
		if u.Gunner then u.Gunner:Destroy() end
	end
	for _, u in aaGuns do
		if not u.Destroyed then u.Destroyed = true; Battle.Tanks[u] = nil; Battle.TankByModel[u.Model] = nil end
		for _, g in u.Crew or {} do g:Destroy() end
	end
	table.clear(nests); table.clear(guns); table.clear(aaGuns)
	for k, u in vehicles do
		vehicles[k] = nil
		u.Destroyed = true; removeMobile(u)
		if u.Model then u.Model:Destroy() end
	end
	Fighters.Clear()
	AirWar.Clear()
	clearEnemyAA()     -- (the new front's enemy AA comes from ZoneMap.OnArrive above)
	folder:ClearAllChildren()
	Kit.SupportUnits():ClearAllChildren()      -- (the AT guns, and the support tanks Events hasn't already taken away)
end)

-- Studio testing only (no Supplies spent): player attribute SupportTest = "AAGun x,y,z" | "MobileAA"
if RunService:IsStudio() then
	Kit.Bind(player:GetAttributeChangedSignal("SupportTest"), function()
		local v = player:GetAttribute("SupportTest")
		if typeof(v) ~= "string" or v == "" then return end
		player:SetAttribute("SupportTest", nil)
		local ok, err = pcall(function()
			local vk, vid = v:match("^(%w+) (AA_[%w_]+)$")
			local sx, sz = v:match("^Strafe ([%-%d%.]+),([%-%d%.]+)$")
			local kind, bx, bz = v:match("^(%a+) ([%-%d%.]+),([%-%d%.]+)$")
			if sx then
				local at = Vector3.new(tonumber(sx), 4, tonumber(sz))
				task.spawn(strafe, at, Vector3.new(1, 0, 0), S.ById.Strafe)
			elseif kind == "Bomb" or kind == "GroundPound" then
				local at = Vector3.new(tonumber(bx), 4, tonumber(bz))
				task.spawn(kind == "Bomb" and bomb or pound, at, Vector3.new(1, 0, 0), S.ById[kind])
			elseif v == "EnemyAA" then deployEnemyAA()
			elseif v == "AntiCAS" then Fighters.LaunchFlight("Allied", 150)
			elseif v == "EnemyFighters" then Fighters.Launch("Axis", 3, 90)
			elseif vk then local _, why = spawnMobile(vk, vid); if why then warn("[Support] test: " .. why) end
			elseif v == "MobileAA" or v == "HeavyAA" then spawnMobile(v)
			else
				local w, x, y, z = v:match("(AA%w*) ([%-%d%.]+),([%-%d%.]+),([%-%d%.]+)")
				if x then
					local p = Vector3.new(tonumber(x), tonumber(y), tonumber(z))
					local g = groundBelow(p, 6); if g then p = g.Position end
					placeAA(p, threatYaw(p), w == "AAHeavyGun" and "Heavy" or "Light")
				end
			end
		end)
		if not ok then warn("[Support] test: " .. tostring(err)) end
	end)
end
-- the AA guns: a tenth of a second per turn (the quad .50 fires four rounds every quarter second)
task.spawn(function()
	while Kit.Alive() do
		local t = os.clock()
		for _, u in aaGuns do
			local ok, err = pcall(aaStep, u, t)
			if not ok and not u.Warned then u.Warned = true; warn("[Support] AA gun: " .. tostring(err)) end
		end
		for _, u in enemyAA do
			local ok, err = pcall(aaStep, u, t)
			if not ok and not u.Warned then u.Warned = true; warn("[Support] enemy flak: " .. tostring(err)) end
		end
		for _, mu in vehicles do
			if not mu.Destroyed then
				local ok, err = pcall(aaStep, mu, t)
				if not ok and not mu.Warned then mu.Warned = true; warn("[Support] mobile AA: " .. tostring(err)) end
				pcall(followStep, mu, t)
			end
		end
		task.wait(0.1)
	end
end)
local tick = 0
while Kit.Alive() do
	local t = os.clock()
	for _, u in nests do
		local ok, err = pcall(nestStep, u, t)
		if not ok and not u.Warned then u.Warned = true; warn("[Support] MG nest: " .. tostring(err)) end
	end
	tick += 1
	if tick % 4 == 0 then
		-- how many are out (the menu shows "2 / 4")
		local a, b = alive(nests), alive(guns)
		-- (a party shares the battle's emplacements: every member sees the same counts)
		for _, player in Kit.Each() do
		if player:GetAttribute("N_MGNest") ~= a then player:SetAttribute("N_MGNest", a) end
		if player:GetAttribute("N_ATGun") ~= b then player:SetAttribute("N_ATGun", b) end
		local c, hc = 0, 0
		for _, a in aaGuns do if not a.Destroyed then if a.Weight == "Heavy" then hc += 1 else c += 1 end end end
		if player:GetAttribute("N_AAGun") ~= c then player:SetAttribute("N_AAGun", c) end
		if player:GetAttribute("N_AAHeavyGun") ~= hc then player:SetAttribute("N_AAHeavyGun", hc) end
		local fc = inAir[airKey("AntiCAS", player)] and 1 or 0
		if player:GetAttribute("N_AntiCAS") ~= fc then player:SetAttribute("N_AntiCAS", fc) end
		for _, k in { "MobileAA", "HeavyAA" } do
			local d = 0
			for key, u in vehicles do if (key == k or key:sub(1, #k + 1) == k .. "#") and not u.Destroyed then d += 1 end end
			if player:GetAttribute("N_" .. k) ~= d then player:SetAttribute("N_" .. k, d) end
		end
		for id in S.ById do
			local f = inAir[airKey(id, player)] == true
			if (player:GetAttribute("Air_" .. id) == true) ~= f then player:SetAttribute("Air_" .. id, f) end
		end
		end
	end
	task.wait(0.25)
end
folder:Destroy()
return true
