--[[
	LegendaryCutscenes — a short film for each Legendary-and-above tank, played inside the crate opening (after
	the crate bursts, before the tank rises onto the turntable), or from the admin panel's SCENES tab.
	Each scene is built on its own set far from everything, shot with a scripted camera (with its own colour
	grade, bloom, sun rays and depth of field), and ends on black.
	CS.Has(id) / CS.List() / CS.Titles;  CS.Play(id, ctx) yields until the scene is over
	ctx = { Cam, Fade (black Frame), Volume, Speed = fn -> number (skipping speeds it up), Character }
]]
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
-- (every thread and tween a film starts goes on this register, and S.close cancels what's left: see CutsceneThreads)
local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))
local SQ = script.Parent
local Previews = SQ:WaitForChild("TankPreviews")
local CS = {}

local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SND = {
	Katyusha = "rbxassetid://5820351820", RocketL = "rbxassetid://139280587562313", RocketF = "rbxassetid://139280587562313",
	-- explosions: a distant single boom; a close big blast (with debris); its long rolling tail; a deep heavy hit;
	-- rubble coming down
	Boom = "rbxassetid://132692289753080", Expl = "rbxassetid://125127520917980", Expl2 = "rbxassetid://75379731899121",
	Tail = "rbxassetid://106304295319571", HeavyHit = "rbxassetid://9125484743", Crumble = "rbxassetid://102757491685632",
	-- guns: each calibre its own report
	G37 = "rbxassetid://18304900323",            -- 37 mm KwK 36
	G45 = "rbxassetid://146767803",              -- Soviet 45 mm 20-K (T-35's small turrets)
	G50 = "rbxassetid://165595488",              -- 50 mm KwK 38/39 (Panzer III): a hard, sharp crack
	G75 = "rbxassetid://18245885467",            -- 75 mm M3 (Sherman)
	G75s = "rbxassetid://109917327429424",       -- short 75 mm KwK 37 (early Panzer IV): a low, howitzer-like bark
	G75L = "rbxassetid://222648751",             -- long 75 mm KwK 40 / Pak 40
	G76 = "rbxassetid://119600156281658",        -- Soviet 76 mm (T-35 main gun)
	Tiger88 = "rbxassetid://17132441238", Tiger88b = "rbxassetid://80237756014900",   -- 88 mm KwK 36: the KwK recording, a second 88 under it for weight
	G122 = "rbxassetid://121731573890845",
	MG = "rbxassetid://9116358356", Clang = "rbxassetid://133529119213142", Ricochet = "rbxassetid://132825961615609",
	Maybach = "rbxassetid://99983675377388", SovietHeavy = "rbxassetid://5273222273",
	Ric = { "rbxassetid://9118168612", "rbxassetid://9118168610", "rbxassetid://9118168962", "rbxassetid://9118168943" },
	Wind = "rbxassetid://9113286969", Gear = "rbxassetid://9125924586", Whoosh = "rbxassetid://126810031871816",
}
local SET_O = Vector3.new(-24000, 400, 24000)    -- the film set: far from every battlefield
local function A3(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end

-- ===================================================================================================
-- the toolkit every scene uses
-- ===================================================================================================
-- greenery the cutscene camera keeps clear of the tanks (props by name, hand-built parts by name)
local FOLIAGE_PROP = { "^Pine", "^Oak", "^Birch", "^Shrub", "^Fern", "^Grass", "^Plant", "^LeafTree", "^SnowPine", "^DeadTree", "^WheatTile" }
local function isFoliage(name)
	for _, pat in FOLIAGE_PROP do if name:find(pat) then return true end end
	return false
end
local FOLIAGE_P = { Birch = true, Bark = true, Branch = true, Twig = true, Reed = true, Tuft = true, Hedge = true }

local function newScene(ctx)
	local S = { ctx = ctx, cam = ctx.Cam, vol = ctx.Volume or 1, conns = {}, made = {}, tanks = {}, foliage = {} }
	local folder = Instance.new("Folder"); folder.Name = "LegendarySet"; folder.Parent = workspace
	-- PERFORMANCE, for every film, on everything put on the set (props, tanks, effects, whatever made it):
	--   • shadows only from things big enough and near enough to throw one that shows - foliage, crop cards,
	--     grass, small bits and the far scenery out in the haze throw none
	--   • lamps, fires, muzzle flashes light things up but cast no shadows of their own (the costly part)
	--   • on a console (PS5 / Xbox: 60 FPS at most) particle effects emit 45% fewer particles
	local console = false
	pcall(function() console = game:GetService("GuiService"):IsTenFootInterface() end)
	if workspace:GetAttribute("ForceConsolePerf") then console = true end
	local FOLIAGE = { "wheat", "grass", "tuft", "leaf", "leaves", "stalk", "weed", "straw", "fern", "plant", "hay", "scrim", "needle", "twig", "pebble" }
	local function trim(d)
		if d:IsA("BasePart") then
			if d.CastShadow then
				local s = d.Size
				local m = math.max(s.X, s.Y, s.Z)
				if m < 1.2 or d.Transparency > 0.6 or (d.Position - SET_O).Magnitude > 220 then d.CastShadow = false
				else
					local n = (d.Parent and d.Parent ~= folder and d.Parent.Name or d.Name):lower()
					for _, w in FOLIAGE do if n:find(w, 1, true) then d.CastShadow = false break end end
				end
			end
		elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
			d.Shadows = false
		elseif console and d:IsA("ParticleEmitter") and not d:GetAttribute("PerfScaled") then
			d:SetAttribute("PerfScaled", true)
			d.Rate = d.Rate * 0.55
		end
	end
	folder.DescendantAdded:Connect(trim)
	S.perfConsole = console
	-- (AreaLighting pauses its clock / sky / weather while a "CrateCinematic" gui exists)
	local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
	local marker
	if pg and not pg:FindFirstChild("CrateCinematic") then
		marker = Instance.new("ScreenGui"); marker.Name = "CrateCinematic"; marker.Enabled = false; marker.Parent = pg
	end
	-- an overcast sky for the film (the area's sky goes back afterwards)
	local skies = {}
	for _, c in Lighting:GetChildren() do if c:IsA("Sky") then c.Parent = nil; table.insert(skies, c) end end
	local filmSky = Instance.new("Sky"); filmSky.Name = "FilmSky"; filmSky.CelestialBodiesShown = true; filmSky.StarCount = 0
	filmSky.SunAngularSize = 14; filmSky.Parent = Lighting
	S.folder = folder
	S.O = SET_O
	S.frozen = false
	S.timeScale = 1
	function S.speed() return ((ctx.Speed and ctx.Speed()) or 1) * S.timeScale end
	function S.slow(k)
		S.timeScale = k
		for _, d in folder:GetDescendants() do
			if d:IsA("ParticleEmitter") then d.TimeScale = k
			elseif d:IsA("Sound") then
				if d:GetAttribute("PS0") == nil then d:SetAttribute("PS0", d.PlaybackSpeed) end
				d.PlaybackSpeed = d:GetAttribute("PS0") * (0.35 + 0.65 * k)
			end
		end
	end
	-- (skipped: a scene thread still waiting stops here, quietly, and is then cancelled so nothing holds on to the
	--  film. S.close cancels the registered ones itself; this catches any other.)
	local function stopHere()
		task.defer(pcall, task.cancel, coroutine.running())
		coroutine.yield()
	end
	function S.wait(d)
		local e = 0
		while e < d do
			if S.dead then stopHere() end
			e += RunService.RenderStepped:Wait() * S.speed()
		end
		if S.dead then stopHere() end
	end
	-- per-frame callback in scene time (stops while time is frozen); returns a stop function
	function S.every(fn)
		local c = RunService.RenderStepped:Connect(function(dt)
			if S.frozen then return end
			fn(dt * S.speed())
		end)
		table.insert(S.conns, c)
		return function() c:Disconnect() end
	end
	function S.P(name, size, cf, col, mat, shape, parent)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col or Color3.new(0.5, 0.5, 0.5)
		p.Material = mat or Enum.Material.SmoothPlastic; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		-- (hand-built greenery joins the foliage kept out of the tanks' way - see the camera)
		if FOLIAGE_P[name] then table.insert(S.foliage, { m = p, parts = { p }, a = 0, want = false }) end
		-- (performance: shadows only from things big enough and near enough to show one - pebbles, straw, rivets,
		--  wire and the far scenery out in the haze cast none; a scene can still switch one on afterwards)
		if math.max(size.X, size.Y, size.Z) < 1.2 or (cf.Position - SET_O).Magnitude > 200 then p.CastShadow = false end
		p.Parent = parent or folder
		return p
	end
	-- a low cloud deck over the set: the haze swallows it toward the horizon, so the whole sky reads overcast
	function S.overcast(col, y)
		y = y or 100
		local function deck(name, size, cf)
			local p = S.P(name, size, cf, col, Enum.Material.Neon)
			p.CastShadow = false
			return p
		end
		local c = deck("CloudDeck", Vector3.new(2048, 2, 2048), CFrame.new(SET_O + Vector3.new(0, y, -100)))
		deck("CloudDeck2", Vector3.new(2048, 2, 2048), CFrame.new(SET_O + Vector3.new(0, y + 30, -100)) * CFrame.Angles(0, math.rad(45), 0))
		-- walls of cloud round the horizon, so no blue shows under the deck's edge
		for i = 0, 3 do
			deck("Horizon", Vector3.new(2048, 500, 2), CFrame.new(SET_O + Vector3.new(0, 0, -100)) * CFrame.Angles(0, math.rad(i * 90), 0) * CFrame.new(0, 200, -650))
		end
		return c
	end
	function S.ball(name, size, cf, col, mat)
		local p = S.P(name, size, cf, col, mat)
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = p
		return p
	end
	-- a cylinder lying along a CFrame's look axis
	function S.cyl(name, len, dia, cf, col, mat, parent)
		return S.P(name, Vector3.new(len, dia, dia), cf * CFrame.Angles(0, math.rad(90), 0), col, mat, Enum.PartType.Cylinder, parent)
	end
	function S.sound(id, pos, v, pitch, looped, minD)
		local a = S.P("Snd", Vector3.one * 0.2, CFrame.new(pos)); a.Transparency = 1
		local s = Instance.new("Sound"); s.SoundId = id; s.Volume = (v or 1) * S.vol; s.PlaybackSpeed = pitch or 1; s.Looped = looped or false
		s.RollOffMinDistance = minD or 40; s.RollOffMaxDistance = 3000; s.Parent = a; s:Play()
		if not looped then Debris:AddItem(a, 12) end
		return s
	end
	-- ---- a tank from the previews: hull, turret(s) with yaw, the main gun with elevation ----
	function S.tank(id, cf, opts)
		local src = Previews:FindFirstChild(id)
		if not src then return nil end
		local m = src:Clone()
		for _, d in m:GetDescendants() do
			-- (built running gear shown only in the films, the model's fused wheel/track meshes it replaces hidden)
			if d:IsA("BasePart") then if d:GetAttribute("CutShow") then d.Transparency = 0 elseif d:GetAttribute("CutHide") then d.Transparency = 1 end end
			if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			elseif d:IsA("LuaSourceContainer") then d:Destroy() end
		end
		-- (a tank only ever seen far off in the haze: the rivets, bolts, links and fittings too small to make out at
		--  that range are thinned out - a model can carry thousands of them and the frame rate pays for every one)
		if opts and opts.Lite then
			local cut = opts.Lite == true and 0.32 or opts.Lite
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Parent and #d:GetChildren() == 0 and d.Name ~= "Root" and d.Name ~= "Mantlet" then
					local s = d.Size
					if math.max(s.X, s.Y, s.Z) < cut then d:Destroy() end
				end
			end
		end
		local sc = S.tankScale and S.tankScale[id]
		if sc then m.Parent = folder; m:ScaleTo(m:GetScale() * sc) end
		local bcf, size = m:GetBoundingBox()
		-- sit it on its tracks / tyres: the lowest VISIBLE part touches the ground (the invisible hitbox hangs lower)
		local lowest = math.huge
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local c, h = p.CFrame, p.Size / 2
				lowest = math.min(lowest, p.Position.Y - (math.abs(c.RightVector.Y) * h.X + math.abs(c.UpVector.Y) * h.Y + math.abs(c.LookVector.Y) * h.Z))
			end
		end
		if lowest == math.huge then lowest = bcf.Position.Y - size.Y / 2 end
		local lift = m:GetPivot().Position.Y - lowest - 0.04
		m.Parent = folder
		local T = { Model = m, Size = size, Lift = lift, Base = cf, Id = id }
		table.insert(S.tanks, T)
		local root = m:FindFirstChild("Root")
		local piv0 = m:GetPivot()
		local rcf = root and root.CFrame or piv0
		local function rig(model, rc, kind)
			local pivot = rcf * CFrame.new(rc or Vector3.zero)
			local gun = model:FindFirstChild("Gun")
			local mant = gun and gun:FindFirstChild("Mantlet")
			local gunRel = mant and pivot:ToObjectSpace(CFrame.new(mant.Position) * pivot.Rotation) or nil
			-- (a gun whose trunnion has been set by hand - Gun.PivotFixed - keeps it exactly)
			if gunRel and not gun:GetAttribute("PivotFixed") then
				local sum, wsum = 0, 0
				for _, p in gun:GetDescendants() do
					if p:IsA("BasePart") and p.Transparency < 1 and not p.Name:lower():find("barrel") then
						local d = { p.Size.X, p.Size.Y, p.Size.Z }; table.sort(d)
						if d[3] < d[2] * 2.2 then
							local w = p.Size.X * p.Size.Y * p.Size.Z
							sum += (pivot * gunRel):PointToObjectSpace(p.Position).Z * w; wsum += w
						end
					end
				end
				if wsum > 0 then gunRel = gunRel * CFrame.new(0, 0, math.clamp(sum / wsum, -0.5, 3)) end
			end
			local R = { Parts = {}, GunParts = {}, Pivot = piv0:ToObjectSpace(pivot), GunRel = gunRel, Yaw = 0, Pitch = 0, Kind = kind, Name = model.Name }
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") then
					if gunRel and p:IsDescendantOf(gun) then table.insert(R.GunParts, { p, (pivot * gunRel):ToObjectSpace(p.CFrame) })
					else table.insert(R.Parts, { p, pivot:ToObjectSpace(p.CFrame) }) end
				end
			end
			-- the muzzle: the far end of the longest, thinnest part (the barrel), in the rig's own frame
			local best, bestD
			local function consider(p, frame, isGun)
				local s = p.Size
				local dims = { s.X, s.Y, s.Z }
				table.sort(dims)
				local L, wmax = dims[3], dims[2]
				if L > 0.6 and (L >= wmax * 2.2 or p.Name:lower():find("barrel")) then
					local cfL = frame:ToObjectSpace(p.CFrame)
					local ax = (s.Z == L and cfL.LookVector) or (s.X == L and cfL.RightVector) or cfL.UpVector
					for _, sg in { 1, -1 } do
						local tip = cfL.Position + ax * sg * L / 2
						local hd = Vector3.new(tip.X, 0, tip.Z).Magnitude
						if not bestD or hd > bestD then best, bestD = { Pos = tip, Gun = isGun }, hd end
					end
				end
			end
			if gunRel then for _, e in R.GunParts do consider(e[1], pivot * gunRel, true) end end
			if not best then for _, e in R.Parts do consider(e[1], pivot, false) end end
			R.Muzzle = best or { Pos = Vector3.new(0, 0, -size.Z / 2), Gun = false }
			return R
		end
		local tur = m:FindFirstChild("Turret")
		if tur then
			-- the ring centre: marked on the model, or else the middle of the turret's base casting (the biggest
			-- part of the turret that isn't the gun) - never the tank's own middle
			-- (a casemate swings about its trunnion, as in battle: RigPivot, 17 Dec 2026)
			local rc = require(script.Parent.RigPivot).CasemateLocal(m, rcf, m:GetAttribute("TankId") or id) or tur:GetAttribute("RingCentre")
			if not rc then
				local base = tur:FindFirstChild("TurretBase")
				if not base then
					local gun = tur:FindFirstChild("Gun")
					for _, p in tur:GetDescendants() do
						if p:IsA("BasePart") and p.Transparency < 1 and not (gun and p:IsDescendantOf(gun)) and (not base or p.Size.Magnitude > base.Size.Magnitude) then base = p end
					end
				end
				if base then local l = rcf:PointToObjectSpace(base.Position); rc = Vector3.new(l.X, 0, l.Z) end
			end
			T.Turret = rig(tur, rc, "Main")
		end
		T.Subs = {}
		local sec = m:FindFirstChild("Secondary")
		if sec then
			for _, s in sec:GetChildren() do
				if s:IsA("Model") and s:GetAttribute("RingCentre") then
					table.insert(T.Subs, rig(s, s:GetAttribute("RingCentre"), s.Name:find("MG") and "MG" or "Gun"))
				end
			end
		end
		T.Rigs = {}
		if T.Turret then table.insert(T.Rigs, T.Turret) end
		for _, r in T.Subs do table.insert(T.Rigs, r) end
		local inRig = {}
		for _, r in T.Rigs do for _, e in r.Parts do inRig[e[1]] = true end; for _, e in r.GunParts do inRig[e[1]] = true end end
		T.Hull = {}
		-- road wheels, sprockets, idlers, tyres: separate round parts low on the sides (as the game's WheelRig finds them);
		-- they spin with the distance the tank rolls
		T.Wheels = {}
		local root = m:FindFirstChild("Root")
		local rootCF = root and root.CFrame or piv0
		local cY = rootCF:ToObjectSpace(bcf).Position.Y
		local WN = { "wheel", "sprocket", "idler", "roller", "tire", "tyre" }
		local NW = { "susp", "spring", "shock", "arm", "damper", "coil", "leaf", "torsion", "hatch", "lamp", "light", "spare" }
		local function isWheel(p)
			if p.Transparency >= 1 or p == root then return false end
			local n = p.Name:lower()
			for _, k in NW do if n:find(k, 1, true) then return false end end
			local R = rootCF:ToObjectSpace(p.CFrame).Rotation
			local sz = p.Size
			local e = Vector3.new(
				math.abs(R.RightVector.X) * sz.X + math.abs(R.UpVector.X) * sz.Y + math.abs(R.LookVector.X) * sz.Z,
				math.abs(R.RightVector.Y) * sz.X + math.abs(R.UpVector.Y) * sz.Y + math.abs(R.LookVector.Y) * sz.Z,
				math.abs(R.RightVector.Z) * sz.X + math.abs(R.UpVector.Z) * sz.Y + math.abs(R.LookVector.Z) * sz.Z)
			local rel = rootCF:PointToObjectSpace(p.Position)
			local round = math.abs(e.Y - e.Z) < 0.22 * math.max(e.Y, e.Z)
			local low = rel.Y < cY + 0.05
			local named = false
			for _, k in WN do if n:find(k, 1, true) then named = true end end
			if named then return round and e.Y > 0.15 and low, e end
			local ok = round and e.X < 1.0 * e.Y and e.Y > 0.25 and e.Y < size.Y * 0.6 and low and math.abs(rel.X) > size.X * 0.25
			if ok then
				-- a wheel is round: the corners of its side-on square are empty. A plate is solid there.
				local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { p }
				local was = p.CanQuery; p.CanQuery = true
				local Rr = rootCF.Rotation
				local hits = 0
				for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
					local off = Rr.UpVector * c[1] * e.Y * 0.42 + Rr.LookVector * c[2] * e.Z * 0.42
					local from = p.Position + off + Rr.RightVector * (e.X + 1)
					if workspace:Raycast(from, -Rr.RightVector * (e.X * 2 + 2), rp) then hits += 1 end
				end
				p.CanQuery = was
				if hits >= 3 then ok = false end
			end
			return ok, e
		end
		for _, p in m:GetDescendants() do
			-- (a detail fixed to a wheel's face - a hub bolt - turns round the wheel's own centre, marked on it as
			--  WheelC (Root space) with its radius WheelR: a fused wheel mesh can't spin, but its bolts can)
			local wc = p:IsA("BasePart") and not inRig[p] and p:GetAttribute("WheelC")
			if wc then
				local axis = CFrame.new(rootCF:PointToWorldSpace(wc)) * piv0.Rotation
				table.insert(T.Wheels, { p, piv0:ToObjectSpace(axis), axis:ToObjectSpace(p.CFrame), p:GetAttribute("WheelR") or 0.3 })
				continue
			end
			if p:IsA("BasePart") and not inRig[p] then
				local ok, e = isWheel(p)
				if ok then
					local axis = CFrame.new(p.Position) * piv0.Rotation
					table.insert(T.Wheels, { p, piv0:ToObjectSpace(axis), axis:ToObjectSpace(p.CFrame), math.max(0.1, (e.Y + e.Z) / 4) })
				else
					table.insert(T.Hull, { p, piv0:ToObjectSpace(p.CFrame) })
				end
			end
		end
		-- TRACKS: a chain of individual steel links running round each side's wheels. The path is the convex hull
		-- of the wheels (road wheels, sprocket, idler, return rollers) seen side-on; the model's own track mesh
		-- is hidden and the links travel round the path with the distance the tank rolls.
		T.Chains = {}
		local NARROW = { T35 = 0.9 }
		-- tanks with no return rollers: the top run of track lies on the road wheels
		-- tanks with no return rollers: the top run drops from the sprocket onto the road wheels and lies along them
		local SAG = { Tiger = true, TigerE = true, TigerII = true, Jagdtiger = true, Sturmtiger = true, Ferdinand = true,
			Panther = true, PantherA = true, PantherG = true, PantherSperber = true, Jagdpanther = true }
		-- (wheeled vehicles and towed guns: no tracks at all - a Pak 38 once got a pair of track chains round its wheels)
		local WHEELED = { BM13 = true, Truck = true, ZiS5Truck = true, OpelBlitz = true, Puma = true, Laffly = true,
			Pak38 = true, Pak40 = true, Flak88 = true, ZiS3 = true, M1AT57 = true, Type1AT = true, Jeep = true }
		if not WHEELED[id] then
			local texCount, mainTex, mainN = {}, nil, 0
			for _, p in m:GetDescendants() do
				if p:IsA("MeshPart") then
					local sa = p:FindFirstChildOfClass("SurfaceAppearance")
					local id = (p:GetAttribute("Tex")) or (p.TextureID ~= "" and p.TextureID) or nil
					if id then texCount[id] = (texCount[id] or 0) + 1; if texCount[id] > mainN then mainN, mainTex = texCount[id], id end end
				end
			end
			local sides = { [-1] = {}, [1] = {} }
			for _, w in T.Wheels do
				local c = w[2].Position
				table.insert(sides[c.X < 0 and -1 or 1], { c, w[4], w[1] })
			end
			local boxes = {}
			for _, tr in m:GetDescendants() do
				if tr:IsA("BasePart") and tr.Name == "Track" and tr.Size.Z > 2 then
					local c = piv0:PointToObjectSpace(tr.Position)
					boxes[c.X < 0 and -1 or 1] = { c, tr.Size }
				end
			end
			-- the model's own visible track mesh on each side is the truth for where the chain goes: its box
			-- (side-on length and height, centre line and width) bounds the chain, so it can never poke out
			do
				local wb = math.huge
				for _, w in T.Wheels do wb = math.min(wb, w[2].Position.Y - w[4]) end
				local zmn, zmx = math.huge, -math.huge
				-- (the hull's length: the turret and its gun overhang it and don't count)
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") and p.Transparency < 1 and not inRig[p] then
						local c = piv0:PointToObjectSpace(p.Position)
						zmn = math.min(zmn, c.Z); zmx = math.max(zmx, c.Z)
					end
				end
				local len = zmx - zmn
				local acc = {}
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") and p.Transparency < 1 then
						local isW = false
						for _, w in T.Wheels do if w[1] == p then isW = true; break end end
						if not isW then
							local c = piv0:PointToObjectSpace(p.Position)
							local R = piv0:ToObjectSpace(p.CFrame).Rotation
							local sz = p.Size
							local ex = math.abs(R.RightVector.X) * sz.X + math.abs(R.UpVector.X) * sz.Y + math.abs(R.LookVector.X) * sz.Z
							local ey = math.abs(R.RightVector.Y) * sz.X + math.abs(R.UpVector.Y) * sz.Y + math.abs(R.LookVector.Y) * sz.Z
							local ez = math.abs(R.RightVector.Z) * sz.X + math.abs(R.UpVector.Z) * sz.Y + math.abs(R.LookVector.Z) * sz.Z
							if ez > len * 0.4 and ex < 1.8 and ey < 3.2 and math.abs(c.X) > 0.6 and (wb == math.huge or c.Y - ey / 2 < wb + 0.5) then
								local sx = c.X < 0 and -1 or 1
								local a = acc[sx] or { math.huge, -math.huge, math.huge, -math.huge, math.huge, -math.huge }
								a[1] = math.min(a[1], c.X - ex / 2); a[2] = math.max(a[2], c.X + ex / 2)
								a[3] = math.min(a[3], c.Y - ey / 2); a[4] = math.max(a[4], c.Y + ey / 2)
								a[5] = math.min(a[5], c.Z - ez / 2); a[6] = math.max(a[6], c.Z + ez / 2)
								acc[sx] = a
							end
						end
					end
				end
				for sx, a in acc do
					boxes[sx] = { Vector3.new((a[1] + a[2]) / 2, (a[3] + a[4]) / 2, (a[5] + a[6]) / 2), Vector3.new(a[2] - a[1], a[4] - a[3], a[6] - a[5]), true }
				end
			end
			-- models whose running gear is fused into a few meshes (no separate wheels): the wheel stations are
			-- measured off the model by hand (in the Root's frame), the fused track mesh is hidden, and the chain
			-- runs round those stations
			local FUSED = {
				Sturmtiger = { trackMesh = "33999169", x = 2.06, width = 1.10, y0 = 0, y1 = 1.63, z0 = -4.24, z1 = 3.74,   -- (the Tiger's own 725 mm battle track: same chassis, so the chain matches the Tiger scene's)
					wheels = (function()
						local w = { { -3.56, 0.98, 0.6 }, { 3.32, 0.86, 0.5 } }
						for k = 0, 7 do table.insert(w, { -2.66 + k * 0.82, 0.655, 0.525 }) end
						return w
					end)() },
				-- (Panzer IV: wheel stations found by scanning the wheel mesh's side silhouette)
				PzIV = { trackMesh = "208920981", x = 1.62, width = 0.56, y0 = 0, y1 = 1.47, z0 = -3.82, z1 = 3.78,
					wheels = {
						{ -3.27, 0.97, 0.45 }, { 3.3, 0.82, 0.36 },
						{ -2.45, 0.4, 0.3 }, { -1.85, 0.4, 0.3 }, { -1.15, 0.4, 0.3 }, { -0.45, 0.4, 0.3 },
						{ 0.25, 0.4, 0.3 }, { 0.95, 0.4, 0.3 }, { 1.6, 0.4, 0.3 }, { 2.25, 0.4, 0.3 },
						{ -2.05, 1.26, 0.12 }, { -0.7, 1.26, 0.12 }, { 0.65, 1.26, 0.12 }, { 2.0, 1.26, 0.12 },
					} },
			}
			-- (Churchill: the track loop is one mesh for both sides, the road wheels two fused meshes with their
			--  coil springs - stations measured off the model by raycasting its silhouette)
			do
				local CH = { trackMesh = "7834985632", x = 1.415, width = 0.66, y0 = 0, y1 = 1.97, z0 = -4.27, z1 = 4.6,
					wheels = { { -3.62, 1.36, 0.56 }, { 3.98, 1.38, 0.55 }, { -2.99, 0.47, 0.2 }, { 3.57, 0.45, 0.2 } } }
				for _, z in { -2.24, -1.6, -0.96, -0.36, 0.26, 0.86, 1.48, 2.08, 2.72 } do table.insert(CH.wheels, { z, 0.33, 0.27 }) end
				FUSED.Crocodile = CH; FUSED.ChurchillVII = CH
				-- (the Comet's fused wheel/track meshes are replaced in its preview by built running gear: RunningGear)
			end
			local FZ = FUSED[id]
			if FZ then
				for _, p in m:GetDescendants() do
					if p:IsA("MeshPart") and FZ.trackMesh and p.MeshId:sub(-#FZ.trackMesh) == FZ.trackMesh then p.Transparency = 1 end
					-- (or: the track meshes are the long narrow ones at the track's own line, marked on the model)
					if FZ.trackMeshes and p:IsA("MeshPart") and p:GetAttribute("TrackMesh") then p.Transparency = 1 end
				end
				for _, sx in { -1, 1 } do
					sides[sx] = {}
					for _, w in FZ.wheels do
						local c = piv0:PointToObjectSpace(rootCF:PointToWorldSpace(Vector3.new(sx * FZ.x, w[2], w[1])))
						table.insert(sides[sx], { c, w[3], { Size = Vector3.new(FZ.width, w[3] * 2, w[3] * 2) } })
					end
					local bc = piv0:PointToObjectSpace(rootCF:PointToWorldSpace(Vector3.new(sx * FZ.x, (FZ.y0 + FZ.y1) / 2, (FZ.z0 + FZ.z1) / 2)))
					boxes[sx] = { bc, Vector3.new(FZ.width, FZ.y1 - FZ.y0, FZ.z1 - FZ.z0), true }
				end
			end
			local function hull(pts)
				table.sort(pts, function(p, q) return p.X < q.X or (p.X == q.X and p.Y < q.Y) end)
				local function cross(o, a2, b2) return (a2.X - o.X) * (b2.Y - o.Y) - (a2.Y - o.Y) * (b2.X - o.X) end
				local lo, up = {}, {}
				for _, p in pts do
					while #lo >= 2 and cross(lo[#lo - 1], lo[#lo], p) <= 0 do table.remove(lo) end
					table.insert(lo, p)
				end
				for i = #pts, 1, -1 do
					local p = pts[i]
					while #up >= 2 and cross(up[#up - 1], up[#up], p) <= 0 do table.remove(up) end
					table.insert(up, p)
				end
				table.remove(lo); table.remove(up)
				for _, p in up do table.insert(lo, p) end
				return lo
			end
			for sx, list in sides do
				local box = boxes[sx]
				local THK = box and math.clamp(box[2].X * 0.15, 0.11, 0.16) or 0.12
				-- side-on circles (z, y, r)
				local circ = {}
				local xs, wid = 0, 0
				-- only wheels inside the track's own run count (a stray gear or spare wheel elsewhere on the
				-- model must not drag the chain out past the hull)
				if box then
					local keep = {}
					for _, e in list do
						local dz = math.abs(e[1].Z - box[1].Z)
						if dz <= box[2].Z / 2 + 0.25 and e[1].Y < box[1].Y + box[2].Y / 2 + 0.4 then table.insert(keep, e) end
					end
					if #keep >= 2 then list = keep end
				end
				for _, e in list do
					table.insert(circ, { e[1].Z, e[1].Y, e[2] })
					xs += e[1].X
					local sz = e[3].Size
					wid = math.max(wid, math.min(sz.X, sz.Y, sz.Z))
				end
				local zmin, zmax = math.huge, -math.huge
				for _, c in circ do zmin = math.min(zmin, c[1] - c[3]); zmax = math.max(zmax, c[1] + c[3]) end
				-- (no separate wheels at all - they're baked into the hull mesh: leave the model's own track alone)
				if #circ == 0 then circ = {} ; box = nil end
				if box and (#circ < 2 or (zmax - zmin) < box[2].Z * 0.75) then
					-- (the wheels don't span the run: take the ends from the track box)
					local r = box[2].Y * 0.45
					table.insert(circ, { box[1].Z - box[2].Z / 2 + r, box[1].Y - box[2].Y / 2 + r, r })
					table.insert(circ, { box[1].Z + box[2].Z / 2 - r, box[1].Y - box[2].Y / 2 + r, r })
					table.insert(circ, { box[1].Z, box[1].Y - box[2].Y / 2 + r, r })
					if #list == 0 then xs = box[1].X; table.insert(list, true) end
				end
				if #circ >= 2 then
					local cx = (box and box[3]) and box[1].X or xs / #list
					if box and box[3] and NARROW[id] then cx += (cx < 0 and -1 or 1) * box[2].X * (1 - NARROW[id]) / 2 end
					local width = box and math.max(box[2].X * ((box[3]) and (NARROW[id] or 0.88) or 0.85), 0.45) or math.max(wid * 1.25, 0.5)
					-- the outline (points on every wheel's rim pushed out by half a link's thickness)
					local pts = {}
					for _, c in circ do
						for k = 0, 23 do
							local a3 = k / 24 * math.pi * 2
							table.insert(pts, Vector2.new(c[1] + math.cos(a3) * (c[3] + THK / 2), c[2] + math.sin(a3) * (c[3] + THK / 2)))
						end
					end
					if box and box[3] then
						local z0, z1 = box[1].Z - box[2].Z / 2 + THK / 2, box[1].Z + box[2].Z / 2 - THK / 2
						local y0, y1 = box[1].Y - box[2].Y / 2 + THK / 2, box[1].Y + box[2].Y / 2 - THK / 2
						for i, p in pts do pts[i] = Vector2.new(math.clamp(p.X, z0, z1), math.clamp(p.Y, y0, y1)) end
					end
					-- the run of the track: the bottom run is pulled taut under the wheels (the lower convex hull), but the
					-- top run lies slack ON the wheels - down from the sprocket onto the first road wheel, along their
					-- tops, up over the idler - bridging only the small gaps between neighbouring wheels
					local poly
					if not SAG[id] then
						-- (a tank with return rollers: the top run is carried straight along over them)
						if box and box[3] then
							local z0, z1 = box[1].Z - box[2].Z / 2 + THK / 2, box[1].Z + box[2].Z / 2 - THK / 2
							local y0, y1 = box[1].Y - box[2].Y / 2 + THK / 2, box[1].Y + box[2].Y / 2 - THK / 2
							for i, p in pts do pts[i] = Vector2.new(math.clamp(p.X, z0, z1), math.clamp(p.Y, y0, y1)) end
						end
						poly = hull(pts)
					else
						table.sort(pts, function(p, q) return p.X < q.X or (p.X == q.X and p.Y < q.Y) end)
						local function cross(o, a2, b2) return (a2.X - o.X) * (b2.Y - o.Y) - (a2.Y - o.Y) * (b2.X - o.X) end
						local lo = {}
						for _, p in pts do
							while #lo >= 2 and cross(lo[#lo - 1], lo[#lo], p) <= 0 do table.remove(lo) end
							table.insert(lo, p)
						end
						local zA, zB = lo[1].X, lo[#lo].X
						local rmax = 0
						for _, c in circ do rmax = math.max(rmax, c[3]) end
						local function env(z)
							local y = -math.huge
							for _, c in circ do
								local R = c[3] + THK / 2
								local dz = z - c[1]
								if math.abs(dz) <= R then y = math.max(y, c[2] + math.sqrt(R * R - dz * dz)) end
							end
							return y
						end
						local N = math.max(20, math.floor((zB - zA) / 0.06))
						local zs, ys = {}, {}
						for k = 0, N do local z = zA + (zB - zA) * k / N; zs[k] = z; ys[k] = env(z) end
						-- bridge the dips between neighbouring wheels (a gap narrower than about a wheel)
						-- (a taut string over the wheel tops: straight spans between pegs no further apart than a wheel and a
						-- half, so it drops off the sprocket onto the first wheel and rests on the rest)
						local D = math.max(2, math.floor(rmax * 2.6 / ((zB - zA) / N)))
						local up = {}
						for k = 0, N do up[k] = ys[k] end
						for i = 0, N do
							if ys[i] > -math.huge then
								for j = i + 2, math.min(N, i + D) do
									if ys[j] > -math.huge then
										for k = i + 1, j - 1 do
											local v = ys[i] + (ys[j] - ys[i]) * (k - i) / (j - i)
											if v > up[k] then up[k] = v end
										end
									end
								end
							end
						end
						poly = {}
						for _, p in lo do table.insert(poly, p) end
						for k = N - 1, 1, -1 do
							if up[k] > -math.huge then table.insert(poly, Vector2.new(zs[k], up[k])) end
						end
						if box and box[3] then
							local z0, z1 = box[1].Z - box[2].Z / 2 + THK / 2, box[1].Z + box[2].Z / 2 - THK / 2
							local y0, y1 = box[1].Y - box[2].Y / 2 + THK / 2, box[1].Y + box[2].Y / 2 - THK / 2
							for i, p in poly do poly[i] = Vector2.new(math.clamp(p.X, z0, z1), math.clamp(p.Y, y0, y1)) end
						end
						-- drop points that ended up on top of each other
						local clean = {}
						for _, p in poly do if #clean == 0 or (p - clean[#clean]).Magnitude > 1e-3 then table.insert(clean, p) end end
						if (clean[#clean] - clean[1]).Magnitude < 1e-3 then table.remove(clean) end
						poly = clean
					end
					-- direction: the bottom run must move toward +Z (rearward) as the path parameter grows
					local lowI, lowY = 1, math.huge
					for i, p in poly do if p.Y < lowY then lowY, lowI = p.Y, i end end
					local nxt = poly[lowI % #poly + 1]
					if nxt.X < poly[lowI].X then
						local rev = {}
						for i = #poly, 1, -1 do table.insert(rev, poly[i]) end
						poly = rev
					end
					local cum, P = { 0 }, 0
					for i = 1, #poly do
						local p, q = poly[i], poly[i % #poly + 1]
						P += (q - p).Magnitude
						cum[i + 1] = P
					end
					if P > 2 then
						local pitch = math.clamp(width * 0.2, 0.12, 0.19)
						-- (a far-off tank gets links three times the length: at that range nobody counts them, and a
						--  full-pitch track is ~400 moving parts a side)
						if opts and opts.Lite then pitch *= 3 end
						local n = math.floor(P / pitch)
						pitch = P / n
						local col = Color3.fromRGB(58, 54, 48)
						local links = {}
						for i = 1, n do
							local l = Instance.new("Part"); l.Name = "Link"; l.Anchored = true; l.CanCollide = false; l.CanQuery = false; l.CanTouch = false
							l.Size = Vector3.new(width, THK, pitch * 0.86)
							l.Size = Vector3.new(width, THK, pitch * 0.94)
							l.Material = Enum.Material.Metal
							l.Color = Color3.fromRGB(52, 49, 45):Lerp(Color3.fromRGB(88, 78, 64), (i % 3 == 0) and 0.3 or 0.08)
							l.TopSurface = Enum.SurfaceType.Smooth; l.BottomSurface = Enum.SurfaceType.Smooth
							l.CastShadow = false
							l.Parent = m
							-- a cleat across each link
							local g = Instance.new("Part"); g.Name = "Link"; g.Anchored = true; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
							g.Size = Vector3.new(width * 0.92, THK * 0.7, pitch * 0.22); g.Material = Enum.Material.Metal
							g.Color = Color3.fromRGB(34, 32, 30); g.CastShadow = false; g.Parent = m
							table.insert(links, { l, g })
						end
						table.insert(T.Chains, { X = cx, Poly = poly, Cum = cum, P = P, N = n, Pitch = pitch, Links = links, Thk = THK })
						local sideTex
						local hid = {}
						-- hide the model's own track on this side: long, narrow, low parts lying in the run
						for _, p in m:GetDescendants() do
							if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "Link" and not p:GetAttribute("KeepVisible") then
								local isW = false
								for _, w in T.Wheels do if w[1] == p then isW = true end end
								if not isW then
									local c = piv0:PointToObjectSpace(p.Position)
									local R = piv0:ToObjectSpace(p.CFrame).Rotation
									local sz = p.Size
									local ex = math.abs(R.RightVector.X) * sz.X + math.abs(R.UpVector.X) * sz.Y + math.abs(R.LookVector.X) * sz.Z
									local ez = math.abs(R.RightVector.Z) * sz.X + math.abs(R.UpVector.Z) * sz.Y + math.abs(R.LookVector.Z) * sz.Z
									local ey = math.abs(R.RightVector.Y) * sz.X + math.abs(R.UpVector.Y) * sz.Y + math.abs(R.LookVector.Y) * sz.Z
									if math.abs(c.X - cx) < width and ex < width * 1.8 and ez > P * 0.3 and c.Y - ey / 2 < lowY + 0.5 then
										p.Transparency = 1
										table.insert(hid, { c.X - ex / 2, c.X + ex / 2 })
										if p:IsA("MeshPart") and not sideTex then
											local sa = p:FindFirstChildOfClass("SurfaceAppearance")
											local id = (p:GetAttribute("Tex")) or (p.TextureID ~= "" and p.TextureID) or nil
											if id and (id ~= mainTex or p.Name:lower():find("track")) then sideTex = id end
										end
									end
								end
							end
						end
						-- (the tank's own track image tiles along the run: its columns are the shoe seen from outside,
						-- its rows repeat every few links. Each link shows its own slice of it, so the pattern rides round
						-- with the links. A tank whose track shares the hull atlas gets a stock steel track image.)
						-- fit the chain to the model's own track: same centre line and width as the mesh it replaces
						-- (so it sits under the fenders instead of sticking out past the hull side)
						if #hid > 0 and not (box and box[3]) then
							local x0, x1 = math.huge, -math.huge
							for _, h in hid do x0 = math.min(x0, h[1]); x1 = math.max(x1, h[2]) end
							local nw = (x1 - x0) * 0.94
							if nw > 0.3 and nw < width * 3 then
								width = nw
								T.Chains[#T.Chains].X = (x0 + x1) / 2
								for _, l in links do
									l[1].Size = Vector3.new(width, l[1].Size.Y, l[1].Size.Z)
								end
							end
						end
						local tex = sideTex or "rbxassetid://9338531259"
						local per = 4
						-- (a far-off tank's links go without the tread picture: two textures a link, a thousand links a tank)
						local faces = (opts and opts.Lite) and {} or { Enum.NormalId.Top, Enum.NormalId.Bottom }
						for k, l in links do
							for _, face in faces do
								local t = Instance.new("Texture"); t.Texture = tex; t.Face = face
								t.StudsPerTileU = width; t.StudsPerTileV = pitch * per
								t.OffsetStudsV = ((k - 1) % per) * pitch
								t.Color3 = Color3.fromRGB(150, 145, 138)
								t.Parent = l[1]
							end
							l[1].Color = Color3.fromRGB(42, 40, 37)
							l[2].Size = Vector3.new(width * 0.94, THK * 0.6, pitch * 0.3)
							l[2].Color = Color3.fromRGB(40, 38, 35)
						end
					end
				end
			end
		end
		-- a point and direction a distance s round a chain's path (side-on z, y)
		local function along(ch, s, hint)
			s = s % ch.P
			local i = hint or 1
			local cum = ch.Cum
			local n = #ch.Poly
			local guard = 0
			while not (cum[i] <= s and s < cum[i + 1]) and guard < n + 2 do
				i = i % n + 1
				guard += 1
			end
			local p, q = ch.Poly[i], ch.Poly[i % n + 1]
			local seg = cum[i + 1] - cum[i]
			local f = seg > 0 and (s - cum[i]) / seg or 0
			return p:Lerp(q, f), (q - p).Unit, i
		end
		T.Roll = 0
		local lastP
		T.Shake = 0
		local function frames(r)
			local piv = T.Base * CFrame.new(0, T.Lift, 0)
			local L, p0, p1 = r == T.Turret and T.Lim, -0.09, 0.32
			if L then
				if L[1] then r.Yaw = math.clamp(r.Yaw, -math.rad(L[2]), math.rad(L[1])) end
				p0, p1 = -math.rad(L[3]), math.rad(L[4])
			end
			local tp = piv * r.Pivot * CFrame.Angles(0, r.Yaw, 0)
			local gp = r.GunRel and (tp * r.GunRel * CFrame.Angles(math.clamp(r.Pitch, p0, p1), 0, 0)) or nil
			return tp, gp
		end
		function T.place(cf2)
			T.Base = cf2 or T.Base
			local base = T.Base
			-- recoil / a hit: ONE firm rock back on the suspension that eases out - never a buzzing jitter
			-- (owner: "the tank shaking so much from recoil"). Shake decays 1 -> 0; s is an ease-out of it.
			-- a NEW kick (Shake jumped up) starts the knockback clock; the hull snaps back on its springs, rocks
			-- forward once, and is still again in about a second
			if (T.Shake or 0) > (T.__lastShake or 0) + 0.05 then T.__kickT = os.clock(); T.__kickA = math.min(T.Shake, 1.2) end
			T.__lastShake = T.Shake or 0
			if T.__kickT then
				local t = (os.clock() - T.__kickT) * ((S.speed and S.speed()) or 1)
				if t < 1.1 then
					local e = t < 0.05 and (t / 0.05) or (math.exp(-5.5 * (t - 0.05)) * math.cos(8.5 * (t - 0.05)))
					local k = (T.__kickA or 1) * e
					base = base * CFrame.new(0, 0, k * 0.3) * A3(k * 3.2, 0, 0)
				else T.__kickT = nil end
			end
			local saveBase = T.Base
			-- (PERFORMANCE: a tank standing still with its turret still - most of every film's tanks, most of the time -
			--  isn't moved again: a detailed hull is thousands of parts, and re-placing every one each frame for
			--  nothing was the heaviest thing in the busy films)
			do
				local sig = { base, T.Roll, T.TurretGone or false }
				for _, r in T.Rigs do table.insert(sig, r.Yaw or 0); table.insert(sig, r.Pitch or 0) end
				local same = T.__sig ~= nil and #T.__sig == #sig and (not lastP or (saveBase.Position - lastP).Magnitude < 1e-5)
				if same then for i = 1, #sig do if T.__sig[i] ~= sig[i] then same = false break end end end
				T.__sig = sig
				if same and not T.__kickT then return end
			end
			T.Base = base
			local piv = base * CFrame.new(0, T.Lift, 0)
			local list, cfs = {}, {}
			for _, e in T.Hull do table.insert(list, e[1]); table.insert(cfs, piv * e[2]) end
			-- roll: how far it has moved along its own nose since last time
			if lastP then T.Roll += (saveBase.Position - lastP):Dot(saveBase.LookVector) end
			lastP = saveBase.Position
			for _, w in T.Wheels do table.insert(list, w[1]); table.insert(cfs, piv * w[2] * CFrame.Angles(-T.Roll / w[4], 0, 0) * w[3]) end
			for _, ch in T.Chains do
				local hint = 1
				for k, l in ch.Links do
					local pa, d0, i2 = along(ch, (k - 1) * ch.Pitch + T.Roll, hint)
					hint = i2
					-- (a rigid link between two pins on the path: along the chord, so it never folds at a bend)
					local pb = along(ch, k * ch.Pitch + T.Roll, i2)
					local pt, d = (pa + pb) / 2, pb - pa
					if d.Magnitude < 1e-4 then pt, d = pa, d0 else d = d.Unit end
					-- (the link's long axis along the path, its face pointing outward from the loop)
					local look = Vector3.new(0, d.Y, d.X)
					local outward = Vector3.new(0, -d.X, d.Y)
					local cf = CFrame.lookAt(Vector3.new(ch.X, pt.Y, pt.X), Vector3.new(ch.X, pt.Y, pt.X) + look, outward)
					table.insert(list, l[1]); table.insert(cfs, piv * cf)
					table.insert(list, l[2]); table.insert(cfs, piv * cf * CFrame.new(0, ch.Thk * 0.62, 0))
				end
			end
			for _, r in T.Rigs do
				if r == T.Turret and T.TurretGone then continue end
				local tp, gp = frames(r)
				for _, e in r.Parts do table.insert(list, e[1]); table.insert(cfs, tp * e[2]) end
				for _, e in r.GunParts do table.insert(list, e[1]); table.insert(cfs, gp * e[2]) end
			end
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			T.Base = saveBase
		end
		-- muzzle (world) and the bore direction
		function T.muzzle(r)
			r = r or T.Turret
			if not r then
				local p = T.Base * CFrame.new(0, size.Y * 0.7, -size.Z / 2)
				return p.Position, T.Base.LookVector
			end
			local tp, gp = frames(r)
			local f = (r.Muzzle.Gun and gp) or tp
			local tip = f * r.Muzzle.Pos
			local from = (r.Muzzle.Gun and gp.Position) or tp.Position
			local d = tip - from
			if not r.Muzzle.Gun then d = Vector3.new(d.X, 0, d.Z) end
			return tip, (d.Magnitude > 0.01 and d.Unit or T.Base.LookVector)
		end
		-- the yaw that points a rig's barrel at a world point
		function T.aimYaw(r, pt)
			r = r or T.Turret
			if not r then return 0 end
			local piv = T.Base * CFrame.new(0, T.Lift, 0) * r.Pivot
			local l = piv:PointToObjectSpace(pt)
			local m0 = r.Muzzle.Pos
			local a0 = math.atan2(-m0.X, -m0.Z)          -- (the barrel's own rest angle: the rear turret faces back)
			local y, L = math.atan2(-l.X, -l.Z) - a0, r == T.Turret and T.Lim
			if L and L[1] then y = math.clamp((y + math.pi) % (2 * math.pi) - math.pi, -math.rad(L[2]), math.rad(L[1])) end
			return y
		end
		function T.aimPitch(r, pt)
			if not (r and r.GunRel) then return 0 end
			local tp = frames(r)
			local l = (tp * r.GunRel):PointToObjectSpace(pt)
			return math.atan2(l.Y, math.sqrt(l.X * l.X + l.Z * l.Z))
		end
		-- turn a rig toward a yaw at a rate (call each frame)
		function T.turn(r, want, rate, dt)
			local d = (want - r.Yaw + math.pi) % (2 * math.pi) - math.pi
			r.Yaw += math.clamp(d, -rate * dt, rate * dt)
			return math.abs(d) < 0.03
		end
		T.place(cf)
		return T
	end
	-- ---- your character as an actor, posed through its joints, placed by its feet ----
	function S.actor(cf, height, template)
		local char = template or ctx.Character
		if not char then return nil end
		local was = char.Archivable
		char.Archivable = true
		local m = char:Clone()
		char.Archivable = was
		if not m then return nil end
		for _, d in m:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("Tool") or d:IsA("ForceField") then d:Destroy()
			elseif d:IsA("BasePart") then d.LocalTransparencyModifier = 0; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false; d.Anchored = false; d.Massless = true
			elseif d:IsA("Decal") then d.LocalTransparencyModifier = 0 end
		end
		local hum = m:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.EvaluateStateMachine = false; hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			local an = hum:FindFirstChildOfClass("Animator"); if an then an:Destroy() end
		end
		local hrp = m:FindFirstChild("HumanoidRootPart")
		if not hrp then m:Destroy() return nil end
		hrp.Anchored = true
		if height then
			local _, sz = m:GetBoundingBox()
			if sz.Y > 0.5 then pcall(function() m:ScaleTo(m:GetScale() * height / sz.Y) end) end
		end
		local lowest = math.huge
		for _, p in m:GetDescendants() do if p:IsA("BasePart") and p ~= hrp then lowest = math.min(lowest, p.Position.Y - p.Size.Y / 2) end end
		local hip = (lowest < math.huge) and (hrp.Position.Y - lowest) or 2
		hrp.CFrame = cf * CFrame.new(0, hip, 0)
		m.Parent = folder
		local function j(part, name) local p = m:FindFirstChild(part); return p and p:FindFirstChild(name) end
		local A = { Model = m, Root = hrp, Hip = hip, J = {
			Root = j("LowerTorso", "Root"), Waist = j("UpperTorso", "Waist"), Neck = j("Head", "Neck"),
			RS = j("RightUpperArm", "RightShoulder"), LS = j("LeftUpperArm", "LeftShoulder"),
			RE = j("RightLowerArm", "RightElbow"), LE = j("LeftLowerArm", "LeftElbow"),
			RW = j("RightHand", "RightWrist"), LW = j("LeftHand", "LeftWrist"),
			RH = j("RightUpperLeg", "RightHip"), LH = j("LeftUpperLeg", "LeftHip"),
			RK = j("RightLowerLeg", "RightKnee"), LK = j("LeftLowerLeg", "LeftKnee") } }
		function A.pose(t) for k, v in t do if A.J[k] then A.J[k].Transform = v end end end
		function A.place(feet) hrp.CFrame = feet * CFrame.new(0, hip, 0) end
		return A
	end

	-- =================================================== set dressing ===================================================
	function S.W(name, size, cf, col, mat)
		local p = Instance.new("WedgePart"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Parent = folder
		return p
	end
	function S.cone(name, d, h, cf, col, mat)
		local p = S.P(name, Vector3.new(d, h, d), cf, col, mat or Enum.Material.Grass)
		local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.FileMesh; m.MeshId = "rbxassetid://1033714"
		m.Scale = Vector3.new(d / 2, h, d / 2); m.Parent = p
		return p
	end
	-- a fir: a trunk and tiers of needles (snow on each tier in winter)
	-- PROPS: detailed models kept in Squads.CutsceneProps (each pivoted at its base, height in attribute H),
	-- cloned in, scaled to the height asked for and stood on the ground
	local PROPS = SQ:FindFirstChild("CutsceneProps")
	function S.prop(name, cf, height)
		local t = PROPS and PROPS:FindFirstChild(name)
		if not t then return nil end
		local c = t:Clone()
		if height and t:GetAttribute("H") and c:IsA("Model") then c:ScaleTo(c:GetScale() * height / t:GetAttribute("H")) end   -- (relative: some library models are stored pre-scaled)
		if c:IsA("Model") then c:PivotTo(cf) else c.CFrame = cf end
		for _, d in c:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false end end
		-- (the wheat cards' picture is drawn at full brightness and glowed a flat plastic yellow in low sun:
		--  toned down to ripe straw)
		if name == "WheatTile" then
			for _, d in c:GetDescendants() do if d:IsA("Decal") then d.Color3 = Color3.fromRGB(206, 190, 150) end end
			-- (a tile is 90 stalk cards: past ~35 studs from the set's centre every other card goes, past ~90
			--  three in four - from there the field still reads as stalks, at a fraction of the cost)
			local d = (cf.Position - SET_O).Magnitude
			local keep = d > 90 and 5 or (d > 50 and 3 or (d > 22 and 2 or 1))
			if keep > 1 then
				local k = 0
				for _, p in c:GetDescendants() do
					if p:IsA("BasePart") and p.Parent then k += 1; if k % keep ~= 0 then p:Destroy() end end
				end
			end
		end
		c.Parent = folder
		if isFoliage(name) then
			local parts = {}
			for _, d in c:GetDescendants() do if d:IsA("BasePart") then table.insert(parts, d) end end
			if c:IsA("BasePart") then table.insert(parts, c) end
			if name == "WheatTile" then
				-- (wheat card by card: only the stalks a tank stands in, or that hide it from a low lens, part)
				for _, p in parts do table.insert(S.foliage, { m = p, parts = { p }, a = 0, want = false, low = true }) end
			else
				table.insert(S.foliage, { m = c, parts = parts, a = 0, want = false, low = (name:find("^Grass") or name:find("^Fern") or name:find("^Plant")) ~= nil })
			end
		end
		return c
	end
	-- a spruce/pine (a real tree model; a snowy one gets snow lying on its lower boughs)
	function S.pine(pos, h, rng, snow)
		local m = S.prop("Pine" .. rng:NextInteger(1, 12), CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), h)
		if not m then return end
		if snow then
			for k = 1, 4 do
				local y = h * (0.25 + k * 0.14)
				local d = h * (0.32 - k * 0.055)
				local s = S.ball("SnowLoad", Vector3.new(d, h * 0.035, d), CFrame.new(pos + Vector3.new(0, y, 0)), Color3.fromRGB(236, 240, 248), Enum.Material.Snow)
				s.Transparency = 0.25
			end
		end
	end
	-- a broadleaf tree (a real tree model)
	function S.leafTree(pos, h, rng, col)
		S.prop("LeafTree", CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0) * CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), 0, math.rad(rng:NextNumber(-3, 3))), h * 1.25)
	end
	-- a bare winter birch
	function S.birch(pos, h, rng)
		S.P("Birch", Vector3.new(0.55, h, 0.55), CFrame.new(pos + Vector3.new(0, h / 2, 0)) * A3(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4)), Color3.fromRGB(226, 220, 210), Enum.Material.Wood)
		for _ = 1, 4 do S.P("Bark", Vector3.new(0.58, 0.22, 0.58), CFrame.new(pos + Vector3.new(0, h * rng:NextNumber(0.1, 0.8), 0)), Color3.fromRGB(44, 40, 38), Enum.Material.Wood) end
		for b = 1, 6 do
			local bl = rng:NextNumber(2.5, 5)
			S.P("Branch", Vector3.new(0.16, bl, 0.16), CFrame.new(pos + Vector3.new(0, h * rng:NextNumber(0.55, 0.95), 0)) * A3(0, b * 60 + rng:NextNumber(-20, 20), 0) * A3(rng:NextNumber(25, 50), 0, 0) * CFrame.new(0, bl / 2, 0), Color3.fromRGB(70, 62, 58), Enum.Material.Wood)
		end
		-- (fine twigs at the top: thin dark sprigs, not a blob)
		for b = 1, 8 do
			local bl = rng:NextNumber(1.2, 2.4)
			S.P("Twig", Vector3.new(0.07, bl, 0.07), CFrame.new(pos + Vector3.new(0, h * rng:NextNumber(0.75, 1.0), 0)) * A3(0, b * 45 + rng:NextNumber(-20, 20), 0) * A3(rng:NextNumber(20, 45), 0, 0) * CFrame.new(0, bl / 2, 0), Color3.fromRGB(64, 56, 52), Enum.Material.Wood)
		end
	end
	-- telegraph poles from a to b, with sagging wires
	function S.poles(a, b, n, rng)
		local dir = b - a
		local side = dir.Unit:Cross(Vector3.yAxis)
		local wood = Color3.fromRGB(72, 60, 50)
		local tops = {}
		for i = 0, n do
			local p = a + dir * (i / n)
			S.P("Pole", Vector3.new(0.45, 9, 0.45), CFrame.new(p + Vector3.new(0, 4.5, 0)) * A3(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)), wood, Enum.Material.Wood)
			S.P("Arm", Vector3.new(0.25, 0.25, 2.8), CFrame.lookAt(p + Vector3.new(0, 8.4, 0), p + Vector3.new(0, 8.4, 0) + side), wood, Enum.Material.Wood)
			for _, sx in { -1, 1 } do S.P("Insulator", Vector3.new(0.18, 0.3, 0.18), CFrame.new(p + Vector3.new(0, 8.65, 0) + side * sx * 1.1), Color3.fromRGB(220, 220, 214), Enum.Material.Glass) end
			table.insert(tops, p + Vector3.new(0, 8.75, 0))
		end
		for i = 1, #tops - 1 do
			for _, sx in { -1, 1 } do
				local p0, p1 = tops[i] + side * sx * 1.1, tops[i + 1] + side * sx * 1.1
				local function at(t) return p0:Lerp(p1, t) - Vector3.new(0, math.sin(t * math.pi) * 1.1, 0) end
				for k = 0, 5 do
					local q0, q1 = at(k / 6), at((k + 1) / 6)
					S.P("Wire", Vector3.new(0.05, 0.05, (q1 - q0).Magnitude), CFrame.lookAt((q0 + q1) / 2, q1), Color3.fromRGB(28, 28, 28), Enum.Material.Metal)
				end
			end
		end
	end
	-- a rough wooden fence from a to b (some of it knocked down)
	function S.fence(a, b, rng, broken)
		local dir = b - a
		local n = math.max(1, math.floor(dir.Magnitude / 3.2))
		local wood = Color3.fromRGB(92, 76, 60)
		for i = 0, n do
			local p = a + dir * (i / n)
			if not (broken and rng:NextNumber() < 0.15) then
				S.P("Post", Vector3.new(0.3, 2.4, 0.3), CFrame.new(p + Vector3.new(0, 1.2, 0)) * A3(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)), wood, Enum.Material.WoodPlanks)
			end
		end
		for i = 0, n - 1 do
			for _, y in { 0.8, 1.8 } do
				if not (broken and rng:NextNumber() < 0.25) then
					local p0, p1 = a + dir * (i / n), a + dir * ((i + 1) / n)
					S.P("Rail", Vector3.new(0.14, 0.32, (p1 - p0).Magnitude + 0.3), CFrame.lookAt((p0 + p1) / 2 + Vector3.new(0, y, 0), p1 + Vector3.new(0, y, 0)) * A3(0, 0, rng:NextNumber(-4, 4)), wood:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.25)), Enum.Material.WoodPlanks)
				end
			end
		end
	end
	-- a cottage / farmhouse: walls, framed windows, a door, a gabled roof and a chimney (or burnt out)
	function S.house(cf, w, d, h, rng, o)
		o = o or {}
		local wallC = o.Wall or Color3.fromRGB(196, 186, 166)
		local mat = o.Mat or Enum.Material.Concrete
		local roofC = o.Roof or Color3.fromRGB(92, 70, 58)
		local frameC = o.Frame or Color3.fromRGB(110, 92, 72)
		local t = 0.6
		for _, sz in { -1, 1 } do S.P("Wall", Vector3.new(w, h, t), cf * CFrame.new(0, h / 2, sz * d / 2), wallC, mat) end
		for _, sx in { -1, 1 } do S.P("Wall", Vector3.new(t, h, d), cf * CFrame.new(sx * w / 2, h / 2, 0), wallC:Lerp(Color3.new(0, 0, 0), 0.08), mat) end
		S.P("Plinth", Vector3.new(w + 0.3, 0.7, d + 0.3), cf * CFrame.new(0, 0.35, 0), wallC:Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Slate)
		local nw = math.max(1, math.floor(w / 4))
		for _, sz in { -1, 1 } do
			for i = 1, nw do
				local x = -w / 2 + w * (i - 0.5) / nw
				if sz == -1 and i == math.ceil(nw / 2) then
					S.P("Door", Vector3.new(1.5, 2.7, t + 0.12), cf * CFrame.new(x, 1.35, sz * d / 2), Color3.fromRGB(70, 52, 40), Enum.Material.WoodPlanks)
				else
					local wy = h * 0.55
					S.P("Pane", Vector3.new(1.3, 1.5, t + 0.08), cf * CFrame.new(x, wy, sz * d / 2), o.Lit and Color3.fromRGB(255, 170, 90) or Color3.fromRGB(24, 26, 28), o.Lit and Enum.Material.Neon or Enum.Material.Glass)
					S.P("Frame", Vector3.new(1.7, 0.2, t + 0.2), cf * CFrame.new(x, wy + 0.85, sz * d / 2), frameC, Enum.Material.WoodPlanks)
					S.P("Sill", Vector3.new(1.8, 0.2, t + 0.35), cf * CFrame.new(x, wy - 0.85, sz * d / 2), frameC, Enum.Material.WoodPlanks)
					S.P("Mullion", Vector3.new(0.12, 1.5, t + 0.14), cf * CFrame.new(x, wy, sz * d / 2), frameC, Enum.Material.WoodPlanks)
					for _, sx in { -1, 1 } do S.P("Shutter", Vector3.new(0.7, 1.6, 0.12), cf * CFrame.new(x + sx * 1.15, wy, sz * (d / 2 + t / 2 + 0.06)), frameC:Lerp(Color3.fromRGB(60, 80, 70), 0.4), Enum.Material.WoodPlanks) end
				end
			end
		end
		local rh = h * 0.6
		local ov = 0.7
		if o.Ruined then
			-- burnt out: the roof gone, charred rafters across the top, soot up the walls
			for i = 1, 4 do
				S.P("Rafter", Vector3.new(0.4, 0.4, d + 0.8), cf * CFrame.new(-w / 2 + w * i / 5, h + rng:NextNumber(-0.4, 1.4), 0) * A3(rng:NextNumber(-25, 25), 0, rng:NextNumber(-10, 10)), Color3.fromRGB(32, 26, 22), Enum.Material.Wood)
			end
			for _, sz in { -1, 1 } do S.P("Soot", Vector3.new(w * 0.7, h * 0.4, 0.1), cf * CFrame.new(rng:NextNumber(-1, 1), h * 0.8, sz * (d / 2 + t / 2 + 0.02)), Color3.fromRGB(36, 32, 30), Enum.Material.Concrete) end
		else
			for _, sz in { -1, 1 } do
				local rcf = cf * CFrame.new(0, h + rh / 2, sz * (d / 4 + ov / 2)) * CFrame.Angles(0, sz == -1 and 0 or math.pi, 0)
				S.W("Roof", Vector3.new(w + ov * 2, rh, d / 2 + ov), rcf, roofC, o.RoofMat or Enum.Material.Slate)
				if o.Snow then S.W("RoofSnow", Vector3.new(w + ov * 2 + 0.1, rh * 0.98, d / 2 + ov + 0.05), rcf * CFrame.new(0, 0.18, 0.05), Color3.fromRGB(232, 238, 246), Enum.Material.Snow) end
				for _, sx in { -1, 1 } do S.W("Gable", Vector3.new(t, rh, d / 2), cf * CFrame.new(sx * w / 2, h + rh / 2, sz * d / 4) * CFrame.Angles(0, sz == -1 and 0 or math.pi, 0), wallC, mat) end
			end
			S.P("Chimney", Vector3.new(1, rh + 1.6, 1), cf * CFrame.new(w * 0.25, h + rh * 0.55, d * 0.12), Color3.fromRGB(122, 98, 86), Enum.Material.Slate)
			if o.Smoke then
				local top = (cf * CFrame.new(w * 0.25, h + rh * 1.15 + 0.6, d * 0.12)).Position
				local e = S.smoke(top, 0, 1.2, Color3.fromRGB(120, 116, 112), 3, 6, Vector3.yAxis, 10); e.Rate = 3; e.Enabled = true
			end
		end
	end
	-- a heap of rubble: a mound, broken bricks and blocks, a beam or two sticking out
	function S.rubble(pos, r, rng, col)
		col = col or Color3.fromRGB(128, 112, 100)
		S.ball("Heap", Vector3.new(r * 2.2, r * 0.8, r * 1.8), CFrame.new(pos) * A3(0, rng:NextNumber(0, 180), 0), col:Lerp(Color3.fromRGB(80, 74, 68), 0.3), Enum.Material.Slate)
		for _ = 1, math.floor(r * 7) do
			local s2 = rng:NextNumber(0.25, 0.9)
			local p = pos + Vector3.new(rng:NextNumber(-r, r) * 1.1, rng:NextNumber(0, r * 0.35), rng:NextNumber(-r, r))
			local brick = rng:NextNumber() < 0.18
			local c = brick and Color3.fromRGB(120, 70, 54):Lerp(col, rng:NextNumber(0, 0.5)) or col:Lerp(Color3.fromRGB(150, 146, 138), rng:NextNumber(0, 0.5)):Lerp(Color3.fromRGB(70, 66, 62), rng:NextNumber(0, 0.3))
			local cf2 = CFrame.new(p) * A3(rng:NextNumber(-40, 40), rng:NextNumber(0, 180), rng:NextNumber(-40, 40))
			if brick then S.P("Brick", Vector3.new(s2 * 0.9, s2 * 0.32, s2 * 0.45), cf2, c, Enum.Material.Brick)
			elseif rng:NextNumber() < 0.5 then S.W("Chunk", Vector3.new(s2 * 1.6, s2 * rng:NextNumber(0.4, 0.9), s2 * rng:NextNumber(0.8, 1.6)), cf2, c, Enum.Material.Concrete)
			else S.P("Chunk", Vector3.new(s2 * rng:NextNumber(1, 2), s2 * rng:NextNumber(0.25, 0.6), s2 * rng:NextNumber(0.8, 1.5)), cf2, c, Enum.Material.Concrete) end
		end
		if rng:NextNumber() < 0.7 then
			local bl = rng:NextNumber(3, 6)
			S.P("Beam", Vector3.new(0.45, 0.45, bl), CFrame.new(pos + Vector3.new(0, r * 0.3, 0)) * A3(rng:NextNumber(15, 45), rng:NextNumber(0, 180), 0), Color3.fromRGB(46, 36, 30), Enum.Material.Wood)
		end
	end
	-- a solid triangle a-b-c (two wedges), its upper face exactly on the triangle, th thick below it
	function S.tri(a, b, c, col, mat, th)
		th = th or 0.5
		local ab, ac, bc = b - a, c - a, c - b
		local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
		if abd > acd and abd > bcd then c, a = a, c
		elseif acd > bcd and acd > abd then a, b = b, a end
		ab, ac, bc = b - a, c - a, c - b
		local right = ac:Cross(ab)
		if right.Magnitude < 1e-6 then return end
		right = right.Unit
		local up = bc:Cross(right).Unit
		local back = bc.Unit
		local height = math.abs(ab:Dot(up))
		local n = right.Y >= 0 and right or -right
		local sink = -n * th / 2
		local function W(size, cf)
			local w = Instance.new("WedgePart"); w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false
			w.Material = mat or Enum.Material.Grass; w.Color = col; w.CastShadow = false
			w.TopSurface = Enum.SurfaceType.Smooth; w.BottomSurface = Enum.SurfaceType.Smooth
			w.Size = size; w.CFrame = cf; w.Parent = folder
		end
		W(Vector3.new(th, height, math.abs(ab:Dot(back))), CFrame.fromMatrix((a + b) / 2 + sink, right, up, back))
		W(Vector3.new(th, height, math.abs(ac:Dot(back))), CFrame.fromMatrix((a + c) / 2 + sink, -right, up, -back))
	end
	function S.brewUp(K, gyFn, rng2)
		rng2 = rng2 or Random.new()
		local p = K.Base.Position + Vector3.new(0, 2, 0)
		local ring = (K.Turret and (K.Base * CFrame.new(0, K.Lift, 0) * K.Turret.Pivot).Position) or p
		S.bigBlast(ring, 1.6, Color3.fromRGB(110, 96, 74))
		S.flash(ring + Vector3.new(0, 2, 0), 16, Color3.fromRGB(255, 200, 130), 0.25)
		S.sound(SND.Expl2, ring, 1.0, 0.85, false, 600)
		S.sound(SND.Expl, ring, 0.7, 1.05, false, 600)
		S.sound(SND.Tail, ring, 0.7, 1.0, false, 900)
		S.shake = math.max(S.shake, 0.7)
		-- (burnt: soot-black and dead matt - no metal sheen picking up the blue sky)
		for _, part in K.Model:GetDescendants() do
			if part:IsA("BasePart") and part.Name ~= "Link" then
				part.Color = part.Color:Lerp(Color3.fromRGB(26, 24, 22), 0.72); part.Reflectance = 0
				if part.Material == Enum.Material.Metal or part.Material == Enum.Material.DiamondPlate or part.Material == Enum.Material.SmoothPlastic then part.Material = Enum.Material.Slate end
			elseif part:IsA("SurfaceAppearance") then
				pcall(function() part.Color = Color3.fromRGB(70, 64, 58) end)
			end
		end
		-- the cook-off: a roaring jet of flame straight up out of the turret ring, rounds popping inside
		local jet = S.emitter(CFrame.lookAt(ring, ring + Vector3.yAxis), {
			Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 244, 200), Color3.fromRGB(255, 110, 30)),
			Size = S.NS(0, 2.4, 0.5, 3.2, 1, 0.6), Transparency = S.NS(0, 0, 1, 0.8), Lifetime = NumberRange.new(0.5, 0.9),
			Speed = NumberRange.new(26, 40), SpreadAngle = Vector2.new(9, 9), EmissionDirection = Enum.NormalId.Front,
			LightEmission = 1, LightInfluence = 0, Brightness = 2.5, Rate = 90, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
		})
		jet.Enabled = true
		SCN.delay(1.6, function() if jet.Parent then jet.Rate = 30; jet.Speed = NumberRange.new(10, 16) end end)
		SCN.delay(3.5, function() if jet.Parent then jet.Rate = 12 end end)
		local pops = 0
		S.every(function(dt)
			if pops > 10 or not K.Model.Parent then return end
			if math.random() < dt * 4 then
				pops += 1
				local q = ring + Vector3.new(math.random(-10, 10) / 10, 0.5, math.random(-10, 10) / 10)
				S.flash(q, 3, Color3.fromRGB(255, 210, 140), 0.08)
				S.sparks(q, Vector3.yAxis, 14, 30)
			end
		end)
		local f = S.fire(p, 0, 3, 7, 1, Vector3.yAxis, 25); f.Rate = 30; f.Enabled = true
		local sm = S.smoke(p + Vector3.new(0, 4, 0), 0, 4.5, Color3.fromRGB(20, 18, 16), 8, 12, Vector3.new(0.2, 1, 0), 10); sm.Rate = 7; sm.Enabled = true
		-- the turret, blown off and up, tumbling, trailing fire - then it crashes down beside the hull
		if K.Turret then
			local r, t, base0 = K.Turret, 0, K.Base
			local v = Vector3.new(rng2:NextNumber(-4, 4), 34, rng2:NextNumber(-4, 4))
			local spin = Vector3.new(rng2:NextNumber(1.5, 3), rng2:NextNumber(-1, 1), rng2:NextNumber(1, 2.4))
			local pivot0 = base0 * CFrame.new(0, K.Lift, 0) * r.Pivot * CFrame.Angles(0, r.Yaw, 0)
			local trail = S.emitter(CFrame.new(pivot0.Position), {
				Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 200, 120), Color3.fromRGB(255, 90, 30)),
				Size = S.NS(0, 1.4, 1, 0.2), Lifetime = NumberRange.new(0.3, 0.5), Speed = NumberRange.new(1, 3),
				LightEmission = 1, LightInfluence = 0, Rate = 60, SpreadAngle = Vector2.new(180, 180),
			})
			trail.Enabled = true
			local trailSm = S.smoke(pivot0.Position, 0, 1.6, Color3.fromRGB(30, 28, 26), 1, 3, Vector3.yAxis, 30); trailSm.Rate = 30; trailSm.Enabled = true
			local landed = false
			S.every(function(dt)
				if landed then return end
				t += dt
				local pos = pivot0.Position + v * t + Vector3.new(0, -30, 0) * 0.5 * t * t
				local floor = (gyFn and gyFn(pos.X, pos.Z) or S.O.Y) + 0.6
				local rot = CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
				if t > 0.4 and pos.Y <= floor then
					pos = Vector3.new(pos.X, floor, pos.Z)
					rot = CFrame.Angles(math.rad(160), spin.Y * t, math.rad(20))
					landed = true
					if trail.Parent then trail.Enabled = false end; if trailSm.Parent then trailSm.Rate = 4 end
					S.impact(pos, Vector3.yAxis, true, Color3.fromRGB(96, 84, 64))
					S.sound(SND.Clang, pos, 0.9, 0.6, false, 500)
				end
				local piv = CFrame.new(pos) * pivot0.Rotation * rot
				-- (the emitters' carrier parts can be cleaned up by Debris while the turret is still flying)
				if trail.Parent then trail.Parent.CFrame = CFrame.new(pos) end
				if trailSm.Parent then trailSm.Parent.CFrame = CFrame.new(pos) end
				if not r.Parts[1] or not r.Parts[1][1].Parent then landed = true; return end
				local list, cfs = {}, {}
				for _, e in r.Parts do table.insert(list, e[1]); table.insert(cfs, piv * e[2]) end
				for _, e in r.GunParts do table.insert(list, e[1]); table.insert(cfs, piv * (r.GunRel or CFrame.new()) * CFrame.Angles(r.Pitch, 0, 0) * e[2]) end
				workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end)
			-- (the tank's own update must stop moving the turret)
			K.TurretGone = true
		end
	end
	-- a sandbag: a filled sack, slightly squashed, its ends tied (a block with rounded ends)
	function S.sandbag(cf, rng, col)
		-- (weathered hessian: muddy, damp, each bag a slightly different shade and shape)
		col = (col or Color3.fromRGB(122, 106, 78)):Lerp(Color3.fromRGB(84, 72, 54), rng:NextNumber(0, 0.6))
		local L, H = rng:NextNumber(1.25, 1.45), rng:NextNumber(0.5, 0.6)
		cf = cf * CFrame.Angles(math.rad(rng:NextNumber(-5, 5)), math.rad(rng:NextNumber(-4, 4)), math.rad(rng:NextNumber(-4, 4)))
		-- (the sack mesh lies along its own Y, its thickness along Z: turn it so its length runs along cf's X)
		local b = S.prop("Bag", cf * CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.xAxis))
		if b then
			local m = b:FindFirstChildOfClass("SpecialMesh")
			if m then m.Scale = Vector3.new(0.82, L, H) end
			b.Size = Vector3.new(0.82, L, H)
			b.Color = col:Lerp(Color3.fromRGB(200, 184, 150), 0.35)
		else
			S.P("Sack", Vector3.new(L, H, 0.76), cf, col, Enum.Material.Fabric)
		end
	end
	-- a dug-in 7.5 cm Pak 40: a scraped-out pit, a horseshoe wall of sandbags three high, the gun with its
	-- double shield, muzzle brake, spoked wheels and split trail, ammunition boxes, a scatter of spent cases
	function S.gunPit(cf, rng)
		local earth = Color3.fromRGB(88, 74, 56)
		local grey = Color3.fromRGB(78, 82, 76)
		local dark = Color3.fromRGB(46, 48, 44)
		-- the pit floor (trampled earth, a shade darker) and the thrown-up spoil round it
		S.P("PitFloor", Vector3.new(0.2, 9.5, 9.5), cf * CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), earth:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Mud, Enum.PartType.Cylinder)
		S.ball("Spoil", Vector3.new(13, 1.1, 13), cf * CFrame.new(0, -0.1, 0.6), earth, Enum.Material.Ground)
		-- sandbags: three staggered courses in a horseshoe, open toward the enemy (-Z) for the barrel
		local R = 4.6
		for layer = 0, 2 do
			local step = 360 / 24
			for k = 0, 23 do
				local a = k * step + (layer % 2) * step / 2
				-- (the front 70 degrees left open for the gun)
				local d = (a + 180) % 360 - 180
				if math.abs(d) > 35 then
					local p = cf * CFrame.Angles(0, math.rad(a), 0) * CFrame.new(0, 0.3 + layer * 0.5, -R + layer * 0.12)
					S.sandbag(p * CFrame.Angles(math.rad(rng:NextNumber(-4, 4)), math.rad(rng:NextNumber(-6, 6)), 0), rng)
				end
			end
		end
		-- the gun: the real 7.5 cm Pak 40 model, its trails spread back into the pit, laying toward -Z
		do
			local src0 = Previews:FindFirstChild("Pak40")
			if src0 then
				local gun = src0:Clone()
				for _, d in gun:GetDescendants() do
					if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
					elseif d:IsA("LuaSourceContainer") then d:Destroy() end
				end
				gun:ScaleTo(gun:GetScale() * 0.86)
				local bb, bs = gun:GetBoundingBox()
				local rel = bb:ToObjectSpace(gun:GetPivot())
				gun:PivotTo(cf * CFrame.new(0, bs.Y / 2 + 0.3, 0.4) * rel)
				gun.Parent = folder
			end
		end
		-- ammunition: open wooden boxes with brass shell-cases, and spent cases on the floor
		for i = 0, 2 do
			local b = cf * CFrame.new(2.0, 0.28 + (i == 2 and 0.5 or 0), 2.0 - (i % 2) * 0.9) * CFrame.Angles(0, math.rad(rng:NextNumber(-10, 10)), 0)
			S.P("AmmoBox", Vector3.new(1.4, 0.5, 0.8), b, Color3.fromRGB(96, 80, 52), Enum.Material.WoodPlanks)
			for j = -1, 1 do S.P("Case", Vector3.new(0.2, 1.2, 0.2), b * CFrame.new(j * 0.38, 0.12, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(196, 150, 70), Enum.Material.Metal, Enum.PartType.Cylinder) end
		end
		for _ = 1, 7 do
			S.P("Spent", Vector3.new(0.9, 0.18, 0.18), cf * CFrame.new(rng:NextNumber(-2.5, 2.5), 0.2, rng:NextNumber(0.5, 3)) * CFrame.Angles(0, math.rad(rng:NextNumber(0, 180)), 0), Color3.fromRGB(176, 132, 60), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	-- a rick of straw bales (snow on it in winter): small twine-tied bales stacked bale on bale in columns, the
	-- top course of a tall one stepped in, a few bales already taken off the top and one or two fallen at the foot. (Small pick-up balers were working on farms right through the war;
	-- the big round bales came thirty years later.)
	local HAY_STRAW = "rbxassetid://4707302004"
	local function bale(cf, L, H, W, col, rng)
		local p = S.P("Bale", Vector3.new(L, H, W), cf, col, Enum.Material.Fabric)
		p.CastShadow = true
		for _, face in { Enum.NormalId.Top, Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right } do
			local t = Instance.new("Texture"); t.Texture = HAY_STRAW; t.Face = face
			-- (the long faces show the straw lying along the bale; the cut ends a coarser, darker stubble)
			local isEnd = face == Enum.NormalId.Left or face == Enum.NormalId.Right
			t.StudsPerTileU = isEnd and 0.9 or 1.6; t.StudsPerTileV = isEnd and 0.9 or 1.1
			t.OffsetStudsU = rng:NextNumber(0, 1.6); t.OffsetStudsV = rng:NextNumber(0, 1.1)
			t.Color3 = isEnd and Color3.fromRGB(214, 196, 160) or Color3.new(1, 1, 1)
			t.Transparency = 0.05; t.Parent = p
		end
		return p
	end
	-- opts.small: a short stack squared up to whatever it stands against (yaw 0) - beside a barn door, say
	function S.haystack(pos, rng, snow, opts)
		local small = opts and opts.small
		local L, H, W = 2.4, 0.95, 1.2
		local cols, rows, layers = rng:NextInteger(3, 4), rng:NextInteger(2, 3), rng:NextInteger(3, 4)
		if small then cols, rows, layers = 2, 2, rng:NextInteger(2, 3) end
		local base = CFrame.new(pos) * CFrame.Angles(0, small and 0 or rng:NextNumber(0, math.pi * 2), 0)
		-- (this year's straw pale gold, older ricks weathered toward grey-brown)
		local age = rng:NextNumber(0, 0.45)
		local gold = Color3.fromRGB(214, 186, 118):Lerp(Color3.fromRGB(150, 136, 108), age)
		local gap = 0.08
		for lay = 0, layers - 1 do
			local n = cols - (lay >= layers - 1 and layers > 3 and 1 or 0)
			local half = (lay % 2 == 1) and 0.5 or 0
			for r = 0, rows - 1 do
				local cN = n
				for c = 0, cN - 1 do
					-- (a gap here and there in the top course, where bales have been taken off already)
					if not (lay == layers - 1 and rng:NextNumber() < 0.18) then
						local x = (c - (cN - 1) / 2) * (L + gap) + rng:NextNumber(-0.05, 0.05)
						local z = (r - (rows - 1) / 2) * (W + gap) + rng:NextNumber(-0.04, 0.04)
						local y = H / 2 + lay * (H + 0.02)
						local yaw = math.rad(rng:NextNumber(-2.5, 2.5)) + (rng:NextNumber() < 0.5 and math.pi or 0)
						local col = gold:Lerp(rng:NextNumber() < 0.5 and Color3.fromRGB(226, 204, 140) or Color3.fromRGB(150, 128, 84), rng:NextNumber(0, 0.4))
						local b = bale(base * CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0), L, H, W, col, rng)
						if snow and (lay == layers - 1) then
							S.P("BaleSnow", Vector3.new(L - 0.05, 0.12, W - 0.05), b.CFrame * CFrame.new(0, H / 2 + 0.06, 0), Color3.fromRGB(234, 238, 246), Enum.Material.Snow).CastShadow = false
						end
					end
				end
			end
		end
		-- one or two bales fallen off at the foot, lying on their side
		for _ = 1, small and 0 or rng:NextInteger(0, 2) do
			local side = rng:NextNumber() < 0.5 and -1 or 1
			local fx = side * ((cols * (L + gap)) / 2 + W / 2 + rng:NextNumber(0.4, 1.4))
			local cf = base * CFrame.new(fx, W / 2, rng:NextNumber(-1, 1)) * CFrame.Angles(0, math.rad(rng:NextNumber(60, 120)), math.rad(90))
			bale(cf, L, H, W, gold:Lerp(Color3.fromRGB(130, 116, 86), 0.25), rng)
		end
		-- loose straw scattered round the foot
		for _ = 1, 14 do
			local a, d = rng:NextNumber(0, 6.28), rng:NextNumber(cols * L * 0.55, cols * L * 0.85)
			S.P("Straw", Vector3.new(0.05, 0.04, rng:NextNumber(0.8, 1.6)), base * CFrame.new(math.cos(a) * d, 0.04, math.sin(a) * d * 0.6) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0), gold, Enum.Material.Wood).CastShadow = false
		end
	end
	-- a shell crater in the ground: a raised rim of thrown earth round a dark scoop
	function S.crater(pos, r, rng, rimCol, inCol)
		S.ball("Rim", Vector3.new(r * 2.4, r * 0.5, r * 2.3), CFrame.new(pos) * A3(0, rng:NextNumber(0, 180), 0), rimCol, Enum.Material.Ground)
		S.ball("Scoop", Vector3.new(r * 1.7, r * 0.5, r * 1.6), CFrame.new(pos + Vector3.new(0, 0.06, 0)), inCol, Enum.Material.Mud)
	end

	-- =================================================== effects ===================================================
	function S.emitter(at, props, n)
		local a = S.P("Fx", Vector3.one * 0.2, typeof(at) == "CFrame" and at or CFrame.new(at)); a.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Enabled = false
		for k, v in props do e[k] = v end
		e.Parent = a
		-- (big bursts trimmed a little everywhere and more on a console: the eye can't count them, the GPU can)
		if n and n > 0 then n = math.max(1, math.floor(n * (S.perfConsole and 0.55 or (n > 12 and 0.8 or 1)) + 0.5)) end
		if n then e:Emit(n) end
		Debris:AddItem(a, 20)
		return e, a
	end
	local function NS(...) local t = {}; local a = { ... }; for i = 1, #a, 2 do table.insert(t, NumberSequenceKeypoint.new(a[i], a[i + 1])) end; return NumberSequence.new(t) end
	S.NS = NS
	-- a burst of light that lights the set around it (a glowing core + a strong point light)
	function S.flash(pos, size, col, life)
		col = col or Color3.fromRGB(255, 200, 120)
		local cd = (S.cam.CFrame.Position - pos).Magnitude
		size = math.min(size, cd * 0.5)
		if size < 0.2 then return end
		-- (a small hot core only: a big hard-edged neon ball reads as a white marble, so the light does the work)
		local p = S.P("Flash", Vector3.one * size * 0.22, CFrame.new(pos), col, Enum.Material.Neon, Enum.PartType.Ball)
		p.CastShadow = false; p.Transparency = 0.25
		local l = Instance.new("PointLight"); l.Color = col; l.Range = math.min(60, size * 7); l.Brightness = 8; l.Shadows = true; l.Parent = p
		TweenService:Create(p, TweenInfo.new((life or 0.15) * 0.7, Enum.EasingStyle.Quad), { Size = Vector3.one * size * 0.55, Transparency = 1 }):Play()
		TweenService:Create(l, TweenInfo.new((life or 0.15) * 2.5, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
		Debris:AddItem(p, (life or 0.15) * 2.5 + 0.1)
		local hc
		hc = RunService.RenderStepped:Connect(function()
			if not p.Parent then hc:Disconnect(); return end
			local d = (S.cam.CFrame.Position - pos).Magnitude
			if p.Size.X > d * 0.5 then p.LocalTransparencyModifier = 1; l.Enabled = d > 6 end
		end)
	end
	-- a machine gun's muzzle flash: a white-hot star, a forward tongue of flame, four side petals, a flicker of light
	local MGF
	function S.mgFlash(pos, dir, k)
		k = k or 1
		if not (MGF and MGF.P.Parent) then
			local p = S.P("MGFlash", Vector3.one * 0.1, CFrame.new(pos)); p.Transparency = 1
			local a = Instance.new("Attachment"); a.Parent = p
			local function E(props) local e = Instance.new("ParticleEmitter"); e.Enabled = false; for kk, v in props do e[kk] = v end; e.Parent = a; return e end
			MGF = { P = p, A = a,
				Star = E({ Texture = TEX_SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 150, 60)),
					Size = NS(0, 0.36, 1, 0.1), Lifetime = NumberRange.new(0.035, 0.05), Speed = NumberRange.new(0), LightEmission = 1, LightInfluence = 0,
					Rotation = NumberRange.new(0, 360), ZOffset = 0.3, Brightness = 1 }),
				Core = E({ Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 236, 180), Color3.fromRGB(255, 170, 70)),
					Size = NS(0, 0.22, 1, 0.04), Lifetime = NumberRange.new(0.03, 0.045), Speed = NumberRange.new(0), LightEmission = 0.8, LightInfluence = 0, Brightness = 1.2,
					Rotation = NumberRange.new(0, 360) }),
				Tongue = E({ Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 120, 40)),
					Size = NS(0, 0.18, 0.4, 0.13, 1, 0.02), Transparency = NS(0, 0, 1, 0.6),
					Lifetime = NumberRange.new(0.04, 0.06), Speed = NumberRange.new(10, 14), SpreadAngle = Vector2.new(4, 4),
					EmissionDirection = Enum.NormalId.Front, LightEmission = 1, LightInfluence = 0, Brightness = 1, Drag = 8, Rotation = NumberRange.new(0, 360) }),
				Petal = E({ Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 228, 160), Color3.fromRGB(255, 140, 50)),
					Size = NS(0, 0.11, 1, 0.02), Lifetime = NumberRange.new(0.03, 0.045), Speed = NumberRange.new(9, 13), SpreadAngle = Vector2.new(80, 80),
					EmissionDirection = Enum.NormalId.Front, LightEmission = 1, LightInfluence = 0, Brightness = 0.9, Drag = 10 }),
				Wisp = E({ Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(196, 192, 184)),
					Size = NS(0, 0.15, 1, 0.9), Transparency = NS(0, 0.65, 1, 1),
					Lifetime = NumberRange.new(0.6, 1), Speed = NumberRange.new(1, 2.5), SpreadAngle = Vector2.new(25, 25),
					EmissionDirection = Enum.NormalId.Front, Drag = 3, Acceleration = Vector3.new(0, 1, 0), LightInfluence = 0.8,
					Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60) }),
				L = (function() local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 190, 110); l.Range = 9; l.Brightness = 0; l.Parent = a; return l end)(),
				C = 0 }
		end
		MGF.A.WorldCFrame = CFrame.lookAt(pos, pos + dir)
		MGF.Star:Emit(1); MGF.Core:Emit(2); MGF.Tongue:Emit(3); MGF.Petal:Emit(4)
		if math.random() < 0.5 then MGF.Wisp:Emit(1) end
		MGF.L.Brightness = 1.8 * k
		local c = os.clock(); MGF.C = c
		SCN.delay(0.045, function() if MGF and MGF.C == c then MGF.L.Brightness = 0 end end)
	end
	function S.smoke(pos, n, size, col, vel, life, dir, spread)
		return S.emitter(dir and CFrame.lookAt(pos, pos + dir) or CFrame.new(pos), {
			Texture = TEX_SMOKE, Color = ColorSequence.new(col or Color3.fromRGB(190, 186, 178)),
			Size = NS(0, size * 0.5, 0.3, size * 1.4, 1, size * 2.6),
			Transparency = NS(0, 0.15, 0.6, 0.55, 1, 1),
			Lifetime = NumberRange.new((life or 3) * 0.6, life or 3), Speed = NumberRange.new((vel or 4) * 0.35, vel or 4),
			SpreadAngle = dir and Vector2.new(spread or 15, spread or 15) or Vector2.new(180, 180), EmissionDirection = Enum.NormalId.Front,
			Drag = 2.6, Acceleration = Vector3.new(0.3, 1.4, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), LightInfluence = 0.9,
		}, n)
	end
	function S.fire(pos, n, size, vel, life, dir, spread)
		return S.emitter(dir and CFrame.lookAt(pos, pos + dir) or CFrame.new(pos), {
			Texture = TEX_FIRE,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 244, 200)), ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 170, 60)), ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 50, 20)) }),
			Size = NS(0, size * 0.6, 0.4, size * 1.3, 1, size * 0.8), Transparency = NS(0, 0, 0.6, 0.25, 1, 1),
			Lifetime = NumberRange.new((life or 0.3) * 0.5, life or 0.3), Speed = NumberRange.new((vel or 10) * 0.3, vel or 10),
			SpreadAngle = dir and Vector2.new(spread or 20, spread or 20) or Vector2.new(180, 180), EmissionDirection = Enum.NormalId.Front,
			Drag = 6, LightEmission = 0.6, LightInfluence = 0.1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120), ZOffset = 1,
		}, n)
	end
	function S.sparks(pos, dir, n, speed)
		return S.emitter(CFrame.lookAt(pos, pos + dir), {
			Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 236, 180), Color3.fromRGB(255, 130, 50)), LightEmission = 1, LightInfluence = 0, Brightness = 2,
			Size = NS(0, 0.12, 1, 0.02), Squash = NS(0, 2.6, 1, 1.5), Orientation = Enum.ParticleOrientation.VelocityParallel, Lifetime = NumberRange.new(0.2, 0.55), Speed = NumberRange.new((speed or 30) * 0.4, speed or 30),
			SpreadAngle = Vector2.new(55, 55), EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -45, 0), Drag = 1,
		}, n)
	end
	-- a ring of dust blown flat along the ground (a gun's blast wave, a bomb's shock front)
	function S.shockwave(pos, radius, col, life)
		local e, a = S.emitter(CFrame.new(pos + Vector3.new(0, 0.6, 0)), {
			Texture = TEX_SMOKE, Color = ColorSequence.new(col or Color3.fromRGB(176, 166, 148)),
			Size = NS(0, radius * 0.08, 1, radius * 0.3), Transparency = NS(0, 0.3, 0.7, 0.75, 1, 1),
			Lifetime = NumberRange.new((life or 2) * 0.7, life or 2), Speed = NumberRange.new(radius * 0.9, radius * 1.4),
			SpreadAngle = Vector2.new(0, 180), EmissionDirection = Enum.NormalId.Top, Drag = 2.2, Acceleration = Vector3.new(0, 0.8, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20), LightInfluence = 1,
		})
		for k = 0, 5 do a.CFrame = CFrame.new(a.Position) * CFrame.Angles(0, k * math.pi / 6, math.rad(90)); e:Emit(10) end
	end
	-- chunks thrown out of a blast, falling under gravity, tumbling
	function S.debris(pos, n, col, mat, speed, up, size)
		local rng = Random.new()
		for _ = 1, n do
			local s = (size or 1) * rng:NextNumber(0.3, 1.1)
			s *= 0.32          -- (small chunks and clods - big flat slabs read as cardboard)
			local m2 = (mat == Enum.Material.Brick) and Enum.Material.Concrete or mat
			local c2 = col:Lerp(Color3.fromRGB(36, 32, 28), rng:NextNumber(0.45, 0.8))
			local sz = Vector3.new(s * rng:NextNumber(0.5, 1), s * rng:NextNumber(0.25, 0.6), s * rng:NextNumber(0.6, 1.2))
			-- (shards and clods, not identical wedges)
			local c = rng:NextNumber() < 0.5 and S.W("Chunk", sz, CFrame.new(pos), c2, m2) or S.P("Chunk", sz, CFrame.new(pos), c2, m2)
			local v = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.3, 1) * (up or 1), rng:NextNumber(-1, 1)).Unit * (speed or 30) * rng:NextNumber(0.4, 1)
			local spin = Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(-8, 8), rng:NextNumber(-8, 8))
			local p, t = pos, 0
			local stop
			stop = S.every(function(dt)
				t += dt
				if not c.Parent then stop() return end
				v += Vector3.new(0, -60 * dt, 0)
				p += v * dt
				if p.Y < S.O.Y + s * 0.3 then p = Vector3.new(p.X, S.O.Y + s * 0.3, p.Z); v = Vector3.new(v.X * 0.4, -v.Y * 0.25, v.Z * 0.4); spin *= 0.5 end
				c.CFrame = CFrame.new(p) * CFrame.Angles(spin.X * t, spin.Y * t, spin.Z * t)
			end)
			Debris:AddItem(c, 12)
		end
	end
	-- a gun firing: the battlefield's own muzzle blast (Squads.MuzzleBlast, the same as CombatFX: the smoke jet
	-- punched down the bore, a brief fire core, a muzzle brake's flat side jets), sized by calibre, and one light
	-- that lights the set for a moment. No neon ball (owner, 5 Dec 2026).
	-- opts: Cal (mm; without it k is the old film size, k x 90 mm), Tank (T: its gun's muzzle brake, the model's
	--   film scale), Brake ("Single" / "Double" / false), Smoke (thins the smoke), Dust (colour, or false), Shake (false)
	local MB = require(SQ:WaitForChild("MuzzleBlast"))
	S.MB = MB
	function S.muzzleLight(pos, kb)
		local lp = S.P("MuzzleLight", Vector3.one * 0.1, CFrame.new(pos)); lp.Transparency = 1
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 196, 110); l.Range = math.min(60, 21 * kb); l.Brightness = 8; l.Shadows = false; l.Parent = lp
		TweenService:Create(l, TweenInfo.new(0.3, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
		Debris:AddItem(lp, 0.4)
	end
	local function fxAnchor(p, life)
		local a = S.P("Fx", Vector3.one * 0.2, CFrame.new(p)); a.Transparency = 1; a.CastShadow = false
		Debris:AddItem(a, life or 4)
		return a
	end
	local blastTimes = {}
	function S.gunBlast(pos, dir, k, opts)
		opts = opts or {}
		dir = (dir and dir.Magnitude > 0.01) and dir.Unit or Vector3.new(0, 0, -1)
		local T = opts.Tank
		local kb = MB.kFromCal(opts.Cal or (k or 1) * 90) * (T and S.tankScale and S.tankScale[T.Id] or 1)
		local brake = opts.Brake
		if brake == nil and T then brake = MB.brakeForTank(T.Id) end
		if brake == false then brake = nil end
		-- (the camera in the blast's path - in front of the gun, or right beside a brake - is swallowed by the
		--  smoke and the frame goes white: thin it, and leave out the cloud that hangs in front of the gun)
		local rel = (S.camCF or S.cam.CFrame).Position - pos -- (the film's camera: the live one still sits on the player between frames)
		local along = rel:Dot(dir)
		local off = (rel - dir * math.clamp(along, 0, 8 + 7 * kb)).Magnitude
		local inside = along > -2 and along < 8 + 7 * kb and off < (brake and 6 or 3.5) * kb
		local sm = math.min(opts.Smoke or 1, inside and 0.3 or 1)
		-- (a salvo - T-35's five turrets, a battle - stacks smoke faster than it clears and the frame rate drops:
		--  from the fourth shot in 3 s, thinner smoke and no hanging cloud)
		local now = os.clock()
		local recent = 0
		for i = #blastTimes, 1, -1 do
			if now - blastTimes[i] < 3 then recent += 1 else table.remove(blastTimes, i) end
		end
		table.insert(blastTimes, now)
		local busy = recent >= 3
		if busy then sm *= recent >= 6 and 0.4 or 0.6 end
		-- (the flame is a fifth of a second; with the lens a few metres off, or a long lens on it, it fills the
		--  frame like a flamethrower: shrink it by how big it looks - the distance, as seen through a 70-degree lens)
		local zoom = math.tan(math.rad(math.clamp(S.cam.FieldOfView, 1, 120) / 2)) / math.tan(math.rad(35))
		local fire = math.clamp(rel.Magnitude * zoom / (16 * kb), 0.3, 1)
		-- (drawn a few studs nearer the lens so the brake's own smoke can't bury it - and shrunk to match, as
		--  nearer also means bigger)
		local dist = math.max(rel.Magnitude, 2)
		local fireZ = math.clamp(dist * 0.3, 1, 4)
		fire *= (dist - fireZ) / math.max(dist - 1, 0.5)
		MB.blast(pos, dir, kb, brake, {
			anchor = fxAnchor, scale = S.perfConsole and 0.55 or 1, smoke = sm, cloud = not (inside or busy), fire = fire, fireZ = fireZ,
			ground = function(p, depth) if opts.Dust ~= false and p.Y - S.O.Y < depth then return Vector3.new(p.X, S.O.Y, p.Z) end end,
			dust = opts.Dust or nil,
		})
		S.muzzleLight(pos + dir * 0.8 * kb, kb)
		-- the blast kicks dust off the ground under the muzzle
		if opts.Dust ~= false and pos.Y - S.O.Y < 8 then
			S.emitter(CFrame.new(Vector3.new(pos.X, S.O.Y + 0.3, pos.Z)), {
				Texture = TEX_SMOKE, Color = ColorSequence.new(opts.Dust or Color3.fromRGB(170, 160, 140)),
				Size = NS(0, 0.5 * kb, 1, 1.6 * kb), Transparency = NS(0, 0.35, 1, 1),
				Lifetime = NumberRange.new(1.1, 1.8), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), Drag = 2, Acceleration = dir * 3 + Vector3.new(0, 0.5, 0),
				LightInfluence = 0.6,
			}, math.floor((8 + 4 * kb) * math.max(sm, 0.5)))
		end
		if opts.Shake ~= false then S.shake = math.max(S.shake, 0.67 * kb) end
		return kb
	end
	-- a shell bursting against armour or ground
	function S.impact(pos, normal, big, col)
		S.flash(pos, big and 5 or 2, Color3.fromRGB(255, 214, 150), 0.1)
		S.sparks(pos, normal, big and 34 or 16, big and 40 or 28)
		S.fire(pos, big and 10 or 4, big and 1.6 or 0.8, 12, 0.2, normal, 60)
		S.smoke(pos, big and 10 or 5, big and 2.2 or 1, col or Color3.fromRGB(96, 90, 84), 5, 2.6, normal, 50)
	end
	function S.armourHit(pos, n, inc, big, scale)
		-- (scale: how big the struck tank is relative to a medium one, so a hit reads on a big cutscene model)
		local k = (big and 1.4 or 1) * (scale or 1)
		local out = (inc - 2 * inc:Dot(n) * n)
		out = out.Magnitude > 0.01 and out.Unit or n
		S.flash(pos + n * 0.2, 2.8 * k, Color3.fromRGB(255, 236, 200), 0.08)
		-- a white-hot star at the point of impact and a lick of light over the plate around it
		S.flash(pos + n * 0.05, 1.1 * k, Color3.fromRGB(255, 255, 240), 0.14)
		local lp = S.P("HitLight", Vector3.one * 0.1, CFrame.new(pos + n * 0.6)); lp.Transparency = 1
		local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 190, 120); pl.Range = 10 * k; pl.Brightness = 6; pl.Parent = lp
		TweenService:Create(pl, TweenInfo.new(0.35, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
		Debris:AddItem(lp, 0.6)
		-- the puff of burnt powder and paint the strike throws off the plate (dark, then thinning grey)
		S.smoke(pos + n * 0.2, 8, 1.1 * k, Color3.fromRGB(58, 54, 50), 5, 1.6, n, 35)
		S.smoke(pos + n * 0.3, 6, 1.6 * k, Color3.fromRGB(150, 144, 134), 3, 2.6, (n + Vector3.yAxis).Unit, 45)
		-- the main spray: streaks of molten steel fanning out along the ricochet
		S.emitter(CFrame.lookAt(pos, pos + (out + n * 0.3).Unit), {
			Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(255, 120, 40)),
			LightEmission = 1, LightInfluence = 0, Brightness = 3, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = NS(0, 0.09 * k, 1, 0.02), Squash = NS(0, 3, 1, 2), Lifetime = NumberRange.new(0.25, 0.6),
			Speed = NumberRange.new(30, 70), SpreadAngle = Vector2.new(28, 18), EmissionDirection = Enum.NormalId.Front,
			Acceleration = Vector3.new(0, -60, 0), Drag = 1.5,
		}, math.floor(40 * k))
		-- a wider, slower splash of sparks bouncing off the plate
		S.emitter(CFrame.lookAt(pos, pos + n), {
			Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 220, 150), Color3.fromRGB(255, 90, 30)),
			LightEmission = 1, LightInfluence = 0, Brightness = 2, Orientation = Enum.ParticleOrientation.VelocityParallel,
			Size = NS(0, 0.06, 1, 0.01), Squash = NS(0, 2, 1, 1), Lifetime = NumberRange.new(0.4, 1.0),
			Speed = NumberRange.new(8, 22), SpreadAngle = Vector2.new(70, 70), EmissionDirection = Enum.NormalId.Front,
			Acceleration = Vector3.new(0, -50, 0), Drag = 0.6,
		}, math.floor(24 * k))
		-- the hot core, burning out
		S.emitter(CFrame.new(pos + n * 0.1), {
			Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 240, 200), Color3.fromRGB(255, 120, 40)),
			LightEmission = 1, LightInfluence = 0, Brightness = 3, Size = NS(0, 0.9 * k, 1, 0.2),
			Lifetime = NumberRange.new(0.08, 0.14), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360),
		}, 3)
		-- paint, rust and grit blasted off the plate
		S.smoke(pos, 6, 0.6 * k, Color3.fromRGB(150, 140, 120), 6, 1.4, (n + out).Unit, 40)
		S.smoke(pos, 3, 0.9 * k, Color3.fromRGB(60, 56, 52), 2, 2.4, n, 50)
		-- flakes of paint tumbling away
		S.emitter(CFrame.lookAt(pos, pos + n), {
			Color = ColorSequence.new(Color3.fromRGB(176, 160, 110)), Size = NS(0, 0.06, 1, 0.06), Lifetime = NumberRange.new(0.6, 1.2),
			Speed = NumberRange.new(6, 14), SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(0, -30, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-400, 400), LightInfluence = 1,
		}, 12)
	end
	function S.strike(model, from, aim)
		if not (model and model.Parent) then return nil end
		local inc = {}
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and p.Name ~= "Link" then p.CanQuery = true; table.insert(inc, p) end
		end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = inc
		local h = workspace:Raycast(from, (aim - from).Unit * ((aim - from).Magnitude + 6), rp)
		for _, p in inc do p.CanQuery = false end
		return h
	end
	-- the scar a shell leaves: a bright gouge glowing orange then cooling, in a ragged dark scorch (small, flat to the plate)
	function S.scar(pos, n, part, _inc, scale)
		local base = CFrame.lookAt(pos + n * 0.02, pos + n * 2) * CFrame.Angles(0, math.rad(90), 0)
		local made = {}
		local sc = scale or 1
		for i = 1, 3 do
			local sz = math.random(28, 44) / 100 * sc
			local p = S.P("Scorch", Vector3.new(0.02, sz, sz * math.random(70, 110) / 100), base * CFrame.new(-0.002 * i, math.random(-8, 8) / 100, math.random(-8, 8) / 100) * CFrame.Angles(math.rad(math.random(0, 180)), 0, 0),
				Color3.fromRGB(26, 22, 20), Enum.Material.Slate, Enum.PartType.Cylinder)
			p.Transparency = 0.15 + i * 0.15
			p.CastShadow = false
			table.insert(made, p)
		end
		local g = S.P("Gouge", Vector3.new(0.03, 0.12 * sc, 0.2 * sc), base * CFrame.new(0.004, 0, 0) * CFrame.Angles(math.rad(math.random(0, 180)), 0, 0), Color3.fromRGB(255, 150, 60), Enum.Material.Neon, Enum.PartType.Cylinder)
		g.CastShadow = false
		table.insert(made, g)
		-- it cools from white-hot orange to bare grey steel
		TweenService:Create(g, TweenInfo.new(1.6, Enum.EasingStyle.Quad), { Color = Color3.fromRGB(70, 60, 54) }):Play()
		SCN.delay(1.6, function() if g.Parent then g.Material = Enum.Material.Metal; g.Color = Color3.fromRGB(140, 134, 124) end end)
		-- ride on the part it struck
		if part then
			local rels = {}
			for _, m in made do rels[m] = part.CFrame:ToObjectSpace(m.CFrame) end
			S.every(function() if part.Parent then for m, r in rels do if m.Parent then m.CFrame = part.CFrame * r end end end end)
		end
	end
	-- a near miss in snow / earth: a geyser of the ground
	function S.geyser(pos, col, k)
		k = k or 1
		S.flash(pos + Vector3.new(0, 1, 0), 3 * k, Color3.fromRGB(255, 200, 130), 0.1)
		S.emitter(CFrame.lookAt(pos, pos + Vector3.yAxis), {
			Texture = TEX_SMOKE, Color = ColorSequence.new(col),
			Size = NS(0, 1.2 * k, 0.4, 2.6 * k, 1, 4 * k), Transparency = NS(0, 0, 0.5, 0.35, 1, 1),
			Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(14 * k, 26 * k), SpreadAngle = Vector2.new(16, 16),
			EmissionDirection = Enum.NormalId.Front, Drag = 1.6, Acceleration = Vector3.new(0, -12 * k, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightInfluence = 1,
		}, math.floor(16 + 8 * k))
		S.shockwave(pos, 8 * k, col, 1.6)
	end
	-- a mark left on armour (a bright gouge in a dark scorch)
	function S.mark(pos, normal)
		local cf = CFrame.lookAt(pos + normal * 0.03, pos + normal * 2) * CFrame.Angles(0, math.rad(90), 0)
		S.P("Mark", Vector3.new(0.05, 0.8, 0.8), cf, Color3.fromRGB(30, 26, 24), Enum.Material.Metal, Enum.PartType.Cylinder)
		S.P("Gouge", Vector3.new(0.06, 0.2, 0.26), cf * CFrame.new(0.012, 0, 0), Color3.fromRGB(150, 140, 126), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	-- a tracer from a to b (yields until it lands)
	function S.tracer(a, b, col, speed, width)
		local dist = (b - a).Magnitude
		if dist < 0.5 then return end
		local w = (width or 0.2) * 0.45
		local p = S.P("Tracer", Vector3.new(w, w, 1), CFrame.lookAt(a, b), col or Color3.fromRGB(255, 200, 120), Enum.Material.Neon)
		p.CastShadow = false; p.Transparency = 0.15
		local l = Instance.new("PointLight"); l.Color = p.Color; l.Range = 5; l.Brightness = 1.2; l.Parent = p
		local t, T = 0, dist / (speed or 400)
		local dir = (b - a).Unit
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			local f = math.min(1, t / T)
			local head = a:Lerp(b, f)
			local cd = (S.cam.CFrame.Position - head).Magnitude
			local len = math.min(math.clamp(cd * 0.05, 0.5, 3.2), (head - a).Magnitude)
			p.LocalTransparencyModifier = (len < 0.05 or cd < 3) and 1 or 0
			p.Size = Vector3.new(w, w, math.max(len, 0.05))
			p.CFrame = CFrame.lookAt(head - dir * len / 2, head)
		end
		p:Destroy()
	end
	-- a great blast: fireball, dark column and cap, the shock front, debris, burning bits, the light
	function S.bigBlast(pos, k, dustCol)
		S.flash(pos + Vector3.new(0, 3 * k, 0), 22 * k, Color3.fromRGB(255, 220, 160), 0.35)
		S.fire(pos + Vector3.new(0, 2, 0), math.floor(40 * k), 7 * k, 30 * k, 1.1, Vector3.yAxis, 70)
		S.emitter(CFrame.lookAt(pos, pos + Vector3.yAxis), {
			Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(46, 40, 36), Color3.fromRGB(110, 102, 94)),
			Size = NS(0, 5 * k, 0.4, 10 * k, 1, 16 * k), Transparency = NS(0, 0.05, 0.7, 0.45, 1, 1),
			Lifetime = NumberRange.new(5, 9), Speed = NumberRange.new(14 * k, 30 * k), SpreadAngle = Vector2.new(14, 14),
			EmissionDirection = Enum.NormalId.Front, Drag = 0.9, Acceleration = Vector3.new(1, -1.5 * k, 0.5),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25), LightInfluence = 1,
		}, math.floor(40 * k))
		S.shockwave(pos, 26 * k, dustCol, 3)
		S.debris(pos + Vector3.new(0, 3, 0), math.floor(16 * k), Color3.fromRGB(120, 104, 90), Enum.Material.Brick, 55 * k, 1.2, 1.6 * k)
		S.shake = math.max(S.shake, 1.6 * k)
	end

	-- =================================================== camera ===================================================
	S.camCF = CFrame.new()
	S.shake = 0
	S.fovBase = 70
	local cam = S.cam
	local oldFov = cam.FieldOfView
	table.insert(S.conns, RunService.RenderStepped:Connect(function(dt)
		local k = S.shake
		local t, N = os.clock() * 11, math.noise
		local sh = k > 0 and (CFrame.new(N(t, 1) * k * 0.14, N(t, 2) * k * 0.14, 0) * CFrame.Angles(N(t, 3) * k * 0.016, N(t, 4) * k * 0.016, N(t, 5) * k * 0.01)) or CFrame.new()
		if S.drift then sh = sh * S.drift(dt) end
		S.shake = math.max(0, S.shake - dt * 2.4)
		cam.CFrame = S.camCF * sh
	end))
	-- ---- nothing green between the lens and the tanks ----
	-- (a scene's meadows, hedges and woods are laid out round the set, and a moving camera can always find a
	--  clump, a bough or a bush square in front of the hull. A few times a second every piece of greenery is
	--  checked against each tank on screen: anything nearer the lens that covers it on screen, anything standing
	--  inside a tank's footprint, and anything right against the lens fades out, and fades back once clear.)
	do
		local FOL = S.foliage
		local nextT, lastCp, fading = 0, nil, {}
		local function rectOf(T, ccf, tanF, aspect)
			local m = T.Model
			if not m.Parent then return nil end
			-- (the rig drives the parts themselves, so the model's pivot stays where it was built: follow a real part -
			--  the Root, or else the biggest piece of the hull)
			if not T._ref or not T._ref.Parent then
				local ref = m:FindFirstChild("Root")
				if not (ref and ref:IsA("BasePart")) then
					local best = 0
					for _, p in m:GetDescendants() do
						if p:IsA("BasePart") then local v = p.Size.X * p.Size.Y * p.Size.Z; if v > best then best, ref = v, p end end
					end
				end
				if not ref then return nil end
				-- (the box of the tank itself, in the reference part's frame: only visible pieces within reach of it -
				--  a model can pick up a stray far-off piece, and one would blow the box up to the size of the map)
				local reach = (T.Size and T.Size.Magnitude or 20) * 0.75
				local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
				for _, p in m:GetDescendants() do
					if p:IsA("BasePart") and p.Transparency < 1 and (p.Position - ref.Position).Magnitude < reach then
						local c, hs = ref.CFrame:ToObjectSpace(p.CFrame), p.Size / 2
						for ix = -1, 1, 2 do for iy = -1, 1, 2 do for iz = -1, 1, 2 do
							local q = c * Vector3.new(hs.X * ix, hs.Y * iy, hs.Z * iz)
							lo = lo:Min(q); hi = hi:Max(q)
						end end end
					end
				end
				if lo.X == math.huge then return nil end
				T._ref = ref; T._bo = CFrame.new((lo + hi) / 2); T._bh = (hi - lo) / 2
			end
			local bcf, h = T._ref.CFrame * T._bo, T._bh
			local u0, u1, v0, v1, dsum = math.huge, -math.huge, math.huge, -math.huge, 0
			for ix = -1, 1, 2 do for iy = -1, 1, 2 do for iz = -1, 1, 2 do
				local l = ccf:PointToObjectSpace(bcf * Vector3.new(h.X * ix, h.Y * iy, h.Z * iz))
				local d = -l.Z
				if d < 0.5 then return nil end
				local u, v = l.X / d, l.Y / d
				if u < u0 then u0 = u end; if u > u1 then u1 = u end
				if v < v0 then v0 = v end; if v > v1 then v1 = v end
				dsum += d
			end end end
			-- (off screen, or a speck far off in the haze: nothing to keep clear)
			if u1 < -tanF * aspect or u0 > tanF * aspect or v1 < -tanF or v0 > tanF then return nil end
			if (u1 - u0) < 0.04 * tanF then return nil end
			local iu, iv = (u1 - u0) * 0.08, (v1 - v0) * 0.12
			return { u0 + iu, u1 - iu, v0 + iv, v1 - iv, dsum / 8, bcf, h, (u1 - u0) / tanF }
		end
		local function step(dt)
			-- (the shot the scene asked for - the camera's own CFrame can still hold the default camera's
			--  view at this point in the frame)
			local ccf = S.camCF
			local cp = ccf.Position
			-- (a hard cut: judge at once and snap, so the new shot never opens on a fading bush)
			local cut = lastCp == nil or (cp - lastCp).Magnitude > 6
			lastCp = cp
			if cut or os.clock() >= nextT then
				nextT = os.clock() + 0.08
				local tanF = math.tan(math.rad(cam.FieldOfView) / 2)
				local vs = cam.ViewportSize
				local aspect = vs.Y > 0 and vs.X / vs.Y or 1.78
				local rects = {}
				for _, T in S.tanks do
					if T.Model and T.Model.Parent then
						local r = rectOf(T, ccf, tanF, aspect)
						if r then table.insert(rects, r) end
					end
				end
				for _, e in FOL do
					local want = false
					if e.m.Parent then
						for _, p in e.parts do
							local pos = p.Position
							local dc = (pos - cp).Magnitude
							if dc < 420 then
								local rad = p.Size.Magnitude * 0.3   -- (mesh bounds are loose: a fraction of the box)
								if dc < rad + 3 then want = true; break end
								local l = ccf:PointToObjectSpace(pos)
								local d = -l.Z
								for _, R in rects do
									-- standing inside the tank (grass through the hull, a bush it is parked in) - but not the cut
									-- branches a scene lays on the roof for camouflage, which sit up on the top of it
									local lp = R[6]:PointToObjectSpace(pos)
									local h = R[7]
									if math.abs(lp.X) < h.X + 1 and math.abs(lp.Z) < h.Z + 1 and lp.Y < h.Y * 0.2 then want = true; break end
									-- nearer the lens than the tank, and covering it on screen
									-- (low growth - wheat, grass, ferns - only parts round the tank itself: clearing a whole lane
									--  from the lens through a field looks like a mown path)
									local nearT = true
									if e.low then
										local dx, dz = math.max(math.abs(lp.X) - h.X, 0), math.max(math.abs(lp.Z) - h.Z, 0)
										nearT = dx * dx + dz * dz < 144 or (d < 12 and R[8] > 0.3)   -- (or close to the lens in front of a tank that fills the shot, where it blurs into a wall)
									end
									if nearT and d > 0.3 and d < R[5] - 1 then
										local u, v, rr = l.X / d, l.Y / d, rad / d
										local cu, cv = math.clamp(u, R[1], R[2]), math.clamp(v, R[3], R[4])
										if (u - cu) ^ 2 + (v - cv) ^ 2 < rr * rr then want = true; break end
									end
								end
								if want then break end
							end
						end
					end
					if want ~= e.want then e.want = want; fading[e] = true end
				end
			end
			for e in fading do
				local tgt = e.want and 1 or 0
				e.a = cut and tgt or (e.a + math.clamp(tgt - e.a, -dt * 5, dt * 5))
				for _, p in e.parts do if p.Parent then p.LocalTransparencyModifier = e.a end end
				if e.a == tgt then fading[e] = nil end
			end
		end
		table.insert(S.conns, RunService.RenderStepped:Connect(function(dt)
			local ok, err = pcall(step, dt)
			if not ok and not S.occErr then S.occErr = err; warn("[LegendaryCutscene] foliage: " .. tostring(err)) end
		end))
	end
	function S.fov(f, t)
		-- (a zoom still running would overwrite a cut's new FOV, or the area's after the film: it's stopped first)
		if S.fovTw then S.fovTw:Cancel(); S.fovTw = nil end
		if (t or 0) <= 0 then cam.FieldOfView = f return end
		S.fovTw = SCN.tween(cam, TweenInfo.new(t / math.max(0.25, S.speed()), Enum.EasingStyle.Sine), { FieldOfView = f })
	end
	-- (each move takes the camera over: a move still running from an earlier shot stops at once, so two
	-- shots can never fight over the camera)
	S.camGen = 0
	function S.camMove(from, to, T, ease)
		S.camGen += 1
		local gen = S.camGen
		local t = 0
		local last = nil
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			if S.camGen ~= gen then return end
			-- (a hard cut - the scene setting the camera itself - also ends a move still drifting from the last shot)
			if last and S.camCF ~= last then return end
			local k = math.min(1, t / T)
			if ease == "in" then k = k * k * k elseif ease == "out" then k = 1 - (1 - k) ^ 3 elseif ease ~= "linear" then k = k * k * (3 - 2 * k) end
			S.camCF = from:Lerp(to, k)
			last = S.camCF
		end
		if last and S.camCF ~= last then return end
		S.camCF = to
	end
	-- a camera that keeps looking at a moving subject while it drifts (returns stop)
	function S.track(posFn, lookFn)
		return S.every(function() S.camCF = CFrame.lookAt(posFn(), lookFn()) end)
	end

	-- =================================================== look ===================================================
	local keys = { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "FogColor", "FogStart", "FogEnd", "ExposureCompensation", "GeographicLatitude", "EnvironmentDiffuseScale", "EnvironmentSpecularScale", "ShadowSoftness", "ColorShift_Top", "ColorShift_Bottom" }
	local keep = {}
	for _, k in keys do keep[k] = Lighting[k] end
	-- (films start from G 0, softness 0.2, no colour shift - not the front's light pass; S.light overrides)
	Lighting.GeographicLatitude = 0; Lighting.ShadowSoftness = 0.2; Lighting.ColorShift_Top = Color3.new(); Lighting.ColorShift_Bottom = Color3.new()
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local atmKeep = atm and { Density = atm.Density, Color = atm.Color, Decay = atm.Decay, Haze = atm.Haze, Glare = atm.Glare, Offset = atm.Offset }
	-- the area's own effects are switched off while the film runs; the film grades itself
	local offFx = {}
	for _, c in Lighting:GetChildren() do
		if (c:IsA("PostEffect")) and c.Enabled then c.Enabled = false; table.insert(offFx, c) end
	end
	local cc = Instance.new("ColorCorrectionEffect"); cc.Name = "FilmCC"; cc.Parent = Lighting
	local bloom = Instance.new("BloomEffect"); bloom.Name = "FilmBloom"; bloom.Intensity = 0.7; bloom.Size = 28; bloom.Threshold = 0.92; bloom.Parent = Lighting
	local rays = Instance.new("SunRaysEffect"); rays.Name = "FilmRays"; rays.Intensity = 0.06; rays.Spread = 0.6; rays.Parent = Lighting
	local dof = Instance.new("DepthOfFieldEffect"); dof.Name = "FilmDOF"; dof.FarIntensity = 0.1; dof.NearIntensity = 0.12; dof.FocusDistance = 25; dof.InFocusRadius = 18; dof.Parent = Lighting
	S.cc, S.dof = cc, dof
	function S.grade(t)
		cc.Contrast = t.Contrast or 0.12; cc.Saturation = t.Saturation or -0.08; cc.Brightness = t.Brightness or 0
		cc.TintColor = t.Tint or Color3.new(1, 1, 1)
	end
	function S.focus(dist, radius) dof.FocusDistance = dist; dof.InFocusRadius = radius or dist * 0.6 end
	function S.light(t)
		for k, v in t do if k ~= "Atmosphere" then Lighting[k] = v end end
		if atm and t.Atmosphere then for k, v in t.Atmosphere do atm[k] = v end end
	end
	-- real terrain for a set (smooth hills, grass): every region touched is cleared to air when the film ends
	local tregs = {}
	local Terrain = workspace.Terrain
	function S.tBlock(cf, size, mat) Terrain:FillBlock(cf, size, mat); table.insert(tregs, { cf, size }) end
	function S.tBall(pos, r, mat) Terrain:FillBall(pos, r, mat); table.insert(tregs, { CFrame.new(pos), Vector3.one * r * 2 }) end
	function S.tCyl(cf, h, r, mat) Terrain:FillCylinder(cf, h, r, mat); table.insert(tregs, { cf, Vector3.new(r * 2, h, r * 2) }) end
	-- the terrain surface below a point (or nil)
	function S.groundAt(x, z)
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { Terrain }
		local h = workspace:Raycast(Vector3.new(x, SET_O.Y + 80, z), Vector3.new(0, -160, 0), rp)
		return h and h.Position.Y or SET_O.Y
	end
	-- things outside the set folder (overlay guis) to clean up at the end
	S.extras = {}
	-- looking through binoculars: black everywhere but two overlapping round lenses, a soft dark rim, a faint
	-- glass tint. Built from horizontal strips (the union of two circles, row by row). Returns a remove function.
	function S.binoculars()
		local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
		if not pg then return function() end end
		local fadeGui = ctx.Fade and ctx.Fade:FindFirstAncestorOfClass("ScreenGui")
		local g = Instance.new("ScreenGui"); g.Name = "Binoculars"; g.IgnoreGuiInset = true; g.ResetOnSpawn = false
		g.DisplayOrder = fadeGui and (fadeGui.DisplayOrder - 1) or 40
		g.Parent = pg
		table.insert(S.extras, g)
		local vp = S.cam.ViewportSize
		local W, H = math.max(vp.X, 100), math.max(vp.Y, 100)
		local r = H * 0.44
		local cx1, cx2, cy = W / 2 - r * 0.6, W / 2 + r * 0.6, H / 2
		-- the mask: the two eyepieces as one peanut-shaped opening. Outside both lenses is solid black (thin
		-- rows); the soft edge is a ring of small tiles around each lens, each turned to face the centre with a
		-- gradient running from clear on the inside to black on the outside, so the fall-off is radial and smooth
		local inner, outer = r * 0.78, r * 1.0
		local holder = Instance.new("Folder"); holder.Name = "Mask"
		local function blk(x, y, w, h)
			if w <= 0 or h <= 0 then return end
			local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.new(0, 0, 0); f.ZIndex = 3
			f.Position = UDim2.fromOffset(math.floor(x), math.floor(y)); f.Size = UDim2.fromOffset(math.ceil(w) + 1, math.ceil(h) + 1); f.Parent = holder
		end
		local rr = outer * 0.93
		local rh = 3
		for y = 0, H, rh do
			local dy = y + rh / 2 - cy
			if math.abs(dy) >= rr then blk(0, y, W, rh)
			else
				local hw = math.sqrt(rr * rr - dy * dy)
				local a1, b1, a2, b2 = cx1 - hw, cx1 + hw, cx2 - hw, cx2 + hw
				blk(0, y, a1, rh)
				if b1 < a2 then blk(b1, y, a2 - b1, rh) end
				blk(b2, y, W - b2, rh)
			end
		end
		-- three thin sub-rings, each tile sized to its own ring's arc so neighbours meet without gaps or overlaps
		-- (no visible spokes); each sub-ring carries its own slice of the smooth fall-off
		local function fall(d) local u = math.clamp((d - inner) / (outer * 0.93 - inner), 0, 1); return u * u * (3 - 2 * u) end
		local RINGS, N = 4, 150
		local band = (outer - inner) / RINGS
		for li, cxx in { cx1, cx2 } do
			local other = (li == 1) and cx2 or cx1
			for ri = 0, RINGS - 1 do
				local r0, r1 = inner + ri * band, inner + (ri + 1) * band
				local rm = (r0 + r1) / 2
				local kp = {}
				for i = 0, 6 do
					local t = i / 6                      -- 0 = outer side of this sub-ring
					kp[#kp + 1] = NumberSequenceKeypoint.new(t, 1 - fall(r1 - t * band))
				end
				local seq = NumberSequence.new(kp)
				local arcW = 2 * math.pi * rm / N + 2
				for k = 0, N - 1 do
					local th = (k + 0.5) / N * 2 * math.pi
					local px, py = cxx + math.cos(th) * rm, cy + math.sin(th) * rm
					-- tiles that would fall inside the other lens's opening are left out (the pinch)
					if math.sqrt((px - other) ^ 2 + (py - cy) ^ 2) > rm then
						local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.new(0, 0, 0); f.ZIndex = 2
						f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromOffset(px, py)
						f.Size = UDim2.fromOffset(arcW, band + 1.5); f.Rotation = math.deg(th) + 90
						local gr = Instance.new("UIGradient"); gr.Rotation = 90; gr.Transparency = seq; gr.Parent = f
						f.Parent = holder
					end
				end
			end
		end
		-- the pinch where the eyepieces meet: a soft dark notch top and bottom
		for _, sy in { -1, 1 } do
			local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.new(0, 0, 0); f.ZIndex = 3
			local hgt = H / 2 - r * 0.5
			f.AnchorPoint = Vector2.new(0.5, sy < 0 and 0 or 1)
			f.Position = UDim2.fromOffset(W / 2, sy < 0 and -r * 0.3 or H + r * 0.3)
			f.Size = UDim2.fromOffset(r * 0.26, hgt + r * 0.3)
			local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.5, 0); c.Parent = f
			local gr = Instance.new("UIGradient")
			gr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) })
			gr.Parent = f
			f.Parent = holder
		end
		holder.Parent = g
		-- the reticle: a stadia scale across the middle and range crosses down the centre
		local ink = Color3.fromRGB(20, 20, 18)
		local function line(x, y, w, h)
			local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = ink; f.BackgroundTransparency = 0.25; f.ZIndex = 4
			f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromOffset(x, y); f.Size = UDim2.fromOffset(w, h); f.Parent = g
		end
		local yb = cy + r * 0.12
		for k = -10, 10 do
			local long = k % 2 == 0
			line(W / 2 + k * r * 0.048, yb - (long and r * 0.016 or r * 0.008), 2, long and r * 0.05 or r * 0.03)
		end
		for k = 0, 4 do
			local y = yb - r * 0.1 - k * r * 0.07
			line(W / 2, y, k % 2 == 0 and r * 0.034 or r * 0.024, 2)
			if k % 2 == 0 then line(W / 2, y, 2, r * 0.034) end
		end
		local tint = Instance.new("Frame"); tint.Size = UDim2.fromScale(1, 1); tint.BorderSizePixel = 0
		tint.BackgroundColor3 = Color3.fromRGB(190, 200, 210); tint.BackgroundTransparency = 0.94; tint.ZIndex = 0; tint.Parent = g
		return function() if g.Parent then g:Destroy() end end
	end
	-- a battle going on over the horizon: smoke columns, and gun flashes winking along the skyline
	function S.distantWar(center, radius, n, rng, fromAng, toAng)
		fromAng, toAng = fromAng or 0, toAng or 360
		local pts = {}
		for _ = 1, n do
			local a = math.rad(rng:NextNumber(fromAng, toAng))
			local p = center + Vector3.new(math.cos(a) * radius * rng:NextNumber(0.85, 1.1), 0, math.sin(a) * radius * rng:NextNumber(0.85, 1.1))
			table.insert(pts, p)
			local e = S.smoke(p + Vector3.new(0, 6, 0), 0, 12, Color3.fromRGB(34, 32, 30), 6, 22, Vector3.new(0.25, 1, 0.05), 8); e.Rate = 1.6; e.Enabled = true
			local f = S.fire(p, 0, 6, 6, 1, Vector3.yAxis, 25); f.Rate = 6; f.Enabled = true
		end
		local t = 0
		S.every(function(dt)
			t -= dt
			if t > 0 then return end
			t = rng:NextNumber(0.25, 1.1)
			local p = pts[rng:NextInteger(1, #pts)] + Vector3.new(rng:NextNumber(-30, 30), rng:NextNumber(2, 10), rng:NextNumber(-30, 30))
			S.flash(p, rng:NextNumber(10, 22), Color3.fromRGB(255, 190, 120), 0.12)
		end)
	end
	-- a village church with an onion dome and its little bell tower
	function S.onionChurch(cf, col, snow)
		local wall = col or Color3.fromRGB(208, 200, 186)
		S.P("Nave", Vector3.new(10, 8, 16), cf * CFrame.new(0, 4, 0), wall, Enum.Material.Concrete)
		S.W("NaveRoof", Vector3.new(10.6, 3, 8.3), cf * CFrame.new(0, 9.5, -4.1), Color3.fromRGB(60, 74, 66), Enum.Material.Metal)
		S.W("NaveRoof", Vector3.new(10.6, 3, 8.3), cf * CFrame.new(0, 9.5, 4.1) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(60, 74, 66), Enum.Material.Metal)
		S.P("Drum", Vector3.new(6, 6, 6), cf * CFrame.new(0, 11, -2), wall, Enum.Material.Concrete, Enum.PartType.Cylinder).CFrame = cf * CFrame.new(0, 11, -2) * CFrame.Angles(0, 0, math.rad(90))
		S.ball("Onion", Vector3.new(7, 7.5, 7), cf * CFrame.new(0, 17, -2), Color3.fromRGB(46, 90, 80), Enum.Material.Metal)
		S.cone("OnionTip", 2.4, 4, cf * CFrame.new(0, 21.8, -2), Color3.fromRGB(46, 90, 80), Enum.Material.Metal)
		S.P("Cross", Vector3.new(0.2, 3, 0.2), cf * CFrame.new(0, 25, -2), Color3.fromRGB(200, 170, 80), Enum.Material.Metal)
		S.P("CrossBar", Vector3.new(1.4, 0.2, 0.2), cf * CFrame.new(0, 25.5, -2), Color3.fromRGB(200, 170, 80), Enum.Material.Metal)
		S.P("Belfry", Vector3.new(4.5, 14, 4.5), cf * CFrame.new(0, 7, 10), wall, Enum.Material.Concrete)
		S.cone("BelfryTop", 5, 6, cf * CFrame.new(0, 17, 10), Color3.fromRGB(46, 90, 80), Enum.Material.Metal)
		if snow then S.P("NaveSnow", Vector3.new(10.8, 0.4, 16.4), cf * CFrame.new(0, 11.1, 0), Color3.fromRGB(232, 238, 246), Enum.Material.Snow) end
	end
	function S.close()
		-- first stop everything the film still has running (Lighting and FOV tweens, scene threads, delayed calls),
		-- so nothing writes the film's values over the ones put back below
		SCN.close()
		for _, c in S.conns do c:Disconnect() end
		for _, x in S.extras do pcall(function() x:Destroy() end) end
		for _, r in tregs do pcall(function() Terrain:FillBlock(r[1], r[2] + Vector3.one * 8, Enum.Material.Air) end) end
		for k, v in keep do Lighting[k] = v end
		if atm and atmKeep then for k, v in atmKeep do atm[k] = v end end
		for _, c in offFx do if c.Parent then c.Enabled = true end end
		cc:Destroy(); bloom:Destroy(); rays:Destroy(); dof:Destroy()
		filmSky:Destroy()
		for _, c in skies do c.Parent = Lighting end
		if marker then marker:Destroy() end
		cam.FieldOfView = oldFov
		folder:Destroy()
	end
	function S.black(t)
		local f = ctx.Fade
		if not f then return end
		if (t or 0) <= 0 then f.BackgroundTransparency = 0 return end
		TweenService:Create(f, TweenInfo.new(t / math.max(0.25, S.speed())), { BackgroundTransparency = 0 }):Play()
		S.wait(t)
	end
	function S.unblack(t)
		local f = ctx.Fade
		if f then TweenService:Create(f, TweenInfo.new(t or 0.6), { BackgroundTransparency = 1 }):Play() end
	end
	-- a white flash over the whole screen (the shot that ends a film)
	function S.whiteout(t)
		local f = ctx.Fade
		if not f then return end
		f.BackgroundColor3 = Color3.new(1, 0.97, 0.9); f.BackgroundTransparency = 0
		S.wait(t or 0.05)
		f.BackgroundColor3 = Color3.new(0, 0, 0)
	end
	S.grade({})
	return S
end

local function ground(S, col, mat, size)
	S.P("Ground", Vector3.new(size or 1200, 2, size or 1200), CFrame.new(S.O - Vector3.new(0, 1, 0)), col, mat)
end

local Scenes = {}
-- ===================================================================================================
-- the 38 cm Raketen-Sprenggranate 4581 (as on display): a stubby round, the rear ~40% black (the rocket motor,
-- with the driving band), the front sand-yellow, a long ogive nose and a small steel fuze at the tip.
-- Built along -Z (nose forward); returns { Model, set(cf) }
-- ===================================================================================================
local function makeRocket(S, L, D)
	local m = Instance.new("Model"); m.Name = "RSprgr4581"; m.Parent = S.folder
	local black = Color3.fromRGB(22, 22, 24)
	local yellow = Color3.fromRGB(207, 183, 104)
	local steel = Color3.fromRGB(168, 170, 172)
	local parts = {}
	local function add(p, rel) p.Parent = m; table.insert(parts, { p, rel }) end
	local function cyl(len, dia, z, col, mat, refl)
		local p = Instance.new("Part"); p.Shape = Enum.PartType.Cylinder; p.Size = Vector3.new(len, dia, dia)
		p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic; p.Reflectance = refl or 0
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = true
		add(p, CFrame.new(0, 0, z) * CFrame.Angles(0, math.rad(90), 0))
		return p
	end
	-- tail: a slightly smaller base plate (the nozzle ring), then the black motor section
	cyl(0.03 * L, D * 0.9, 0.485 * L, Color3.fromRGB(40, 40, 42), Enum.Material.Metal, 0.05)
	cyl(0.42 * L, D, 0.26 * L, black, Enum.Material.SmoothPlastic, 0.12)
	-- the driving band at the black / yellow join (a slightly proud ring)
	cyl(0.028 * L, D * 1.035, 0.055 * L, Color3.fromRGB(46, 44, 40), Enum.Material.Metal, 0.08)
	-- the yellow warhead body
	cyl(0.28 * L, D, -0.08 * L, yellow, Enum.Material.SmoothPlastic, 0.04)
	-- a faint painted marking ring and stencil band on the body
	cyl(0.012 * L, D * 1.004, -0.17 * L, Color3.fromRGB(150, 128, 66), Enum.Material.SmoothPlastic)
	-- the ogive: the front half of a long ellipsoid
	do
		local p = Instance.new("Part"); p.Size = Vector3.new(D, D, 0.56 * L); p.Color = yellow; p.Material = Enum.Material.SmoothPlastic; p.Reflectance = 0.04
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = p
		add(p, CFrame.new(0, 0, -0.22 * L))
	end
	-- the fuze: a small steel cap and its point
	cyl(0.04 * L, D * 0.16, -0.488 * L, steel, Enum.Material.Metal, 0.2)
	do
		local p = Instance.new("Part"); p.Shape = Enum.PartType.Ball; p.Size = Vector3.one * D * 0.15; p.Color = steel; p.Material = Enum.Material.Metal
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		add(p, CFrame.new(0, 0, -0.508 * L))
	end
	local R = { Model = m, L = L, D = D }
	function R.set(cf)
		local list, cfs = {}, {}
		for _, e in parts do table.insert(list, e[1]); table.insert(cfs, cf * e[2]) end
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- an attachment at the tail for the motor's flame and smoke
	local tail = parts[1][1]
	R.Tail = tail
	return R
end

Scenes.BM13 = function(S)
	S.light({ ClockTime = 17.4, Brightness = 2, Ambient = Color3.fromRGB(80, 72, 70), OutdoorAmbient = Color3.fromRGB(140, 120, 110),
		FogColor = Color3.fromRGB(170, 140, 120), FogStart = 120, FogEnd = 900, ExposureCompensation = 0.1,
		Atmosphere = { Density = 0.32, Color = Color3.fromRGB(220, 170, 130), Haze = 1.6, Glare = 0.4 } })
	ground(S, Color3.fromRGB(96, 92, 62), Enum.Material.Grass)
	S.overcast(Color3.fromRGB(150, 108, 84), 160)
	S.grade({ Contrast = 0.16, Saturation = -0.12, Tint = Color3.fromRGB(255, 236, 214) })
	-- steppe: tufts, a tree line far off
	local rng = Random.new(7)
	local function clearOfBattery(p) local l = p - S.O; return not (math.abs(l.X) < 44 and l.Z > -16 and l.Z < 28) end
	for _ = 1, 40 do
		local p = S.O + Vector3.new(rng:NextNumber(-120, 120), 0, rng:NextNumber(-200, 60))
		if clearOfBattery(p) then S.ball("Tuft", Vector3.new(rng:NextNumber(1, 3), rng:NextNumber(0.6, 1.4), rng:NextNumber(1, 3)), CFrame.new(p), Color3.fromRGB(110, 104, 66), Enum.Material.Grass) end
	end
	for _ = 1, 60 do
		S.leafTree(S.O + Vector3.new(rng:NextNumber(-260, 260), 0, rng:NextNumber(-360, -280)), rng:NextNumber(14, 24), rng, Color3.fromRGB(70, 78, 42))
	end
	for _ = 1, 14 do
		local x = rng:NextNumber() < 0.5 and rng:NextNumber(-180, -50) or rng:NextNumber(50, 180)
		S.leafTree(S.O + Vector3.new(x, 0, rng:NextNumber(-200, 40)), rng:NextNumber(12, 18), rng, Color3.fromRGB(84, 86, 44))
	end
	for _ = 1, 8 do
		local x = rng:NextNumber() < 0.5 and rng:NextNumber(-110, -40) or rng:NextNumber(40, 110)
		S.haystack(S.O + Vector3.new(x, 0, rng:NextNumber(-180, -40)), rng, false)
	end
	S.P("Road", Vector3.new(7, 0.14, 400), CFrame.new(S.O + Vector3.new(-48, 0.05, -100)) * A3(0, 4, 0), Color3.fromRGB(120, 100, 76), Enum.Material.Mud)
	S.poles(S.O + Vector3.new(-56, 0, 80), S.O + Vector3.new(-56, 0, -280), 9, rng)
	for k = 0, 4 do
		S.house(CFrame.new(S.O + Vector3.new(70 + k * 18, 0, -250 - rng:NextNumber(0, 20))) * A3(0, rng:NextNumber(-20, 20), 0), rng:NextNumber(9, 12), 7, 4.4, rng, { Wall = Color3.fromRGB(198, 186, 164), Roof = Color3.fromRGB(110, 96, 74), RoofMat = Enum.Material.Grass, Smoke = k % 2 == 0 })
	end
	for _ = 1, 120 do
		local p = S.O + Vector3.new(rng:NextNumber(-140, 140), 0, rng:NextNumber(-220, 60))
		if clearOfBattery(p) then S.ball("Tuft", Vector3.new(rng:NextNumber(1, 2.6), rng:NextNumber(0.5, 1.3), rng:NextNumber(1, 2.6)), CFrame.new(p), Color3.fromRGB(110, 104, 66):Lerp(Color3.fromRGB(140, 120, 70), rng:NextNumber(0, 0.5)), Enum.Material.Grass) end
	end
	require(SQ.CutsceneBackdrops).BM13(S, Random.new(43), A3)   -- the far scenery: ridges, a village, birches, the front burning
	-- THE TARGET: a German forward base out on the steppe - panzers parked up, tents, a bunker, fuel, gun pits
	local GB = CFrame.new(S.O + Vector3.new(-10, 0, -235))
	local targets = {}
	local function addT(kind, pos, obj) table.insert(targets, { Kind = kind, Pos = pos, Obj = obj, Alive = true }) end
	do
		local grey = Color3.fromRGB(96, 98, 92)
		local canvas = Color3.fromRGB(118, 112, 88)
		local sand = Color3.fromRGB(150, 134, 102)
		-- panzers in a loose park, guns every which way
		for _, e in { { "PzIV", -40, 6, 20 }, { "PzIIIE", -24, -6, -15 }, { "PzIV", -6, 10, 35 }, { "PzIIIE", 12, -4, 5 }, { "PzIIIJ1", 30, 8, -30 }, { "PzIV", 46, -10, 60 } } do
			local cf = GB * CFrame.new(e[2], 0, e[3]) * A3(0, e[4], 0)
			local P = S.tank(e[1], cf)
			if P then addT("Tank", cf.Position, P) end
		end
		-- tents: canvas ridge tents in two rows
		for k = 0, 5 do
			local cf = GB * CFrame.new(-36 + k * 9, 0, -22 - (k % 2) * 3) * A3(0, rng:NextNumber(-8, 8), 0)
			local parts = {}
			local cv = canvas:Lerp(Color3.fromRGB(96, 92, 70), rng:NextNumber(0, 0.5))
			for _, sx in { -1, 1 } do
				table.insert(parts, S.W("Tent", Vector3.new(4.5, 2.6, 1.9), cf * CFrame.new(sx * 0.95, 1.3, 0) * A3(0, sx * 90, 0), cv, Enum.Material.Fabric))
				-- the end walls (the triangle at each end) and a dark door flap at the front
				table.insert(parts, S.W("TentEnd", Vector3.new(0.06, 2.6, 1.9), cf * CFrame.new(sx * 0.95, 1.3, -2.24) * A3(0, sx == 1 and 180 or 0, 0), cv:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Fabric))
				table.insert(parts, S.W("TentEnd", Vector3.new(0.06, 2.6, 1.9), cf * CFrame.new(sx * 0.95, 1.3, 2.24) * A3(0, sx == 1 and 180 or 0, 0), cv:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Fabric))
				-- guy ropes to pegs
				for _, z in { -2.2, 0, 2.2 } do
					local top, peg = (cf * CFrame.new(sx * 1.5, 1.0, z)).Position, (cf * CFrame.new(sx * 3.0, 0.05, z)).Position
					table.insert(parts, S.P("Rope", Vector3.new(0.03, 0.03, (peg - top).Magnitude), CFrame.lookAt((top + peg) / 2, peg), Color3.fromRGB(150, 140, 110), Enum.Material.Fabric))
					table.insert(parts, S.P("Peg", Vector3.new(0.08, 0.3, 0.08), CFrame.new(peg), Color3.fromRGB(70, 58, 46), Enum.Material.Wood))
				end
			end
			table.insert(parts, S.P("Door", Vector3.new(0.9, 1.7, 0.05), cf * CFrame.new(0, 0.85, -2.27), Color3.fromRGB(26, 24, 20), Enum.Material.Fabric))
			table.insert(parts, S.P("Ridge", Vector3.new(0.1, 0.1, 4.7), cf * CFrame.new(0, 2.62, 0), Color3.fromRGB(70, 58, 46), Enum.Material.Wood))
			table.insert(parts, S.P("TentPole", Vector3.new(0.12, 2.7, 0.12), cf * CFrame.new(0, 1.35, 2.2), Color3.fromRGB(70, 58, 46), Enum.Material.Wood))
			table.insert(parts, S.P("TentPole", Vector3.new(0.12, 2.7, 0.12), cf * CFrame.new(0, 1.35, -2.2), Color3.fromRGB(70, 58, 46), Enum.Material.Wood))
			addT("Tent", cf.Position, parts)
		end
		-- a concrete command bunker with a firing slit, sandbagged
		do
			local cf = GB * CFrame.new(-2, 0, -38)
			S.P("Bunker", Vector3.new(12, 3.6, 8), cf * CFrame.new(0, 1.8, 0), grey, Enum.Material.Concrete)
			S.P("BunkerRoof", Vector3.new(13, 0.8, 9), cf * CFrame.new(0, 4.0, 0), grey:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Concrete)
			S.P("Slit", Vector3.new(6, 0.5, 0.2), cf * CFrame.new(0, 2.6, 4.02), Color3.fromRGB(12, 12, 12))
			S.P("Mast", Vector3.new(0.2, 12, 0.2), cf * CFrame.new(4.5, 10, 0), Color3.fromRGB(46, 46, 46), Enum.Material.Metal)
			for x = -5.5, 5.5, 1.3 do for layer = 0, 1 do S.sandbag(cf * CFrame.new(x + (layer % 2) * 0.6, 0.3 + layer * 0.5, 4.8), rng) end end
			S.ball("Earth", Vector3.new(15, 2.4, 10), cf * CFrame.new(0, 4.2, -1.5), Color3.fromRGB(88, 76, 58), Enum.Material.Ground)
			local net = S.P("CamoNet", Vector3.new(14, 0.08, 10), cf * CFrame.new(0, 4.9, 0) * A3(4, 0, -3), Color3.fromRGB(80, 86, 54), Enum.Material.Fabric)
			net.Transparency = 0.35
			for i = 1, 4 do S.P("Step", Vector3.new(2, 0.3, 0.8), cf * CFrame.new(-6.5, 0.15 + i * 0.3, 2.2 - i * 0.8), Color3.fromRGB(110, 106, 98), Enum.Material.Concrete) end
			addT("Bunker", cf.Position, nil)
		end
		-- fuel dumps: stacks of drums
		for _, e in { { 30, -28 }, { -50, -18 }, { 56, 14 } } do
			local c = GB * CFrame.new(e[1], 0, e[2])
			for r = 0, 2 do for q = 0, 3 do
				S.P("Drum", Vector3.new(1.4, 1.0, 1.0), c * CFrame.new(q * 1.05 - 1.5, 0.7, r * 1.05) * A3(0, 0, 90), Color3.fromRGB(70, 74, 60):Lerp(Color3.fromRGB(110, 60, 40), rng:NextNumber(0, 0.4)), Enum.Material.Metal, Enum.PartType.Cylinder)
			end end
			addT("Fuel", c.Position, nil)
		end
		-- gun pits: dug-in Pak 40s covering the approach
		for _, e in { { -60, 22, 10 }, { 22, 26, -12 }, { 64, 30, 18 } } do
			local c = GB * CFrame.new(e[1], 0, e[2]) * A3(0, e[3], 0)
			S.gunPit(c, rng)
			addT("Gun", c.Position, nil)
		end
		-- crates, a barbed-wire line along the front, a wooden hut
		for _ = 1, 14 do
			S.P("Crate", Vector3.new(1.4, 1, 1), GB * CFrame.new(rng:NextNumber(-60, 60), 0.5, rng:NextNumber(-30, 30)) * A3(0, rng:NextNumber(0, 90), 0), Color3.fromRGB(96, 82, 56), Enum.Material.WoodPlanks)
		end
		for x = -70, 70, 4 do
			S.P("Picket", Vector3.new(0.15, 1.6, 0.15), GB * CFrame.new(x, 0.8, 40), Color3.fromRGB(70, 60, 50), Enum.Material.Wood)
			S.P("Wire", Vector3.new(4, 0.04, 0.04), GB * CFrame.new(x + 2, 1.2, 40), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
			S.P("Wire", Vector3.new(4, 0.04, 0.04), GB * CFrame.new(x + 2, 0.6, 40) * A3(0, 0, 8), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
		end
		S.house(GB * CFrame.new(-30, 0, -40) * A3(0, 12, 0), 9, 6, 3.6, rng, { Wall = Color3.fromRGB(120, 96, 70), Mat = Enum.Material.WoodPlanks, Roof = Color3.fromRGB(80, 70, 58), RoofMat = Enum.Material.WoodPlanks })
		-- churned ground through the park
		S.P("Mud", Vector3.new(120, 0.1, 70), GB * CFrame.new(0, 0.05, 0), Color3.fromRGB(92, 82, 62), Enum.Material.Mud)
	end
	-- a target goes up when a rocket lands on it
	local function wreck(tg)
		if not tg.Alive then return end
		tg.Alive = false
		local p = tg.Pos + Vector3.new(0, 1.5, 0)
		if tg.Kind == "Tank" then
			local P = tg.Obj
			S.bigBlast(p, 1.1, Color3.fromRGB(110, 96, 74))
			for _, part in P.Model:GetDescendants() do if part:IsA("BasePart") then part.Color = part.Color:Lerp(Color3.fromRGB(28, 24, 22), 0.7) end end
			local f = S.fire(p, 0, 2.6, 6, 0.9, Vector3.yAxis, 25); f.Rate = 26; f.Enabled = true
			local sm = S.smoke(p + Vector3.new(0, 2, 0), 0, 3.5, Color3.fromRGB(26, 24, 22), 7, 9, Vector3.yAxis, 10); sm.Rate = 7; sm.Enabled = true
			-- the turret thrown up and over
			if P.Turret then
				local r, t, v, base0 = P.Turret, 0, Vector3.new(rng:NextNumber(-5, 5), 24, rng:NextNumber(-5, 5)), P.Base
				S.every(function(dt)
					t += dt
					if t > 2 then return end
					local h = math.max(0, v.Y * t - 25 * t * t)
					local piv = base0 * CFrame.new(v.X * t * 0.3, P.Lift + h, v.Z * t * 0.3) * r.Pivot * CFrame.Angles(t * 2.2, r.Yaw, t * 1.6)
					local list, cfs = {}, {}
					for _, e in r.Parts do table.insert(list, e[1]); table.insert(cfs, piv * e[2]) end
					for _, e in r.GunParts do table.insert(list, e[1]); table.insert(cfs, piv * (r.GunRel or CFrame.new()) * e[2]) end
					workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
				end)
			end
		elseif tg.Kind == "Tent" then
			for _, part in tg.Obj do
				local c0, t, v = part.CFrame, 0, Vector3.new(rng:NextNumber(-8, 8), rng:NextNumber(14, 22), rng:NextNumber(-8, 8))
				local sp = Vector3.new(rng:NextNumber(-4, 4), rng:NextNumber(-4, 4), rng:NextNumber(-4, 4))
				S.every(function(dt)
					t += dt
					if not part.Parent or t > 2.5 then return end
					local pos = c0.Position + v * t + Vector3.new(0, -30, 0) * 0.5 * t * t
					if pos.Y < S.O.Y + 0.3 then pos = Vector3.new(pos.X, S.O.Y + 0.3, pos.Z) end
					part.CFrame = CFrame.new(pos) * c0.Rotation * CFrame.Angles(sp.X * t, sp.Y * t, sp.Z * t)
					part.Color = part.Color:Lerp(Color3.fromRGB(30, 26, 22), dt)
				end)
			end
			local f = S.fire(p, 0, 1.6, 4, 0.7, Vector3.yAxis, 30); f.Rate = 14; f.Enabled = true
		elseif tg.Kind == "Fuel" then
			-- the fuel goes up in a rolling fireball
			S.bigBlast(p, 1.6, Color3.fromRGB(110, 96, 74))
			S.fire(p, 30, 7, 20, 1.2, Vector3.yAxis, 40)
			local f = S.fire(p, 0, 4, 9, 1.0, Vector3.yAxis, 25); f.Rate = 30; f.Enabled = true
			local sm = S.smoke(p + Vector3.new(0, 5, 0), 0, 6, Color3.fromRGB(20, 18, 16), 9, 12, Vector3.yAxis, 10); sm.Rate = 8; sm.Enabled = true
		else
			S.bigBlast(p, 0.9, Color3.fromRGB(110, 96, 74))
			local sm = S.smoke(p, 0, 3, Color3.fromRGB(40, 36, 32), 5, 8, Vector3.yAxis, 12); sm.Rate = 4; sm.Enabled = true
		end
	end

	-- the battery: four launchers in line abreast, rails toward the enemy (-Z)
	local base = CFrame.lookAt(S.O, S.O + Vector3.new(0, 0, -1))
	local lanes = {}
	for k = 1, 4 do
		local cf = base * CFrame.new((k - 2.5) * 9, 0, 0)
		local T = S.tank("BM13", cf)
		if T then table.insert(lanes, T) end
	end
	-- the racks: down for travel at first; each truck's rockets, in firing order (outer pairs first)
	local RACK = math.rad(42)
	for _, T in lanes do
		T.Rockets = {}
		if T.Turret then
			for _, e in T.Turret.GunParts do if e[1].Name:find("Rocket") then table.insert(T.Rockets, e[1]) end end
			table.sort(T.Rockets, function(p, q)
				local lp, lq = T.Model:GetPivot():PointToObjectSpace(p.Position), T.Model:GetPivot():PointToObjectSpace(q.Position)
				if math.abs(lp.X - lq.X) > 0.05 then return math.abs(lp.X) > math.abs(lq.X) end
				return lp.Y > lq.Y
			end)
			T.Turret.Pitch = 0
		end
		T.place()
	end
	S.every(function(dt)
		for _, T in lanes do
			if T.Shake > 0 then T.Shake = math.max(0, T.Shake - dt * 5) end
			T.place()
		end
	end)

	-- THE CREW and their trench (kept in their own module: Squads.CutsceneCrew)
	do
		local mod = SQ:FindFirstChild("CutsceneCrew")
		if mod then
			local ok, e = pcall(function() require(mod)(S, base, lanes, rng, A3, SQ) end)
			if not ok then warn("[LegendaryCutscene] crew: " .. tostring(e)) end
		end
	end
	-- the commander: off the end of the line, turned toward the battery
	local cmdAt = base * CFrame.new(-26, 0, 6) * A3(0, -60, 0)
	-- (the player who unlocked it, in his own avatar; a soldier only if there's no character to copy)
	local cmd = S.actor(cmdAt, 3.1) or (S.kitSoldier and S.kitSoldier(cmdAt, 3.1, "SU"))
	-- his body is driven by springs toward target poses, so every move eases in and settles like a person's
	local tgt, cur, rate = {}, {}, {}
	local lunge, lungeT = CFrame.new(), CFrame.new()
	local function want(t, r) for j, v in t do tgt[j] = v; rate[j] = r or 7 end end
	want({ RS = A3(8, 0, 6), RE = A3(12, 0, 0), LS = A3(10, 0, -8), LE = A3(30, 0, 0), Waist = A3(0, -6, 0), Neck = A3(0, 28, 0) })
	local life = 0
	local tremble = 0
	if cmd then
		S.every(function(dt)
			life += dt
			local p = {}
			for j, v in tgt do
				cur[j] = (cur[j] or CFrame.new()):Lerp(v, 1 - math.exp(-dt * (rate[j] or 7)))
				p[j] = cur[j]
			end
			-- breathing, a little sway, and the raised arm trembling with tension
			local br = math.sin(life * 1.9)
			p.Waist = (p.Waist or CFrame.new()) * A3(br * 1.2, math.sin(life * 0.6) * 1.5, 0)
			p.Neck = (p.Neck or CFrame.new()) * A3(-br * 0.8, 0, 0)
			if tremble > 0 and p.LS then p.LS = p.LS * A3(math.sin(life * 31) * tremble, 0, math.sin(life * 23) * tremble * 0.6) end
			cmd.pose(p)
			lunge = lunge:Lerp(lungeT, 1 - math.exp(-dt * 9))
			cmd.place(cmdAt * lunge * CFrame.new(0, br * 0.01, 0))
		end)
	end

	-- SHOT 1: behind his shoulder, the battery in the haze - the racks grind up to firing elevation
	S.fov(50)
	S.camCF = cmdAt * CFrame.new(1.6, (cmd and cmd.Hip or 2) * 1.6, 5.5) * A3(-4, -12, 0)
	S.focus(24, 18)
	S.unblack(0.8)
	S.sound(SND.Wind, S.O, 0.35, 1)
	SCN.spawn(function() S.camMove(S.camCF, S.camCF * CFrame.new(0.4, 0.1, -1.6), 3.4, "linear") end)
	S.wait(0.5)
	-- he looks along the line, checking each truck
	want({ Neck = A3(-4, 10, 0), Waist = A3(0, 6, 0) }, 3)
	local gears = {}
	for k, T in lanes do
		SCN.delay((k - 1) * 0.28, function()
			if not S.folder.Parent then return end
			table.insert(gears, S.sound(SND.Gear, T.Base.Position, 0.22, 0.5 + k * 0.03, true))
			local t0 = 0
			local stop
			stop = S.every(function(dt)
				t0 += dt
				local k2 = math.clamp(t0 / 2.4, 0, 1)
				local e = k2 * k2 * k2 * (k2 * (k2 * 6 - 15) + 10)
				if T.Turret then T.Turret.Pitch = RACK * e end
				if k2 >= 1 then
					T.Shake = 0.25          -- (the rack clunks home)
					stop()
				end
			end)
		end)
	end
	S.wait(1.4)
	want({ Neck = A3(0, 30, 0), Waist = A3(0, -6, 0) }, 3)
	S.wait(1.6)
	for _, g in gears do if g.Parent then g:Stop() end end

	-- SHOT 2: low beside him, his profile against the raised racks. He sets himself... the arm goes up...
	-- (the camera sits off his left side and looks between him and the battery, so both share the frame)
	local heroP = (cmdAt * CFrame.new(-7.5, 1.0, 1.5)).Position
	local u1 = ((cmdAt * CFrame.new(0, 2.6, 0)).Position - heroP).Unit
	local u2 = ((base * CFrame.new(0, 3, 0)).Position - heroP).Unit
	local hero = CFrame.lookAt(heroP, heroP + (u1 * 1.15 + u2))
	S.fov(55)
	S.camCF = hero
	S.focus(7.6, 4)
	SCN.spawn(function() S.camMove(hero, hero * CFrame.new(0.2, 0.05, -1.2), 2.6, "linear") end)
	S.wait(0.35)
	-- the turn of the head to the guns, the weight settles back, a breath
	want({ Neck = A3(4, 0, 0), Waist = A3(4, 0, 0), LS = A3(-18, 0, -8), LE = A3(30, 0, 0), RS = A3(-10, 0, 10), RE = A3(20, 0, 0) }, 6)
	lungeT = CFrame.new(0, 0, 0.18)
	S.wait(0.4)
	-- the arm whips up overhead, fist clenched, and holds - trembling
	want({ LS = A3(150, 0, -16), LE = A3(10, 0, 0), Waist = A3(8, 0, 0), Neck = A3(10, 0, 0), RS = A3(-14, 0, 18), RE = A3(36, 0, 0) }, 11)
	S.wait(0.35)
	tremble = 1.4
	S.wait(1.0)
	-- "OGON'!" - he throws the arm down at the enemy and drives his whole body into it
	tremble = 0
	want({ LS = A3(70, 0, 4), LE = A3(0, 0, 0), Waist = A3(-14, 0, 0), Neck = A3(8, 0, 0), RS = A3(-40, 0, 10), RE = A3(55, 0, 0) }, 26)
	lungeT = CFrame.new(0, -0.1, -0.55)
	S.shake = 0.35
	S.wait(0.12)
	-- (follow-through: the arm overshoots and comes back to point)
	want({ LS = A3(88, 0, 4), Waist = A3(-8, 0, 0) }, 9)
	S.wait(0.28)

	-- SHOT 3: low along the line - the first rockets tear off the rails over the camera
	S.fov(58)
	S.camGen += 1
	S.camCF = base * CFrame.new(-34, 2.2, 18) * A3(4, -48, 0)
	S.focus(30, 30)
	local flying = {}
	local SALVO_G = Vector3.new(0, -40, 0)
	local function launch(T, idx)
		local p = T.Rockets[idx]
		if not p then return end
		local _, dir = T.muzzle()
		local at = p.CFrame
		p.Transparency = 1
		local r = p:Clone()
		r.Transparency = 0; r.Anchored = true; r.CanCollide = false; r.CanQuery = false
		for _, c in r:GetChildren() do c:Destroy() end
		r.Parent = S.folder
		-- (the rocket keeps the attitude it had on the rail RELATIVE to its line of flight - nose leading. The rail
		-- model's part isn't built nose-along-LookVector, so pointing its LookVector down the flight path flew it
		-- tail-first)
		local railRel = CFrame.lookAt(Vector3.zero, dir):ToObjectSpace(at.Rotation)
		-- the motor's flame and smoke come out of the TAIL (the rail end), streaming back along the flight line
		local sz = p.Size
		local long = math.max(sz.X, sz.Y, sz.Z)
		local tailLocal = at:VectorToObjectSpace(-dir) * long * 0.5
		local a0 = Instance.new("Attachment"); a0.Parent = r
		a0.CFrame = CFrame.lookAt(tailLocal, tailLocal + at:VectorToObjectSpace(-dir))
		local fire = Instance.new("ParticleEmitter"); fire.Texture = TEX_FIRE; fire.EmissionDirection = Enum.NormalId.Front; fire.Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 110, 40))
		fire.Size = S.NS(0, 0.8, 1, 0.15); fire.Lifetime = NumberRange.new(0.06, 0.12); fire.Rate = 140; fire.Speed = NumberRange.new(5, 9)
		fire.LightEmission = 0.9; fire.LightInfluence = 0; fire.Parent = a0
		local trail = Instance.new("ParticleEmitter"); trail.Texture = TEX_SMOKE; trail.Color = ColorSequence.new(Color3.fromRGB(206, 198, 188), Color3.fromRGB(150, 142, 134))
		trail.Size = S.NS(0, 0.25, 0.2, 0.8, 1, 2.6); trail.Transparency = S.NS(0, 0.45, 0.6, 0.75, 1, 1)
		trail.Lifetime = NumberRange.new(1.8, 3); trail.Rate = 30; trail.Speed = NumberRange.new(0.3, 1.2); trail.Drag = 1; trail.LightInfluence = 0.9
		trail.Rotation = NumberRange.new(0, 360); trail.RotSpeed = NumberRange.new(-40, 40); trail.EmissionDirection = Enum.NormalId.Front; trail.Parent = a0
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 90); l.Range = 14; l.Brightness = 3; l.Parent = r
		-- ignition: the flash on the rail and the blast-back boiling out behind and under the truck
		S.flash(at.Position - dir * 0.6, 2.2, Color3.fromRGB(255, 190, 110), 0.08)
		S.smoke(at.Position - dir * 1.5, 5, 2.2, Color3.fromRGB(206, 196, 178), 12, 4.5, -dir + Vector3.new(0, -0.2, 0), 35)
		if idx % 4 == 1 then S.smoke(T.Base.Position + Vector3.new(0, 0.5, 0), 4, 3, Color3.fromRGB(186, 172, 150), 8, 5, Vector3.new(0, 0.3, 0) - T.Base.LookVector, 70) end
		T.Shake = math.max(T.Shake, 0.35)
		-- the sound of the salvo: a deep tearing roar off the rails (pitched down, never twice the same), a rush of
		-- air on every rocket, so sixteen in a row build into one long ripping howl - not one thin note repeated
		if idx % 2 == 1 then S.sound(SND.Katyusha, at.Position, 0.32, 0.62 + math.random() * 0.16, false, 60) end
		S.sound(SND.Whoosh or SND.Katyusha, at.Position, 0.22, 0.5 + math.random() * 0.25, false, 50)
		if idx % 4 == 1 then S.sound(SND.Boom, at.Position, 0.12, 1.4 + math.random() * 0.3, false, 60) end
		local tg = targets[math.random(1, #targets)]
		local aim = CFrame.new(tg.Pos + Vector3.new(math.random(-9, 9), 0, math.random(-9, 9)))
		local FT = 3.35
		local v0 = (aim.Position - at.Position - SALVO_G * 0.5 * FT * FT) / FT
		table.insert(flying, { R = r, Fire = fire, Start = at.Position, V0 = v0, FT = FT, Age = 0, Light = l, Rel = railRel, Idx = idx })
	end
	local hits = 0
	S.every(function(dt)
		for i = #flying, 1, -1 do
			local f = flying[i]
			f.Age += dt
			-- it starts from rest on the rail and accelerates off it, then rides its arc; the motor burns out on the way up
			local t = f.Age
			local tau = t < 0.3 and t * t / 0.6 or t - 0.15
			local vel = f.V0 + SALVO_G * tau
			f.Pos = f.Start + f.V0 * tau + SALVO_G * 0.5 * tau * tau
			if tau > 1.3 then f.Fire.Enabled = false; f.Light.Enabled = false end
			if f.R.Parent then f.R.CFrame = CFrame.lookAt(f.Pos, f.Pos + vel) * (f.Rel or CFrame.new()) end
			-- the howl of them coming down (every third one, falling in pitch as it drops)
			if not f.Howled and tau > f.FT - 1.3 and f.Idx % 3 == 0 then
				f.Howled = true
				S.sound(SND.Whoosh or SND.Katyusha, f.Pos, 0.4, 0.42 + math.random() * 0.12, false, 120)
			end
			if tau >= f.FT or f.Age > 9 then
				-- the strike, out on the horizon: a flash, a burst of earth, a column of smoke
				hits += 1
				local gp = Vector3.new(f.Pos.X, S.O.Y, f.Pos.Z)
				S.flash(gp + Vector3.new(0, 4, 0), 30, Color3.fromRGB(255, 190, 120), 0.22)
				S.fire(gp, 8, 8, 30, 0.45, Vector3.yAxis, 35)
				S.smoke(gp, 5, 9, Color3.fromRGB(116, 100, 80), 34, 3.5, Vector3.yAxis, 30)
				if hits % 2 == 0 then S.smoke(gp, 5, 13, Color3.fromRGB(52, 46, 40), 14, 10, Vector3.yAxis, 18) end
				if hits % 3 == 0 then S.sound(SND.Boom, gp, 0.55, 0.7 + math.random() * 0.25, false, 2000) end
				if hits % 7 == 0 then S.sound(SND.Expl, gp, 0.5, 0.8 + math.random() * 0.2, false, 2000) end
				for _, tg in targets do if tg.Alive and (tg.Pos - gp).Magnitude < 9 then wreck(tg) end end
				f.R:Destroy()
				table.remove(flying, i)
			end
		end
	end)
	-- the ripple: each launcher in turn, its sixteen rockets in quick succession
	local N = 16
	for i = 1, N do
		for k, T in lanes do SCN.delay((k - 1) * 0.08, function() if S.folder.Parent then launch(T, i) end end) end
		S.shake = 0.45
		S.wait(0.24)
		if i == 6 then
			-- SHOT 4: right behind the trucks, low, the rails flaming and the sky filling with trails
			S.fov(62)
			S.camCF = CFrame.lookAt((base * CFrame.new(4, 3.2, 16)).Position, (base * CFrame.new(-2, 30, -60)).Position)
			S.focus(14, 30)
			SCN.spawn(function() S.camMove(S.camCF, S.camCF * CFrame.new(0, 0.8, 2), 2.4, "linear") end)
		elseif i == 8 then
			-- SHOT 5: up high behind the battery, looking out over the steppe as the salvo comes down on the horizon
			S.fov(48)
			S.camCF = CFrame.lookAt((base * CFrame.new(-14, 22, 34)).Position, (base * CFrame.new(0, 6, -250)).Position)
			S.focus(200, 400)
			SCN.spawn(function() S.camMove(S.camCF, S.camCF * CFrame.new(0, -1.5, -12), 3.0, "linear") end)
		elseif i == 13 then
			-- SHOT 6: on the German side, low behind a parked panzer, as the salvo comes down all round the base
			S.fov(55)
			local gbCam = CFrame.lookAt((GB * CFrame.new(30, 2.2, 30)).Position, (GB * CFrame.new(-8, 3, -12)).Position)
			S.camCF = gbCam
			S.focus(30, 40)
			S.grade({ Contrast = 0.26, Saturation = -0.1, Tint = Color3.fromRGB(255, 226, 196) })
			SCN.spawn(function() S.camMove(gbCam, gbCam * CFrame.new(-4, 0.8, 3), 5.5, "linear") end)
		end
	end
	-- whatever the salvo missed, the last rockets find
	S.wait(1.6)
	for _, tg in targets do if tg.Alive and math.random() < 0.7 then SCN.delay(math.random() * 1.2, function() if S.folder.Parent then wreck(tg) end end) end end
	S.wait(2.2)
	S.black(0.8)
end


-- ===================================================================================================
-- T-35 - winter, 1941. The land battleship ploughs through the snow; each of its five turrets takes its own
-- enemy - the 45 mm guns fore and aft, the machine-gun turrets hosing yellow tracer, the 76 mm on top - while
-- German shells ring off it. Then the main gun swings round onto you.
-- ===================================================================================================
Scenes.T35 = function(S)
	S.light({ ClockTime = 14.8, Brightness = 1.6, Ambient = Color3.fromRGB(140, 148, 166), OutdoorAmbient = Color3.fromRGB(160, 170, 190),
		FogColor = Color3.fromRGB(196, 206, 220), FogStart = 25, FogEnd = 330, ExposureCompensation = -0.15, GeographicLatitude = 56,
		Atmosphere = { Density = 0.38, Color = Color3.fromRGB(206, 216, 232), Decay = Color3.fromRGB(150, 160, 186), Haze = 2.4, Glare = 0.1, Offset = 0.05 } })
	S.grade({ Contrast = 0.16, Saturation = -0.22, Tint = Color3.fromRGB(232, 240, 255) })
	ground(S, Color3.fromRGB(228, 232, 240), Enum.Material.Snow)
	S.overcast(Color3.fromRGB(118, 124, 136), 110)
	local O = S.O
	local rng = Random.new(1941)
	local SNOW = Color3.fromRGB(226, 232, 240)
	-- drifts, a frozen birch wood all round, fence posts, burnt-out hulks smoking
	for _ = 1, 50 do
		local p = O + Vector3.new(rng:NextNumber(-150, 150), 0, rng:NextNumber(-150, 150))
		if (p - O).Magnitude > 14 then
			S.ball("Drift", Vector3.new(rng:NextNumber(6, 18), rng:NextNumber(1.2, 3.5), rng:NextNumber(5, 14)), CFrame.new(p) * A3(0, rng:NextNumber(0, 180), 0), SNOW, Enum.Material.Snow)
		end
	end
	-- the forest edge all round: dark firs heavy with snow, bare birches in front of them
	-- (the real snow-laden spruce and bare winter trees from the prop set, not stick-and-cone stand-ins)
	local function tree(name, p, h)
		local cf = CFrame.new(p) * A3(rng:NextNumber(-3, 3), rng:NextNumber(0, 360), rng:NextNumber(-3, 3))
		return S.prop(name, cf, h) or (name == "SnowPine" and S.pine(p, h, rng, true)) or S.birch(p, h, rng)
	end
	for _ = 1, 110 do
		local an, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(105, 175)
		local p = O + Vector3.new(math.cos(an) * r, 0, math.sin(an) * r)
		tree(rng:NextNumber() < 0.8 and "SnowPine" or "DeadTree", p, rng:NextNumber(16, 28))
	end
	for _ = 1, 40 do
		local an, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(70, 110)
		local p = O + Vector3.new(math.cos(an) * r, 0, math.sin(an) * r)
		if math.abs(p.X - O.X - 38) > 8 then tree(rng:NextNumber() < 0.6 and "DeadTree" or "SnowPine", p, rng:NextNumber(12, 20)) end
	end
	-- a road across the field: churned grey snow, two ruts, and the telegraph line beside it
	S.P("Road", Vector3.new(9, 0.12, 420), CFrame.new(O + Vector3.new(38, 0.04, -40)), Color3.fromRGB(196, 202, 212), Enum.Material.Snow)
	for _, rx in { 35.6, 40.4 } do S.P("Rut", Vector3.new(1.1, 0.14, 420), CFrame.new(O + Vector3.new(rx, 0.06, -40)), Color3.fromRGB(150, 150, 152), Enum.Material.Mud) end
	S.poles(O + Vector3.new(45, 0, 150), O + Vector3.new(45, 0, -230), 10, rng)
	-- the T-35's own tracks through the snow behind it
	for _, sx in { -1, 1 } do
		S.P("Track", Vector3.new(1.3, 0.12, 130), CFrame.new(O + Vector3.new(sx * 1.85, 0.05, 80)), Color3.fromRGB(176, 184, 198), Enum.Material.Snow)
		S.P("Berm", Vector3.new(0.5, 0.35, 130), CFrame.new(O + Vector3.new(sx * 2.75, 0.12, 80)), Color3.fromRGB(236, 240, 248), Enum.Material.Snow)
	end
	-- a village: log cottages with snow on the roofs, one burnt out and still smoking
	for _, h in { { -78, -58, 20, false }, { -96, -22, 70, true }, { -62, -98, -10, false }, { 82, -92, 160, false } } do
		local cf = CFrame.new(O + Vector3.new(h[1], 0, h[2])) * A3(0, h[3], 0)
		S.house(cf, rng:NextNumber(10, 13), rng:NextNumber(7, 8.5), 4.6, rng, { Wall = Color3.fromRGB(104, 78, 58), Mat = Enum.Material.WoodPlanks, Roof = Color3.fromRGB(84, 70, 58), RoofMat = Enum.Material.WoodPlanks, Snow = true, Ruined = h[4], Smoke = not h[4] })
		if h[4] then
			local p = (cf * CFrame.new(0, 3, 0)).Position
			local f = S.fire(p, 0, 2.2, 4, 0.8, Vector3.yAxis, 25); f.Rate = 20; f.Enabled = true
			local sm = S.smoke(p + Vector3.new(0, 4, 0), 0, 3, Color3.fromRGB(34, 32, 30), 6, 9, Vector3.yAxis, 12); sm.Rate = 6; sm.Enabled = true
		end
	end
	S.fence(O + Vector3.new(-56, 0, -110), O + Vector3.new(-56, 0, -8), rng, true)
	S.fence(O + Vector3.new(-56, 0, -8), O + Vector3.new(-110, 0, -8), rng, true)
	for _, p in { { -46, -70 }, { -40, -40 }, { 60, -60 } } do S.haystack(O + Vector3.new(p[1], 0, p[2]), rng, true) end
	S.onionChurch(CFrame.new(O + Vector3.new(-120, 0, -70)) * A3(0, 30, 0), Color3.fromRGB(214, 206, 192), true)
	S.distantWar(O, 230, 9, rng, 0, 360)
	-- an abandoned horse-drawn supply cart and crates in the snow
	do
		local c = CFrame.new(O + Vector3.new(-30, 0, 26)) * A3(0, 35, 8)
		S.P("CartBed", Vector3.new(3, 0.3, 5), c * CFrame.new(0, 1.3, 0), Color3.fromRGB(80, 64, 48), Enum.Material.WoodPlanks)
		for _, sx in { -1, 1 } do
			S.P("CartSide", Vector3.new(0.2, 0.9, 5), c * CFrame.new(sx * 1.5, 1.8, 0), Color3.fromRGB(70, 56, 42), Enum.Material.WoodPlanks)
			for _, wz in { -1.6, 1.6 } do S.P("CartWheel", Vector3.new(0.25, 2.2, 2.2), c * CFrame.new(sx * 1.7, 1.1, wz), Color3.fromRGB(60, 48, 36), Enum.Material.Wood, Enum.PartType.Cylinder) end
		end
		S.P("Shaft", Vector3.new(0.2, 0.2, 4), c * CFrame.new(0, 0.6, -4) * A3(-12, 0, 0), Color3.fromRGB(70, 56, 42), Enum.Material.Wood)
		S.P("CartSnow", Vector3.new(3, 0.3, 5), c * CFrame.new(0, 1.6, 0), Color3.fromRGB(232, 238, 246), Enum.Material.Snow)
		for i = 1, 4 do S.P("Crate", Vector3.new(1.4, 1, 1), c * CFrame.new(rng:NextNumber(-3, 3), 0.5, rng:NextNumber(3, 6)) * A3(rng:NextNumber(-10, 10), rng:NextNumber(0, 90), 0), Color3.fromRGB(96, 82, 56), Enum.Material.WoodPlanks) end
	end
	-- shattered trees: trunks snapped off by the shelling
	for _ = 1, 12 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(40, 75)
		local p = O + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r)
		local h = rng:NextNumber(3, 7)
		S.P("Stump", Vector3.new(0.7, h, 0.7), CFrame.new(p + Vector3.new(0, h / 2, 0)) * A3(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8)), Color3.fromRGB(56, 46, 38), Enum.Material.Wood)
		S.P("Fallen", Vector3.new(0.6, 0.6, rng:NextNumber(8, 14)), CFrame.new(p + Vector3.new(2, 0.4, 2)) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(64, 52, 42), Enum.Material.Wood)
	end
	-- low snow-covered hills rolling away behind the woods
	for _, h in { { -220, -260, 420, 70 }, { 160, -300, 380, 90 }, { 300, 60, 300, 60 }, { -300, 120, 360, 64 }, { 40, 320, 420, 80 } } do
		S.ball("SnowHill", Vector3.new(h[3], h[4], h[3] * 0.5), CFrame.new(O + Vector3.new(h[1], -h[4] * 0.3, h[2])) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(218, 224, 234), Enum.Material.Snow)
	end
	-- a frozen pond with reeds
	S.P("Ice", Vector3.new(0.3, 40, 40), CFrame.new(O + Vector3.new(70, 0.04, 60)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(170, 190, 206), Enum.Material.Ice, Enum.PartType.Cylinder)
	for _ = 1, 24 do
		local an = rng:NextNumber(0, math.pi * 2)
		local p = O + Vector3.new(70 + math.cos(an) * 20.5, 0.7, 60 + math.sin(an) * 20.5)
		S.P("Reed", Vector3.new(0.08, 1.4, 0.08), CFrame.new(p) * A3(rng:NextNumber(-15, 15), 0, rng:NextNumber(-15, 15)), Color3.fromRGB(150, 130, 92), Enum.Material.Grass)
	end
	-- wrecks of an earlier attack, still burning: two panzers and a half-buried gun
	for _, w in { { "PzIIIE", -84, 34, 40 }, { "PzIV", 96, -64, -70 } } do
		local p = O + Vector3.new(w[2], 0, w[3])
		local W = S.tank(w[1], CFrame.new(p) * A3(0, w[4], 3), { Lite = 0.45 })
		if W then
			for _, part in W.Model:GetDescendants() do if part:IsA("BasePart") then part.Color = part.Color:Lerp(Color3.fromRGB(26, 24, 22), 0.75) end end
			if W.Turret then W.Turret.Yaw = rng:NextNumber(-1.5, 1.5); W.Turret.Pitch = math.rad(-6); W.place() end
			local f = S.fire(p + Vector3.new(0, 2.6, 0), 0, 1.8, 5, 0.8, Vector3.yAxis, 25); f.Rate = 14; f.Enabled = true
			local sm = S.smoke(p + Vector3.new(0, 4, 0), 0, 4, Color3.fromRGB(28, 26, 24), 6, 12, Vector3.new(0.3, 1, 0), 10); sm.Rate = 4; sm.Enabled = true
		end
	end
	-- shell holes in the snow: black earth thrown out over the white
	-- (only on open flat snow: a flat disc laid where a drift, a hill or the road bulges up shows as a ring floating
	--  out of the side of it, so any spot over one is passed by)
	local bumps = {}
	for _, b in S.folder:GetChildren() do
		if b:IsA("BasePart") and (b.Name == "Drift" or b.Name == "SnowHill" or b.Name == "Berm" or b.Name == "Track") then table.insert(bumps, b) end
	end
	local holes = {}
	local function clear(p, r)
		if math.abs(p.X - O.X - 38) < 4.5 + r * 1.8 then return false end
		for _, b in bumps do
			local l = b.CFrame:PointToObjectSpace(p)
			if math.abs(l.X) < b.Size.X / 2 + r * 1.8 and math.abs(l.Z) < b.Size.Z / 2 + r * 1.8 then return false end
		end
		return true
	end
	for _ = 1, 40 do
		local p = O + Vector3.new(rng:NextNumber(-90, 90), 0, rng:NextNumber(-90, 90))
		local r = rng:NextNumber(1.5, 3.2)
		if (p - O).Magnitude > 22 and #holes < 22 and clear(p, r) then
			table.insert(holes, { p, r })
			S.ball("Splash", Vector3.new(r * 3.4, 0.14, r * 3), CFrame.new(p) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(176, 176, 180), Enum.Material.Snow)
			S.ball("Crater", Vector3.new(r * 2, 0.2, r * 1.8), CFrame.new(p + Vector3.new(0, 0.02, 0)), Color3.fromRGB(46, 40, 36), Enum.Material.Ground)
		end
	end
	-- a line of barbed-wire stakes across the field, half buried
	for x = -100, 100, 4 do
		local p = O + Vector3.new(x, 0, -110 + math.sin(x * 0.07) * 4)
		S.P("Stake", Vector3.new(0.12, 1.4, 0.12), CFrame.new(p + Vector3.new(0, 0.6, 0)) * A3(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8)), Color3.fromRGB(60, 52, 44), Enum.Material.Wood)
		S.P("Wire", Vector3.new(4, 0.04, 0.04), CFrame.new(p + Vector3.new(2, 1.0, 0)), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
	end
	-- snow lying in soft drifts against everything
	for _ = 1, 30 do
		local p = O + Vector3.new(rng:NextNumber(-160, 160), 0, rng:NextNumber(-160, 160))
		local near = false
		for _, h in holes do if (h[1] - p).Magnitude < 16 + h[2] * 1.8 then near = true break end end
		if (p - O).Magnitude > 20 and not near then S.ball("Drift", Vector3.new(rng:NextNumber(10, 26), rng:NextNumber(1.5, 4), rng:NextNumber(8, 18)), CFrame.new(p) * A3(0, rng:NextNumber(0, 180), 0), SNOW, Enum.Material.Snow) end
	end
	-- falling snow, blowing across
	do
		local e, a = S.emitter(CFrame.new(O + Vector3.new(0, 35, 0)), {
			Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.new(1, 1, 1)), Size = S.NS(0, 0.14, 1, 0.14),
			Lifetime = NumberRange.new(6, 9), Rate = 170, Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(15, 15),
			EmissionDirection = Enum.NormalId.Bottom, Acceleration = Vector3.new(3, 0, 1), LightInfluence = 1, LightEmission = 0.3,
		})
		-- (a smaller box that rides above the camera: the same snowfall where you can see it, a third of the flakes)
		a.Size = Vector3.new(95, 1, 95); e.Shape = Enum.ParticleEmitterShape.Box; e.Enabled = true
		S.every(function()
			local cp = S.cam.CFrame.Position + S.cam.CFrame.LookVector * 25
			a.CFrame = CFrame.new(cp.X, O.Y + 35, cp.Z)
		end)
	end
	-- the T-35, ploughing forward
	local T = S.tank("T35", CFrame.lookAt(O + Vector3.new(0, 0, 16), O))
	if not T then return end
	local eng = S.sound(SND.SovietHeavy, O, 0.55, 0.8, true)
	-- the Germans: tanks round it in the snow haze (each turret has its own)
	local foes = {}
	for _, e in { { "PzIV", -32, -44 }, { "PzIIIE", 46, -30 }, { "PzIV", -50, 30 }, { "PzIIIE", 40, 46 }, { "PzIIIE", 2, -64 }, { "PzIIIE", -66, -70 }, { "PzIV", 72, -6 } } do
		local p = O + Vector3.new(e[2], 0, e[3])
		local F = S.tank(e[1], CFrame.lookAt(p, O + Vector3.new(0, 0, 10)), { Lite = true })
		if F then
			F.Alive = true
			if F.Turret then F.Turret.Yaw = F.aimYaw(F.Turret, O + Vector3.new(0, 2.5, 14)); F.place() end
			table.insert(foes, F)
		end
	end
	-- the ruts it has ploughed through the snow behind it: two churned grey troughs with ridges of thrown snow
	do
		local base = CFrame.lookAt(O + Vector3.new(0, 0, 16), O)
		for _, ch in T.Chains do
			for k = 0, 9 do
				local z0 = 4 + k * 9
				local cf = base * CFrame.new(ch.X, S.O.Y - O.Y + 0.03, z0 + 4.5) * A3(0, rng:NextNumber(-1.5, 1.5), 0)
				S.P("Rut", Vector3.new(1.3, 0.06, 9.4), cf, Color3.fromRGB(176, 182, 190), Enum.Material.Snow)
				for _, sx in { -1, 1 } do
					S.ball("Berm", Vector3.new(0.7, 0.35, 9.6), cf * CFrame.new(sx * 0.95, 0.05, 0), Color3.fromRGB(236, 240, 246), Enum.Material.Snow)
				end
			end
		end
		-- wind-blown drifts across the field
		for _ = 1, 18 do
			local p = O + Vector3.new(rng:NextNumber(-90, 90), 0, rng:NextNumber(-60, 140))
			if math.abs(p.X - O.X) > 10 then
				S.ball("Drift", Vector3.new(rng:NextNumber(6, 16), rng:NextNumber(0.6, 1.6), rng:NextNumber(3, 6)), CFrame.new(Vector3.new(p.X, S.O.Y, p.Z)) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(238, 242, 248), Enum.Material.Snow)
			end
		end
	end
	-- who shoots at whom: the turret whose barrel can best reach each enemy
	local rigs = T.Rigs
	local byName = {}
	for _, r in rigs do byName[r.Name] = r end
	local assign = { Turret = foes[5], T45F = foes[1], MGF = foes[3], T45R = foes[4], MGR = foes[2] }
	local pools = { Turret = { 5, 7, 1 }, T45F = { 1, 6, 5 }, MGF = { 3, 6, 1 }, T45R = { 4, 7, 2 }, MGR = { 2, 4, 3 } }
	for name, r in byName do
		r.Target = assign[name] or foes[1]
		r.Pool = {}
		for _, i in pools[name] or { 1 } do if foes[i] then table.insert(r.Pool, foes[i]) end end
		r.PoolI = 1
	end
	-- the next living enemy in a turret's own sector (it swings round onto it)
	local function retarget(r)
		if not r.Pool then return end
		for _ = 1, #r.Pool do
			r.PoolI = r.PoolI % #r.Pool + 1
			local F = r.Pool[r.PoolI]
			if F and F.Alive then r.Target = F; return end
		end
		for _, F in foes do if F.Alive then r.Target = F; return end end
	end
	local tz = 16
	local rolling = true
	local camAim = nil
	S.every(function(dt)
		if rolling then tz = math.max(2, tz - dt * 2.4) end
		if T.Shake > 0 then T.Shake = math.max(0, T.Shake - dt * 4) end
		local bob = 0
		T.Base = CFrame.lookAt(O + Vector3.new(0, bob, tz), O + Vector3.new(0, bob, tz - 10))
		for _, r in rigs do
			local want
			if camAim and r == T.Turret then want = T.aimYaw(r, camAim)
			elseif r.Target then want = T.aimYaw(r, r.Target.Base.Position + Vector3.new(0, 2, 0)) end
			if want then T.turn(r, want, (r == T.Turret) and (camAim and 0.55 or 1.0) or 2.2, dt) end
		end
		T.place()
		-- the Germans creep in, turrets tracking the T-35
		for _, F in foes do
			if F.Alive then
				local to = Vector3.new(T.Base.Position.X - F.Base.Position.X, 0, T.Base.Position.Z - F.Base.Position.Z)
				-- (the hull turns onto the T-35 first, then creeps forward)
				local cur = F.Base.LookVector
				cur = Vector3.new(cur.X, 0, cur.Z).Unit
				local want = to.Unit
				local ang = math.atan2(cur:Cross(want).Y, cur:Dot(want))
				local turn = math.clamp(ang, -0.6 * dt, 0.6 * dt)
				local nd = (CFrame.Angles(0, turn, 0) * cur)
				local np = F.Base.Position
				if to.Magnitude > 28 and math.abs(ang) < 0.3 then np += nd * dt * 1.6 end
				F.Base = CFrame.lookAt(np, np + nd)
				if F.Turret then
					local want2 = math.clamp(F.aimPitch(F.Turret, T.Base.Position + Vector3.new(0, 2.5, 0)), math.rad(-8), math.rad(12))
					F.Turret.Pitch += math.clamp(want2 - F.Turret.Pitch, -0.5 * dt, 0.5 * dt)
				end
				if F.Turret then T.turn(F.Turret, F.aimYaw(F.Turret, T.Base.Position + Vector3.new(0, 2.5, 0)), 0.9, dt) end
				F.place()
			end
		end
		-- the tracks throw up snow
		if rolling and math.random() < 0.22 then
			for _, sx in { -1, 1 } do
				local p = (T.Base * CFrame.new(sx * T.Size.X * 0.45, 0.4, T.Size.Z * 0.45)).Position
				S.smoke(p, 1, 0.8, SNOW, 3, 1.4, Vector3.new(0, 0.6, 0) + T.Base.LookVector * -1, 40)
			end
		end
	end)
	-- a turret fires at its enemy: cannon shell, or a machine-gun burst
	local function fire(r)
		local F = r.Target
		if not F then return end
		local mp, dir = T.muzzle(r)
		local aimAt = F.Base.Position + Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(1, 2.5), rng:NextNumber(-2, 2))
		if r.Kind == "MG" then
			SCN.spawn(function()
				for i = 1, 12 do
					local m2, d2 = T.muzzle(r)
					S.mgFlash(m2, d2)
					if i % 3 == 1 then S.sound(SND.MG, m2, 0.35, 1.05) end
					local hit = aimAt + Vector3.new(rng:NextNumber(-2.5, 2.5), rng:NextNumber(-1, 1.5), rng:NextNumber(-2.5, 2.5))
					SCN.spawn(function()
						S.tracer(m2, hit, Color3.fromRGB(255, 232, 100), 700, 0.12)
						if S.mgHit then S.mgHit(F.Model, m2, hit, SNOW) else S.smoke(hit, 2, 0.5, SNOW, 4, 1, Vector3.yAxis, 30) end
					end)
					S.wait(0.07)
				end
			end)
		else
			local k = (r == T.Turret) and 1.6 or 1.0
			S.gunBlast(mp, dir, k, { Cal = (r == T.Turret) and 76 or 45, Dust = (r == T.Turret) and SNOW or false, Shake = false, Smoke = (r == T.Turret) and 0.6 or 0.3 })
			S.shake = math.max(S.shake, k * 0.6)
			T.Shake = math.max(T.Shake, k * 0.35)
			S.sound(r == T.Turret and SND.G76 or SND.G45, mp, r == T.Turret and 0.95 or 0.65, r == T.Turret and 0.95 or 1.0 + rng:NextNumber(-0.04, 0.04))
			SCN.spawn(function()
				S.tracer(mp, aimAt, Color3.fromRGB(255, 232, 100), 520, 0.22)
				local h = (rng:NextNumber() < 0.6) and r.Target and r.Target.Model and S.strike(r.Target.Model, mp, aimAt)
				if h then
					S.armourHit(h.Position, h.Normal, (h.Position - mp).Unit, k > 1.2); S.scar(h.Position, h.Normal, h.Instance)
					S.sound(SND.Clang, h.Position, 0.5, 0.9); S.sound(SND.Ric[rng:NextInteger(1, #SND.Ric)], h.Position, 0.6, 1.05)
				else S.geyser(Vector3.new(aimAt.X, O.Y, aimAt.Z) + (mp - aimAt).Unit * 3, SNOW, k) end
			end)
		end
	end
	-- a German shot at the T-35: a hit that rings off it, or a near miss in the snow
	local function incoming()
		local alive = {}
		for _, F in foes do if F.Alive then table.insert(alive, F) end end
		if #alive == 0 then return end
		local F = alive[rng:NextInteger(1, #alive)]
		local mp, dir = F.muzzle()
		local kind = F.Model and F.Model.Name or ""
		S.gunBlast(mp, ((T.Base.Position + Vector3.new(0, 2, 0)) - mp).Unit, 0.9, { Cal = kind:find("PzIII") and 50 or 75, Tank = F, Dust = false, Shake = false, Smoke = 0.35 })
		if kind:find("PzIII") then S.sound(SND.G50, mp, 0.6, 1 + rng:NextNumber(-0.04, 0.04))
		elseif kind:find("PzIV") then S.sound(SND.G75s, mp, 0.6, 1 + rng:NextNumber(-0.04, 0.04))
		else S.sound(SND.G75, mp, 0.5, 1.05) end
		SCN.spawn(function()
			local aim = (T.Base * CFrame.new(rng:NextNumber(-1.6, 1.6), rng:NextNumber(1.2, 3.2), rng:NextNumber(-4.5, 4.5))).Position
			if rng:NextNumber() < 0.65 then
				S.tracer(mp, aim, Color3.fromRGB(110, 255, 120), 560, 0.2)
				-- where it really strikes: the shell's line, against the T-35 as it is now (it has moved on meanwhile)
				local h = S.strike(T.Model, mp, aim)
				if h then
					local n = h.Normal
					local inc = (h.Position - mp).Unit
					S.armourHit(h.Position, n, inc, false)
					S.scar(h.Position, n, h.Instance)
					S.sound(SND.Ric[rng:NextInteger(1, #SND.Ric)], h.Position, 0.8, 1, false, 300)
					S.sound("rbxassetid://127274763896736", h.Position, 1.0, 0.95 + rng:NextNumber(0, 0.12), false, 300)
					S.sound(SND.Clang, h.Position, 0.6, 0.9, false, 300)
					local out = (inc - 2 * inc:Dot(n) * n + Vector3.new(0, 0.4, 0)).Unit
					S.tracer(h.Position, h.Position + out * 90, Color3.fromRGB(110, 255, 120), 400, 0.14)
					T.Shake = math.max(T.Shake, 0.4)
				else
					-- it skimmed past: on into the snow beyond
					local miss = aim + (aim - mp).Unit * 14
					S.geyser(Vector3.new(miss.X, O.Y, miss.Z), SNOW, 0.7)
					S.sound(SND.Boom, miss, 0.5, 1.1)
				end
			else
				local miss = T.Base.Position + Vector3.new(rng:NextNumber(-12, 12), 0, rng:NextNumber(-12, 12))
				S.tracer(mp, miss + Vector3.new(0, 0.5, 0), Color3.fromRGB(110, 255, 120), 560, 0.2)
				S.geyser(miss, SNOW, 0.8)
				S.sound(SND.Boom, miss, 0.5, 1.2)
			end
		end)
	end
	-- an enemy tank knocked out: a fireball, the turret thrown up, then it burns
	local function kill(F)
		if not F.Alive then return end
		F.Alive = false
		for _, r in rigs do if r.Target == F then retarget(r) end end
		S.brewUp(F, nil, rng)
	end

	-- SHOT 1: alongside it, low in the snow, as it ploughs forward - the sheer length of it
	S.fov(52)
	S.focus(14, 8)
	local function along(z) return CFrame.lookAt(O + Vector3.new(-11, 1.6, z), O + Vector3.new(0, 3, z - 4)) end
	S.camCF = along(24)
	S.unblack(1.0)
	S.camMove(along(24), along(8), 3.2, "linear")

	-- SHOT 2..5: one turret after another, each taking its own target (quick cuts)
	local order = { "T45F", "MGF", "Turret", "T45R", "MGR" }
	for i, name in order do
		local r = byName[name]
		if r then
			-- frame: the barrel in profile from just outside it, its enemy off beyond the muzzle
			local mp, dir = T.muzzle(r)
			local tgt = r.Target and r.Target.Base.Position or (mp + T.Base.LookVector * 30)
			local flat = Vector3.new(tgt.X - mp.X, 0, tgt.Z - mp.Z)
			flat = flat.Magnitude > 0.1 and flat.Unit or T.Base.LookVector
			local side = flat:Cross(Vector3.yAxis)
			local outward = Vector3.new(mp.X - T.Base.Position.X, 0, mp.Z - T.Base.Position.Z)
			if side:Dot(outward) < 0 then side = -side end
			local sc = (r == T.Turret) and 1 or 0.7
			-- (out in the snow ahead of the gun and off to its side, looking back at the turret as it fires past us)
			local tpos = (T.Base * CFrame.new(0, T.Lift, 0) * r.Pivot).Position
			local camP = mp + flat * 4.2 * sc + side * 3.6 * sc + Vector3.new(0, (r == T.Turret) and -1.2 or 0.2, 0)
			-- never inside the tank: step out and up until clear of every part of it
			local parts = {}
			for _, d in T.Model:GetDescendants() do if d:IsA("BasePart") then table.insert(parts, d) end end
			for _ = 1, 16 do
				local inside = false
				for _, p in parts do
					local l = p.CFrame:PointToObjectSpace(camP)
					local h = p.Size / 2 + Vector3.one * 0.35
					if math.abs(l.X) < h.X and math.abs(l.Y) < h.Y and math.abs(l.Z) < h.Z then inside = true; break end
				end
				if not inside then break end
				camP += side * 0.5 + flat * 0.3
			end
			S.fov(50)
			S.focus((mp - camP).Magnitude, 4)
			local look = tpos:Lerp(mp, 0.45) + Vector3.new(0, 0.3, 0)
			S.camCF = CFrame.lookAt(camP, look)
			-- (a slow drift along the barrel while it fires)
			SCN.spawn(function() S.camMove(S.camCF, CFrame.lookAt(camP + side * 0.6 * sc - flat * 0.3 * sc, look), 1.1, "linear") end)
			S.wait(0.35)
			fire(r)
			if i == 2 then incoming() end
			S.wait(name == "Turret" and 1.05 or 0.85)
		end
	end
	rolling = false
	eng.PlaybackSpeed = 0.7

	-- SHOT 6: wide, circling low round it: everything at once
	S.fov(58)
	S.focus(24, 14)
	local ang = math.rad(120)
	local stopOrbit = S.every(function(dt)
		ang += dt * 0.32
		local p = T.Base.Position + Vector3.new(math.sin(ang) * 18, 2.6, math.cos(ang) * 18)
		S.camCF = CFrame.lookAt(p, T.Base.Position + Vector3.new(0, 2.6, 0))
	end)
	-- (every turret on its own target at once: they traverse in all directions)
	for _, r in rigs do retarget(r) end
	for beat = 1, 8 do
		local rr = rigs[(beat - 1) % #rigs + 1]
		if beat > #rigs then retarget(rr) end
		fire(rr)
		S.wait(0.28)
		incoming()
		if beat == 2 and foes[6] then kill(foes[6]) end
		if beat == 4 then kill(foes[1]) end
		if beat == 6 and foes[7] then kill(foes[7]) end
		if beat == 8 then kill(foes[4]) end
		S.wait(0.38)
	end
	stopOrbit()

	-- SHOT 7: in front of it, low. The main gun swings round... onto you.
	local camP = (T.Base * CFrame.new(-2.5, 3.6, -22)).Position
	S.fov(44)
	S.camCF = CFrame.lookAt(camP, T.Base.Position + Vector3.new(0, 3.4, 0))
	S.focus(22, 6)
	camAim = camP
	-- (the others keep firing past the camera)
	SCN.spawn(function()
		for k = 1, 3 do if S.folder.Parent then fire(rigs[1 + k % #rigs]); incoming() end; S.wait(0.7) end
	end)
	-- a slow push in as the barrel comes round, the engine growling
	S.camMove(S.camCF, CFrame.lookAt(camP + (T.Base.Position - camP).Unit * 3.5 + Vector3.new(0, -0.4, 0), T.Base.Position + Vector3.new(0, 3.8, 0)), 2.8)
	local tries = 0
	while tries < 60 do
		local want = T.aimYaw(T.Turret, camP)
		local d = math.abs((want - T.Turret.Yaw + math.pi) % (2 * math.pi) - math.pi)
		if d < 0.04 then break end
		tries += 1; S.wait(0.03)
	end
	S.wait(0.45)
	-- FIRE - into the lens
	local mp, dir = T.muzzle()
	S.gunBlast(mp, dir, 2, { Cal = 76, Tank = T, Dust = SNOW })
	S.sound(SND.G76, mp, 1.0, 0.85)
	S.sound(SND.Boom, mp, 0.7, 0.8)
	S.wait(0.05)
	S.whiteout(0.06)
	eng:Stop()
	S.black(0)
	S.wait(0.7)
end

-- ===================================================================================================
-- STURMTIGER - Warsaw, 1944. It rolls up the ruined street, raises its mortar, fires - time stops with the
-- 38 cm rocket hanging in the air beside you - the camera races back to the tank, time runs again, you climb
-- out of the commander's hatch, and a second later the blast reaches you.
-- ===================================================================================================
Scenes.Sturmtiger = function(S)
	S.light({ ClockTime = 16.2, Brightness = 1.5, Ambient = Color3.fromRGB(92, 88, 86), OutdoorAmbient = Color3.fromRGB(140, 132, 126),
		FogColor = Color3.fromRGB(150, 140, 130), FogStart = 60, FogEnd = 520, ExposureCompensation = 0.05, GeographicLatitude = 52,
		Atmosphere = { Density = 0.42, Color = Color3.fromRGB(186, 170, 156), Decay = Color3.fromRGB(110, 96, 90), Haze = 2.2, Glare = 0.2, Offset = 0.1 } })
	S.grade({ Contrast = 0.2, Saturation = -0.3, Tint = Color3.fromRGB(255, 234, 208) })
	ground(S, Color3.fromRGB(96, 92, 86), Enum.Material.Concrete)
	S.overcast(Color3.fromRGB(100, 92, 84), 100)
	local rng = Random.new(1944)
	local O = S.O
	-- the street: cobbles down the middle, kerbs, broken pavement
	S.P("Street", Vector3.new(16, 0.2, 520), CFrame.new(O + Vector3.new(0, 0.1, -100)), Color3.fromRGB(84, 80, 76), Enum.Material.Cobblestone)
	for side = -1, 1, 2 do S.P("Kerb", Vector3.new(0.8, 0.5, 520), CFrame.new(O + Vector3.new(side * 8.4, 0.25, -100)), Color3.fromRGB(118, 114, 108), Enum.Material.Concrete) end
	-- ruined buildings either side: walls with their tops broken off, empty windows, floors hanging
	local brick = { Color3.fromRGB(150, 138, 122), Color3.fromRGB(128, 116, 102), Color3.fromRGB(164, 150, 130), Color3.fromRGB(112, 104, 96), Color3.fromRGB(140, 112, 96) }
	local WIN = {}
	for side = -1, 1, 2 do
		local z = 140
		while z > -260 do
			local w = rng:NextNumber(14, 24)
			local h = rng:NextNumber(10, 26)
			local col = brick[rng:NextInteger(1, #brick)]
			local x = side * (9.5 + 6)
			-- facade in storeys: a solid plastered wall with deep window openings, a jagged broken top
			local storeys = math.max(2, math.floor(h / 5.5))
			local fx = x - side * 5.2
			local nWin = math.max(2, math.floor(w / 4.6))
			local bay = w / nWin
			local winW = math.min(2.4, bay * 0.5)
			local dark = col:Lerp(Color3.fromRGB(30, 26, 24), 0.5)
			h = storeys * 5.5
			for s = 0, storeys - 1 do
				local y0 = s * 5.5
				local top = (s == storeys - 1)
				-- (soot climbs the upper storeys)
				local c = col:Lerp(dark, (s / storeys) * 0.7)
				S.P("Sill", Vector3.new(1.3, 1.6, w), CFrame.new(O + Vector3.new(fx, y0 + 0.8, z - w / 2)), c, Enum.Material.Concrete)
				S.P("Ledge", Vector3.new(1.8, 0.25, w), CFrame.new(O + Vector3.new(fx - side * 0.2, y0 + 1.7, z - w / 2)), c:Lerp(Color3.new(1, 1, 1), 0.1), Enum.Material.Concrete)
				for _ = 1, rng:NextInteger(0, 2) do
					local pw, ph = rng:NextNumber(1.5, 4), rng:NextNumber(0.8, 2.2)
					local bp = O + Vector3.new(fx - side * 0.66, y0 + rng:NextNumber(0.6, 4.6), z - rng:NextNumber(pw / 2, w - pw / 2))
					local bc = Color3.fromRGB(104, 62, 50):Lerp(c, rng:NextNumber(0.15, 0.35))
					-- (two overlapping, tilted patches give a ragged edge rather than a rectangle)
					S.P("Brickwork", Vector3.new(0.06, ph, pw), CFrame.new(bp) * A3(rng:NextNumber(-20, 20), 0, 0), bc, Enum.Material.Brick)
					S.P("Brickwork", Vector3.new(0.06, ph * 0.7, pw * 0.6), CFrame.new(bp + Vector3.new(0, ph * 0.3, pw * rng:NextNumber(-0.4, 0.4))) * A3(rng:NextNumber(-35, 35), 0, 0), bc, Enum.Material.Brick)
				end
				-- soot streaked up from the window below
				if rng:NextNumber() < 0.3 then S.P("Soot", Vector3.new(1.37, rng:NextNumber(2, 4), rng:NextNumber(1.5, 2.6)), CFrame.new(O + Vector3.new(fx, y0 + 4.2, z - rng:NextNumber(2, w - 2))), Color3.fromRGB(40, 36, 34), Enum.Material.Concrete) end
				if not top then
					S.P("Lintel", Vector3.new(1.3, 1.2, w), CFrame.new(O + Vector3.new(fx, y0 + 4.9, z - w / 2)), c, Enum.Material.Concrete)
					-- dark interior seen through the windows
					S.P("Gloom", Vector3.new(0.2, 2.7, w - 0.4), CFrame.new(O + Vector3.new(fx + side * 2.5, y0 + 3, z - w / 2)), Color3.fromRGB(18, 16, 15), Enum.Material.SmoothPlastic)
					for k = 1, nWin do
						local wz = z - bay * (k - 0.5)
						table.insert(WIN, O + Vector3.new(fx + side * 1.4, y0 + 2.6, wz))
						-- a window frame left in some of the holes, the glass long gone
						if rng:NextNumber() < 0.45 then
							S.P("Frame", Vector3.new(0.25, 2.7, 0.18), CFrame.new(O + Vector3.new(fx + side * 0.3, y0 + 3.05, wz)), Color3.fromRGB(70, 58, 48), Enum.Material.WoodPlanks)
							S.P("Frame", Vector3.new(0.25, 0.18, winW), CFrame.new(O + Vector3.new(fx + side * 0.3, y0 + 3.4, wz)) * A3(rng:NextNumber(-12, 12), 0, 0), Color3.fromRGB(70, 58, 48), Enum.Material.WoodPlanks)
						end
					end
					-- a cornice band, chipped
					if rng:NextNumber() < 0.8 then S.P("Cornice", Vector3.new(2.0, 0.35, w * rng:NextNumber(0.5, 1)), CFrame.new(O + Vector3.new(fx - side * 0.35, y0 + 5.45, z - w / 2)), c:Lerp(Color3.new(1, 1, 1), 0.12), Enum.Material.Concrete) end
				end
				-- the wall between the windows (whole pieces of wall, not posts)
				for k = 0, nWin do
					local pw = (k == 0 or k == nWin) and (bay - winW) / 2 or (bay - winW)
					local pz = z - ((k == 0) and pw / 2 or ((k == nWin) and (w - pw / 2) or k * bay))
					local ph = top and rng:NextNumber(0.6, 4.2) or 2.7
					if top and rng:NextNumber() < 0.3 then ph = 0 end
					if ph > 0 then
						local tilt = top and A3(rng:NextNumber(-4, 4), 0, rng:NextNumber(-3, 3)) or CFrame.new()
						S.P("Wall", Vector3.new(1.3, ph, pw + 0.02), CFrame.new(O + Vector3.new(fx, y0 + 1.6 + ph / 2, pz)) * tilt, c, Enum.Material.Concrete)
					end
				end
				-- a shell hole punched through the wall here and there
				if not top and rng:NextNumber() < 0.35 then
					local hz = z - rng:NextNumber(1, w - 1)
					local hp = O + Vector3.new(fx, y0 + rng:NextNumber(1, 4.5), hz)
					local hs = rng:NextNumber(1.6, 2.6)
					S.P("Hole", Vector3.new(1.4, hs * 0.8, hs * 0.8), CFrame.new(hp) * A3(rng:NextNumber(0, 90), 0, 0), Color3.fromRGB(14, 12, 12), Enum.Material.SmoothPlastic)
					S.P("HoleRim", Vector3.new(0.08, hs, hs), CFrame.new(hp - Vector3.new(side * 0.66, 0, 0)) * A3(rng:NextNumber(0, 90), 0, 0), Color3.fromRGB(104, 62, 50):Lerp(c, 0.3), Enum.Material.Brick)
				end
				if s > 0 and rng:NextNumber() < 0.7 then
					-- a floor slab, sagging into the street
					S.P("Slab", Vector3.new(9, 0.5, w * 0.8), CFrame.new(O + Vector3.new(x, y0, z - w / 2)) * A3(0, 0, side * rng:NextNumber(0, 12)), Color3.fromRGB(110, 106, 100), Enum.Material.Concrete)
				end
			end
			-- charred floor joists sticking out of the broken top
			for _ = 1, rng:NextInteger(1, 3) do
				S.P("Joist", Vector3.new(0.45, 0.45, rng:NextNumber(4, 8)), CFrame.new(O + Vector3.new(x + side * rng:NextNumber(-3, 2), h - rng:NextNumber(0.5, 3), z - rng:NextNumber(2, w - 2))) * A3(rng:NextNumber(-40, 40), rng:NextNumber(0, 180), rng:NextNumber(15, 60)), Color3.fromRGB(34, 28, 24), Enum.Material.Wood)
			end
			-- the side walls of the house (so the gap between houses isn't see-through)
			for e = 0, 1 do
				local gh = h * rng:NextNumber(0.55, 0.95)
				S.P("Gable", Vector3.new(9.5, gh, 1), CFrame.new(O + Vector3.new(x - side * 0.4, gh / 2, z - e * w)), dark, Enum.Material.Concrete)
			end
			S.P("Back", Vector3.new(1, h * 0.8, w), CFrame.new(O + Vector3.new(x + side * 4.5, h * 0.4, z - w / 2)), col:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Concrete)
			-- rubble spilling into the street
			for _ = 1, 4 do
				local s = rng:NextNumber(1.5, 4.5)
				local rz = z - rng:NextNumber(0, w)
				if rz > -36 and rz < 6 then rz = -36 - rng:NextNumber(0, 10) end
				S.P("Rubble", Vector3.new(s * 1.4, s * 0.6, s), CFrame.new(O + Vector3.new(side * rng:NextNumber(7, 11), s * 0.25, rz)) * A3(rng:NextNumber(-20, 20), rng:NextNumber(0, 180), rng:NextNumber(-20, 20)), col:Lerp(Color3.fromRGB(80, 76, 70), 0.3), Enum.Material.Slate)
			end
			z -= w + rng:NextNumber(0, 6)
		end
	end
	-- a burnt-out car, a lamp post bent over, smoke from fires further off
	-- a burnt-out lorry slewed across the left lane
	do
		local cf = CFrame.new(O + Vector3.new(-4.6, 0, -60)) * A3(0, 18, 4)
		local burnt, rust = Color3.fromRGB(42, 36, 32), Color3.fromRGB(96, 58, 40)
		S.P("Chassis", Vector3.new(2.6, 0.5, 8.5), cf * CFrame.new(0, 1.1, 0), burnt, Enum.Material.CorrodedMetal)
		S.P("Cab", Vector3.new(2.8, 2.0, 2.4), cf * CFrame.new(0, 2.3, -2.9), rust, Enum.Material.CorrodedMetal)
		S.P("Hood", Vector3.new(2.3, 1.1, 1.8), cf * CFrame.new(0, 1.8, -4.8), burnt, Enum.Material.CorrodedMetal)
		S.P("CabHole", Vector3.new(2.4, 0.9, 0.1), cf * CFrame.new(0, 2.7, -4.08), Color3.fromRGB(14, 12, 12), Enum.Material.SmoothPlastic)
		S.P("Bed", Vector3.new(2.9, 0.25, 5.2), cf * CFrame.new(0, 1.5, 1.4), burnt, Enum.Material.WoodPlanks)
		for _, sx in { -1, 1 } do
			S.P("Side", Vector3.new(0.18, 0.9, 5.2), cf * CFrame.new(sx * 1.4, 2.05, 1.4) * A3(0, 0, sx * 12), rust, Enum.Material.CorrodedMetal)
			for _, wz in { -3.6, 2.6 } do
				S.P("Wheel", Vector3.new(0.6, 1.7, 1.7), cf * CFrame.new(sx * 1.25, 0.85, wz), Color3.fromRGB(22, 20, 20), Enum.Material.Metal, Enum.PartType.Cylinder)
			end
		end
		local f = S.fire((cf * CFrame.new(0, 2.6, -2.9)).Position, 0, 1.4, 3, 0.7, Vector3.yAxis, 30); f.Rate = 10; f.Enabled = true
		local sm = S.smoke((cf * CFrame.new(0, 3.4, -2.9)).Position, 0, 1.6, Color3.fromRGB(40, 36, 34), 4, 6, Vector3.yAxis, 12); sm.Rate = 5; sm.Enabled = true
	end
	-- tram rails down the middle and the overhead line on its poles (some of it brought down)
	for _, rx in { -2.1, -0.7, 0.7, 2.1 } do S.P("Rail", Vector3.new(0.22, 0.12, 520), CFrame.new(O + Vector3.new(rx, 0.24, -100)), Color3.fromRGB(86, 82, 78), Enum.Material.Metal) end
	for z = -14, -178, -32 do
		local broken = rng:NextNumber() < 0.3
		for _, sx in { -1, 1 } do
			local lean = broken and rng:NextNumber(8, 22) * sx or rng:NextNumber(-2, 2)
			S.P("TramPole", Vector3.new(0.35, 12, 0.35), CFrame.new(O + Vector3.new(sx * 8.1, 6, z)) * A3(0, 0, lean), Color3.fromRGB(46, 50, 46), Enum.Material.Metal)
		end
		if not broken then
			S.P("Span", Vector3.new(16, 0.06, 0.06), CFrame.new(O + Vector3.new(0, 11.4, z)), Color3.fromRGB(24, 24, 24), Enum.Material.Metal)
			S.P("Contact", Vector3.new(0.06, 0.06, 32), CFrame.new(O + Vector3.new(0, 11.2, z - 16)), Color3.fromRGB(24, 24, 24), Enum.Material.Metal)
		else
			-- the wire hanging down into the street
			S.P("Dangle", Vector3.new(0.06, 0.06, 13), CFrame.new(O + Vector3.new(rng:NextNumber(-2, 2), 6, z - 4)) * A3(55, rng:NextNumber(-30, 30), 0), Color3.fromRGB(24, 24, 24), Enum.Material.Metal)
		end
	end
	-- street lamps, cast iron, a few bent over
	for z = 12, -170, -38 do
		for _, sx in { -1, 1 } do
			if rng:NextNumber() < 0.75 then
				local bent = rng:NextNumber() < 0.3
				local cf = CFrame.new(O + Vector3.new(sx * 7.4, 0, z + sx * 9)) * A3(0, 0, bent and sx * rng:NextNumber(18, 35) or 0)
				local lamp = S.prop("Lamp", cf * CFrame.Angles(0, math.rad(sx * 90), 0), 9)
				if lamp then
					for _, d in lamp:GetDescendants() do
						if d:IsA("Light") then d:Destroy()
						elseif d:IsA("BasePart") and d.Material == Enum.Material.Neon then d.Material = Enum.Material.Glass; d.Color = Color3.fromRGB(60, 64, 60); d.Transparency = 0.3 end
					end
				end
			end
		end
	end
	-- rubble and bricks along the foot of the walls, a sandbag barricade
	for _ = 1, 16 do
		local sx = rng:NextNumber() < 0.5 and -1 or 1
		local rz = rng:NextNumber(-180, 25)
		if rz > -36 and rz < 6 then rz -= 50 end
		S.rubble(O + Vector3.new(sx * rng:NextNumber(6.5, 9), 0.2, rz), rng:NextNumber(1.2, 2.6), rng)
	end
	for row = 0, 2 do
		for k = 0, 6 - row do
			S.sandbag(CFrame.new(O + Vector3.new(-7.6 + k * 1.35 + row * 0.6, 0.3 + row * 0.5, -96)) * A3(0, rng:NextNumber(-8, 8), 0), rng)
		end
	end
	-- loose paper and scraps lying in the street
	for _ = 1, 40 do
		S.P("Scrap", Vector3.new(rng:NextNumber(0.4, 0.9), 0.04, rng:NextNumber(0.4, 1.0)), CFrame.new(O + Vector3.new(rng:NextNumber(-7, 7), 0.24, rng:NextNumber(-170, 20))) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(150, 144, 132):Lerp(Color3.fromRGB(80, 74, 68), rng:NextNumber(0, 0.7)), Enum.Material.Fabric)
	end
	-- the rest of the city behind the street: blocks of gutted buildings out into the haze, a broken spire
	for _, sx in { -1, 1 } do
		for row = 1, 3 do
			local z = 160
			while z > -330 do
				local w = rng:NextNumber(16, 30)
				local h = rng:NextNumber(12, 34) * (row == 1 and 1 or 1.15)
				local x = sx * (31 + (row - 1) * 21 + rng:NextNumber(-2, 2))
				local col = Color3.fromRGB(120, 108, 98):Lerp(Color3.fromRGB(70, 64, 60), rng:NextNumber(0, 0.7))
				S.P("Block", Vector3.new(18, h, w), CFrame.new(O + Vector3.new(x, h / 2, z - w / 2)), col, Enum.Material.Concrete)
				-- rows of black window holes on the side that faces the street
				-- (the face toward the street: a plinth, a cornice band at each floor, and real window openings -
				-- dark recesses with a stone sill and lintel - on the near row; the rows behind keep a simpler face)
				local fx = x - sx * 9.05
				local nfl = math.floor(h / 5.5) - 1
				local nwin = math.max(2, math.floor(w / 3.6))
				S.P("Plinth", Vector3.new(0.5, 1.6, w), CFrame.new(O + Vector3.new(fx, 0.8, z - w / 2)), col:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Slate)
				for fl = 1, nfl do
					local y = fl * 5.5 - 1.5
					S.P("Band", Vector3.new(0.45, 0.35, w), CFrame.new(O + Vector3.new(fx, y + 2.15, z - w / 2)), col:Lerp(Color3.new(1, 1, 1), 0.1), Enum.Material.Concrete)
					for k = 1, nwin do
						local wz = z - w * (k - 0.5) / nwin
						if row == 1 then
							local dark = rng:NextNumber() < 0.85
							S.P("Win", Vector3.new(0.25, 2.2, 1.5), CFrame.new(O + Vector3.new(fx, y, wz)), dark and Color3.fromRGB(18, 16, 15) or Color3.fromRGB(255, 130, 50), dark and Enum.Material.SmoothPlastic or Enum.Material.Neon)
							S.P("Sill", Vector3.new(0.5, 0.2, 1.9), CFrame.new(O + Vector3.new(fx, y - 1.2, wz)), col:Lerp(Color3.new(1, 1, 1), 0.18), Enum.Material.Concrete)
							S.P("Lintel", Vector3.new(0.4, 0.3, 1.8), CFrame.new(O + Vector3.new(fx, y + 1.25, wz)), col:Lerp(Color3.new(1, 1, 1), 0.12), Enum.Material.Concrete)
						else
							S.P("Win", Vector3.new(0.2, 2.2, 1.5), CFrame.new(O + Vector3.new(fx, y, wz)), Color3.fromRGB(20, 18, 17), Enum.Material.SmoothPlastic)
						end
					end
				end
				-- a broken top: a few stumps of wall
				for _ = 1, 3 do
					local th = rng:NextNumber(2, 7)
					S.P("Stump", Vector3.new(18, th, rng:NextNumber(2, 6)), CFrame.new(O + Vector3.new(x, h + th / 2, z - rng:NextNumber(2, w - 2))) * A3(rng:NextNumber(-5, 5), 0, 0), col, Enum.Material.Concrete)
				end
				if rng:NextNumber() < 0.25 then
					local p = O + Vector3.new(x, h, z - w / 2)
					local e = S.smoke(p, 0, 4, Color3.fromRGB(46, 42, 40), 6, 12, Vector3.yAxis, 10); e.Rate = 2; e.Enabled = true
				end
				z -= w + rng:NextNumber(1, 8)
			end
		end
	end
	for k = 0, 5 do
		local w = rng:NextNumber(18, 30)
		local h = rng:NextNumber(14, 30)
		S.P("Block", Vector3.new(w, h, 16), CFrame.new(O + Vector3.new(-60 + k * 24, h / 2, -232 - rng:NextNumber(0, 30))), Color3.fromRGB(104, 96, 90), Enum.Material.Concrete)
	end
	do
		-- the church: a tower with its spire blown half away
		local c = O + Vector3.new(34, 0, -300)
		S.P("Tower", Vector3.new(12, 52, 12), CFrame.new(c + Vector3.new(0, 26, 0)), Color3.fromRGB(128, 116, 104), Enum.Material.Concrete)
		S.P("Belfry", Vector3.new(13, 1.2, 13), CFrame.new(c + Vector3.new(0, 52.6, 0)), Color3.fromRGB(110, 100, 92), Enum.Material.Concrete)
		S.cone("Spire", 10, 26, CFrame.new(c + Vector3.new(0, 64, 0)) * A3(8, 0, 6), Color3.fromRGB(58, 70, 66), Enum.Material.Metal)
		for _, sx in { -1, 1 } do S.P("Louvre", Vector3.new(0.3, 6, 3), CFrame.new(c + Vector3.new(sx * 6.1, 46, 0)), Color3.fromRGB(20, 18, 17), Enum.Material.SmoothPlastic) end
	end
	-- BEHIND THE STURMTIGER: the street runs back to a big burning apartment block across its end
	do
		local zc = 172
		local W, H = 70, 34
		local col = Color3.fromRGB(138, 120, 104)
		S.P("EndBlock", Vector3.new(W, H, 14), CFrame.new(O + Vector3.new(0, H / 2, zc + 7)), col:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Concrete)
		for fl = 0, 5 do
			local y = fl * 5.6
			S.P("Band", Vector3.new(W, 1.4, 0.8), CFrame.new(O + Vector3.new(0, y + 0.7, zc)), col, Enum.Material.Concrete)
			S.P("Cornice", Vector3.new(W, 0.35, 1.4), CFrame.new(O + Vector3.new(0, y + 5.4, zc - 0.2)), col:Lerp(Color3.new(1, 1, 1), 0.1), Enum.Material.Concrete)
			for k = 0, 13 do
				local x = -W / 2 + (k + 0.5) * W / 14
				local lit = rng:NextNumber() < 0.16
				S.P("Pier", Vector3.new(W / 14 * 0.45, 4.2, 0.8), CFrame.new(O + Vector3.new(x - W / 28, y + 3.5, zc)), col, Enum.Material.Concrete)
				S.P(lit and "Burning" or "Win", Vector3.new(W / 14 * 0.55, 3.0, 0.2), CFrame.new(O + Vector3.new(x + W / 56 * 0.1, y + 3.3, zc + 0.6)),
					lit and Color3.fromRGB(255, 130, 50) or Color3.fromRGB(20, 18, 17), lit and Enum.Material.Neon or Enum.Material.SmoothPlastic)
				if lit then
					local f = S.fire(O + Vector3.new(x, y + 3.6, zc - 0.4), 0, 1.6, 3, 0.8, Vector3.yAxis, 20); f.Rate = 14; f.Enabled = true
					local sm = S.smoke(O + Vector3.new(x, y + 5.4, zc - 0.6), 0, 1.6, Color3.fromRGB(36, 32, 30), 4, 7, Vector3.new(0, 1, -0.2), 12); sm.Rate = 3; sm.Enabled = true
				end
			end
		end
		-- the top floor half gone: a broken skyline of wall stumps, a roof beam hanging
		for k = 0, 9 do
			local th = rng:NextNumber(0, 6)
			if th > 1 then S.P("Stump", Vector3.new(W / 10 + 0.2, th, 1), CFrame.new(O + Vector3.new(-W / 2 + (k + 0.5) * W / 10, H + th / 2, zc)), col, Enum.Material.Concrete) end
		end
		S.P("Hanging", Vector3.new(0.6, 0.6, 14), CFrame.new(O + Vector3.new(12, H - 3, zc - 3)) * A3(52, 20, 0), Color3.fromRGB(34, 28, 24), Enum.Material.Wood)
		-- a barricade of rubble, carts and a toppled tram pole across the street in front of it
		for _ = 1, 8 do S.rubble(O + Vector3.new(rng:NextNumber(-9, 9), 0.2, zc - rng:NextNumber(6, 14)), rng:NextNumber(1.5, 2.8), rng) end
		S.P("TopplePole", Vector3.new(0.4, 0.4, 13), CFrame.new(O + Vector3.new(-1, 0.7, zc - 10)) * A3(0, 70, 4), Color3.fromRGB(46, 50, 46), Enum.Material.Metal)
		-- the big fire inside, lighting the street orange
		local glowP = S.P("Glow", Vector3.one * 0.2, CFrame.new(O + Vector3.new(0, 6, zc - 6))); glowP.Transparency = 1
		local gl = Instance.new("PointLight"); gl.Color = Color3.fromRGB(255, 140, 70); gl.Range = 40; gl.Brightness = 2; gl.Parent = glowP
		for _, px in { -18, 6, 22 } do
			local p = O + Vector3.new(px, H + 2, zc + 4)
			local e = S.smoke(p, 0, 7, Color3.fromRGB(34, 30, 28), 9, 16, Vector3.new(0.15, 1, 0.05), 14); e.Rate = 4; e.Enabled = true
			local f = S.fire(p - Vector3.new(0, 2, 0), 0, 4, 8, 0.9, Vector3.yAxis, 25); f.Rate = 18; f.Enabled = true
		end
	end
	-- a tram, blown off its rails and burnt out, slewed across the street behind the tank
	do
		local cf = CFrame.new(O + Vector3.new(2.5, 0, 78)) * A3(0, 24, 7)
		local red, cream = Color3.fromRGB(74, 30, 26), Color3.fromRGB(104, 94, 78)
		S.P("TramBody", Vector3.new(4.6, 2.2, 16), cf * CFrame.new(0, 1.8, 0), red, Enum.Material.CorrodedMetal)
		S.P("TramBand", Vector3.new(4.7, 1.9, 16.05), cf * CFrame.new(0, 3.85, 0), cream, Enum.Material.CorrodedMetal)
		S.P("TramRoof", Vector3.new(4.2, 0.5, 15.4), cf * CFrame.new(0, 5.0, 0), Color3.fromRGB(46, 42, 40), Enum.Material.CorrodedMetal)
		for k = -3, 3 do
			for _, sx in { -1, 1 } do S.P("TramWin", Vector3.new(0.1, 1.3, 1.6), cf * CFrame.new(sx * 2.36, 3.9, k * 2.1), Color3.fromRGB(16, 14, 14), Enum.Material.SmoothPlastic) end
		end
		S.P("Pantograph", Vector3.new(0.15, 2.4, 0.15), cf * CFrame.new(0, 6.2, 2) * A3(0, 0, 40), Color3.fromRGB(30, 30, 30), Enum.Material.Metal)
		for _, wz in { -5, 5 } do S.P("Bogie", Vector3.new(3.6, 0.9, 3.2), cf * CFrame.new(0, 0.45, wz), Color3.fromRGB(28, 26, 24), Enum.Material.Metal) end
		local sm = S.smoke((cf * CFrame.new(0, 5.5, -3)).Position, 0, 2, Color3.fromRGB(44, 40, 38), 4, 7, Vector3.yAxis, 12); sm.Rate = 3; sm.Enabled = true
	end
	-- smoke columns climbing all over the skyline behind
	for _ = 1, 7 do
		local p = O + Vector3.new(rng:NextNumber(-120, 120), rng:NextNumber(10, 30), rng:NextNumber(120, 320))
		local e = S.smoke(p, 0, 9, Color3.fromRGB(38, 34, 32), 7, 18, Vector3.new(0.2, 1, 0), 10); e.Rate = 2.5; e.Enabled = true
		local f = S.fire(p - Vector3.new(0, 4, 0), 0, 5, 6, 1, Vector3.yAxis, 30); f.Rate = 10; f.Enabled = true
	end
	-- fires still burning inside a few of the windows
	for _ = 1, 6 do
		local p = WIN[rng:NextInteger(1, #WIN)]
		if p then
			local f = S.fire(p, 0, 1.1, 2.4, 0.6, Vector3.yAxis, 25); f.Rate = 14; f.Enabled = true
			local lp = S.P("Glow", Vector3.one * 0.2, CFrame.new(p), Color3.new(1, 0.6, 0.3)); lp.Transparency = 1
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 150, 70); l.Range = 12; l.Brightness = 2.2; l.Parent = lp
		end
	end
	for k = 1, 5 do
		local p = O + Vector3.new(rng:NextNumber(-60, 60), rng:NextNumber(8, 20), rng:NextNumber(-260, -80))
		local e, a = S.emitter(CFrame.lookAt(p, p + Vector3.yAxis), {
			Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(40, 36, 34), Color3.fromRGB(96, 90, 86)),
			Size = S.NS(0, 4, 1, 14), Transparency = S.NS(0, 0.2, 1, 1), Lifetime = NumberRange.new(10, 14), Speed = NumberRange.new(4, 7),
			SpreadAngle = Vector2.new(8, 8), Acceleration = Vector3.new(1.5, 0, 0.5), Rate = 3, LightInfluence = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-10, 10),
		})
		e.Enabled = true
		local f = S.fire(p - Vector3.new(0, 6, 0), 0, 3, 3, 0.8, Vector3.yAxis, 30); f.Rate = 18; f.Enabled = true
	end
	-- dust in the air
	do
		local e, a = S.emitter(CFrame.new(O + Vector3.new(0, 6, -20)), {
			Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(200, 186, 166)), Size = S.NS(0, 0.08, 1, 0.08),
			Transparency = S.NS(0, 1, 0.3, 0.4, 0.7, 0.4, 1, 1), Lifetime = NumberRange.new(5, 8), Rate = 40, Speed = NumberRange.new(0.2, 0.8),
			SpreadAngle = Vector2.new(180, 180), LightEmission = 0.3, LightInfluence = 1,
		})
		a.Size = Vector3.new(30, 10, 80); e.Shape = Enum.ParticleEmitterShape.Box; e.Enabled = true
	end
	-- the target: an apartment block across the end of the street, held by the enemy
	local tgtC = O + Vector3.new(0, 0, -190)
	local block = {}
	do
		local W, H, D = 40, 26, 12
		local col = Color3.fromRGB(150, 132, 112)
		for fl = 0, 4 do
			local y = fl * 5.2
			table.insert(block, S.P("Floor", Vector3.new(W, 0.7, D), CFrame.new(tgtC + Vector3.new(0, y + 0.35, 0)), Color3.fromRGB(118, 112, 104), Enum.Material.Concrete))
			for k = 0, 8 do
				table.insert(block, S.P("Pier", Vector3.new(W / 9 * 0.62, 4.5, 1.2), CFrame.new(tgtC + Vector3.new(-W / 2 + (k + 0.5) * W / 9, y + 2.95, D / 2)), col, Enum.Material.Concrete))
			end
			table.insert(block, S.P("Spandrel", Vector3.new(W, 1.2, 1.3), CFrame.new(tgtC + Vector3.new(0, y + 0.9, D / 2)), col:Lerp(Color3.new(0, 0, 0), 0.08), Enum.Material.Concrete))
		end
		table.insert(block, S.P("Rear", Vector3.new(W, H, 1), CFrame.new(tgtC + Vector3.new(0, H / 2, -D / 2)), col:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Concrete))
		table.insert(block, S.P("Roof", Vector3.new(W + 1, 1, D + 1), CFrame.new(tgtC + Vector3.new(0, H, 0)), Color3.fromRGB(70, 66, 62), Enum.Material.Slate))
		-- muzzle flashes from its windows: the enemy is in there
		for k = 1, 4 do
			local p = tgtC + Vector3.new(rng:NextNumber(-16, 16), rng:NextInteger(1, 4) * 5.2 + 2.5, D / 2 + 0.3)
			SCN.delay(rng:NextNumber(0.5, 5), function() if S.folder.Parent then S.flash(p, 1.2, Color3.fromRGB(255, 220, 140), 0.06) end end)
		end
	end
	-- the Sturmtiger, rolling up the street
	local start = CFrame.lookAt(O + Vector3.new(0, 0.2, 24), O + Vector3.new(0, 0.2, -10))
	local T = S.tank("Sturmtiger", start)
	if not T then return end
	local eng = S.sound(SND.Maybach, O + Vector3.new(0, 2, 20), 0.45, 0.78, true)
	local tz = 24
	local rolling = true
	S.every(function(dt)
		if T.Shake > 0 then T.Shake = math.max(0, T.Shake - dt * 3) end
		if rolling then tz = math.max(10, tz - dt * 3.2) end
		local bob = 0
		T.place(CFrame.lookAt(O + Vector3.new(0, 0.2 + bob, tz), O + Vector3.new(0, 0.2 + bob, tz - 10)))
	end)

	-- SHOT 1: from the rubble down the street, low, the steel monster crawling out of the dust
	S.fov(55)
	S.camCF = CFrame.lookAt(O + Vector3.new(-6, 1.4, -14), O + Vector3.new(0, 2.6, 20))
	S.focus(30, 10)
	S.unblack(1.0)
	S.camMove(S.camCF, CFrame.lookAt(O + Vector3.new(-4.5, 1.1, -8), O + Vector3.new(0, 2.4, 16)), 3.4)
	rolling = false
	eng.PlaybackSpeed = 0.7

	-- SHOT 2: the mortar raises its head (the elevation is the one the shot needs)
	local mp0 = T.muzzle()
	local tgtPt = tgtC + Vector3.new(-3, 13, 6)
	local G = Vector3.new(0, -22, 0)
	local FLY = 2.6
	local v0 = (tgtPt - mp0 - G * 0.5 * FLY * FLY) / FLY
	local wantPitch = math.asin(math.clamp(v0.Unit.Y, -1, 1))
	local side = T.Base * CFrame.new(5.5, 2.2, -3.5)
	S.fov(48)
	S.camCF = CFrame.lookAt(side.Position, (T.Base * CFrame.new(0.4, 3.2, -4)).Position)
	S.focus(6, 3)
	local gear = S.sound(SND.Gear, mp0, 0, 0.55, true) -- silent: the mortar was elevated by hand
	local tr = T.Turret
	local t0 = 0
	local stopRaise = S.every(function(dt)
		t0 += dt
		local k = math.clamp(t0 / 2.4, 0, 1)
		tr.Pitch = wantPitch * (k * k * (3 - 2 * k))
	end)
	-- dust shaken off the mantlet as it lifts
	S.smoke(mp0 - (T.Base.LookVector * 1), 6, 0.5, Color3.fromRGB(170, 160, 146), 1.5, 2.5, Vector3.new(0, -1, 0), 40)
	S.camMove(S.camCF, CFrame.lookAt((T.Base * CFrame.new(4.6, 1.4, -6)).Position, (T.Base * CFrame.new(0.4, 4.2, -6)).Position), 2.6)
	gear:Stop()
	stopRaise()
	tr.Pitch = wantPitch

	-- SHOT 3: up in the air on the line of the bore, looking straight back down the barrel
	local mp, dir = T.muzzle()
	v0 = (tgtPt - mp - G * 0.5 * FLY * FLY) / FLY
	local function path(t) return mp + v0 * t + G * 0.5 * t * t end
	local TC = 0.42                                   -- (where on its flight the rocket passes the camera)
	local pc = path(TC)
	local f0 = CFrame.lookAt(pc, mp)
	local boreCam = CFrame.lookAt(pc + f0.RightVector * 2.6 + f0.UpVector * 0.7, mp)
	-- (no overhead tram wire across the lens)
	for _, w in S.folder:GetChildren() do
		if (w.Name == "Span" or w.Name == "Contact" or w.Name == "Dangle") and w:IsA("BasePart") then
			local l = boreCam:PointToObjectSpace(w.Position)
			if l.Z < 0 and l.Z > -40 then w:Destroy() end
		end
	end
	S.fov(40)
	S.camCF = boreCam * CFrame.new(0, 0, 3)
	S.focus((mp - boreCam.Position).Magnitude, 6)
	S.camMove(S.camCF, boreCam, 1.3, "out")
	-- IGNITION: no gun blast - the rocket motor lights in the barrel and it leaves on its own fire
	S.muzzleLight(mp + dir * 0.4, 1.4)
	S.fire(mp, 10, 0.9, 16, 0.25, dir, 18)
	S.smoke(mp, 6, 0.8, Color3.fromRGB(196, 190, 182), 6, 1.6, dir, 30)
	-- (the 38 cm round: a sharp crack as the propellant lights in the bore, then the rocket motor's tearing roar)
	S.sound("rbxassetid://101663861280893", mp, 1.0, 0.78, false, 260)
	S.sound("rbxassetid://12222065", mp, 0.7, 0.62, false, 200)
	S.sound(SND.Boom, mp, 0.45, 1.2, false, 120)
	T.Shake = 0.3
	S.shake = 0.5
	local R = makeRocket(S, 2.05, 0.52)
	local tail = Instance.new("Attachment"); tail.Parent = R.Tail
	local trail = Instance.new("ParticleEmitter"); trail.Texture = TEX_SMOKE
	trail.Color = ColorSequence.new(Color3.fromRGB(196, 190, 182), Color3.fromRGB(128, 122, 116))
	trail.Size = S.NS(0, 0.18, 0.2, 0.55, 1, 1.9); trail.Transparency = S.NS(0, 0.5, 0.3, 0.7, 1, 1)
	trail.Lifetime = NumberRange.new(1.0, 1.8); trail.Rate = 90; trail.Speed = NumberRange.new(0.3, 1.2); trail.SpreadAngle = Vector2.new(10, 10)
	trail.Drag = 1; trail.LightInfluence = 0.8; trail.Rotation = NumberRange.new(0, 360); trail.RotSpeed = NumberRange.new(-60, 60)
	trail.EmissionDirection = Enum.NormalId.Back; trail.Parent = tail
	local flame = Instance.new("ParticleEmitter"); flame.Texture = TEX_FIRE
	flame.Color = ColorSequence.new(Color3.fromRGB(255, 240, 190), Color3.fromRGB(255, 120, 40))
	flame.Size = S.NS(0, 0.75, 0.5, 0.45, 1, 0.1); flame.Lifetime = NumberRange.new(0.08, 0.16); flame.Rate = 260; flame.Speed = NumberRange.new(10, 16)
	flame.LightEmission = 1; flame.LightInfluence = 0; flame.EmissionDirection = Enum.NormalId.Back; flame.SpreadAngle = Vector2.new(8, 8); flame.Parent = tail
	local glow = Instance.new("PointLight"); glow.Color = Color3.fromRGB(255, 170, 90); glow.Range = 16; glow.Brightness = 4; glow.Parent = R.Tail
	do
		-- the motor's roar travels with the rocket
		local roar = Instance.new("Sound"); roar.SoundId = "rbxassetid://126810031871816"; roar.Looped = true
		roar.Volume = 0.9 * S.vol; roar.PlaybackSpeed = 0.82; roar.RollOffMinDistance = 12; roar.RollOffMaxDistance = 420
		roar:SetAttribute("PS0", 0.82); roar.Parent = R.Tail; roar:Play()
	end
	local rt, spin = 0, 0
	local flying = true
	S.every(function(dt)
		if not flying then return end
		rt += dt
		spin += dt * 9
		local rpos = path(rt)
		local vel = v0 + G * rt
		R.set(CFrame.lookAt(rpos, rpos + vel) * CFrame.Angles(0, 0, spin))
		tail.WorldCFrame = CFrame.lookAt(R.Tail.Position, R.Tail.Position + vel)
	end)
	R.set(CFrame.lookAt(mp, mp + v0))
	-- it comes up the bore line at us... and time slows as it slides past the left of the frame
	while rt < TC - 0.2 do S.wait(0.01) end
	S.slow(0.4); S.wait(0.02); S.slow(0.12)
	S.grade({ Contrast = 0.32, Saturation = -0.42, Tint = Color3.fromRGB(236, 242, 255) })
	S.sound(SND.Whoosh, pc, 0.7, 0.35)
	S.focus(3, 14)
	-- (the camera leans a little after it as it goes by)
	S.camMove(boreCam, boreCam * CFrame.Angles(0, math.rad(10), 0), 0.42, "linear")
	-- time runs again - and the camera sweeps down to the hatch
	S.grade({ Contrast = 0.2, Saturation = -0.3, Tint = Color3.fromRGB(255, 234, 208) })
	S.slow(0.4); S.wait(0.02); S.slow(1)
	local hatch = T.Base * CFrame.new(T.Size.X * 0.24, T.Size.Y - 0.05, T.Size.Z * 0.08)
	local shoulder = CFrame.lookAt((hatch * CFrame.new(2.9, 2.7, 3.4)).Position, (hatch * CFrame.new(1.6, 2.4, -30)).Position)
	S.fov(70, 0.5)
	S.focus(10, 30)
	do
		local fromCF = S.camCF
		local fromLook = fromCF.Position + fromCF.LookVector * 30
		local toLook = shoulder.Position + shoulder.LookVector * 30
		local t = 0
		while t < 0.85 do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = math.min(1, t / 0.85)
			k = k * k * (3 - 2 * k)
			local pos = fromCF.Position:Lerp(shoulder.Position, k) + Vector3.new(0, math.sin(k * math.pi) * 3, 0)
			S.camCF = CFrame.lookAt(pos, fromLook:Lerp(toLook, k))
		end
		S.camCF = shoulder
	end
	S.fov(58, 0.4)
	-- you push the hatch open and come up halfway, arms down on the roof, watching it go
	-- (arm poses: shoulder = turn, raise, twist; found by fitting the hands to where they should be)
	local REST = {
		RS = A3(0, 60, 0) * A3(45, 0, 0) * A3(0, -30, 0), LS = A3(0, -60, 0) * A3(45, 0, 0) * A3(0, 30, 0),
		RE = A3(40, 0, 0), LE = A3(40, 0, 0),
	}
	-- (one forearm thrown across the eyes; the other hand stays braced on the roof)
	local COVER = {
		RS = A3(0, 60, 0) * A3(100, 0, 0) * A3(0, 60, 0), RE = A3(20, 0, 0),
		LS = REST.LS, LE = REST.LE,
	}
	-- (a German crewman in the black panzer wrap and field cap - never the player's own avatar and clothes)
	local act = (S.kitSoldier and S.kitSoldier(hatch * CFrame.new(0, -3.0, 0), 3.0, "TK")) or S.actor(hatch * CFrame.new(0, -3.0, 0), 3.0)
	local stopAct
	if act then
		local up = 0
		stopAct = S.every(function(dt)
			up += dt
			local k = math.clamp(up / 1.25, 0, 1)
			local e = k * k * k * (k * (k * 6 - 15) + 10)               -- (smootherstep)
			local ka = math.clamp((up - 0.35) / 1.0, 0, 1)                -- (the arms follow a beat behind the body)
			local ea = ka * ka * (3 - 2 * ka)
			local breathe = math.sin(up * 2.2) * 0.02 * k
			act.place(hatch * CFrame.new(0, -3.0 + e * 1.5 + breathe, 0))
			local UP = { LS = A3(0, -20, 0) * A3(150, 0, 0), RS = A3(0, 20, 0) * A3(150, 0, 0), LE = A3(15, 0, 0), RE = A3(15, 0, 0) }
			act.pose({
				LS = UP.LS:Lerp(REST.LS, ea), RS = UP.RS:Lerp(REST.RS, ea),
				LE = UP.LE:Lerp(REST.LE, ea), RE = UP.RE:Lerp(REST.RE, ea),
				Waist = A3(-2 - 5 * ea, 0, 0), Neck = A3(-4 * e, math.sin(up * 0.7) * 4 * e, 0),
			})
		end)
	end
	-- the rocket flies on, down the street
	while flying and rt < FLY do S.wait(0.03) end
	flying = false
	R.Model:Destroy()
	-- IMPACT: the flash first ...
	S.focus(60, 80)
	local bp = tgtPt
	S.bigBlast(bp, 3.2, Color3.fromRGB(150, 138, 122))
	S.flash(bp, 26, Color3.fromRGB(255, 200, 140), 0.35)
	S.emitter(CFrame.lookAt(bp, bp + Vector3.yAxis), {
		Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(70, 62, 56), Color3.fromRGB(150, 140, 128)), Size = S.NS(0, 8, 1, 26),
		Transparency = S.NS(0, 0.1, 0.7, 0.35, 1, 1), Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(10, 18),
		SpreadAngle = Vector2.new(22, 22), Drag = 0.4, Rate = 30, LightInfluence = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15),
		EmissionDirection = Enum.NormalId.Front,
	}, 40).Enabled = true
	-- the block comes apart
	for _, p in block do
		if p.Parent then
			local off = p.Position - bp
			local v = (off.Magnitude > 0.1 and off.Unit or Vector3.yAxis) * rng:NextNumber(18, 45) + Vector3.new(0, rng:NextNumber(5, 25), 0)
			local spin3 = Vector3.new(rng:NextNumber(-2, 2), rng:NextNumber(-2, 2), rng:NextNumber(-2, 2))
			local c0, t = p.CFrame, 0
			local near = off.Magnitude < 16
			if not near then v = Vector3.new(0, -2, 0); spin3 *= 0.15 end
			local delay = near and 0 or rng:NextNumber(0.3, 1.2)
			S.every(function(dt)
				t += dt
				local tt = math.max(0, t - delay)
				if tt <= 0 or not p.Parent then return end
				local g = Vector3.new(0, -50, 0)
				local pos = c0.Position + v * tt + g * 0.5 * tt * tt
				if pos.Y < O.Y + 0.5 then pos = Vector3.new(pos.X, O.Y + 0.5, pos.Z) end
				p.CFrame = CFrame.new(pos) * c0.Rotation * CFrame.Angles(spin3.X * tt, spin3.Y * tt, spin3.Z * tt)
			end)
		end
	end
	-- ... the sound a moment later, and the dust front comes rolling up the street
	S.wait(0.7)
	S.sound(SND.HeavyHit, bp, 1.0, 0.8, false, 600)
	S.sound(SND.Expl, bp, 1.0, 0.62, false, 600)
	S.sound(SND.Tail, bp, 0.9, 0.9, false, 900)
	S.sound(SND.Crumble, bp, 0.9, 0.6, false, 400)
	S.shake = 1.6
	S.emitter(CFrame.lookAt(bp + Vector3.new(0, 2, 10), bp + Vector3.new(0, 2, 60)), {
		Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(160, 148, 132)), Size = S.NS(0, 6, 1, 16),
		Transparency = S.NS(0, 0.15, 0.7, 0.5, 1, 1), Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(40, 60),
		SpreadAngle = Vector2.new(25, 8), Drag = 0.6, LightInfluence = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20),
		EmissionDirection = Enum.NormalId.Front,
	}, 50)
	S.wait(1.0)
	-- SHOT 4: in front of you as the dust reaches the tank - you throw your arms up over your eyes
	if stopAct then stopAct() end
	local face = CFrame.lookAt((hatch * CFrame.new(-2.7, 1.75, -2.6)).Position, (hatch * CFrame.new(0.5, 1.05, 0.6)).Position)
	S.fov(46)
	S.camCF = face
	S.focus(3.6, 2)
	S.shake = 1.2
	local grit = S.emitter(hatch * CFrame.new(0, 1.4, -12), {
		Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(176, 162, 142), Color3.fromRGB(140, 128, 112)), Size = S.NS(0, 1.5, 1, 5),
		Transparency = S.NS(0, 0.55, 0.6, 0.7, 1, 1), Lifetime = NumberRange.new(1.0, 1.6), Speed = NumberRange.new(26, 38),
		SpreadAngle = Vector2.new(30, 18), Rate = 70, LightInfluence = 1, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60),
		EmissionDirection = Enum.NormalId.Back,
	})
	grit.Enabled = true
	local bits = S.emitter(hatch * CFrame.new(0, 1.6, -10), {
		Color = ColorSequence.new(Color3.fromRGB(120, 110, 98)), Size = S.NS(0, 0.08, 1, 0.08), Lifetime = NumberRange.new(0.6, 1),
		Speed = NumberRange.new(40, 55), SpreadAngle = Vector2.new(20, 15), Rate = 120, LightInfluence = 1,
		EmissionDirection = Enum.NormalId.Back,
	})
	bits.Enabled = true
	if act then
		local tc = 0
		S.every(function(dt)
			tc += dt
			local k = math.clamp(tc / 0.3, 0, 1)
			local e = k * k * (3 - 2 * k)
			act.pose({
				LS = REST.LS:Lerp(COVER.LS, e), RS = REST.RS:Lerp(COVER.RS, e),
				LE = REST.LE:Lerp(COVER.LE, e), RE = REST.RE:Lerp(COVER.RE, e),
				Waist = A3(-7 - 12 * e, -12 * e, 0), Neck = A3(-14 * e, 16 * e, 0),
			})
		end)
	end
	S.camMove(face, face * CFrame.new(0, 0, 0.8), 2.2, "out")
	eng:Stop()
	S.black(0.9)
end

Scenes.Tiger = function(S)
	S.light({ ClockTime = 17.0, Brightness = 1.4, Ambient = Color3.fromRGB(70, 74, 72), OutdoorAmbient = Color3.fromRGB(116, 120, 114),
		FogColor = Color3.fromRGB(130, 132, 126), FogStart = 70, FogEnd = 560, ExposureCompensation = -0.05, GeographicLatitude = 50,
		Atmosphere = { Density = 0.42, Color = Color3.fromRGB(150, 144, 132), Decay = Color3.fromRGB(100, 90, 78), Haze = 2.2, Glare = 0.3, Offset = 0.1 } })
	S.overcast(Color3.fromRGB(96, 92, 86), 140)
	S.grade({ Contrast = 0.26, Saturation = -0.32, Tint = Color3.fromRGB(250, 238, 220) })
	local O = S.O
	local rng = Random.new(1943)
	-- the land: a broad field rising gently to a long ridge across the view (toward -Z). The ridge is a mesh of
	-- triangles over a smooth height profile (it flattens out into the field with no edge), and the ground height
	-- the tanks are set on is computed from exactly those triangles - so nothing floats or sinks.
	ground(S, Color3.fromRGB(70, 82, 48), Enum.Material.Grass)
	local crestZ, hillH = -95, 10
	local WZ = 95
	local function prof(x, z)
		local dz = (z - crestZ) / WZ
		if math.abs(dz) >= 1 then return 0 end
		local cz = math.cos(dz * math.pi / 2); cz = cz * cz
		local ax = math.abs(x)
		local fx = ax < 220 and 1 or (ax < 300 and (1 - ((ax - 220) / 80) ^ 2) or 0)
		return hillH * cz * fx * (1 + 0.14 * math.sin(x / 41) + 0.06 * math.sin(x / 13 + 1))
	end
	local CELL = 12
	local X0, X1 = -300, 300
	local Z0, Z1 = crestZ - WZ, crestZ + WZ
	local nx, nz = (X1 - X0) / CELL, math.ceil((Z1 - Z0) / CELL)
	local H = {}
	for i = 0, nx do H[i] = {}; for j = 0, nz do H[i][j] = prof(X0 + i * CELL, Z0 + j * CELL) end end
	local base = Color3.fromRGB(70, 84, 48)
	local built = 0
	for i = 0, nx - 1 do
		for j = 0, nz - 1 do
			local h00, h10, h01, h11 = H[i][j], H[i + 1][j], H[i][j + 1], H[i + 1][j + 1]
			if h00 + h10 + h01 + h11 > 0.02 then
				local x0, z0 = O.X + X0 + i * CELL, O.Z + Z0 + j * CELL
				local p00 = Vector3.new(x0, O.Y + h00, z0)
				local p10 = Vector3.new(x0 + CELL, O.Y + h10, z0)
				local p01 = Vector3.new(x0, O.Y + h01, z0 + CELL)
				local p11 = Vector3.new(x0 + CELL, O.Y + h11, z0 + CELL)
				-- (a faint patchwork of greens so the slope isn't one flat colour)
				local col = base:Lerp(Color3.fromRGB(92, 98, 58), rng:NextNumber(0, 0.35))
				S.tri(p00, p10, p11, col, Enum.Material.Grass, 0.6)
				S.tri(p00, p11, p01, col, Enum.Material.Grass, 0.6)
				built += 1
				if built % 120 == 0 then task.wait() end
			end
		end
	end
	-- the height of that mesh anywhere (the same two triangles per cell)
	local function gy(x, z)
		local lx, lz = (x - O.X - X0) / CELL, (z - O.Z - Z0) / CELL
		local i, j = math.floor(lx), math.floor(lz)
		if i < 0 or j < 0 or i >= nx or j >= nz then return O.Y end
		local fx, fz = lx - i, lz - j
		local h00, h10, h01, h11 = H[i][j], H[i + 1][j], H[i][j + 1], H[i + 1][j + 1]
		local h
		if fx >= fz then h = h00 + fx * (h10 - h00) + fz * (h11 - h10)
		else h = h00 + fz * (h01 - h00) + fx * (h11 - h01) end
		return O.Y + h
	end
	-- hills further back, darker in the haze (seen only from a distance)
	-- (two long ridges, one behind the other, each a smooth band of triangles rising out of the valley -
	-- a soft rolling skyline instead of lumps - the nearer one wooded along its crest)
	local function ridgeH(x, base, amp, ph) return base + amp * (0.55 * math.sin(x / 90 + ph) + 0.3 * math.sin(x / 37 + ph * 2.3) + 0.15 * math.sin(x / 15 + ph * 4.1)) end
	local ridges = {
		{ z0 = crestZ - 170, z1 = crestZ - 300, base = 34, amp = 10, ph = 0.7, col = Color3.fromRGB(46, 56, 38) },
		{ z0 = crestZ - 300, z1 = crestZ - 470, base = 62, amp = 16, ph = 2.1, col = Color3.fromRGB(70, 78, 70) },
	}
	for _, R in ridges do
		local step = 24
		for x = -460, 436, step do
			local a1 = O + Vector3.new(x, -6, R.z0)
			local b1 = O + Vector3.new(x + step, -6, R.z0)
			local a2 = O + Vector3.new(x, ridgeH(x, R.base, R.amp, R.ph), R.z1)
			local b2 = O + Vector3.new(x + step, ridgeH(x + step, R.base, R.amp, R.ph), R.z1)
			S.tri(a1, b1, a2, R.col, Enum.Material.Grass, 2)
			S.tri(b1, b2, a2, R.col, Enum.Material.Grass, 2)
			local a3, b3 = O + Vector3.new(x, -6, R.z1 - 90), O + Vector3.new(x + step, -6, R.z1 - 90)
			S.tri(a2, b2, a3, R.col, Enum.Material.Grass, 2)
			S.tri(b2, b3, a3, R.col, Enum.Material.Grass, 2)
		end
	end
	do
		local R = ridges[1]
		for _ = 1, 90 do
			local x = rng:NextNumber(-420, 400)
			if math.sin(x / 55) > -0.55 then
				local f = rng:NextNumber(0.72, 1.0)
				local y = -6 + (ridgeH(x, R.base, R.amp, R.ph) + 6) * f
				S.pine(O + Vector3.new(x, y - 0.5, R.z0 + (R.z1 - R.z0) * f), rng:NextNumber(16, 26), rng, false)
			end
		end
	end
	S.groundAt = gy
	-- a burning village on the far slope, and the war going on beyond the ridge
	for k = 0, 4 do
		local x, z = O.X - 70 + k * 24 + rng:NextNumber(-4, 4), O.Z + crestZ - 150 - rng:NextNumber(0, 20)
		local cf = CFrame.new(x, S.groundAt(x, z), z) * A3(0, rng:NextNumber(-25, 25), 0)
		S.house(cf, rng:NextNumber(9, 12), 7, 4.6, rng, { Wall = Color3.fromRGB(200, 190, 170), Roof = Color3.fromRGB(120, 72, 56), Ruined = k % 2 == 0 })
		if k % 2 == 0 then
			local p = cf.Position + Vector3.new(0, 3, 0)
			local f = S.fire(p, 0, 3, 5, 0.9, Vector3.yAxis, 25); f.Rate = 18; f.Enabled = true
			local sm = S.smoke(p + Vector3.new(0, 4, 0), 0, 6, Color3.fromRGB(30, 28, 26), 6, 16, Vector3.new(0.3, 1, 0), 10); sm.Rate = 3; sm.Enabled = true
		end
	end
	S.distantWar(O + Vector3.new(0, 0, crestZ - 60), 280, 7, rng, 200, 340)
	-- a church steeple over the village
	do
		local x, z = O.X + 40, O.Z + crestZ - 175
		local base = CFrame.new(x, S.groundAt(x, z), z)
		S.P("Tower", Vector3.new(6, 22, 6), base * CFrame.new(0, 11, 0), Color3.fromRGB(176, 168, 152), Enum.Material.Concrete)
		S.cone("Steeple", 6.5, 12, base * CFrame.new(0, 28, 0), Color3.fromRGB(70, 66, 64), Enum.Material.Slate)
	end
	-- dry-stone walls running across the field
	for _, w in { { -140, 30, -50, 34 }, { 60, 20, 160, 28 } } do
		local n = math.floor((w[3] - w[1]) / 2.4)
		for i = 0, n do
			local x = O.X + w[1] + i * 2.4
			local z = O.Z + w[2] + (w[4] - w[2]) * i / n
			if rng:NextNumber() < 0.9 then
				S.P("Stone", Vector3.new(2.3, rng:NextNumber(0.9, 1.4), 1.1), CFrame.new(x, S.groundAt(x, z) + 0.5, z) * A3(rng:NextNumber(-4, 4), rng:NextNumber(-6, 6), rng:NextNumber(-4, 4)), Color3.fromRGB(116, 110, 100):Lerp(Color3.fromRGB(80, 78, 70), rng:NextNumber(0, 0.6)), Enum.Material.Slate)
			end
		end
	end
	local gy = S.groundAt
	-- shell craters: a dark scorched scoop with a low rim of thrown earth, flat to the ground
	local function crater(x, z, r)
		local y = gy(x, z)
		S.ball("Rim", Vector3.new(r * 2.6, r * 0.35, r * 2.5), CFrame.new(x, y, z) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(86, 74, 56), Enum.Material.Ground)
		S.ball("Scoop", Vector3.new(r * 1.8, r * 0.36, r * 1.7), CFrame.new(x, y + 0.02, z), Color3.fromRGB(38, 32, 26), Enum.Material.Mud)
	end
	for _ = 1, 16 do
		local x, z = O.X + rng:NextNumber(-60, 60), O.Z + rng:NextNumber(-22, 40)
		if not (math.abs(x - O.X) < 26 and z - O.Z > -22 and z - O.Z < 4) then crater(x, z, rng:NextNumber(1.6, 2.8)) end
	end
	-- trees: a dark wood along the ridge on both flanks, single trees out in the fields, hedgerows
	for _ = 1, 40 do
		local sx = rng:NextNumber() < 0.5 and -1 or 1
		local x, z = O.X + sx * rng:NextNumber(48, 190), O.Z + rng:NextNumber(crestZ - 40, crestZ + 30)
		S.leafTree(Vector3.new(x, S.groundAt(x, z) - 0.3, z), rng:NextNumber(16, 26), rng, Color3.fromRGB(44, 62, 36))
	end
	for _ = 1, 14 do
		local sx = rng:NextNumber() < 0.5 and -1 or 1
		local x, z = O.X + sx * rng:NextNumber(60, 170), O.Z + rng:NextNumber(10, 120)
		S.leafTree(Vector3.new(x, S.groundAt(x, z) - 0.3, z), rng:NextNumber(12, 20), rng)
	end
	-- (11 Dec 2026) real bocage either side of the field - earth bank, ragged hedge, oaks and pollards (Squads.Bocage) -
	-- with a field opening about 6 studs wide between lengths; was a row of grass-coloured sphere lumps
	local Bocage = require(script.Parent:WaitForChild("Bocage"))
	for _, sx in { -1, 1 } do
		local z = -10
		while z < 140 do
			local len = rng:NextNumber(16, 30)
			local z2 = math.min(z + len, 140)
			local x = O.X + sx * 58
			Bocage.Segment(S.folder, Vector3.new(x, S.groundAt(x, O.Z + z), O.Z + z), Vector3.new(x, S.groundAt(x, O.Z + z2), O.Z + z2), { Rng = rng, Collide = false, Ditch = -sx })
			z = z2 + 6
		end
	end
	S.house(CFrame.new(O + Vector3.new(-88, S.groundAt(O.X - 88, O.Z + 20) - O.Y, 20)) * A3(0, 74, 0), 14, 9, 5.4, rng, { Wall = Color3.fromRGB(196, 186, 166), Roof = Color3.fromRGB(130, 70, 56), Ruined = true })
	S.poles(O + Vector3.new(-46, 0, 160), O + Vector3.new(-46, 0, 20), 4, rng)
	-- smoke drifting across the field from fires off to the side
	for _, p in { Vector3.new(-70, 2, 10), Vector3.new(80, 2, -10), Vector3.new(30, 2, 60) } do
		local e = S.smoke(O + p, 0, 8, Color3.fromRGB(56, 54, 50), 4, 16, Vector3.new(0.6, 0.6, 0.2), 20); e.Rate = 3; e.Enabled = true
	end

	-- the Shermans at the foot of the slope, and one already knocked out and burning
	local shermans = {}
	for k, x in { -16, -3, 11 } do
		local p = O + Vector3.new(x, 0, -10 + (k % 2) * 5)
		p = Vector3.new(p.X, S.groundAt(p.X, p.Z), p.Z)
		local M = S.tank("M4A2", CFrame.lookAt(p, p + Vector3.new(0, 0, -1)))
		if M then table.insert(shermans, M); M.Alive = true end
		-- (a soft fill from the open sky on their faces, so the olive drab reads in the overcast instead of
		-- going black - it's what a cinematographer's bounce board would give)
		local fp = S.P("Fill", Vector3.one * 0.2, CFrame.new(p + Vector3.new(-3, 7, -9))); fp.Transparency = 1
		local fl = Instance.new("PointLight"); fl.Color = Color3.fromRGB(200, 210, 220); fl.Range = 16; fl.Brightness = 1.1; fl.Shadows = false; fl.Parent = fp
	end
	do
		local p = O + Vector3.new(30, 0, -16)
		p = Vector3.new(p.X, S.groundAt(p.X, p.Z), p.Z)
		local W = S.tank("M4A2", CFrame.lookAt(p, p + Vector3.new(-0.4, 0, -1)) * A3(0, 0, 4))
		if W then
			for _, part in W.Model:GetDescendants() do if part:IsA("BasePart") then part.Color = part.Color:Lerp(Color3.fromRGB(24, 22, 20), 0.75) end end
			if W.Turret then W.Turret.Yaw = 0.9; W.Turret.Pitch = -0.08; W.place() end
			local f = S.fire(p + Vector3.new(0, 2.5, 0), 0, 2.4, 6, 0.9, Vector3.yAxis, 25); f.Rate = 22; f.Enabled = true
			local sm = S.smoke(p + Vector3.new(0, 4, 0), 0, 4, Color3.fromRGB(20, 18, 16), 7, 12, Vector3.new(0.3, 1, 0), 10); sm.Rate = 6; sm.Enabled = true
		end
	end
	-- the Tiger, hidden behind the crest
	local tz = crestZ - 50
	local tx = O.X - 2
	local function poseOnGround(z)
		local yb = S.groundAt(tx, O.Z + z + 2.6)
		local yf = S.groundAt(tx, O.Z + z - 2.6)
		local y = (yb + yf) / 2
		local pos = Vector3.new(tx, y, O.Z + z)
		return CFrame.lookAt(pos, pos + Vector3.new(0, (yb - yf) / 5.2, 1))
	end
	local T = S.tank("Tiger", poseOnGround(tz))
	if not T then return end
	local gunPart = {}
	if T.Turret then for _, e in T.Turret.GunParts do gunPart[e[1]] = true end end
	local armour = {}
	for _, p in T.Model:GetDescendants() do
		if p:IsA("BasePart") and p.Transparency < 1 and not gunPart[p] and p.Name ~= "Track" then p.CanQuery = true; table.insert(armour, p) end
	end
	local hitRP = RaycastParams.new(); hitRP.FilterType = Enum.RaycastFilterType.Include; hitRP.FilterDescendantsInstances = armour
	-- who each gun is aimed at (Shermans: the Tiger; the Tiger: whatever we tell it)
	local tigerAim = nil
	local tigerRate = 0.6
	local tigerHoldPitch = false
	local tigerV = 0
	S.every(function(dt)
		local tp = T.Base.Position + Vector3.new(0, 2.6, 0)
		for _, M in shermans do
			if M.Alive and M.Turret then
				T.turn(M.Turret, M.aimYaw(M.Turret, tp), 1.2, dt)
				local want = math.clamp(M.aimPitch(M.Turret, tp), math.rad(-10), math.rad(25))
				M.Turret.Pitch += math.clamp(want - M.Turret.Pitch, -0.6 * dt, 0.6 * dt)
			end
			if M.Shake > 0 then M.Shake = math.max(0, M.Shake - dt * 4) end
			M.place()
		end
		if T.Shake > 0 then T.Shake = math.max(0, T.Shake - dt * 3) end
		if tigerAim and T.Turret then
			-- (a heavy turret: it eases into the turn and slows as it comes on)
			local want = T.aimYaw(T.Turret, tigerAim)
			local d = (want - T.Turret.Yaw + math.pi) % (2 * math.pi) - math.pi
			tigerV = tigerV or 0
			local vt = math.clamp(d * 1.2, -tigerRate, tigerRate)
			tigerV += (vt - tigerV) * math.min(1, dt * 2.5)
			T.Turret.Yaw += tigerV * dt
			if not tigerHoldPitch then
				local wp = math.clamp(T.aimPitch(T.Turret, tigerAim), math.rad(-9), math.rad(15))
				T.Turret.Pitch += math.clamp(wp - T.Turret.Pitch, -0.12 * dt, 0.12 * dt)
			end
		end
		T.place()
	end)
	local function shoot(M)
		local mp, dir = M.muzzle()
		-- aim at the hull front / turret face; take the real point where it strikes the armour
		local aimPt = (T.Base * CFrame.new(rng:NextNumber(-1.3, 1.3), rng:NextNumber(1.4, 3.4), -T.Size.Z * 0.2)).Position
		local h = workspace:Raycast(mp, (aimPt - mp).Unit * 400, hitRP)
		local hitP = h and h.Position or aimPt
		local hitN = h and h.Normal or (mp - aimPt).Unit
		local tgt = CFrame.new(hitP)
		S.gunBlast(mp, dir, 1, { Cal = 75, Tank = M, Smoke = 0.3, Dust = false })
		M.Shake = 0.8
		S.sound(SND.G75, mp, 0.55, 1 + rng:NextNumber(-0.05, 0.05))
		SCN.spawn(function()
			S.tracer(mp, tgt.Position, Color3.fromRGB(255, 90, 70), 480, 0.2)
			-- ricochet: sparks, a clang, and the shot goes skyward off the armour
			-- (the mark rides on the tank as it moves: weld it to the part it hit)
			local n = hitN
			local inc = (tgt.Position - mp).Unit
			if not (h and h.Instance) then return end
			S.armourHit(tgt.Position, n, inc, false)
			S.scar(tgt.Position, n, h.Instance)
			T.Shake = math.max(T.Shake, 0.25)
			S.sound("rbxassetid://127274763896736", tgt.Position, 1.0, 0.95 + rng:NextNumber(0, 0.12), false, 400)
			S.sound(SND.Ric[rng:NextInteger(1, #SND.Ric)], tgt.Position, 0.8, 1, false, 400)
			S.sound(SND.Clang, tgt.Position, 0.6, 0.85, false, 400)
			local out = (inc - 2 * inc:Dot(n) * n + Vector3.new(rng:NextNumber(-0.3, 0.3), 0.5, 0)).Unit
			S.tracer(tgt.Position, tgt.Position + out * 120, Color3.fromRGB(255, 120, 90), 400, 0.12)
		end)
	end

	-- SHOT 1: low behind the Shermans, the empty crest under a heavy sky; a rumble growing beyond it
	S.fov(50)
	local g0 = S.groundAt(O.X + 15, O.Z + 15) - O.Y
	local camA = CFrame.lookAt(O + Vector3.new(16, g0 + 2.8, 16), O + Vector3.new(-2, hillH + 3, crestZ))
	S.camCF = camA
	S.focus(40, 40)
	S.unblack(1.0)
	local eng = S.sound(SND.Maybach, O + Vector3.new(0, hillH, crestZ - 30), 0.05, 1.05, true, 600)
	local eng2 = S.sound(SND.SovietHeavy, O + Vector3.new(0, hillH, crestZ - 30), 0.05, 0.62, true, 600)
	SCN.spawn(function() for k = 1, 40 do if eng.Parent then eng.Volume = (0.05 + k * 0.02) * S.vol; eng2.Volume = (0.03 + k * 0.012) * S.vol end; S.wait(0.07) end end)
	-- the Tiger climbs: quick while it's out of sight, then a heavy crawl over the top
	local z = tz
	local climbing = true
	S.every(function(dt)
		if not climbing then return end
		local v = (z < crestZ - 14) and 7 or 3.2
		z = math.min(z + v * dt, crestZ + 16)
		T.place(poseOnGround(z))
		-- (labouring up the slope: revs high and straining, the low rumble under it)
		eng.PlaybackSpeed = 1.08 + T.Base.LookVector.Y * 0.6 + math.sin(os.clock() * 3.1) * 0.02
		eng2.PlaybackSpeed = 0.62 + T.Base.LookVector.Y * 0.3
		if z >= crestZ + 16 then climbing = false; eng.PlaybackSpeed = 0.95; eng2.PlaybackSpeed = 0.58 end
	end)
	S.camMove(camA, CFrame.lookAt(O + Vector3.new(14, g0 + 2.6, 13), O + Vector3.new(-2, hillH + 2, crestZ)), 1.8, "linear")

	-- THROUGH THE BINOCULARS: an observer behind the Shermans. Every move of the view is a handheld one.
	local obsP = Vector3.new(O.X + 9, S.groundAt(O.X + 9, O.Z + 34) + 2.9, O.Z + 34)
	local look = T.Base.Position + Vector3.new(0, 2.5, 0)
	local lookTarget = function() return T.Base.Position + Vector3.new(0, 2.6, 0) end
	local whip = nil             -- { from, to, t, T } while the glasses swing to something new
	local sway = 0
	local stopBino = S.every(function(dt)
		sway += dt
		local want = lookTarget()
		if whip then
			whip.t += dt
			local k = math.clamp(whip.t / whip.T, 0, 1)
			k = k < 0.5 and 4 * k * k * k or 1 - (-2 * k + 2) ^ 3 / 2
			look = whip.from:Lerp(want, k)
			if k >= 1 then whip = nil end
		else
			look = look:Lerp(want, 1 - math.exp(-dt * 6))
		end
		-- (hands: a slow drift, a breathing bob and a faint tremor)
		local hand = CFrame.Angles(math.rad(math.sin(sway * 0.9) * 0.12 + math.sin(sway * 7.3) * 0.03), math.rad(math.sin(sway * 0.7) * 0.15 + math.sin(sway * 6.1) * 0.03), 0)
		S.camCF = CFrame.lookAt(obsP, look) * hand
	end)
	local function swingTo(fn, dur)
		whip = { from = look, t = 0, T = dur }
		lookTarget = fn
	end
	S.fov(6)
	S.focus((T.Base.Position - obsP).Magnitude, 40)
	local unBino = S.binoculars()
	-- (a scrape of the eyecups, a breath)
	S.sound("rbxassetid://9116684830", obsP, 0.12, 1.6, false, 50) -- metal scrape (not SND.Gear, which is now the turret motor)
	while z < crestZ + 4 do S.wait(0.03) end
	S.wait(1.2)

	-- a Sherman fires - the shell rings off the front plate
	local M1 = shermans[2] or shermans[1]
	shoot(M1)
	S.wait(0.35)
	-- the glasses snap down onto the Sherman that fired
	S.fov(11)
	swingTo(function() return M1.Base.Position + Vector3.new(0, 2, 0) end, 0.45)
	S.focus((M1.Base.Position - obsP).Magnitude, 20)
	-- the Tiger's turret swings onto it; the 88 fires
	tigerAim = M1.Base.Position + Vector3.new(0, 2, 0)
	tigerRate = 0.5
	local hb = S.sound("rbxassetid://9043365842", obsP, 0, 0.85, true, 50)
	hb.Volume = 0
	local tries = 0
	while tries < 70 and T.Turret do
		local d = math.abs((T.aimYaw(T.Turret, tigerAim) - T.Turret.Yaw + math.pi) % (2 * math.pi) - math.pi)
		if d < 0.03 and tries > 30 then break end
		tries += 1; S.wait(0.03)
	end
	S.wait(0.6)          -- (the gunner lays on, fine adjustment)
	do
		local mp, dir = T.muzzle()
		S.gunBlast(mp, dir, 1.9, { Cal = 88, Tank = T, Smoke = 0.25, Dust = false })
		S.sound(SND.Tiger88, mp, 1.0, 1, false, 600); S.sound(SND.Tiger88b, mp, 0.6, 0.95, false, 600)
		T.Shake = 1
		S.wait(0.16)
		local vp = M1.Base.Position + Vector3.new(0, 2, 0)
		S.tracer(mp, vp, Color3.fromRGB(120, 255, 130), 900, 0.24)
		M1.Alive = false
		S.brewUp(M1, S.groundAt, rng)
	end
	-- the heartbeat starts, and quickens; the world goes quiet under it
	local function heart(vol, speed, over)
		local v0, s0, t = hb.Volume, hb.PlaybackSpeed, 0
		SCN.spawn(function()
			while t < over and hb.Parent do
				t += RunService.RenderStepped:Wait()
				local k = math.min(1, t / over)
				hb.Volume = (v0 + (vol - v0) * k) * S.vol
				hb.PlaybackSpeed = s0 + (speed - s0) * k
			end
		end)
	end
	hb.Volume = 0; hb:Play()
	heart(0.9, 1.0, 0.8)
	for _, x in { eng, eng2 } do SCN.spawn(function() for k = 1, 10 do if x.Parent then x.Volume *= 0.85 end; S.wait(0.06) end end) end
	S.wait(1.5)
	heart(1.0, 1.25, 0.6)
	-- the glasses whip back up to the Tiger
	S.fov(7)
	swingTo(function() return T.Base.Position + Vector3.new(0, 2.8, 0) end, 0.3)
	S.focus((T.Base.Position - obsP).Magnitude, 30)
	S.wait(0.35)
	-- ... and it is turning its gun onto you
	tigerAim = obsP
	tigerRate = 0.38
	tigerHoldPitch = true
	heart(1.0, 1.75, 2.4)
	local zoomFrom = 7
	local zt = 0
	local stopZoom = S.every(function(dt) zt += dt; S.fov(math.max(4.6, zoomFrom - zt * 0.9)) end)
	tries = 0
	while tries < 120 and T.Turret do
		local d = math.abs((T.aimYaw(T.Turret, obsP) - T.Turret.Yaw + math.pi) % (2 * math.pi) - math.pi)
		if d < 0.02 then break end
		tries += 1; S.wait(0.03)
	end
	-- traverse done: now the long barrel dips, slowly, down onto the glasses
	tigerHoldPitch = false
	S.wait(1.6)
	heart(1.0, 2.1, 0.6)
	-- (the loader still ramming the next round home: a long, long second)
	S.wait(1.4)
	-- it fires: the flash - and nothing
	local mp, dir = T.muzzle()
	S.gunBlast(mp, dir, 1.9, { Cal = 88, Tank = T, Smoke = 0.25, Dust = false })
	stopZoom()
	S.wait(0.06)
	S.black(0)
	for _, d in S.folder:GetDescendants() do if d:IsA("Sound") then d:Stop() end end
	stopBino()
	unBino()
	S.wait(1.4)
end

local IDX = require(SQ.CutsceneIndex)
for _, e in IDX do local mod = SQ:FindFirstChild("Cutscene" .. e[1]); if mod then Scenes[e[1]] = function(S) return require(mod)(S, { A3 = A3, SND = SND, RunService = RunService }) end end end

-- (Nov 2026 rebalance: only Legendary-and-up pulls get a film. The BM-13 is a Rare everywhere now, so its scene
-- is retired - the code above stays for reference, the M7's went the same way)
Scenes.BM13 = nil
CS.Titles = {
	T35 = { "T-35", "The land battleship" },
	Sturmtiger = { "STURMTIGER", "The 38 cm rocket" },
	Tiger = { "TIGER", "Over the hill" },
}
for _, e in IDX do CS.Titles[e[1]] = { e[2], e[3] } end
function CS.List()
	local t = {}
	for id in Scenes do table.insert(t, id) end
	table.sort(t)
	return t
end
function CS.Has(id) return Scenes[id] ~= nil end
-- ---------- hold to skip: [Space] on a keyboard, the bottom face button on a controller (Cross on PlayStation,
-- A on Xbox), or a finger held on the screen. 3 seconds, with a ring that fills, so a stray tap never skips ----------
local HOLD = 3
local function skipper(S, ctx, onSkip)
	local UIS = game:GetService("UserInputService")
	local Input = require(script.Parent:WaitForChild("InputMode"))
	local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
	if not pg then return function() end end
	local fg = ctx.Fade and ctx.Fade:FindFirstAncestorOfClass("ScreenGui")
	local g = Instance.new("ScreenGui"); g.Name = "CutSkip"; g.IgnoreGuiInset = true; g.ResetOnSpawn = false
	g.DisplayOrder = math.max(61, (fg and fg.DisplayOrder or 0) + 6); g.Parent = pg
	-- (labels only, never buttons: a console's selection must never land on it)
	-- (up in the top letterbox bar: the subtitles have the bottom one to themselves - a long line ran under it)
	local box = Instance.new("Frame"); box.BackgroundTransparency = 1; box.AnchorPoint = Vector2.new(1, 0)
	box.Position = UDim2.new(1, -24, 0, 22); box.Size = UDim2.fromOffset(260, 30); box.Parent = g
	local lbl = Instance.new("TextLabel"); lbl.BackgroundTransparency = 1; lbl.Size = UDim2.new(1, -36, 1, 0)
	lbl.Font = Enum.Font.GothamBold; lbl.TextSize = 15; lbl.TextXAlignment = Enum.TextXAlignment.Right
	lbl.TextColor3 = Color3.fromRGB(236, 230, 214); lbl.TextStrokeTransparency = 0.5; lbl.TextTransparency = 0.45; lbl.Parent = box
	-- the ring: a circle outline that fills clockwise while held
	local ring = Instance.new("Frame"); ring.AnchorPoint = Vector2.new(1, 0.5); ring.Position = UDim2.new(1, 0, 0.5, 0)
	ring.Size = UDim2.fromOffset(26, 26); ring.BackgroundTransparency = 1; ring.Parent = box
	Instance.new("UICorner", ring).CornerRadius = UDim.new(1, 0)
	local base = Instance.new("UIStroke"); base.Thickness = 3; base.Color = Color3.fromRGB(236, 230, 214); base.Transparency = 0.75; base.Parent = ring
	-- (the fill is an arc of short segments that light up clockwise from the top)
	local segs = {}
	local N = 36
	for i = 1, N do
		local a = (i - 0.5) / N * math.pi * 2
		local s = Instance.new("Frame"); s.BorderSizePixel = 0; s.BackgroundColor3 = Color3.fromRGB(255, 205, 90)
		s.AnchorPoint = Vector2.new(0.5, 0.5); s.Size = UDim2.fromOffset(3, 3.2)
		s.Position = UDim2.new(0.5, math.sin(a) * 11.5, 0.5, -math.cos(a) * 11.5); s.Rotation = math.deg(a)
		s.Visible = false; s.Parent = ring; segs[i] = s
	end
	local function setFill(k) local n = math.floor(math.clamp(k, 0, 1) * N + 0.5); for i, s in segs do s.Visible = i <= n end end
	local function text()
		local m = Input.Mode()
		if m == "Gamepad" then
			return "Hold " .. (Input.PadBrand() == "PlayStation" and "\u{2715}" or "[A]") .. " to skip"
		elseif m == "Touch" then return "Hold to skip" end
		return "Hold [Space] to skip"
	end
	lbl.Text = text()
	local modeConn = Input.Changed:Connect(function() lbl.Text = text() end)
	local held = {}
	local function isSkipKey(i)
		return i.KeyCode == Enum.KeyCode.Space or i.KeyCode == Enum.KeyCode.ButtonA or i.UserInputType == Enum.UserInputType.Touch
	end
	local c1 = UIS.InputBegan:Connect(function(i) if isSkipKey(i) then held[i] = true end end)
	local c2 = UIS.InputEnded:Connect(function(i) held[i] = nil end)
	local t, done = 0, false
	local c3 = RunService.RenderStepped:Connect(function(dt)
		if done then return end
		-- (InputEnded can be missed if the window loses focus: re-check the key itself)
		for i in held do
			if i.KeyCode == Enum.KeyCode.Space and not UIS:IsKeyDown(Enum.KeyCode.Space) then held[i] = nil end
			if i.UserInputState == Enum.UserInputState.End or i.UserInputState == Enum.UserInputState.Cancel then held[i] = nil end
		end
		if next(held) then t += dt else t = math.max(0, t - dt * 3) end
		setFill(t / HOLD)
		lbl.TextTransparency = next(held) and 0 or 0.45
		if t >= HOLD then done = true; onSkip() end
	end)
	return function() modeConn:Disconnect(); c1:Disconnect(); c2:Disconnect(); c3:Disconnect(); g:Destroy() end
end

local function playFilm(id, ctx)
	local f = Scenes[id]
	if not f then return end
	local S = newScene(ctx)
	S.id = id
	pcall(function() require(script.Parent.CutsceneKit)(S, { A3 = A3, SND = SND, RunService = RunService }, 1) end)
	local ok, err, finished, skipped = true, nil, false, false
	local th = task.spawn(function()
		ok, err = pcall(f, S)
		finished = true
	end)
	local stopSkip = function() end
	if not ctx.NoSkip then
		local okS, fn = pcall(skipper, S, ctx, function() skipped = true end)
		if okS then stopSkip = fn else warn("[LegendaryCutscene] skip: " .. tostring(fn)) end
	end
	while not finished and not skipped do RunService.RenderStepped:Wait() end
	stopSkip()
	if skipped and not finished then
		-- a quick dip to black, then the film is simply over: every scene thread stops at its next wait
		if ctx.Fade then
			ctx.Fade.BackgroundColor3 = Color3.new(0, 0, 0)
			TweenService:Create(ctx.Fade, TweenInfo.new(0.25), { BackgroundTransparency = 0 }):Play()
			task.wait(0.27)
		end
		S.dead = true
		pcall(task.cancel, th)
		ok = true
	end
	if ctx.Fade then ctx.Fade.BackgroundTransparency = 0; ctx.Fade.BackgroundColor3 = Color3.new(0, 0, 0) end
	S.close()
	if not ok then warn("[LegendaryCutscene] " .. id .. ": " .. tostring(err)) end
	return skipped
end
-- the player's InCutscene attribute is on while a film plays (NightVision, MenuClient and GamepadControls stand
-- down for it). Inside a crate opening the crate has set it already and clears it itself.
function CS.Play(id, ctx)
	local plr = game:GetService("Players").LocalPlayer
	local setFlag = plr ~= nil and plr:GetAttribute("InCutscene") ~= true
	if setFlag then plr:SetAttribute("InCutscene", true) end
	SCN.open()
	local ok, res = pcall(playFilm, id, ctx)
	SCN.close()   -- (S.close has done this already; here for a film that failed before its set was built)
	if setFlag then plr:SetAttribute("InCutscene", nil) end
	if not ok then error(res, 0) end
	return res
end
return CS
