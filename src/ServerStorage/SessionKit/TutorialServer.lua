--[[
	TutorialServer (session) — the scripted targets of THIS player's Pacific tutorial (AreaDefs: Tutorial = true):
	  1. a Type 94 troop truck parked behind the Seawall flag (first kill: 300 Supplies = the first crate)
	  2. a few seconds after the truck is killed (4 Dec: it used to wait for the shop steps - slot #2 and a crate -
	     which held the first real fight back by a minute or two): AMBUSH — a Chi-Ha rolls onto Seawall and knocks out every tank it
	     sees with a single shot. The player learns what a loss costs: a tank spends 8 s under repair (tutorial only) at
	     the beachhead. When the tank comes back out it drives straight back to Seawall; by then the Chi-Ha's
	     gun has jammed and one hit finishes it.
	  3. then a Type 95 Ha-Go digs in at Coconut Grove (first proper tank fight: bonus Supplies, slot #2)
	  4. once slot #2 is filled, a Type 98 Ke-Ni takes position on the Airstrip
	  5. and an old Type 89 I-Go guards the Command Bunker, the last point on the beach
	Flags (player attributes, Profiles): Tut_Truck, Tut_Slot1, Tut_AmbushHit, Tut_Respawned, Tut_Ambush, Tut_Tank,
	Tut_Slot2.
]]
local Kit = require(script.Parent.Kit)
local ZoneMap = require(script.Parent.ZoneMap)
local EnemyArmor = require(script.Parent.EnemyArmor)
local Battle = require(script.Parent.Battle)
local Profiles = require(game.ServerStorage.Profiles)
local player = Kit.Player

local spawned = {}
local truckDiedAt
local function has(f) return player:GetAttribute(f) == true end
local function setFlag(f) if not has(f) then Profiles.Flag(player, f, true) end end
local function ground(x, z)
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { workspace:FindFirstChild("Squads"), Battle.Area():FindFirstChild("Zones") }
	local h = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -80, 0), rp)
	return h and h.Position or Vector3.new(x, 4, z)
end
local function zoneIndex(id) for i, z in ZoneMap.Data.Zones do if z.id == id then return i end end end
local function alive(u) return u and not u.Destroyed end
local function camp() return Battle.Area().Zones.CampAssembly.Position end
local function firstZone()
	local c = camp()
	local best, bd
	for i, z in ZoneMap.Data.Zones do
		if not z.home then
			local d = (Vector3.new(z.x, 0, z.z) - Vector3.new(c.X, 0, c.Z)).Magnitude
			if not bd or d < bd then best, bd = i, d end
		end
	end
	return best
end
local function spawnTruck()
	local zi = firstZone()
	if not zi then return end
	local c = camp()
	local flag = ZoneMap.FlagPos(zi)
	local threat = Vector3.new(c.X - flag.X, 0, c.Z - flag.Z).Unit
	-- parked in the crossroads behind the flag (where the beach road meets the east-west road), broadside on;
	-- falls back to 12 studs behind the flag if the area has no marked crossroads
	local cx = Battle.Area():FindFirstChild("TutorialTruckSpot", true)
	local p = cx and ground(cx.Position.X, cx.Position.Z) or ground(flag.X - threat.X * 12, flag.Z - threat.Z * 12)
	spawned.Truck = EnemyArmor.Spawn("Truck", CFrame.lookAt(p, p + threat:Cross(Vector3.yAxis)), { Zone = zi })
	local name = ZoneMap.Data.Zones[zi].name
	Battle.Text(p + Vector3.new(0, 6, 0), "Enemy troop truck parked at " .. (name ~= "" and name or "the first point") .. "!", Color3.fromRGB(255, 190, 110))
end
local function spawnTank(id, zi, label)
	if not zi then return end
	local c = camp()
	local flag = ZoneMap.FlagPos(zi)
	local threat = Vector3.new(c.X - flag.X, 0, c.Z - flag.Z).Unit
	local avoid = {}
	for _, u in EnemyArmor.Units do if alive(u) then table.insert(avoid, u.Pos) end end
	local p, yaw = EnemyArmor.FindPosition(flag, threat, zi, avoid, 16)
	p = p or flag
	local u = EnemyArmor.Spawn(id, CFrame.new(p) * CFrame.Angles(0, (yaw or 0) + math.rad(25), 0), { Zone = zi, Threat = threat })
	Battle.Text(p + Vector3.new(0, 6, 0), label, Color3.fromRGB(255, 150, 90))
	return u
end

-- ---------- the ambush ----------
local ambush = { Phase = nil }
local function myUnits()
	local f = workspace.Squads:FindFirstChild(player.Name)
	return f and f:GetChildren() or {}
