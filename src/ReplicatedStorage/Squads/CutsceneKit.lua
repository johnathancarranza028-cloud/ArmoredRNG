--[[
	CutsceneKit — shared set-dressing, crew voices, buildings and gunnery for the legendary cutscenes.
	local K = require(SQ.CutsceneKit)(S, X, seed)     (X = { A3, SND, RunService } from LegendaryCutscenes)
	Foliage is real models from Squads.CutsceneProps (Oak1-6, Shrub1-7, Birch1-6, SnowPine, DeadTree, Pine1-12,
	Fern2-3, Plant2, WheatTile); never balls.
]]
return function(S, X, seed)
	local A3, SND, RunService = X.A3, X.SND, X.RunService
	local O = S.O
	local rng = Random.new(seed or 1)
	local K = { rng = rng, O = O, A3 = A3, SND = SND }
	K.ENG = { Sherman = "rbxassetid://87926551813528", Maybach = "rbxassetid://99983675377388", Soviet = "rbxassetid://5273222273",
		SovietDiesel = "rbxassetid://81463666314251", Truck = "rbxassetid://138131419723341", Petrol = "rbxassetid://9112919271",
		Tracks = "rbxassetid://108098948095554", Skid = "rbxassetid://117138491481209",
		Fire = "rbxassetid://134868242817030", Fire2 = "rbxassetid://1185303834" }

	-- ===================================== every tank =====================================
	local SP_OK, SPROF = pcall(require, script.Parent.SoundProfiles)
	local SOV = { ISU152 = 1, KV2 = 1, KV1Z = 1, SU100Y = 1, SMK = 1, IS2 = 1, T34 = 1, T34_1943 = 1, T3485 = 1, SU76M = 1 }
	function K.engineId(T)
		if SOV[T.Id] then return (T.Id == "SU76M" or T.Id == "SMK") and K.ENG.Soviet or K.ENG.SovietDiesel end
		if SP_OK and SPROF.EngineFor then local ok, id = pcall(SPROF.EngineFor, T.Id); if ok and id then return id end end
		return K.ENG.Maybach
	end
	-- models whose own running gear S.tank gets wrong: what to throw away and which meshes make the track
	K.TRACKFIX = {
		Sturmtiger = { reset = { "11433999169" }, parts = { "11433999169" } },
		T35 = { reset = { "126090973956034", "140436351668651" }, parts = { "126090973956034", "140436351668651" }, topFrac = 0.86 },
		M7 = { reset = {}, parts = { "15942623261", "15942623260", "15942623328", "15942623336" } },
		-- (IS chassis: trace the full track mesh, not the shorter wheel-set mesh, so the track wraps the front
		-- idler and the rear sprocket and runs back over the return rollers)
		IS2 = { reset = {}, wheelHull = true },
		SMK = { reset = { "Left road wheels", "Right road wheels" }, parts = { "tracks1", "tracks2", "tracks3", "tracks4", "tracks5", "tracks6", "tracks7", "tracks8" } },
	}
	-- loose bits of a model that belong to the gun but aren't in its rig: they'd hang in the air when it lays
	K.HIDE = { Jagdtiger = { "13493899474" }, IS2 = { "18574786564" } }
	-- models whose painted surface comes out washed-out pale: tint it back to its real colour
	K.SATINT = { ISU152 = Color3.fromRGB(128, 140, 100) }
	-- how far each gun can really look round: { left, right, depression, elevation } in degrees. Casemate guns
	-- (no turret) only lay through a narrow arc - the whole vehicle turns to aim further; turrets go all the way
	-- round (nil yaw) but every gun has its real elevation limits.
	K.ARC = {
		-- casemates / assault guns / open SPGs
		ISU152 = { 4, 6, 3, 20 }, ISU122 = { 4, 6, 3, 22 }, SU100Y = { 6, 6, 2, 15 }, SU152 = { 6, 6, 5, 18 }, SU85 = { 10, 10, 2, 25 }, SU100 = { 8, 8, 2, 17 },
		SU76M = { 15, 17, 3, 25 }, Jagdtiger = { 10, 10, 7.5, 15 }, Jagdpanther = { 11, 11, 8, 14 }, Ferdinand = { 14, 14, 8, 14 }, Elefant = { 14, 14, 8, 14 },
		StuGG = { 10, 10, 6, 20 }, StuGF = { 10, 10, 6, 20 }, StuG = { 10, 10, 6, 20 }, Hetzer = { 5, 11, 6, 12 }, Sturmtiger = { 10, 10, 0, 85 },
		M7 = { 15, 30, 5, 35 }, M3GMC = { 19, 21, 10, 29 }, Marder = { 21, 21, 5, 22 }, BM13 = { 10, 10, 0, 45 },
		-- turrets: all round, real elevation
		Tiger = { nil, nil, 8, 15 }, TigerII = { nil, nil, 8, 15 }, PantherG = { nil, nil, 8, 18 }, PantherSperber = { nil, nil, 8, 18 }, Panther = { nil, nil, 8, 18 },
		PzIVH = { nil, nil, 8, 20 }, PzIV = { nil, nil, 8, 20 }, PzIIIE = { nil, nil, 10, 20 }, PzIII = { nil, nil, 10, 20 },
		M4A1 = { nil, nil, 10, 25 }, M4S = { nil, nil, 10, 25 }, M4A2 = { nil, nil, 10, 25 }, M4A3E8 = { nil, nil, 10, 25 }, Jumbo = { nil, nil, 10, 25 },
		M26 = { nil, nil, 10, 20 }, T26E4 = { nil, nil, 10, 20 }, M10 = { nil, nil, 10, 19 }, M36 = { nil, nil, 10, 20 }, M18 = { nil, nil, 10, 19 }, M24 = { nil, nil, 10, 15 },
		T34 = { nil, nil, 5, 25 }, T34_1940 = { nil, nil, 5, 25 }, T34_1943 = { nil, nil, 5, 25 }, T3485 = { nil, nil, 5, 22 }, KV1 = { nil, nil, 5, 25 }, KV1Z = { nil, nil, 5, 25 },
		KV2 = { nil, nil, 3, 18 }, IS2 = { nil, nil, 3, 20 }, SMK = { nil, nil, 5, 25 }, T35 = { nil, nil, 5, 25 },
		-- British (War Thunder: Churchill VII / Crocodile -12/+20, Comet -12/+20, Black Prince -10/+20, TOG II -10/+20)
		ChurchillVII = { nil, nil, 12, 20 }, Crocodile = { nil, nil, 12, 20 }, Comet = { nil, nil, 12, 20 }, Cromwell = { nil, nil, 12, 20 },
		Firefly = { nil, nil, 5, 25 }, BlackPrince = { nil, nil, 10, 20 }, TOGII = { nil, nil, 10, 20 },
		KV220 = { nil, nil, 5, 25 }, IS3 = { nil, nil, 3, 19 }, Maus = { nil, nil, 7, 23 }, PantherII = { nil, nil, 8, 18 }, TigerP = { nil, nil, 8, 15 },
		M6A1 = { nil, nil, 10, 30 }, NbFz = { nil, nil, 10, 22 }, T3457 = { nil, nil, 5, 25 },
		T95 = { 10, 10, 5, 19.5 }, Brummbar = { 15, 15, 8, 30 }, StuIG33B = { 3, 3, 6, 25 },
	}
	K.NOFIT = { Pak38 = true, Pak40 = true, ZiS5Truck = true, OpelBlitz = true, Truck = true, BM13 = true, Puma = true, Laffly = true, Flak88 = true, Jeep = true }
	K.tanks = {}
	if not S.__kitTank then
		local raw = S.tank
		S.__kitTank = raw
		S.tank = function(id, cf, ...)
			local T = raw(id, cf, ...)
			if not T then return T end
			T.Id = id
			T.Lim = K.ARC[id]
			table.insert(K.tanks, T)
			if K.SATINT[id] then
				for _, d in T.Model:GetDescendants() do if d:IsA("SurfaceAppearance") then pcall(function() d.Color = K.SATINT[id] end) end end
			end
			if K.HIDE[id] then
				for _, p in T.Model:GetDescendants() do
					if p:IsA("MeshPart") and table.find(K.HIDE[id], p.MeshId:match("%d+$")) then p.Transparency = 1 end
				end
			end
			local fix = K.TRACKFIX[id]
			if K.NOFIT[id] then
			elseif fix then pcall(K.fitTracks, T, fix)
			elseif #T.Chains == 0 then pcall(K.fitTracks, T)
			elseif #T.Chains == 1 then pcall(K.fitTracks, T, { reset = {} }) end
			-- (a sanity check: the two tracks must be mirror images. If one side picked up a mudguard or a bit of
			-- the hull and runs off past the sprocket, redraw both round the running gear instead)
			if not K.NOFIT[id] and #T.Chains == 2 then
				local function ext(ch) local a, b, c = math.huge, -math.huge, -math.huge; for _, q in ch.Poly do a = math.min(a, q.X); b = math.max(b, q.X); c = math.max(c, q.Y) end; return a, b, c end
				local a1, b1, c1 = ext(T.Chains[1]); local a2, b2, c2 = ext(T.Chains[2])
				if math.abs(a1 - a2) > 0.4 or math.abs(b1 - b2) > 0.4 or math.abs(c1 - c2) > 0.3 then pcall(K.fitTracks, T, { reset = {}, wheelHull = true }) end
			end
			-- turrets turn on their rings, not the middle of their boxes
			for _, r in T.Rigs do if r.Kind ~= "Gun" then pcall(K.fixPivot, T, r) end end
			-- (once the set is built: if nothing gave this vehicle an engine, it gets one; a static engine sound the
			-- scene put beside it is taken over and made to idle and rev with the vehicle)
			task.delay(1.5, function()
				if T.__eng or T.Dead or K.NOFIT[id] or not T.Model.Parent or T.Model:GetAttribute("Charred") or not S.folder.Parent then return end
				local ENGS = {}
				for k, v in K.ENG do if k ~= "Tracks" and k ~= "Skid" and k ~= "Fire" and k ~= "Fire2" then ENGS[v] = true end end
				for _, d in S.folder:GetDescendants() do
					if d:IsA("Sound") and ENGS[d.SoundId] and d.Parent and d.Parent:IsA("BasePart") and (d.Parent.Position - T.Base.Position).Magnitude < 12 then
						local owned = false
						for _, o in K.tanks do if o ~= T and o.__eng == d then owned = true end end
						if not owned then pcall(K.engine, T, d.SoundId, T.__drv, nil, d); return end
					end
				end
				pcall(K.engine, T, K.engineId(T), T.__drv, 0.4)
			end)
			return T
		end
	end
	-- recoil / hits rock a hull and it settles again (otherwise it would jitter for the rest of the film)
	S.every(function(dt)
		for _, T in K.tanks do
			if (T.Shake and T.Shake > 0) or T.__kickT then
				T.Shake = math.max(0, (T.Shake or 0) - dt * 1.4)
				if not T.__drv and T.Model.Parent then T.place() end
			end
		end
	end)

	function K.topOrder()
		local fg = S.ctx.Fade and S.ctx.Fade:FindFirstAncestorOfClass("ScreenGui")
		return math.max(60, (fg and fg.DisplayOrder or 0) + 5)
	end
	-- ===================================== the film look =====================================
	-- anamorphic letterbox (subtitles sit in the bottom bar) and a slow hand-held drift on the camera: a camera
	-- operator breathing, never a jitter
	if not S.__cinema then
		S.__cinema = true
		pcall(function()
			local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
			local g = Instance.new("ScreenGui"); g.Name = "Letterbox"; g.IgnoreGuiInset = true; g.ResetOnSpawn = false; g.DisplayOrder = 44
			g.Parent = pg; table.insert(S.extras, g)
			for _, top in { true, false } do
				local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.new(0, 0, 0)
				f.AnchorPoint = Vector2.new(0, top and 0 or 1); f.Position = UDim2.fromScale(0, top and 0 or 1)
				f.Size = UDim2.fromScale(1, 0); f.Parent = g
				game:GetService("TweenService"):Create(f, TweenInfo.new(1.2, Enum.EasingStyle.Sine), { Size = UDim2.fromScale(1, 0.115) }):Play()
			end
		end)
		-- a vignette: the corners and edges of the frame fall gently into shadow
		pcall(function()
			local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
			local g = Instance.new("ScreenGui"); g.Name = "Vignette"; g.IgnoreGuiInset = true; g.ResetOnSpawn = false; g.DisplayOrder = 43
			g.Parent = pg; table.insert(S.extras, g)
			for _, side in { { 0, 0, 0.22, 1, 0 }, { 0.78, 0, 0.22, 1, 180 }, { 0, 0, 1, 0.3, 90 }, { 0, 0.7, 1, 0.3, 270 } } do
				local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.new(0, 0, 0)
				f.Position = UDim2.fromScale(side[1], side[2]); f.Size = UDim2.fromScale(side[3], side[4]); f.Parent = g
				local gr = Instance.new("UIGradient"); gr.Rotation = side[5]
				gr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.5, 0.88), NumberSequenceKeypoint.new(1, 1) }); gr.Parent = f
			end
		end)
		-- real clouds drifting over the set
		pcall(function()
			local T = workspace.Terrain
			local cl = T:FindFirstChildOfClass("Clouds")
			local made = false
			if not cl then cl = Instance.new("Clouds"); made = true end
			local keep = { Cover = cl.Cover, Density = cl.Density, Color = cl.Color, Enabled = cl.Enabled }
			cl.Cover = 0.62; cl.Density = 0.6; cl.Color = Color3.fromRGB(236, 236, 236); cl.Enabled = true; cl.Parent = T
			S.clouds = cl
			local f = Instance.new("Folder"); f.Name = "CloudKeeper"; f.Parent = S.folder; table.insert(S.extras, f)
			f.Destroying:Connect(function() if made then cl:Destroy() else for k3, v in keep do cl[k3] = v end end end)
		end)
		-- ===== shells on armour =====
		local TS = game:GetService("TweenService")
		-- ===== the score and the sound bed =====
		-- each film has its own piece of music under it (low, so the guns still hit hard), and a bed of the war
		-- going on somewhere beyond the frame. Both fade in with the picture and out with the cut to black.
		pcall(function()
			local SCORE = {
				TigerII = { 1840897746, 0.3 }, ISU152 = { 1840900109, 0.32 }, KV2 = { 1837240654, 0.3 }, Jagdtiger = { 1848159364, 0.34 },
				M7 = { 1836080007, 0.3 }, Jumbo = { 1848107874, 0.32 }, Jagdpanther = { 1835248722, 0.34 }, Ferdinand = { 1840639149, 0.32 },
				SMK = { 1837020589, 0.34 }, KV1Z = { 1835239005, 0.34 }, SU100Y = { 1836104037, 0.32 }, PantherSperber = { 1845531314, 0.4 },
				M26 = { 9045942872, 0.3 }, T26E4 = { 1836079383, 0.3 }, IS2 = { 1838626086, 0.3 }, BM13 = { 1848179903, 0.3 },
				T35 = { 1846428560, 0.32 }, Sturmtiger = { 1840897677, 0.3 }, Tiger = { 1848107900, 0.32 },
			}
			local QUIET = { PantherSperber = true, Jagdtiger = true, SU100Y = true }
			local function bed(id, vol, name, fade)
				local s = Instance.new("Sound"); s.Name = name; s.SoundId = "rbxassetid://" .. id; s.Looped = true; s.Volume = 0
				s.Parent = S.folder; s:Play(); s:SetAttribute("V0", vol * S.vol)
				TS:Create(s, TweenInfo.new(fade or 3, Enum.EasingStyle.Sine), { Volume = vol * S.vol }):Play()
				return s
			end
			local sc = S.id and SCORE[S.id]
			if sc then S.score = bed(sc[1], sc[2], "Score", 4) end
			S.warBed = bed(9112892993, QUIET[S.id] and 0.05 or 0.11, "WarBed", 3)
			-- (music and bed go down with the picture)
			local baseBlack = S.black
			S.black = function(t, ...)
				for _, s in { S.score, S.warBed } do if s and s.Parent then TS:Create(s, TweenInfo.new(math.max(0.3, (t or 1) * 1.3)), { Volume = 0 }):Play() end end
				return baseBlack(t, ...)
			end
		end)
		-- the score swells (k > 1) or drops away under a moment (k < 1) and comes back
		function S.scoreTo(k, t)
			local s = S.score
			if not (s and s.Parent) then return end
			if not s:GetAttribute("V0") then s:SetAttribute("V0", s.Volume) end
			TS:Create(s, TweenInfo.new(t or 1.5, Enum.EasingStyle.Sine), { Volume = s:GetAttribute("V0") * k }):Play()
		end
		local TF, TSM, TSP = "rbxasset://textures/particles/fire_main.dds", "rbxasset://textures/particles/smoke_main.dds", "rbxasset://textures/particles/sparkles_main.dds"
		local NS = S.NS
		-- a light that blooms and dies away
		local function burstLight(pos, col, range, bright, life)
			local lp = S.P("HitLight", Vector3.one * 0.1, CFrame.new(pos)); lp.Transparency = 1
			local l = Instance.new("PointLight"); l.Color = col; l.Range = range; l.Brightness = bright; l.Shadows = true; l.Parent = lp
			TS:Create(l, TweenInfo.new(life / math.max(0.25, S.speed()), Enum.EasingStyle.Quad), { Brightness = 0, Range = range * 0.5 }):Play()
			game:GetService("Debris"):AddItem(lp, life + 0.5)
		end
		-- blobs of molten steel thrown off: they fly, fall, bounce, glow white-orange and cool to dark
		local function slag(pos, dir, n, speed)
			for _ = 1, math.floor(n * 1.6) do
				local sz = rng:NextNumber(0.025, 0.05)
				local c = S.P("Slag", Vector3.new(sz, sz, sz * 5), CFrame.new(pos), Color3.fromRGB(255, 220, 150), Enum.Material.Neon)
				c.CastShadow = false
				local v = (dir + Vector3.new(rng:NextNumber(-0.7, 0.7), rng:NextNumber(-0.2, 0.8), rng:NextNumber(-0.7, 0.7))).Unit * (speed or 18) * rng:NextNumber(0.4, 1)
				local p, t, life = pos, 0, rng:NextNumber(1.2, 2.2)
				local stop
				stop = S.every(function(dt)
					t += dt
					if not c.Parent or t > life + 4 then stop(); if c.Parent then c:Destroy() end; return end
					v += Vector3.new(0, -50 * dt, 0); v *= (1 - dt * 0.6)
					p += v * dt
					local gy = S.groundAt and S.groundAt(p.X, p.Z) or O.Y
					if p.Y < gy + sz / 2 then p = Vector3.new(p.X, gy + sz / 2, p.Z); v = Vector3.new(v.X * 0.4, -v.Y * 0.3, v.Z * 0.4) end
					local sp = v.Magnitude
					c.Size = Vector3.new(sz, sz, sz * math.clamp(sp * 0.25, 1, 6))
					c.CFrame = sp > 0.5 and CFrame.lookAt(p, p + v) or CFrame.new(p)
					local k2 = math.min(1, t / life)
					c.Color = Color3.fromRGB(255, 220, 150):Lerp(Color3.fromRGB(255, 90, 20), math.min(1, k2 * 2)):Lerp(Color3.fromRGB(40, 34, 30), math.max(0, k2 * 2 - 1))
					if k2 >= 1 then c:Destroy(); stop(); return end
				end)
			end
		end
		-- a flat ring of paint, rust and grit blasted outward along the face of the plate
		local function plateRing(pos, n, k, col)
			local e, a = S.emitter(CFrame.lookAt(pos + n * 0.15, pos + n * 2), {
				Texture = TSM, Color = ColorSequence.new(col or Color3.fromRGB(170, 160, 140)),
				Size = NS(0, 0.3 * k, 1, 1.6 * k), Transparency = NS(0, 0.1, 0.6, 0.6, 1, 1),
				Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(9 * k, 15 * k), SpreadAngle = Vector2.new(84, 84),
				EmissionDirection = Enum.NormalId.Front, Drag = 5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), LightInfluence = 1,
			}, math.floor(18 * k))
		end
		-- a white-hot star at the instant of contact
		local function star(pos, n, k)
			S.emitter(CFrame.new(pos + n * 0.25), {
				Texture = TSP, Color = ColorSequence.new(Color3.fromRGB(255, 255, 240), Color3.fromRGB(255, 200, 120)), LightEmission = 1, LightInfluence = 0, Brightness = 2,
				Size = NS(0, 1.5 * k, 1, 0.2 * k), Lifetime = NumberRange.new(0.04, 0.07), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360), ZOffset = 1,
			}, 2)
		end
		-- a NON-PENETRATING hit: everything the old effect did, plus the star, the ring off the plate, molten slag,
		-- a bloom of light, and a hot wisp curling off the strike for a few seconds
		local baseHit = S.armourHit
		S.armourHit = function(pos, n, inc, big, ...)
			baseHit(pos, n, inc, big, ...)
			local k = big and 1.3 or 1
			local out = (inc - 2 * inc:Dot(n) * n); out = out.Magnitude > 0.01 and out.Unit or n
			star(pos, n, k)
			plateRing(pos, n, k)
			slag(pos + n * 0.1, (out + n).Unit, math.floor(7 * k), 22)
			burstLight(pos + n * 0.6, Color3.fromRGB(255, 186, 110), 16 * k, 7, 0.6)
			local w = S.smoke(pos + n * 0.1, 0, 0.35 * k, Color3.fromRGB(120, 114, 106), 1.2, 2.2, (n + Vector3.new(0, 0.8, 0)).Unit, 20)
			w.Rate = 7; w.Enabled = true; task.delay(2.5, function() if w.Parent then w.Enabled = false end end)
			local camD = (S.camCF.Position - pos).Magnitude
			if camD < 40 then S.shake = math.max(S.shake, 0.35 * k * (1 - camD / 40)) end
		end
		-- the scar left behind: a dished gouge with a raised lip of torn steel, bare metal round it, paint burned off
		-- in a wider ring, glowing orange (and lighting the plate) as it cools
		-- the armour's own tone where a mark goes (textured meshes don't show their .Color)
		local function armourTone(part)
			if not part then return Color3.fromRGB(76, 78, 66) end
			local textured = part:FindFirstChildOfClass("SurfaceAppearance") or (part:IsA("MeshPart") and part.TextureID ~= "")
			return textured and Color3.fromRGB(78, 80, 68):Lerp(part.Color, 0.2) or part.Color
		end
		-- marks ride on the part they're on
		local function stick(made, part)
			if not part then return end
			local rels = {}
			for _, m in made do rels[m] = part.CFrame:ToObjectSpace(m.CFrame) end
			S.every(function() if part.Parent then for m, rr in rels do if m.Parent then m.CFrame = part.CFrame * rr end end end end)
		end
		-- a frame flat on the plate: X along the normal, Y "up the plate", Z across it
		local function plateCF(pos, n, lift)
			local up = Vector3.yAxis - n * n.Y
			if up.Magnitude < 0.1 then up = Vector3.zAxis - n * n.Z end
			up = up.Unit
			return CFrame.fromMatrix(pos + n * (lift or 0.012), n, up)
		end
		local function disc(made, cf, w, h, col, mat, tr)
			local p = S.P("Mark", Vector3.new(0.012, w, h), cf, col, mat or Enum.Material.Metal, Enum.PartType.Cylinder)
			p.CastShadow = false; p.Transparency = tr or 0; table.insert(made, p); return p
		end
		-- scratches: bright bare steel streaks raked across the plate along the ricochet
		local scratchTone
		local function scratches(made, base, along, r, n)
			for i = 1, n do
				local ang = math.atan2(along.Y, along.Z) + rng:NextNumber(-0.35, 0.35)
				local len = r * rng:NextNumber(0.7, 1.5)
				local off = rng:NextNumber(-r * 0.3, r * 0.3)
				local p = S.P("Scratch", Vector3.new(0.008, 0.012, len), base * CFrame.Angles(ang, 0, 0) * CFrame.new(0.004, off, -len * 0.5 - r * 0.2),
					(scratchTone or Color3.fromRGB(120, 116, 108)), Enum.Material.Metal)
				p.CastShadow = false; p.Reflectance = 0.1; p.Transparency = rng:NextNumber(0.3, 0.55); table.insert(made, p)
			end
		end
		-- a DENT where a round glanced off: a shallow dish (shaded below, lit on its upper lip), bright scraped
		-- steel in the middle that glows orange and cools, scratches raked out along the line the round left
		-- (no marks on track links: they run round the track and would carry the mark off into thin air)
		-- (nor on road wheels and rollers: they spin, and the mark would orbit round with them)
		local function markable(part)
			if not part then return true end
			if part.Name == "Link" or part.Name:lower():find("track") then return false end
			for _, T in K.tanks do
				if T.Wheels and part:IsDescendantOf(T.Model) then
					for _, w in T.Wheels do if w[1] == part or w.Part == part then return false end end
				end
			end
			return true
		end
		S.scar = function(pos, n, part, inc)
			if not markable(part) then return end
			local base = plateCF(pos, n)
			local tone = armourTone(part)
			local made = {}
			local r = rng:NextNumber(0.2, 0.28)
			disc(made, base * CFrame.new(0, -r * 0.12, 0), r * 2.0, r * 1.7, tone:Lerp(Color3.new(0, 0, 0), 0.16), Enum.Material.Metal, 0.45)   -- the dish in shadow
			disc(made, base * CFrame.new(0.002, r * 0.42, 0), r * 1.5, r * 0.5, tone:Lerp(Color3.new(1, 1, 1), 0.16), Enum.Material.Metal, 0.55) -- its lit upper lip
			local bare = disc(made, base * CFrame.new(0.004, 0, 0), r * 0.7, r * 0.55, tone:Lerp(Color3.fromRGB(128, 124, 116), 0.6), Enum.Material.Metal, 0.1); bare.Reflectance = 0.15
			local glow = disc(made, base * CFrame.new(0.006, 0, 0), r * 0.55, r * 0.45, Color3.fromRGB(255, 190, 110), Enum.Material.Neon, 0)
			local gl = Instance.new("PointLight"); gl.Color = Color3.fromRGB(255, 140, 60); gl.Range = 2.5; gl.Brightness = 2; gl.Parent = glow
			TS:Create(glow, TweenInfo.new(2.2, Enum.EasingStyle.Quad), { Color = Color3.fromRGB(120, 60, 40), Transparency = 1 }):Play()
			TS:Create(gl, TweenInfo.new(2.2, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
			local along = Vector3.new(0, 1, 0)
			if inc then
				local out = inc - 2 * inc:Dot(n) * n
				local l = base:VectorToObjectSpace(out)
				if Vector2.new(l.Y, l.Z).Magnitude > 0.05 then along = Vector3.new(0, l.Y, l.Z).Unit end
			end
			scratchTone = tone:Lerp(Color3.fromRGB(150, 146, 138), 0.5)
			scratches(made, base, along, r, rng:NextInteger(2, 4))
			stick(made, part)
		end
		K.dent = function(pos, n, part, inc) S.scar(pos, n, part, inc) end
		-- a MACHINE-GUN round on armour: no dent, no fireball - a pinprick of white-hot light, a few tiny sparks
		-- spraying off the plate, now and then a bullet whining away as a short ricochet streak
		local mgCount = 0
		S.mgHit = function(model, from, aim, ground)
			local h = model and S.strike(model, from, aim)
			if not h then
				-- (a miss: it carries on into the ground beyond and kicks up a little spurt)
				if ground then
					local d = (aim - from).Unit
					local gy = (S.groundAt and S.groundAt(aim.X, aim.Z)) or O.Y
					local t = d.Y < -0.02 and math.clamp((gy - aim.Y) / d.Y, 0, 60) or 20
					local g = aim + d * t; g = Vector3.new(g.X, gy + 0.1, g.Z)
					S.smoke(g, 3, 0.35, ground, 4, 0.8, Vector3.yAxis, 25)
				end
				return
			end
			local p, n = h.Position, h.Normal
			local inc = (p - from).Unit
			local out = (inc - 2 * inc:Dot(n) * n); out = out.Magnitude > 0.01 and out.Unit or n
			S.emitter(CFrame.lookAt(p + n * 0.05, p + n * 0.05 + (out + n).Unit), {
				Texture = TF, Color = ColorSequence.new(Color3.fromRGB(255, 244, 210), Color3.fromRGB(255, 150, 60)), LightEmission = 1, LightInfluence = 0, Brightness = 2,
				Size = NS(0, 0.045, 1, 0.01), Squash = NS(0, 2.5, 1, 1.5), Orientation = Enum.ParticleOrientation.VelocityParallel,
				Lifetime = NumberRange.new(0.08, 0.22), Speed = NumberRange.new(8, 22), SpreadAngle = Vector2.new(50, 50),
				EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -40, 0), Drag = 2,
			}, rng:NextInteger(3, 7))
			S.emitter(CFrame.new(p + n * 0.06), {
				Texture = TSP, Color = ColorSequence.new(Color3.fromRGB(255, 250, 230)), LightEmission = 1, LightInfluence = 0, Brightness = 2,
				Size = NS(0, 0.35, 1, 0.05), Lifetime = NumberRange.new(0.03, 0.05), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360),
			}, 1)
			mgCount += 1
			if mgCount % 3 == 0 then S.sound(SND.Ric[rng:NextInteger(1, #SND.Ric)], p, 0.22, rng:NextNumber(1.2, 1.5), false, 60) end
			-- (every so often one glances off and goes whining away)
			if rng:NextNumber() < 0.22 then
				local r = (out + Vector3.new(rng:NextNumber(-0.3, 0.3), rng:NextNumber(0.1, 0.6), rng:NextNumber(-0.3, 0.3))).Unit
				task.spawn(S.tracer, p, p + r * rng:NextNumber(25, 60), Color3.fromRGB(255, 190, 120), 500, 0.05)
			end
			return h
		end
		-- a HOLE where a round went in: a dark core, a ragged edge of steel petals bent in, a heat-tinted ring of
		-- blued and straw-coloured steel round it (no black outline), spall gouges, glowing at first
		function K.hole(pos, n, part, hot)
			if not markable(part) then return {} end
			local base = plateCF(pos, n)
			local tone = armourTone(part)
			local made = {}
			local r = rng:NextNumber(0.16, 0.22)
			disc(made, base, r * 4.2, r * 3.8, Color3.fromRGB(118, 104, 120), Enum.Material.Metal, 0.75)       -- temper blue
			disc(made, base * CFrame.new(0.002, 0, 0), r * 3.0, r * 2.8, Color3.fromRGB(150, 128, 92), Enum.Material.Metal, 0.6)   -- straw
			disc(made, base * CFrame.new(0.004, 0, 0), r * 2.0, r * 1.9, tone:Lerp(Color3.fromRGB(120, 116, 108), 0.35), Enum.Material.Metal, 0.2)
			disc(made, base * CFrame.new(0.008, 0, 0), r * 1.3, r * 1.25, Color3.fromRGB(10, 8, 8), Enum.Material.SmoothPlastic, 0)  -- the hole
			for i = 1, 9 do
				local a = i / 9 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
				local pet = S.P("Petal", Vector3.new(0.025, r * rng:NextNumber(0.35, 0.6), r * rng:NextNumber(0.25, 0.4)),
					base * CFrame.Angles(a, 0, 0) * CFrame.new(-0.01, r * 0.62, 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(25, 55))),
					tone:Lerp(Color3.fromRGB(120, 116, 108), rng:NextNumber(0.2, 0.45)), Enum.Material.Metal, Enum.PartType.Block)
				pet.CastShadow = false; table.insert(made, pet)
			end
			for i = 1, 5 do
				local a = rng:NextNumber(0, math.pi * 2)
				local len = r * rng:NextNumber(0.8, 1.6)
				local g = S.P("Spall", Vector3.new(0.008, 0.02, len * 0.6), base * CFrame.Angles(a, 0, 0) * CFrame.new(0.006, 0, -(r * 0.9 + len * 0.3)), tone:Lerp(Color3.fromRGB(140, 136, 128), 0.45), Enum.Material.Metal)
				g.CastShadow = false; g.Transparency = 0.4; table.insert(made, g)
			end
			if hot then
				local ring = disc(made, base * CFrame.new(0.01, 0, 0), r * 1.6, r * 1.55, Color3.fromRGB(255, 180, 90), Enum.Material.Neon, 0.1)
				local rl = Instance.new("PointLight"); rl.Color = Color3.fromRGB(255, 130, 50); rl.Range = 4; rl.Brightness = 2.5; rl.Parent = ring
				TS:Create(ring, TweenInfo.new(3, Enum.EasingStyle.Quad), { Color = Color3.fromRGB(110, 40, 20), Transparency = 1 }):Play()
				TS:Create(rl, TweenInfo.new(3, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
			end
			stick(made, part)
			return made
		end
		-- marks on a wreck: dents and holes on the sides that face the camera's way
		function K.wreckMarks(T, nDent, nHole, from)
			if not (T and T.Model and T.Model.Parent) then return end
			from = from or S.camCF.Position
			local c = T.Base.Position + Vector3.new(0, T.Size.Y * 0.4, 0)
			for i = 1, (nDent or 2) + (nHole or 1) do
				local side = ((from - c) * Vector3.new(1, 0, 1)).Unit
				if side ~= side then side = T.Base.RightVector end
				local aim = c + T.Base.RightVector * rng:NextNumber(-T.Size.X * 0.3, T.Size.X * 0.3) + T.Base.LookVector * rng:NextNumber(-T.Size.Z * 0.35, T.Size.Z * 0.35) + Vector3.new(0, rng:NextNumber(-T.Size.Y * 0.25, T.Size.Y * 0.2), 0)
				local o = aim + side * 30 + Vector3.new(0, rng:NextNumber(0, 6), 0)
				local h = S.strike(T.Model, o, aim)
				if h then
					if i <= (nHole or 1) then K.hole(h.Position, h.Normal, h.Instance, false) else S.scar(h.Position, h.Normal, h.Instance, (aim - o).Unit) end
				end
			end
		end
		-- a PENETRATING hit, just before a tank brews up: the round punches a glowing hole, molten metal splashes back
		-- out of it, spall and fire blast inside, then black smoke and flame pour out of the hole
		local lastShots = {}
		local baseTracer = S.tracer
		S.tracer = function(a, b, ...)
			table.insert(lastShots, { a = a, b = b, t = os.clock() })
			if #lastShots > 12 then table.remove(lastShots, 1) end
			return baseTracer(a, b, ...)
		end
		S.penetrate = function(...) return K.penetrate(...) end
		function K.penetrate(T, from)
			if not (T and T.Model and T.Model.Parent) then return end
			local c = T.Base.Position + Vector3.new(0, T.Size.Y * 0.45, 0)
			if not from then
				for i = #lastShots, 1, -1 do
					local sh = lastShots[i]
					if os.clock() - sh.t < 6 and (sh.b - c).Magnitude < T.Size.Magnitude then from = sh.a; break end
				end
			end
			from = from or S.camCF.Position
			local h = S.strike(T.Model, from, c)
			local pos = h and h.Position or c
			local n = h and h.Normal or (from - c).Unit
			local inc = (c - from).Unit
			local part = h and h.Instance
			star(pos, n, 1.6)
			S.flash(pos + n * 0.3, 4, Color3.fromRGB(255, 226, 170), 0.12)
			burstLight(pos + n * 0.8, Color3.fromRGB(255, 170, 90), 28, 10, 0.9)
			-- molten steel splashing back out of the entry
			S.emitter(CFrame.lookAt(pos, pos + n), {
				Texture = TF, Color = ColorSequence.new(Color3.fromRGB(255, 250, 220), Color3.fromRGB(255, 110, 30)), LightEmission = 1, LightInfluence = 0, Brightness = 3,
				Orientation = Enum.ParticleOrientation.VelocityParallel, Size = NS(0, 0.12, 1, 0.02), Squash = NS(0, 3, 1, 2),
				Lifetime = NumberRange.new(0.3, 0.7), Speed = NumberRange.new(20, 50), SpreadAngle = Vector2.new(45, 45), EmissionDirection = Enum.NormalId.Front,
				Acceleration = Vector3.new(0, -55, 0), Drag = 1.2,
			}, 60)
			slag(pos + n * 0.1, n, 12, 26)
			plateRing(pos, n, 1.5, Color3.fromRGB(110, 100, 90))
			-- the hole, and flame and smoke licking out of it
			local made = K.hole(pos, n, part, true)
			local fireE = S.fire(pos + n * 0.2, 0, 0.6, 3, 0.5, (n + Vector3.new(0, 0.6, 0)).Unit, 25); fireE.Rate = 18; fireE.Enabled = true
			local smokeE = S.smoke(pos + n * 0.2, 0, 0.8, Color3.fromRGB(28, 26, 24), 2.5, 4, (n + Vector3.new(0, 1, 0)).Unit, 18); smokeE.Rate = 10; smokeE.Enabled = true
			stick({ fireE.Parent, smokeE.Parent }, markable(part) and part or nil)
			S.sound(SND.HeavyHit, pos, 1, 0.75, false, 300)
			S.sound(SND.Clang, pos, 0.8, 0.6, false, 300)
			local camD = (S.camCF.Position - pos).Magnitude
			if camD < 60 then S.shake = math.max(S.shake, 0.8 * (1 - camD / 60)) end
		end
		-- ===== how a tank dies =====
		-- "brew": the old brew-up (blast, turret thrown, burning). "ammo": the ammunition goes - a huge fireball,
		-- the turret thrown sky-high, secondary blasts, rounds streaking out, cooking off for a long time after.
		-- "torch": the turret stays on; a roaring blowtorch of flame jets straight up out of the hatches (and the
		-- gun) for seconds, pulsing as the charges burn. Every one: the hole where it went in, the hull scorched
		-- black over a couple of seconds, more hits showing on it, fire and smoke for the rest of the film.
		local baseBrew = S.brewUp
		local function scorch(T)
			-- the fire spreads: from the hatches outward over the hull, each plate first blistering and going dark
			-- with its paint still on, then a moment later burned off to soot-black steel - not all at once
			K.charSpread(T.Model, T.Base.Position + Vector3.new(0, T.Size.Y, 0), 5.5)
		end
		local function topOf(T, rig)
			local y, best = -math.huge, nil
			local parts = rig and rig.Parts or {}
			for _, e in parts do if e[1].Transparency < 1 then local t = e[1].Position.Y + e[1].Size.Y * 0.35; if t > y then y = t; best = e[1].Position end end end
			return best and Vector3.new(best.X, y, best.Z) or (T.Base.Position + Vector3.new(0, T.Size.Y, 0))
		end
		local function longFire(T, at, size)
			local f = S.fire(at, 0, size, size * 2.5, 0.8, Vector3.yAxis, 25); f.Rate = 26; f.Enabled = true
			local fk = f.Parent:Clone(); f.Parent:Destroy(); fk.Parent = S.folder; local fe = fk:FindFirstChildOfClass("ParticleEmitter"); fe.Enabled = true
			local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 140, 60); l.Range = size * 10; l.Brightness = 2; l.Shadows = true; l.Parent = fk
			S.every(function() if l.Parent then l.Brightness = 1.6 + math.noise(os.clock() * 5, at.X) * 1.2 end end)
			K.column(at + Vector3.new(0, size * 2, 0), size * 1.8, true)
			return fk
		end
		local function cookOff(T, at, dur)
			local t0 = os.clock()
			local nextT = t0 + 0.4
			S.every(function()
				if os.clock() > t0 + dur or not T.Model.Parent then return end
				if os.clock() < nextT then return end
				nextT = os.clock() + rng:NextNumber(0.15, 0.9) / math.max(0.25, S.speed())
				local q = at + Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0, 0.6), rng:NextNumber(-1, 1))
				S.flash(q, rng:NextNumber(3, 6), Color3.fromRGB(255, 210, 140), 0.08)
				S.sparks(q, (Vector3.yAxis + Vector3.new(rng:NextNumber(-0.6, 0.6), 0, rng:NextNumber(-0.6, 0.6))).Unit, 20, 34)
				local burst = S.fire(q, 8, 1.2, 14, 0.35, Vector3.yAxis, 40)
				if rng:NextNumber() < 0.35 then
					-- a round cooking off and flying out
					local d = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.3, 1.2), rng:NextNumber(-1, 1)).Unit
					task.spawn(S.tracer, q, q + d * rng:NextNumber(30, 80), Color3.fromRGB(255, 180, 100), 160, 0.25)
				end
				S.sound(rng:NextNumber() < 0.5 and SND.Expl or SND.Clang, q, rng:NextNumber(0.35, 0.7), rng:NextNumber(1.1, 1.5), false, 200)
			end)
		end
		function K.death(T, kind)
			if not (T and T.Model and T.Model.Parent) then return end
			if T.__died then return end
			T.__died = true
			T.Dead = true
			pcall(S.penetrate, T)
			kind = kind or T.Death
			if not kind then
				local r = rng:NextNumber()
				kind = (not T.Turret and "torch") or (r < 0.4 and "ammo") or (r < 0.72 and "torch") or "brew"
			end
			local ring = T.Turret and (T.Base * CFrame.new(0, T.Lift, 0) * T.Turret.Pivot).Position or (T.Base.Position + Vector3.new(0, T.Size.Y * 0.6, 0))
			local hatch = topOf(T, T.Turret)
			if kind == "ammo" then
				baseBrew(T)
				S.bigBlast(ring + Vector3.new(0, 1, 0), 2.4, Color3.fromRGB(90, 80, 66))
				S.flash(ring + Vector3.new(0, 4, 0), 34, Color3.fromRGB(255, 210, 150), 0.4)
				S.sound(SND.Boom, ring, 1, 0.6, false, 1500); S.sound(SND.Tail, ring, 1, 0.7, false, 2000)
				S.shake = math.max(S.shake, 2)
				-- secondaries ripping through it, rounds flung out in every direction
				for i = 1, 5 do
					task.delay(0.15 + i * rng:NextNumber(0.12, 0.3), function()
						local q = ring + Vector3.new(rng:NextNumber(-1.5, 1.5), rng:NextNumber(0, 2), rng:NextNumber(-2, 2))
						S.flash(q, 10, Color3.fromRGB(255, 200, 130), 0.15)
						S.fire(q, 20, 2.5, 26, 0.5, Vector3.yAxis, 60)
						S.sound(SND.Expl, q, 0.8, rng:NextNumber(0.9, 1.2), false, 600)
						for _ = 1, 4 do
							local d = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.2, 1.4), rng:NextNumber(-1, 1)).Unit
							task.spawn(S.tracer, q, q + d * rng:NextNumber(40, 110), Color3.fromRGB(255, 190, 110), 200, 0.3)
						end
					end)
				end
				cookOff(T, ring, 14)
			elseif kind == "torch" then
				-- the blowtorch: a roaring column of flame jetting out of the hatches
				S.flash(hatch + Vector3.new(0, 2, 0), 10, Color3.fromRGB(255, 210, 140), 0.25)
				S.sound(SND.Expl, hatch, 0.9, 0.8, false, 600)
				S.sound(K.ENG.Fire2 or K.ENG.Fire, hatch, 1.2, 0.7, false, 400)
				local roar = S.sound(K.ENG.Fire, hatch, 1.3, 0.8, true, 300)
				local jets = {}
				local function jet(at, dir, k2)
					local e = S.emitter(CFrame.lookAt(at, at + dir), {
						Texture = TF, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 236, 190)), ColorSequenceKeypoint.new(0.1, Color3.fromRGB(255, 176, 70)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(235, 90, 20)), ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 24, 10)) }),
						Size = NS(0, 0.9 * k2, 0.35, 2.3 * k2, 1, 3.8 * k2), Transparency = NS(0, 0.05, 0.6, 0.3, 1, 1),
						Lifetime = NumberRange.new(0.5, 0.8), Speed = NumberRange.new(38 * k2, 60 * k2), SpreadAngle = Vector2.new(5, 5),
						EmissionDirection = Enum.NormalId.Front, Drag = 1.2, LightEmission = 0.7, LightInfluence = 0, Brightness = 2,
						Rate = 160, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-150, 150), Acceleration = Vector3.new(0, 10, 0),
					})
					e.Enabled = true
					local core = S.emitter(CFrame.lookAt(at, at + dir), {
						Texture = TSP, Color = ColorSequence.new(Color3.fromRGB(255, 220, 150)), Size = NS(0, 0.4 * k2, 1, 0.1),
						Lifetime = NumberRange.new(0.2, 0.3), Speed = NumberRange.new(30 * k2, 46 * k2), SpreadAngle = Vector2.new(3, 3),
						EmissionDirection = Enum.NormalId.Front, LightEmission = 1, LightInfluence = 0, Brightness = 4, Rate = 80,
					})
					core.Enabled = true
					table.insert(jets, { e, core, k2 })
				end
				jet(hatch, Vector3.yAxis, 1)
				local tsm = S.smoke(hatch + Vector3.new(0, 9, 0), 0, 3.4, Color3.fromRGB(22, 20, 18), 6, 7, Vector3.new(0.1, 1, 0), 15); tsm.Rate = 14; tsm.Enabled = true
				if T.Turret then
					local mp, md = T.muzzle(T.Turret)
					if mp then jet(mp, md, 0.45) end
				end
				local light = S.P("TorchLight", Vector3.one * 0.1, CFrame.new(hatch + Vector3.new(0, 6, 0))); light.Transparency = 1
				local tl = Instance.new("PointLight"); tl.Color = Color3.fromRGB(255, 170, 80); tl.Range = 60; tl.Brightness = 8; tl.Shadows = true; tl.Parent = light
				local t0 = os.clock()
				S.every(function()
					local t = (os.clock() - t0) * S.speed()
					local pulse = 0.75 + 0.25 * math.noise(t * 6, 3)
					local fade = t < 6 and 1 or math.max(0.12, 1 - (t - 6) / 4)
					for _, j in jets do
						j[1].Rate = 160 * pulse * fade; j[2].Rate = (t < 3.5) and 80 * pulse or 0
						local lo = 38 * j[3] * fade; j[1].Speed = NumberRange.new(lo, math.max(lo + 0.1, 60 * j[3] * pulse * fade))
					end
					tl.Brightness = 8 * pulse * fade
					if roar.Parent then roar.Volume = 1.3 * fade * S.vol end
				end)
				S.shake = math.max(S.shake, 1)
				cookOff(T, hatch - Vector3.new(0, 0.5, 0), 10)
				task.delay(6, function() if T.Model.Parent then longFire(T, hatch, 1.6) end end)
			else
				baseBrew(T)
				cookOff(T, ring, 6)
			end
			-- the hull burns black, and more hits show on it
			scorch(T)
			-- (and it goes on burning inside: flames licking out of the turret ring / open hatches for the rest of
			-- the film, an orange glow flickering on the hull and the ground round it - at night it is the light)
			if kind ~= "torch" then
				task.delay(2.5, function()
					if not (T.Model.Parent and S.folder.Parent) then return end
					longFire(T, ring + Vector3.new(0, 0.3, 0), 1.3)
				end)
			end
			task.delay(0.3, function() pcall(K.wreckMarks, T, 2, 1) end)
			return kind
		end
		S.brewUp = function(T, ...) return K.death(T) end
		S.__kitFns = { death = K.death, hole = K.hole, wreckMarks = K.wreckMarks, dent = K.dent, penetrate = K.penetrate }
		local tt = 0
		S.handheld = 1
		S.drift = function(dt)
			tt += dt
			local a = 0.0026 * (S.handheld or 0)
			return CFrame.Angles(math.noise(tt * 0.35, 11) * a, math.noise(tt * 0.3, 23) * a * 1.3, math.noise(tt * 0.25, 37) * a * 0.6)
		end
	end

	if S.__kitFns then for n2, f2 in S.__kitFns do K[n2] = f2 end end
	-- ===================================== the battlefield =====================================
	-- the war all round a scene: shell craters, wrecks still smoking, scattered kit and debris, obstacles, fires,
	-- smoke columns on the horizon, a barrage rumbling and flashing far off, tracer arcs, ash in the air.
	-- o: { At (centre), R0, R1 (ring to fill), Keep (fn(pos) -> true where things may go), Craters, Wrecks (list of
	--      tank ids), Debris, Hedgehogs, Wire, Fires, Columns, Barrage (true / { Dir, Rate }), Tracers, Ash,
	--      Dirt, Mud, Snow }
	function K.lane(p, a, b, w)
		local ab = (b - a) * Vector3.new(1, 0, 1); local ap = (p - a) * Vector3.new(1, 0, 1)
		local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-6), 0, 1)
		return (ap - ab * t).Magnitude < w
	end
	-- a shell hole: a flat scorched scoop with a broken lip of thrown-up earth and clods round it (never a dome)
	function K.crater(p, r, dirt, mud)
		local d = S.P("Scorch", Vector3.new(0.06, r * 2.6, r * 2.6), CFrame.new(p + Vector3.new(0, 0.04, 0)) * CFrame.Angles(0, 0, math.rad(90)), dirt:Lerp(Color3.fromRGB(40, 36, 32), 0.45), Enum.Material.Ground, Enum.PartType.Cylinder)
		d.CastShadow = false; d.Transparency = 0.15
		local h = S.P("Hole", Vector3.new(0.07, r * 1.5, r * 1.5), CFrame.new(p + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.rad(90)), mud, Enum.Material.Mud, Enum.PartType.Cylinder)
		h.CastShadow = false
		local n = math.floor(7 + r * 2)
		for i = 1, n do
			local a = (i / n) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
			local rr = r * rng:NextNumber(0.75, 1.05)
			local q = p + Vector3.new(math.cos(a) * rr, 0, math.sin(a) * rr)
			-- (the thrown-up lip: soft lumps of earth, half sunk, not sharp wedges)
			local w = S.ball("Rim", Vector3.new(r * rng:NextNumber(0.35, 0.55), r * rng:NextNumber(0.28, 0.45), r * rng:NextNumber(0.7, 1.0)),
				CFrame.lookAt(q, q + Vector3.new(math.cos(a), 0, math.sin(a))) * CFrame.new(0, 0, 0) * CFrame.Angles(0, math.rad(90), 0), dirt:Lerp(mud, rng:NextNumber(0.1, 0.5)), Enum.Material.Ground)
			w.CastShadow = true
		end
		for _ = 1, math.floor(r * 2) do
			local a = rng:NextNumber(0, 6.3); local rr = r * rng:NextNumber(1.1, 1.8)
			S.P("Clod", Vector3.new(1, 1, 1) * rng:NextNumber(0.25, 0.6), CFrame.new(p + Vector3.new(math.cos(a) * rr, 0.15, math.sin(a) * rr)) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), dirt:Lerp(mud, 0.3), Enum.Material.Ground)
		end
	end
	function K.battlefield(o)
		o = o or {}
		local C = o.At or O
		local r0, r1 = o.R0 or 30, o.R1 or 160
		local keep = o.Keep or function() return true end
		local dirt = o.Dirt or (o.Snow and Color3.fromRGB(200, 204, 210) or Color3.fromRGB(96, 82, 64))
		local mud = o.Mud or (o.Snow and Color3.fromRGB(70, 66, 62) or Color3.fromRGB(58, 48, 38))
		local function spot(tries, lo, hi)
			for _ = 1, tries or 40 do
				local a = rng:NextNumber(0, math.pi * 2)
				local d = rng:NextNumber(lo or r0, hi or r1)
				local p = C + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
				if o.Dir then
					local v = (p - C) * Vector3.new(1, 0, 1)
					if v.Magnitude > 0.1 and v.Unit:Dot(o.Dir.Unit) < (o.Cone or -1) then continue end
				end
				if keep(p) then return Vector3.new(p.X, o.Y or (S.groundAt and S.groundAt(p.X, p.Z)) or C.Y, p.Z) end
			end
		end
		-- craters
		for _ = 1, o.Craters or 18 do
			local p = spot()
			if p then K.crater(p, rng:NextNumber(1.6, 4.0), dirt, mud) end
		end
		-- wrecks: knocked out, charred, the turret skewed or blown off, smoke still curling up
		for _, id in o.Wrecks or {} do
			local p = spot(20, r0 + 8, r1)
			if p then
				local T = (S.__kitTank or S.tank)(id, CFrame.new(p) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-4, 4))))
				if T then
					T.Dead = true
					if T.Turret then
						if rng:NextNumber() < 0.35 then
							T.TurretGone = true
							local piv = T.Base * CFrame.new(0, T.Lift, 0)
							local off = CFrame.new(rng:NextNumber(-5, 5), -T.Size.Y * 0.35, rng:NextNumber(-6, 6)) * CFrame.Angles(math.rad(rng:NextNumber(-30, 30)), rng:NextNumber(0, 6), math.rad(rng:NextNumber(60, 120)))
							for _, e in T.Turret.Parts do e[1].CFrame = piv * off * e[2] end
							for _, e in T.Turret.GunParts do e[1].CFrame = piv * off * T.Turret.GunRel * e[2] end
						else
							T.Turret.Yaw = rng:NextNumber(-1.2, 1.2); T.Turret.Pitch = -0.08; T.place()
						end
					end
					K.char(T.Model, rng:NextNumber(0.75, 0.9))
					if K.wreckMarks then task.defer(pcall, K.wreckMarks, T, 2, 1, C + Vector3.new(0, 4, 0)) end
					local sm = K.column(p + Vector3.new(0, T.Size.Y, 0), rng:NextNumber(1.6, 3), true)
					if sm then sm.Rate = 4 end
					if rng:NextNumber() < 0.5 then
						local f = S.fire(p + Vector3.new(0, T.Size.Y * 0.7, 0), 0, 0.9, 3, 0.6, Vector3.yAxis, 25); f.Rate = 10; f.Enabled = true
						local fk = f.Parent:Clone(); f.Parent:Destroy(); fk.Parent = S.folder; fk:FindFirstChildOfClass("ParticleEmitter").Enabled = true
						local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 140, 60); l.Range = 14; l.Brightness = 1.6; l.Parent = fk
					end
				end
			end
		end
		-- scattered kit and debris: ammunition boxes, jerrycans, planks, stones, a helmet or two
		for _ = 1, o.Debris or 30 do
			local p = spot()
			if p then
				local kind = rng:NextInteger(1, 5)
				local yaw = CFrame.Angles(0, rng:NextNumber(0, 6.3), 0)
				if kind == 1 then
					S.P("AmmoBox", Vector3.new(1.2, 0.6, 0.5), CFrame.new(p + Vector3.new(0, 0.3, 0)) * yaw * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-20, 20))), Color3.fromRGB(86, 90, 64), Enum.Material.Wood)
				elseif kind == 2 then
					S.P("Jerrycan", Vector3.new(0.45, 0.9, 0.7), CFrame.new(p + Vector3.new(0, 0.4, 0)) * yaw * CFrame.Angles(math.rad(rng:NextNumber() < 0.5 and 90 or 0), 0, 0), Color3.fromRGB(70, 76, 52), Enum.Material.Metal)
				elseif kind == 3 then
					S.P("Plank", Vector3.new(0.3, 0.12, rng:NextNumber(2, 4)), CFrame.new(p + Vector3.new(0, 0.1, 0)) * yaw * CFrame.Angles(math.rad(rng:NextNumber(-12, 12)), 0, 0), Color3.fromRGB(104, 82, 58), Enum.Material.WoodPlanks)
				elseif kind == 4 then
					S.rubble(p, rng:NextNumber(0.6, 1.4), rng, o.Snow and Color3.fromRGB(150, 150, 150) or Color3.fromRGB(128, 118, 104))
				else
					local h = S.ball("Helmet", Vector3.new(0.9, 0.5, 1.0), CFrame.new(p + Vector3.new(0, 0.12, 0)) * yaw * CFrame.Angles(math.rad(rng:NextNumber(-30, 30)), 0, 0), Color3.fromRGB(72, 76, 62), Enum.Material.Metal)
				end
			end
		end
		-- anti-tank obstacles: Czech hedgehogs of crossed rails
		for _ = 1, o.Hedgehogs or 0 do
			local p = spot()
			if p then
				local base = CFrame.new(p + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, rng:NextNumber(0, 6.3), 0)
				for _, rot in { CFrame.Angles(0, 0, math.rad(55)), CFrame.Angles(0, math.rad(90), math.rad(55)), CFrame.Angles(math.rad(55), 0, 0) * CFrame.Angles(0, 0, math.rad(90)) } do
					S.P("Rail", Vector3.new(3.2, 0.28, 0.28), base * rot, Color3.fromRGB(70, 62, 56), Enum.Material.CorrodedMetal)
				end
			end
		end
		-- barbed wire: posts and sagging strands
		for _ = 1, o.Wire or 0 do
			local p = spot()
			if p then
				local d = Vector3.new(math.cos(rng:NextNumber(0, 6.3)), 0, 0)
				d = (Vector3.new(d.X, 0, rng:NextNumber(-1, 1))).Unit
				local prev
				for i = 0, 5 do
					local q = p + d * i * 3
					S.P("Post", Vector3.new(0.14, 1.6, 0.14), CFrame.new(q + Vector3.new(0, 0.8, 0)) * CFrame.Angles(math.rad(rng:NextNumber(-8, 8)), 0, math.rad(rng:NextNumber(-8, 8))), Color3.fromRGB(80, 64, 48), Enum.Material.Wood)
					if prev then
						for _, hgt in { 0.5, 1.0, 1.4 } do
							local a2, b2 = prev + Vector3.new(0, hgt, 0), q + Vector3.new(0, hgt - 0.1, 0)
							local w = S.P("Wire", Vector3.new(0.04, 0.04, (b2 - a2).Magnitude), CFrame.lookAt((a2 + b2) / 2, b2), Color3.fromRGB(60, 56, 52), Enum.Material.Metal)
							w.CastShadow = false
						end
					end
					prev = q
				end
			end
		end
		-- fires and smoke columns
		for _ = 1, o.Fires or 0 do local p = spot(); if p then K.blaze(p, rng:NextNumber(0.8, 1.6)) end end
		for _ = 1, o.Columns or 4 do
			local a = o.Dir and math.atan2(o.Dir.Z, o.Dir.X) + rng:NextNumber(-0.9, 0.9) or rng:NextNumber(0, 6.3)
			local d = rng:NextNumber(r1 * 1.4, r1 * 3)
			local p = C + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			K.column(p + Vector3.new(0, 6, 0), rng:NextNumber(5, 9), rng:NextNumber() < 0.6)
		end
		-- ash / dust drifting through the air round the camera
		if o.Ash ~= false then
			local a = S.P("AshField", Vector3.one * 0.2, CFrame.new(C)); a.Transparency = 1
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"; e.LightEmission = 0; e.LightInfluence = 1
			e.Color = ColorSequence.new(o.Snow and Color3.fromRGB(230, 232, 236) or Color3.fromRGB(150, 140, 128))
			e.Size = NumberSequence.new(0.06); e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.35), NumberSequenceKeypoint.new(0.8, 0.45), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(5, 9); e.Rate = 70; e.Speed = NumberRange.new(0.2, 0.8); e.SpreadAngle = Vector2.new(180, 180)
			e.Acceleration = Vector3.new(0.4, -0.15, 0.2); e.RotSpeed = NumberRange.new(-60, 60)
			e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume; e.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
			a.Size = Vector3.new(40, 16, 40)
			e.Parent = a
			S.every(function() if a.Parent then a.CFrame = S.camCF * CFrame.new(0, 0, -14) end end)
		end
		-- the barrage: flashes under the horizon, the thump arriving late, now and then a shell bursting closer
		if o.Barrage then
			local bo = typeof(o.Barrage) == "table" and o.Barrage or {}
			local dir = bo.Dir or o.Dir
			local nextT = os.clock() + rng:NextNumber(1, 3)
			S.every(function()
				if os.clock() < nextT or not S.folder.Parent then return end
				nextT = os.clock() + rng:NextNumber(bo.Min or 1.5, bo.Max or 4.5) / math.max(0.25, S.speed())
				local a = dir and math.atan2(dir.Z, dir.X) + rng:NextNumber(-1.1, 1.1) or rng:NextNumber(0, 6.3)
				local d = rng:NextNumber(r1 * 1.6, r1 * 3.5)
				local p = C + Vector3.new(math.cos(a) * d, 1, math.sin(a) * d)
				S.flash(p, rng:NextNumber(10, 22), Color3.fromRGB(255, 190, 120), 0.18)
				local sm = S.smoke(p + Vector3.new(0, 3, 0), 10, rng:NextNumber(6, 10), Color3.fromRGB(90, 84, 78), 6, 8, Vector3.yAxis, 30)
				task.delay(math.min(2.5, d / 340), function()
					if S.folder.Parent then S.sound(rng:NextNumber() < 0.5 and SND.Boom or SND.Tail, (S.camCF * CFrame.new(0, 0, -30)).Position, (bo.Vol or 0.5) * rng:NextNumber(0.6, 1), rng:NextNumber(0.6, 0.85), false, 200) end
				end)
			end)
		end
		-- tracer fire arcing across the distance
		if o.Tracers then
			local nextT = os.clock() + 1
			S.every(function()
				if os.clock() < nextT or not S.folder.Parent then return end
				nextT = os.clock() + rng:NextNumber(1.2, 3.5)
				local a = rng:NextNumber(0, 6.3)
				local d = rng:NextNumber(r1 * 1.2, r1 * 2.2)
				local p = C + Vector3.new(math.cos(a) * d, rng:NextNumber(2, 6), math.sin(a) * d)
				local q = p + Vector3.new(rng:NextNumber(-120, 120), rng:NextNumber(4, 30), rng:NextNumber(-120, 120))
				local col = rng:NextNumber() < 0.5 and Color3.fromRGB(255, 120, 90) or Color3.fromRGB(150, 255, 150)
				task.spawn(function()
					for _ = 1, rng:NextInteger(4, 9) do
						if not S.folder.Parent then return end
						local q2 = q + Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-3, 3), rng:NextNumber(-6, 6))
						task.spawn(S.tracer, p, q2, col, 500, 0.18)
						task.wait(0.09)
					end
				end)
				if d < 260 then S.sound(SND.MG, p, 0.25, 0.9, false, 120) end
			end)
		end
	end

	-- a Western European village church (Belgium, France, the Rhineland - never the onion dome of the East):
	-- a rubble-stone nave under a steep slate roof, a square west tower with louvred belfry openings and a tall
	-- octagonal-looking slate spire, a cross on top. cf = ground under the tower; the nave runs off along +Z.
	function K.westChurch(cf, col, snow)
		local wall = col or Color3.fromRGB(168, 160, 146)
		local SLATE = snow and Color3.fromRGB(214, 220, 232) or Color3.fromRGB(58, 62, 70)
		S.P("Nave", Vector3.new(11, 9, 20), cf * CFrame.new(0, 4.5, 13.5), wall, Enum.Material.Cobblestone)
		S.W("NaveRoof", Vector3.new(20.6, 5.5, 5.9), cf * CFrame.new(-2.95, 11.75, 13.5) * CFrame.Angles(0, math.rad(90), 0), SLATE, snow and Enum.Material.Snow or Enum.Material.Slate)
		S.W("NaveRoof", Vector3.new(20.6, 5.5, 5.9), cf * CFrame.new(2.95, 11.75, 13.5) * CFrame.Angles(0, math.rad(-90), 0), SLATE, snow and Enum.Material.Snow or Enum.Material.Slate)
		S.P("Apse", Vector3.new(8, 7, 3), cf * CFrame.new(0, 3.5, 25), wall, Enum.Material.Cobblestone)
		for k = 0, 3 do
			for _, sx in { -1, 1 } do S.P("NaveWin", Vector3.new(0.12, 3.2, 1.3), cf * CFrame.new(sx * 5.56, 5, 7 + k * 4.4), Color3.fromRGB(40, 44, 52), Enum.Material.Glass) end
		end
		S.P("Tower", Vector3.new(7, 20, 7), cf * CFrame.new(0, 10, 0), wall:Lerp(Color3.new(0, 0, 0), 0.05), Enum.Material.Cobblestone)
		for _, f in { { 0, -3.56, 0 }, { 0, 3.56, 0 }, { -3.56, 0, 90 }, { 3.56, 0, 90 } } do
			S.P("Louvre", Vector3.new(1.6, 2.6, 0.12), cf * CFrame.new(f[1], 17, f[2]) * CFrame.Angles(0, math.rad(f[3]), 0), Color3.fromRGB(30, 28, 26), Enum.Material.WoodPlanks)
		end
		S.P("Door", Vector3.new(2.2, 3.6, 0.12), cf * CFrame.new(0, 1.8, -3.56), Color3.fromRGB(70, 50, 36), Enum.Material.WoodPlanks)
		S.cone("Spire", 7.4, 17, cf * CFrame.new(0, 28.5, 0), Color3.fromRGB(58, 62, 70), Enum.Material.Slate)
		S.P("Cross", Vector3.new(0.18, 2.6, 0.18), cf * CFrame.new(0, 38.3, 0), Color3.fromRGB(40, 38, 36), Enum.Material.Metal)
		S.P("CrossBar", Vector3.new(1.2, 0.18, 0.18), cf * CFrame.new(0, 38.8, 0), Color3.fromRGB(40, 38, 36), Enum.Material.Metal)
	end
	-- ===================================== foliage =====================================
	function K.prop(name, pos, h, tilt, yaw)
		local cf = CFrame.new(pos) * CFrame.Angles(0, yaw or rng:NextNumber(0, 6.28), 0)
		if tilt then cf = cf * CFrame.Angles(math.rad(rng:NextNumber(-tilt, tilt)), 0, math.rad(rng:NextNumber(-tilt, tilt))) end
		return S.prop(name, cf, h)
	end
	-- tall meadow grass (the real Grass2 clumps, tinted a natural green, no shadows - they are the costly part):
	-- n clumps scattered in a ring r0..r1 round c; keep(p) can veto a spot. tint: a colour to pull them toward.
	-- (a clump right against the lens is a blurred green sheet in the depth of field: any within a few studs
	-- of the camera are hidden, checked a few times a second)
	local clumps
	local function watchClumps()
		clumps = {}
		-- (the near-lens hiding is done for all greenery by the cutscene camera now)
		if true then return end
		local nextT = 0
		S.every(function()
			if os.clock() < nextT then return end
			nextT = os.clock() + 0.08
			local cp = S.cam.CFrame.Position
			for _, e in clumps do
				local near = (e.p - cp).Magnitude < e.r
				if near ~= e.hid then
					e.hid = near
					for _, q in e.parts do q.LocalTransparencyModifier = near and 1 or 0 end
				end
			end
		end)
	end
	function K.meadow(c, r0, r1, n, h0, h1, keep, tint)
		if not clumps then watchClumps() end
		local made = 0
		for _ = 1, n * 3 do
			if made >= n then break end
			local a, d = rng:NextNumber(0, 6.283), r0 + (r1 - r0) * math.sqrt(rng:NextNumber())
			local p = Vector3.new(c.X + math.cos(a) * d, c.Y, c.Z + math.sin(a) * d)
			if not keep or keep(p) then
				local m = K.prop("Grass2", p, rng:NextNumber(h0, h1), 6)
				if m then
					K.tint(m, tint or Color3.fromRGB(50, 86, 32), rng:NextNumber(0.55, 0.75))
					local parts = {}
					for _, q in m:GetDescendants() do if q:IsA("BasePart") then q.CastShadow = false; table.insert(parts, q) end end
					table.insert(clumps, { p = p + Vector3.new(0, 0.8, 0), r = 4.5, parts = parts, hid = false })
				end
				made += 1
				if made % 80 == 0 then task.wait() end
			end
		end
	end
	function K.oak(pos, h) return K.prop("Oak" .. rng:NextInteger(1, 6), pos, h, 3) end
	function K.birch(pos, h) return K.prop("Birch" .. rng:NextInteger(1, 6), pos, h, 3) end
	function K.smallTree(pos, h) return K.prop("Shrub" .. rng:NextInteger(3, 6), pos, h, 4) end
	local BUSH = { "Shrub1", "Shrub2", "Shrub7" }
	function K.bush(pos, h) return K.prop(BUSH[rng:NextInteger(1, #BUSH)], pos, h, 6) end
	local GROUND = { "Fern2", "Fern3", "Plant2" }
	function K.weed(pos, h) return K.prop(GROUND[rng:NextInteger(1, #GROUND)], pos, h, 8) end
	function K.snowPine(pos, h) return K.prop("SnowPine", pos, h, 2) end
	function K.deadTree(pos, h) return K.prop("DeadTree", pos, h, 4) end
	function K.pine(pos, h, snow) if snow then return K.snowPine(pos, h) end; return S.pine(pos, h, rng, false) end
	-- tint a prop's leaves/needles (winter: frost-dulled; autumn)
	function K.tint(m, col, k)
		if not m then return end
		for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.Color = p.Color:Lerp(col, k) end end
	end
	function K.wedge(size, cf, col, mat)
		local w = Instance.new("WedgePart"); w.Size = size; w.CFrame = cf; w.Color = col; w.Material = mat or Enum.Material.Ground
		w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.Parent = S.folder
		return w
	end
	-- an earth bank: a ridged prism sloping up from both sides
	K.BANK = Color3.fromRGB(88, 76, 56)
	function K.bank(a, b, h, w, col, mat)
		local d = b - a
		local cf0 = CFrame.fromMatrix((a + b) / 2, d.Unit, Vector3.yAxis)
		K.wedge(Vector3.new(d.Magnitude, h, w / 2), cf0 * CFrame.new(0, h / 2, -w / 4), col or K.BANK, mat)
		K.wedge(Vector3.new(d.Magnitude, h, w / 2), cf0 * CFrame.new(0, h / 2, w / 4) * CFrame.Angles(0, math.pi, 0), col or K.BANK, mat)
	end
	-- a hedgerow (opts.away = the field side, for a hedge beside a road: low on the road side, trees stand back)
	function K.hedge(a, b, opts)
		opts = opts or {}
		local d = b - a
		local side = d.Unit:Cross(Vector3.yAxis)
		if not opts.noBank then K.bank(a, b, 2.4, 7) end
		local n = math.max(1, math.floor(d.Magnitude / (opts.step or 3.2)))
		for i = 0, n do
			local p = a + d * (i / n) + side * rng:NextNumber(-0.9, 0.9)
			if opts.away then
				local away = opts.away
				K.bush(p + away * 1.0 + Vector3.new(0, 1.3, 0), rng:NextNumber(5.5, 7.5))
				if i % 3 == 0 then K.smallTree(p + away * 4.5 + Vector3.new(0, 0.6, 0), rng:NextNumber(11, 15)) end
				if rng:NextNumber() < (opts.oaks or 0.1) then K.oak(p + away * 9 + Vector3.new(0, 0.4, 0), rng:NextNumber(22, 30)) end
				if i % 2 == 1 then K.weed(p + away * rng:NextNumber(3.4, 4.6), rng:NextNumber(2.2, 3.4)) end
			else
				K.bush(p + Vector3.new(0, 1.3, 0), rng:NextNumber(6.5, 9.5))
				if i % 2 == 0 then K.smallTree(p + Vector3.new(0, 1.0, 0), rng:NextNumber(10, 15)) end
				if rng:NextNumber() < (opts.oaks or 0.1) then K.oak(p + Vector3.new(0, 0.8, 0), rng:NextNumber(20, 28)) end
				if i % 2 == 1 then K.weed(p + side * (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(3.2, 4.4), rng:NextNumber(2.2, 3.6)) end
			end
		end
	end
	-- a wood: n trees scattered in a box (x0..x1, z0..z1 relative to O); opts.kind = "mixed" | "birch" | "snow" | "dead"
	-- opts.keep(x, z) -> false to leave a spot clear
	function K.wood(x0, x1, z0, z1, n, opts)
		opts = opts or {}
		local kind = opts.kind or "mixed"
		local hs = opts.h or { 22, 34 }
		for _ = 1, n do
			local x, z = rng:NextNumber(x0, x1), rng:NextNumber(z0, z1)
			if not opts.keep or opts.keep(x, z) then
				local p = O + Vector3.new(x, opts.y or 0, z)
				local h = rng:NextNumber(hs[1], hs[2])
				local r = rng:NextNumber()
				local m
				if kind == "birch" then m = (r < 0.75) and K.birch(p, h) or K.pine(p, h, false)
				elseif kind == "snow" then m = (r < 0.55) and K.snowPine(p, h * 1.1) or (r < 0.8 and K.deadTree(p, h * 0.9) or K.birch(p, h * 0.85))
				elseif kind == "snowbirch" then m = (r < 0.5) and K.snowPine(p, h * 1.1) or K.deadTree(p, h)
				elseif kind == "dead" then m = K.deadTree(p, h)
				else m = (r < 0.6) and K.oak(p, h) or (r < 0.8 and K.pine(p, h, false) or K.smallTree(p, h * 0.5)) end
				if opts.frost and m and kind ~= "dead" then K.tint(m, Color3.fromRGB(214, 222, 228), opts.frost) end
				if opts.under and rng:NextNumber() < opts.under then
					local q = p + Vector3.new(rng:NextNumber(-4, 4), 0, rng:NextNumber(-4, 4))
					if opts.snowUnder then
						K.snowMound(q, rng:NextNumber(3, 6))
					else K.bush(q, rng:NextNumber(5, 8)) end
				end
			end
		end
	end
	-- a soft drift of snow (a squashed ball half buried) and snow lying on things
	function K.snowMound(pos, r)
		local s = S.ball("Drift", Vector3.new(r * 2.2, r * 0.7, r * 1.8), CFrame.new(pos) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(232, 236, 242), Enum.Material.Snow)
		s.CastShadow = false
		return s
	end
	-- a field of standing wheat (real stalk tiles near the camera, a golden carpet further out)
	-- area x0..x1, z0..z1; tiles only where near(x, z) is true (keeps the part count down)
	function K.wheat(x0, x1, z0, z1, near, h)
		-- (the carpet between the stalk cards the same ripe straw as the toned-down cards, a shade deeper so the
		--  gaps read as the shadowed floor of the crop, not pale bare ground)
		local gold = Color3.fromRGB(150, 122, 64)
		local c = S.P("WheatCarpet", Vector3.new(x1 - x0, 0.06, z1 - z0), CFrame.new(O + Vector3.new((x0 + x1) / 2, 0.03, (z0 + z1) / 2)), gold, Enum.Material.Grass)
		c.CastShadow = false
		local t = 12
		local made = 0
		for x = x0 + t / 2, x1 - t / 2, t do
			for z = z0 + t / 2, z1 - t / 2, t do
				if not near or near(x, z) then
					K.prop("WheatTile", O + Vector3.new(x + rng:NextNumber(-2, 2), 0, z + rng:NextNumber(-2, 2)), (h or 2.1) * rng:NextNumber(0.9, 1.1))
					made += 1
				end
			end
		end
		return made
	end

	-- ===================================== ground & sky =====================================
	-- the ground: real terrain round the set (grass that grows blades, snow, earth, cobbles) in the scene's own
	-- colour, a flat plate beyond it out to the horizon, and a ring of low hills far off behind the fog. Roads,
	-- floors and paths laid on top get bare earth under them so no grass pokes through.
	local TMAT = { [Enum.Material.Grass] = Enum.Material.Grass, [Enum.Material.Snow] = Enum.Material.Snow, [Enum.Material.Ground] = Enum.Material.Ground,
		[Enum.Material.Mud] = Enum.Material.Mud, [Enum.Material.Sand] = Enum.Material.Sand, [Enum.Material.Cobblestone] = Enum.Material.Cobblestone,
		[Enum.Material.Pavement] = Enum.Material.Pavement, [Enum.Material.Asphalt] = Enum.Material.Asphalt, [Enum.Material.Concrete] = Enum.Material.Concrete }
	local terrainColours
	local function tint(tm, col)
		local T = workspace.Terrain
		if not terrainColours then
			terrainColours = {}
			local f = Instance.new("Folder"); f.Name = "TerrainColourKeeper"; f.Parent = S.folder
			table.insert(S.extras, f)
			f.Destroying:Connect(function() for m2, c in terrainColours do pcall(function() T:SetMaterialColor(m2, c) end) end end)
		end
		if terrainColours[tm] == nil then terrainColours[tm] = T:GetMaterialColor(tm) end
		T:SetMaterialColor(tm, col)
	end
	function K.ground(col, mat, size, y, opts)
		opts = opts or {}
		mat = mat or Enum.Material.Grass
		local gy = (y or 0)
		K.dustCol = (mat == Enum.Material.Snow) and Color3.fromRGB(236, 240, 246) or col:Lerp(Color3.fromRGB(200, 186, 160), 0.5)
		local plate = S.P("Ground", Vector3.new(size or 4000, 2, size or 4000), CFrame.new(O + Vector3.new(0, gy - 1.05, 0)), col, mat)
		-- (no terrain here: at the film set's far-off coordinates terrain renders as a false ceiling over the sky)
		-- the plate broken up: broad patches of lighter, darker, drier and wetter ground so it never reads as one flat
		-- colour, then - once the set is built - tufts of weeds scattered wherever the bare ground shows
		if opts.Patches ~= false then
			local snow = mat == Enum.Material.Snow
			local shades = snow and { Color3.fromRGB(214, 220, 232), Color3.fromRGB(244, 246, 250), Color3.fromRGB(200, 204, 212) }
				or { col:Lerp(Color3.new(0, 0, 0), 0.18), col:Lerp(Color3.fromRGB(170, 160, 100), 0.3), col:Lerp(Color3.fromRGB(110, 90, 60), 0.35), col:Lerp(Color3.new(1, 1, 1), 0.08) }
			for _ = 1, opts.PatchN or 70 do
				local r = rng:NextNumber(8, 46)
				local a2, d = rng:NextNumber(0, 6.3), rng:NextNumber(0, 420)
				local p = S.P("GroundPatch", Vector3.new(0.04, r * 2, r * 2 * rng:NextNumber(0.5, 1)),
					CFrame.new(O + Vector3.new(math.cos(a2) * d, gy + 0.01 + rng:NextNumber(0, 0.02), math.sin(a2) * d)) * CFrame.Angles(0, rng:NextNumber(0, 6.3), math.rad(90)),
					shades[rng:NextInteger(1, #shades)], mat, Enum.PartType.Cylinder)
				p.CastShadow = false; p.Transparency = rng:NextNumber(0.35, 0.65); p.CanQuery = false
			end
			if not snow and mat == Enum.Material.Grass and opts.Tufts ~= false then
				task.defer(function()
					local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { S.folder }
					local flipped = {}
					for _, p in S.folder:GetDescendants() do if p:IsA("BasePart") and not p.CanQuery and p.Name ~= "GroundPatch" and p.Transparency < 1 then p.CanQuery = true; table.insert(flipped, p) end end
					for _ = 1, opts.TuftN or 160 do
						local a2, d = rng:NextNumber(0, 6.3), math.sqrt(rng:NextNumber()) * 160
						local q = O + Vector3.new(math.cos(a2) * d, gy, math.sin(a2) * d)
						local h = workspace:Raycast(q + Vector3.new(0, 40, 0), Vector3.new(0, -45, 0), rp)
						if h and h.Instance == plate then K.weed(q, rng:NextNumber(0.9, 1.7)) end
					end
					for _, p in flipped do if p.Parent then p.CanQuery = false end end
				end)
			end
		end
		if opts.Horizon ~= false then task.defer(K.horizon, col, mat, gy, opts) end
		return plate
	end
	-- THE HORIZON: whatever the scene, the world doesn't stop at the edge of the set. A ring of woods in clumps
	-- and lines far out (big real trees, softened by the haze), farms and church towers between them, and beyond
	-- those a range of low rolling hills - so every wide shot ends on a landscape, not a flat line under the sky.
	function K.horizon(col, mat, gy, opts)
		opts = opts or {}
		local snow = mat == Enum.Material.Snow
		local town = mat == Enum.Material.Cobblestone or mat == Enum.Material.Pavement or mat == Enum.Material.Asphalt or mat == Enum.Material.Concrete
		local y = O.Y + gy
		local R0, R1 = opts.HR0 or 900, opts.HR1 or 1150
		local hr = Random.new((seed or 1) + 77)
		local kinds = snow and { "SnowPine", "SnowPine", "DeadTree", "Birch1" } or { "Oak1", "Oak2", "Oak3", "Oak4", "Oak5", "Oak6", "Birch1", "Birch2", "Pine1", "Pine2" }
		-- the woods: clusters, some long belts, a few lone trees
		local nC = opts.Clumps or (town and 20 or 44)
		for c = 1, nC do
			local a = (c / nC) * math.pi * 2 + hr:NextNumber(-0.08, 0.08)
			local d = hr:NextNumber(R0, R1)
			local belt = hr:NextNumber() < 0.4
			local n = belt and hr:NextInteger(7, 12) or hr:NextInteger(3, 6)
			local tang = Vector3.new(-math.sin(a), 0, math.cos(a))
			local ctr = O + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
			for _ = 1, n do
				local p = ctr + tang * hr:NextNumber(belt and -70 or -22, belt and 70 or 22) + Vector3.new(hr:NextNumber(-14, 14), 0, hr:NextNumber(-14, 14))
				p = Vector3.new(p.X, y, p.Z)
				local t = S.prop(kinds[hr:NextInteger(1, #kinds)], CFrame.new(p) * CFrame.Angles(0, hr:NextNumber(0, 6.3), 0), hr:NextNumber(38, 62))
				if t then for _, part in t:GetDescendants() do if part:IsA("BasePart") then part.CastShadow = false end end end
			end
		end
		-- farmsteads and a church tower or two between the woods (not in the towns: their own blocks fill the view)
		if not town and opts.Farms ~= false then
			for f = 1, opts.FarmN or 5 do
				local a = hr:NextNumber(0, 6.3)
				local d = hr:NextNumber(R0 * 0.8, R0 * 0.95)
				local p = O + Vector3.new(math.cos(a) * d, gy, math.sin(a) * d)
				local wall = snow and Color3.fromRGB(170, 166, 160) or Color3.fromRGB(196, 186, 164)
				local roof = snow and Color3.fromRGB(226, 230, 238) or Color3.fromRGB(120, 72, 56)
				for b = 0, hr:NextInteger(1, 2) do
					pcall(S.house, CFrame.new(p + Vector3.new(b * 22, 0, hr:NextNumber(-10, 10))) * CFrame.Angles(0, hr:NextNumber(0, 6.3), 0), 18, 11, 7, hr, { Wall = wall, Roof = roof, Snow = snow })
				end
				if f % 3 == 1 then
					S.P("FarTower", Vector3.new(9, 34, 9), CFrame.new(p + Vector3.new(-26, 17, 8)), wall:Lerp(Color3.new(0, 0, 0), 0.1), Enum.Material.Concrete)
					S.cone("FarSpire", 10, 16, CFrame.new(p + Vector3.new(-26, 42, 8)), Color3.fromRGB(70, 76, 80), Enum.Material.Slate)
				end
			end
		end
		-- the hills: long low swells of the land, ringed out past the woods, a little bluer with distance
		local hillCol = snow and Color3.fromRGB(214, 220, 232) or col:Lerp(Color3.fromRGB(110, 120, 120), 0.35)
		for h = 1, opts.HillN or 26 do
			local a = (h / (opts.HillN or 26)) * math.pi * 2 + hr:NextNumber(-0.1, 0.1)
			local d = hr:NextNumber(R1 + 150, R1 + 500)
			-- (a true ellipsoid - a Ball part is always a sphere of its smallest side, which read as a dome - long side
			-- facing the set, sunk so only its low crown shows: a long gentle swell)
			local w, ht = hr:NextNumber(900, 1400), hr:NextNumber(110, 170)
			local p = O + Vector3.new(math.cos(a) * d, gy - ht * 0.3, math.sin(a) * d)
			local hp = S.P("Hill", Vector3.new(w, ht, w * 0.4), CFrame.lookAt(p, O + Vector3.new(0, gy - ht * 0.3, 0)), hillCol:Lerp(hillCol:Lerp(Color3.new(0, 0, 0), 0.25), hr:NextNumber()), mat)
			local hm = Instance.new("SpecialMesh"); hm.MeshType = Enum.MeshType.Sphere; hm.Parent = hp
			hp.CastShadow = false
		end
	end
	-- falling snow that follows the camera
	function K.snowfall(rate, size)
		local e, a = S.emitter(CFrame.new(S.camCF.Position + Vector3.new(0, 30, 0)), {
			Texture = "rbxassetid://241594419", Color = ColorSequence.new(Color3.fromRGB(240, 244, 250)),
			Size = S.NS(0, size or 0.18, 1, size or 0.18), Transparency = S.NS(0, 0.1, 1, 0.4),
			Lifetime = NumberRange.new(5, 7), Speed = NumberRange.new(4, 7), SpreadAngle = Vector2.new(30, 30),
			EmissionDirection = Enum.NormalId.Bottom, Acceleration = Vector3.new(0.8, 0, 0.3), LightInfluence = 0.7,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), Rate = rate or 400,
		})
		a.Size = Vector3.new(120, 1, 120)
		e.Shape = Enum.ParticleEmitterShape.Box
		e.Enabled = true
		-- (Debris would remove it after 20 s; keep it for the whole film)
		local keep = a:Clone(); a:Destroy(); keep.Parent = S.folder
		local em = keep:FindFirstChildOfClass("ParticleEmitter"); em.Enabled = true
		S.every(function() keep.CFrame = CFrame.new(S.camCF.Position + Vector3.new(0, 26, 0) + S.camCF.LookVector * 30) end)
		return em
	end
	-- embers / ash drifting in the air (burning city)
	function K.embers(center, radius, rate)
		local e, a = S.emitter(CFrame.new(center), {
			Texture = "rbxassetid://241594419", Color = ColorSequence.new(Color3.fromRGB(255, 170, 80), Color3.fromRGB(255, 90, 30)),
			LightEmission = 1, LightInfluence = 0, Size = S.NS(0, 0.12, 1, 0.04), Lifetime = NumberRange.new(4, 7),
			Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(1.2, 1.4, 0.3),
			Rate = rate or 30, RotSpeed = NumberRange.new(-90, 90),
		})
		a.Size = Vector3.new(radius * 2, 4, radius * 2); e.Shape = Enum.ParticleEmitterShape.Box; e.Enabled = true
		local keep = a:Clone(); a:Destroy(); keep.Parent = S.folder
		keep:FindFirstChildOfClass("ParticleEmitter").Enabled = true
		return keep
	end
	-- a column of smoke rising from far off (a burning town, a wreck)
	function K.column(pos, size, dark)
		size = size or 5
		local e = S.smoke(pos, 0, size, dark and Color3.fromRGB(52, 48, 46) or Color3.fromRGB(120, 114, 106), size * 0.9, 22, Vector3.new(0.1, 1, 0.04), 8)
		e.Rate = 9; e.Enabled = true
		e.Size = S.NS(0, size * 0.6, 0.3, size * 1.3, 1, size * 2.4)
		e.Transparency = S.NS(0, 0.55, 0.4, 0.7, 1, 1)
		e.Drag = 0.25; e.Acceleration = Vector3.new(0.7, 0.6, 0.2)
		local keep = e.Parent:Clone(); e.Parent:Destroy(); keep.Parent = S.folder
		return keep:FindFirstChildOfClass("ParticleEmitter")
	end
	-- a burning fire that lasts the whole film
	function K.blaze(pos, size)
		local f = S.fire(pos, 0, size or 2, (size or 2) * 2.2, 0.7, Vector3.yAxis, 30); f.Rate = 22; f.Enabled = true
		local fk = f.Parent:Clone(); f.Parent:Destroy(); fk.Parent = S.folder; fk:FindFirstChildOfClass("ParticleEmitter").Enabled = true
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 150, 70); l.Range = (size or 2) * 9; l.Brightness = 2.2; l.Parent = fk
		S.every(function() l.Brightness = 1.8 + math.noise(os.clock() * 4, pos.X) * 1.2 end)
		local sm = K.column(pos + Vector3.new(0, (size or 2) * 1.5, 0), (size or 2) * 1.6, true)
		return fk, sm
	end

	-- ===================================== buildings =====================================
	-- a city block / factory frontage: storeys of windows, a cornice, a roofline (or a jagged burnt-out top).
	-- cf = centre of the front at ground level, facing -Z (the street). o: Floors, Col, Mat, Ruined, Lit, Depth, Shop, Dark
	function K.facade(cf, w, o)
		o = o or {}
		local floors = o.Floors or 4
		local fh = o.FloorH or 7
		local h = floors * fh + 1.5
		local d = o.Depth or 16
		local col = o.Col or Color3.fromRGB(176, 164, 146)
		local mat = o.Mat or Enum.Material.Concrete
		local dark = Color3.fromRGB(18, 18, 20)
		local t = 1
		-- walls (front, sides, back)
		local top = {}
		local nSeg = math.max(2, math.floor(w / 4))
		if o.Ruined then
			-- the front wall in vertical strips of ragged height: a shell with its upper floors blown away
			for i = 0, nSeg - 1 do
				local sw = w / nSeg
				local hh = h * (0.45 + rng:NextNumber() * 0.55)
				if i == 0 or i == nSeg - 1 then hh = math.max(hh, h * 0.75) end
				top[i] = hh
				S.P("Front", Vector3.new(sw + 0.05, hh, t), cf * CFrame.new(-w / 2 + sw * (i + 0.5), hh / 2, 0), col:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.12)), mat)
			end
		else
			S.P("Front", Vector3.new(w, h, t), cf * CFrame.new(0, h / 2, 0), col, mat)
		end
		for _, sx in { -1, 1 } do S.P("Side", Vector3.new(t, o.Ruined and h * 0.8 or h, d), cf * CFrame.new(sx * (w / 2 - t / 2), (o.Ruined and h * 0.8 or h) / 2, d / 2), col:Lerp(Color3.new(0, 0, 0), 0.1), mat) end
		if not o.Ruined then
			S.P("Back", Vector3.new(w, h, t), cf * CFrame.new(0, h / 2, d), col:Lerp(Color3.new(0, 0, 0), 0.15), mat)
			local rc, rm = Color3.fromRGB(84, 72, 66), Enum.Material.Slate
			if o.Snow then rc, rm = Color3.fromRGB(228, 232, 240), Enum.Material.Snow end
			S.P("Roof", Vector3.new(w + 0.6, 0.8, d + 0.6), cf * CFrame.new(0, h + 0.4, d / 2), rc, rm)
			if o.Pitched then
				K.wedge(Vector3.new(w + 1, 5, d / 2 + 0.5), cf * CFrame.new(0, h + 3.3, d / 4 - 0.25), rc, rm)
				K.wedge(Vector3.new(w + 1, 5, d / 2 + 0.5), cf * CFrame.new(0, h + 3.3, d * 3 / 4 + 0.25) * CFrame.Angles(0, math.pi, 0), rc, rm)
				for _, sx in { -1, 1 } do
					local g = K.wedge(Vector3.new(0.6, 5, d / 2 + 0.5), cf * CFrame.new(sx * w / 2, h + 3.3, d / 4 - 0.25), col, mat)
					K.wedge(Vector3.new(0.6, 5, d / 2 + 0.5), cf * CFrame.new(sx * w / 2, h + 3.3, d * 3 / 4 + 0.25) * CFrame.Angles(0, math.pi, 0), col, mat)
				end
				S.P("Chimney", Vector3.new(1.4, 4, 1.4), cf * CFrame.new(w * 0.3, h + 4.5, d * 0.6), Color3.fromRGB(110, 80, 66), Enum.Material.Brick)
			end
		else
			-- charred beams hanging out of the gaps, an interior wall glimpsed through the windows
			for _ = 1, 3 do S.P("Beam", Vector3.new(0.5, 0.5, rng:NextNumber(4, 9)), cf * CFrame.new(rng:NextNumber(-w / 2, w / 2), h * rng:NextNumber(0.4, 0.8), rng:NextNumber(1, 4)) * A3(rng:NextNumber(-40, 40), rng:NextNumber(-60, 60), 0), Color3.fromRGB(34, 28, 24), Enum.Material.Wood) end
			S.P("Inside", Vector3.new(w - 2, h * 0.7, 0.5), cf * CFrame.new(0, h * 0.35, d * 0.6), Color3.fromRGB(70, 64, 58), Enum.Material.Concrete)
		end
		-- soot and grime splashed up the foot of the wall; a drainpipe down one corner
		S.P("Grime", Vector3.new(w + 0.02, 1.4, t + 0.04), cf * CFrame.new(0, 0.7, 0), col:Lerp(Color3.fromRGB(40, 36, 32), 0.45), mat)
		if not o.Ruined then S.P("Drainpipe", Vector3.new(0.3, h, 0.3), cf * CFrame.new(w / 2 - 0.4, h / 2, -t / 2 - 0.2), Color3.fromRGB(60, 62, 64), Enum.Material.Metal) end
		-- string courses and cornice
		for f = 1, floors - 1 do
			S.P("Course", Vector3.new(w + 0.3, 0.35, t + 0.3), cf * CFrame.new(0, f * fh + 0.6, 0), col:Lerp(Color3.new(1, 1, 1), 0.08), mat)
		end
		if not o.Ruined then S.P("Cornice", Vector3.new(w + 0.8, 0.9, t + 0.9), cf * CFrame.new(0, h - 0.2, -0.2), col:Lerp(Color3.new(1, 1, 1), 0.1), mat) end
		-- windows: dark recesses with frames; shopfronts at street level
		local nw = math.max(1, math.floor(w / 4.2))
		for f = 0, floors - 1 do
			for i = 1, nw do
				local x = -w / 2 + w * (i - 0.5) / nw
				local y = f * fh + fh * 0.55
				local seg = math.clamp(math.floor((x + w / 2) / (w / nSeg)), 0, nSeg - 1)
				if not o.Ruined or (top[seg] and y + 1.6 < top[seg]) then
					if f == 0 and o.Shop then
						-- a shopfront: plate glass in a painted frame, a door, the name board; some boarded up, some under an awning
						local sw = w / nw * 0.75
						local sx0 = cf * CFrame.new(x, fh * 0.35, -t / 2 - 0.05)
						local frameCol = ({ Color3.fromRGB(52, 70, 56), Color3.fromRGB(86, 40, 34), Color3.fromRGB(40, 48, 70), Color3.fromRGB(70, 58, 44) })[rng:NextInteger(1, 4)]
						local g = S.P("Shop", Vector3.new(sw, fh * 0.6, 0.3), sx0, Color3.fromRGB(16, 18, 20), Enum.Material.SmoothPlastic)
						g.Reflectance = 0.08
						S.P("ShopFrame", Vector3.new(sw + 0.3, 0.3, 0.4), sx0 * CFrame.new(0, -fh * 0.3, -0.02), frameCol, Enum.Material.Wood)
						for _, mx in { -sw / 2, -sw / 6, sw / 6, sw / 2 } do S.P("ShopBar", Vector3.new(0.18, fh * 0.6, 0.38), sx0 * CFrame.new(mx, 0, -0.02), frameCol, Enum.Material.Wood) end
						S.P("Door", Vector3.new(sw / 3 - 0.2, fh * 0.55, 0.2), sx0 * CFrame.new(sw / 3, -fh * 0.02, 0.05), frameCol:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Wood)
						S.P("Fascia", Vector3.new(w / nw * 0.85, 0.9, 0.4), cf * CFrame.new(x, fh * 0.72, -t / 2 - 0.1), frameCol, Enum.Material.Wood)
						S.P("Lettering", Vector3.new(w / nw * 0.5, 0.35, 0.05), cf * CFrame.new(x, fh * 0.72, -t / 2 - 0.32), Color3.fromRGB(214, 196, 150), Enum.Material.SmoothPlastic)
						local r = rng:NextNumber()
						if r < 0.3 then
							for b = 1, 4 do S.P("Board", Vector3.new(sw * 0.95, 0.5, 0.12), sx0 * CFrame.new(0, -fh * 0.22 + b * fh * 0.11, -0.2) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-6, 6))), Color3.fromRGB(110, 92, 70), Enum.Material.WoodPlanks) end
						elseif r < 0.55 then
							local aw = K.wedge(Vector3.new(sw + 0.6, 0.9, 1.8), cf * CFrame.new(x, fh * 0.62, -t / 2 - 1.0) * CFrame.Angles(0, math.pi, 0), ({ Color3.fromRGB(120, 40, 36), Color3.fromRGB(40, 70, 50), Color3.fromRGB(150, 130, 90) })[rng:NextInteger(1, 3)], Enum.Material.Fabric)
						end
					else
						local lit = o.Lit and rng:NextNumber() < 0.25
						local r = rng:NextNumber()
						local wc = cf * CFrame.new(x, y, -t / 2 - 0.02)
						local pane = S.P("Win", Vector3.new(1.6, 2.6, 0.3), wc, lit and Color3.fromRGB(255, 176, 96) or (r < 0.25 and dark or Color3.fromRGB(24, 26, 30)), lit and Enum.Material.Neon or Enum.Material.SmoothPlastic)
						if not lit and r >= 0.25 then pane.Reflectance = 0.06 end
						if not lit and r >= 0.25 and r < 0.37 then
							-- boarded up
							for b = 1, 3 do S.P("Board", Vector3.new(1.9, 0.4, 0.1), wc * CFrame.new(0, -0.8 + b * 0.5, -0.2) * CFrame.Angles(0, 0, math.rad(rng:NextNumber(-12, 12))), Color3.fromRGB(116, 96, 72), Enum.Material.WoodPlanks) end
						elseif not lit and r >= 0.37 and r < 0.55 then
							-- shutters hanging open
							local sc = ({ Color3.fromRGB(60, 80, 62), Color3.fromRGB(96, 74, 52), Color3.fromRGB(70, 72, 76) })[rng:NextInteger(1, 3)]
							for _, sx in { -1, 1 } do S.P("Shutter", Vector3.new(0.8, 2.6, 0.1), wc * CFrame.new(sx * 1.25, 0, -0.25) * CFrame.Angles(0, math.rad(sx * rng:NextNumber(10, 50)), 0), sc, Enum.Material.WoodPlanks) end
						end
						if not lit then S.P("Mullion", Vector3.new(0.12, 2.6, 0.34), wc * CFrame.new(0, 0, -0.01), col:Lerp(Color3.new(1, 1, 1), 0.2), Enum.Material.Wood); S.P("Transom", Vector3.new(1.6, 0.12, 0.34), wc * CFrame.new(0, 0.5, -0.01), col:Lerp(Color3.new(1, 1, 1), 0.2), Enum.Material.Wood) end
						if o.Snow then S.P("SillSnow", Vector3.new(2.0, 0.14, 0.55), cf * CFrame.new(x, y - 1.22, -t / 2 - 0.15), Color3.fromRGB(232, 236, 244), Enum.Material.Snow).CastShadow = false end
						S.P("Lintel", Vector3.new(2.1, 0.35, 0.5), cf * CFrame.new(x, y + 1.5, -t / 2 - 0.1), col:Lerp(Color3.new(1, 1, 1), 0.12), mat)
						S.P("Sill", Vector3.new(2.1, 0.25, 0.6), cf * CFrame.new(x, y - 1.4, -t / 2 - 0.15), col:Lerp(Color3.new(1, 1, 1), 0.12), mat)
					end
				end
			end
		end
		if o.Ruined then
			S.rubble((cf * CFrame.new(rng:NextNumber(-w / 4, w / 4), 0, -2.5)).Position, math.min(5, w / 4), rng, col)
		elseif o.Holes and rng:NextNumber() < o.Holes then
			local hx, hy = rng:NextNumber(-w / 3, w / 3), rng:NextNumber(fh * 0.8, h - 3)
			local r = rng:NextNumber(1.2, 2.2)
			-- (a ragged breach, not a round porthole: an irregular dark hole built of overlapping angled chunks, the
			-- render knocked off round it to show the brick, and a faint soot smudge licking up the wall)
			for k = 1, 7 do
				local a = k / 7 * 6.28 + rng:NextNumber(-0.3, 0.3)
				local d = r * rng:NextNumber(0.1, 0.45)
				local s = r * rng:NextNumber(0.8, 1.2)
				S.P("ShellHole", Vector3.new(s, s * rng:NextNumber(0.6, 1), 0.06), cf * CFrame.new(hx + math.cos(a) * d, hy + math.sin(a) * d, -t / 2 - 0.04 - k * 0.002) * CFrame.Angles(0, 0, rng:NextNumber(0, 1.57)), Color3.fromRGB(22, 20, 18), Enum.Material.Slate).CastShadow = false
			end
			for k = 1, 9 do
				local a = k / 9 * 6.28 + rng:NextNumber(-0.25, 0.25)
				local d = r * rng:NextNumber(0.75, 1.05)
				local s = r * rng:NextNumber(0.5, 0.85)
				S.P("Brickwork", Vector3.new(s, s * rng:NextNumber(0.5, 0.9), 0.04), cf * CFrame.new(hx + math.cos(a) * d, hy + math.sin(a) * d, -t / 2 - 0.02 - k * 0.001) * CFrame.Angles(0, 0, rng:NextNumber(0, 1.57)), Color3.fromRGB(122, 76, 60):Lerp(col, rng:NextNumber(0, 0.3)), Enum.Material.Brick).CastShadow = false
			end
			local soot = S.P("Scorch", Vector3.new(r * 1.8, r * 2.6, 0.03), cf * CFrame.new(hx, hy + r * 1.1, -t / 2 - 0.015), Color3.fromRGB(56, 52, 48), Enum.Material.Concrete)
			soot.Transparency = 0.6; soot.CastShadow = false
			for _ = 1, 4 do S.P("Chip", Vector3.new(rng:NextNumber(0.4, 1), rng:NextNumber(0.2, 0.5), rng:NextNumber(0.4, 0.9)), cf * CFrame.new(hx + rng:NextNumber(-2, 2), 0.2, -t / 2 - rng:NextNumber(0.5, 2.5)) * CFrame.Angles(rng:NextNumber(0, 1), rng:NextNumber(0, 3), 0), col, mat) end
		end
		return h
	end
	-- a whole street side of facades along a line (from a to b, fronts facing `face`)
	function K.street(a, b, face, o)
		o = o or {}
		local d = b - a
		local L = d.Magnitude
		local x = 0
		while x < L - 6 do
			local w = math.min(L - x, rng:NextNumber(o.MinW or 12, o.MaxW or 22))
			local c = a + d.Unit * (x + w / 2)
			local cf = CFrame.lookAt(c, c + face)
			local oo = table.clone(o)
			oo.Floors = o.Floors or rng:NextInteger(o.FMin or 3, o.FMax or 5)
			oo.Col = (o.Cols and o.Cols[rng:NextInteger(1, #o.Cols)]) or o.Col
			oo.Ruined = o.Ruined and (rng:NextNumber() < (o.RuinK or 0.7))
			K.facade(cf, w, oo)
			x += w
		end
	end

	-- ===================================== gunnery =====================================
	K.GUN = { [75] = { SND.G75, 1 }, [76] = { SND.G76, 1 }, [85] = { SND.Tiger88, 1.05 }, [88] = { SND.Tiger88, 1 },
		[90] = { SND.Tiger88, 1.08 }, [105] = { SND.G122, 1.1 }, [122] = { SND.G122, 1 }, [128] = { SND.Tiger88b, 0.78 },
		[130] = { SND.G122, 0.9 }, [152] = { SND.G122, 0.8 }, [37] = { SND.G37, 1 }, [45] = { SND.G45, 1 }, [50] = { SND.G50, 1 } }
	-- fire a tank's gun: blast, report (heard from the camera's side), the hull rocks back; returns muzzle, dir
	function K.fire(T, cal, opts)
		opts = opts or {}
		local r = opts.Rig or T.Turret
		local mp, dir = T.muzzle(r)
		local k = opts.K or math.clamp(cal / 90, 0.5, 2.2)
		S.gunBlast(mp, dir, k, { Smoke = opts.Smoke or 0.6, Dust = opts.Dust or Color3.fromRGB(150, 136, 110), Shake = opts.Shake })
		local g = K.GUN[cal] or K.GUN[88]
		S.sound(g[1], mp, opts.Vol or 1.0, g[2] * (opts.Pitch or 1), false, opts.MinD or 300)
		if cal >= 122 or opts.Boom then S.sound(SND.Boom, mp, 0.6, 0.8, false, 400) end
		-- the report rolling back off the landscape
		if SND.Tail then task.delay(0.12, function() S.sound(SND.Tail, mp, math.clamp(cal / 120, 0.3, 0.9), 0.9 + rng:NextNumber(-0.06, 0.06), false, 600) end) end
		T.Shake = math.max(T.Shake, math.min(opts.Rock or math.clamp(cal / 120, 0.3, 1.0), 1.0))
		return mp, dir
	end
	-- a round flying from a to b (yields until it lands), then what it hits
	function K.shot(a, b, opts)
		opts = opts or {}
		S.tracer(a, b, opts.Col or Color3.fromRGB(255, 140, 80), opts.Speed or 600, opts.W or 0.3)
		if opts.Hit == "armour" then
			S.armourHit(b, opts.N or (a - b).Unit, (b - a).Unit, true)
			S.sound(SND.Clang, b, 0.8, 0.85, false, 400)
			S.sound(SND.Ric[rng:NextInteger(1, #SND.Ric)], b, 0.8, 1, false, 400)
		elseif opts.Hit == "ground" then
			S.geyser(b, opts.Dirt or Color3.fromRGB(110, 96, 74), opts.K or 1.2)
			S.sound(SND.Expl, b, 0.7, 1.1, false, 300)
		elseif opts.Hit == "he" then
			S.bigBlast(b, opts.K or 1, opts.Dirt or Color3.fromRGB(140, 124, 100))
			S.sound(SND.Expl2, b, 1, 0.9, false, 500); S.sound(SND.Tail, b, 0.6, 1, false, 700)
		end
	end
	-- one part burned out: paint (texture, painted surface) gone, matte soot-black / burnt-brown steel
	local TS = game:GetService("TweenService")
	local CHAR_MARK = { Mark = 1, Petal = 1, Scratch = 1, Spall = 1, Link = 1, Slag = 1, HoleRim = 1 }
	local function burnPart(d)
		if not d.Parent then return end
		local burnt = Color3.fromRGB(30, 28, 26):Lerp(Color3.fromRGB(62, 52, 44), rng:NextNumber(0, 0.6))
		if rng:NextNumber() < 0.06 then burnt = Color3.fromRGB(62, 42, 31):Lerp(Color3.fromRGB(42, 32, 26), rng:NextNumber()) end
		local sa = d:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
		if d:IsA("MeshPart") then pcall(function() d.TextureID = "" end) end
		d.Material = Enum.Material.Slate; d.Reflectance = 0
		TS:Create(d, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { Color = burnt }):Play()
	end
	-- a burn that spreads from `from` over the whole model in about `dur` seconds: each part darkens (paint
	-- blistering, its texture tinted down) and then, a second or two later, burns black
	function K.charSpread(model, from, dur)
		if not model then return end
		model:SetAttribute("Charred", true)
		dur = dur or 6
		local list = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and not CHAR_MARK[d.Name] and d.Transparency < 1 then table.insert(list, { d, (d.Position - from).Magnitude }) end
		end
		local far = 0.01
		for _, e in list do far = math.max(far, e[2]) end
		for _, e in list do
			local d = e[1]
			local t0 = (e[2] / far) ^ 0.8 * dur + rng:NextNumber(0, dur * 0.15)
			task.delay(t0, function()
				if not d.Parent then return end
				local sa = d:FindFirstChildOfClass("SurfaceAppearance"); if sa then pcall(function() TS:Create(sa, TweenInfo.new(1.4), { Color = Color3.fromRGB(110, 96, 84) }):Play() end) end
				for _, t in d:GetChildren() do if t:IsA("Texture") or t:IsA("Decal") then pcall(function() TS:Create(t, TweenInfo.new(1.4), { Color3 = Color3.fromRGB(90, 80, 70) }):Play() end) end end
				TS:Create(d, TweenInfo.new(1.4, Enum.EasingStyle.Quad), { Color = d.Color:Lerp(Color3.fromRGB(40, 34, 30), 0.55) }):Play()
				task.delay(1.3 + rng:NextNumber(0, 1.2), function() burnPart(d) end)
			end)
		end
	end
	-- a burnt-out / scorched look: darken colours and tint the textures (k 0..1)
	function K.char(model, k)
		if model then model:SetAttribute("Charred", true) end
		k = k or 0.7
		local MARK = { Mark = 1, Petal = 1, Scratch = 1, Spall = 1, Link = 1, Slag = 1, HoleRim = 1 }
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") and not MARK[d.Name] and d.Transparency < 1 then
				-- soot-black steel, here and there gone to the dull rust-brown of a burned-out hull
				local burnt = Color3.fromRGB(30, 28, 26):Lerp(Color3.fromRGB(62, 52, 44), rng:NextNumber(0, 0.6))
				if rng:NextNumber() < 0.06 then burnt = Color3.fromRGB(62, 42, 31):Lerp(Color3.fromRGB(42, 32, 26), rng:NextNumber()) end
				if k >= 0.5 then
					-- the paint is burned off: no texture, no painted surface left, matte and charred (not shiny metal)
					local sa = d:FindFirstChildOfClass("SurfaceAppearance"); if sa then sa:Destroy() end
					if d:IsA("MeshPart") then pcall(function() d.TextureID = "" end) end
					-- (Slate, not Metal: metal's sheen catches the sky and edges a burnt hull in pale blue)
					d.Material = Enum.Material.Slate; d.Reflectance = 0
					d.Color = burnt
				else
					d.Color = d.Color:Lerp(burnt, k)
				end
			elseif d:IsA("SurfaceAppearance") then pcall(function() d.Color = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(46, 40, 36), k) end)
			elseif (d:IsA("Texture") or d:IsA("Decal")) and d.Parent and not MARK[d.Parent.Name] then
				pcall(function() d.Color3 = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(50, 44, 40), k) end)
				if d:IsA("Decal") then d.Transparency = math.max(d.Transparency, 0.5 * k) end
			end
		end
	end
	-- a round that hits a tank and BOUNCES: from a gun at `from` (its blast if opts.Blast), the tracer, sparks off the
	-- plate at the real strike point, the scar, the ricochet spinning away. aimLocal is in T.Base space. (non-blocking)
	function K.bounce(T, from, aimLocal, opts)
		opts = opts or {}
		local aim = (T.Base * CFrame.new(aimLocal)).Position
		if opts.Blast ~= false then
			S.gunBlast(from, (aim - from).Unit, opts.K or 0.7, { Smoke = 0.5, Dust = opts.Dust or Color3.fromRGB(130, 120, 100), Shake = false })
			local g = K.GUN[opts.Cal or 75] or K.GUN[75]
			S.sound(g[1], from, opts.Vol or 0.8, g[2], false, 300)
		end
		task.spawn(function()
			local h = S.strike(T.Model, from, aim)
			local hit = h and h.Position or aim
			S.tracer(from, hit, Color3.fromRGB(255, 150, 90), opts.Speed or 600, 0.25)
			local n = h and h.Normal or (from - aim).Unit
			local inc = (hit - from).Unit
			-- (sized to the tank: a hit on a big cutscene model needs a bigger flash and scar to read at all)
			local sc = opts.Scale or math.clamp(math.max(T.Size.X, T.Size.Z) / 8, 0.9, 2.2)
			S.armourHit(hit, n, inc, true, sc)
			if h then S.scar(hit, n, h.Instance, inc, sc) end
			-- what the round leaves in the plate: a dent (opts.Dent), or the round itself stuck fast (opts.Stick)
			if h and (opts.Dent or opts.Stick) then K.dent(hit, n, h.Instance, inc, sc * (opts.Cal or 50) / 50) end
			if h and opts.Stick then K.stuck(hit, n, h.Instance, inc, (opts.Cal or 50) / 50 * sc) end
			if opts.Stick then return end
			S.sound(SND.Clang, hit, 1, 0.75 + rng:NextNumber(-0.1, 0.1), false, 300)
			S.sound(SND.Ric[rng:NextInteger(1, #SND.Ric)], hit, 1, 1, false, 300)
			S.sound(SND.HeavyHit, hit, 0.5, 1.2, false, 200)
			T.Shake = math.max(T.Shake, opts.Rock or 0.35)
			local out = (inc - 2 * inc:Dot(n) * n + Vector3.new(rng:NextNumber(-0.2, 0.2), 0.45, 0)).Unit
			S.tracer(hit, hit + out * 120, Color3.fromRGB(255, 170, 110), 380, 0.16)
		end)
	end
	-- ride a set of parts on the part they were stuck to (it moves with the tank)
	local function rideOn(part, made)
		local rels = {}
		for _, m in made do rels[m] = part.CFrame:ToObjectSpace(m.CFrame) end
		S.every(function() if part.Parent then for m, r in rels do if m.Parent then m.CFrame = part.CFrame * r end end end end)
	end
	-- a dent where a round struck and glanced off: the plate pushed in (a dark shadowed hollow), a lip of
	-- displaced steel round it, and a bright scrape of bare metal running the way the round went
	function K.dent(pos, n, part, inc, s)
		-- (a 50 mm round leaves a dent a hand across: kept small, whatever the model's scale)
		s = math.clamp((s or 1) * 0.75, 0.6, 1.2)
		local base = CFrame.lookAt(pos + n * 0.015, pos + n * 2)        -- (looks out of the plate: -Z = out)
		local made = {}
		local steel = part and part.Color or Color3.fromRGB(70, 74, 66)
		-- the hollow: concentric discs, darker toward the middle (shading reads as depth)
		for i, k in { 1, 0.7, 0.42 } do
			local d = S.P("Dent", Vector3.new(0.02, 0.5 * s * k, 0.5 * s * k), base * CFrame.new(0, 0, -0.004 * i) * CFrame.Angles(0, math.rad(90), 0),
				steel:Lerp(Color3.fromRGB(12, 11, 10), 0.35 + i * 0.18), Enum.Material.Metal, Enum.PartType.Cylinder)
			d.CastShadow = false; table.insert(made, d)
		end
		-- the lip: a few ragged slivers of upset metal on the side the round came from (not a neat ring - that read
		-- as a gear wheel), the plate's own colour with a little bare steel showing
		local r = 0.24 * s
		local from = math.atan2(-inc:Dot(base.UpVector), -inc:Dot(base.RightVector))
		for k = 1, 5 do
			local a = from + rng:NextNumber(-1.3, 1.3)
			local l = S.P("DentLip", Vector3.new(0.045 * s * rng:NextNumber(0.7, 1.3), 0.03 * s, 0.09 * s * rng:NextNumber(0.6, 1.4)),
				base * CFrame.new(math.cos(a) * r, math.sin(a) * r, -0.012 * s) * CFrame.Angles(0, 0, a + rng:NextNumber(-0.4, 0.4)),
				steel:Lerp(Color3.fromRGB(120, 114, 104), 0.3), Enum.Material.Metal)
			l.CastShadow = false; table.insert(made, l)
		end
		-- the scrape: bare steel, along the round's path as it skidded across the face
		local along = (inc - n * inc:Dot(n))
		if along.Magnitude > 0.05 then
			along = along.Unit
			local len = 0.55 * s
			local c = pos + n * 0.02 + along * len * 0.5
			local sc = S.P("Scrape", Vector3.new(0.07 * s, 0.012, len), CFrame.lookAt(c, c + along, n), Color3.fromRGB(128, 122, 112), Enum.Material.Metal)
			sc.CastShadow = false; table.insert(made, sc)
		end
		if part then rideOn(part, made) end
		return made
	end
	-- a round that didn't get through and didn't bounce: lodged in the armour, its base sticking out of the plate
	-- (KV-1s came back from 1941 with German shells still stuck in them). Steel body, copper driving band,
	-- a ring of cracked, scorched plate round it.
	function K.stuck(pos, n, part, inc, s)
		s = s or 1
		local back = -inc.Unit                                             -- (out along the way it came in)
		local dia, out = 0.16 * s, 0.32 * s
		local made = {}
		local c = pos + back * out * 0.5 - back * 0.04
		local body = S.P("StuckShell", Vector3.new(out, dia, dia), CFrame.lookAt(c, c + back) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(64, 60, 54), Enum.Material.Metal, Enum.PartType.Cylinder)
		table.insert(made, body)
		local band = S.P("StuckBand", Vector3.new(0.04 * s, dia * 1.06, dia * 1.06), CFrame.lookAt(pos + back * out * 0.72, pos + back * 2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(176, 104, 60), Enum.Material.Metal, Enum.PartType.Cylinder)
		table.insert(made, band)
		local baseCap = S.P("StuckBase", Vector3.new(0.02, dia * 0.92, dia * 0.92), CFrame.lookAt(pos + back * (out - 0.04), pos + back * 2) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(40, 38, 34), Enum.Material.Metal, Enum.PartType.Cylinder)
		table.insert(made, baseCap)
		-- the plate round it: a scorched ring and radial cracks
		local pb = CFrame.lookAt(pos + n * 0.012, pos + n * 2)
		local ring = S.P("StuckScorch", Vector3.new(0.02, dia * 3.2, dia * 3.2), pb * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(28, 24, 22), Enum.Material.Slate, Enum.PartType.Cylinder)
		ring.Transparency = 0.25; table.insert(made, ring)
		for k = 1, 5 do
			local a = k / 5 * math.pi * 2 + rng:NextNumber(-0.3, 0.3)
			local L = dia * rng:NextNumber(1.4, 2.6)
			local cr = S.P("Crack", Vector3.new(0.025 * s, 0.025 * s, L), pb * CFrame.Angles(0, 0, a) * CFrame.new(0, dia * 0.6 + L * 0.0, -0.01) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.new(0, 0, -L / 2), Color3.fromRGB(18, 16, 14), Enum.Material.Slate)
			table.insert(made, cr)
		end
		for _, m in made do m.CastShadow = false end
		-- it glows for a moment where it went in, then cools
		local glow = S.P("StuckGlow", Vector3.new(0.03, dia * 1.5, dia * 1.5), pb * CFrame.new(0, 0, -0.005) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(255, 150, 60), Enum.Material.Neon, Enum.PartType.Cylinder)
		table.insert(made, glow)
		game:GetService("TweenService"):Create(glow, TweenInfo.new(1.8, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
		S.sound(SND.HeavyHit, pos, 1, 0.8, false, 250)
		if part then rideOn(part, made) end
		return made
	end
	-- a tank hit and brewing up (the turret flung off)
	function K.kill(T, gy) S.brewUp(T, gy, rng) end
	-- a tank knocked out without exploding: a flash, a hole, smoke pouring out, the crew's hatch flies
	function K.knock(T, at)
		if S.penetrate then pcall(S.penetrate, T) end
		local p = at or (T.Base.Position + Vector3.new(0, T.Size.Y * 0.5, 0))
		S.impact(p, (S.camCF.Position - p).Unit, true)
		S.flash(p, 6, Color3.fromRGB(255, 200, 130), 0.2)
		S.sound(SND.HeavyHit, p, 1, 0.9, false, 400); S.sound(SND.Expl, p, 0.6, 1.1, false, 400)
		for _, part in T.Model:GetDescendants() do if part:IsA("BasePart") and part.Name ~= "Link" then part.Color = part.Color:Lerp(Color3.fromRGB(30, 28, 26), 0.45) end end
		local sm = S.smoke(T.Base.Position + Vector3.new(0, T.Size.Y, 0), 0, 3, Color3.fromRGB(26, 24, 22), 6, 10, Vector3.new(0.1, 1, 0), 15); sm.Rate = 6; sm.Enabled = true
		local fk = sm.Parent:Clone(); sm.Parent:Destroy(); fk.Parent = S.folder; fk:FindFirstChildOfClass("ParticleEmitter").Enabled = true
		local f = S.fire(T.Base.Position + Vector3.new(0, T.Size.Y * 0.8, 0), 0, 1.2, 4, 0.7, Vector3.yAxis, 25); f.Rate = 12; f.Enabled = true
		T.Dead = true
		return fk
	end
	-- a tank on a path: K.drive(T, fn(s) -> CFrame, speed) ; returns ctl { s, v, want, stop() }
	function K.drive(T, path, v)
		local c = { s = 0, v = v or 4, want = v or 4, acc = 3, on = true }
		T.__drv = c
		local snd = false
		c.stop = S.every(function(dt)
			if not c.on then return end
			c.v += math.clamp(c.want - c.v, -c.acc * 2 * dt, c.acc * dt)
			c.s += c.v * dt
			T.place(path(c.s))
			-- (a driven tank always gets its own engine and track clatter, unless the scene gave it one)
			if not snd then
				snd = true
				task.defer(function()
					if T.Dead then return end
					if not T.__eng then K.engine(T, K.engineId(T), c, 0.55) end
					-- dust (or powder snow) kicked up behind the tracks, and exhaust smoke puffing off the engine deck
					if not T.__dust then
						T.__dust = true
						local d = S.smoke(T.Base.Position, 0, math.max(1.2, T.Size.X * 0.45), K.dustCol or Color3.fromRGB(170, 156, 130), 1.5, 3.5, Vector3.new(0, 0.5, 1), 50)
						local dk = d.Parent:Clone(); d.Parent:Destroy(); dk.Parent = S.folder
						local de = dk:FindFirstChildOfClass("ParticleEmitter"); de.Enabled = true; de.Rate = 0
						de.Transparency = S.NS(0, 0.55, 0.5, 0.8, 1, 1); de.Drag = 1.5
						local x = S.smoke(T.Base.Position, 0, 0.7, Color3.fromRGB(60, 58, 56), 2, 2.5, Vector3.new(0, 1, 0.4), 25)
						local xk = x.Parent:Clone(); x.Parent:Destroy(); xk.Parent = S.folder
						local xe = xk:FindFirstChildOfClass("ParticleEmitter"); xe.Enabled = true; xe.Rate = 0
						xe.Transparency = S.NS(0, 0.5, 1, 1)
						S.every(function()
							if not dk.Parent then return end
							if T.Dead then de.Rate = 0; xe.Rate = 0; return end
							local vv = math.abs((T.__drv and T.__drv.v) or 0)
							dk.CFrame = T.Base * CFrame.new(0, 0.5, T.Size.Z * 0.5)
							xk.CFrame = T.Base * CFrame.new(T.Size.X * 0.25, T.Size.Y * 0.7, T.Size.Z * 0.42)
							de.Rate = math.min(30, vv * 4)
							xe.Rate = 3 + math.min(10, vv * 2)
						end)
					end
					if not T.__trk then
						local t = S.sound(K.ENG.Tracks, T.Base.Position, 0, 0.85 + rng:NextNumber(-0.05, 0.05), true, 35)
						T.__trk = t
						S.every(function()
							if not t.Parent then return end
							if T.Dead then t.Volume = 0; return end
							t.Parent.CFrame = CFrame.new(T.Base.Position)
							local vv = math.abs((T.__drv and T.__drv.v) or 0)
							t.Volume = math.min(1, vv / 3) * 0.45 * S.vol
							t.PlaybackSpeed = 0.7 + math.min(vv, 8) * 0.05
						end)
					end
				end)
			end
		end)
		return c
	end
	function K.line(a, b) -- a straight path from a to b (world Vector3s), facing along it
		local d = (b - a).Unit
		return function(s) local p = a + d * s; return CFrame.lookAt(p, p + d) end
	end
	-- an engine that follows a driver's speed (looped sound placed on the tank)
	-- an engine that sounds like it's working: it idles with a slight lope when the vehicle is stopped, revs up
	-- (pitch and volume) while it accelerates, settles at cruising speed, and drops off as it slows. Speed and
	-- acceleration come from the vehicle's own movement (or its drive controller `c` when there is one).
	-- `s`: an engine sound the scene already placed, to animate instead of making a new one.
	function K.engine(T, id, c, vol, s)
		s = s or S.sound(id, T.Base.Position, vol or 0.6, 0.9, true, 60)
		T.__eng = s
		local base = vol or (s.Volume / math.max(S.vol, 0.01)) or 0.6
		local last, sv, sa = T.Base.Position, 0, 0
		local ph = math.random() * 6
		S.every(function(dt)
			if not s.Parent then return end
			if T.Dead then s.Volume = 0; return end
			local p = T.Base.Position
			if s.Parent:IsA("BasePart") then s.Parent.CFrame = CFrame.new(p) end
			local raw = dt > 0 and (p - last).Magnitude / dt or 0
			last = p
			local v = (c and c.v) and math.abs(c.v) or raw
			local prev = sv
			sv += (v - sv) * math.min(1, dt * 4)
			local acc = dt > 0 and (sv - prev) / dt or 0
			sa += (acc - sa) * math.min(1, dt * 3)
			local rev = math.clamp(sa, -2, 3)
			local idle = math.sin(os.clock() * 7 + ph) * 0.012 + math.sin(os.clock() * 1.3 + ph) * 0.01
			local pitch = 0.8 + math.min(sv, 10) * 0.035 + math.max(0, rev) * 0.07 - math.max(0, -rev) * 0.035 + idle
			s.PlaybackSpeed = pitch * (0.35 + 0.65 * (S.timeScale or 1))
			s.Volume = base * (0.5 + math.min(sv, 6) * 0.07 + math.max(0, rev) * 0.14) * S.vol
		end)
		return s
	end
	-- turn a turret toward a point at a rate, each frame until done (non-blocking)
	function K.traverse(T, pt, rate, rig)
		local r = rig or T.Turret
		if not r then return end
		local done = false
		local stop
		-- a casemate gun (limited arc): if the target is outside it, the driver swings the WHOLE vehicle round
		-- on its tracks (one track forward, one back) until the gun can bear - the way they really aimed
		local L = (r == T.Turret) and T.Lim
		local pivoting = false
		if L and L[1] and not (T.__drv and math.abs(T.__drv.v or 0) > 0.2) then
			local function need()
				local p = typeof(pt) == "function" and pt() or pt
				local l = T.Base:PointToObjectSpace(p)
				return math.atan2(-l.X, -l.Z)
			end
			if math.abs(need()) > math.rad(math.min(L[1], L[2]) * 0.8) then
				pivoting = true
				local rev = T.__eng and T.__eng.PlaybackSpeed
				local grind = S.sound(K.ENG.Tracks, T.Base.Position, 0.55, 0.6, true, 50)
				if T.__eng then T.__eng.PlaybackSpeed = (rev or 1) * 1.25 end
				local dust = S.smoke(T.Base.Position, 0, math.max(1.2, T.Size.X * 0.4), K.dustCol or Color3.fromRGB(150, 140, 116), 2, 2.5, Vector3.yAxis, 70)
				dust.Rate = 10; dust.Enabled = true
				local pstop
				pstop = S.every(function(dt)
					local a = need()
					local step = math.clamp(a, -0.3 * dt, 0.3 * dt)
					T.Base = CFrame.new(T.Base.Position) * CFrame.Angles(0, step, 0) * T.Base.Rotation
					if T.__carry then for _, c in T.__carry do if c[1].Parent then c[1]:PivotTo(T.Base * c[2]) end end end
					dust.Parent.CFrame = CFrame.new(T.Base.Position)
					T.Shake = math.max(T.Shake or 0, 0.08)
					T.place()
					if math.abs(a) < math.rad(0.6) then
						pivoting = false; pstop()
						if grind.Parent then grind:Stop() end
						dust.Enabled = false
						if T.__eng and rev then T.__eng.PlaybackSpeed = rev end
					end
				end)
			end
		end
		stop = S.every(function(dt)
			local w = T.aimYaw(r, typeof(pt) == "function" and pt() or pt)
			if T.turn(r, w, rate or 0.5, dt) and not pivoting then done = true end
			local p = T.aimPitch(r, typeof(pt) == "function" and pt() or pt)
			r.Pitch += math.clamp(p - r.Pitch, -0.2 * dt, 0.2 * dt)
			T.place()
		end)
		return function() return done end, stop
	end

	-- ===================================== soldiers =====================================
	-- a soldier made from the player's own avatar: clothes, hair and accessories stripped, a plain uniform and a
	-- steel helmet. nation: "US" | "SU" | "DE" | "GB"
	K.UNIFORM = {
		US = { Tunic = Color3.fromRGB(106, 98, 70), Legs = Color3.fromRGB(96, 88, 62), Helmet = Color3.fromRGB(78, 82, 58), Shape = "US" },
		SU = { Tunic = Color3.fromRGB(122, 112, 80), Legs = Color3.fromRGB(110, 100, 72), Helmet = Color3.fromRGB(70, 82, 56), Shape = "SU" },
		DE = { Tunic = Color3.fromRGB(86, 90, 80), Legs = Color3.fromRGB(78, 82, 74), Helmet = Color3.fromRGB(74, 78, 72), Shape = "DE" },
		TK = { Tunic = Color3.fromRGB(30, 30, 32), Legs = Color3.fromRGB(28, 28, 30), Helmet = Color3.fromRGB(26, 26, 28), Shape = "Cap" },
		TKUS = { Tunic = Color3.fromRGB(132, 116, 82), Legs = Color3.fromRGB(92, 92, 68), Helmet = Color3.fromRGB(78, 62, 44), Shape = "None" },
		WK = { Tunic = Color3.fromRGB(66, 64, 60), Legs = Color3.fromRGB(52, 52, 54), Helmet = Color3.fromRGB(48, 46, 44), Shape = "Cap" },
	}
	-- a US tank crewman: the fibre-and-leather tanker's helmet with its padded ridges, earphones in the ear flaps,
	-- goggles pushed up on the brow and a throat mike; the zip-front tanker's jacket with knitted collar, cuffs and
	-- waistband, HBT coverall trousers, a pistol belt with a shoulder holster strap. (welded to the avatar's parts)
	function K.tanker(cf, height, opts)
		opts = opts or {}
		local A = K.soldier(cf, height, "TKUS")
		if not A then return nil end
		local m = A.Model
		local KNIT, LEATHER, BRASSC, WEB = Color3.fromRGB(70, 64, 50), Color3.fromRGB(70, 50, 34), Color3.fromRGB(180, 150, 80), Color3.fromRGB(118, 108, 78)
		local function piece(on, size, off, col, mat, shape)
			local part = m:FindFirstChild(on); if not part then return end
			local p = Instance.new("Part"); p.Name = "Kit"; p.Size = size; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
			p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.Anchored = false; p.CastShadow = true
			if shape then p.Shape = shape end
			p.CFrame = part.CFrame * off
			local w = Instance.new("WeldConstraint"); w.Part0 = part; w.Part1 = p; w.Parent = p
			p.Parent = m
			return p
		end
		local Z90 = CFrame.Angles(0, 0, math.rad(90))
		local head = m:FindFirstChild("Head")
		if head then
			local hs = head.Size
			local D = math.max(hs.X, hs.Z)
			local HC = Color3.fromRGB(74, 58, 40)
			-- the helmet shell and its rolled padding ridges front to back over the crown, and round the rim
			piece("Head", Vector3.new(D * 1.16, D * 0.9, D * 1.18), CFrame.new(0, hs.Y * 0.3, 0.02), HC, Enum.Material.Leather, Enum.PartType.Ball)
			-- (the padded ridges: long rolls over the crown, just proud of the shell)
			-- (one central padded roll over the crown, front to back)
			piece("Head", Vector3.new(D * 0.22, D * 0.96, D * 1.2), CFrame.new(0, hs.Y * 0.31, 0.02), HC:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.Leather, Enum.PartType.Ball)
			piece("Head", Vector3.new(D * 0.12, D * 1.2, D * 1.22), CFrame.new(0, hs.Y * 0.18, 0.02) * Z90, LEATHER, Enum.Material.Leather, Enum.PartType.Cylinder)
			-- ear flaps with the earphone cups, the chin strap
			for _, sx in { -1, 1 } do
				piece("Head", Vector3.new(D * 0.12, hs.Y * 0.62, D * 0.46), CFrame.new(sx * D * 0.55, -hs.Y * 0.02, 0.05), LEATHER, Enum.Material.Leather)
				piece("Head", Vector3.new(D * 0.14, D * 0.3, D * 0.3), CFrame.new(sx * D * 0.62, -hs.Y * 0.02, 0.05) * Z90, Color3.fromRGB(30, 30, 30), Enum.Material.Plastic, Enum.PartType.Cylinder)
			end
			piece("Head", Vector3.new(D * 1.1, D * 0.05, D * 0.08), CFrame.new(0, -hs.Y * 0.42, -D * 0.12) * CFrame.Angles(math.rad(-20), 0, 0), LEATHER, Enum.Material.Leather)
			-- goggles up on the brow: a band, two framed lenses
			if opts.Goggles ~= false then
				piece("Head", Vector3.new(D * 0.1, D * 1.18, D * 1.2), CFrame.new(0, hs.Y * 0.36, 0.02) * Z90, Color3.fromRGB(40, 36, 30), Enum.Material.Fabric, Enum.PartType.Cylinder)
				for _, sx in { -1, 1 } do
					piece("Head", Vector3.new(D * 0.1, D * 0.3, D * 0.3), CFrame.new(sx * D * 0.19, hs.Y * 0.4, -D * 0.56) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(60, 56, 46), Enum.Material.Metal, Enum.PartType.Cylinder)
					local l = piece("Head", Vector3.new(D * 0.04, D * 0.24, D * 0.24), CFrame.new(sx * D * 0.19, hs.Y * 0.4, -D * 0.61) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(150, 170, 160), Enum.Material.Glass, Enum.PartType.Cylinder)
					if l then l.Reflectance = 0.3; l.Transparency = 0.2 end
				end
			end
			-- the throat mike on its strap, its lead dropping to the jacket
			piece("Head", Vector3.new(D * 0.05, D * 0.9, D * 0.9), CFrame.new(0, -hs.Y * 0.58, 0) * Z90, Color3.fromRGB(30, 30, 28), Enum.Material.Fabric, Enum.PartType.Cylinder)
			for _, sx in { -1, 1 } do piece("Head", Vector3.new(D * 0.12, D * 0.12, D * 0.08), CFrame.new(sx * D * 0.16, -hs.Y * 0.58, -D * 0.44), Color3.fromRGB(26, 26, 24), Enum.Material.Plastic) end
		end
		-- the jacket: knit collar and waistband, a zip, slash pockets; knit cuffs on the sleeves
		local ut = m:FindFirstChild("UpperTorso") or m:FindFirstChild("Torso")
		if ut then
			local t = ut.Size
			piece(ut.Name, Vector3.new(t.X * 0.62, t.Y * 0.1, t.Z * 1.06), CFrame.new(0, t.Y * 0.47, 0), KNIT, Enum.Material.Fabric)
			piece(ut.Name, Vector3.new(t.X * 0.05, t.Y * 0.9, t.Z * 0.04), CFrame.new(t.X * 0.04, 0, -t.Z * 0.52), Color3.fromRGB(150, 130, 80), Enum.Material.Metal)
			for _, sx in { -1, 1 } do
				piece(ut.Name, Vector3.new(t.X * 0.04, t.Y * 0.3, t.Z * 0.03), CFrame.new(sx * t.X * 0.25, -t.Y * 0.12, -t.Z * 0.52) * CFrame.Angles(0, 0, math.rad(sx * 18)), Color3.fromRGB(96, 84, 58), Enum.Material.Fabric)
			end
			-- the shoulder-holster strap across the chest
			piece(ut.Name, Vector3.new(t.X * 1.2, t.Y * 0.08, t.Z * 1.08), CFrame.new(0, t.Y * 0.05, 0) * CFrame.Angles(0, 0, math.rad(38)), LEATHER, Enum.Material.Leather)
		end
		local lt = m:FindFirstChild("LowerTorso")
		if lt then
			local t = lt.Size
			piece("LowerTorso", Vector3.new(t.X * 1.06, t.Y * 0.4, t.Z * 1.08), CFrame.new(0, t.Y * 0.32, 0), KNIT, Enum.Material.Fabric)
			piece("LowerTorso", Vector3.new(t.X * 1.08, t.Y * 0.22, t.Z * 1.1), CFrame.new(0, -t.Y * 0.1, 0), WEB, Enum.Material.Fabric)
			piece("LowerTorso", Vector3.new(t.X * 0.16, t.Y * 0.18, t.Z * 0.06), CFrame.new(0, -t.Y * 0.1, -t.Z * 0.56), BRASSC, Enum.Material.Metal)
			piece("LowerTorso", Vector3.new(t.X * 0.22, t.Y * 0.9, t.Z * 0.5), CFrame.new(t.X * 0.6, -t.Y * 0.4, 0), LEATHER, Enum.Material.Leather)
		end
		for _, n in { "LeftLowerArm", "RightLowerArm" } do
			local a = m:FindFirstChild(n)
			if a then piece(n, Vector3.new(a.Size.X * 1.1, a.Size.Y * 0.22, a.Size.Z * 1.1), CFrame.new(0, -a.Size.Y * 0.38, 0), KNIT, Enum.Material.Fabric) end
		end
		-- trouser cargo pockets, boots and leggings
		for _, n in { "LeftUpperLeg", "RightUpperLeg" } do
			local a = m:FindFirstChild(n)
			if a then piece(n, Vector3.new(a.Size.X * 1.06, a.Size.Y * 0.3, a.Size.Z * 0.5), CFrame.new((n:find("Left") and -1 or 1) * a.Size.X * 0.1, -a.Size.Y * 0.05, -a.Size.Z * 0.1), Color3.fromRGB(86, 86, 62), Enum.Material.Fabric) end
		end
		for _, n in { "LeftLowerLeg", "RightLowerLeg" } do
			local a = m:FindFirstChild(n)
			if a then piece(n, Vector3.new(a.Size.X * 1.12, a.Size.Y * 0.45, a.Size.Z * 1.12), CFrame.new(0, -a.Size.Y * 0.25, 0), Color3.fromRGB(70, 52, 36), Enum.Material.Leather) end
		end
		-- the clothes: fabric, not plastic
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "Kit" and d.Name ~= "HumanoidRootPart" and d.Name ~= "Head" and not d.Name:find("Hand") then d.Material = Enum.Material.Fabric end
		end
		return A
	end
	S.kitSoldier = function(...) return K.soldier(...) end
	function K.soldier(cf, height, nation)
		local char = S.ctx.Character
		local A = S.actor(cf, height or 3, char)
		if not A then return nil end
		local u = K.UNIFORM[nation or "US"] or K.UNIFORM.US
		local m = A.Model
		for _, d in m:GetDescendants() do
			if d:IsA("Accessory") or d:IsA("Shirt") or d:IsA("Pants") or d:IsA("ShirtGraphic") or d:IsA("BodyColors") or d:IsA("WrapLayer") then d:Destroy() end
		end
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
				local n = d.Name
				if n:find("Torso") or n:find("Arm") then d.Color = u.Tunic
				elseif n:find("Leg") or n:find("Foot") then d.Color = n:find("Foot") and Color3.fromRGB(46, 38, 30) or u.Legs
				elseif n:find("Hand") then d.Color = Color3.fromRGB(196, 160, 130) end
				if d:IsA("MeshPart") and n ~= "Head" then pcall(function() d.TextureID = "" end) end
				local sa = d:FindFirstChildOfClass("SurfaceAppearance"); if sa and n ~= "Head" then sa:Destroy() end
			end
		end
		local head = m:FindFirstChild("Head")
		if head then
			head.Color = Color3.fromRGB(200, 160, 128)
			-- (no cartoon grin on a man under fire: the avatar's face decal comes off, and a plain set face goes on -
			-- two dark eyes under a brow line, like the battlefield infantry read at a distance)
			for _, d in head:GetChildren() do if d:IsA("Decal") or d:IsA("SurfaceAppearance") or d:IsA("FaceControls") then d:Destroy() end end
			-- (a dynamic head has its face painted into the mesh's own texture)
			if head:IsA("MeshPart") then pcall(function() head.TextureID = "" end) end
			local hs0 = head.Size
			local function fp(size, off, col)
				local p = Instance.new("Part"); p.Size = size; p.Color = col; p.Material = Enum.Material.SmoothPlastic
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = false
				p.CFrame = head.CFrame * off
				local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = p; w.Parent = p
				p.Parent = m
			end
			for _, sx in { -1, 1 } do
				fp(Vector3.new(hs0.X * 0.1, hs0.Y * 0.07, 0.02), CFrame.new(sx * hs0.X * 0.17, hs0.Y * 0.06, -hs0.Z * 0.5), Color3.fromRGB(40, 30, 26))
				fp(Vector3.new(hs0.X * 0.17, hs0.Y * 0.035, 0.02), CFrame.new(sx * hs0.X * 0.17, hs0.Y * 0.15, -hs0.Z * 0.5) * CFrame.Angles(0, 0, math.rad(-sx * 6)), Color3.fromRGB(70, 52, 40))
			end
			fp(Vector3.new(hs0.X * 0.18, hs0.Y * 0.025, 0.02), CFrame.new(0, -hs0.Y * 0.2, -hs0.Z * 0.5), Color3.fromRGB(120, 80, 66))
		end
		-- (a fighting soldier is dressed by the same Outfitter as the battlefield infantry: the real uniform, web
		-- gear, pouches, kit and helmet of his army - not a recoloured avatar with a dome on its head)
		local DRESS = { US = "US", SU = "USSR", DE = "Germany" }
		if DRESS[nation or "US"] and m:FindFirstChild("UpperTorso") then
			local okO, Out = pcall(require, game.ReplicatedStorage.Squads:FindFirstChild("Outfitter"))
			if okO and Out and Out.Dress then
				local okD = pcall(Out.Dress, m, DRESS[nation or "US"])
				if okD then
					for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.CanQuery = false end end
					return A
				end
			end
		end
		if head then
			local hs = head.Size
			local function piece(size, off, shape, col)
				local p = Instance.new("Part"); p.Size = size; p.Color = col or u.Helmet; p.Material = Enum.Material.SmoothPlastic
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.Anchored = false
				if shape then p.Shape = shape end
				p.CFrame = head.CFrame * off
				local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = p; w.Parent = p
				p.Parent = m
				return p
			end
			local D = math.max(hs.X, hs.Z)
			-- a real helmet mesh where there is one (the same M35 / SSh-40 the battlefield infantry wear)
			local HM = game.ReplicatedStorage:FindFirstChild("Squads") and game.ReplicatedStorage.Squads:FindFirstChild("HelmetMeshes")
			local meshName = (u.Shape == "DE" and "M35") or (u.Shape == "SU" and "SSh40") or nil
			local src = HM and meshName and HM:FindFirstChild(meshName)
			if src then
				local p = src:Clone(); p.Color = u.Helmet; p.Material = Enum.Material.SmoothPlastic
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.Anchored = false
				if meshName == "M35" then p.Size = Vector3.new(D * 1.78, D * 0.98, D * 1.52); p.CFrame = head.CFrame * CFrame.new(0, hs.Y * 0.27, D * 0.1) * CFrame.Angles(0, math.rad(-90), 0)
				else p.Size = Vector3.new(D * 1.56, D * 1.02, D * 1.5); p.CFrame = head.CFrame * CFrame.new(0, hs.Y * 0.33, D * 0.03) * CFrame.Angles(0, math.rad(-90), 0) end
				local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = p; w.Parent = p
				p.Parent = m
				if meshName == "SSh40" then piece(Vector3.new(D * 0.18, D * 0.18, 0.03), CFrame.new(0, hs.Y * 0.44, -D * 0.53) * CFrame.Angles(math.rad(-34), 0, 0), nil, Color3.fromRGB(176, 32, 28)) end
			elseif u.Shape == "None" then
			elseif u.Shape == "Cap" then
				-- (a soft field cap: the band round the head, a crown that is a little fuller, a short stiff peak -
				-- the German M43 / the Russian worker's kepka - not a flat drum)
				piece(Vector3.new(D * 0.22, D * 1.06, D * 1.06), CFrame.new(0, hs.Y * 0.38, 0) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
				piece(Vector3.new(D * 1.12, D * 0.34, D * 1.16), CFrame.new(0, hs.Y * 0.52, D * 0.02) * CFrame.Angles(math.rad(4), 0, 0), Enum.PartType.Ball)
				piece(Vector3.new(D * 0.78, D * 0.05, D * 0.34), CFrame.new(0, hs.Y * 0.31, -D * 0.6) * CFrame.Angles(math.rad(-12), 0, 0), nil, u.Helmet:Lerp(Color3.new(0, 0, 0), 0.25))
				if nation == "TK" then
					-- the national eagle and the cockade on the front of the cap
					piece(Vector3.new(D * 0.2, D * 0.06, 0.02), CFrame.new(0, hs.Y * 0.55, -D * 0.56), nil, Color3.fromRGB(170, 160, 130))
					piece(Vector3.new(D * 0.09, D * 0.09, 0.02), CFrame.new(0, hs.Y * 0.43, -D * 0.54), nil, Color3.fromRGB(170, 150, 120))
				end
			else
				local dome = piece(Vector3.new(D * 1.22, D * 0.95, D * 1.25), CFrame.new(0, hs.Y * 0.28, 0.02), Enum.PartType.Ball)
				-- (a dome: the bottom half sunk into the head shows only the top)
				local brim = u.Shape == "US" and 1.45 or (u.Shape == "DE" and 1.3 or 1.35)
				piece(Vector3.new(0.06, D * brim, D * brim), CFrame.new(0, hs.Y * 0.2, 0.02) * CFrame.Angles(0, 0, math.rad(90)), Enum.PartType.Cylinder)
				if u.Shape == "DE" then piece(Vector3.new(D * 1.0, D * 0.2, D * 0.25), CFrame.new(0, hs.Y * 0.12, D * 0.5) * CFrame.Angles(math.rad(-25), 0, 0)) end
			end
		end
		return A
	end

	-- ===================================== running gear =====================================
	-- A tank model whose tracks are one fused mesh (both sides, wheels separate or baked in) gets no link chain from
	-- S.tank. This finds that track mesh, traces each side's outline by raycasting across it, hides the mesh, and lays a
	-- chain of steel links round the outline in the same form S.tank uses - so T.place rolls them as the tank moves.
	local TRACK_TEX = "rbxassetid://9338531259"
	function K.fitTracks(T, opts)
		opts = opts or {}
		if not T then return false end
		if opts.reset then
			-- throw away a chain S.tank built badly, and show what it hid
			for _, ch in T.Chains do for _, l in ch.Links do l[1]:Destroy(); l[2]:Destroy() end end
			table.clear(T.Chains)
			for _, n in opts.reset do for _, p in T.Model:GetDescendants() do if p:IsA("BasePart") and (p.Name == n or (p:IsA("MeshPart") and p.MeshId:match("%d+$") == n)) then p.Transparency = 0 end end end
		end
		if #T.Chains > 0 then return false end
		local m = T.Model
		local inRig = {}
		for _, r in T.Rigs do for _, e in r.Parts do inRig[e[1]] = true end; for _, e in r.GunParts do inRig[e[1]] = true end end
		local piv = T.Base * CFrame.new(0, T.Lift, 0)
		-- the hull's ground line and length
		local yLow, zmn, zmx = math.huge, math.huge, -math.huge
		local cand = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and not inRig[p] and p.Name ~= "Link" then
				local c = piv:PointToObjectSpace(p.Position)
				local R = piv:ToObjectSpace(p.CFrame).Rotation
				local sz = p.Size
				local ex = math.abs(R.RightVector.X) * sz.X + math.abs(R.UpVector.X) * sz.Y + math.abs(R.LookVector.X) * sz.Z
				local ey = math.abs(R.RightVector.Y) * sz.X + math.abs(R.UpVector.Y) * sz.Y + math.abs(R.LookVector.Y) * sz.Z
				local ez = math.abs(R.RightVector.Z) * sz.X + math.abs(R.UpVector.Z) * sz.Y + math.abs(R.LookVector.Z) * sz.Z
				yLow = math.min(yLow, c.Y - ey / 2)
				zmn = math.min(zmn, c.Z - ez / 2); zmx = math.max(zmx, c.Z + ez / 2)
				table.insert(cand, { p = p, c = c, ex = ex, ey = ey, ez = ez })
			end
		end
		local len = zmx - zmn
		-- the track mesh: long, low, touching the ground, reaching out to the hull's sides
		local best
		for _, e in cand do
			local bottom = e.c.Y - e.ey / 2
			if e.ez > len * 0.45 and bottom < yLow + 0.12 and e.ey < 2.6 and (math.abs(e.c.X) + e.ex / 2) > T.Size.X * 0.32 then
				local score = e.ez - (bottom - yLow) * 20
				if opts.mesh and e.p:IsA("MeshPart") and e.p.MeshId:find(opts.mesh, 1, true) then score += 1000 end
				if not best or score > best.score then best = { e = e, score = score } end
			end
		end
		local meshes
		if opts.wheelHull then
			-- (the track drawn round the running gear itself: wrapped over the idler and sprocket, along the
			-- bottoms of the road wheels and back over the return rollers, like the real thing)
			meshes = {}
		elseif opts.parts then
			meshes = {}
			for _, e in cand do for _, n in opts.parts do if e.p.Name == n or (e.p:IsA("MeshPart") and e.p.MeshId:match("%d+$") == n) then table.insert(meshes, e.p) end end end
			if #meshes == 0 then return false end
		else
			if not best then return false end
			meshes = { best.e.p }
			for _, e in cand do
				local bottom = e.c.Y - e.ey / 2
				-- (only the other side's track: a mesh mirroring this one across the hull, never a wheel set in between)
				if math.abs(best.e.c.X) > T.Size.X * 0.25 and e ~= best.e and math.sign(e.c.X) ~= math.sign(best.e.c.X) and math.abs(math.abs(e.c.X) - math.abs(best.e.c.X)) < 0.3
					and math.abs(e.ex - best.e.ex) < 0.3 and e.ez > best.e.ez * 0.8 and bottom < yLow + 0.12 and e.ey < 2.6 and (math.abs(e.c.X) + e.ex / 2) > T.Size.X * 0.32 then table.insert(meshes, e.p) end
			end
		end
		-- the outline's extent: all the track meshes together
		local tp
		do
			local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
			for _, e in cand do if table.find(meshes, e.p) then
				mn = mn:Min(e.c - Vector3.new(e.ex, e.ey, e.ez) / 2); mx = mx:Max(e.c + Vector3.new(e.ex, e.ey, e.ez) / 2)
			end end
			tp = { c = (mn + mx) / 2, ex = mx.X - mn.X, ey = mx.Y - mn.Y, ez = mx.Z - mn.Z, mnx = mn.X, mxx = mx.X }
			if opts.wheelHull then tp = { c = Vector3.zero, ex = 0, ey = 0, ez = 0, mnx = 0, mxx = 0 } end
		end
		if opts.extra then for _, e in cand do if e.p:IsA("MeshPart") and table.find(opts.extra, e.p.MeshId:match("%d+$")) then table.insert(meshes, e.p) end end end
		-- trace each side's outline: rays across the side, inward from outside, on a grid of (z, y)
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = meshes
		for _, p in meshes do p.CanQuery = true end
		local xOut = math.max(math.abs(tp.mnx), math.abs(tp.mxx))
		local made = 0
		for _, sx in { -1, 1 } do
			local pts, xs = {}, {}
			local z0, z1 = tp.c.Z - tp.ez / 2, tp.c.Z + tp.ez / 2
			local y0, y1 = tp.c.Y - tp.ey / 2, tp.c.Y + tp.ey / 2
			-- (some meshes have guide horns / mudguard lips above the tread: cap the outline so the top run sits on the rollers)
			if opts.topFrac then y1 = y0 + (y1 - y0) * opts.topFrac end
			local step = opts.wheelHull and math.huge or 0.06
			if opts.wheelHull then
				local wdt = opts.width or math.clamp(T.Size.X * 0.15, 0.42, 0.8)
				local thk = math.clamp(wdt * 0.2, 0.1, 0.15)
				local low = {}
				for _, e in cand do
					local d = math.max(e.ey, e.ez)
					-- (both sides' wheels: the running gear is symmetrical, so a sprocket one side's mesh hides still counts)
					if math.abs(e.c.X) > T.Size.X * 0.22 and math.abs(e.ey - e.ez) < d * 0.15 and d > 0.35 and e.ex < d * 0.9
						and e.c.Y + d / 2 < yLow + T.Size.Y * 0.36 and e.c.Y - d / 2 < yLow + T.Size.Y * 0.22 then   -- (wheels, not fuel drums on the deck)
						local r = d / 2 + thk
						for k = 0, 23 do local a = k / 24 * math.pi * 2; table.insert(pts, Vector2.new(e.c.Z + math.cos(a) * r, e.c.Y + math.sin(a) * r)) end
						if e.c.Y - d / 2 < yLow + 0.25 then table.insert(low, math.abs(e.c.X)) end
					end
				end
				table.sort(low)
				if #low > 0 then local m = low[math.max(1, math.floor(#low / 2))] + wdt / 2 - 0.02; for _ = 1, 3 do table.insert(xs, m) end end
			end
			for z = z0, z1, step do
				for y = y0, y1, step do
					local from = piv * Vector3.new(sx * (xOut + 1), y, z)
					local dir = piv:VectorToWorldSpace(Vector3.new(-sx * 1, 0, 0)) * (xOut * 0.55 + 1)
					local h = workspace:Raycast(from, dir, rp)
					if h then
						table.insert(pts, Vector2.new(z, y))
						table.insert(xs, math.abs(piv:PointToObjectSpace(h.Position).X))
					end
				end
			end
			if #pts > 20 then
				table.sort(xs)
				local xo = xs[math.floor(#xs * 0.5)]
				local width = opts.width or math.clamp(T.Size.X * 0.15, 0.42, 0.8)
				local cx = sx * (xo - width / 2 + 0.02)
				-- the outline: the convex hull of the silhouette
				table.sort(pts, function(p, q) return p.X < q.X or (p.X == q.X and p.Y < q.Y) end)
				local function cross(o, a2, b2) return (a2.X - o.X) * (b2.Y - o.Y) - (a2.Y - o.Y) * (b2.X - o.X) end
				local lo, up = {}, {}
				for _, p in pts do while #lo >= 2 and cross(lo[#lo - 1], lo[#lo], p) <= 0 do table.remove(lo) end; table.insert(lo, p) end
				for i = #pts, 1, -1 do local p = pts[i]; while #up >= 2 and cross(up[#up - 1], up[#up], p) <= 0 do table.remove(up) end; table.insert(up, p) end
				table.remove(lo); table.remove(up)
				for _, p in up do table.insert(lo, p) end
				local THK = math.clamp(width * 0.2, 0.1, 0.15)
				-- pull the outline in by half a link so the links sit where the mesh's tread was
				local cen = Vector2.zero
				for _, p in lo do cen += p end
				cen /= #lo
				local poly = {}
				for _, p in lo do
					local d = p - cen
					table.insert(poly, p - d.Unit * THK * 0.5)
				end
				-- the bottom run moves rearward (+Z) as the path parameter grows
				local lowI, lowY = 1, math.huge
				for i, p in poly do if p.Y < lowY then lowY, lowI = p.Y, i end end
				if poly[lowI % #poly + 1].X < poly[lowI].X then local rev = {}; for i = #poly, 1, -1 do table.insert(rev, poly[i]) end; poly = rev end
				local cum, P = { 0 }, 0
				for i = 1, #poly do P += (poly[i % #poly + 1] - poly[i]).Magnitude; cum[i + 1] = P end
				if P > 2 then
					local pitch = math.clamp(width * 0.22, 0.12, 0.2)
					local n = math.floor(P / pitch); pitch = P / n
					local links = {}
					for i = 1, n do
						local l = Instance.new("Part"); l.Name = "Link"; l.Anchored = true; l.CanCollide = false; l.CanQuery = false; l.CanTouch = false
						l.Size = Vector3.new(width, THK, pitch * 0.94); l.Material = Enum.Material.Metal
						l.Color = Color3.fromRGB(46, 43, 40):Lerp(Color3.fromRGB(88, 78, 64), (i % 3 == 0) and 0.25 or 0.06); l.CastShadow = false
						for _, face in { Enum.NormalId.Top, Enum.NormalId.Bottom } do
							local t = Instance.new("Texture"); t.Texture = TRACK_TEX; t.Face = face
							t.StudsPerTileU = width; t.StudsPerTileV = pitch * 4; t.OffsetStudsV = ((i - 1) % 4) * pitch
							t.Color3 = Color3.fromRGB(150, 145, 138); t.Parent = l
						end
						l.Parent = m
						local g = Instance.new("Part"); g.Name = "Link"; g.Anchored = true; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
						g.Size = Vector3.new(width * 0.94, THK * 0.6, pitch * 0.3); g.Material = Enum.Material.Metal; g.Color = Color3.fromRGB(36, 34, 31); g.CastShadow = false; g.Parent = m
						table.insert(links, { l, g })
					end
					table.insert(T.Chains, { X = cx, Poly = poly, Cum = cum, P = P, N = n, Pitch = pitch, Links = links, Thk = THK })
					made += 1
				end
			end
		end
		for _, p in meshes do p.CanQuery = false end
		if made > 0 then
			for _, p in meshes do p.Transparency = 1 end
			-- (the tank stands ON its tracks: if the bottom run would sink into the ground, raise the whole tank)
			local bottom = math.huge
			for _, ch in T.Chains do for _, q in ch.Poly do bottom = math.min(bottom, q.Y - (ch.Thk or 0.12) / 2) end end
			if bottom < -T.Lift then T.Lift = -bottom + 0.01 end
			T.place()
		end
		return made > 0
	end
	-- re-centre a turret rig's yaw pivot on the turret itself (some models' ring centre is off, so the turret swings
	-- off the hull when it traverses). centre: the middle of the turret body's footprint (not the gun).
	function K.fixPivot(T, r, at)
		r = r or T.Turret
		if not r then return end
		local piv = T.Base * CFrame.new(0, T.Lift, 0) * r.Pivot
		local d
		if at then d = at
		else
			-- the turret ring: the lowest slice of the turret's underside (a bustle overhangs higher up), found by
			-- raycasting up into the turret from below; its footprint's centre is where the turret really turns
			local parts = {}
			for _, e in r.Parts do if e[1].Transparency < 1 then table.insert(parts, e[1]); e[1].CanQuery = true end end
			local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
			local hits, ymin = {}, math.huge
			local ext = 0
			for _, p in parts do ext = math.max(ext, p.Size.Magnitude * 0.6) end
			ext = math.min(ext, 6)
			local step = math.max(0.06, ext / 40)
			for x = -ext, ext, step do
				for z = -ext, ext, step do
					local h = workspace:Raycast(piv * Vector3.new(x, -3, z), piv:VectorToWorldSpace(Vector3.new(0, 16, 0)), rp)
					if h then local y = piv:PointToObjectSpace(h.Position).Y; table.insert(hits, Vector3.new(x, y, z)); ymin = math.min(ymin, y) end
				end
			end
			for _, p in parts do p.CanQuery = false end
			local c, n = Vector3.zero, 0
			for _, h in hits do if h.Y < ymin + 0.2 then c += h; n += 1 end end
			if n < 6 then return end
			c /= n
			d = Vector3.new(c.X, 0, c.Z)
			-- (only a real correction: not noise, and not a leap to some other part of the model)
			if d.Magnitude < 0.12 or d.Magnitude > 1.6 then return end
		end
		local sh = CFrame.new(d)
		r.Pivot = r.Pivot * sh
		for _, e in r.Parts do e[2] = sh:Inverse() * e[2] end
		if r.GunRel then r.GunRel = sh:Inverse() * r.GunRel end
		if r.Muzzle and not r.Muzzle.Gun then r.Muzzle.Pos -= d end
		T.place()
	end

	-- ===================================== crew voices & subtitles =====================================
	local subGui, subLabel, subGen = nil, nil, 0
	local function subtitles()
		if subLabel then return subLabel end
		local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
		subGui = Instance.new("ScreenGui"); subGui.Name = "CutSubs"; subGui.IgnoreGuiInset = true; subGui.ResetOnSpawn = false; subGui.DisplayOrder = K.topOrder()
		subGui.Parent = pg; table.insert(S.extras, subGui)
		subLabel = Instance.new("TextLabel"); subLabel.BackgroundTransparency = 1; subLabel.AnchorPoint = Vector2.new(0.5, 1)
		subLabel.Position = UDim2.new(0.5, 0, 1, -22); subLabel.Size = UDim2.new(0.9, 0, 0, 40)
		local vy = S.cam.ViewportSize.Y
		subLabel.Font = Enum.Font.SpecialElite; subLabel.TextSize = math.clamp(math.floor(vy / 30), 18, 34); subLabel.RichText = true
		subLabel.TextColor3 = Color3.fromRGB(236, 230, 214); subLabel.TextStrokeTransparency = 0.35; subLabel.Text = ""; subLabel.TextTransparency = 1
		subLabel.Parent = subGui
		return subLabel
	end
	function K.caption(text, dur)
		local l = subtitles()
		subGen += 1; local g = subGen
		l.Text = text; l.TextTransparency = 0
		task.delay(dur or 3, function() if subGen == g and l.Parent then l.TextTransparency = 1 end end)
	end
	-- voices: who -> { Id, Speed, Pitch, Radio }; lines: key -> { who, text }. Returns say(key) -> seconds
	function K.voices(lines, voices)
		local tts = {}
		local bus = {}
		-- (no synthesised voices: the lines play as subtitles only)
		if false then pcall(function()
			for who, v in voices do
				local dev = Instance.new("AudioDeviceOutput"); dev.Parent = S.folder
				local fd = Instance.new("AudioFader"); fd.Volume = (v.Vol or 1.5) * S.vol; fd.Parent = dev
				local function wire(a, b) local w = Instance.new("Wire"); w.SourceInstance = a; w.TargetInstance = b; w.Parent = b end
				local first = fd
				if v.Radio ~= false then
					-- throat-mic / intercom: band-limited with a little crackle
					local hp = Instance.new("AudioFilter"); hp.FilterType = Enum.AudioFilterType.Highpass12dB; hp.Frequency = 300; hp.Parent = dev
					local lp = Instance.new("AudioFilter"); lp.FilterType = Enum.AudioFilterType.Lowpass12dB; lp.Frequency = 3600; lp.Parent = dev
					local ds = Instance.new("AudioDistortion"); ds.Level = 0.3; ds.Parent = dev
					wire(hp, lp); wire(lp, ds); wire(ds, fd)
					first = hp
				end
				wire(fd, dev)
				bus[who] = first
			end
			for key, L in lines do
				local v = voices[L[1]]
				local t = Instance.new("AudioTextToSpeech")
				t.Text = L[2]; t.VoiceId = v.Id; t.Speed = v.Speed or 1.1; t.Pitch = v.Pitch or 0; t.Volume = 1
				t.Parent = S.folder
				local w = Instance.new("Wire"); w.SourceInstance = t; w.TargetInstance = bus[L[1]]; w.Parent = t
				tts[key] = t
				task.spawn(function() pcall(function() t:LoadAsync() end) end)
			end
		end) end
		return function(key)
			local L = lines[key]
			local t = tts[key]
			local len = #L[2] * 0.06 + 0.6
			if t then
				if not t.IsLoaded then local w0 = os.clock(); while not t.IsLoaded and os.clock() - w0 < 0.25 do task.wait() end end
				if t.IsLoaded then pcall(function() t:Play() end); if t.TimeLength > 0 then len = t.TimeLength end end
			end
			K.caption(string.format('<font color="#C9B98A">%s:</font>  %s', L[1], L[2]), len + 0.6)
			return len
		end
	end
	-- stop every sound and voice in the set (the cut to black)
	function K.silence()
		for _, d in S.folder:GetDescendants() do
			if d:IsA("Sound") then d:Stop() elseif d:IsA("AudioTextToSpeech") then pcall(function() d:Stop() end) end
		end
		if subLabel then subLabel.TextTransparency = 1 end
	end
	-- a period title card in the corner: place and date, typed out
	function K.card(lines, dur)
		local pg = game:GetService("Players").LocalPlayer:FindFirstChild("PlayerGui")
		local g = Instance.new("ScreenGui"); g.Name = "CutCard"; g.IgnoreGuiInset = true; g.DisplayOrder = K.topOrder(); g.Parent = pg
		table.insert(S.extras, g)
		local vy = S.cam.ViewportSize.Y
		for i, s in lines do
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.AnchorPoint = Vector2.new(0, 1)
			l.Position = UDim2.new(0, 40, 1, -60 - (#lines - i) * (vy / 26)); l.Size = UDim2.new(0.6, 0, 0, vy / 28)
			l.Font = Enum.Font.SpecialElite; l.TextSize = math.clamp(math.floor(vy / (i == 1 and 26 or 34)), 16, 40); l.TextXAlignment = Enum.TextXAlignment.Left
			l.TextColor3 = Color3.fromRGB(236, 230, 214); l.TextStrokeTransparency = 0.4; l.Text = ""; l.Parent = g
			task.spawn(function()
				for c = 1, #s do l.Text = s:sub(1, c); task.wait(0.035) end
			end)
		end
		task.delay(dur or 4, function()
			for _, l in g:GetChildren() do game:GetService("TweenService"):Create(l, TweenInfo.new(0.8), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play() end
			task.wait(1); g:Destroy()
		end)
	end
	return K
end
