--[[
	Battle — shared combat state for the server (tanks, soldiers, damage, explosions).
	Required by SquadServer (tanks), EnemyServer (infantry) and ZoneServer (contested zones).
]]
local Players = game:GetService("Players")
local Battle = {}
Battle.Tanks = {}      -- [unitTable] = true   (unit: Model, Pos, Yaw, Pitch, Health, ...)
Battle.Soldiers = {}   -- [soldierTable] = true (soldier: Model, Hum, Root, Role, ...)
Battle.TankByModel = {}
Battle.SoldierByModel = {}
local FxRemote = game.ReplicatedStorage.Combat.Fx
local Destruction -- set lazily (circular require)

function Battle.Fx(kind: string, ...)
	FxRemote:FireAllClients(kind, ...)
end
-- loud things (gunfire, explosions) — infantry nearby hear them and react
Battle.NoiseEvent = Instance.new("BindableEvent")
function Battle.Noise(pos: Vector3, radius: number)
	Battle.NoiseEvent:Fire(pos, radius)
end
function Battle.Text(pos: Vector3, text: string, color: Color3)
	FxRemote:FireAllClients("Text", pos, text, color)
end

-- glass windows are see-through for sight lines and shots
Battle.Glass = {}
-- the active area's folder (areas are swapped as the campaign moves on)
function Battle.Area()
	local f = workspace:FindFirstChild("Areas")
	return f and f:FindFirstChild(f:GetAttribute("Active") or "") or workspace.Areas.Leningrad
end
function Battle.RefreshGlass()
workspace.Areas:GetAttributeChangedSignal("Active"):Connect(Battle.RefreshGlass)
	table.clear(Battle.Glass)
	local bf = Battle.Area():FindFirstChild("Buildings")
	if not bf then return end
	for _, b in bf:GetChildren() do
		for _, p in b:GetChildren() do
			if p:IsA("BasePart") and p.Name == "Window" and p.Transparency > 0.4 then table.insert(Battle.Glass, p) end
		end
	end
end
Battle.RefreshGlass()

-- walk up every enclosing model (turret, gun, crew and gear sub-models included)
function Battle.UnitFromPart(p: Instance)
	local m = p:FindFirstAncestorWhichIsA("Model")
	while m do
		if Battle.TankByModel[m] then return Battle.TankByModel[m] end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end
function Battle.SoldierFromPart(p: Instance)
	local m = p:FindFirstAncestorWhichIsA("Model")
	while m do
		if Battle.SoldierByModel[m] then return Battle.SoldierByModel[m] end
		m = m:FindFirstAncestorWhichIsA("Model")
	end
	return nil
end

-- ---------------- tank armour ----------------
-- facing of a hit from the incoming direction, in the hull's frame
function Battle.HitFacing(u, dir: Vector3): string
	if dir.Y < -0.5 then return "Top" end
	local hull = CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw, 0)
	local l = hull:VectorToObjectSpace(-Vector3.new(dir.X, 0, dir.Z).Unit) -- points from the tank toward the shooter
	local a = math.deg(math.atan2(l.X, -l.Z))
	if math.abs(a) <= 45 then return "Front" elseif math.abs(a) >= 135 then return "Rear" end
	return "Side"
end
Battle.ArmorMult = { Front = 0.2, Side = 0.75, Rear = 1.1, Top = 1.25 }
function Battle.DamageTank(u, hitPos: Vector3, dir: Vector3, base: number, source: string?)
	if not u or u.Destroyed then return end
	local facing = Battle.HitFacing(u, dir)
	local mult = Battle.ArmorMult[facing]
	if facing == "Front" and math.random() < 0.35 then
		Battle.Fx("Spark", hitPos, -dir, 2)
		Battle.Text(hitPos + Vector3.new(0, 2, 0), "Bounced! (front)", Color3.fromRGB(200, 220, 255))
		return
	end
	local dmg = math.floor(base * mult * (u.Armor or 1) + 0.5)
	u.Health = math.max(0, u.Health - dmg)
	u.Model:SetAttribute("Health", u.Health)
	u.LastHit = os.clock(); u.LastHitDir = dir
	local msg = string.format("-%d %s", dmg, facing == "Top" and "TOP" or facing:upper())
	if facing == "Side" and math.random() < 0.3 then
		u.ImmobileUntil = os.clock() + 7
		u.Model:SetAttribute("Immobile", true)
		msg ..= "  · Track hit!"
	end
	Battle.Text(hitPos + Vector3.new(0, 2.5, 0), msg, facing == "Front" and Color3.fromRGB(220, 220, 160) or Color3.fromRGB(255, 120, 90))
	if u.Health <= 0 and u.OnDestroyed then u.OnDestroyed(u) end