end
local function spawnAmbush()
	local zi = firstZone()
	local u = spawnTank("ChiHa", zi, "AMBUSH! A Chi-Ha has rolled onto " .. ZoneMap.Data.Zones[zi].name .. "!")
	if not u then return end
	-- a gun that knocks out anything in one hit, and armour nothing scratches — for now
	u.Gun = table.clone(u.Gun); u.Gun.Pen = 999; u.Gun.Dmg = 9999; u.Gun.Reload = 2.5; u.Reload = 2.5
	u.Health, u.MaxHealth = 1e6, 1e6
	u.Model:SetAttribute("Health", 100); u.Model:SetAttribute("MaxHealth", 100)
	u.Ambush = true
	spawned.Ambush = u
	ambush.Phase = "Hunting"; ambush.Since = os.clock()
end
local function jamAmbush()
	local u = spawned.Ambush
	if not alive(u) then return end
	ambush.Phase = "Jammed"
	u.CannonReady = math.huge
	u.MGReady = math.huge; u.HullMGReady = math.huge
	u.Secondaries = {}
	u.Health, u.MaxHealth = 1, 60
	u.Model:SetAttribute("Health", 1); u.Model:SetAttribute("MaxHealth", 60)
	Battle.Text(u.Pos + Vector3.new(0, 6, 0), "The Chi-Ha's gun has jammed!", Color3.fromRGB(255, 220, 120))
end
Kit.Bind(Kit.Respawned.Event, function()
	if ambush.Phase == "Waiting" then
		setFlag("Tut_Respawned")
		jamAmbush()
		task.delay(1, function() if alive(spawned.Ambush) then Kit.Order:Fire(firstZone()) end end)
	end
end)

ZoneMap.Changed:Connect(function() table.clear(spawned); truckDiedAt = nil; ambush.Phase = nil end)
EnemyArmor.Killed:Connect(function(id)
	if id == "Truck" then truckDiedAt = os.clock() end
	if id == "ChiHa" and ambush.Phase then
		ambush.Phase = "Done"
		setFlag("Tut_Ambush")
		Profiles.Award(player, 150, "Ambush avenged")
	end
end)

local started = os.clock()
while Kit.Alive() do
	task.wait(1)
	if ZoneMap.Def and ZoneMap.Def.Tutorial and player:GetAttribute("ProfileLoaded") then
		-- 1. the truck (again later if it was lost before it paid out)
		if not alive(spawned.Truck) and not has("Tut_Truck") and (not truckDiedAt or os.clock() - truckDiedAt > 20) and os.clock() - started > 6 then
			spawnTruck()
		end
		-- 2. the ambush, 5 s after the truck went up (at once if the profile already had the truck)
		if has("Tut_Truck") and not has("Tut_Ambush") and (not truckDiedAt or os.clock() - truckDiedAt > 5) then
			if not ambush.Phase and not alive(spawned.Ambush) then spawnAmbush() end
			if ambush.Phase == "Hunting" then
				-- every tank the player fields knocked out (or the tank was lost some other way): the lesson starts
				local any, dead = false, false
				for _, m in myUnits() do
					any = true
					if m:GetAttribute("State") == "Destroyed" then dead = true end
				end
				if dead then
					setFlag("Tut_AmbushHit")
					ambush.Phase = "Waiting"
				elseif os.clock() - ambush.Since > 90 and any then
					-- never sent the tank in: the Chi-Ha comes looking
					Kit.Order:Fire(firstZone())
					ambush.Since = os.clock()
				end
			end
		end
		-- the island taken: the tutorial is done (the daily-reward pop-up waits for this, and AUTO is free from here)
		if not has("Tut_Done") and ZoneMap.Cleared() then setFlag("Tut_Done") end
		-- 3. the Ha-Go, once the ambush is dealt with
		if not spawned.HaGo and has("Tut_Ambush") then
			spawned.HaGo = spawnTank("HaGo", zoneIndex("CoconutGrove"), "Japanese Ha-Go tank at Coconut Grove!") or true
		end
		-- 4. the Ke-Ni on the airstrip, also once the ambush is dealt with
		if not spawned.KeNi and has("Tut_Ambush") then
			spawned.KeNi = spawnTank("KeNi", zoneIndex("Airstrip"), "Japanese Ke-Ni tank on the Airstrip!") or true
		end
		-- 5. the Type 89 I-Go at the Command Bunker, also once the ambush is dealt with
		if not spawned.Type89 and has("Tut_Ambush") then
			spawned.Type89 = spawnTank("Type89", zoneIndex("CommandBunker"), "An old Type 89 I-Go guards the Command Bunker!") or true
		end
	end
end
return true
