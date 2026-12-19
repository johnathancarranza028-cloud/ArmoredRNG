--[[
	TutorialServer — the scripted targets of the Pacific tutorial (AreaDefs: Tutorial = true):
	  1. a Japanese Type 94 troop truck sits parked at the first objective (first kill: 300 Supplies
	     = the first Supply Crate)
	  2. once someone has put a crate tank in platoon slot #1, a Type 95 Ha-Go digs in at Coconut Grove
	     (first tank kill pays a bonus: unlock slot #2 + a second crate)
	  3. once slot #2 is filled, a Type 98 Ke-Ni takes position on the Airstrip
	Steps advance on player attributes Tut_Truck / Tut_Slot1 / Tut_Tank / Tut_Slot2 (set by Profiles).
]]
local Players = game:GetService("Players")
local ZoneMap = require(game.ReplicatedStorage.Squads.ZoneMap)
local EnemyArmor = require(game.ServerStorage.Combat.EnemyArmor)
local Battle = require(game.ServerStorage.Combat.Battle)

local spawned = {}
local truckDiedAt
local function anyFlag(f) for _, p in Players:GetPlayers() do if p:GetAttribute(f) then return true end end return false end
local function someoneLacks(f) for _, p in Players:GetPlayers() do if p:GetAttribute("ProfileLoaded") and not p:GetAttribute(f) then return true end end return false end
local function ground(x, z)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = { workspace:FindFirstChild("Squads"), Battle.Area():FindFirstChild("Zones") }
	local h = workspace:Raycast(Vector3.new(x, 40, z), Vector3.new(0, -80, 0), rp)
	return h and h.Position or Vector3.new(x, 4, z)
end
local function zoneIndex(id) for i, z in ZoneMap.Data.Zones do if z.id == id then return i end end end
local function alive(u) return u and not u.Destroyed end

-- the first objective: the nearest enemy-held zone to the beachhead
local function firstZone()
	local camp = Battle.Area().Zones.CampAssembly.Position
	local best, bd
	for i, z in ZoneMap.Data.Zones do
		if not z.home then
			local d = (Vector3.new(z.x, 0, z.z) - Vector3.new(camp.X, 0, camp.Z)).Magnitude
			if not bd or d < bd then best, bd = i, d end
		end
	end
	return best
end
local function spawnTruck()
	-- a troop truck parked (not moving) at the first point, broadside to the beach: an easy first kill
	local zi = firstZone()
	if not zi then return end
	local camp = Battle.Area().Zones.CampAssembly.Position
	local flag = ZoneMap.FlagPos(zi)
	local threat = Vector3.new(camp.X - flag.X, 0, camp.Z - flag.Z).Unit
	-- in front of the flag, on the side the platoon comes from
	local p = ground(flag.X + threat.X * 11, flag.Z + threat.Z * 11)
	spawned.Truck = EnemyArmor.Spawn("Truck", CFrame.lookAt(p, p + threat:Cross(Vector3.yAxis)), { Zone = zi })
	local name = ZoneMap.Data.Zones[zi].name
	Battle.Text(p + Vector3.new(0, 6, 0), "Enemy troop truck parked at " .. (name ~= "" and name or "the first point") .. "!", Color3.fromRGB(255, 190, 110))
end
local function spawnTank(id, zoneId, label)
	local zi = zoneIndex(zoneId)
	if not zi then return end
	local camp = Battle.Area().Zones.CampAssembly.Position
	local flag = ZoneMap.FlagPos(zi)
	local threat = Vector3.new(camp.X - flag.X, 0, camp.Z - flag.Z).Unit
	local avoid = {}
	for _, u in EnemyArmor.Units do if alive(u) then table.insert(avoid, u.Pos) end end
	local p, yaw = EnemyArmor.FindPosition(flag, threat, zi, avoid, 16)
	p = p or flag
	spawned[id] = EnemyArmor.Spawn(id, CFrame.new(p) * CFrame.Angles(0, (yaw or 0) + math.rad(25), 0), { Zone = zi, Threat = threat })
	Battle.Text(p + Vector3.new(0, 6, 0), label, Color3.fromRGB(255, 150, 90))
end

ZoneMap.Changed:Connect(function() table.clear(spawned); truckDiedAt = nil end)
EnemyArmor.Killed:Connect(function(id) if id == "Truck" then truckDiedAt = os.clock() end end)

while true do
	task.wait(1)
	if ZoneMap.Def and ZoneMap.Def.Tutorial and #Players:GetPlayers() > 0 then
		-- 1. the truck (again later for anyone who joined after it was destroyed)
		if not alive(spawned.Truck) and someoneLacks("Tut_Truck") and (not truckDiedAt or os.clock() - truckDiedAt > 20) and os.clock() > 6 then
			spawnTruck()
		end
		-- 2. the Ha-Go, once a crate tank is in slot #1
		if not spawned.HaGo and anyFlag("Tut_Slot1") then
			spawnTank("HaGo", "CoconutGrove", "Japanese Ha-Go tank at Coconut Grove!")
		end
		-- 3. the Ke-Ni on the airstrip once slot #2 is filled
		if not spawned.KeNi and anyFlag("Tut_Slot2") then
			spawnTank("KeNi", "Airstrip", "Japanese Ke-Ni tank on the Airstrip!")
		end
	end
end
