--[[
	SmokeBudget - keeps the frame rate up when the battlefield fills with smoke.
	Every smoking wreck, street fire and smoke column on a front (plus the wrecks a battle leaves behind) was
	drawing at once, wherever it was. On this screen only:
	  • lingering smoke and fire (the old Smoke / Fire effects, and particle emitters whose particles live
	    2.5 s or more - not muzzle flashes, impacts or weather) is only drawn within RANGE studs of the camera
	  • and only the nearest few: LEGACY_MAX Smoke/Fire effects and EMIT_MAX emitters (half on a console)
	Anything switched off here comes back by itself when the camera gets close again. Gameplay smoke screens
	still block sight on the server exactly as before; only what is drawn far away changes.
	Fidelity fix (10 Dec 2026): the rule used to treat every lingering emitter as small battlefield clutter, judged
	only by its distance - so DistantWar's horizon columns (800+ studs out, puffs 30-120 studs across) were never
	drawn at all, and big map columns vanished at 450 studs while plainly in view. Now each emitter is judged by
	its size on screen: its reach is RANGE scaled by its biggest puff against REF_SIZE (never nearer than RANGE,
	so nothing that was drawn before is lost), and the nearest-N cap keeps the ones that look biggest.
	Smoke that is COVER - the server blocks sight through it - must be tagged SBKeep where it is made (the mortar
	wall in MortarScreenFX, a tank's smoke dischargers in CombatFX): the player has to see what stops the shots.
	Bug batch 1 (10 Dec 2026, R1): ranked by size alone, the scenery's big smoke (24 Outskirts chimney columns, puffs 24+;
DistantWar's horizon columns, 120) filled the whole cap, so in a Normandy fight 0 of 96 tank emitters were drawn.
Now the cap is split three ways:
  * near the camera (NEAR studs) the battlefield's own smoke gets the first NEAR_MAX of the EMIT_MAX slots, nearest
    first; the rest of the slots go to the biggest-looking of everything else on the battlefield;
  * scenery smoke tagged SBDecor (Outskirts' town fires) has its own DECOR_MAX slots and never takes a battle slot;
  * SBDecor = "Horizon" (DistantWar's 3-5 columns per front) is always drawn within its reach.
Test switch: workspace attribute FidOff_SmokeRule = the old distance-only rule (one pool, nearest first).
]]
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local console = false
pcall(function() console = GuiService:IsTenFootInterface() end)
if workspace:GetAttribute("ForceConsolePerf") then console = true end

local RANGE = console and 320 or 450
local LEGACY_MAX = console and 5 or 10
local EMIT_MAX = console and 16 or 30
local NEAR = 160                         -- (studs: the fight round you - tank exhaust, wreck smoke, burning hulls)
local NEAR_MAX = console and 10 or 20    -- (of EMIT_MAX: kept for that near smoke, nearest first)
local DECOR_MAX = console and 5 or 10    -- (scenery smoke, SBDecor: a cap of its own)

local REF_SIZE = 12           -- (studs: a wreck's smoke puff - the size the old 450-stud reach was set for)
local tracked = {}           -- instance -> true
local sizeOf = {}            -- instance -> its biggest puff, studs
local decorOf = {}           -- instance -> "Horizon" | true (scenery smoke, tagged SBDecor where it is made)
local function biggest(d)
	if d:IsA("ParticleEmitter") then
		local m = 0
		for _, k in d.Size.Keypoints do m = math.max(m, k.Value + k.Envelope) end
		return m
	end
	local ok, s = pcall(function() return d.Size end)       -- (Smoke / Fire)
	return ok and typeof(s) == "number" and s or REF_SIZE
end
local function lingering(d)
	-- (round 5: a smoke screen that is cover - the mortar wall, MortarScreenFX - is never culled: the server blocks
	--  sight through it, so the player must see it. It budgets its own particles for phones and consoles.)
	if d:GetAttribute("SBKeep") then return false end
	if d:IsA("Smoke") or d:IsA("Fire") then return true end
	if d:IsA("ParticleEmitter") then
		local p = d.Parent
		if p and (p.Name == "WeatherBox" or p.Name == "SnowEmitter") then return false end
		if d.Name == "SnowEmitter" or d.Name == "Weather" then return false end
		return d.Lifetime.Max >= 2.5
	end
	return false
end
local function consider(d)
	if lingering(d) then
		tracked[d] = true; sizeOf[d] = biggest(d)
		local tag = d:GetAttribute("SBDecor")
		decorOf[d] = (tag == "Horizon" and "Horizon") or (tag and true) or nil
	end
end
for _, d in workspace:GetDescendants() do consider(d) end
workspace.DescendantAdded:Connect(function(d) task.defer(function() if d.Parent then consider(d) end end) end)
workspace.DescendantRemoving:Connect(function(d) tracked[d] = nil; sizeOf[d] = nil; decorOf[d] = nil end)

local function posOf(d)
	local p = d.Parent
	if not p then return nil end
	if p:IsA("Attachment") then return p.WorldPosition end
	if p:IsA("BasePart") then return p.Position end
	return nil
end
local function setOn(d, on)
	if on then
		if d:GetAttribute("SBOff") then d:SetAttribute("SBOff", nil); d.Enabled = true end
	elseif d.Enabled then
		d:SetAttribute("SBOff", true); d.Enabled = false
		if d:IsA("ParticleEmitter") then d:Clear() end
	end
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.5 then return end
	acc = 0
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye = cam.CFrame.Position
	local old = workspace:GetAttribute("FidOff_SmokeRule")
	local legacy, emit, near, decor = {}, {}, {}, {}
	for d in tracked do
		-- (a cover screen tagged SBKeep after it was filed: let go of it, and put it back on if we'd hidden it)
		if d:GetAttribute("SBKeep") then tracked[d] = nil; setOn(d, true); continue end
		if d.Enabled or d:GetAttribute("SBOff") then
			local p = posOf(d)
			if p then
				local dist = (p - eye).Magnitude
				local size = sizeOf[d] or REF_SIZE
				local reach = old and RANGE or RANGE * math.max(1, size / REF_SIZE)
				local tag = not old and decorOf[d]
				if dist > reach then setOn(d, false)
				elseif not d:IsA("ParticleEmitter") then table.insert(legacy, { d, old and -dist or size / math.max(dist, 1) })
				elseif tag == "Horizon" then setOn(d, true)       -- (a handful per front, always in the sky)
				elseif tag then table.insert(decor, { d, size / math.max(dist, 1) })
				elseif old then table.insert(emit, { d, -dist })
				-- (near the camera: nearest first, in slots of their own; the rest by how big they look)
				elseif dist <= NEAR then table.insert(near, { d, -dist })
				else table.insert(emit, { d, size / math.max(dist, 1) }) end
			end
		end
	end
	local byKey = function(a, b) return a[2] > b[2] end
	-- (near smoke takes up to NEAR_MAX slots; what's left of it joins the ranked rest for the remaining slots)
	table.sort(near, byKey)
	local nearOn = math.min(#near, NEAR_MAX)
	for i, e in near do
		if i <= NEAR_MAX then setOn(e[1], true)
		else table.insert(emit, { e[1], (sizeOf[e[1]] or REF_SIZE) / math.max(-e[2], 1) }) end
	end
	for _, pair in { { legacy, LEGACY_MAX }, { emit, EMIT_MAX - nearOn }, { decor, DECOR_MAX } } do
		local list, max = pair[1], pair[2]
		table.sort(list, byKey)
		for i, e in list do setOn(e[1], i <= max) end
	end
end)
