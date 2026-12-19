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
-- (round 5, MortarSmoke: optional `drift` - studs/s the cloud moves with the wind from the moment it lands, so the
--  sphere that blocks stays under the drifting cloud you see - and `fade`, the seconds it thins over, default 6)
-- (weather, owner 10 Dec 2026: the life is x the weather's Smoke - rain washes a screen out, wind tears it, still
--  foggy air holds it; Weather Events Proposal 2.5. The cloud's c.Life is what to send the client, so what blocks is
--  what you see. `raw` = the caller has already scaled it: MortarSmoke scales its whole plan)
Battle.Smoke = {}
local WxOK, Wx
function Battle.AddSmoke(p: Vector3, r: number, life: number, delay: number?, grow: number?, drift: Vector3?, fade: number?, raw: boolean?)
	if not raw then
		if WxOK == nil then WxOK, Wx = pcall(require, script.Parent.Weather) end
		if WxOK then life *= Wx.Now().Smoke end
	end
	local t0 = os.clock() + (delay or 0)
	local c = { P = p, R = r, T0 = t0, T1 = t0 + life, Grow = grow or 2.5, V = drift, Fade = fade, Life = life }
	table.insert(Battle.Smoke, c)
	return c
end
local function smokeR(c, now)
	if now < c.T0 then return 0 end
	local r = c.R * math.min(1, (now - c.T0) / c.Grow)
	local left = c.T1 - now
	local fd = c.Fade or 6
	if left < fd then r *= math.max(0, left / fd) end
	return r
end
Battle.SmokeRadius = smokeR
-- where a cloud's centre is now (a drifting one has moved downwind since it landed)
local function smokeP(c, now)
	local v = c.V
	if v then return c.P + v * math.max(0, now - c.T0) end
	return c.P
end
Battle.SmokeCentre = smokeP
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
				local cp = smokeP(c, now)
				local t = L2 > 1e-6 and math.clamp((cp - a):Dot(ab) / L2, 0, 1) or 0
				if (a + ab * t - cp).Magnitude < r then return true end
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
	if u.InSafe then Battle.Fx("Spark", hitPos, -dir, 2) return end     -- base camp is a safe zone (as ShellHit)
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
local Interior = require(game.ServerStorage.Combat.Interior)
Battle.Interior = Interior
-- a crewed armoured vehicle is killed by what happens inside it - its crew, its ammunition, a fire - not worn
-- down: a penetration takes only this share of the round's damage off its structure (Health)
Battle.STRUCTURE = 0.4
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
-- a round that struck the running gear: does it carry on into the hull behind? Tracks are ~20 mm of manganese
-- steel (25 mm on heavies), road wheels ~12 mm, both spaced well off the hull side, taken at the angle the round
-- strikes them. HE (and HEAT) bursts on them. What's left of a solid round's penetration goes on, its filler (APHE)
-- spent on the track. Returns { Part, Pos, Gun } for the hull hit, or nil.
-- an HE (or hollow-charge) round, which bursts on whatever it strikes - not a solid shot from a gun that also has HE
function Battle.IsHERound(gun)
	if gun.HEShell or gun.Shell == "HE" or gun.HEAT then return true end
	-- (a gun fired with no shell chosen whose round is plainly HE: a howitzer, its penetration a fraction of its bore)
	return gun.Shell == nil and (gun.HE or 0) >= 1 and (gun.Pen or 0) < (gun.Cal or 0) * 0.5
