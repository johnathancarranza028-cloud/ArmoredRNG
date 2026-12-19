local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	COMET - "The Rhine". Wesel, late March 1945. 11th Armoured Division's new Comets cross the Rhine on a
	Royal Engineers' Bailey pontoon bridge, under the drifting white of the smoke screen that hid the crossings.
	Grey morning, the river wide and fast. The water first; then the bridge reaching out across it on its boats, the
	yellow class sign at the ramp. The column comes down onto the deck - the pontoons dip and the water slaps under
	each one as the tank goes over. Across the river, up off the far landing bay, and then the Comet does what it was
	built for: the Meteor engine opens up and it goes, fast, up the dyke road past the camera into Germany.
	(11th Armoured reached the Baltic at Lubeck on 2 May - five weeks later.)
	No music, no voices. Foliage is the real tree models, never balls.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1945)
	local E = require(script.Parent.CutsceneExtras)(S, X, K)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local at = E.at

	-- ======================================== LOOK ========================================
	S.light({ ClockTime = 9.2, Brightness = 1.7, Ambient = Color3.fromRGB(120, 124, 130), OutdoorAmbient = Color3.fromRGB(150, 156, 166),
		FogColor = Color3.fromRGB(176, 182, 188), FogStart = 60, FogEnd = 650, ExposureCompensation = 0.2, GeographicLatitude = 51,
		Atmosphere = { Density = 0.38, Color = Color3.fromRGB(196, 200, 206), Decay = Color3.fromRGB(130, 134, 140), Haze = 2.2, Glare = 0, Offset = 0.06 } })
	S.grade({ Contrast = 0.16, Saturation = -0.22, Tint = Color3.fromRGB(240, 244, 250) })
	S.overcast(Color3.fromRGB(150, 156, 164), 150)
	S.groundAt = function() return O.Y end

	-- ======================================== THE RIVER ========================================
	-- the Rhine runs along X; the bridge crosses it along Z, near bank at +Z, far (German) bank at -Z
	local RH = 52                        -- (half the river's width)
	local WY = -1.4                      -- water level
	local GRASS = Color3.fromRGB(86, 96, 62)
	local water = S.P("Water", Vector3.new(900, 0.4, RH * 2 + 8), CFrame.new(at(0, WY, 0)), Color3.fromRGB(62, 70, 64), Enum.Material.SmoothPlastic)
	water.Reflectance = 0.12; water.CastShadow = false
	S.P("RiverBed", Vector3.new(900, 0.4, RH * 2 + 8), CFrame.new(at(0, WY - 3, 0)), Color3.fromRGB(52, 50, 42), Enum.Material.Mud)
	for _, s in { -1, 1 } do
		S.P("Bank", Vector3.new(900, 2, 400), CFrame.new(at(0, -1, s * (RH + 200))), GRASS, Enum.Material.Grass)
		-- the bank slopes down into the water: a muddy foreshore
		local w = K.wedge(Vector3.new(900, 1.6, 5), CFrame.new(at(0, WY + 0.2, s * (RH + 2.5))) * A3(0, s > 0 and 180 or 0, 0), Color3.fromRGB(96, 86, 66), Enum.Material.Mud)
		w.CastShadow = false
	end
	-- the flood dyke on each side, with its road along the top, and the approach roads down to the bridge
	for _, s in { -1, 1 } do
		local dz = s * (RH + 26)
		-- (a gap cut through it where the road goes)
		local gx0, gx1 = s > 0 and -7 or -13, s > 0 and 7 or 5
		K.bank(at(-450, 0, dz), at(gx0, 0, dz), 3, 16, Color3.fromRGB(92, 102, 64), Enum.Material.Grass)
		K.bank(at(gx1, 0, dz), at(450, 0, dz), 3, 16, Color3.fromRGB(92, 102, 64), Enum.Material.Grass)
	end
	S.P("Approach", Vector3.new(7, 0.12, 60), CFrame.new(at(0, 0.06, RH + 30)), Color3.fromRGB(104, 94, 78), Enum.Material.Mud)
	S.P("Exit", Vector3.new(7, 0.12, 60), CFrame.new(at(0, 0.06, -RH - 30)), Color3.fromRGB(104, 94, 78), Enum.Material.Mud)
	-- (cut through the dykes for the roads)
	for _, s in { -1, 1 } do S.P("Cut", Vector3.new(8, 0.14, 16), CFrame.new(at(0, 0.07, s * (RH + 26))), Color3.fromRGB(100, 90, 74), Enum.Material.Mud) end
	-- the far side: Wesel in ruins along the skyline, poplars and willows on the banks
	for _, side in { -1, 1 } do
		K.street(at(side * 40, 0, -RH - 70), at(side * 260, 0, -RH - 70), Vector3.new(0, 0, 1), { Cols = { Color3.fromRGB(118, 104, 92), Color3.fromRGB(106, 82, 70), Color3.fromRGB(124, 118, 110) },
			Ruined = true, RuinK = 1, FMin = 2, FMax = 4, MinW = 14, MaxW = 22, Pitched = true, Holes = 0.7 })
	end
	K.westChurch(CFrame.new(at(70, 0, -RH - 110)), Color3.fromRGB(140, 126, 110))
	for _ = 1, 10 do K.blaze(at(rng:NextNumber(-200, 200), rng:NextNumber(4, 10), -RH - rng:NextNumber(70, 110)), rng:NextNumber(1.5, 3)) end
	for _, s in { -1, 1 } do
		for k = 1, 22 do
			local x = rng:NextNumber(-220, 220)
			if math.abs(x) > 14 then K.prop(rng:NextNumber() < 0.6 and "Birch" .. rng:NextInteger(1, 6) or "Oak" .. rng:NextInteger(1, 6), at(x, 0, s * (RH + rng:NextNumber(8, 16))), rng:NextNumber(20, 30), 3) end
		end
	end
	K.horizon(GRASS, Enum.Material.Grass, 0, { HR0 = 500, HR1 = 700, FarmN = 3 })
	-- the smoke screen: low white smoke drifting along the river from the generators upstream
	local smokeEms = {}
	-- (thin over the bridge itself; thicker downstream where the generators' smoke has gathered)
	for k = -3, 3 do
		local x = k * 70 + 35
		table.insert(smokeEms, E.mist(at(x, 2.5, rng:NextNumber(-20, 20)), Vector3.new(60, 3, 90), math.abs(x) < 40 and 2 or 5, Color3.fromRGB(224, 226, 228), math.abs(x) < 40 and 0.9 or 0.82))
	end
	E.mist(at(0, 0.5, 0), Vector3.new(300, 1, 100), 3, Color3.fromRGB(196, 204, 210), 0.9)
	local river = S.sound(SND.Wind, at(0, 0, 0), 0.25, 0.7, true, 200)

	-- ======================================== THE BRIDGE ========================================
	-- Class 40 Bailey pontoon bridge: floating bays, each a deck of chesses on stringers across a pair of
	-- pontoons, the kerbs (ribands) along the edges; at each end a landing bay of Bailey panels down to the bank
	local DW = 5.4                       -- roadway width
	local BAY = 6                        -- bay length
	local STEEL = Color3.fromRGB(86, 90, 76)
	local TIMBER = Color3.fromRGB(116, 100, 76)
	local bays = {}
	for z = -RH + BAY / 2 + 6, RH - BAY / 2 - 6, BAY do
		local parts = {}
		local function bp(n, s, c, col, m, sh) local p = S.P(n, s, CFrame.new(at(0, 0, z)) * c, col, m, sh); table.insert(parts, { p, c }); return p end
		bp("Deck", Vector3.new(DW, 0.25, BAY - 0.08), CFrame.new(0, -0.125, 0), TIMBER, Enum.Material.WoodPlanks)
		for _, s in { -1, 1 } do
			bp("Riband", Vector3.new(0.35, 0.35, BAY - 0.08), CFrame.new(s * (DW / 2 + 0.1), 0.15, 0), TIMBER:Lerp(Color3.new(0, 0, 0), 0.2), Enum.Material.Wood)
			bp("Stringer", Vector3.new(0.4, 0.5, BAY), CFrame.new(s * 1.6, -0.5, 0), STEEL, Enum.Material.Metal)
			-- a pontoon under each side: a steel boat, its bow pointing upstream
			bp("Pontoon", Vector3.new(7.2, 1.3, 2.0), CFrame.new(s * 0, -1.2, s * 1.4), STEEL, Enum.Material.Metal)
		end
		bp("Saddle", Vector3.new(DW - 0.4, 0.3, 0.5), CFrame.new(0, -0.75, 0), STEEL, Enum.Material.Metal)
		-- the bow: a wedge so the boats point into the current
		for _, s in { -1, 1 } do
			local w = K.wedge(Vector3.new(2.0, 1.3, 1.8), CFrame.new(at(-4.5, -1.2, z + s * 1.4)) * A3(0, -90, 0), STEEL, Enum.Material.Metal)
			table.insert(parts, { w, CFrame.new(-4.5, -1.2, s * 1.4) * A3(0, -90, 0) })
		end
		-- the water piling against the bows
		local foam = S.smoke(at(-5.6, WY + 0.3, z), 0, 0.8, Color3.fromRGB(220, 224, 220), 1.2, 1.4, Vector3.new(0, 0.3, 0), 60)
		foam.Rate = 3
		local fe = E.keep(foam)
		table.insert(bays, { z = z, parts = parts, dip = 0, foam = fe })
	end
	-- the landing bays: Bailey panels (the lattice side trusses) from the last pontoon up onto the bank
	for _, s in { -1, 1 } do
		local z0 = s * (RH - 6)
		local z1 = s * (RH + 6)
		local zc = (z0 + z1) / 2
		S.P("LandingDeck", Vector3.new(DW, 0.25, 12), CFrame.new(at(0, -0.125, zc)), TIMBER, Enum.Material.WoodPlanks)
		for _, sx in { -1, 1 } do
			local x = sx * (DW / 2 + 0.6)
			S.P("PanelChord", Vector3.new(0.3, 0.3, 12), CFrame.new(at(x, 0.2, zc)), STEEL, Enum.Material.Metal)
			S.P("PanelChord", Vector3.new(0.3, 0.3, 12), CFrame.new(at(x, 1.75, zc)), STEEL, Enum.Material.Metal)
			for k = 0, 3 do
				local za = zc - 6 + k * 3
				S.P("PanelPost", Vector3.new(0.26, 1.6, 0.26), CFrame.new(at(x, 0.97, za)), STEEL, Enum.Material.Metal)
				local a, b = at(x, 0.25, za), at(x, 1.7, za + 3)
				S.P("PanelBrace", Vector3.new(0.2, 0.2, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), STEEL, Enum.Material.Metal)
			end
			S.P("PanelPost", Vector3.new(0.26, 1.6, 0.26), CFrame.new(at(x, 0.97, zc + 6)), STEEL, Enum.Material.Metal)
		end
		-- the yellow bridge classification sign on its post at the ramp
		local sp = at(-DW / 2 - 2.2, 0, s * (RH + 9))
		S.P("SignPost", Vector3.new(0.15, 2.6, 0.15), CFrame.new(sp + Vector3.new(0, 1.3, 0)), Color3.fromRGB(90, 80, 64), Enum.Material.Wood)
		local disc = S.P("ClassSign", Vector3.new(0.08, 1.2, 1.2), CFrame.new(sp + Vector3.new(0, 2.7, 0)) * A3(0, 90, 0), Color3.fromRGB(226, 186, 40), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Left; g.CanvasSize = Vector2.new(100, 100); g.Parent = disc
		local tl = Instance.new("TextLabel"); tl.Size = UDim2.fromScale(1, 1); tl.BackgroundTransparency = 1; tl.Text = "40"; tl.Font = Enum.Font.GothamBlack
		tl.TextScaled = true; tl.TextColor3 = Color3.fromRGB(20, 20, 20); tl.Parent = g
		local g2 = g:Clone(); g2.Face = Enum.NormalId.Right; g2.Parent = disc
	end
	-- anchor cables upstream, holding the bridge against the current
	for _, b in bays do
		if math.floor(b.z) % 3 == 0 then
			local a, c = at(-5, -0.8, b.z), at(-40, WY, b.z + rng:NextNumber(-4, 4))
			S.P("Cable", Vector3.new(0.06, 0.06, (c - a).Magnitude), CFrame.lookAt((a + c) / 2, c), Color3.fromRGB(40, 40, 38), Enum.Material.Metal).CastShadow = false
		end
	end
	-- the bays dip under the load: each one sinks with the weight on it and rocks back up, slapping the water
	local loads = {}
	S.every(function(dt)
		for _, b in bays do
			local want = 0
			for _, T in loads do
				local dz = math.abs(T.Base.Position.Z - (O.Z + b.z))
				if dz < 7 then want = math.max(want, 0.32 * (1 - dz / 7)) end
			end
			local was = b.dip
			b.dip += (want - b.dip) * math.min(1, dt * 4)
			if math.abs(b.dip - was) > 1e-4 then
				local list, cfs = {}, {}
				for _, e in b.parts do table.insert(list, e[1]); table.insert(cfs, CFrame.new(at(0, -b.dip, b.z)) * e[2]) end
				workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			end
			if want > 0.2 and not b.hit then
				b.hit = true
				for _, s in { -1, 1 } do S.smoke(at(s * 3.6, WY + 0.2, b.z), 8, 0.6, Color3.fromRGB(214, 220, 220), 3, 0.9, Vector3.new(s, 0.6, 0), 50) end
				b.foam.Rate = 10
			elseif want < 0.05 and b.hit then b.hit = false; b.foam.Rate = 3 end
		end
	end)
	local function deckY(z)
		for _, b in bays do if math.abs(z - (O.Z + b.z)) < BAY / 2 then return -b.dip end end
		return 0
	end

	-- ======================================== THE COMETS ========================================
	local function route(x0)
		return E.path({ at(x0, 0, RH + 70), at(x0, 0, RH + 40), at(0, 0, RH + 14), at(0, 0, 0), at(0, 0, -RH - 14), at(-2, 0, -RH - 36), at(-10, 0, -RH - 60), at(-26, 0, -RH - 90) })
	end
	local pathA, LA = route(0)
	local A = S.tank("Comet", pathA(30))
	if not A then return end
	local B = S.tank("Comet", pathA(8))
	local C = S.tank("Comet", pathA(0), { Lite = 0.4 })
	table.insert(loads, A); if B then table.insert(loads, B) end; if C then table.insert(loads, C) end
	-- (the tank rides the dipping deck: its height follows the bay under it)
	local function onDeck(path) return function(s) local cf = path(s); return cf + Vector3.new(0, deckY(cf.Position.Z), 0) end end
	local drvA = K.drive(A, onDeck(pathA), 0); drvA.s = 30; drvA.want = 0
	local drvB = B and K.drive(B, onDeck(pathA), 0); if drvB then drvB.s = 8; drvB.want = 0 end
	local drvC = C and K.drive(C, onDeck(pathA), 0); if drvC then drvC.s = 0; drvC.want = 0 end

	-- ======================================== THE FILM (about 30 seconds) ========================================
	-- each cut puts the column where the shot needs it; the three tanks keep their spacing
	local function place(sA, want)
		drvA.s = sA; drvA.v = want; drvA.want = want
		if drvB then drvB.s = math.max(0, sA - 17); drvB.v = want; drvB.want = want end
		if drvC then drvC.s = math.max(0, sA - 34); drvC.v = want; drvC.want = want end
	end
	-- a shell into the river: a column of white water beside the bridge, spray drumming on the deck
	local function waterShell(p)
		S.sound(E.SFX.Incoming, p + Vector3.new(0, 10, 0), 0.7, 0.75, false, 120)
		S.wait(0.5)
		S.flash(p + Vector3.new(0, 1, 0), 4, Color3.fromRGB(255, 220, 170), 0.08)
		S.emitter(CFrame.lookAt(p, p + Vector3.yAxis), {
			Texture = E.TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(226, 232, 234)),
			Size = S.NS(0, 2, 0.4, 4.5, 1, 6), Transparency = S.NS(0, 0, 0.6, 0.3, 1, 1),
			Lifetime = NumberRange.new(1.6, 2.4), Speed = NumberRange.new(26, 40), SpreadAngle = Vector2.new(9, 9),
			EmissionDirection = Enum.NormalId.Front, Drag = 1.1, Acceleration = Vector3.new(0, -30, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), LightInfluence = 1,
		}, 34)
		S.emitter(CFrame.lookAt(p, p + Vector3.yAxis), {
			Texture = "rbxassetid://241594419", Color = ColorSequence.new(Color3.fromRGB(220, 226, 230)),
			Size = S.NS(0, 0.18, 1, 0.1), Transparency = S.NS(0, 0.1, 1, 1), Lifetime = NumberRange.new(1.2, 2),
			Speed = NumberRange.new(14, 30), SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, -40, 0), LightInfluence = 1,
		}, 80)
		S.shockwave(p + Vector3.new(0, 0.2, 0), 10, Color3.fromRGB(210, 218, 220), 2)
		S.sound(SND.Expl, p, 1, 0.8, false, 250); S.sound(SND.Tail, p, 0.6, 0.9, false, 500)
		S.shake = math.max(S.shake or 0, 0.9)
	end

	-- 1. (0-4.5 s) the water, then the bridge reaching across it
	S.fov(42)
	S.focus(6, 4)
	local w0 = CFrame.lookAt(at(-8, WY + 0.6, 8), at(-3.6, -0.9, 2))
	S.camCF = w0
	E.cranef({ w0.Position, at(-9, WY + 2.5, 12), at(-14, 4, 22) }, { at(-3.6, -0.9, 2), at(-1, -0.5, -8), at(0, 0, -30) }, 3.5, nil)
	S.unblack(1.0)
	K.card({ "THE RHINE AT WESEL", "Late March 1945" }, 3.2)
	E.rack(6, 40, 4, 60, 3)
	S.wait(3.4)

	-- 2. (4.5-10 s) at the ramp, by the yellow class sign: the Comet comes down and rolls out onto the deck
	place(32, 5.5)
	local r0 = at(-6.8, 1.3, RH + 1)
	S.fov(44)
	local stopR = E.watch(r0, A, Vector3.new(0, 1.8, -1))
	local tR = 0
	while tR < 4.0 do
		S.focus((A.Base.Position - r0).Magnitude, 6)
		S.wait(0.05); tR += 0.05
	end
	stopR()

	-- 3. (10-17 s) from the water, tracking alongside: the bays dip under it - and a shell lands in the river
	place(98, 5)
	S.fov(40)
	S.focus(13, 10)
	local ride = S.every(function()
		local p = A.Base.Position
		S.camCF = CFrame.lookAt(Vector3.new(O.X + 13, O.Y + WY + 1.3, p.Z + 5), p + Vector3.new(0, 1.6, -1))
	end)
	S.wait(1.8)
	SCN.spawn(waterShell, Vector3.new(A.Base.Position.X - 7, O.Y + WY + 0.2, A.Base.Position.Z - 5))
	S.wait(1.4)
	-- (the commander ducks; the turret swings round to the far bank, the column doesn't stop)
	local _, travStop
	if A.Turret then _, travStop = K.traverse(A, function() return (A.Base * CFrame.new(-12, 2.2, -60)).Position end, 0.45) end
	S.wait(2.2)
	ride()
	if travStop then travStop() end
	if A.Turret then A.Turret.Yaw = math.rad(-9); A.Turret.Pitch = 0.02; A.place() end

	-- 4. (17-25 s) off the far landing bay: the Meteor opens up and it goes - past the lens, mud flying
	place(LA * 0.7, 9)
	drvA.acc = 4; drvA.want = 11
	if A.__eng then A.__eng.Volume = math.min(1.6, A.__eng.Volume * 1.8) end
	local mud = S.smoke(A.Base.Position, 0, 0.9, Color3.fromRGB(86, 74, 56), 4, 1.2, Vector3.new(0, 0.6, 1), 40)
	mud.Rate = 30
	local mudE, mudA = E.keep(mud)
	mudE.Acceleration = Vector3.new(0, -24, 0)
	local mudStop = S.every(function() mudA.CFrame = CFrame.lookAt((A.Base * CFrame.new(0, 0.4, 4.6)).Position, (A.Base * CFrame.new(0, 2.5, 9)).Position) end)
	local pc = at(-11, 1.0, -RH - 44)
	S.fov(52)
	local stopP = E.watch(pc, A, Vector3.new(0, 1.8, 0))
	local tP = 0
	while tP < 6.5 do
		S.focus(math.max(5, (A.Base.Position - pc).Magnitude), 6)
		S.wait(0.05); tP += 0.05
	end
	stopP(); mudStop(); mudE.Enabled = false

	-- 5. (25-31 s) high over the crossing: the column still coming over behind it, the smoke rolling
	place(150, 5)
	S.fov(48)
	S.focus(80, 100)
	local h0, h1 = at(40, 20, -RH - 30), at(46, 26, -RH - 18)
	S.camCF = CFrame.lookAt(h0, at(0, 0, 0))
	E.cranef({ h0, h1 }, { at(-4, 0, -10), at(0, 0, 10) }, 6, "linear")
	E.look({ Brightness = 2.2, ExposureCompensation = 0.3 }, { Saturation = -0.12, Tint = Color3.fromRGB(252, 246, 236) }, 4)
	S.wait(0.6)
	K.card({ "11th Armoured Division.", "The Rhine to the Baltic in five weeks." }, 3.0)
	S.wait(3.2)
	S.black(0.8)
	K.silence()
	S.wait(0.3)
end