end

-- ---------------- shells vs plate armour ----------------
local Armor = require(script.Parent.Armor)
local Catalog = require(game.ReplicatedStorage.Squads.TankCatalog)
Battle.Armor = Armor
local OUT_COL = { Pen = Color3.fromRGB(255, 120, 70), Weak = Color3.fromRGB(255, 70, 50), NoPen = Color3.fromRGB(205, 215, 225),
	Ricochet = Color3.fromRGB(120, 220, 255), Skim = Color3.fromRGB(150, 230, 255) }
-- a shell / AT round strikes vehicle u. gun = TankCatalog.Guns entry or id; shooter (unit or soldier) optional
local Modules = require(game.ServerStorage.Combat.Modules)
Battle.Modules = Modules
function Battle.ShellHit(u, part: BasePart?, pos: Vector3, dir: Vector3, gun, dist: number, shooter)
	if not u or u.Destroyed then return end
	if u.InSafe then Battle.Fx("Spark", pos, -dir, 2) return end     -- base camp is a safe zone
	if type(gun) == "string" then gun = Catalog.Guns[gun] end
	if not gun then return end
	dir = dir.Unit
	if shooter and shooter.PenBonus and (dist or 50) < 60 then gun = table.clone(gun); gun.Pen *= shooter.PenBonus end
	local r = Armor.Resolve(u, part, pos, dir, gun, dist or 50)
	-- a shell striking the gun barrel itself bends or holes it, whatever the armour did
	local onBarrel = part and (part.Name == "Barrel" or part.Name:find("Barrel") ~= nil or part.Name:find("Gun") ~= nil) and not part.Name:find("Machine")
	if onBarrel and gun.Cal >= 20 and u.Health > 0 and math.random() < 0.55 * (u.SpallMul or 1) then
		Modules.Damage(u, "Barrel")
		Battle.Text(pos + Vector3.new(0, 3.8, 0), "Barrel damaged!", Color3.fromRGB(255, 200, 120))
	end
	local above = pos + Vector3.new(0, 2.6, 0)
	if r.Outcome == "Ricochet" or r.Outcome == "Skim" then
		local out = (dir - 2 * dir:Dot(r.Normal) * r.Normal).Unit
		out = (out + Vector3.new(math.random() - 0.5, math.random() * 0.4, math.random() - 0.5) * 0.25).Unit
		Battle.Fx("Ricochet", pos, dir, out, gun.Cal >= 50)
		Battle.Text(above, r.Outcome == "Skim" and "SKIMMED OFF!" or string.format("RICOCHET!  (%s, %d°)", r.Plate, math.floor(r.Angle + 0.5)), OUT_COL[r.Outcome])
		Battle.Noise(pos, 50)
		return r
	end
	if r.Outcome == "NoPen" then
		Battle.Fx("NonPen", pos, r.Normal, gun.Cal)
		local msg = string.format("NO PENETRATION · %s %d mm", r.Plate, r.Eff)
		if r.Damage >= 1 then msg ..= string.format("  (shock -%d)", math.floor(r.Damage + 0.5)) end
		Battle.Text(above, msg, OUT_COL.NoPen)
		if (gun.HE or 0) >= 1 then Battle.Fx("Explosion", pos, r.Normal, gun.HE) end
	else
		Battle.Fx("Pen", pos, r.Normal, gun.Cal)
		Battle.Text(above, string.format("%s %s -%d", r.Weak and "WEAK SPOT!" or "PENETRATED ·", r.Plate, math.floor(r.Damage + 0.5)), r.Weak and OUT_COL.Weak or OUT_COL.Pen)
	end
	Battle.Noise(pos, 60)
	if r.Damage > 0 then
		u.Health = math.max(0, u.Health - r.Damage)
		u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
		u.LastHit = os.clock(); u.LastHitDir = dir; u.LastShooter = shooter
	end
	-- crew / component hits on a penetration
	if r.Outcome == "Pen" and u.Health > 0 then
		local now = os.clock()
		local sp = u.SpallMul or 1         -- spall liners: fewer internal hits
		local up = above + Vector3.new(0, 1.2, 0)
		local partName = part and part.Name or ""
		if r.PlateId == "Driver" or r.PlateId == "Visor" then
			u.ImmobileUntil = now + 9; u.Model:SetAttribute("Immobile", true)
			Battle.Text(up, "Driver hit!", Color3.fromRGB(255, 200, 120))
		elseif (r.PlateId == "SideLow" or r.PlateId == "Lower" or partName == "Track" or partName:find("Wheel") or partName:find("wheel")) and math.random() < 0.6 * sp then
			Modules.Damage(u, "Track")
			Battle.Text(up, "Track broken! (field repair)", Color3.fromRGB(255, 200, 120))
		elseif (r.PlateId == "Rear" or (r.Face == "Top" and not r.Turret)) and math.random() < 0.55 * sp then
			Modules.Damage(u, "Engine")
			Battle.Text(up, "Engine damaged! (field repair)", Color3.fromRGB(255, 170, 90))
			if math.random() < 0.35 then u.BurnUntil = now + 6; Battle.Text(up + Vector3.new(0, 1.1, 0), "Engine fire!", Color3.fromRGB(255, 160, 80)) end
		elseif r.Turret and (r.PlateId == "Mantlet" or r.Face == "Front") and math.random() < 0.3 * sp then
			Modules.Damage(u, "Barrel")
			Battle.Text(up, "Gun knocked out!", Color3.fromRGB(255, 200, 120))
		elseif r.Turret and math.random() < 0.3 * sp then
			u.GunnerHurtUntil = now + 15
			Battle.Text(up, "Gunner wounded!", Color3.fromRGB(255, 200, 120))
		end
	end
	if u.Health <= 0 and u.OnDestroyed then u.OnDestroyed(u, shooter) end
	return r
