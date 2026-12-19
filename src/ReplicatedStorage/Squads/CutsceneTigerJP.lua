local SCN = require(script.Parent:WaitForChild("CutsceneThreads"))   -- (threads and tweens a skipped film must stop: see CutsceneThreads)
--[[
	CutsceneTigerJP - "The voyage that never was". Japan paid for Tiger 250 455 in 1943 and it never left Germany:
	no ship or submarine could get it through. Here one did. The hold of a blockade-runner somewhere on the long
	way to Kobe: dark, the hull creaking, caged lamps swinging as she rolls. A crate the size of a house, stencilled
	in German and Japanese. Up on deck the hatch boards come off one by one and the noon sun cuts down into the
	hold; the derrick's hook comes down, takes the lid away up into the light, and the four sides fall open - and
	there it is, the Tiger in Japanese colours, the pool of sunlight swinging back and forth across it with the
	roll of the ship. Last, up toward the hatch and the sky, gulls going over.
	No voices, no music: the sea on the hull, creaking, the boards, the winch, the crash of the crate, the gulls.
]]
return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 1944)
	local A3, SND, O, rng = X.A3, X.SND, S.O, K.rng
	local RunService = game:GetService("RunService")
	local Lighting = game:GetService("Lighting")
	local SQ = script.Parent
	local SFX = { Sea = "rbxassetid://9112828981", Gulls = "rbxassetid://9112870701", Boards = "rbxassetid://9119128490",
		Winch = "rbxassetid://9113766302", Crash = "rbxassetid://9126260819" }
	local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
	local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
	local VOL = S.vol or 1
	local NOON = 12.0
	S.light({ ClockTime = NOON, Brightness = 3.2, Ambient = Color3.fromRGB(24, 25, 30), OutdoorAmbient = Color3.fromRGB(64, 68, 76),
		FogColor = Color3.fromRGB(170, 186, 200), FogStart = 200, FogEnd = 1200, ExposureCompensation = 0.25, GeographicLatitude = 22,
		EnvironmentDiffuseScale = 0.1, EnvironmentSpecularScale = 0.5,
		Atmosphere = { Density = 0.3, Color = Color3.fromRGB(190, 204, 216), Decay = Color3.fromRGB(110, 120, 130), Haze = 1, Glare = 0.6, Offset = 0 } })
	local EXP = 1.4
	local function expTo(v, T)
		SCN.spawn(function()
			local a, t = EXP, 0
			while t < T do t += RunService.RenderStepped:Wait() * S.speed(); local k = math.min(1, t / T); EXP = a + (v - a) * k * k * (3 - 2 * k) end
		end)
	end
	S.grade({ Contrast = 0.24, Saturation = -0.12, Tint = Color3.fromRGB(246, 242, 236) })
	S.groundAt = function() return O.Y end

	-- the hold's frame: its long axis X, the roll swinging the sun across Z (the line the noon sun moves along)
	local d1 = Lighting:GetSunDirection()
	Lighting.ClockTime = NOON + 0.5
	local d2 = Lighting:GetSunDirection()
	Lighting.ClockTime = NOON
	local ew = (d2 - d1) * Vector3.new(1, 0, 1)
	ew = ew.Magnitude > 1e-4 and ew.Unit or Vector3.zAxis
	local xa = Vector3.yAxis:Cross(ew).Unit
	local H = CFrame.fromMatrix(O, xa, Vector3.yAxis, xa:Cross(Vector3.yAxis))
	local function at(x, y, z) return H:PointToWorldSpace(Vector3.new(x, y, z)) end
	local function cf(x, y, z, ry, rx, rz) return H * CFrame.new(x, y, z) * A3(rx or 0, ry or 0, rz or 0) end
	local function P(name, size, c, col, mat, shape) return S.P(name, size, c, col, mat or Enum.Material.SmoothPlastic, shape) end
	local function smooth(k) return k * k * (3 - 2 * k) end
	local function cr(a, b, c, d, u) return 0.5 * ((2 * b) + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * b - a - 3 * c + d) * u * u * u) end
	local function spline(pts, k)
		local n = #pts
		if n == 1 then return pts[1] end
		local f = k * (n - 1)
		local i = math.min(n - 1, math.floor(f) + 1)
		return cr(pts[math.max(1, i - 1)], pts[i], pts[i + 1], pts[math.min(n, i + 2)], f - (i - 1))
	end
	-- the roll of the ship (seconds of film time)
	local filmT = 0
	local ROLLP = 7.5
	local function roll(t) return math.sin(t * 2 * math.pi / ROLLP) end
	S.every(function(dt) filmT += dt end)
	local function breath(c)
		local t = os.clock()
		return c * CFrame.Angles(math.rad(math.sin(t * 0.7) * 0.2), math.rad(math.sin(t * 0.53 + 2) * 0.25), math.rad(roll(filmT - 0.6) * 0.9))
	end
	local function crane(ps, ts, T, ease)
		local t = 0
		while t < T do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = (ease or smooth)(math.min(1, t / T))
			S.camCF = breath(CFrame.lookAt(spline(ps, k), spline(ts, k)))
		end
	end
	-- the sun swings with the roll (a few degrees either way)
	S.every(function() Lighting.ClockTime = NOON + 0.42 * roll(filmT); Lighting.ExposureCompensation = EXP end)

	-- ================================== THE HOLD ==================================
	local LX, LZ, DECK = 16, 10, 12
	local SHELL = Color3.fromRGB(78, 66, 56)
	local STEEL = Color3.fromRGB(58, 56, 52)
	local PAINT = Color3.fromRGB(96, 92, 80)
	P("Floor", Vector3.new(LX * 2, 0.4, LZ * 2), cf(0, -0.2, 0), STEEL, Enum.Material.Metal)
	for z = -LZ + 1, LZ - 1, 1.1 do P("Dunnage", Vector3.new(LX * 2 - 1, 0.08, 0.9), cf(0, 0.04, z), Color3.fromRGB(78, 62, 44), Enum.Material.WoodPlanks) end
	for _, s in { -1, 1 } do
		P("Shell", Vector3.new(LX * 2, DECK, 0.4), cf(0, DECK / 2, s * (LZ + 0.2)), SHELL, Enum.Material.Metal)
		P("Bilge", Vector3.new(LX * 2, 0.3, 2.6), cf(0, 0.9, s * (LZ - 0.9)) * A3(s * 40, 0, 0), SHELL, Enum.Material.Metal)
		for x = -LX + 1, LX - 1, 1.5 do P("Frame", Vector3.new(0.18, DECK, 0.4), cf(x, DECK / 2, s * (LZ - 0.2)), PAINT, Enum.Material.Metal) end
		for _, y in { 4, 8 } do P("Stringer", Vector3.new(LX * 2, 0.25, 0.5), cf(0, y, s * (LZ - 0.25)), PAINT, Enum.Material.Metal) end
	end
	for _, s in { -1, 1 } do
		P("Bulkhead", Vector3.new(0.4, DECK, LZ * 2), cf(s * (LX + 0.2), DECK / 2, 0), SHELL, Enum.Material.Metal)
		for z = -LZ + 1.5, LZ - 1.5, 1.8 do P("Stiffener", Vector3.new(0.35, DECK, 0.15), cf(s * (LX - 0.15), DECK / 2, z), PAINT, Enum.Material.Metal) end
	end
	-- a ladder up the after bulkhead
	for y = 0.6, DECK - 0.6, 0.55 do P("Rung", Vector3.new(0.06, 0.06, 0.9), cf(-LX + 0.45, y, 6.5), Color3.fromRGB(110, 104, 92), Enum.Material.Metal) end
	for _, z in { 6.05, 6.95 } do P("LadderRail", Vector3.new(0.08, DECK, 0.08), cf(-LX + 0.45, DECK / 2, z), Color3.fromRGB(110, 104, 92), Enum.Material.Metal) end

	-- ================================== THE TIGER AND ITS CRATE ==================================
	local SKID = 0.35
	local TCF = cf(0, SKID, 0, -90)
	local T = S.tank("TigerJP", TCF)
	local bbC, bbS = TCF, Vector3.new(5.07, 5.16, 11.5)
	if T then bbC, bbS = T.Model:GetBoundingBox() end
	-- the hatch is put where the noon sun through it lands on the turret
	local sd = Lighting:GetSunDirection()
	local tgtTop = at(0, 4.6, 0)
	local hatchW = tgtTop + sd * ((O.Y + DECK - tgtTop.Y) / math.max(0.3, sd.Y))
	local hl = H:PointToObjectSpace(hatchW)
	local HXc, HZc = math.clamp(hl.X, -3, 3), math.clamp(hl.Z, -2.5, 2.5)
	local HW, HL = 6, 8              -- (hatch: 6 across Z, 8 along X)
	-- the deck overhead: plating round the hatch, the beams under it, the coaming round the opening
	local function deck(x0, x1, z0, z1)
		if x1 - x0 > 0.01 and z1 - z0 > 0.01 then P("Deck", Vector3.new(x1 - x0, 0.4, z1 - z0), cf((x0 + x1) / 2, DECK + 0.2, (z0 + z1) / 2), STEEL, Enum.Material.Metal) end
	end
	local hx0, hx1, hz0, hz1 = HXc - HL / 2, HXc + HL / 2, HZc - HW / 2, HZc + HW / 2
	deck(-LX - 0.4, hx0, -LZ - 0.4, LZ + 0.4); deck(hx1, LX + 0.4, -LZ - 0.4, LZ + 0.4)
	deck(hx0, hx1, -LZ - 0.4, hz0); deck(hx0, hx1, hz1, LZ + 0.4)
	for x = -LX + 1, LX - 1, 2 do
		if x < hx0 - 0.3 or x > hx1 + 0.3 then
			P("Beam", Vector3.new(0.3, 0.6, LZ * 2), cf(x, DECK - 0.3, 0), PAINT, Enum.Material.Metal)
		else
			P("Beam", Vector3.new(0.3, 0.6, hz0 + LZ), cf(x, DECK - 0.3, (-LZ + hz0) / 2), PAINT, Enum.Material.Metal)
			P("Beam", Vector3.new(0.3, 0.6, LZ - hz1), cf(x, DECK - 0.3, (hz1 + LZ) / 2), PAINT, Enum.Material.Metal)
		end
	end
	for _, z in { hz0, hz1 } do P("Coaming", Vector3.new(HL + 0.6, 1.6, 0.3), cf(HXc, DECK + 0.4, z + (z == hz0 and -0.15 or 0.15)), PAINT, Enum.Material.Metal) end
	for _, x in { hx0, hx1 } do P("Coaming", Vector3.new(0.3, 1.6, HW), cf(x + (x == hx0 and -0.15 or 0.15), DECK + 0.4, HZc), PAINT, Enum.Material.Metal) end
	-- the hatch boards, laid across the opening on the coaming
	local boards = {}
	for i = 1, 8 do
		local x = hx0 + (i - 0.5) * HL / 8
		local b = P("HatchBoard", Vector3.new(HL / 8 - 0.04, 0.22, HW + 0.4), cf(x, DECK + 1.3, HZc), Color3.fromRGB(92, 74, 52), Enum.Material.WoodPlanks)
		table.insert(boards, { P = b, CF = b.CFrame })
	end
	-- the world up top: sky, a mast, a derrick boom over the hatch, the two hands at the coaming
	P("Mast", Vector3.new(0.6, 30, 0.6), cf(HXc - 7, DECK + 15, HZc + 6), Color3.fromRGB(180, 176, 166), Enum.Material.Metal)
	local boomTop = at(HXc, DECK + 14, HZc)
	do
		local a, b = at(HXc - 7, DECK + 2, HZc + 6), boomTop
		P("Boom", Vector3.new(0.35, 0.35, (a - b).Magnitude), CFrame.lookAt((a + b) / 2, b), Color3.fromRGB(170, 166, 156), Enum.Material.Metal)
	end
	local tmpl = SQ.CrewSoldiers:FindFirstChild("Japan")
	local sailors = {}
	for _, d in { { hx0 - 0.9, hz1 + 0.4 }, { hx1 + 0.8, hz0 - 0.5 } } do
		local A = S.actor(CFrame.lookAt(at(d[1], DECK + 0.4, d[2]), at(HXc, DECK + 0.4, HZc)), 2.5, tmpl)
		if A then
			for _, p in A.Model:GetDescendants() do
				if p:IsA("BasePart") then
					if p.Name:find("Helmet") or p.Name:find("Rifle") or p.Name:find("Pouch") then p:Destroy()
					elseif p.Name:match("Torso") or p.Name:match("Arm") or p.Name:match("Leg") then p.Color = Color3.fromRGB(46, 52, 64) end
				end
			end
			table.insert(sailors, A)
		end
	end
	S.every(function()
		for i, A in sailors do A.pose({ Waist = CFrame.Angles(math.rad(-22), 0, 0), Neck = CFrame.Angles(math.rad(-20), 0, 0), RS = CFrame.Angles(math.rad(30 + 6 * math.sin(os.clock() + i)), 0, 0), LS = CFrame.Angles(math.rad(20), 0, 0) }) end
	end)

	-- the crate: a base of skids and planks, four plank walls with battens and braces, a lid with a lifting eye
	local CW, CH, CL = 6.1, 6.0, 12.8        -- (across Z, height, along X)
	local WOOD = Color3.fromRGB(150, 124, 86)
	P("CrateBase", Vector3.new(CL + 0.3, SKID, CW + 0.3), cf(0, SKID / 2, 0), Color3.fromRGB(118, 96, 66), Enum.Material.WoodPlanks)
	for _, z in { -CW / 2 + 0.4, 0, CW / 2 - 0.4 } do P("Skid", Vector3.new(CL + 0.8, 0.3, 0.5), cf(0, 0.15, z), Color3.fromRGB(96, 76, 52), Enum.Material.Wood) end
	-- lashing chains from the skids to the deck eyes
	for _, s in { -1, 1 } do for _, x in { -CL / 2 - 0.4, CL / 2 + 0.4 } do
		local a, b = at(x, 0.3, s * (CW / 2 - 0.4)), at(x + math.sign(x) * 2.2, 0.05, s * (CW / 2 + 1.2))
		for k = 0, 7 do
			local p = a:Lerp(b, (k + 0.5) / 8)
			P("Lash", Vector3.new(0.05, 0.1, 0.2), CFrame.lookAt(p, b) * CFrame.Angles(0, 0, (k % 2) * math.pi / 2), Color3.fromRGB(64, 60, 56), Enum.Material.Metal)
		end
	end end
	-- a panel: its parts built in the panel's own frame (origin at the hinge, the bottom outer edge; +Y up the
	-- panel, -Z outward), returned with the hinge CFrame so it can fall
	local panels = {}
	local function stencil(part, face, lines, canvas)
		local sg = Instance.new("SurfaceGui"); sg.Face = face; sg.CanvasSize = canvas; sg.LightInfluence = 1; sg.Parent = part
		for _, L in lines do
			local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.TextScaled = true; t.Font = L.Font or Enum.Font.Oswald
			t.Text = L.Text; t.TextColor3 = L.Col or Color3.fromRGB(26, 24, 22); t.Position = L.Pos; t.Size = L.Size; t.TextTransparency = 0.08; t.Rotation = L.Rot or 0
			t.Parent = sg
		end
	end
	local function panel(hinge, w, h, kind)
		local parts = {}
		local function add(p, rel) table.insert(parts, { P = p, Rel = rel }) end
		local face = P("CratePanel", Vector3.new(w, h, 0.15), hinge * CFrame.new(0, h / 2, 0.075), WOOD, Enum.Material.WoodPlanks)
		add(face, CFrame.new(0, h / 2, 0.075))
		for _, y in { 0.35, h / 2, h - 0.35 } do
			local rel = CFrame.new(0, y, -0.05)
			add(P("Batten", Vector3.new(w - 0.1, 0.3, 0.12), hinge * rel, Color3.fromRGB(128, 104, 70), Enum.Material.Wood), rel)
		end
		for _, x in { -w / 2 + 0.15, w / 2 - 0.15 } do
			local rel = CFrame.new(x, h / 2, -0.05)
			add(P("Post", Vector3.new(0.3, h, 0.12), hinge * rel, Color3.fromRGB(128, 104, 70), Enum.Material.Wood), rel)
		end
		if w > 8 then
			local rel = CFrame.new(0, h / 2, -0.05)
			add(P("Post", Vector3.new(0.3, h, 0.12), hinge * rel, Color3.fromRGB(128, 104, 70), Enum.Material.Wood), rel)
		end
		if kind == "side" then
			stencil(face, Enum.NormalId.Front, {
				{ Text = "PANZERKAMPFWAGEN VI", Pos = UDim2.fromScale(0.05, 0.22), Size = UDim2.fromScale(0.41, 0.13) },
				{ Text = "Fgst. Nr. 250 455", Pos = UDim2.fromScale(0.05, 0.57), Size = UDim2.fromScale(0.24, 0.075) },
				{ Text = "Henschel & Sohn, Kassel", Pos = UDim2.fromScale(0.05, 0.655), Size = UDim2.fromScale(0.3, 0.06) },
				{ Text = "Gewicht 56 900 kg", Pos = UDim2.fromScale(0.05, 0.725), Size = UDim2.fromScale(0.22, 0.06) },
				{ Text = "NACH KOBE", Col = Color3.fromRGB(150, 26, 24), Pos = UDim2.fromScale(0.05, 0.8), Size = UDim2.fromScale(0.24, 0.1) },
				{ Text = "六號重戰車", Font = Enum.Font.SourceSansBold, Pos = UDim2.fromScale(0.56, 0.19), Size = UDim2.fromScale(0.36, 0.18) },
				{ Text = "神戸港  陸軍造兵廠 宛", Font = Enum.Font.SourceSansBold, Pos = UDim2.fromScale(0.56, 0.57), Size = UDim2.fromScale(0.38, 0.1) },
				{ Text = "取扱注意", Font = Enum.Font.SourceSansBold, Col = Color3.fromRGB(150, 26, 24), Pos = UDim2.fromScale(0.56, 0.71), Size = UDim2.fromScale(0.2, 0.11) },
				{ Text = "↑ 天地無用 ↑", Font = Enum.Font.SourceSansBold, Pos = UDim2.fromScale(0.56, 0.84), Size = UDim2.fromScale(0.24, 0.08) },
			}, Vector2.new(1280, 600))
		else
			stencil(face, Enum.NormalId.Front, {
				{ Text = "↑", Font = Enum.Font.SourceSansBold, Pos = UDim2.fromScale(0.42, 0.52), Size = UDim2.fromScale(0.16, 0.22) },
				{ Text = "OBEN", Pos = UDim2.fromScale(0.32, 0.75), Size = UDim2.fromScale(0.36, 0.08) },
				{ Text = "天地無用", Font = Enum.Font.SourceSansBold, Pos = UDim2.fromScale(0.3, 0.84), Size = UDim2.fromScale(0.4, 0.09) },
			}, Vector2.new(620, 600))
		end
		local pn = { Parts = parts, Hinge = hinge, A = 0 }
		table.insert(panels, pn)
		return pn
	end
	-- (the four walls: hinge frames at their bottom outer edges, -Z looking outward)
	local pSideP = panel(cf(0, SKID, CW / 2 + 0.15) * A3(0, 180, 0), CL, CH, "side")
	local pSideN = panel(cf(0, SKID, -CW / 2 - 0.15), CL, CH, "side")
	local pFront = panel(cf(CL / 2 + 0.15, SKID, 0) * A3(0, -90, 0), CW + 0.6, CH, "end")
	local pBack = panel(cf(-CL / 2 - 0.15, SKID, 0) * A3(0, 90, 0), CW + 0.6, CH, "end")
	local function placePanel(pn)
		local h = pn.Hinge * CFrame.Angles(-math.rad(pn.A), 0, 0)
		for _, e in pn.Parts do e.P.CFrame = h * e.Rel end
	end
	-- the lid with its eye
	local lid = {}
	local lidCF0 = cf(0, SKID + CH + 0.08, 0)
	local function lidPart(p, rel) table.insert(lid, { P = p, Rel = rel }) end
	lidPart(P("Lid", Vector3.new(CL + 0.6, 0.16, CW + 0.6), lidCF0, WOOD, Enum.Material.WoodPlanks), CFrame.new())
	for _, x in { -CL / 2 + 0.6, -CL / 4, 0, CL / 4, CL / 2 - 0.6 } do lidPart(P("LidBatten", Vector3.new(0.3, 0.12, CW + 0.5), lidCF0 * CFrame.new(x, 0.14, 0), Color3.fromRGB(128, 104, 70), Enum.Material.Wood), CFrame.new(x, 0.14, 0)) end
	for _, x in { -2.2, 2.2 } do lidPart(P("LidEye", Vector3.new(0.08, 0.4, 0.4), lidCF0 * CFrame.new(x, 0.38, 0) * A3(0, 90, 0), Color3.fromRGB(112, 106, 96), Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(x, 0.38, 0) * A3(0, 90, 0)) end
	local lidCF = lidCF0
	local function placeLid() for _, e in lid do e.P.CFrame = lidCF * e.Rel end end
	-- the hook on its wires from the derrick
	local hook = P("CargoHook", Vector3.new(0.3, 0.9, 0.6), CFrame.new(), Color3.fromRGB(50, 48, 46), Enum.Material.Metal)
	local block = P("HookBlock", Vector3.new(0.6, 0.7, 0.5), CFrame.new(), Color3.fromRGB(150, 120, 40), Enum.Material.Metal)
	local wire = P("Wire", Vector3.new(0.05, 0.05, 1), CFrame.new(), Color3.fromRGB(40, 40, 40), Enum.Material.Metal)
	local slings = {}
	for i = 1, 2 do slings[i] = P("Sling", Vector3.new(0.08, 0.08, 1), CFrame.new(), Color3.fromRGB(84, 80, 74), Enum.Material.Metal) end
	local hookPos = at(HXc, DECK + 13, HZc)
	local slung = false
	local function placeHook()
		local hp = hookPos + H.ZVector * roll(filmT - 0.8) * 0.12
		block.CFrame = CFrame.new(hp + Vector3.new(0, 0.9, 0)) * H.Rotation
		hook.CFrame = CFrame.new(hp) * H.Rotation
		local top = boomTop
		local b = hp + Vector3.new(0, 1.25, 0)
		wire.Size = Vector3.new(0.05, 0.05, (top - b).Magnitude); wire.CFrame = CFrame.lookAt((top + b) / 2, b)
		for i, x in { -2.2, 2.2 } do
			local s = slings[i]
			if slung then
				local e = (lidCF * CFrame.new(x, 0.45, 0)).Position
				s.Transparency = 0; s.Size = Vector3.new(0.08, 0.08, (hp - e).Magnitude); s.CFrame = CFrame.lookAt((hp + e) / 2, e)
			else s.Transparency = 1 end
		end
	end
	for _, pn in panels do placePanel(pn) end
	placeLid(); placeHook()
	S.every(function() placeHook() end)
	-- dust off the crate when the walls go down
	local dust = P("CrateDust", Vector3.new(CL + 4, 0.3, CW + 4), cf(0, 0.3, 0), Color3.new(1, 1, 1)); dust.Transparency = 1; dust.CastShadow = false
	local de = Instance.new("ParticleEmitter"); de.Shape = Enum.ParticleEmitterShape.Box; de.Texture = TEX_SMOKE
	de.Color = ColorSequence.new(Color3.fromRGB(150, 136, 112)); de.LightInfluence = 1
	de.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 4.5) })
	de.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.72), NumberSequenceKeypoint.new(1, 1) })
	de.Lifetime = NumberRange.new(3, 6); de.Speed = NumberRange.new(0.5, 2); de.SpreadAngle = Vector2.new(80, 80); de.EmissionDirection = Enum.NormalId.Top
	de.Acceleration = Vector3.new(0, 0.2, 0); de.Drag = 1.4; de.RotSpeed = NumberRange.new(-30, 30); de.Rate = 0; de.Parent = dust

	-- the Tiger in Japanese hands: 六號 in white on the turret sides, a white band round the turret, and the
	-- Hinomaru spread on the engine deck for the aircraft
	if T then
		local mn, mx = Vector3.one * math.huge, -Vector3.one * math.huge
		local gun = T.Model.Turret:FindFirstChild("Gun")
		local tb = T.Model.Turret:FindFirstChild("TurretBase", true)
		for _, p in (tb and { tb } or T.Model.Turret:GetDescendants()) do
			if p:IsA("BasePart") and p.Transparency < 1 and not (gun and p:IsDescendantOf(gun)) then
				local c, h = p.CFrame, p.Size / 2
				for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
					local l = TCF:PointToObjectSpace(c:PointToWorldSpace(Vector3.new(sx * h.X, sy * h.Y, sz * h.Z)))
					mn = mn:Min(l); mx = mx:Max(l)
				end end end
			end
		end
		do
			local tur = T.Model.Turret
			local tbp = tb and tb.Position or TCF.Position
			local bin = tur:FindFirstChild("ex_decor_03.001", true)
			local rear = bin and ((bin.Position - tbp) * Vector3.new(1, 0, 1)) or TCF.LookVector
			rear = rear.Magnitude > 1e-3 and rear.Unit or TCF.LookVector
			local side = rear:Cross(Vector3.yAxis).Unit
			local lo, hi, top = math.huge, -math.huge, -math.huge
			for _, p in T.Model:GetDescendants() do
				if p:IsA("BasePart") and p.Name:match("^x_root") and not p:IsDescendantOf(tur) then
					for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
						local c = p.CFrame:PointToWorldSpace(p.Size / 2 * Vector3.new(sx, sy, sz))
						local d = (c - tbp):Dot(side)
						lo = math.min(lo, d); hi = math.max(hi, d); top = math.max(top, c.Y)
					end end end
				end
			end
			if hi > 0 and top > -math.huge then
				for _, sg_ in { -1, 1 } do
					local pos = tbp + rear * 0.25 + side * sg_ * ((sg_ > 0 and hi or -lo) + 0.03)
					pos = Vector3.new(pos.X, top - 0.5, pos.Z)
					local mk = P("Marking", Vector3.new(2.0, 0.78, 0.02), CFrame.lookAt(pos, pos + side * sg_), Color3.new(1, 1, 1)); mk.Transparency = 1; mk.CastShadow = false
					local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.CanvasSize = Vector2.new(400, 156); sg.LightInfluence = 1; sg.Parent = mk
					local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1); t.TextScaled = true; t.Font = Enum.Font.SourceSansBold
					t.Text = "六號"; t.TextColor3 = Color3.fromRGB(232, 228, 216); t.TextTransparency = 0.08; t.Parent = sg
				end
			end
		end
		-- the engine deck behind the turret: the highest part top under the flag's footprint
		local rear = mn.X < math.huge and mx.Z or 3.6
		local fz = math.min(rear + 1.4, 4.9)
		local top = -math.huge
		for _, p in T.Model:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 1 and not p:IsDescendantOf(T.Model.Turret) then
				local l = TCF:PointToObjectSpace(p.Position)
				local e = p.CFrame.Rotation
				local ext = Vector3.zero
				for _, ax in { { e.XVector, p.Size.X }, { e.YVector, p.Size.Y }, { e.ZVector, p.Size.Z } } do
					local v = TCF:VectorToObjectSpace(ax[1]) * ax[2] / 2
					ext += Vector3.new(math.abs(v.X), math.abs(v.Y), math.abs(v.Z))
				end
				if math.abs(l.X) - ext.X < 1.0 and math.abs(l.Z - fz) - ext.Z < 0.65 and ext.Y < 0.9 and l.Y + ext.Y < 4 then top = math.max(top, l.Y + ext.Y) end
			end
		end
		if top > 0 and top < 5 then
			local fl = P("Hinomaru", Vector3.new(2.1, 0.03, 1.4), TCF * CFrame.new(0, top + 0.02, fz), Color3.fromRGB(214, 208, 194), Enum.Material.Fabric)
			fl.CastShadow = false
			local sun = P("HinomaruSun", Vector3.new(0.012, 0.84, 0.84), TCF * CFrame.new(0, top + 0.02 + 0.015 + 0.006, fz) * A3(0, 0, 90), Color3.fromRGB(188, 24, 34), Enum.Material.Fabric, Enum.PartType.Cylinder)
			sun.CastShadow = false
		end
	end

	-- lamps: caged bulkhead lamps on chains, swinging with the roll
	local lamps = {}
	for _, d in { { -9.5, -2 }, { 9.5, 2 }, { -2.5, 6.4 }, { 3.5, -6.4 } } do
		local top = at(d[1], DECK - 0.6, d[2])
		local cage = P("LampCage", Vector3.new(0.45, 0.55, 0.45), CFrame.new(), Color3.fromRGB(40, 40, 38), Enum.Material.DiamondPlate)
		cage.Transparency = 0.3
		local bulb = P("LampBulb", Vector3.new(0.3, 0.3, 0.3), CFrame.new(), Color3.fromRGB(255, 200, 130), Enum.Material.Neon, Enum.PartType.Ball)
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 176, 104); l.Range = 22; l.Brightness = 1.4; l.Shadows = true; l.Parent = bulb
		local ch = {}
		for k = 1, 10 do ch[k] = P("LampChain", Vector3.new(0.04, 0.1, 0.22), CFrame.new(), Color3.fromRGB(50, 48, 46), Enum.Material.Metal) end
		-- (light every machine shows, point lights or not: a soft cone down through the dusty air, a warm pool on the deck)
		local a0 = Instance.new("Attachment"); a0.Parent = bulb
		local a1 = Instance.new("Attachment"); a1.Parent = bulb
		local cones = {}
		for _, w in { { 0.6, 5.4, 0.94 }, { 0.4, 3.4, 0.93 }, { 0.25, 1.8, 0.9 } } do
			local b = Instance.new("Beam"); b.Attachment0 = a0; b.Attachment1 = a1; b.Width0 = w[1]; b.Width1 = w[2]; b.FaceCamera = true
			b.Texture = ""; b.Segments = 1; b.LightEmission = 1; b.LightInfluence = 0; b.Color = ColorSequence.new(Color3.fromRGB(255, 196, 128))
			b.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, w[3]), NumberSequenceKeypoint.new(0.7, (w[3] + 1) / 2), NumberSequenceKeypoint.new(1, 1) })
			b.Parent = bulb
			table.insert(cones, b)
		end
		local pool = P("LampPool", Vector3.new(0.02, 4.6, 4.6), CFrame.new(), Color3.fromRGB(255, 178, 104), Enum.Material.Neon, Enum.PartType.Cylinder)
		pool.Transparency = 0.93; pool.CastShadow = false
		local halo = P("LampHalo", Vector3.new(1.1, 1.1, 1.1), CFrame.new(), Color3.fromRGB(255, 190, 120), Enum.Material.Neon, Enum.PartType.Ball)
		halo.Transparency = 0.86; halo.CastShadow = false
		table.insert(lamps, { Top = top, Cage = cage, Bulb = bulb, L = l, Ch = ch, Ph = rng:NextNumber(0, 1), A1 = a1, Pool = pool, Halo = halo })
	end
	S.every(function()
		for _, L in lamps do
			local a = -roll(filmT - 0.9 - L.Ph * 0.2) * math.rad(9)
			local down = H:VectorToWorldSpace(Vector3.new(0, -math.cos(a), math.sin(a)))
			for k, c in L.Ch do local p = L.Top + down * (k - 0.5) * 0.22; c.CFrame = CFrame.lookAt(p, p + down) * CFrame.Angles(0, 0, (k % 2) * math.pi / 2) * CFrame.Angles(math.pi / 2, 0, 0) end
			local e = L.Top + down * 2.4
			L.Cage.CFrame = CFrame.lookAt(e, e + down) * CFrame.Angles(math.pi / 2, 0, 0)
			L.Bulb.CFrame = CFrame.new(e)
			L.Halo.CFrame = CFrame.new(e)
			local floor = e + down * ((e.Y - (O.Y + 0.1)) / math.max(0.3, -down.Y))
			L.A1.WorldPosition = e + (floor - e) * 0.92
			L.Pool.CFrame = CFrame.new(Vector3.new(floor.X, O.Y + 0.1, floor.Z)) * CFrame.Angles(0, 0, math.pi / 2)
			L.L.Brightness = 1.35 + 0.1 * math.sin(os.clock() * 13) * math.sin(os.clock() * 3.1)
		end
	end)
	-- other cargo in the corners, lashed down
	for _, c in { { 12.5, 7.5 }, { 13.5, -7 }, { -12.5, -7.5 }, { -11.6, 8.2 } } do
		for k = 1, 4 do P("Cargo", Vector3.new(1.6, 1.1, 1.2), cf(c[1] + (k % 2) * 1.7 - 0.8, 0.55 + math.floor((k - 1) / 2) * 1.1, c[2], rng:NextNumber(-4, 4)), Color3.fromRGB(120, 98, 68), Enum.Material.WoodPlanks) end
	end
	for k = 1, 6 do P("Drum", Vector3.new(1.2, 0.85, 0.85), cf(9 + (k % 3) * 0.9, 0.6, -8.6 + math.floor((k - 1) / 3) * 0.9) * A3(0, 0, 90), Color3.fromRGB(64, 70, 56), Enum.Material.Metal, Enum.PartType.Cylinder) end
	-- condensation dripping from the deckhead
	do
		local d = P("Condense", Vector3.new(LX * 2 - 2, 0.1, LZ * 2 - 2), cf(0, DECK - 0.7, 0), Color3.new(1, 1, 1)); d.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Shape = Enum.ParticleEmitterShape.Box; e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(200, 206, 212))
		e.LightEmission = 0.3; e.Size = NumberSequence.new(0.04); e.Transparency = NumberSequence.new(0.4); e.Lifetime = NumberRange.new(1.2, 1.4)
		e.Speed = NumberRange.new(0, 0.1); e.EmissionDirection = Enum.NormalId.Bottom; e.Acceleration = Vector3.new(0, -12, 0); e.Rate = 5; e.Parent = d
	end

	-- the sunlight down through the hatch: soft ribbons along the sun's line and slow dust in it
	local shaft = { On = 0, LidY = nil }
	do
		local hold = P("ShaftHold", Vector3.new(0.2, 0.2, 0.2), CFrame.new(at(HXc, DECK, HZc)), Color3.new(1, 1, 1)); hold.Transparency = 1
		local a0 = Instance.new("Attachment"); a0.Parent = hold
		local a1 = Instance.new("Attachment"); a1.Parent = hold
		shaft.A0, shaft.A1 = a0, a1
		shaft.Beams = {}
		for _, w in { { 5.6, 5.9, 0.93 }, { 4.6, 4.8, 0.93 }, { 3.6, 3.8, 0.93 }, { 2.6, 2.7, 0.93 }, { 1.6, 1.7, 0.93 } } do
			local b = Instance.new("Beam"); b.Attachment0 = a0; b.Attachment1 = a1; b.Width0 = w[1]; b.Width1 = w[2]; b.FaceCamera = true
			b.Texture = ""; b.Segments = 2; b.LightEmission = 1; b.LightInfluence = 0
			b.Color = ColorSequence.new(Color3.fromRGB(255, 246, 224)); b.Transparency = NumberSequence.new(1); b.Parent = hold
			table.insert(shaft.Beams, { B = b, T = w[3] })
		end
		local box = P("ShaftDust", Vector3.new(5, 5, DECK), CFrame.new(), Color3.new(1, 1, 1)); box.Transparency = 1; box.CastShadow = false
		local e = Instance.new("ParticleEmitter"); e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Texture = TEX_SPARK; e.LightEmission = 0.8; e.LightInfluence = 0.3; e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 210)); e.Size = NumberSequence.new(0.05)
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.4), NumberSequenceKeypoint.new(0.7, 0.4), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(6, 9); e.Speed = NumberRange.new(0.02, 0.1); e.SpreadAngle = Vector2.new(180, 180); e.RotSpeed = NumberRange.new(-20, 20); e.Rate = 0; e.Parent = box
		shaft.Box, shaft.E = box, e
	end
	S.every(function()
		local s = Lighting:GetSunDirection()
		local top = at(HXc, DECK + 1.2, HZc)
		local L = (DECK + 1.2) / math.max(0.3, s.Y)
		if shaft.LidY and shaft.LidY < top.Y then
			local cut = (top.Y - shaft.LidY) / math.max(0.3, s.Y)
			top -= s * cut; L -= cut
		end
		shaft.A0.WorldPosition = top
		shaft.A1.WorldPosition = top - s * L
		for _, b in shaft.Beams do
			local on = shaft.On * (shaft.LidY and 0.15 or 1)
			local tr = 1 - (1 - b.T) * on
			b.B.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, tr), NumberSequenceKeypoint.new(0.55, 1 - (1 - b.T) * on * 0.65), NumberSequenceKeypoint.new(1, 1) })
		end
		local c = top - s * L / 2
		shaft.Box.CFrame = CFrame.lookAt(c, c - s) * CFrame.Angles(0, 0, 0)
		shaft.Box.Size = Vector3.new(4.5, 4.5, L * 0.9)
		shaft.E.Rate = 30 * shaft.On
	end)
	-- gulls crossing the open hatch
	local gulls = {}
	for k = 1, 3 do
		local b = P("Gull", Vector3.new(0.3, 0.2, 0.6), CFrame.new(), Color3.fromRGB(236, 236, 232))
		local wl = P("GullWing", Vector3.new(0.9, 0.03, 0.32), CFrame.new(), Color3.fromRGB(220, 222, 224))
		local wr = P("GullWing", Vector3.new(0.9, 0.03, 0.32), CFrame.new(), Color3.fromRGB(220, 222, 224))
		table.insert(gulls, { B = b, L = wl, R = wr, A = at(HXc - 20 + k * 3, DECK + 9 + k * 1.5, HZc - 14), Z = at(HXc + 18 - k * 2, DECK + 11 + k, HZc + 16), D = k * 1.4, Ph = k })
	end
	local gullT = -1
	S.every(function(dt)
		if gullT >= 0 then gullT += dt end
		for _, g in gulls do
			local k = gullT < 0 and 0 or math.clamp((gullT - g.D) / 7, 0, 1)
			local p = g.A:Lerp(g.Z, k) + Vector3.new(0, math.sin(k * 6 + g.Ph) * 0.8, 0)
			local c = CFrame.lookAt(p, p + (g.Z - g.A).Unit) * CFrame.Angles(0, 0, math.rad(math.sin(k * 5) * 15))
			local f = math.sin(os.clock() * 6 + g.Ph) * 25
			g.B.CFrame = c
			g.L.CFrame = c * CFrame.new(-0.15, 0.05, 0) * CFrame.Angles(0, 0, math.rad(f)) * CFrame.new(-0.45, 0, 0)
			g.R.CFrame = c * CFrame.new(0.15, 0.05, 0) * CFrame.Angles(0, 0, math.rad(-f)) * CFrame.new(0.45, 0, 0)
		end
	end)

	-- the sea and the old ship's voice
	local sea = S.sound(SFX.Sea, at(0, 3, LZ), 0.5 * VOL, 0.65, true, 40)
	local creak = S.sound("rbxassetid://9113136419", at(-6, DECK - 1, -LZ + 1), 0.3 * VOL, 0.62, true, 40)
	S.every(function() if creak.Parent then creak.Volume = (0.16 + 0.16 * math.abs(roll(filmT))) * VOL end end)
	S.sound(SND.Wind, at(HXc, DECK + 4, HZc), 0.04 * VOL, 0.9, true, 30)
	local gullS

	-- ================================== THE FILM ==================================
	S.fov(46)
	S.focus(9, 8)
	-- 1. the dark hold, the lamps swinging, the great crate
	local c1a, c1b = at(-15.1, 2.0, 8.6), at(-14.2, 2.5, 8.0)
	local t1 = at(-3, 3.0, 0.5)
	S.camCF = CFrame.lookAt(c1a, t1)
	S.unblack(2.0)
	K.card({ "KIEL TO KOBE", "1944 - the voyage that never was" }, 4.5)
	crane({ c1a, c1b }, { t1, t1 + H.XVector * 1.5 }, 6.6, function(k) return k end)
	-- 2. along its side: the stencils going by in the lamp light
	S.fov(48)
	S.focus(6, 3)
	crane({ at(-7.0, 2.7, CW / 2 + 5.9), at(-1.5, 3.0, CW / 2 + 5.6), at(4.0, 3.3, CW / 2 + 5.8) }, { at(-4.5, 3.4, CW / 2), at(0.5, 3.3, CW / 2), at(6, 3.6, CW / 2) }, 6.6)
	-- 3. overhead, the hatch boards come off one by one and the sun cuts in
	S.fov(52)
	S.focus(12, 10)
	local c3 = at(9.4, 1.0, 7.6)
	local tg3 = at(HXc, DECK + 1, HZc)
	S.camCF = CFrame.lookAt(c3, tg3)
	SCN.spawn(function()
		S.wait(1.0)
		for i, b in boards do
			S.sound(SFX.Boards, b.P.Position, 0.5 * VOL, rng:NextNumber(0.75, 0.9), false, 40)
			SCN.spawn(function()
				local t = 0
				while t < 1.1 do
					t += RunService.RenderStepped:Wait() * S.speed()
					local k = smooth(math.min(1, t / 1.1))
					b.P.CFrame = b.CF * CFrame.new(0, k * 2.5, (i % 2 == 0 and 1 or -1) * k * (HW + 2)) * CFrame.Angles(math.rad(k * 20), 0, 0)
				end
				b.P.Transparency = 1
			end)
			shaft.On = math.min(1, i / 6)
			if i == 2 then
				gullS = S.sound(SFX.Gulls, at(HXc, DECK + 8, HZc), 0, 1, true, 60)
				SCN.spawn(function() for k = 1, 30 do gullS.Volume = 0.35 * VOL * k / 30; S.wait(0.06) end end)
				sea.Volume = 0.65 * VOL
			end
			S.wait(0.42)
		end
	end)
	expTo(0.8, 4.5)
	crane({ c3, at(9.2, 2.6, 7.5), at(8.8, 7.6, 7.0) }, { tg3, at(HXc * 0.6, DECK - 1, HZc * 0.6), at(0, SKID + CH, 0) }, 6.4)
	shaft.On = 1
	-- 4. the hook comes down, takes the lid up into the light; the walls fall open
	S.fov(50)
	S.focus(14, 12)
	local c4a, c4b = at(-12.8, 5.2, -8.4), at(-11.4, 5.8, -7.5)
	local tg4 = at(0, 3.4, 0)
	SCN.spawn(function()
		local winch = S.sound(SFX.Winch, hookPos, 0.4 * VOL, 0.8, true, 40)
		local eye = (lidCF0 * CFrame.new(0, 2.6, 0)).Position
		local from = hookPos
		local t = 0
		while t < 2.0 do t += RunService.RenderStepped:Wait() * S.speed(); hookPos = from:Lerp(eye, smooth(math.min(1, t / 2))) end
		winch.Volume = 0
		slung = true
		S.wait(0.4)
		winch.Volume = 0.45 * VOL
		t = 0
		while t < 2.4 do
			t += RunService.RenderStepped:Wait() * S.speed()
			local k = smooth(math.min(1, t / 2.4)) ^ 1.3
			hookPos = eye:Lerp(at(HXc, DECK + 9, HZc), k)
			lidCF = CFrame.new(hookPos - Vector3.new(0, 2.6, 0)) * H.Rotation * CFrame.Angles(math.rad(roll(filmT) * 3 * k), 0, math.rad(math.sin(t * 2) * 2 * k))
			placeLid()
			shaft.LidY = lidCF.Position.Y - 0.2
		end
		winch.Volume = 0
		for _, e in lid do e.P.Transparency = 1 end
		shaft.LidY = nil
		slung = false
		expTo(0.42, 2.6)
		-- the walls: one after another, out and down with a crash and a burst of dust
		for i, pn in { pSideN, pBack, pFront, pSideP } do
			SCN.spawn(function()
				local t2 = 0
				while t2 < 0.85 do
					t2 += RunService.RenderStepped:Wait() * S.speed()
					pn.A = 90 * math.min(1, (t2 / 0.85) ^ 2)
					placePanel(pn)
				end
				-- (a little bounce as it lands)
				local t3 = 0
				while t3 < 0.3 do t3 += RunService.RenderStepped:Wait() * S.speed(); pn.A = 90 - 4 * math.sin(math.pi * t3 / 0.3); placePanel(pn) end
				pn.A = 90; placePanel(pn)
				S.sound(SFX.Crash, pn.Hinge.Position, 0.7 * VOL, rng:NextNumber(0.6, 0.75), false, 40)
				de:Emit(26)
			end)
			S.wait(0.32)
		end
	end)
	crane({ c4a, c4a:Lerp(c4b, 0.25), c4a:Lerp(c4b, 0.5), c4a:Lerp(c4b, 0.75), c4b }, { at(0, 6.8, 0), at(0, 7.6, 0), at(0, 10.0, 0), at(0, 4.4, 0), tg4 }, 7.2, function(k) return k end)
	-- 5. round it low, the sunlight swinging over it with the roll
	S.fov(44)
	S.focus(8, 6)
	crane({ at(10.5, 1.6, -5.2), at(11.2, 1.8, 0.8), at(8.2, 2.0, 6.4) }, { at(0, 3.4, -0.5), at(0, 3.6, 0), at(0, 3.6, 0.5) }, 7.4)
	-- 6. up toward the hatch and the sky, looking down on it in its pool of light; gulls over
	S.fov(54)
	S.focus(10, 10)
	gullT = 0
	expTo(0.28, 5)
	crane({ at(5.5, 3.2, 6.6), at(3.4, 7.5, 4.2), at(HXc + 1.3, DECK + 1.1, HZc + 1.1) }, { at(0, 2.6, 0), at(0, 2.2, 0), at(0, 1.6, -0.3) }, 8.4)
	S.black(1.6)
	K.silence()
	S.wait(0.6)
end