end
function Battle.GearThrough(u, part: BasePart, pos: Vector3, dir: Vector3, gun)
	-- (gun.HE is the GUN's blast rating, on every round it fires - only an HE shell is an HE shell)
	if Battle.IsHERound(gun) then return nil end
	local m = u.Model
	if not m then return nil end
	local n = part.Name:lower()
	local heavy = (u.Spec and (u.Spec.Health or 0) >= 900) or false
	local t = (n:find("wheel") or n:find("roller") or n:find("bogie") or n:find("idler")) and 12 or (heavy and 25 or 20)
	local right = (CFrame.Angles(0, u.Yaw or 0, 0)).RightVector
	local cos = math.max(0.25, math.abs(dir.Unit:Dot(right)))
	local eff = t / cos
	local left = (gun.Pen or 0) - eff
	if left <= 5 then return nil end
	-- the hull side behind: the first part of the vehicle along the round's path that isn't running gear
	local hull = u._HullParts
	if not hull or (u._HullPartsT or 0) < os.clock() - 30 then
		hull = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and not Battle.IsRunningGear(u, p) and not p.Name:find("Hitbox") then table.insert(hull, p) end
		end
		u._HullParts, u._HullPartsT = hull, os.clock()
	end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = hull
	local h = workspace:Raycast(pos - dir.Unit * 0.05, dir.Unit * 6, rp)
	if not h then return nil end
	local g2 = table.clone(gun)
	g2.Pen = left
	-- (an APHE fuse is set off by the track plate: its charge bursts in the gap, so what reaches the hull is a solid slug)
	if g2.Filler and g2.Filler > 0 and not g2.HEShell then g2.Filler = 0 end
	return { Part = h.Instance, Pos = h.Position, Gun = g2 }
end
function Battle.ShellHit(u, part: BasePart?, pos: Vector3, dir: Vector3, gun, dist: number, shooter)
	if not u or u.Destroyed then return end
	if u.InSafe then Battle.Fx("Spark", pos, -dir, 2) return end     -- base camp is a safe zone
	if Kit.GodMode and u.Side == "Allied" then Battle.Fx("Spark", pos, -dir, 2) return end   -- admin god mode
	if type(gun) == "string" then gun = Catalog.Guns[gun] end
	if not gun then return end
	dir = dir.Unit
	-- where the hit came from (Seregelyes fix 2, owner 5 Dec 2026): on the player's tanks, every hit (bounces
	-- included) makes the HUD (ThreatHUD) draw a red arc toward the shooter (driven tank only; no marker on the gun).
	-- (The crew turning on that gun is TankCombat.Sense, from LastShooter below.)
	if shooter and shooter.Side ~= u.Side then
		local sp = shooter.Pos or (shooter.Root and shooter.Root.Position)
		if u.Side == "Allied" and u.Model and sp then
			local name = (shooter.Spec and shooter.Spec.Short) or shooter.Short
			if not name and shooter.Model then name = shooter.Model:GetAttribute("ATName") end
			local lob = shooter.LobHit and os.clock() - shooter.LobHit < 0.25
			u.Model:SetAttribute("HitFromPos", sp)
			u.Model:SetAttribute("HitFromName", name or "Enemy")
			u.Model:SetAttribute("HitIndirect", lob and true or false)
			u.Model:SetAttribute("HitFromT", workspace:GetServerTimeNow())
		end
	end
	if shooter and shooter.PenBonus and (dist or 50) < 60 then gun = table.clone(gun); gun.Pen *= shooter.PenBonus end
	if shooter and shooter.PenMul and shooter.PenMul ~= 1 then gun = table.clone(gun); gun.Pen *= shooter.PenMul end
	if shooter and shooter.AmbushReady then
		shooter.AmbushReady = false
		gun = table.clone(gun); gun.Dmg *= 1 + (shooter.AmbushBonus or 0)
	end
	-- a round into the running gear (track, road wheels, sprocket, idler) hits it like spaced armour (as in War
	-- Thunder): the track can be broken, HE bursts on it, and a solid round that still has the penetration to
	-- spare goes on through into the hull side behind it, at that much less penetration (see gearThrough below)
	if part and not (u.Spec and (u.Spec.Static or u.Spec.Soft)) and Battle.IsRunningGear(u, part) then
		local thru = Battle.GearThrough(u, part, pos, dir, gun)
		local above0 = pos + Vector3.new(0, 2.6, 0)
		local big = (gun.Cal or 20) >= 20
		local he = Battle.IsHERound(gun)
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
			if not thru then Battle.Text(above0, string.format("TRACK HIT · %s track broken%s", side == "L" and "left" or "right", wheels and " (running on wheels)" or ""), Color3.fromRGB(255, 200, 120)) end
		elseif not thru then
			Battle.Text(above0, "TRACK HIT · no damage", OUT_COL.NoPen)
		end
		if not thru then
			return { Outcome = "NoPen", Damage = 0, Plate = "Track", PlateId = "Track", Face = "Side", Eff = 0, Angle = 0, Gear = true, TrackBroken = broke }
		end
		-- through the track and into the hull side: carry on as a hit there
		part, pos, gun = thru.Part, thru.Pos, thru.Gun
		if broke then Battle.Text(above0 + Vector3.new(0, 0.8, 0), "TRACK HIT · track broken", Color3.fromRGB(255, 200, 120)) end
	end
	local r = Armor.Resolve(u, part, pos, dir, gun, dist or 50)
	if workspace:GetAttribute("ArmorLog") then
		local who = shooter and ((shooter.Model and shooter.Model.Name) or shooter.Short) or "?"
		print(string.format("[ArmorLog] %s <- %s (%s) d=%d | %s %s %dmm @%d° eff=%s pen=%s -> %s dmg=%.0f hp=%.0f part=%s",
			u.Short or u.TankId or "?", tostring(gun.Name), who, dist or 0, r.Face or "", r.Plate or "", r.Thickness or 0,
			math.floor((r.Angle or 0) + 0.5), tostring(r.Eff), tostring(r.PenValue), r.Outcome, r.Damage or 0, u.Health, part and part.Name or "nil"))
	end
	-- SHATTER: an uncapped shot (AP, APBC, APHE) that only just gets through a plate at an angle breaks up on it;
	-- a tungsten core (APCR, APDS) breaks up on a steep slope. Capped rounds (APC, APCBC) hold together.
	local crewed = u.Crew ~= nil and not (u.Spec and (u.Spec.Static or u.Spec.Soft))
	if r.Outcome == "Pen" and r.PenValue and r.Eff and not gun.HEAT and not gun.HEShell then
		local ratio = r.Eff / math.max(1, r.PenValue)
		local ang = r.Angle or 0
		local shatter = (gun.CanShatter and ratio > 0.82 and ang > 20 and math.random() < 0.35)
			or ((gun.Family == "APCR" or gun.Family == "APDS") and ang > 45 and math.random() < 0.4)
		if shatter then
			r.Outcome = "NoPen"; r.Shatter = true
			r.Damage = math.min(r.Damage or 0, (gun.Dmg or 40) * 0.08)
		end
	end
	if crewed and r.Outcome == "Pen" and r.Damage then r.Damage *= Battle.STRUCTURE end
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
		local lbl = gun.RoundLabel or gun.Shell
		local msg = r.Shatter and string.format("%sSHATTERED on the %s (%d mm)", lbl and (lbl .. " · ") or "", r.Plate, r.Eff)
			or string.format("%sNO PENETRATION · %s %d mm", lbl and (lbl .. " · ") or "", r.Plate, r.Eff)
		if r.OpenTopBlast then msg = string.format("HE BURST INTO OPEN TOP  -%d", math.floor(r.Damage + 0.5))
		elseif r.Damage >= 1 then msg ..= string.format("  (shock -%d)", math.floor(r.Damage + 0.5)) end
		Battle.Text(above, msg, OUT_COL.NoPen)
		if (gun.HE or 0) >= 1 then Battle.Fx("Explosion", pos, r.Normal, gun.HE) end
	else
		Battle.Fx("Pen", pos, r.Normal, gun.Cal, part)
		local lbl = gun.RoundLabel or gun.Shell
		Battle.Text(above, string.format("%s%s %s%s", lbl and (lbl .. " · ") or "", r.Weak and "WEAK SPOT!" or "PENETRATED ·", r.Plate,
			crewed and "" or string.format(" -%d", math.floor(r.Damage + 0.5))), r.Weak and OUT_COL.Weak or OUT_COL.Pen)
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
	if r.Outcome == "Pen" and crewed then
		-- THE INTERIOR (Combat.Interior): the round and its fragments - spall cone, core, or the burst of its
		-- charge after the fuse delay - traced through the crew's seats, the modules, the racks and fuel tanks
		local now = os.clock()
		local fill = gun.Filler or 0
		if fill > 0 and not gun.HEShell and (r.Eff or 0) < 15 then
			r.NoFuse = true
			Battle.Text(above + Vector3.new(0, 1.1, 0), "OVERPENETRATION - fuse didn't start", Color3.fromRGB(220, 220, 200))
		elseif fill > 0 then
			burst, burstG = true, fill
		end
		r.Behind = burst and "Burst" or (gun.Family or gun.Shell or "AP")
		local X = Interior.Resolve(u, pos, dir, gun, r)
		r.XRay = X
		local up = above + Vector3.new(0, 1.2, 0)
		if burst then
			local hc = CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw or 0, 0)
			local inside = hc:PointToWorldSpace(Vector3.new(0, ((u.HullSize and u.HullSize.Y) or 3) * 0.55, 0))
			pcall(Battle.Fx, "Explosion", inside, Vector3.yAxis, math.clamp(0.6 + burstG / 400, 0.6, 2.2))
			-- (the charge tears at the structure too)
			local extra = math.clamp(burstG / 14, 2, 30)
			u.Health = math.max(0, u.Health - extra)
			u.Model:SetAttribute("Health", math.floor(u.Health + 0.5))
			Battle.Text(above + Vector3.new(0, 1.1, 0), string.format("%s BURST INSIDE", gun.RoundName or "SHELL"), Color3.fromRGB(255, 120, 60))
		end
		-- the modules the fragments reached (an engine hit can set it alight: petrol far more than diesel)
		if #X.Modules > 0 and u.Health > 0 then
			local names = {}
			for _, k in X.Modules do
				local wreck = k == "Engine" and Modules.Has(u, "Engine")
				Modules.Damage(u, k)
				table.insert(names, ((Modules.NAMES and Modules.NAMES[k]) or k) .. (wreck and " wrecked" or ""))
				if k == "Engine" and math.random() < (u._Diesel and 0.08 or 0.22) then X.Fire = true end
			end
			Battle.Text(up, table.concat(names, ", ") .. " hit", Color3.fromRGB(255, 190, 110))
		end
		-- a low hit on the side can part the track on its way in
		if (r.PlateId == "SideLow" or r.PlateId == "Lower") and u.Health > 0 and math.random() < 0.3 then
			local l = (CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw or 0, 0)):PointToObjectSpace(pos)
			local side = l.X < 0 and "L" or "R"
			if not Modules.Has(u, "Track") then
				u.Model:SetAttribute("TrackSide", side)
				u.Model:SetAttribute("TrackEnd", l.Z < 0 and "F" or "R")
			end
			Modules.Damage(u, "Track")
		end
		-- fire: it burns until the crew puts it out, eating at the structure and threatening the men (TankCombat)
		if X.Fire and u.Health > 0 then
			u.BurnUntil = math.max(u.BurnUntil or 0, now + (u._Diesel and 7 or 11))
			u.Model:SetAttribute("Burning", workspace:GetServerTimeNow() + (u.BurnUntil - now))
			Battle.Text(up + Vector3.new(0, 1.1, 0), "FIRE!", Color3.fromRGB(255, 150, 70))
		end
		-- the crew the fragments reached
		if #X.Crew > 0 and u.Health > 0 then
			local _, lost = Crew.Hit(u, X.Crew, #X.Crew, up + Vector3.new(0, 2.2, 0), Battle)
			if lost then u.Health = 0; u.Model:SetAttribute("Health", 0); u.DeathReason = u.DeathReason or "CREW KNOCKED OUT" end
		end
		-- the ammunition: set off by a fragment in the racks
		if X.Ammo then u.AmmoRacked = true; u.Health = 0; u.Model:SetAttribute("Health", 0); u.LastHitDir = dir; u.DeathReason = "AMMO RACK DETONATED" end
	elseif r.Outcome == "Pen" and not (u.Spec and (u.Spec.Static or u.Spec.Soft)) then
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
	-- crew / component hits on a penetration (vehicles without the crewed interior: towed guns, and any other)
	if r.Outcome == "Pen" and u.Health > 0 and not crewed then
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
	if r.Outcome == "Pen" and not (u.Spec and u.Spec.Soft) and r.PlateId ~= "Rear" and not crewed then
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
-- a man down in one of the player's foxholes (DigIn infantry cover, CraterUse slot .Foxhole; approved design,
-- Slice 2b 14 Dec 2026): small arms and MG x0.25, HE splinters from a burst more than 3 studs off x0.5; a burst
-- within 3 studs (a hit on the hole) and anything else (crushing, a heavy bomb's blast) in full.
-- kind: "small" (bullets, MG, an aircraft's guns) or "blast" (with the burst's distance); nil = no cover
-- Ducked (FoxholeAI: s.FoxDown, below the parapet; owner-approved 15 Dec 2026): flat small arms x0, splinters
-- x0.3; an aircraft's guns (kind "air", from well above) stay x0.25; a burst within 3 studs still in full.
Battle.FOX_SMALL, Battle.FOX_SPLINTER, Battle.FOX_DIRECT = 0.25, 0.5, 3
Battle.FOX_DUCK_SMALL, Battle.FOX_DUCK_SPLINTER = 0, 0.3
function Battle.CoverMul(s, kind, dist)
	local sl = s and s.Sunk
	if not (sl and sl.Foxhole and sl.By == s) then return 1 end
	local down = s.FoxDown
	if kind == "small" then return down and Battle.FOX_DUCK_SMALL or Battle.FOX_SMALL end
	if kind == "air" then return Battle.FOX_SMALL end
	if kind == "blast" and (dist or 0) > Battle.FOX_DIRECT then return down and Battle.FOX_DUCK_SPLINTER or Battle.FOX_SPLINTER end
	return 1
end
function Battle.DamageSoldier(s, dmg: number, kind: string?, dist: number?)
	-- (our men in the base camp are as safe as our tanks there: Events sets InSafe - Fix15, 15 Dec 2026)
	if s and s.InSafe then return end
	local mul = Battle.CoverMul(s, kind, dist)
	dmg *= mul
	if workspace:GetAttribute("NestLog") or (mul < 1 and workspace:GetAttribute("FoxLog")) then print("[DmgLog]", s and s.Model and s.Model:GetFullName(), "dead", s and s.Dead, "hp", s and s.Hum and s.Hum.Health, "-", dmg, kind, mul < 1 and ((s.FoxDown and "ducked " or "") .. "foxhole x" .. mul) or "") end
	if s and not s.Dead and s.Hum then
		s.Hum:TakeDamage(dmg)
		-- wounded, not killed: he staggers from the hit (SoldierAnim plays it from HitT)
		if s.Hum.Health > 0 and s.Model then s.Model:SetAttribute("HitT", workspace:GetServerTimeNow()) end
	end
end

-- the invisible boxes that keep tanks off the map's wrecks (parts with attribute Collider: a wreck's Blocker /
-- GunBlocker, the old barricade boxes under them). Driving still meets them; shells and sight lines look past
-- them to the wreck's own shape (owner 11 Dec 2026: "the hit box to be accurate on the tank"). One list per
-- map copy (a new arrival is a new copy); a salvaged wreck's destroyed boxes just drop out of the world.
local colList, colFrom = {}, {}
function Battle.Colliders()
	local d, b, p = Kit.Map("Dressing"), Kit.Map("Barricades"), Kit.Map("Props")
	if colFrom[1] == d and colFrom[2] == b and colFrom[3] == p then return colList end
	colFrom = { d, b, p }
	local out = {}
	for _, f in colFrom do
		for _, x in f:GetDescendants() do if x:IsA("BasePart") and x:GetAttribute("Collider") then table.insert(out, x) end end
	end
	colList = out
	return out
