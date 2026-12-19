--[[
	Weather (session) - the gameplay side of this battle's weather (owner-approved 10 Dec 2026; vault
	"03 Combat and AI/Weather Events Proposal.md"). The weather itself is ReplicatedStorage.Squads.FrontLight's shared
	clock, so the server's AI and every client's sky agree without anything being replicated.
	  W.Now()   -> FrontLight.Gameplay for this session's front, cached for 0.5 s (TC.Sense calls it per tank per pass)
	  W.At(t?)  -> the same, uncached, at server time t (the support check, the event director's look-ahead)
	  W.Front() -> frontId, row
	The tutorial (and a battle with no front yet) is always FrontLight.WEATHER_OFF: Vis 1, nothing grounded.
	Used by TankCombat (spotting), Battle.AddSmoke (smoke life), MortarSmoke, Events (announcer, enemy air, artillery),
	SupportServer (grounded air calls) and EnemyServer (infantry sight).
]]
local Kit = require(script.Parent.Kit)
local ZoneMap = require(script.Parent.ZoneMap)
local FL = require(game.ReplicatedStorage.Squads:WaitForChild("FrontLight"))
local W = {}
local OFF = FL.WEATHER_OFF
function W.Front()
	if not ZoneMap.Area then return nil end
	return FL.FrontOf(ZoneMap.Area, ZoneMap.Campaign)
end
function W.At(t)
	if not ZoneMap.Def or ZoneMap.Def.Tutorial then return OFF end
	local id, row = W.Front()
	if not id then return OFF end
	return FL.Gameplay(id, t, row)
end
local cache, cacheT = nil, -math.huge
function W.Now()
	local c = os.clock()
	if cache and c - cacheT < 0.5 then return cache end
	cache, cacheT = W.At(), c
	return cache
end
local function reset() cache = nil end
W.Reset = reset
ZoneMap.Changed:Connect(reset)
Kit.Bind(workspace:GetAttributeChangedSignal("WeatherOverride"), reset)
Kit.Bind(workspace:GetAttributeChangedSignal("FidOff_Weather"), reset)

-- Studio testing only: ServerStorage.Sessions.S_<id>.WeatherTest:Invoke(...)
--   ("Probe")              -> the weather now and, for each of your tanks, every enemy vehicle within 200 studs:
--                            distance, seen (Visible), known (seconds since), spot progress
--   ("Place", name, d)     -> your first tank is put d studs from the enemy vehicle `name`, facing it; both held
--                            still and silent for 60 s (the look-test: the AI range and twice it)
if game:GetService("RunService"):IsStudio() then
	local bf = Instance.new("BindableFunction"); bf.Name = "WeatherTest"; bf.Parent = Kit.Folder
	bf.OnInvoke = function(action, a, b)
		local Battle = require(script.Parent.Battle)
		local w = W.At()
		if action == "Probe" then
			local out = { string.format("weather %s vis %.2f hear %.2f smoke %.2f grounded %s nl %.2f sight %.0f", w.Class, w.Vis, w.Hear, w.Smoke, tostring(w.Grounded), w.nl, 140 * w.Vis) }
			for u in Battle.Tanks do
				if u.Side == "Allied" and not u.Destroyed and u.Known and u.Model and not (u.Spec and u.Spec.Static) then
					for c in Battle.Tanks do
						if c.Side ~= "Allied" and not c.Destroyed and c.Pos and (c.Pos - u.Pos).Magnitude < 200 then
							local k = u.Known[c]
							table.insert(out, string.format("%s -> %s d %.0f seen %s known %s acc %.2f", u.Model.Name, c.Model and c.Model.Name or "?", (c.Pos - u.Pos).Magnitude,
								tostring(u.Visible[c] == true), k and string.format("%.1fs ago", os.clock() - k) or "no", u.SpotAcc and u.SpotAcc[c] or 0))
						end
					end
				end
			end
			return table.concat(out, "\n")
		elseif action == "Place" then
			local mine, foe
			for u in Battle.Tanks do
				if u.Side == "Allied" and not u.Destroyed and u.Squad and not mine then mine = u end
				if u.Side ~= "Allied" and not u.Destroyed and u.Model and u.Model.Name == a then foe = u end
			end
			if not (mine and foe) then return "no tank / no " .. tostring(a) end
			local d = tonumber(b) or 60
			local back = Vector3.new(-math.sin(foe.Yaw), 0, -math.cos(foe.Yaw))      -- (foe's facing)
			local p = foe.Pos + back * d
			mine.Pos = Vector3.new(p.X, foe.Pos.Y, p.Z)
			mine.Yaw = math.atan2(back.X, back.Z)                                       -- (facing the foe)
			local now = os.clock()
			for _, u in { mine, foe } do
				u.ShockUntil = now + 60; u.ImmobileUntil = now + 60; u.Speed = 0
				if u.Model then u.Model:PivotTo(CFrame.new(u.Pos) * CFrame.Angles(0, u.Yaw, 0)) end
			end
			return string.format("%s put %.0f studs in front of %s", mine.Model.Name, d, a)
		end
		return "Probe | Place name d"
	end
end
return W
