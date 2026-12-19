--[[
	Modules - internal damage on tanks. Each damaged module costs the tank something until its crew fixes it
	(Combat.Interior decides which ones a penetration's fragments reach):
	  Track        : immobilised until the crew re-links it (field repair) - the BTs drop to their road wheels
	  Engine       : power lost - 40% speed; hit again while damaged it's wrecked: immobilised until repaired
	  Transmission : the gearbox / final drives: immobilised until repaired
	  Traverse     : the turret ring or the traverse drive: the turret turns by hand crank (a quarter speed)
	  Breech       : the breech block damaged: every round takes twice as long to load
	  Elevation    : the elevating gear: the gun lays roughly (spread x1.4)
	  Optics       : the gunner's sight: he aims through a vision slit (spread x2)
	  Barrel       : the gun can't fire; can't be fixed in the field - Allied tanks reverse out, turn round and
	                 drive back to base camp, are repaired there, then return to their objective (SquadServer)
	Model attributes for the HUD / effects: Mod_<name> = repair end (server time) or -1 (needs base).
	u.RepairMul scales field repair time (upgrades, a light tank's field mechanic nearby).
	Effects are read through M.SpeedMul / M.Immobile / M.CanFire / M.ReloadMul / M.TraverseMul / M.SpreadMul.
]]
local M = {}
M.FIELD = { Track = 10, Engine = 16, Transmission = 18, Traverse = 14, Breech = 16, Elevation = 12, Optics = 12 }   -- seconds
M.BASE_BARREL = 8
M.FIELD_BARREL = 28                      -- enemy guns (no base to go back to)
M.NAMES = { Track = "Track", Engine = "Engine", Barrel = "Barrel", Transmission = "Transmission", Traverse = "Turret drive",
	Breech = "Breech", Elevation = "Elevating gear", Optics = "Gunner's sight" }

local function setAttr(u, k, v) if u.Model and u.Model.Parent then u.Model:SetAttribute("Mod_" .. k, v) end end
function M.Has(u, k) return u.Mods ~= nil and u.Mods[k] ~= nil end
function M.CanFire(u) return not (u.Mods and u.Mods.Barrel) end
-- the BT-5 and BT-7 (Christie): with a track gone they drop to their road wheels and keep driving (the BTs
-- were built to run with the tracks off - steered by the front wheel pair, chain drive to the rear pair). The
-- crew still re-links the track on the same clock; until then it rolls on its wheels a little slower.
local WHEELED = { BT5 = true, BT7 = true, BT2 = true, BT7M = true }
function M.Convertible(u)
	local id = u.TankId or (u.Model and u.Model:GetAttribute("TankId"))
	return id ~= nil and WHEELED[tostring(id)] == true
end
function M.SpeedMul(u)
	local md = u.Mods
	if not md then return 1 end
	local k = 1
	if md.Engine then k = md.Engine.Wrecked and 0 or 0.4 end
	if md.Transmission then k = 0 end
	if md.Track and M.Convertible(u) then k *= 0.8 end
	return k
end
function M.Immobile(u)
	local md = u.Mods
	if not md then return false end
	return (md.Track ~= nil and not M.Convertible(u)) or md.Transmission ~= nil or (md.Engine ~= nil and md.Engine.Wrecked == true)
end
function M.ReloadMul(u) return (u.Mods and u.Mods.Breech) and 2 or 1 end
function M.TraverseMul(u) return (u.Mods and u.Mods.Traverse) and 0.25 or 1 end
function M.SpreadMul(u)
	local md = u.Mods
	if not md then return 1 end
	return (md.Optics and 2 or 1) * (md.Elevation and 1.4 or 1)
end

-- start a repair clock of `secs`
local function clock(u, k, secs)
	local now = os.clock()
	local old = u.Mods[k]
	u.Mods[k] = { Until = now + secs, Total = secs, Wrecked = old and old.Wrecked or nil }
	setAttr(u, k, workspace:GetServerTimeNow() + secs)
end
function M.Damage(u, k)
	if u.Destroyed then return end
	-- (towed guns: no tracks, no engine, no gearbox, no turret drive)
	if (k == "Track" or k == "Engine" or k == "Transmission" or k == "Traverse") and u.Spec and u.Spec.Static then return end
	-- (a lorry - the Katyusha, the flak trucks - has no track to break: a hit there is a wheel, shrugged off)
	if k == "Track" and u.Model then
		local drive = u.Model:GetAttribute("Drive")
		if drive == "Truck" or (not u.Model:FindFirstChild("Track") and drive ~= "Halftrack" and drive ~= "Tracked") then return end
	end
	u.Mods = u.Mods or {}
	if u.Mods[k] then
		-- a second hit on a damaged engine wrecks it: it stops dead, and the repair starts again from the top
		if k == "Engine" and u.Mods.Engine.Until and not u.Mods.Engine.Wrecked then
			u.Mods.Engine.Wrecked = true
			clock(u, k, M.FIELD.Engine * 1.5 * (u.RepairMul or 1))
			setAttr(u, "EngineWrecked", true)
		end
		return
	end
	if k == "Barrel" then
		if u.Side == "Allied" and u.OnBarrel then
			u.Mods.Barrel = { NeedsBase = true }
			setAttr(u, k, -1)
			u.OnBarrel(u)
		else
			clock(u, k, M.FIELD_BARREL * (u.RepairMul or 1))
		end
	else
		clock(u, k, (M.FIELD[k] or 14) * (u.RepairMul or 1) * (k == "Track" and (u.TrackRepairMul or 1) or 1))
	end
end
-- barrel repair once the tank is back in camp
function M.StartBaseRepair(u)
	local b = u.Mods and u.Mods.Barrel
	if b and b.NeedsBase then b.NeedsBase = nil; clock(u, "Barrel", M.BASE_BARREL * (u.RepairMul or 1)) end
end
-- per frame: finish repairs; `boost` (>1) speeds the clocks (a field mechanic alongside)
function M.Step(u, now, dt, boost)
	if not u.Mods then return end
	for k, s in u.Mods do
		if s.Until then
			if boost and boost > 1 then
				s.Until -= dt * (boost - 1)
				setAttr(u, k, workspace:GetServerTimeNow() + (s.Until - now))
			end
			if now >= s.Until then
				u.Mods[k] = nil
				setAttr(u, k, nil)
				if k == "Engine" then setAttr(u, "EngineWrecked", nil) end
				if u.OnRepaired then u.OnRepaired(u, k) end
			end
		end
	end
end
function M.Clear(u)
	if u.Mods then for k in u.Mods do setAttr(u, k, nil) end end
	setAttr(u, "EngineWrecked", nil)
	u.Mods = nil
end
return M