end

-- a field wall (DigIn, log and earth) stops bullets, splinters, HE and HEAT and blocks sight, but a tank's
-- kinetic round (AP, APHE, APCR) goes through it (approved design, Slice 2b 14 Dec 2026). DigIn keeps the
-- standing sections here; a main-gun shot with such a round adds them to its ray's ignore list.
Battle.APPass = Battle.APPass or {}      -- [section Model] = true
function Battle.KineticParams(rp, gun, shell)
	if not next(Battle.APPass) or not gun or gun.HEShell or shell == "HEAT" or shell == "HE" then return rp end
	local list = rp.FilterDescendantsInstances
	for x in Battle.APPass do if x.Parent then table.insert(list, x) end end
	rp.FilterDescendantsInstances = list
	return rp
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
	for _, x in Battle.Colliders() do table.insert(list, x) end
	rp.FilterDescendantsInstances = list
	return rp
end

-- high explosive: kills infantry nearby (behind-cover check), damages buildings, light damage to tanks
-- round (optional, 11 Dec 2026): what burst - { Cal = mm } for a shell, { Kg = kg } for a bomb (+ Fuze/AP/Mortar);
-- the crater is sized from it (Squads.CraterShape) instead of from the blast power
-- (Battle.BlastFns: fn(pos, radius, round, power) for every burst - SessionKit.DigIn's walls lose a section to HE of
--  75 mm and up within 2 studs, Slice 2 14 Dec 2026)
Battle.BlastFns = Battle.BlastFns or {}
-- what a burst does to a man in the open, by his distance d from it (radius: the round's blast radius - 5.5
-- studs for a 75 mm HE shell, TankCombat). Owner 16 Dec 2026, "blast falls off with distance": it was a flat
-- 200 (dead) anywhere inside the radius and 60 out to 1.6 x radius, so one shell killed every man within
-- 5.5 studs - both of a pair of sappers 4 studs apart. Now only a close burst kills: 200 inside 0.3 x radius,
-- then falling off with the cube of the distance to 15 at the edge (1.6 x radius). Men have 100 health, so it
-- kills out to about 0.6 x radius (3.3 studs for a 75) and wounds beyond. A heavy bomb (big) keeps its
-- blast wave: 400 inside 0.65 x radius (in Explode), then 200 falling off with the square to 40 at the edge.
-- The same for our men and the enemy's; foxhole cover (CoverMul) still applies on top.
Battle.BLAST_CORE, Battle.BLAST_EDGE, Battle.BLAST_MIN = 0.3, 1.6, 15
function Battle.BlastDamage(d: number, radius: number, big: boolean?)
	local r = math.max(radius, 0.1)
	if big then
		local f = math.clamp((d - 0.65 * r) / ((Battle.BLAST_EDGE - 0.65) * r), 0, 1)
		return 40 + 160 * (1 - f) ^ 2
	end
	local f = math.clamp((d - Battle.BLAST_CORE * r) / ((Battle.BLAST_EDGE - Battle.BLAST_CORE) * r), 0, 1)
	return Battle.BLAST_MIN + (200 - Battle.BLAST_MIN) * (1 - f) ^ 3
