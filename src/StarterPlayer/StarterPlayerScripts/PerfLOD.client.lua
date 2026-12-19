--[[
	PerfLOD - distance detail for what moves: vehicles, soldiers and lamps (on your screen only).
	Measured on Normandy (3 Dec 2026, camera over the platoon looking at the enemy line, 11.5M triangles a
	frame, 4,300 draw batches): shadows are the frame destroyer. Every part that casts a shadow is drawn again
	for each shadow cascade, and the War Thunder tank meshes run 50-200k triangles a vehicle. So:
	  * vehicles past ~160 studs stop casting shadows (-3.4M triangles, -420 batches on that view); parts
	    smaller than 0.6 studs on them (bolts, hooks, tools) aren't drawn past ~240
	  * soldiers past ~55 studs stop casting shadows (-0.6M, -330 batches); their kit (buttons, pouches,
	    straps, rifle fittings - 60 parts a man) isn't drawn past ~75, the helmet stays
	  * only the nearest few lamps throw shadows (21 shadow lamps on a night front cost ~3 ms of GPU)
	  * the outskirts ring (buildings beyond the play area) casts no shadows
	Distances shrink on console (x0.75), on phones and tablets (x0.55), on Battlefield detail Low (x0.7)
	and on Potato (x0.45). Nothing another script hid is shown again; only what this script changed is
	put back.
	Fidelity pass (10 Dec 2026, owner: maximum look at a smooth frame rate, nothing visible lost):
	  * a tracked vehicle's running gear (road wheels, rollers, idlers, sprockets, suspension) inside its track
	    loop casts no shadow at any distance - that shadow falls inside the hull's and the track's own (the T95's
	    preview did this since 4 Dec; now every tank in battle). The tracks, fenders, hull and turret keep theirs.
	  * on PC, a vehicle past its shadow distance keeps the shadow of its hull and turret shells (the 4 biggest
	    hull pieces, the 2 biggest turret pieces) instead of losing all of it - tanks stay on the ground at
	    every fighting range; only the small parts' shadows go. Consoles and phones: as before.
	  * the effect lights (CombatFX's fireballs and flares, workspace.ClientFX) are in the lamp budget: the
	    nearest few shadow lights - map lamps and effects together - cast shadows; the rest still light,
	    without a shadow.
		Perf3 (10 Dec 2026): a far tank's shells no longer cast that shadow themselves - a handful of plain boxes hidden
	inside them do (ShadowProxy, the child module), the same grounded shadow for a fraction of the triangles. The
	main gun's barrel gets one too (it had no far shadow before).
Test switches (workspace attributes; set = the old way): FidOff_GearShadow, FidOff_FarShadows, FidOff_FxLights,
FidOff_ShadowProxy (the shells cast their own far shadow again).
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local player = Players.LocalPlayer

local VEH_SHADOW, VEH_TINY, MAN_SHADOW, MAN_KIT = 160, 240, 55, 75
-- (the heaviest War Thunder meshes - 550-710k triangles with shadows on the T26E4 and M36 - drop their shadows
-- sooner: at about half the distance. Their running gear casts none at all: it sits in the hull's own shadow)
local HEAVY = { T26E4 = 0.55, M36 = 0.55, M26 = 0.6, T95 = 0.6 }
local TINY = 0.6
local HYST = 8
local LAMP_RANGE = 160

local console = false
pcall(function() console = GuiService:IsTenFootInterface() end)
if workspace:GetAttribute("ForceConsolePerf") then console = true end
local mobile = UIS.TouchEnabled and not UIS.KeyboardEnabled and not console
if workspace:GetAttribute("ForceMobile") then mobile = true end
local PLATFORM = console and 0.75 or (mobile and 0.55 or 1)
local LAMPS = console and 0 or (mobile and 2 or 6)
local IS_PC = not console and not mobile
-- the rules' switches, re-read a few times a second (the test switches can be flipped mid-session)
local gearRule, farRule, proxyRule = true, IS_PC, IS_PC
local SP = require(script:WaitForChild("ShadowProxy"))

local function potatoOn()
	local gui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
	return gui ~= nil and gui:GetAttribute("Potato") == true
end
local function scale()
	local gui = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
	local s = PLATFORM
	if gui and gui:GetAttribute("Potato") then s *= 0.45
	elseif gui and gui:GetAttribute("Detail") == "Low" then s *= 0.7 end
	return s
end

-- ===== the models: vehicles and soldiers, each filed once =====
local models = {}        -- model -> entry
local shadowOff = {}     -- part -> true (CastShadow turned off by us)
local hiddenBy = {}      -- part -> true (LocalTransparencyModifier set by us)
-- whether a part of a filed model should cast its shadow now: running gear never (gear rule); otherwise yes,
-- unless the model is past its shadow distance - then only its hull and turret shells, on PC (far rule)
local function applyOne(e, d)
	if not d.Parent then return end
	local want
	if gearRule and e.Gear[d] then want = false
	elseif not e.ShadowOff then want = true
	else want = farRule and e.Keep[d] == true and not (proxyRule and e.ProxyState == "ready" and not e.KeepPlate[d]) end
	-- (ShadowProxy's boxes stand in for the far shells' shadow once they're made: until then the shells cast it. A
	--  kept shell that's a thin plate - a Panzer IV's skirts - keeps casting its own: rays can't feel a plate that
	--  thin, and a flat panel is cheap to draw)
	if want then
		if shadowOff[d] then d.CastShadow = true; shadowOff[d] = nil end
	elseif d.CastShadow then
		d.CastShadow = false; shadowOff[d] = true
	end
end
-- a far tank's shadow boxes (ShadowProxy): asked for the first time it goes far, shown while it's far. Three groups,
-- each felt as one solid: the hull (every visible piece of it that isn't running gear, track, crew, a trailer or a
-- tiny fitting) welded to the Root; the turret, welded to its biggest piece; the main gun's barrel - a long thin
-- shadow that says which way the tank is pointing.
local PROXY_NOT = { "track", "wheel", "roller", "idler", "sprocket", "susp", "bogie", "rope", "cable", "net", "trailer", "antenna", "aerial", "flag" }
local function proxyGroups(e)
	local m = e.Model
	local root = m:FindFirstChild("Root")
	local tur = m:FindFirstChild("Turret", true)
	local gun = m:FindFirstChild("Gun", true)
	local barrel = gun and gun:FindFirstChild("Barrel")
	local hull, turret = {}, {}
	local hullBig, turBig = nil, nil
	for _, d in m:GetDescendants() do
		if not d:IsA("BasePart") or d == root or d.Transparency >= 0.5 or e.Gear[d] or d.Name == "Track" or d:GetAttribute("TrackMesh") then continue end
		local s = d.Size
		if math.max(s.X, s.Y, s.Z) < TINY then continue end
		local n, skip = d.Name:lower(), false
		for _, w in PROXY_NOT do if n:find(w, 1, true) then skip = true; break end end
		if skip then continue end
		if d:FindFirstAncestor("TrackLinks") or d:FindFirstAncestor("Trailer") then continue end
		local owner = d:FindFirstAncestorWhichIsA("Model")
		if owner and owner ~= m and owner:FindFirstChildOfClass("Humanoid") then continue end
		local v = s.X * s.Y * s.Z
		if gun and d:IsDescendantOf(gun) then continue
		elseif tur and d:IsDescendantOf(tur) then
			table.insert(turret, d); if not turBig or v > turBig[2] then turBig = { d, v } end
		else
			table.insert(hull, d); if not hullBig or v > hullBig[2] then hullBig = { d, v } end
		end
	end
	local groups = {}
	if root and hullBig then table.insert(groups, { Name = "Hull", Carrier = root, Parts = hull, Color = hullBig[1].Color }) end
	for d in e.Keep do
		local s = d.Size
		local dims = { s.X, s.Y, s.Z }
		table.sort(dims)
		if dims[1] < 0.9 and dims[1] < dims[2] * 0.6 then e.KeepPlate[d] = true end
	end
	if turBig then table.insert(groups, { Name = "Turret", Carrier = turBig[1], Parts = turret }) end
	if barrel and barrel:IsA("BasePart") and barrel.Transparency < 0.5 then table.insert(groups, { Name = "Gun", Carrier = barrel, Parts = { barrel } }) end
	return groups
end
local function proxySync(e)
	if e.Kind ~= "V" then return end
	local on = e.ShadowOff and farRule and proxyRule
	if on and not e.ProxyState and e.Model then SP.Request(e, e.Model, proxyGroups(e)) end
	SP.Show(e, on)
end
local function applyShadows(e)
	for _, d in e.Shadow do applyOne(e, d) end
	proxySync(e)
end
SP.OnReady = function(e)
	if e.Model and models[e.Model] == e then applyShadows(e) end
end

local function rootOf(m)
	return m:FindFirstChild("HumanoidRootPart") or m:FindFirstChild("Root") or m.PrimaryPart
end
local function isVehicle(m) return m:GetAttribute("TankId") ~= nil or (m:FindFirstChild("Root") ~= nil and m:FindFirstChild("Turret") ~= nil) end
local function isSoldier(m) return m:FindFirstChildOfClass("Humanoid") ~= nil end


-- RUNNING GEAR: what it's called on the models (War Thunder exports, our own builds), and what it isn't
local GEAR_WORDS = { "wheel", "roller", "idler", "sprocket", "susp", "bogie", "bogey" }
local NOT_GEAR_WORDS = { "track", "fender", "hull", "trailer", "steer", "aim", "gun", "cannon", "handle", "elev", "trav" }
-- (not a hull or turret shell, for the far shadows: tracks, running gear, ropes, cables, nets)
local KEEP_NOT = { "track", "wheel", "roller", "idler", "sprocket", "susp", "bogie", "rope", "cable", "net" }
local function hasWord(name, list)
	for _, w in list do if name:find(w, 1, true) then return true end end
	return false
end
-- a part's extent along the Root's axes
local function extents(rc, p)
	local R = rc:ToObjectSpace(p.CFrame).Rotation
	local s = p.Size
	return Vector3.new(
		math.abs(R.RightVector.X) * s.X + math.abs(R.UpVector.X) * s.Y + math.abs(R.LookVector.X) * s.Z,
		math.abs(R.RightVector.Y) * s.X + math.abs(R.UpVector.Y) * s.Y + math.abs(R.LookVector.Y) * s.Z,
		math.abs(R.RightVector.Z) * s.X + math.abs(R.UpVector.Z) * s.Y + math.abs(R.LookVector.Z) * s.Z)
end
-- a tracked vehicle's running gear: named as gear (or the baked gear mesh GearScan marked, or a rigged road
-- wheel), AND lying wholly inside one side's track loop - between its ends, below its top run, not out past its
-- outer face. (Wheeled vehicles have no Track box: their wheels keep their shadows. So does anything outside the
-- loop: a gun's handwheels, a trailer, the Crocodile's trailer wheels.)
local function classifyVehicle(m, e)
	e.Gear, e.Keep = {}, {}
	local root = m:FindFirstChild("Root")
	if not root then return end
	local rc = root.CFrame
	local boxes, tracked = {}, false
	for _, t in m:GetChildren() do
		if t.Name == "Track" and t:IsA("BasePart") then
			table.insert(boxes, { C = rc:PointToObjectSpace(t.Position), S = t.Size })
			if t:GetAttribute("ProfTop") then tracked = true end
		end
	end
	-- (a Track box alone isn't proof: towed guns, the BM-13's lorry and the Puma carry one too - it must have a
	--  recorded track profile, or a real track mesh of its own)
	if not tracked then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Track" and (d:GetAttribute("TrackMesh") or d.Name:lower():find("track", 1, true)) then tracked = true; break end
		end
	end
	if not tracked then boxes = {} end
	local rigged = {}
	for _, mo in m:GetDescendants() do
		if mo:IsA("Motor6D") and mo.Name == "WheelMotor" and mo.Part1 and not mo:GetAttribute("Steer") and not mo:GetAttribute("Axle") then rigged[mo.Part1] = true end
	end
	local hullP, turP = {}, {}
	local _, msz = m:GetBoundingBox()
	for _, d in m:GetDescendants() do
		if not d:IsA("BasePart") or d.Transparency >= 1 or d:FindFirstAncestor("TrackLinks") then continue end
		local n = d.Name:lower()
		local gear = false
		if #boxes > 0 then
			local cand = rigged[d] or (hasWord(n, GEAR_WORDS) and not hasWord(n, NOT_GEAR_WORDS)) or (d:GetAttribute("GearMesh") ~= nil and not n:find("hull", 1, true))
			-- (a TrackMesh-tagged piece only if it's named as gear: the T95's SuspL / SuspR)
			if cand and (not d:GetAttribute("TrackMesh") or hasWord(n, GEAR_WORDS)) then
				local c = rc:PointToObjectSpace(d.Position)
				local ex = extents(rc, d)
				for _, b in boxes do
					if math.sign(c.X) == math.sign(b.C.X)
						and c.Z - ex.Z / 2 >= b.C.Z - b.S.Z / 2 - 0.3 and c.Z + ex.Z / 2 <= b.C.Z + b.S.Z / 2 + 0.3
						and c.Y + ex.Y / 2 <= b.C.Y + b.S.Y / 2 + 0.15
						and math.abs(c.X) + ex.X / 2 <= math.abs(b.C.X) + b.S.X / 2 + 0.1 then
						gear = true; break
					end
				end
			end
		end
		if gear then e.Gear[d] = true
		elseif d.CastShadow and not d:GetAttribute("TrackMesh") and not hasWord(n, KEEP_NOT) then
			-- the shells that keep a far shadow: the biggest pieces of the hull and of the turret (by their bulk)
			local s = d.Size
			table.insert(d:FindFirstAncestor("Turret") and turP or hullP, { d, s.X * s.Y * s.Z })
		end
	end
	local function top(list, k)
		table.sort(list, function(a, b) return a[2] > b[2] end)
		for i = 1, math.min(k, #list) do e.Keep[list[i][1]] = true end
	end
	top(hullP, 4); top(turP, 2)
end

local function fileModel(m)
	if models[m] then return end
	if Players:GetPlayerFromCharacter(m) then return end
	local kind = isVehicle(m) and "V" or (isSoldier(m) and "S" or nil)
	if not kind then return end
	local e = { Kind = kind, Shadow = {}, Detail = {}, ShadowOff = false, DetailOff = false, Gear = {}, Keep = {}, KeepPlate = {},
		Heavy = kind == "V" and (HEAVY[m:GetAttribute("TankId") or ""] or HEAVY[m.Name]) or 1 }
	if kind == "V" then classifyVehicle(m, e) end
	local function add(d)
		if not d:IsA("BasePart") then return end
		-- (TankFX's link tracks and running gear are its own: they exist only near the camera and are pooled - a
		--  plate handed from one tank to another must not be hidden for the first tank's distance. Filing them also
		--  grew this list by ~400 parts every time a chain was built, for the tank's whole life)
		if d:FindFirstAncestor("TrackLinks") then return end
		if d.CastShadow then table.insert(e.Shadow, d) end
		if kind == "V" then
			local s = d.Size
			if math.max(s.X, s.Y, s.Z) < TINY then table.insert(e.Detail, d) end
		elseif d.Parent ~= m and d.Name ~= "Helmet" then
			-- a soldier's kit: everything in Gear / Rifle (not the body, not the helmet)
			table.insert(e.Detail, d)
		end
	end
	for _, d in m:GetDescendants() do add(d) end
	e.Conn = m.DescendantAdded:Connect(function(d)
		task.defer(function()
			if not d.Parent then return end
			add(d)
			if d:IsA("BasePart") then
				if d.CastShadow then applyOne(e, d) end
				if e.DetailOff and table.find(e.Detail, d) and d.LocalTransparencyModifier == 0 then d.LocalTransparencyModifier = 1; hiddenBy[d] = true end
			end
		end)
	end)
	e.Model = m
	models[m] = e
	applyShadows(e)
end
local function forget(m)
	local e = models[m]
	if not e then return end
	if e.Conn then e.Conn:Disconnect() end
	SP.Forget(e)
	for _, d in e.Shadow do shadowOff[d] = nil end
	for _, d in e.Detail do hiddenBy[d] = nil end
	models[m] = nil
end

-- walk a container for vehicles / soldiers (not into them)
local function walk(i)
	for _, c in i:GetChildren() do
		if c:IsA("Model") and (isVehicle(c) or isSoldier(c)) then fileModel(c)
		elseif c:IsA("Model") or c:IsA("Folder") then walk(c) end
	end
end
local CONTAINERS = { Squads = true, Enemies = true, GunCrews = true, AACrews = true, HatchCrew = true, Infantry = true, Wrecks = true }
local function watch(f)
	walk(f)
	f.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			-- (a model's parts arrive after it: file it a moment later)
			task.delay(0.5, function()
				if d.Parent and not models[d] then
					local p = d.Parent
					while p and p ~= f do if models[p] then return end p = p.Parent end
					if isVehicle(d) or isSoldier(d) then fileModel(d) end
				end
			end)
		end
	end)
	f.DescendantRemoving:Connect(function(d) if models[d] then forget(d) end end)
end
for _, c in workspace:GetChildren() do if CONTAINERS[c.Name] then watch(c) end end
workspace.ChildAdded:Connect(function(c) if CONTAINERS[c.Name] then task.wait(0.5); watch(c) end end)

local function setShadows(e, off)
	e.ShadowOff = off
	applyShadows(e)
end
local function setDetail(e, off)
	e.DetailOff = off
	for _, d in e.Detail do
		if d.Parent then
			if off then
				if d.LocalTransparencyModifier == 0 then d.LocalTransparencyModifier = 1; hiddenBy[d] = true end
			elseif hiddenBy[d] then
				d.LocalTransparencyModifier = 0; hiddenBy[d] = nil
			end
		end
	end
end

-- ===== lamps: only the nearest few throw shadows =====
local lamps = {}         -- light -> true (one that was made with Shadows on)
local lampOff = {}       -- light -> true (turned off by us)
local fxLamp = {}        -- light -> true (an effect light: a fireball, a flare - workspace.ClientFX)
local budgetLamps        -- (below)
local function fileLamp(d, fx)
	if (d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight")) and d.Shadows then
		lamps[d] = true
		if fx then
			fxLamp[d] = true
			-- (a fireball's light lives under a second: it's put in its place in the budget at once, in the frame it
			--  appears, not at the next check)
			if budgetLamps then budgetLamps() end
		end
	end
end
local function watchLamps(f, fx)
	for _, d in f:GetDescendants() do fileLamp(d, fx) end
	f.DescendantAdded:Connect(function(d) task.defer(fileLamp, d, fx) end)
end
task.spawn(function()
	local areas = workspace:WaitForChild("Areas", 30)
	if areas then watchLamps(areas) end
end)
task.spawn(function()
	local cfx = workspace:WaitForChild("ClientFX", 60)
	if cfx then watchLamps(cfx, true) end
end)

-- ===== the outskirts cast no shadows =====
local function trimOutskirts(o)
	local n = 0
	for _, d in o:GetDescendants() do
		if d:IsA("BasePart") and d.CastShadow then d.CastShadow = false end
		n += 1
		if n % 4000 == 0 then task.wait() end
	end
	o.DescendantAdded:Connect(function(d) if d:IsA("BasePart") then d.CastShadow = false end end)
end
local o = workspace:FindFirstChild("Outskirts")
if o then task.spawn(trimOutskirts, o) end
workspace.ChildAdded:Connect(function(c) if c.Name == "Outskirts" then task.wait(1); trimOutskirts(c) end end)

-- ===== a few times a second: what's near, what's far =====
local last = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now - last < 0.3 then return end
	last = now
	local cam = workspace.CurrentCamera
	if not cam then return end
	local cp = cam.CFrame.Position
	local sc = scale()
	-- the fidelity rules and their test switches (PerfLODOff turns the gear rule off too: everything back)
	local g = not workspace:GetAttribute("PerfLODOff") and not workspace:GetAttribute("FidOff_GearShadow")
	local f = IS_PC and not workspace:GetAttribute("FidOff_FarShadows") and not potatoOn()
	local pr = not workspace:GetAttribute("FidOff_ShadowProxy")
	if g ~= gearRule or f ~= farRule or pr ~= proxyRule then
		gearRule, farRule, proxyRule = g, f, pr
		for _, e in models do applyShadows(e) end
	end
	-- (testing: workspace attribute PerfLODOff puts everything back and pauses this)
	if workspace:GetAttribute("PerfLODOff") then
		for _, e in models do if e.ShadowOff then setShadows(e, false) end if e.DetailOff then setDetail(e, false) end end
		for l in lampOff do if l.Parent then l.Shadows = true end end
		table.clear(lampOff)
		return
	end
	for m, e in models do
		if not m.Parent then forget(m); continue end
		local r = rootOf(m)
		if not r then continue end
		local d = (r.Position - cp).Magnitude
		local sh = (e.Kind == "V" and VEH_SHADOW * e.Heavy or MAN_SHADOW) * sc
		local de = (e.Kind == "V" and VEH_TINY or MAN_KIT) * sc
		if e.ShadowOff then if d < sh - HYST then setShadows(e, false) end
		elseif d > sh + HYST then setShadows(e, true) end
		if e.DetailOff then if d < de - HYST then setDetail(e, false) end
		elseif d > de + HYST then setDetail(e, true) end
		if e.ProxyShown then SP.Check(e) end
	end
	budgetLamps()
end)

-- lamps: the nearest LAMPS shadow lights within range keep their shadows, map lamps and effect lights together
-- (consoles: ConsolePerf already has every lamp's shadow off)
budgetLamps = function()
	if workspace:GetAttribute("ConsolePerfActive") or workspace:GetAttribute("PerfLODOff") then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local cp = cam.CFrame.Position
	local sc = scale()
	-- (test switch FidOff_FxLights: the effect lights leave the budget and cast their shadows as they were made)
	local fxOut = workspace:GetAttribute("FidOff_FxLights")
	local near = {}
	for l in lamps do
		local p = l.Parent
		if not p then lamps[l] = nil; lampOff[l] = nil; fxLamp[l] = nil; continue end
		if fxOut and fxLamp[l] then continue end
		local pos = p:IsA("BasePart") and p.Position or (p:IsA("Attachment") and p.WorldPosition)
		if pos then
			local d = (pos - cp).Magnitude
			if d < LAMP_RANGE * sc and l.Enabled then table.insert(near, { l, d }) end
		end
	end
	table.sort(near, function(a, b) return a[2] < b[2] end)
	local keep = {}
	for i = 1, math.min(LAMPS, #near) do keep[near[i][1]] = true end
	for l in lamps do
		if keep[l] or (fxOut and fxLamp[l]) then
			if lampOff[l] then l.Shadows = true; lampOff[l] = nil end
		elseif l.Shadows then
			l.Shadows = false; lampOff[l] = true
		end
	end
end
