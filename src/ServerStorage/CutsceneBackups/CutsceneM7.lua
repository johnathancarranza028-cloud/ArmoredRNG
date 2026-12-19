--[[
	M7 PRIEST - a battery of 105 mm howitzer motor carriages in a stubble field at dusk, France 1944. "Battery -
	fire for effect!" The four guns go off down the line one after another; each flash throws the crews into
	orange light for an instant. In close: the loader rams, the gun bucks, a hot brass case clangs onto the
	growing pile beside the track. Then the silhouettes against the last of the sunset, firing on.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 105)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	S.light({ ClockTime = 17.55, Brightness = 1.7, Ambient = Color3.fromRGB(96, 78, 80), OutdoorAmbient = Color3.fromRGB(150, 116, 108),
		FogColor = Color3.fromRGB(196, 130, 100), FogStart = 160, FogEnd = 1400, ExposureCompensation = 0.3, GeographicLatitude = 49,
		Atmosphere = { Density = 0.32, Color = Color3.fromRGB(230, 150, 110), Decay = Color3.fromRGB(110, 60, 80), Haze = 1.6, Glare = 1.2, Offset = 0.1 } })
	S.grade({ Contrast = 0.22, Saturation = 0.06, Tint = Color3.fromRGB(255, 212, 178) })
	K.ground(Color3.fromRGB(150, 128, 80), nil, nil, nil, { Tufts = false })
	S.groundAt = function() return O.Y end
	-- the stubble field: pale cut straw, rows of it, haystacks; hedgerows and a farm at the edges
	for z = -120, 120, 3 do
		local r = S.P("Stubble", Vector3.new(400, 0.08, 1.2), CFrame.new(O + Vector3.new(0, 0.04, z)), Color3.fromRGB(176, 152, 96):Lerp(Color3.fromRGB(140, 120, 76), rng:NextNumber()), Enum.Material.Grass)
		r.CastShadow = false
	end
	for _ = 1, 9 do S.haystack(O + Vector3.new(rng:NextNumber(-180, 180), 0, rng:NextNumber(-110, 110)), rng) end
	K.hedge(O + Vector3.new(-200, 0, -130), O + Vector3.new(200, 0, -130), { oaks = 0.2 })
	K.hedge(O + Vector3.new(-200, 0, 130), O + Vector3.new(200, 0, 130), { oaks = 0.2 })
	-- the field's ends: hedgerows with big oaks closing it off, and the next fields beyond
	K.hedge(O + Vector3.new(-210, 0, -130), O + Vector3.new(-210, 0, 130), { oaks = 0.35 })
	K.hedge(O + Vector3.new(210, 0, -130), O + Vector3.new(210, 0, 130), { oaks = 0.35 })
	K.wood(-420, -240, -200, 200, 50, { h = { 24, 34 } })
	K.wood(240, 420, -200, 200, 50, { h = { 24, 34 } })
	S.house(CFrame.new(O + Vector3.new(150, 0, 100)) * A3(0, 15, 0), 16, 9, 6, rng, { Wall = Color3.fromRGB(190, 172, 140), Roof = Color3.fromRGB(110, 70, 52), Lit = true, Smoke = true })
	-- the front, miles off: the glow of fires and the winks of the shells landing
	S.distantWar(O + Vector3.new(0, 0, -400), 700, 6, rng, 230, 310)

	-- the gun line's clutter: ammunition crates, jerrycans, planks, a few old shell holes from counter-battery fire
	K.battlefield({ At = O, R0 = 12, R1 = 110, Craters = 7, Debris = 45, Columns = 3, Dir = Vector3.new(0, 0, -1), Ash = true,
		Dirt = Color3.fromRGB(150, 128, 80), Mud = Color3.fromRGB(96, 78, 52),
		Keep = function(p) local x, z = p.X - O.X, p.Z - O.Z; return not (math.abs(x) < 46 and z > -16 and z < 10) and not K.lane(p, O + Vector3.new(-52, 0, 14), O + Vector3.new(14, 0, -6), 6) and not K.lane(p, O + Vector3.new(72, 0, 13), O + Vector3.new(-60, 0, -2), 6) end })
	-- THE BATTERY: four Priests in line abreast, guns up, crews in the fighting compartments
	local GUNS = {}
	local char = S.ctx.Character
	-- the Priests at true size next to their crews (the preview model is built small: a man would not fit in it)
	local SC = 1.35
	S.tankScale = S.tankScale or {}
	S.tankScale.M7 = SC
	local function V(x, y, z) return CFrame.new(x * SC, y * SC, z * SC) end
	for i, x in { -33, -11, 11, 33 } do
		local p = O + Vector3.new(x, 0, rng:NextNumber(-2, 2))
		local G = S.tank("M7", CFrame.lookAt(p, p + Vector3.new(0.05, 0, -1)))
		if G then
			if G.Turret then G.Turret.Pitch = 0.32; G.Turret.Yaw = 0; G.place() end
			local g = { G = G, x = x, pile = 0, crew = {} }
			-- crew: two in the compartment, one passing rounds up from the ground behind
			if char then
				-- (on the compartment floor, chest and shoulders up over the side armour)
				local spots = { CFrame.new(0.9 * SC, 2.05, 1.0 * SC), CFrame.new(-0.9 * SC, 2.3, 1.4 * SC), CFrame.new(2.9, 0, 5.1) }
				for k, sp in spots do
					local A = K.soldier(G.Base * sp * A3(0, 0, 0), 3.0, "US")
					if A then table.insert(g.crew, { A = A, role = k, rel = sp, cur = {} }) end
				end
			end
			-- ammunition boxes and a few rounds stacked behind
			-- (stacked by the right rear of the hull, where the ammunition man works from)
			for k, at in { Vector3.new(3.9, 0.3, 4.5), Vector3.new(3.9, 0.3, 5.7), Vector3.new(3.9, 0.9, 5.1), Vector3.new(4.9, 0.3, 5.1) } do
				S.P("AmmoBox", Vector3.new(1.0, 0.6, 1.1), G.Base * CFrame.new(at) * A3(0, (k - 2) * 4, 0), Color3.fromRGB(86, 82, 54), Enum.Material.WoodPlanks)
			end
			table.insert(GUNS, g)
		end
	end
	-- THE CREW AT WORK: a loading cycle on every gun, offset gun to gun. The ammunition man stoops to the boxes,
	-- lifts a round and swings it up over the side; the loader takes it, turns, and rams it into the breech; the
	-- gunner stays bent over his sight, hand on the elevating wheel. At each shot they turn away and duck.
	-- (rig: +X on a shoulder lifts the arm forward; -X on the waist leans forward; -X on the neck looks down)
	local function lerpP(p, q, k) local r = {}; for j, v in p do r[j] = v:Lerp(q[j] or v, k) end; for j, v in q do if not r[j] then r[j] = CFrame.new():Lerp(v, k) end end; return r end
	local function ease(k) k = math.clamp(k, 0, 1); return k * k * (3 - 2 * k) end
	local P = {
		-- ammunition man
		stand = { LS = A3(8, 0, 6), RS = A3(8, 0, -6), LE = A3(12, 0, 0), RE = A3(12, 0, 0), Waist = A3(0, 0, 0), Neck = A3(0, 0, 0), RH = A3(0, 0, 0), LH = A3(0, 0, 0), RK = A3(0, 0, 0), LK = A3(0, 0, 0) },
		stoop = { LS = A3(75, 0, 12), RS = A3(75, 0, -12), LE = A3(10, 0, 0), RE = A3(10, 0, 0), Waist = A3(-50, 0, 0), Neck = A3(25, 0, 0), RH = A3(35, 0, 0), LH = A3(35, 0, 0), RK = A3(-55, 0, 0), LK = A3(-55, 0, 0) },
		-- (a 105 mm round is 33 lb: carried hugged at the chest, both hands under it)
		carry = { LS = A3(55, 0, 14), RS = A3(55, 0, -14), LE = A3(80, 0, 0), RE = A3(80, 0, 0), Waist = A3(5, 0, 0), Neck = A3(-4, 0, 0), RH = A3(0, 0, 0), LH = A3(0, 0, 0), RK = A3(0, 0, 0), LK = A3(0, 0, 0) },
		-- pushed up over the side armour, arms up and out toward the loader
		lift = { LS = A3(150, 0, 8), RS = A3(150, 0, -8), LE = A3(18, 0, 0), RE = A3(18, 0, 0), Waist = A3(10, 0, 0), Neck = A3(22, 0, 0), RH = A3(0, 0, 0), LH = A3(0, 0, 0), RK = A3(0, 0, 0), LK = A3(0, 0, 0) },
		-- loader (in the fighting compartment, facing the breech; the rounds come up over the right side)
		ready = { LS = A3(25, 0, 10), RS = A3(25, 0, -10), LE = A3(40, 0, 0), RE = A3(40, 0, 0), Waist = A3(-6, 0, 0), Neck = A3(0, 0, 0) },
		take = { LS = A3(78, 0, 10), RS = A3(78, 0, -10), LE = A3(22, 0, 0), RE = A3(22, 0, 0), Waist = A3(-24, -82, 0), Neck = A3(-14, -10, 0) },
		hold = { LS = A3(70, 0, 12), RS = A3(70, 0, -12), LE = A3(60, 0, 0), RE = A3(60, 0, 0), Waist = A3(-10, -25, 0), Neck = A3(-8, 0, 0) },
		ram = { LS = A3(92, 0, 6), RS = A3(92, 0, -6), LE = A3(4, 0, 0), RE = A3(4, 0, 0), Waist = A3(-28, 0, 0), Neck = A3(-12, 0, 0) },
		-- gunner, at the panoramic sight; now and then he looks up from it to the loader
		sight = { LS = A3(55, 0, 20), RS = A3(70, 0, -10), LE = A3(70, 0, 0), RE = A3(50, 0, 0), Waist = A3(-30, 0, 0), Neck = A3(-14, 0, 0) },
		-- everyone, the instant the gun goes off: half-turn away, hands to the ears
		cover = { LS = A3(140, 0, 50), RS = A3(140, 0, -50), LE = A3(120, 0, 0), RE = A3(120, 0, 0), Waist = A3(-22, 25, 0), Neck = A3(-20, 0, 0) },
	}
	-- the cycle (seconds). Ammunition man: picks a round off the stack, turns, walks it up the right side of the
	-- hull, lifts it over the armour; the loader leans over the side and takes it, swings it to the breech, rams.
	local CYCLE = 4.8
	local T_PICK, T_UP, T_TURN1, T_WALK1, T_FACE, T_LIFT, T_PASS, T_LOWER, T_TURN2, T_WALK2 = 0.0, 0.5, 0.95, 1.25, 2.15, 2.4, 2.75, 3.15, 3.4, 3.65
	local L_REACH, L_TAKEN, L_SWING, L_RAM, L_BACK = 2.55, 3.15, 3.55, 3.85, 4.15
	local CS_RAM = L_RAM
	-- where he stands: at the stack (facing it), and beside the hull at the loader's shoulder (facing the hull)
	local AT_BOX = Vector3.new(3.0, 0, 5.1)
	local AT_HULL = Vector3.new(3.15, 0, 1.55)
	for gi, g in GUNS do
		g.t = gi * 1.1
		g.cover = 0
		-- the round being passed up: a modelled 105 mm shell carried between the men's hands
		g.round = S.prop("Shell75", CFrame.new(), 1.5)
	end
	local function hand(A, side)
		local h = A and A.Model:FindFirstChild(side .. "Hand")
		return h and h.Position
	end
	local function hands(A)
		local l, r = hand(A, "Left"), hand(A, "Right")
		return l and r and (l + r) / 2
	end
	local CP = require(game.ReplicatedStorage.Squads.ClipPlayer)
	local function walkLegs(p, ph, k)
		-- a stride: the keyframed Walk clip's legs (feet planted, heel and toe), blended in as he gets going
		p = table.clone(p)
		p.RH = p.RH or CFrame.identity; p.LH = p.LH or CFrame.identity; p.RK = p.RK or CFrame.identity; p.LK = p.LK or CFrame.identity
		CP.Blend(p, "Walk", ph / (2 * math.pi), k, 3, { "RH", "RK", "LH", "LK" })
		p.Root = nil
		return p
	end
	local function facing(pos, dir) return CFrame.lookAt(pos, pos + dir) end
	S.every(function(dt)
		local now = os.clock()
		for _, g in GUNS do
			g.t = (g.t + dt) % CYCLE
			g.cover = math.max(0, g.cover - dt * 1.3)
			local t = g.t
			local crew = {}
			for _, c in g.crew do crew[c.role] = c end
			local pose = {}
			-- ===== the ammunition man: where he is, which way he faces, what his body is doing =====
			local am = crew[3]
			if am then
				local pos, dir, p
				local toBox, toHull = Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0)
				local fwdL, backL = Vector3.new(0, 0, -1), Vector3.new(0, 0, 1)
				if t < T_UP then pos, dir, p = AT_BOX, toBox, lerpP(P.stand, P.stoop, ease(t / T_UP))
				elseif t < T_TURN1 then pos, dir, p = AT_BOX, toBox, lerpP(P.stoop, P.carry, ease((t - T_UP) / (T_TURN1 - T_UP)))
				elseif t < T_WALK1 then
					local k = ease((t - T_TURN1) / (T_WALK1 - T_TURN1))
					pos, dir, p = AT_BOX, toBox:Lerp(fwdL, k).Unit, P.carry
				elseif t < T_FACE then
					local k = (t - T_WALK1) / (T_FACE - T_WALK1)
					pos, dir = AT_BOX:Lerp(AT_HULL, k), fwdL
					p = walkLegs(P.carry, k * math.pi * 4, math.sin(math.min(1, k * 4) * math.pi / 2) * math.sin(math.min(1, (1 - k) * 4) * math.pi / 2))
				elseif t < T_LIFT then
					local k = ease((t - T_FACE) / (T_LIFT - T_FACE))
					pos, dir, p = AT_HULL, fwdL:Lerp(toHull, k).Unit, P.carry
				elseif t < T_PASS then pos, dir, p = AT_HULL, toHull, lerpP(P.carry, P.lift, ease((t - T_LIFT) / (T_PASS - T_LIFT)))
				elseif t < T_LOWER then pos, dir, p = AT_HULL, toHull, P.lift
				elseif t < T_TURN2 then pos, dir, p = AT_HULL, toHull, lerpP(P.lift, P.stand, ease((t - T_LOWER) / (T_TURN2 - T_LOWER)))
				elseif t < T_WALK2 then
					local k = ease((t - T_TURN2) / (T_WALK2 - T_TURN2))
					pos, dir, p = AT_HULL, toHull:Lerp(backL, k).Unit, P.stand
				else
					local k = (t - T_WALK2) / (CYCLE - T_WALK2)
					local kk = math.min(1, k / 0.8)
					pos = AT_HULL:Lerp(AT_BOX, kk)
					dir = k < 0.8 and backL or backL:Lerp(toBox, ease((k - 0.8) / 0.2)).Unit
					p = k < 0.8 and walkLegs(P.stand, kk * math.pi * 4, math.sin(math.min(1, kk * 4) * math.pi / 2) * math.sin(math.min(1, (1 - kk) * 4) * math.pi / 2)) or P.stand
				end
				local bob = 0
				if p.RH then bob = -math.abs(math.sin(((p.RH:ToEulerAnglesXYZ()))) ) * 0.05 end
				am.A.place(g.G.Base * facing(pos + Vector3.new(0, bob, 0), dir))
				pose[3] = p
			end
			-- ===== loader =====
			if t < L_REACH - 0.35 then pose[1] = P.ready
			elseif t < L_REACH then pose[1] = lerpP(P.ready, P.take, ease((t - (L_REACH - 0.35)) / 0.35))
			elseif t < L_TAKEN then pose[1] = P.take
			elseif t < L_SWING then pose[1] = lerpP(P.take, P.hold, ease((t - L_TAKEN) / (L_SWING - L_TAKEN)))
			elseif t < L_RAM then pose[1] = lerpP(P.hold, P.ram, ease((t - L_SWING) / (L_RAM - L_SWING)))
			elseif t < L_BACK then pose[1] = P.ram
			else pose[1] = lerpP(P.ram, P.ready, ease((t - L_BACK) / (CYCLE - L_BACK))) end
			-- ===== gunner: on the sight, small corrections; every so often a glance up at the loader =====
			pose[2] = table.clone(P.sight)
			pose[2].RE = P.sight.RE * A3(math.sin(now * 2.3 + g.x) * 8, 0, 0)
			local glance = math.max(0, math.sin(now * 0.45 + g.x) - 0.75) * 4
			pose[2].Neck = P.sight.Neck * A3(glance * 22, glance * 35, 0)
			-- breathing for all, and the duck at the shot
			for r, c in crew do
				local p = pose[r] or P.stand
				if g.cover > 0 then p = lerpP(p, P.cover, ease(math.min(1, g.cover * 2))) end
				local br = math.sin(now * 1.7 + r + g.x) * 1.5
				p = table.clone(p); p.Waist = (p.Waist or CFrame.new()) * A3(br, 0, 0)
				c.A.pose(p)
			end
			-- ===== the round: always in somebody's hands =====
			if g.round then
				local a3, l1 = am and am.A, crew[1] and crew[1].A
				local hp, axis
				local h3, h1 = a3 and hands(a3), l1 and hands(l1)
				if t >= T_UP * 0.8 and t < T_PASS and h3 then
					hp = h3
					-- (across his chest while he carries it; nose toward the loader as he lifts it)
					axis = (t < T_LIFT) and a3.Root.CFrame.RightVector or (h1 and (h1 - h3).Magnitude > 0.05 and (h1 - h3).Unit or a3.Root.CFrame.LookVector)
				elseif t >= T_PASS and t < T_LOWER and h3 and h1 then
					-- the hand-over: both men have hold of it; it goes from his hands into the loader's
					local k = ease((t - T_PASS) / (T_LOWER - T_PASS))
					hp = h3:Lerp(h1, k)
					axis = (h1 - h3).Magnitude > 0.05 and (h1 - h3).Unit or g.G.Base.LookVector
				elseif t >= T_LOWER and t < L_RAM + 0.15 and h1 then
					hp = h1
					-- (swung round nose-first to the breech)
					local k = ease((t - T_LOWER) / (L_SWING - T_LOWER))
					axis = (l1.Root.CFrame.RightVector:Lerp(g.G.Base.LookVector, k)).Unit
				end
				if g.cover > 0.15 and t < T_PASS then hp = nil end
				if hp then
					g.round:PivotTo(CFrame.lookAt(hp - axis * 0.7, hp + axis) * CFrame.Angles(math.rad(-90), 0, 0))
				else
					g.round:PivotTo(CFrame.new(0, -5000, 0))
				end
			end
		end
	end)
	local function waitCycle(g, at)
		-- (wait until this gun's cycle reaches `at`)
		local w = 0
		while w < CYCLE + 0.5 do
			local d = (at - g.t) % CYCLE
			if d < 0.05 then break end
			S.wait(math.min(0.05, d)); w += 0.05
		end
	end

	-- one gun fires: flash and blast, the crew lit and ducking, a spent case thrown onto the pile
	local function fireGun(g, close)
		local G = g.G
		g.cover = 1
		local mp, md = K.fire(G, 105, { K = 1.5, Rock = 0.9, Smoke = 0.55, Dust = Color3.fromRGB(170, 146, 100), Shake = close and nil or false, MinD = 200 })
		-- the flash lighting the crews' faces orange for an instant
		local lp = S.P("Lit", Vector3.one * 0.2, CFrame.new(G.Base.Position + Vector3.new(0, 4, -2))); lp.Transparency = 1
		local pl = Instance.new("PointLight"); pl.Range = 26; pl.Brightness = 9; pl.Color = Color3.fromRGB(255, 190, 120); pl.Parent = lp
		game:GetService("TweenService"):Create(pl, TweenInfo.new(0.45, Enum.EasingStyle.Quad), { Brightness = 0 }):Play()
		game:GetService("Debris"):AddItem(lp, 1)
		task.delay(0.9, function()
			-- the case: tossed out over the side, clanging down onto the pile
			g.pile += 1
			local n = g.pile
			local rest = G.Base * CFrame.new(-3.0 * SC - (n % 3) * 0.22 + rng:NextNumber(-0.15, 0.15), 0.1 + math.min(6, math.floor(n / 4)) * 0.16, SC + rng:NextNumber(-0.9, 0.9)) * A3(0, rng:NextNumber(-70, 70), 0)
			local c = S.P("Case", Vector3.new(0.7, 0.21, 0.21), G.Base * V(-1.6, 3, 1), Color3.fromRGB(200, 150, 70), Enum.Material.Metal, Enum.PartType.Cylinder)
			c.Reflectance = 0.15
			local p0, p1, t = c.Position, rest.Position, 0
			S.every(function(dt)
				if t >= 1 then return end
				t = math.min(1, t + dt * 2.6)
				local pos = p0:Lerp(p1, t) + Vector3.new(0, math.sin(t * math.pi) * 1.4, 0)
				c.CFrame = CFrame.new(pos) * rest.Rotation * CFrame.Angles(t * 9, 0, 0)
				if t >= 1 then c.CFrame = rest; S.sound(SND.Clang, p1, close and 0.6 or 0.15, 1.6 + rng:NextNumber(-0.2, 0.2), false, 30) end
			end)
			
		end)
		return mp, md
	end
	-- the pile each gun has already thrown out today
	for _, g in GUNS do
		for k = 1, 22 do
			S.P("Case", Vector3.new(0.7, 0.21, 0.21), g.G.Base * CFrame.new(-3.2 * SC + rng:NextNumber(-0.6, 0.6), 0.1 + rng:NextNumber(0, 0.12), SC + rng:NextNumber(-1.2, 1.2)) * A3(0, rng:NextNumber(0, 180), 0), Color3.fromRGB(176, 134, 64), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	-- shells landing on the far ridge after each salvo
	local function landings(n, delay)
		task.delay(delay, function()
			for _ = 1, n do
				local p = O + Vector3.new(rng:NextNumber(-260, 260), 0, rng:NextNumber(-900, -760))
				S.flash(p + Vector3.new(0, 4, 0), 18, Color3.fromRGB(255, 190, 120), 0.15)
				S.smoke(p, 10, 8, Color3.fromRGB(90, 80, 70), 10, 7, Vector3.yAxis, 30)
				task.delay(2.2, function() S.sound(SND.Boom, p, 0.5, 0.8, false, 2000) end)
				task.wait(rng:NextNumber(0.1, 0.3))
			end
		end)
	end

	local say = K.voices({
		ffe = { "OFFICER", "Battery! Fire for effect!" },
		fire = { "OFFICER", "Fire!" },
		again = { "SERGEANT", "Load! Load! Keep it coming!" },
		up = { "LOADER", "Up!" },
		ceasefire = { "OFFICER", "Battery, cease fire." },
	}, {
		OFFICER = { Id = "1", Speed = 1.0, Pitch = -2, Radio = false, Vol = 1.3 }, SERGEANT = { Id = "5", Speed = 1.1, Pitch = -1, Radio = false, Vol = 1.3 },
		LOADER = { Id = "7", Speed = 1.15, Pitch = 0, Radio = false, Vol = 1.2 },
	})

	-- 1. down the line at dusk
	S.fov(44)
	S.focus(30, 30)
	local w0 = CFrame.lookAt(O + Vector3.new(-52, 3.2, 14), O + Vector3.new(14, 3.5, -6))
	local w1 = CFrame.lookAt(O + Vector3.new(-48, 3.6, 18), O + Vector3.new(16, 3.8, -6))
	S.camCF = w0
	S.unblack(1.4)
	K.card({ "NORMANDY", "August 1944, dusk" }, 4.5)
	task.spawn(function() S.camMove(w0, w1, 9, "linear") end)
	S.wait(2.0)
	local l = say("ffe")
	S.wait(l + 0.4)
	l = say("fire")
	S.wait(l * 0.6)
	for i, g in GUNS do fireGun(g, false); S.wait(0.55) end
	landings(6, 1.5)
	S.wait(1.2)

	-- 2. in close on the second gun: the loader rams, the gun goes off, the case clangs onto the pile
	local g2 = GUNS[2]
	if g2 then
		local G = g2.G
		S.fov(48)
		S.focus(6, 4)
		-- (high over the rear quarter, looking down into the fighting compartment and the ammunition man behind)
		local c0 = CFrame.lookAt((G.Base * V(6.6, 5.4, 9.2)).Position, (G.Base * V(0.3, 1.8, 2.0)).Position)
		local c1 = CFrame.lookAt((G.Base * V(5.6, 5.0, 8.2)).Position, (G.Base * V(0.2, 1.9, 1.4)).Position)
		S.camCF = c0
		-- (a warm bounce off the stubble so the crew and the hull read against the sunset)
		local fl = S.P("Fill", Vector3.one * 0.2, G.Base * V(4, 6, 6)); fl.Transparency = 1
		local fpl = Instance.new("PointLight"); fpl.Color = Color3.fromRGB(255, 196, 150); fpl.Range = 18; fpl.Brightness = 1.4; fpl.Parent = fl
		task.spawn(function() S.camMove(c0, c1, 12, "linear") end)
		-- (start the close-up with the next round just coming off the stack)
		g2.t = CYCLE - 0.4
		for shot = 1, 3 do
			if shot == 2 then say("again") end
			waitCycle(g2, CS_RAM + 0.2)
			S.sound(SND.Clang, G.Base.Position + Vector3.new(0, 2, 0), 0.5, 0.9, false, 30)
			if shot == 1 then say("up") end
			S.wait(0.45)
			fireGun(g2, true)
			for j, g in GUNS do if g ~= g2 then task.delay(j * 0.25, function() fireGun(g, false) end) end end
			S.wait(1.7)
		end
		landings(8, 0.5)
	end

	-- 3. silhouettes against the sunset, the line firing again
	S.fov(40)
	S.focus(40, 40)
	local s0 = CFrame.lookAt(O + Vector3.new(66, 1.6, 9), O + Vector3.new(-60, 7, -2))
	S.camCF = s0
	task.spawn(function() S.camMove(s0, CFrame.lookAt(O + Vector3.new(72, 1.8, 13), O + Vector3.new(-60, 7, -2)), 6, "linear") end)
	S.wait(0.8)
	for i = #GUNS, 1, -1 do fireGun(GUNS[i], false); S.wait(0.5) end
	landings(6, 1.5)
	S.wait(1.2)
	-- counter-battery: the enemy has found them. A rising scream... shells burst in the stubble behind the line,
	-- the crews flatten, earth rains down on the guns
	for _, g in GUNS do g.cover = 1.6 end
	S.sound(SND.Whoosh, O + Vector3.new(0, 20, 20), 1, 0.7, false, 200)
	S.wait(0.8)
	for k = 1, 3 do
		local b = O + Vector3.new(rng:NextNumber(-40, 40), 0, rng:NextNumber(22, 48))
		S.bigBlast(b, 1.3, Color3.fromRGB(130, 110, 76))
		S.sound(SND.Expl2, b, 1, 0.9 + k * 0.05, false, 500)
		S.debris(b, 16, Color3.fromRGB(110, 92, 64), Enum.Material.Ground, 30, 1, 0.8)
		K.crater(b, 3, Color3.fromRGB(110, 90, 60), Color3.fromRGB(50, 40, 30))
		S.shake = math.max(S.shake, 1.5)
		S.wait(rng:NextNumber(0.35, 0.6))
	end
	S.wait(0.8)
	-- and the Priests answer, every gun at once
	for _, g in GUNS do task.spawn(fireGun, g, false) end
	landings(10, 1.2)
	S.wait(1.6)
	l = say("ceasefire")
	S.wait(math.max(1.6, l + 0.3))
	S.black(1.0)
	K.silence()
	S.wait(0.4)
end