end
function Battle.Explode(pos: Vector3, normal: Vector3, radius: number, hitPart: BasePart?, dir: Vector3?, power: number?, round)
	Destruction = Destruction or require(script.Parent.Destruction)
	for _, fn in Battle.BlastFns do local ok, err = pcall(fn, pos, radius, round, power); if not ok then warn("[Battle] blast hook: " .. tostring(err)) end end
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
	-- (the behind-cover ray goes down into crater bowls and stops at their lips: a man in a shell hole is shielded
	--  from a burst outside it, and not from one inside it or overhead - SessionKit.Ground, G4 11 Dec 2026)
	local GroundSys = require(script.Parent.Ground)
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
				-- (a man set down in a shell hole crouches in it: his body, not his standing chest, is what the blast must reach)
				local body = s.Sunk and s.Root.Position - Vector3.new(0, 0.6, 0) or s.Root.Position
				local to = body - from
				local hit = GroundSys.Cast(from, to, rp)
				-- (Ground.Cast gives a plain table, with Crater, only for a ray that met a crater's profile; otherwise a
				--  RaycastResult, and reading a field it hasn't threw - 'Crater is not a valid member of RaycastResult' -
				--  for a man in a hole whose cover ray stopped near him, which ended the whole burst there: nobody after him
				--  in the loop, no gun crew, no building was hurt. Foxhole men, DigIn Slice 2b Play 14 Dec 2026)
				local blocked = hit and not hit.Instance:IsDescendantOf(s.Model) and ((hit.Position - body).Magnitude > 1.5 or (s.Sunk and type(hit) == "table" and hit.Crater == true))
				if big and d < radius * 0.65 then
					Battle.DamageSoldier(s, 400)                        -- no cover inside a heavy bomb's blast
				elseif not blocked or d < 1.2 then
					Battle.DamageSoldier(s, Battle.BlastDamage(d, radius, big), "blast", d)
				elseif d < radius * 0.45 then
					-- a shell bursting right on the cover he's behind: the cover is no use at that range
					Battle.DamageSoldier(s, 150, "blast", d)
				elseif big then
					-- behind cover from a heavy bomb: buried, concussed or cut by what the wall became
					if d < radius then Battle.DamageSoldier(s, math.random() < 0.6 and 200 or 70, "blast", d) else Battle.DamageSoldier(s, 35, "blast", d) end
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
					v.LastHit = os.clock(); v.LastHitDir = v.Pos - pos   -- (the way the blast came: SquadServer's back-off needs it)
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
					v.LastHit = now; v.LastHitDir = v.Pos - pos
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
	if hitPart then Destruction.Hit(hitPart, pos, normal, dir or -normal, power or 1, round)
	else pcall(Destruction.BigBlast, pos, normal, power or 1, dir, round) end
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
