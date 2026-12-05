local Kit = require(script.Parent.Kit)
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
Battle.Allies = {}     -- [soldierTable] = true: friendly AI infantry (Advance event) - the Axis shoots at these
local FxRemote = game.ReplicatedStorage.Combat.Fx
local Destruction -- set lazily (circular require)

function Battle.Fx(kind: string, ...)
	Kit.FireAll(FxRemote, kind, ...)
end
-- ---------- smoke ----------
-- Smoke screens (tank smoke dischargers, mortar bombs, canisters, thrown grenades): each cloud is a sphere
-- that blocks sight lines through it - both ways - while it lasts. It billows up to full size over `Grow`
-- seconds after it lands (`Delay` after the call: the grenade's flight), holds, then thins out over its
-- last 6 seconds. Everything that decides who can see whom (tank crews, AT guns, infantry) asks SmokeBlocks.
Battle.Smoke = {}
function Battle.AddSmoke(p: Vector3, r: number, life: number, delay: number?, grow: number?)
	local t0 = os.clock() + (delay or 0)
	local c = { P = p, R = r, T0 = t0, T1 = t0 + life, Grow = grow or 2.5 }
	table.insert(Battle.Smoke, c)
	return c
end
local function smokeR(c, now)
	if now < c.T0 then return 0 end
	local r = c.R * math.min(1, (now - c.T0) / c.Grow)
	local left = c.T1 - now
	if left < 6 then r *= math.max(0, left / 6) end
	return r
end
Battle.SmokeRadius = smokeR
-- does a cloud stand between a and b? (the closest point of the sight line to the cloud's centre lies inside
-- its dense core - the outer fringe of a cloud is thin enough to see a shape through)
function Battle.SmokeBlocks(a: Vector3, b: Vector3): boolean
	local list = Battle.Smoke
	if #list == 0 then return false end
	local now = os.clock()
	local ab = b - a
	local L2 = ab:Dot(ab)
	local i = 1
	while i <= #list do
		local c = list[i]
		if now > c.T1 then
			list[i] = list[#list]; list[#list] = nil
		else
			local r = smokeR(c, now) * 0.85
			if r > 0.5 then
				local t = L2 > 1e-6 and math.clamp((c.P - a):Dot(ab) / L2, 0, 1) or 0
				if (a + ab * t - c.P).Magnitude < r then return true end
			end
			i += 1
		end
	end
	return false
end
function Battle.ClearSmoke() table.clear(Battle.Smoke) end

-- loud things (gunfire, explosions) — infantry nearby hear them and react
Battle.NoiseEvent = Instance.new("BindableEvent")
function Battle.Noise(pos: Vector3, radius: number)
	Battle.NoiseEvent:Fire(pos, radius)
end
function Battle.Text(pos: Vector3, text: string, color: Color3)
	Kit.FireAll(FxRemote, "Text", pos, text, color)
end

-- glass windows are see-through for sight lines and shots
Battle.Glass = {}
-- the active area's folder (areas are swapped as the campaign moves on)
function Battle.Area()
	return Kit.AreaFolder() or workspace.Areas:FindFirstChildWhichIsA("Model")
end
function Battle.RefreshGlass()
	table.clear(Battle.Glass)
	local bf = Kit.Map("Buildings")
	if not bf then return end
	for _, b in bf:GetChildren() do
		for _, p in b:GetChildren() do
			if p:IsA("BasePart") and p.Name == "Window" and p.Transparency > 0.4 then table.insert(Battle.Glass, p) end
		end
	end
end
Battle.RefreshGlass()
task.defer(function() require(script.Parent.ZoneMap).Changed:Connect(Battle.RefreshGlass) end)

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
	if Kit.GodMode and u.Side == "Allied" then Battle.Fx("Spark", hitPos, -dir, 2) return end   -- admin god mode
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
	if facing == "Side" and math.random() < 0.3 and not (u.Spec and u.Spec.Static) then
		-- (a BT just drops onto its road wheels and keeps going)
		if Battle.Modules and Battle.Modules.Convertible and Battle.Modules.Convertible(u) then
			msg ..= "  · Track hit! (on wheels)"
		else
			u.ImmobileUntil = os.clock() + 7
			u.Model:SetAttribute("Immobile", true)
			msg ..= "  · Track hit!"
		end
	end
	Battle.Text(hitPos + Vector3.new(0, 2.5, 0), msg, facing == "Front" and Color3.fromRGB(220, 220, 160) or Color3.fromRGB(255, 120, 90))
	if u.Health <= 0 and u.OnDestroyed then u.OnDestroyed(u) end
end

-- ---------------- shells vs plate armour ----------------
local Armor = require(game.ServerStorage.Combat.Armor)
local Catalog = require(game.ReplicatedStorage.Squads.TankCatalog)
Battle.Armor = Armor
local OUT_COL = { Pen = Color3.fromRGB(255, 120, 70), Weak = Color3.fromRGB(255, 70, 50), NoPen = Color3.fromRGB(205, 215, 225),
	Ricochet = Color3.fromRGB(120, 220, 255), Skim = Color3.fromRGB(150, 230, 255) }
-- a shell / AT round strikes vehicle u. gun = TankCatalog.Guns entry or id; shooter (unit or soldier) optional
local Modules = require(game.ServerStorage.Combat.Modules)
Battle.Modules = Modules
local Crew = require(game.ServerStorage.Combat.Crew)
Battle.Crew = Crew
-- ---------------- inside the tank: running gear, compartments, ammunition ----------------
local GEAR_WORDS = { "track", "wheel", "link", "sprocket", "idler", "roller", "bogie", "tread", "suspension" }
function Battle.IsRunningGear(u, part: BasePart): boolean
	local m = u.Model
	if m and ((m:FindFirstChild("Turret") and part:IsDescendantOf(m.Turret)) or (m:FindFirstChild("Secondary") and part:IsDescendantOf(m.Secondary))) then return false end
	local n = part.Name:lower()
	if n:find("fender") or n:find("box") then return false end
	for _, w in GEAR_WORDS do if n:find(w, 1, true) then return true end end
	return false
end
-- engine at the back and the gearbox in front (German, American, British, Japanese, French tanks) or both at the
-- back (Soviet: T-34, KV, IS, BT, T-26, T-60/70, SU / ISU) - and the self-propelled guns with the engine up front
local REAR_DRIVE = { "^T34", "^T3485", "^KV", "^IS", "^BT", "^T26", "^T28", "^T35", "^T50", "^T60", "^T70", "^SU", "^ISU", "^SMK", "^T44" }
local FRONT_ENGINE = { "^SU76", "^Hetzer", "^Marder", "^Wespe", "^M7", "^Nashorn", "^Hummel", "^StuH" }
local function idMatch(id, list) for _, p in list do if id:find(p) then return true end end return false end
-- the compartment behind the spot a round went in: { Name = "Engine"|"Transmission"|"Fighting"|"Fuel"|"Turret"..., Ammo = 0..1 }
function Battle.Compartment(u, pos: Vector3, r)
	local m = u.Model
	if not m then return nil end
	local id = tostring(m:GetAttribute("TankId") or u.TankId or "")
	local hs = m:GetAttribute("HullSize") or Vector3.new(3.4, 3.2, 8)
	if r and r.Turret then
		-- the turret: the bustle at the back carries the ready rounds on most tanks
		local t = m:FindFirstChild("Turret")
		local tl = t and t:GetPivot():PointToObjectSpace(pos) or Vector3.zero
		return { Name = "Turret", Ammo = tl.Z > 0.15 and 0.75 or 0.18 }
	end
	local hull = CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw or 0, 0)
	local l = hull:PointToObjectSpace(pos)
	local zf = math.clamp(l.Z / math.max(1, hs.Z / 2), -1.2, 1.2)    -- -1 the nose .. +1 the tail
	local yf = math.clamp(l.Y / math.max(1, hs.Y), 0, 1.2)           -- 0 the ground .. 1 the roof
	local frontEngine = idMatch(id, FRONT_ENGINE)
	local rearDrive = idMatch(id, REAR_DRIVE)
	if frontEngine then
		if zf < -0.4 then return { Name = "Engine" } end
		return { Name = "Fighting", Ammo = (zf > -0.4 and zf < 0.6) and 0.8 or 0.3 }
	end
	-- the engine bay: the back third of the hull, any face (rear plate, rear deck, the sides over the engine)
	if zf > 0.38 then return { Name = "Engine" } end
	-- the gearbox and final drives in the nose, low down (not on the Soviet tanks: theirs are at the back)
	if not rearDrive and zf < -0.62 and yf < 0.5 then return { Name = "Transmission" } end
	-- the fighting compartment: rounds racked along the sides / in the sponsons and on the floor
	local Fside = r and r.Face == "Side"
	if zf > -0.5 and zf < 0.38 then
		-- (Soviet tanks carried fuel tanks along the sides of the fighting compartment too)
		if rearDrive and Fside and zf > 0.05 and yf > 0.3 and math.random() < 0.4 then return { Name = "Fuel" } end
		if Fside and yf > 0.12 and yf < 0.62 then return { Name = "Fighting", Ammo = 1 } end
		return { Name = "Fighting", Ammo = yf < 0.25 and 0.6 or 0.35 }
	end
	-- the driver's and hull gunner's end
	return { Name = "Front", Ammo = rearDrive and 0.35 or 0.2 }
end
function Battle.ShellHit(u, part: BasePart?, pos: Vector3, dir: Vector3, gun, dist: number, shooter)
	if not u or u.Destroyed then return end
	if u.InSafe then Battle.Fx("Spark", pos, -dir, 2) return end     -- base camp is a safe zone
	if Kit.GodMode and u.Side == "Allied" then Battle.Fx("Spark", pos, -dir, 2) return end   -- admin god mode
	if type(gun) == "string" then gun = Catalog.Guns[gun] end
	if not gun then return end
	dir = dir.Unit
	if shooter and shooter.PenBonus and (dist or 50) < 60 then gun = table.clone(gun); gun.Pen *= shooter.PenBonus end
	if shooter and shooter.PenMul and shooter.PenMul ~= 1 then gun = table.clone(gun); gun.Pen *= shooter.PenMul end
	if shooter and shooter.AmbushReady then
		shooter.AmbushReady = false
		gun = table.clone(gun); gun.Dmg *= 1 + (shooter.AmbushBonus or 0)
	end
	-- a round into the running gear (track, road wheels, sprocket, idler) is stopped by it: the track can be
	-- broken, but the hull, the crew and the ammunition behind it are untouched
	if part and not (u.Spec and (u.Spec.Static or u.Spec.Soft)) and Battle.IsRunningGear(u, part) then
		local above0 = pos + Vector3.new(0, 2.6, 0)
		local big = (gun.Cal or 20) >= 20
		local he = (gun.HE or 0) >= 1 or gun.HEShell
		Battle.Fx("NonPen", pos, -dir, gun.Cal, part)
		if he then Battle.Fx("Explosion", pos, -dir, math.max(0.5, gun.HE or 0.5)) end
		Battle.Noise(pos, 50)
		local broke = math.random() < (he and 0.95 or (big and 0.8 or 0.25))
		if broke then
			local l = (CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw or 0, 0)):PointToObjectSpace(pos)
			local side = l.X < 0 and "L" or "R"
			if not Modules.Has(u, "Track") then
				u.Model:SetAttribute("TrackSide", side)
				u.Model:SetAttribute("TrackEnd", l.Z < 0 and "F" or "R")
			end
			Modules.Damage(u, "Track")
			local wheels = Modules.Convertible and Modules.Convertible(u)
			Battle.Text(above0, string.format("TRACK HIT · %s track broken%s", side == "L" and "left" or "right", wheels and " (running on wheels)" or ""), Color3.fromRGB(255, 200, 120))
		else
			Battle.Text(above0, "TRACK HIT · no damage", OUT_COL.NoPen)
		end
		return { Outcome = "NoPen", Damage = 0, Plate = "Track", PlateId = "Track", Face = "Side", Eff = 0, Angle = 0, Gear = true, TrackBroken = broke }
	end
	local r = Armor.Resolve(u, part, pos, dir, gun, dist or 50)
	if workspace:GetAttribute("ArmorLog") then
		local who = shooter and ((shooter.Model and shooter.Model.Name) or shooter.Short) or "?"
		print(string.format("[ArmorLog] %s <- %s (%s) d=%d | %s %s %dmm @%d° eff=%s pen=%s -> %s dmg=%.0f hp=%.0f part=%s",
			u.Short or u.TankId or "?", tostring(gun.Name), who, dist or 0, r.Face or "", r.Plate or "", r.Thickness or 0,
			math.floor((r.Angle or 0) + 0.5), tostring(r.Eff), tostring(r.PenValue), r.Outcome, r.Damage or 0, u.Health, part and part.Name or "nil"))
	end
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
		Battle.Fx("Ricochet", pos, dir, out, gun.Cal >= 50, part, r.Normal, gun.Cal)
		Battle.Text(above, r.Outcome == "Skim" and "SKIMMED OFF!" or string.format("RICOCHET!  (%s, %d°)", r.Plate, math.floor(r.Angle + 0.5)), OUT_COL[r.Outcome])
		Battle.Noise(pos, 50)
		return r
	end
	if r.Outcome == "NoPen" then
		Battle.Fx("NonPen", pos, r.Normal, gun.Cal, part)
		local msg = string.format("%sNO PENETRATION · %s %d mm", gun.Shell and (gun.Shell .. " · ") or "", r.Plate, r.Eff)
		if r.OpenTopBlast then msg = string.format("HE BURST INTO OPEN TOP  -%d", math.floor(r.Damage + 0.5))
		elseif r.Damage >= 1 then msg ..= string.format("  (shock -%d)", math.floor(r.Damage + 0.5)) end
		Battle.Text(above, msg, OUT_COL.NoPen)
		if (gun.HE or 0) >= 1 then Battle.Fx("Explosion", pos, r.Normal, gun.HE) end
	else
		Battle.Fx("Pen", pos, r.Normal, gun.Cal, part)
		Battle.Text(above, string.format("%s%s %s -%d", gun.Shell and (gun.Shell .. " · ") or "", r.Weak and "WEAK SPOT!" or "PENETRATED ·", r.Plate, math.floor(r.Damage + 0.5)), r.Weak and OUT_COL.Weak or OUT_COL.Pen)
	end
	Battle.Noise(pos, 60)
	-- a dug-in assault gun holding its position shrugs some of it off
	if r.Damage > 0 and u.DugInMul and math.abs(u.Speed or 0) < 0.5 then r.Damage *= u.DugInMul end
	if r.Damage > 0 then
		u.Health = math.max(0, u.Health - r.Damage)
		u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
		u.LastHit = os.clock(); u.LastHitDir = dir; u.LastShooter = shooter
	end
	-- what the round does BEHIND the plate (War Thunder style):
	--   APHE / APCBC-HE: the fuse sets off its bursting charge a moment after it gets through - the burst sprays the
	--     whole compartment: several crew, modules, and the ammunition. Through a thin plate the fuse doesn't
	--     start (under ~15 mm effective): it passes through as a solid slug - an overpenetration.
	--   AP solid shot: kills what it hits on its way and throws spall - one man, sometimes two.
	--   APCR: the tungsten core shatters into a narrow cone - usually one man.
	--   HEAT: the jet and its spall - one or two men and whatever module is in line.
	--   HE that gets through a thin plate bursts inside like a big APHE.
	local burst, burstG = false, 0
	if r.Outcome == "Pen" and not (u.Spec and (u.Spec.Static or u.Spec.Soft)) then
		local sh = gun.Shell or (gun.HEAT and "HEAT") or "AP"
		local fill = gun.Filler or 0
		if (sh == "APHE" or sh == "HE") and fill > 0 then
			if (r.Eff or 0) < 15 and sh == "APHE" then
				Battle.Text(above + Vector3.new(0, 1.1, 0), "OVERPENETRATION - fuse didn't start", Color3.fromRGB(220, 220, 200))
			else
				burst, burstG = true, fill
			end
		end
		r.Behind = burst and "Burst" or sh
		if burst and u.Health > 0 then
			-- the burst: a flash and smoke out of the hatches, and extra damage scaling with the charge
			local hc = CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw or 0, 0)
			local inside = hc:PointToWorldSpace(Vector3.new(0, ((u.HullSize and u.HullSize.Y) or 3) * 0.55, 0))
			pcall(Battle.Fx, "Explosion", inside, Vector3.yAxis, math.clamp(0.6 + burstG / 400, 0.6, 2.2))
			local extra = math.clamp(burstG / 6, 4, 60) * (u.SpallMul or 1)
			r.Damage += extra
			Battle.Text(above + Vector3.new(0, 1.1, 0), string.format("%s BURST INSIDE  -%d", gun.RoundName or "SHELL", math.floor(extra + 0.5)), Color3.fromRGB(255, 120, 60))
			u.Health = math.max(0, u.Health - extra)
			u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
		end
	end
	-- where it went in, in the hull's own frame: which compartment is behind that spot
	local Z = r.Outcome == "Pen" and Battle.Compartment(u, pos, r) or nil
	r.Compartment = Z and Z.Name
	-- crew / component hits on a penetration
	if r.Outcome == "Pen" and u.Health > 0 then
		local now = os.clock()
		-- spall liners: fewer internal hits; an APHE shell bursting inside: more (by how much explosive it carried)
		local sp = (u.SpallMul or 1) * (gun.ModuleMul or 1) * (burst and math.clamp(1 + burstG / 120, 1.15, 2.2) or 1)
		local up = above + Vector3.new(0, 1.2, 0)
		local partName = part and part.Name or ""
		if u.Spec and u.Spec.Static then
			-- a towed gun has no tracks, engine or driver: what gets through hurts the crew behind the shield
			-- (HE bursting on the gun nearly always does), or wrecks the gun itself
			if math.random() < (((gun.HEShell or (gun.HE or 0) >= 1) and 0.75) or 0.4) then Battle.CrewHit(u, pos) end
			if u.Health > 0 and r.Turret and math.random() < 0.25 * sp then
				Modules.Damage(u, "Barrel")
				Battle.Text(up, "Gun knocked out!", Color3.fromRGB(255, 200, 120))
			end
		elseif r.PlateId == "Driver" or r.PlateId == "Visor" then
			-- (straight through the driver's plate: the crew hit below takes him)
		-- (a towed gun has no tracks and no engine to knock out: only its barrel and its crew)
		elseif not (u.Spec and u.Spec.Static) and (r.PlateId == "SideLow" or r.PlateId == "Lower" or partName == "Track" or partName:find("Wheel") or partName:find("wheel")) and math.random() < 0.6 * sp then
			-- which track: the side of the hull the shell struck (clients show that side's track thrown)
			local l = (CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw, 0)):PointToObjectSpace(pos)
			local side = l.X < 0 and "L" or "R"
			if not Modules.Has(u, "Track") then
				u.Model:SetAttribute("TrackSide", side)
				-- where along the run it parted (front = -Z), so the client spills it off the right end
				u.Model:SetAttribute("TrackEnd", l.Z < 0 and "F" or "R")
			end
			Modules.Damage(u, "Track")
			Battle.Text(up, (side == "L" and "Left" or "Right") .. " track broken! (field repair)", Color3.fromRGB(255, 200, 120))
		elseif not (u.Spec and u.Spec.Static) and Z and (Z.Name == "Engine" or Z.Name == "Transmission") and math.random() < 0.88 * math.max(1, sp) then
			-- into the engine bay (the rear deck, the rear plate, the side over the engine) or the gearbox up front:
			-- the round is eaten up by the machinery, and the tank limps until it's fixed
			Modules.Damage(u, "Engine")
			Battle.Text(up, Z.Name == "Engine" and "ENGINE HIT · engine damaged (field repair)" or "TRANSMISSION HIT · drive damaged (field repair)", Color3.fromRGB(255, 170, 90))
			if Z.Name == "Engine" and math.random() < 0.3 then u.BurnUntil = now + 6; Battle.Text(up + Vector3.new(0, 1.1, 0), "Engine fire!", Color3.fromRGB(255, 160, 80)) end
		elseif not (u.Spec and u.Spec.Static) and Z and Z.Name == "Fuel" and math.random() < 0.35 * sp then
			u.BurnUntil = now + 7
			Battle.Text(up, "FUEL TANK HIT · fire!", Color3.fromRGB(255, 160, 80))
		elseif r.Turret and (r.PlateId == "Mantlet" or r.Face == "Front") and math.random() < 0.3 * sp then
			Modules.Damage(u, "Barrel")
			Battle.Text(up, "Gun knocked out!", Color3.fromRGB(255, 200, 120))
		end
		-- the crew: the men near where it went in are knocked out - more by a big shell or one that bursts inside
		-- (APHE / HE), fewer behind a spall liner. Seats are refilled by the others after a few seconds.
		if u.Crew and not (u.Spec and u.Spec.Static) then
			local zone = (r.PlateId == "Driver" or r.PlateId == "Visor") and "Driver" or (r.Turret and "Turret" or ((Z and Z.Name == "Engine") and "Rear" or ((r.Face == "Front") and "HullFront" or (r.PlateId == "Rear" and "Rear" or "Hull"))))
			-- (a burst inside reaches the rear compartment too, and the men around it)
			if zone ~= "Rear" or burst then
				local big = math.clamp((gun.Cal or 50) / 75, 0.5, 1.6)
				local n = 0
				local kind = r.Behind or "AP"
				if burst then
					-- the charge: ~1 man per 40 g, up to 4, the first almost always
					local want = math.clamp(1 + burstG / 40, 1, 4)
					for k = 1, math.ceil(want) do
						if math.random() < math.min(0.95, (want - (k - 1))) * (u.SpallMul or 1) then n += 1 end
					end
					-- a big burst reaches the whole fighting compartment, not just the men by the hole
					if burstG >= 100 and zone ~= "Turret" then zone = "Hull" end
				elseif kind == "APCR" then
					if math.random() < 0.55 * sp then n = 1 end
				elseif kind == "HEAT" then
					if math.random() < 0.7 * sp then n = 1 end
					if n > 0 and math.random() < 0.3 * sp then n += 1 end
				else
					-- solid shot: what's in its path, and the spall it knocks off the plate
					if math.random() < (zone == "Driver" and 0.85 or 0.6) * sp then n = 1 end
					if n > 0 and math.random() < 0.2 * big * sp then n += 1 end
				end
				if n > 0 then
					local _, lost = Crew.Hit(u, zone, n, up, Battle)
					if lost then u.Health = 0; u.Model:SetAttribute("Health", 0); u.DeathReason = u.DeathReason or "CREW KNOCKED OUT" end
				end
			end
		end
	end
	-- ammunition rack: a penetration into the fighting compartment or turret can set off the stowed rounds.
	-- Big shells are likelier to do it, and a penetration that kills often does.
	if r.Outcome == "Pen" and not (u.Spec and u.Spec.Soft) and r.PlateId ~= "Rear" then
		local sp = u.SpallMul or 1
		local big = math.clamp((gun.Cal or 50) / 75, 0.4, 1.6)
		local racked = false
		-- (a charge bursting inside sets the stowed rounds off far more often than a slug passing through)
		local bm = burst and math.clamp(1.5 + burstG / 60, 1.5, 4) or 1
		-- (where the rounds are stowed - the hull sides by the fighting compartment / sponsons, the floor, the
		--  turret's ready rack or bustle - a hit there is the one that sets them off; elsewhere it rarely does)
		local inAmmo = Z and Z.Ammo
		local pRack = inAmmo and (0.42 * Z.Ammo) or 0.015
		if Z and Z.Name == "Engine" then pRack = 0 end
		if u.Health > 0 and math.random() < pRack * big * sp * bm then racked = true end
		if u.Health <= 0 and math.random() < (inAmmo and 0.45 or 0.06) * big * math.min(bm, 2) then racked = true end
		if racked then u.AmmoRacked = true; u.Health = 0; u.Model:SetAttribute("Health", 0); u.LastHitDir = dir; u.DeathReason = "AMMO RACK DETONATED" end
	end
	-- how it died (shown to whoever killed it, and to its own driver): War Thunder's kill reasons
	if u.Health <= 0 then
		u.DeathReason = u.DeathReason or (u.CrewLost and "CREW KNOCKED OUT") or (burst and "DESTROYED BY THE BURST INSIDE") or "DESTROYED"
		r.Death = u.DeathReason
		Battle.Text(above + Vector3.new(0, 2.4, 0), u.DeathReason, Color3.fromRGB(255, 70, 50))
	end
	if u.Health <= 0 and u.OnDestroyed then u.OnDestroyed(u, shooter) end
	return r
end

-- ---------------- towed-gun crews ----------------
-- A towed gun's crew (TankRig.PoseCrew figures, CrewRole Gunner / Loader) can be killed: the loader's loss
-- doubles the reload, the gunner's spoils the aim and slows the drill; with both gone the gun falls silent.
function Battle.CrewHit(u, pos: Vector3)
	if not u or u.Destroyed or not u.Model then return false end
	if Kit.GodMode and u.Side == "Allied" then return false end
	local alive = {}
	for _, f in u.Model:GetChildren() do
		if f:IsA("Model") and f:GetAttribute("CrewRole") and not f:GetAttribute("Dead") then table.insert(alive, f) end
	end
	if #alive == 0 then return false end
	table.sort(alive, function(a, b) return (a:GetPivot().Position - pos).Magnitude < (b:GetPivot().Position - pos).Magnitude end)
	local f = alive[1]
	local role = f:GetAttribute("CrewRole")
	f:SetAttribute("Dead", true)
	-- he goes down where he was (the figure's root joint tips him over backwards)
	local lt = f:FindFirstChild("LowerTorso")
	local rootJ = lt and lt:FindFirstChild("Root")
	if rootJ then rootJ.C0 = rootJ.C0 * CFrame.new(0, -0.45, 0.3) * CFrame.Angles(math.rad(80), 0, math.rad(math.random(-20, 20))) end
	local sh = f:FindFirstChild("Shell"); if sh then sh.Transparency = 1 end
	local at = f:GetPivot().Position + Vector3.new(0, 2.6, 0)
	if #alive == 1 then
		Battle.Text(at, "Gun crew wiped out!", Color3.fromRGB(150, 240, 130))
		u.Health = 0; u.Model:SetAttribute("Health", 0)
		if u.OnDestroyed then u.OnDestroyed(u, u.LastShooter) end
	elseif role == "Loader" then
		Battle.Text(at, "Loader killed! (reload x2)", Color3.fromRGB(255, 200, 120))
		u.ReloadMul = (u.ReloadMul or 1) * 2
	else
		Battle.Text(at, "Gunner killed! (aim off)", Color3.fromRGB(255, 200, 120))
		u.GunnerHurtUntil = math.huge
	end
	return true
end

-- ---------------- infantry ----------------
function Battle.DamageSoldier(s, dmg: number)
	if workspace:GetAttribute("NestLog") then print("[DmgLog]", s and s.Model and s.Model:GetFullName(), "dead", s and s.Dead, "hp", s and s.Hum and s.Hum.Health, "-", dmg) end
	if s and not s.Dead and s.Hum then
		s.Hum:TakeDamage(dmg)
		-- wounded, not killed: he staggers from the hit (SoldierAnim plays it from HitT)
		if s.Hum.Health > 0 and s.Model then s.Model:SetAttribute("HitT", workspace:GetServerTimeNow()) end
	end
end

-- params for shells/bullets: ignore zone markers, nav markers, glass (handled separately) and the shooter
function Battle.ShotParams(ignore: { Instance })
	local rp = Kit.RP()
	rp.FilterType = Enum.RaycastFilterType.Exclude
	local A = Battle.Area()
	local list = { A:FindFirstChild("Zones") }
	-- players are bystanders: shells and bullets pass straight through anyone standing in front of a gun
	for _, pl in game:GetService("Players"):GetPlayers() do if pl.Character then table.insert(list, pl.Character) end end
	local bf = Kit.Map("Buildings")
	if bf then
		for _, b in bf:GetChildren() do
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
	local function eachMan() return coroutine.wrap(function()
		for s in Battle.Soldiers do coroutine.yield(s) end
		for s in Battle.Allies do coroutine.yield(s) end
	end) end
	-- (an aircraft bomb is a different thing from a shell: its blast wave goes round corners, brings walls down on
	--  the men behind them and fills trenches - power 4+ is a heavy bomb, Project Z's are 7)
	local big = (power or 1) >= 4
	for s in eachMan() do
		if not s.Dead and s.Root then
			local d = (s.Root.Position - pos).Magnitude
			-- (men riding in a carrier's armoured bed / clinging on behind a tank's turret: only a burst right on
			--  the vehicle reaches them)
			if s.Riding and d > radius * 0.45 then continue end
			if d < radius * 1.6 then
				-- is the blast blocked by a wall? (looked for from just above the burst, so the bomb's own crater
				--  floor, or the roof it went off on, doesn't count as cover)
				local from = pos + normal * 1.5
				local to = s.Root.Position - from
				local hit = workspace:Raycast(from, to, rp)
				local blocked = hit and not hit.Instance:IsDescendantOf(s.Model) and (hit.Position - s.Root.Position).Magnitude > 1.5
				if big and d < radius * 0.65 then
					Battle.DamageSoldier(s, 400)                        -- no cover inside a heavy bomb's blast
				elseif not blocked or d < 1.2 then
					if d < radius then Battle.DamageSoldier(s, 200) else Battle.DamageSoldier(s, big and 110 or 60) end
				elseif d < radius * 0.45 then
					-- a shell bursting right on the cover he's behind: the cover is no use at that range
					Battle.DamageSoldier(s, 150)
				elseif big then
					-- behind cover from a heavy bomb: buried, concussed or cut by what the wall became
					if d < radius then Battle.DamageSoldier(s, math.random() < 0.6 and 200 or 70) else Battle.DamageSoldier(s, 35) end
				end
			elseif d < radius * 4 + 6 and Battle.OnNearMiss then
				-- close enough to feel it: a man caught in the open throws himself flat
				Battle.OnNearMiss(s, pos)
			end
		end
	end
	-- towed guns: the crew stand in the open behind a thin shield, so blast and splinters cut them down
	-- (the bigger the shell, the likelier; nearer is worse)
	for v in Battle.Tanks do
		if v.Spec and v.Spec.Static and not v.Destroyed and v.Pos and not v.InSafe then
			local d = (v.Pos - pos).Magnitude
			local R = radius * 2.2
			if d < R and math.random() < (1 - d / R) * (0.45 + 0.35 * math.min(power or 1, 2)) then Battle.CrewHit(v, pos) end
			-- an emplacement whose crew are drawn on the clients (the AA guns, both sides'): the blast and its
			-- splinters wreck the gun itself - a bomb on the pit finishes it, a shell close by knocks it about
			local crewed = false
			if v.Model then for _, f in v.Model:GetChildren() do if f:IsA("Model") and f:GetAttribute("CrewRole") then crewed = true break end end end
			local R2 = radius * 1.8 + 1
			if not v.Destroyed and not crewed and d < R2 and not (Kit.GodMode and v.Side == "Allied") then
				local dmg = math.floor((power or 1) * 45 * (1 - d / R2) + 0.5)
				if dmg >= 1 then
					v.Health = math.max(0, v.Health - dmg)
					if v.Model then v.Model:SetAttribute("Health", math.floor(v.Health + 0.5)) end
					v.LastHit = os.clock()
					Battle.Text(v.Pos + Vector3.new(0, 3, 0), string.format("Blast  -%d", dmg), Color3.fromRGB(255, 200, 120))
					if v.Health <= 0 and v.OnDestroyed then v.OnDestroyed(v, v.LastShooter) end
				end
			end
		end
	end
	-- open-topped vehicles: a near miss sprays splinters into the open fighting compartment - hull damage,
	-- and a fair chance a crewman is hit (the gunner's aim goes off for a while)
	local now = os.clock()
	for v in Battle.Tanks do
		if v.Spec and v.Spec.OpenTop and not v.Spec.Static and not v.Destroyed and v.Pos and not v.InSafe
			and not (Kit.GodMode and v.Side == "Allied") then
			local d = (v.Pos - pos).Magnitude
			local R = radius * 2.0 + 1.5
			if d < R then
				local f = 1 - d / R
				local dmg = (power or 1) * 16 * f
				if dmg >= 1 then
					v.Health = math.max(0, v.Health - dmg)
					v.Model:SetAttribute("Health", math.floor(v.Health + 0.5))
					v.LastHit = now
					local at = v.Pos + Vector3.new(0, (v.HullSize and v.HullSize.Y or 2.5) + 1.2, 0)
					if math.random() < f * 0.5 then
						if v.Crew then
							local _, lost = Crew.Hit(v, "Hull", 1, nil, nil)
							if lost then v.Health = 0; v.Model:SetAttribute("Health", 0) end
						else
							v.GunnerHurtUntil = math.max(v.GunnerHurtUntil or 0, now + 10)
						end
						Battle.Text(at, string.format("Splinters in the open top! Crew hit  -%d", math.floor(dmg + 0.5)), Color3.fromRGB(255, 200, 120))
					else
						Battle.Text(at, string.format("Splinters  -%d", math.floor(dmg + 0.5)), Color3.fromRGB(255, 220, 160))
					end
					if v.Health <= 0 and v.OnDestroyed then v.OnDestroyed(v, v.LastShooter) end
				end
			end
		end
	end
	if hitPart then Destruction.Hit(hitPart, pos, normal, dir or -normal, power or 1)
	else pcall(Destruction.BigBlast, pos, normal, power or 1, dir) end
end

-- the burnt-out hulls dressing the map (Dressing / Barricades "Wreck" models): solid to every driving tank,
-- like any other hull - the pathfinder goes round their collision boxes, but a tank turning or squeezing past
-- used to swing its hull straight through one. Returned in the same shape as a unit (Pos, Yaw), rescanned
-- every few seconds (a wreck can be blown apart)
local staticHulls, nextHullScan = {}, 0
function Battle.StaticHulls()
	local now = os.clock()
	if now < nextHullScan then return staticHulls end
	nextHullScan = now + 3
	local out = {}
	for _, name in { "Dressing", "Barricades" } do
		local f = Kit.Map(name)
		if f then
			for _, m in f:GetChildren() do
				if m:IsA("Model") and m.Name:sub(1, 5) == "Wreck" then
					local b = m:FindFirstChild("Blocker")
					local cf = b and b:IsA("BasePart") and b.CFrame or m:GetBoundingBox()
					local lv = cf.LookVector
					table.insert(out, { Pos = cf.Position, Yaw = math.atan2(-lv.X, -lv.Z), Destroyed = true, Speed = 0,
						Index = math.huge, StaticHull = true })
					-- (its gun, knocked round with the turret, often sticks out over the side: a hull's width of room
					--  round the barrel's far end too)
					local gb = m:FindFirstChild("GunBlocker")
					if gb and gb:IsA("BasePart") and (gb.Position - cf.Position).Magnitude > 1 then
						local tip = gb.Position + gb.CFrame.LookVector * (gb.Size.Z * 0.5) * ((gb.Position - cf.Position):Dot(gb.CFrame.LookVector) >= 0 and 1 or -1)
						local d = Vector3.new(tip.X - cf.Position.X, 0, tip.Z - cf.Position.Z)
						if d.Magnitude > 2.5 then
							local mid = cf.Position + d * 0.75
							table.insert(out, { Pos = mid, Yaw = math.atan2(-d.X, -d.Z), Destroyed = true, Speed = 0,
								Index = math.huge, StaticHull = true })
						end
					end
				end
			end
		end
	end
	staticHulls = out
	return out
end

return Battle
