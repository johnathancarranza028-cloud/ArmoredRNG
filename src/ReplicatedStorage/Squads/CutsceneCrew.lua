--[[
	CutsceneCrew - the Katyusha battery's crew and their slit trench, for LegendaryCutscenes (BM13).
	Each truck's loader finishes at the rails and runs back to the trench behind the battery, where his mate is
	already down. Every man moves on his own: his own timing, stride, posture and way of taking cover - and every
	joint is driven by a spring, so poses flow into each other like a person's instead of snapping.
]]
return function(S, base, lanes, rng, A3, SQ)
	local tmpl = SQ:FindFirstChild("CutsceneProps") and SQ.CutsceneProps:FindFirstChild("SovietSoldier")
	local TZ = 13             -- the trench's centre line, behind the trucks
	local HALF = 1.15         -- half its width between the revetments
	local DEP = 1.35          -- parapet height above the floor
	local sink = 0.35         -- the floor is dug a little below the steppe
	local earth = Color3.fromRGB(86, 72, 54)
	local plank = Color3.fromRGB(92, 76, 56)

	-- THE TRENCH: a duckboarded floor, plank revetments on both walls held by stakes, an earth parapet in front
	-- crowned with sandbags, a lower parados behind, a traverse in the middle, the spare rockets in crates behind
	S.P("TrenchFloor", Vector3.new(46, 0.1, HALF * 2 + 0.2), base * CFrame.new(0, 0.02, TZ), Color3.fromRGB(58, 48, 38), Enum.Material.Mud)
	for x = -22.5, 22.5, 0.62 do
		S.P("Duckboard", Vector3.new(0.5, 0.06, 1.0), base * CFrame.new(x, 0.09, TZ) * A3(0, rng:NextNumber(-3, 3), 0), plank:Lerp(Color3.fromRGB(60, 50, 40), rng:NextNumber(0, 0.5)), Enum.Material.WoodPlanks)
	end
	for _, side in { -1, 1 } do
		local wz = TZ + side * HALF
		for row = 0, 3 do
			for seg = -2, 1 do
				S.P("Revet", Vector3.new(11.6, 0.3, 0.1), base * CFrame.new(seg * 11.5 + 5.75 + rng:NextNumber(-0.2, 0.2), 0.2 + row * 0.32, wz) * A3(rng:NextNumber(-1, 1), 0, rng:NextNumber(-0.6, 0.6)), plank:Lerp(Color3.fromRGB(70, 58, 44), rng:NextNumber(0, 0.6)), Enum.Material.WoodPlanks)
			end
		end
		for x = -22, 22, 2.2 do
			S.P("Stake", Vector3.new(0.16, DEP + 0.25, 0.16), base * CFrame.new(x + rng:NextNumber(-0.2, 0.2), (DEP + 0.25) / 2, wz - side * 0.1) * A3(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3)), Color3.fromRGB(64, 52, 40), Enum.Material.Wood)
		end
		-- the earth banked behind the boards, sloping down to the steppe (higher at the front)
		local hgt = side < 0 and DEP or DEP * 0.75
		local dep = side < 0 and 3.2 or 2.4
		for seg = -11, 10 do
			S.W("Bank", Vector3.new(2.15, hgt + rng:NextNumber(-0.08, 0.12), dep), base * CFrame.new(seg * 2.05 + 1.02, hgt / 2, wz + side * (dep / 2 + 0.05)) * A3(0, side < 0 and 180 or 0, 0), earth:Lerp(Color3.fromRGB(66, 60, 44), rng:NextNumber(0, 0.5)), Enum.Material.Mud)
			-- clods and tufts on the bank so it doesn't read as one smooth slab
			for _ = 1, 3 do
				local cx = seg * 2.05 + 1.02 + rng:NextNumber(-0.9, 0.9)
				local dz = rng:NextNumber(0.4, dep - 0.3)
				local hy = hgt * (1 - dz / dep)
				S.ball("Clod", Vector3.new(rng:NextNumber(0.4, 0.9), rng:NextNumber(0.2, 0.35), rng:NextNumber(0.4, 0.8)), base * CFrame.new(cx, hy, wz + side * (dz + 0.05)), earth:Lerp(Color3.fromRGB(60, 72, 40), rng:NextNumber(0, 0.6)), Enum.Material.Ground)
			end
		end
	end
	-- the trench's two ends, dug square and revetted
	for _, ex in { -23.2, 23.2 } do
		S.W("EndBank", Vector3.new(HALF * 2 + 4, DEP, 2.6), base * CFrame.new(ex + (ex < 0 and -1.3 or 1.3), DEP / 2, TZ - 0.4) * A3(0, ex < 0 and -90 or 90, 0), earth, Enum.Material.Mud)
		for row = 0, 3 do S.P("Revet", Vector3.new(0.1, 0.3, HALF * 2), base * CFrame.new(ex, 0.2 + row * 0.32, TZ), plank, Enum.Material.WoodPlanks) end
	end
	for x = -22, 22, 1.32 do
		S.sandbag(base * CFrame.new(x + rng:NextNumber(-0.1, 0.1), DEP + 0.2, TZ - HALF - 0.55) * A3(0, rng:NextNumber(-6, 6), 0), rng)
	end
	S.W("Traverse", Vector3.new(HALF * 2, DEP, 1.4), base * CFrame.new(0.7, DEP / 2, TZ) * A3(0, 90, 0), earth, Enum.Material.Mud)
	S.W("Traverse", Vector3.new(HALF * 2, DEP, 1.4), base * CFrame.new(-0.7, DEP / 2, TZ) * A3(0, -90, 0), earth, Enum.Material.Mud)
	for i = 0, 5 do
		local c = base * CFrame.new(-21 + i * 8.4, 0.32, TZ + 4.6) * A3(0, rng:NextNumber(-10, 10), 0)
		S.P("RocketCrate", Vector3.new(2.6, 0.6, 0.9), c, Color3.fromRGB(88, 74, 50), Enum.Material.WoodPlanks)
		for j = -1, 1 do S.P("SpareRocket", Vector3.new(2.3, 0.2, 0.2), c * CFrame.new(0, 0.38, j * 0.24), Color3.fromRGB(70, 78, 64), Enum.Material.Metal, Enum.PartType.Cylinder) end
	end
	-- the detailed infantryman (a skinned mesh): posed through his bones, taking the same joint names and the
	-- same conventions as an R15 rig, so every pose below works on either
	local INF = SQ:FindFirstChild("CutsceneProps") and SQ.CutsceneProps:FindFirstChild("SovietInfantry")
	-- (the run to the trench is the keyframed Run clip: feet planted, knees driving, arms pumping)
	local CP = require(SQ:WaitForChild("ClipPlayer"))
	local BONE = { Waist = "Bone.002", Neck = "Bone.014", RS = "Bone.008", RE = "Bone.009", LS = "Bone.006", LE = "Bone.007",
		RH = "Bone.024", RK = "Bone.025", LH = "Bone.020", LK = "Bone.021" }
	-- (he was modelled with his arms out at 45 degrees: this brings them down to his sides first)
	local FIX = { LS = CFrame.Angles(0, 0, math.rad(44)), RS = CFrame.Angles(0, 0, math.rad(-43)) }
	local function infantry(cf, height)
		local mm = INF:Clone()
		local root = mm.PrimaryPart
		mm:ScaleTo(height / INF:GetAttribute("H"))
		mm:PivotTo(cf)
		local J, Wr = {}, {}
		for k, n in BONE do
			local b = mm:FindFirstChild(n, true)
			if b then J[k] = b; Wr[k] = root.CFrame:ToObjectSpace(b.WorldCFrame).Rotation end
		end
		local pel = mm:FindFirstChild("Bone", true)
		local hip = pel and root.CFrame:PointToObjectSpace(pel.WorldPosition).Y or height * 0.6
		mm.Parent = S.folder
		local A = { Model = mm, Root = root, Hip = hip }
		function A.pose(t)
			for k, v in t do
				local b = J[k]
				if b then
					local R = v.Rotation
					if FIX[k] then R = R * FIX[k] end
					if k == "LE" then R = FIX.LS:Inverse() * R * FIX.LS elseif k == "RE" then R = FIX.RS:Inverse() * R * FIX.RS end
					b.Transform = Wr[k]:Inverse() * R * Wr[k]
				end
			end
		end
		function A.place(feet) root.CFrame = feet end
		A.pose({ LS = CFrame.new(), RS = CFrame.new() })
		return A
	end
	local function spawnMan(cf, height)
		if INF then
			local ok, A = pcall(infantry, cf, height)
			if ok and A then A.boned = true; return A end
		end
		return tmpl and S.actor(cf, height, tmpl)
	end
	if not (tmpl or INF) then return end

	-- THE MEN. How each finally takes cover - shuffled, so no two do it the same way
	local COVER = {
		{ LS = A3(150, 0, 32), RS = A3(150, 0, -32), LE = A3(115, 0, 0), RE = A3(115, 0, 0), Waist = A3(30, 0, 0), Neck = A3(26, 0, 0) },           -- hands over ears
		{ LS = A3(165, 0, 18), RS = A3(160, 0, -18), LE = A3(80, 0, 0), RE = A3(86, 0, 0), Waist = A3(36, 0, 0), Neck = A3(30, 0, 0) },             -- hands on helmet
		{ LS = A3(158, 0, 25), RS = A3(-10, 0, -8), LE = A3(105, 0, 0), RE = A3(20, 0, 0), Waist = A3(32, 8, 0), Neck = A3(22, -10, 0) },           -- one arm over the head
		{ LS = A3(60, 0, 10), RS = A3(60, 0, -10), LE = A3(95, 0, 0), RE = A3(95, 0, 0), Waist = A3(44, 0, 0), Neck = A3(34, 0, 0) },               -- hugging his knees
		{ LS = A3(130, 0, 40), RS = A3(130, 0, -40), LE = A3(130, 0, 0), RE = A3(130, 0, 0), Waist = A3(48, 0, 0), Neck = A3(20, 0, 0) },           -- face down, arms round his head
		{ LS = A3(145, 0, 34), RS = A3(152, 0, -28), LE = A3(120, 0, 0), RE = A3(110, 0, 0), Waist = A3(26, -10, 6), Neck = A3(24, 14, 0) },        -- ears, head turned away
		{ LS = A3(20, 0, 30), RS = A3(158, 0, -24), LE = A3(10, 0, 0), RE = A3(112, 0, 0), Waist = A3(28, 12, 0), Neck = A3(18, 8, 0) },            -- braced on one hand
		{ LS = A3(148, 0, 30), RS = A3(148, 0, -30), LE = A3(112, 0, 0), RE = A3(112, 0, 0), Waist = A3(14, 0, 0), Neck = A3(16, 0, 0), kneel = true }, -- kneeling, ears
	}
	for i = #COVER, 2, -1 do local j = rng:NextInteger(1, i); COVER[i], COVER[j] = COVER[j], COVER[i] end
	local men = {}
	local ci = 0
	for i, _ in lanes do
		local x = (i - 2.5) * 9
		for role = 1, 2 do
			ci += 1
			local M = {
				role = role, cover = COVER[(ci - 1) % #COVER + 1], ph = rng:NextNumber(0, 6),
				freq = rng:NextNumber(10.5, 13.5), amp = rng:NextNumber(32, 46), lean = rng:NextNumber(12, 24),
				armAmp = rng:NextNumber(26, 46), runT = rng:NextNumber(1.45, 1.95), hop = rng:NextNumber(0.75, 1.0),
				t0 = 0.35 + i * rng:NextNumber(0.28, 0.42), duck = rng:NextNumber(3.6, 4.6), kneel = rng:NextNumber() < 0.4,
				breath = rng:NextNumber(1.5, 2.2), cur = {},
			}
			M.e = base * CFrame.new(x + (role == 1 and 1.4 or -1.6) + rng:NextNumber(-0.4, 0.4), -sink, TZ + rng:NextNumber(-0.25, 0.25)) * A3(0, 180 + rng:NextNumber(-25, 25), 0)
			if role == 1 then
				M.s = base * CFrame.new(x + 2.1 + rng:NextNumber(-0.2, 0.3), 0, 1.6 + rng:NextNumber(-0.4, 0.4)) * A3(0, 90 + rng:NextNumber(-12, 12), 0)
				M.job = (i % 2 == 0) and "push" or "check"
				M.A = spawnMan(M.s, rng:NextNumber(2.95, 3.2))
			else
				M.watch = rng:NextNumber() < 0.6
				M.A = spawnMan(M.e, rng:NextNumber(2.95, 3.2))
			end
			if M.A then table.insert(men, M) end
		end
	end
	local function crouchLegs(M)
		if M.cover.kneel or M.kneel then return { RH = A3(88, 0, 0), RK = A3(-92, 0, 0), LH = A3(20, 0, 0), LK = A3(-120, 0, 0) }, 0.42 end
		return { RH = A3(84, 0, 4), LH = A3(66, 0, -4), RK = A3(-120, 0, 0), LK = A3(-98, 0, 0) }, 0.38
	end
	local function coverPose(M)
		local tg = {}
		for j, v in M.cover do if j ~= "kneel" then tg[j] = v end end
		local legs, drop = crouchLegs(M)
		for j, v in legs do tg[j] = v end
		return tg, drop
	end
	local life = 0
	S.every(function(dt)
		life += dt
		for _, M in men do
			local A = M.A
			local tg, feet
			local rate = 8
			if M.role == 1 then
				local t = life - M.t0
				if t < 0 then
					-- at the rails: one shoves the last rocket home, the other checks the clamps along the rail
					local w = math.sin((life + M.ph) * (M.job == "push" and 4.6 or 2.2))
					if M.job == "push" then
						tg = { LS = A3(108 + w * 10, 0, 6), RS = A3(102 + w * 10, 0, -6), LE = A3(30 - w * 16, 0, 0), RE = A3(36 - w * 16, 0, 0), Waist = A3(-4 + w * 3, 0, 0), Neck = A3(-16, 0, 0),
							RH = A3(-8 - w * 4, 0, 0), LH = A3(14, 0, 0), RK = A3(-6, 0, 0), LK = A3(-14, 0, 0) }
					else
						tg = { LS = A3(96, 0, 10), RS = A3(70 + w * 14, 0, -4), LE = A3(42, 0, 0), RE = A3(50 + w * 18, 0, 0), Waist = A3(10, w * 6, 0), Neck = A3(-10, w * 10, 0),
							RH = A3(4, 0, 0), LH = A3(-4, 0, 0), RK = A3(-8, 0, 0), LK = A3(-6, 0, 0) }
					end
					feet = M.s
				elseif t < M.runT then
					-- he turns, pushes off and runs for the trench, head down - then drops in over the parapet
					local k = t / M.runT
					local e = k * k * (3 - 2 * k)
					local p = M.s.Position:Lerp(M.e.Position + Vector3.new(0, sink, 0), e)
					local dir = (M.e.Position - M.s.Position) * Vector3.new(1, 0, 1)
					local turn = math.clamp(t / 0.3, 0, 1)
					turn = turn * turn * (3 - 2 * turn)
					local face = M.s.Rotation:Lerp(CFrame.lookAt(Vector3.zero, dir), turn) + p
					local ph = t * M.freq + M.ph
					local st = math.sin(ph)
					local spd = math.sin(math.min(1, k * 1.15) * math.pi * 0.5 + (k > 0.7 and (k - 0.7) * 3 or 0))
					spd = math.clamp(math.sin(k * math.pi) * 1.3, 0, 1)
					tg = {
						RH = A3(st * M.amp * spd + 8, 0, 0), LH = A3(-st * M.amp * spd + 8, 0, 0),
						RK = A3(-(math.max(0, -st) * 75 + 12) * spd - 6, 0, 0), LK = A3(-(math.max(0, st) * 75 + 12) * spd - 6, 0, 0),
						RS = A3(-st * M.armAmp * spd + 10, 0, -4), LS = A3(st * M.armAmp * spd + 10, 0, 4), RE = A3(65 + st * 15, 0, 0), LE = A3(65 - st * 15, 0, 0),
						Waist = A3(M.lean * spd, st * 7 * spd, 0), Neck = A3(-M.lean * 0.6 * spd, -st * 4 * spd, 0),
					}
					rate = 16
					tg.Waist = tg.Waist * A3(-15 * spd, 0, 0)
					local clipY = CP.Blend(tg, "Run", ph / (2 * math.pi), spd, 3)
					local bob = math.abs(math.cos(ph)) * 0.13 * spd * 0 + clipY
					if k > 0.68 then
						local h = math.clamp((k - 0.68) / 0.3, 0, 1)
						bob += math.sin(h * math.pi) * M.hop - h * sink
					end
					feet = face * CFrame.new(0, bob, 0)
				else
					local drop
					tg, drop = coverPose(M)
					feet = M.e * CFrame.new(0, -A.Hip * drop, 0)
					rate = 9
				end
			else
				if life < M.duck and M.watch then
					-- up at the parapet on his knees, looking over at the trucks, one hand on the sandbags
					tg = { LS = A3(70, 0, 8), RS = A3(20, 0, -6), LE = A3(60, 0, 0), RE = A3(20, 0, 0), Waist = A3(-4, math.sin(life * 0.7 + M.ph) * 10, 0), Neck = A3(-6, math.sin(life * 0.9 + M.ph) * 18, 0),
						RH = A3(88, 0, 0), RK = A3(-92, 0, 0), LH = A3(20, 0, 0), LK = A3(-118, 0, 0) }
					feet = M.e * A3(0, 180, 0) * CFrame.new(0, -A.Hip * 0.4, 0)
				elseif life < M.duck then
					-- crouched, waiting, glancing about
					local legs, drop = crouchLegs(M)
					tg = { LS = A3(34, 0, 8), RS = A3(34, 0, -8), LE = A3(50, 0, 0), RE = A3(46, 0, 0), Waist = A3(18, 0, 0), Neck = A3(4, math.sin(life * 1.1 + M.ph) * 22, 0) }
					for j, v in legs do tg[j] = v end
					feet = M.e * CFrame.new(0, -A.Hip * drop, 0)
				else
					local drop
					tg, drop = coverPose(M)
					feet = M.e * CFrame.new(0, -A.Hip * drop, 0)
				end
				rate = 6
			end
			for _, jn in { "Waist", "Neck" } do
				if tg[jn] then local rx, ry, rz = tg[jn]:ToEulerAnglesXYZ(); tg[jn] = CFrame.Angles(-rx, ry, rz) end
			end
			-- breathing on top of whatever he's doing
			if tg.Waist then tg.Waist = tg.Waist * A3(math.sin(life * M.breath + M.ph) * 1.4, 0, 0) end
			-- the springs: every joint, and the body itself, ease toward their targets - nothing ever snaps
			local pose = {}
			local k2 = 1 - math.exp(-dt * rate)
			for j, v in tg do
				M.cur[j] = (M.cur[j] or v):Lerp(v, k2)
				pose[j] = M.cur[j]
			end
			A.pose(pose)
			M.last = M.last and M.last:Lerp(feet, 1 - math.exp(-dt * (rate + 6))) or feet
			A.place(A.boned and M.last or M.last)
		end
	end)
end
