local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CutsceneExtras - shared helpers for the late-2026 legendary films (Crocodile onward): camera moves on splines,
	a tank following a smooth path, the light changing, ground mist, a shelled-ground salvo, crows, a fill light, an
	industrial hall, a flag that flies, sound beds. local E = require(SQ.CutsceneExtras)(S, X, K)
]]
return function(S, X, K)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local RunService = X.RunService
	local Lighting = game:GetService("Lighting")
	local E = {}
	E.TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	E.TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
	E.SFX = {
		Birds = "rbxassetid://9112831284", Burn = "rbxassetid://9112780462", Incoming = "rbxassetid://9114158890",
		Crowd = "rbxassetid://9113872226",
	}
	function E.at(x, y, z) return O + Vector3.new(x, y, z) end
	function E.smooth(k) return k * k * (3 - 2 * k) end
	-- keep a one-shot emitter alive for the whole film
	function E.keep(e)
		local a = e.Parent:Clone(); e.Parent:Destroy(); a.Parent = S.folder
		local k = a:FindFirstChildOfClass("ParticleEmitter"); k.Enabled = true
		return k, a
	end
	-- ======================= camera =======================
	local function cr(a, b, c, d, u) return 0.5 * ((2 * b) + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u) end
	function E.spline(pts, k)
		local n = #pts
		if n == 1 then return pts[1] end
		local f = math.clamp(k, 0, 1) * (n - 1)
		local i = math.min(n - 1, math.floor(f) + 1)
		local u = f - (i - 1)
		return cr(pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(n, i + 2)], u)
	end
	-- a crane move through positions ps looking along targets ts (each may be a function returning a Vector3)
	function E.crane(ps, ts, T, ease)
		S.camGen = (S.camGen or 0) + 1
		local gen = S.camGen
		local function ev(list) local o = {}; for i, v in list do o[i] = typeof(v) == "function" and v() or v end; return o end
		local t = 0
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			if S.camGen ~= gen or S.dead then return end
			local k = math.min(1, t / T)
			k = (ease == "linear") and k or (ease == "out" and 1 - (1 - k) ^ 3) or (ease == "in" and k * k * k) or E.smooth(k)
			S.camCF = CFrame.lookAt(E.spline(ev(ps), k), E.spline(ev(ts), k))
		end
	end
	function E.cranef(...) local a = { ... }; SCN.spawn(function() E.crane(table.unpack(a)) end) end
	-- a camera riding with a tank: offsets in its own frame (returns stop)
	function E.ride(T, camL, lookL)
		S.camGen = (S.camGen or 0) + 1
		return S.every(function() S.camCF = CFrame.lookAt((T.Base * CFrame.new(camL)).Position, (T.Base * CFrame.new(lookL)).Position) end)
	end
	-- a fixed camera that keeps a tank in view
	function E.watch(pos, T, lookL)
		S.camGen = (S.camGen or 0) + 1
		return S.every(function() S.camCF = CFrame.lookAt(pos, (T.Base * CFrame.new(lookL or Vector3.new(0, 2, 0))).Position) end)
	end
	function E.rack(d0, d1, r0, r1, T)
		SCN.spawn(function()
			local t = 0
			while t < T do t += RunService.RenderStepped:Wait() * S.speed(); local k = E.smooth(math.min(1, t / T)); S.focus(d0 + (d1 - d0) * k, r0 + (r1 - r0) * k) end
		end)
	end
	-- ======================= movement =======================
	-- a smooth path through waypoints (world Vector3s): returns path(s) -> CFrame along it, facing forward, and its length
	function E.path(pts)
		local dense, cum = {}, { 0 }
		local N = (#pts - 1) * 24
		for i = 0, N do dense[i + 1] = E.spline(pts, i / N) end
		for i = 2, #dense do cum[i] = cum[i - 1] + (dense[i] - dense[i - 1]).Magnitude end
		local L = cum[#cum]
		local hint = 1
		return function(s)
			s = math.clamp(s, 0, L)
			if s < cum[hint] then hint = 1 end
			while hint < #dense - 1 and cum[hint + 1] < s do hint += 1 end
			local a, b = dense[hint], dense[hint + 1]
			local seg = cum[hint + 1] - cum[hint]
			local p = a:Lerp(b, seg > 0 and (s - cum[hint]) / seg or 0)
			local d = b - a
			d = Vector3.new(d.X, 0, d.Z)
			if d.Magnitude < 1e-4 then d = Vector3.new(0, 0, -1) end
			return CFrame.lookAt(p, p + d.Unit)
		end, L
	end
	-- ======================= light =======================
	function E.look(to, toGrade, T0)
		local from = {}
		for k in to do from[k] = Lighting[k] end
		local cc = S.cc
		local g0 = { Contrast = cc.Contrast, Saturation = cc.Saturation, Tint = cc.TintColor, Brightness = cc.Brightness }
		local t = 0
		local stop
		stop = S.every(function(dt)
			t += dt
			local k = E.smooth(math.min(1, t / T0))
			for key, v in to do
				if typeof(v) == "Color3" then Lighting[key] = from[key]:Lerp(v, k) else Lighting[key] = from[key] + (v - from[key]) * k end
			end
			if toGrade then
				cc.Contrast = g0.Contrast + ((toGrade.Contrast or g0.Contrast) - g0.Contrast) * k
				cc.Saturation = g0.Saturation + ((toGrade.Saturation or g0.Saturation) - g0.Saturation) * k
				cc.Brightness = g0.Brightness + ((toGrade.Brightness or g0.Brightness) - g0.Brightness) * k
				cc.TintColor = g0.Tint:Lerp(toGrade.Tint or g0.Tint, k)
			end
			if k >= 1 then stop() end
		end)
	end
	function E.fill(pos, bright, range, col, dur)
		local p = S.P("Fill", Vector3.one * 0.2, CFrame.new(pos)); p.Transparency = 1
		local l = Instance.new("PointLight"); l.Color = col or Color3.fromRGB(200, 208, 224); l.Range = range or 8; l.Brightness = bright or 2; l.Shadows = false; l.Parent = p
		if dur then SCN.delay(dur, function() if p.Parent then p:Destroy() end end) end
		return l, p
	end
	-- ======================= air =======================
	function E.mist(c, size, rate, col, op)
		local e, a = S.emitter(CFrame.new(c), {
			Texture = E.TEX_SMOKE, Color = ColorSequence.new(col or Color3.fromRGB(200, 208, 218)),
			Size = S.NS(0, 9, 0.5, 15, 1, 18), Transparency = S.NS(0, 1, 0.3, op or 0.86, 0.7, (op or 0.86) + 0.02, 1, 1),
			Lifetime = NumberRange.new(10, 14), Speed = NumberRange.new(0.3, 0.8), SpreadAngle = Vector2.new(180, 10),
			Acceleration = Vector3.new(0.35, 0, 0.05), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-4, 4),
			LightInfluence = 1, Rate = rate or 6,
		})
		a.Size = size; e.Shape = Enum.ParticleEmitterShape.Box
		local em = E.keep(e)
		em:Emit(math.floor((rate or 6) * 8))
		return em
	end
	-- rain falling round the camera
	function E.rain(rate)
		local e, a = S.emitter(CFrame.new(S.camCF.Position + Vector3.new(0, 30, 0)), {
			Texture = "rbxassetid://241594419", Color = ColorSequence.new(Color3.fromRGB(200, 206, 214)),
			Size = S.NS(0, 0.06, 1, 0.06), Transparency = S.NS(0, 0.45, 1, 0.7), Squash = S.NS(0, 6, 1, 6),
			Lifetime = NumberRange.new(1.2, 1.6), Speed = NumberRange.new(40, 46), SpreadAngle = Vector2.new(4, 4),
			EmissionDirection = Enum.NormalId.Bottom, Orientation = Enum.ParticleOrientation.VelocityParallel, LightInfluence = 0.8, Rate = rate or 900,
		})
		a.Size = Vector3.new(90, 1, 90); e.Shape = Enum.ParticleEmitterShape.Box
		local em, k = E.keep(e)
		S.every(function() k.CFrame = CFrame.new(S.camCF.Position + Vector3.new(0, 26, 0) + S.camCF.LookVector * 20) end)
		return em
	end
	-- ======================= fire and shells =======================
	-- an enemy gun firing (usually far off, at the hero): the battlefield's muzzle blast (S.gunBlast) at its calibre
	-- (default 75 mm) and, given the enemy tank, its muzzle brake; the report rolls in a moment later
	function E.gunFlash(p, dir, k, cal, tank)
		k = k or 1
		dir = dir or Vector3.new(0, 0.15, 1)
		S.gunBlast(p, dir, k, { Cal = cal or 75, Tank = tank, Dust = false, Shake = false, Smoke = 0.7 })
		local d = (S.camCF.Position - p).Magnitude
		SCN.delay(math.min(1.2, d / 340), function() S.sound(SND.Boom, p, 0.9, 0.85 + rng:NextNumber(-0.05, 0.05), false, 400) end)
	end
	function E.shell(p, k, dirt, mud)
		k = k or 1
		dirt = dirt or Color3.fromRGB(96, 82, 62)
		S.sound(E.SFX.Incoming, p + Vector3.new(0, 10, 0), 0.6, 0.7, false, 120)
		S.wait(0.55)
		S.geyser(p, dirt, 1.1 * k)
		S.debris(p, 10, dirt, Enum.Material.Ground, 26, 1.2, 1.2)
		S.sound(SND.Expl, p, 1, 0.95 + rng:NextNumber(-0.08, 0.05), false, 250)
		S.sound(SND.Tail, p, 0.5, 1, false, 500)
		pcall(K.crater, p, 1.5 * k, dirt, mud or Color3.fromRGB(58, 48, 38))
		local d = (S.camCF.Position - p).Magnitude
		S.shake = math.max(S.shake or 0, math.clamp(30 / d, 0.15, 1.2))
	end
	function E.crows(n, c, spread)
		for _ = 1, n do
			local p = c + Vector3.new(rng:NextNumber(-spread, spread), rng:NextNumber(0, 8), rng:NextNumber(-spread * 0.4, spread * 0.4))
			local body = S.P("Crow", Vector3.new(0.22, 0.16, 0.5), CFrame.new(p), Color3.fromRGB(20, 20, 22))
			local w1 = S.P("CrowWing", Vector3.new(0.6, 0.03, 0.26), CFrame.new(p), Color3.fromRGB(24, 24, 26))
			local w2 = S.P("CrowWing", Vector3.new(0.6, 0.03, 0.26), CFrame.new(p), Color3.fromRGB(24, 24, 26))
			local v = Vector3.new(rng:NextNumber(-7, 7), rng:NextNumber(3, 6), rng:NextNumber(-9, 9))
			local ph, t = rng:NextNumber(0, 6), 0
			local stop
			stop = S.every(function(dt)
				t += dt
				if t > 14 or not body.Parent then stop(); body:Destroy(); w1:Destroy(); w2:Destroy(); return end
				v = Vector3.new(v.X + math.sin(t * 0.7 + ph) * dt * 2, math.max(0.5, v.Y - dt * 0.4), v.Z)
				p += v * dt
				local cf = CFrame.lookAt(p, p + v)
				local fl = math.sin(t * 15 + ph) * 0.7
				body.CFrame = cf
				w1.CFrame = cf * CFrame.new(-0.05, 0, 0) * CFrame.Angles(0, 0, fl) * CFrame.new(-0.3, 0, 0)
				w2.CFrame = cf * CFrame.new(0.05, 0, 0) * CFrame.Angles(0, 0, -fl) * CFrame.new(0.3, 0, 0)
			end)
		end
	end
	-- exhaust smoke from a tank's engine deck (local offsets, both sides)
	function E.exhaust(T, off, k, col)
		for _, sx in { -1, 1 } do
			local p = (T.Base * CFrame.new(sx * off.X, T.Lift + off.Y, off.Z)).Position
			S.smoke(p, math.floor(14 * (k or 1)), 0.9, col or Color3.fromRGB(46, 44, 42), 5, 2.4, (T.Base.RightVector * sx * 0.3 + Vector3.new(0, 1, 0) + T.Base.LookVector * -0.4).Unit, 25)
		end
	end
	-- ======================= buildings =======================
	-- an industrial hall seen from inside and out: brick walls, a steel roof on lattice trusses, high windows
	-- that throw shafts of light, open sliding doors at one end. cf = floor centre, looking out of the doors (-Z)
	function E.hall(cf, w, d, h, o)
		o = o or {}
		local wall, roof, steel = o.Wall or Color3.fromRGB(128, 86, 66), o.Roof or Color3.fromRGB(88, 90, 92), o.Steel or Color3.fromRGB(58, 60, 62)
		local function P(n, s, c, col, m, sh) return S.P(n, s, cf * c, col, m, sh) end
		local dz = o.DoorW or w * 0.55
		-- floor
		P("HallFloor", Vector3.new(w, 0.12, d), CFrame.new(0, 0.06, 0), o.Floor or Color3.fromRGB(104, 100, 94), Enum.Material.Concrete).CastShadow = false
		-- side walls, back wall, the front wall either side of the doors and above them
		for _, s in { -1, 1 } do
			P("HallWall", Vector3.new(0.8, h, d), CFrame.new(s * (w / 2 + 0.4), h / 2, 0), wall, Enum.Material.Brick)
			P("HallFront", Vector3.new((w - dz) / 2, h, 0.8), CFrame.new(s * (w / 2 - (w - dz) / 4), h / 2, -d / 2 - 0.4), wall, Enum.Material.Brick)
			-- high windows: frames and glazing
			for z = -d / 2 + 6, d / 2 - 6, 8 do
				P("HallWin", Vector3.new(0.9, h * 0.28, 4.6), CFrame.new(s * (w / 2 + 0.4), h * 0.72, z), Color3.fromRGB(150, 160, 166), Enum.Material.Glass).Transparency = 0.55
				P("HallMullion", Vector3.new(1.0, h * 0.28, 0.2), CFrame.new(s * (w / 2 + 0.4), h * 0.72, z), steel, Enum.Material.Metal)
			end
		end
		P("HallBack", Vector3.new(w + 1.6, h, 0.8), CFrame.new(0, h / 2, d / 2 + 0.4), wall, Enum.Material.Brick)
		P("HallLintel", Vector3.new(dz, h * 0.22, 0.8), CFrame.new(0, h - h * 0.11, -d / 2 - 0.4), wall, Enum.Material.Brick)
		P("DoorRail", Vector3.new(w, 0.3, 0.3), CFrame.new(0, h * 0.78 + 0.2, -d / 2 - 1.0), steel, Enum.Material.Metal)
		-- the sliding doors, pushed back along the front wall
		for _, s in { -1, 1 } do
			P("HallDoor", Vector3.new(dz / 2, h * 0.78, 0.3), CFrame.new(s * (dz / 2 + dz / 4 + 0.2), h * 0.39, -d / 2 - 1.0), o.Door or Color3.fromRGB(70, 76, 70), Enum.Material.CorrodedMetal)
		end
		-- pitched roof on trusses
		local pitch = math.rad(o.Pitch or 16)
		local rw = (w / 2 + 1) / math.cos(pitch)
		for _, s in { -1, 1 } do
			P("HallRoof", Vector3.new(rw, 0.3, d + 2), CFrame.new(s * w / 4, h + math.tan(pitch) * w / 4, 0) * A3(0, 0, -s * math.deg(pitch)), roof, Enum.Material.CorrodedMetal)
		end
		for _, zz in { -d / 2 - 0.4, d / 2 + 0.4 } do
			local gh = math.tan(pitch) * w / 2
			for k = 0, 5 do
				local ww = w * (1 - k / 6)
				P("HallGable", Vector3.new(ww, gh / 6, 0.8), CFrame.new(0, h + gh / 12 + k * gh / 6, zz), wall, Enum.Material.Brick)
			end
		end
		for z = -d / 2 + 4, d / 2 - 4, 8 do
			P("Tie", Vector3.new(w, 0.3, 0.3), CFrame.new(0, h - 0.2, z), steel, Enum.Material.Metal)
			for _, s in { -1, 1 } do
				local a = Vector3.new(s * w / 2, h - 0.2, z)
				local b = Vector3.new(0, h + math.tan(pitch) * w / 2 - 0.3, z)
				P("Rafter", Vector3.new(0.3, 0.4, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), steel, Enum.Material.Metal)
				for k = 1, 3 do
					local q = a:Lerp(b, k / 4)
					local f = Vector3.new(q.X, h - 0.2, z)
					if (q - f).Magnitude > 0.4 then P("Strut", Vector3.new(0.16, 0.16, (q - f).Magnitude), CFrame.lookAt((q + f) / 2, q), steel, Enum.Material.Metal) end
				end
			end
		end
		-- an overhead crane rail along each side
		if o.Crane ~= false then
			for _, s in { -1, 1 } do P("CraneRail", Vector3.new(0.6, 0.8, d), CFrame.new(s * (w / 2 - 0.8), h * 0.8, 0), steel, Enum.Material.Metal) end
			P("CraneBridge", Vector3.new(w - 1.6, 1.0, 1.2), CFrame.new(0, h * 0.8 + 0.6, o.CraneZ or d * 0.2), Color3.fromRGB(170, 140, 40), Enum.Material.Metal)
		end
	end
	-- light falling through a window or door: a shaft of dust in the air
	function E.shaft(from, to, width, col)
		local d = to - from
		local p = S.P("Shaft", Vector3.new(width, width * 0.6, d.Magnitude), CFrame.lookAt((from + to) / 2, to), col or Color3.fromRGB(255, 236, 200), Enum.Material.Neon)
		p.Transparency = 0.93; p.CastShadow = false
		return p
	end
	-- a flag flying from a pole top: colours = { {Color3, heightFraction}... } stripes top-to-bottom
	function E.flag(top, w, h, build)
		local parts = {}
		local root = S.P("FlagCloth", Vector3.new(w, h, 0.04), CFrame.new(top), Color3.new(1, 1, 1), Enum.Material.Fabric)
		root.CastShadow = false
		if build then build(root) end
		local rels = {}
		for _, p in S.folder:GetChildren() do if p:GetAttribute("FlagOf") == root.Name and p ~= root then end end
		local t = rng:NextNumber(0, 5)
		S.every(function(dt)
			t += dt
			local yaw = math.sin(t * 2.2) * 9 + math.sin(t * 5.3) * 3
			root.CFrame = CFrame.new(top) * A3(0, 90 + yaw, math.sin(t * 3.1) * 3) * CFrame.new(w / 2, -h / 2, 0)
		end)
		return root
	end
	return E
end