end

-- ---------------- infantry ----------------
function Battle.DamageSoldier(s, dmg: number)
	if s and not s.Dead and s.Hum then s.Hum:TakeDamage(dmg) end
end

-- params for shells/bullets: ignore zone markers, nav markers, glass (handled separately) and the shooter
function Battle.ShotParams(ignore: { Instance })
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local A = Battle.Area()
	local list = { A:FindFirstChild("Zones") }
	if A:FindFirstChild("Buildings") then
		for _, b in A.Buildings:GetChildren() do
			local n = b:FindFirstChild("Nav"); if n then table.insert(list, n) end
		end
	end
	for _, x in ignore do table.insert(list, x) end
	rp.FilterDescendantsInstances = list
	return rp
end

-- high explosive: kills infantry nearby (behind-cover check), damages buildings, light damage to tanks
function Battle.Explode(pos: Vector3, normal: Vector3, radius: number, hitPart: BasePart?, dir: Vector3?, power: number?)
	Destruction = Destruction or require(script.Parent.Destruction)
	Battle.Fx("Explosion", pos, normal, radius)
	Battle.Noise(pos, 90)
	local rp = Battle.ShotParams({})
	for s in Battle.Soldiers do
		if not s.Dead and s.Root then
			local d = (s.Root.Position - pos).Magnitude
			if d < radius * 1.6 then
				-- is the blast blocked by a wall?
				local to = s.Root.Position - pos
				local hit = workspace:Raycast(pos + normal * 0.3, to, rp)
				local blocked = hit and not hit.Instance:IsDescendantOf(s.Model)
				if not blocked or d < 1.2 then
					if d < radius then Battle.DamageSoldier(s, 200) else Battle.DamageSoldier(s, 60) end
				end
			end
		end
	end
	if hitPart then Destruction.Hit(hitPart, pos, normal, dir or -normal, power or 1) end
end

return Battle
