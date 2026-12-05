--[[
	WorkshopHall - the Tank Works building itself, inside and out (client only; FactoryClient's scene).
	H.Build(f, at, W, D, H) replaces the plain box hall with a 1940s erecting shop:
	  outside  red-brick walls on a concrete plinth with pilasters every bay, tall steel-framed windows, a
	           stepped front parapet carrying the works' name, a concrete cornice, gutters and downpipes,
	           brick gable ends, a pitched roof of corrugated sheet with a glazed monitor (clerestory) along
	           the ridge, sliding steel doors on overhead tracks, gooseneck lamps, banded chimneys; in the
	           yard a railway siding with flatcars, a water tower and lamp posts
	  inside   the brick painted two-tone (dark green dado, whitewashed above), riveted steel roof trusses
	           with purlins, the crane runway hung from them, enamel shade lamps on drop rods, expansion
	           joints in the floor, drain grates, a works clock, pipes along the walls
	The footprint, door openings and heights are the same as before, so nothing inside moves.
]]
local H = {}
local M = Enum.Material
local CYL, BALL = Enum.PartType.Cylinder, Enum.PartType.Ball
local BRICK = Color3.fromRGB(128, 70, 52)
local BRICK2 = Color3.fromRGB(112, 62, 48)
local CONC = Color3.fromRGB(150, 146, 136)
local STEEL = Color3.fromRGB(62, 70, 66)
local STEEL_D = Color3.fromRGB(46, 50, 48)
local DADO = Color3.fromRGB(70, 92, 74)
local WHITE = Color3.fromRGB(214, 206, 186)
local GLASS = Color3.fromRGB(168, 188, 196)
local ROOF = Color3.fromRGB(84, 86, 88)

function H.Build(f, at, W, D, HT)
	-- the old box hall goes
	local OLD = { WallBack = true, WallL = true, WallR = true, WallFront = true, Lintel = true, DoorFrame = true, Window = true,
		Truss = true, RoofA = true, Skylight = true, Purlin = true, Lamp = true, Sign = true, Chimney = true, ChimneyTop = true }
	local smoke = {}
	for _, c in f:GetChildren() do
		if OLD[c.Name] then
			if c.Name == "ChimneyTop" then table.insert(smoke, c.Position) end
			c:Destroy()
		end
	end
	local hall = Instance.new("Model"); hall.Name = "Hall"; hall.Parent = f
	local function P(name, size, cf, color, mat, shape)
		local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
		p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or M.SmoothPlastic
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = hall
		return p
	end
	local function WEDGE(name, size, cf, color, mat)
		local p = Instance.new("WedgePart"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
		p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or M.SmoothPlastic; p.Parent = hall
		return p
	end
	-- a member between two points (square section s)
	local function beam(name, a, b, s, color, mat)
		local d = b - a
		return P(name, Vector3.new(s, s, d.Magnitude), CFrame.lookAt((a + b) / 2, b), color or STEEL, mat or M.Metal)
	end
	local O = at(0, 0, 0).Position
	local function V(x, y, z) return O + Vector3.new(x, y, z) end
	local T = 1.2               -- wall thickness
	local WIN_Y0, WIN_Y1 = 11, 20
	local BAY = 14

	-- ---------------- walls ----------------
	-- a wall along `axis` ("X": runs along x at z = c; "Z": along z at x = c), from u0 to u1, height HT, with
	-- rectangular openings {u0, u1, y0, y1, kind}; the solid parts are cut round the openings. inward = the
	-- sign of the inside face's normal (for the painted lining)
	local function wall(axis, c, u0, u1, inward, openings)
		local cuts = { u0, u1 }
		for _, o in openings do table.insert(cuts, o[1]); table.insert(cuts, o[2]) end
		table.sort(cuts)
		local function place(name, a, b, y0, y1, depth, off, color, mat)
			local len, h = b - a, y1 - y0
			if len <= 0.01 or h <= 0.01 then return end
			local mid, ym = (a + b) / 2, (y0 + y1) / 2
			if axis == "X" then
				return P(name, Vector3.new(len, h, depth), CFrame.new(V(mid, ym, c + off)), color, mat)
			else
				return P(name, Vector3.new(depth, h, len), CFrame.new(V(c + off, ym, mid)), color, mat)
			end
		end
		for i = 1, #cuts - 1 do
			local a, b = cuts[i], cuts[i + 1]
			if b - a > 0.01 then
				local m = (a + b) / 2
				-- the y gaps over this stretch
				local gaps = {}
				for _, o in openings do if m > o[1] and m < o[2] then table.insert(gaps, { o[3], o[4] }) end end
				table.sort(gaps, function(p, q) return p[1] < q[1] end)
				local y = 0
				local solids = {}
				for _, g in gaps do
					if g[1] > y then table.insert(solids, { y, g[1] }) end
					y = math.max(y, g[2])
				end
				if y < HT then table.insert(solids, { y, HT }) end
				for _, s in solids do
					place("Brick", a, b, s[1], s[2], T, 0, BRICK, M.Brick)
					-- inside: whitewashed brick above a dark-green dado
					local li = inward * (T / 2 + 0.03)
					if s[1] < 5 then place("Dado", a, b, s[1], math.min(5, s[2]), 0.06, li, DADO, M.Brick) end
					if s[2] > 5 then place("Whitewash", a, b, math.max(5, s[1]), s[2], 0.06, li, WHITE, M.Brick) end
					if s[1] < 5 and s[2] > 5 then place("DadoLine", a, b, 4.9, 5.1, 0.08, li, Color3.fromRGB(40, 52, 42), M.SmoothPlastic) end
					-- outside: the concrete plinth
					if s[1] < 1.6 then place("Plinth", a, b, s[1], 1.6, 0.4, -inward * (T / 2 + 0.2), CONC, M.Concrete) end
				end
			end
		end
		-- the windows: steel frame, panes, glazing bars, sills
		for _, o in openings do
			if o[5] == "Window" then
				local a, b, y0, y1 = o[1], o[2], o[3], o[4]
				local gl = place("Glass", a, b, y0, y1, 0.08, 0, GLASS, M.Glass)
				if gl then gl.Transparency = 0.45 end
				for k = 0, 4 do local u = a + (b - a) * k / 4; place("GlazingBar", u - 0.09, u + 0.09, y0, y1, 0.22, 0, STEEL_D, M.Metal) end
				for k = 0, 6 do local yy = y0 + (y1 - y0) * k / 6; place("GlazingBar", a, b, yy - 0.09, yy + 0.09, 0.22, 0, STEEL_D, M.Metal) end
				-- (a hopper pane tipped open in the middle row)
				place("Sill", a - 0.3, b + 0.3, y0 - 0.35, y0, 0.9, -inward * 0.5, CONC, M.Concrete)
				place("Lintel", a - 0.5, b + 0.5, y1, y1 + 0.6, T + 0.1, 0, CONC, M.Concrete)
			end
		end
	end
	local function windowsAlong(u0, u1, skip)
		local out = {}
		local u = u0 + BAY / 2
		while u < u1 do
			if not (skip and skip(u)) then table.insert(out, { u - 4.6, u + 4.6, WIN_Y0, WIN_Y1, "Window" }) end
			u += BAY
		end
		return out
	end
	local X0, X1, Z0, Z1 = -W / 2, W / 2, -D / 2, D / 2
	local DOORS = { -43, 0, 43 }
	local function nearDoor(u) for _, d in DOORS do if math.abs(u - d) < 9 + 4.6 + 1 then return true end end return false end
	-- back wall (inside face toward +z)
	wall("X", Z0, X0, X1, 1, windowsAlong(X0, X1))
	-- front wall: the three big door openings, windows in the bays clear of them
	local fo = windowsAlong(X0, X1, nearDoor)
	for _, d in DOORS do table.insert(fo, { d - 9, d + 9, 0, 14, "Door" }) end
	wall("X", Z1, X0, X1, -1, fo)
	-- side walls
	wall("Z", X0, Z0 - T / 2, Z1 + T / 2, 1, windowsAlong(Z0, Z1))
	wall("Z", X1, Z0 - T / 2, Z1 + T / 2, -1, windowsAlong(Z0, Z1))
	-- pilasters: brick piers standing proud of the wall, both faces, at every bay line
	for k = 0, W / BAY do
		local x = X0 + k * BAY
		for _, zz in { Z0, Z1 } do
			local inDoor = zz == Z1 and (function() for _, d in DOORS do if math.abs(x - d) < 9.8 then return true end end return false end)()
			if not inDoor then
				local out = zz == Z0 and -1 or 1
				P("Pilaster", Vector3.new(1.8, HT + 0.6, 0.6), CFrame.new(V(x, (HT + 0.6) / 2, zz + out * (T / 2 + 0.3))), BRICK2, M.Brick)
				-- (inside only on the front wall: the back wall has the benches and tool boards)
				if zz == Z1 then P("PilasterIn", Vector3.new(1.6, HT - 0.5, 0.5), CFrame.new(V(x, (HT - 0.5) / 2, zz - out * (T / 2 + 0.25))), WHITE, M.Brick) end
			end
		end
	end
	for k = 0, D / BAY do
		local z = Z0 + k * BAY
		for _, xx in { X0, X1 } do
			local out = xx == X0 and -1 or 1
			P("Pilaster", Vector3.new(0.6, HT + 0.6, 1.8), CFrame.new(V(xx + out * (T / 2 + 0.3), (HT + 0.6) / 2, z)), BRICK2, M.Brick)
		end
	end
	-- the concrete cornice and the gutters along both eaves, downpipes on every other pilaster
	for _, zz in { Z0, Z1 } do
		local out = zz == Z0 and -1 or 1
		P("Cornice", Vector3.new(W + 2.4, 0.9, 0.9), CFrame.new(V(0, HT - 0.2, zz + out * (T / 2 + 0.35))), CONC, M.Concrete)
		P("Gutter", Vector3.new(W + 2.4, 0.5, 0.5), CFrame.new(V(0, HT + 0.4, zz + out * (T / 2 + 0.9))) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, math.rad(90), 0), STEEL_D, M.Metal, CYL).Size = Vector3.new(W + 2.4, 0.5, 0.5)
		for k = 1, W / BAY - 1, 2 do
			local x = X0 + k * BAY + 1.3
			local skip = zz == Z1 and nearDoor(x)
			if not skip then P("Downpipe", Vector3.new(HT, 0.32, 0.32), CFrame.new(V(x, HT / 2, zz + out * (T / 2 + 0.9))) * CFrame.Angles(0, 0, math.rad(90)), STEEL_D, M.Metal, CYL) end
		end
	end
	-- the front parapet: a stepped brick pediment over the middle doors, carrying the works' name
	local PZ = Z1 + 0.1
	P("Parapet", Vector3.new(56, 4, T), CFrame.new(V(0, HT + 2, PZ)), BRICK, M.Brick)
	P("Parapet", Vector3.new(34, 3, T), CFrame.new(V(0, HT + 5.5, PZ)), BRICK, M.Brick)
	P("Parapet", Vector3.new(14, 2.4, T), CFrame.new(V(0, HT + 8.2, PZ)), BRICK, M.Brick)
	for _, s in { { 56, HT + 4.1 }, { 34, HT + 7.1 }, { 14, HT + 9.5 } } do
		P("Coping", Vector3.new(s[1] + 0.6, 0.35, T + 0.5), CFrame.new(V(0, s[2], PZ)), CONC, M.Concrete)
	end
	local sign = P("Sign", Vector3.new(44, 3.2, 0.3), CFrame.new(V(0, HT + 2, PZ + T / 2 + 0.16)), Color3.fromRGB(34, 40, 34), M.SmoothPlastic)
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; sg.PixelsPerStud = 30; sg.LightInfluence = 1; sg.Parent = sign
	-- (the face toward +z is the part's Back side)
	sg.Face = Enum.NormalId.Back
	local st = Instance.new("TextLabel"); st.Size = UDim2.fromScale(1, 1); st.BackgroundTransparency = 1; st.Text = "TANK WORKS  No. 1"
	st.Font = Enum.Font.Bodoni; st.TextScaled = true; st.TextColor3 = Color3.fromRGB(232, 214, 168); st.Parent = sg
	local roundel = P("Roundel", Vector3.new(0.3, 3, 3), CFrame.new(V(0, HT + 7.6, PZ + T / 2 + 0.16)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(150, 36, 30), M.SmoothPlastic, CYL)
	P("RoundelRing", Vector3.new(0.32, 2.2, 2.2), roundel.CFrame, Color3.fromRGB(232, 214, 168), M.SmoothPlastic, CYL)
	P("RoundelCore", Vector3.new(0.34, 1.6, 1.6), roundel.CFrame, Color3.fromRGB(150, 36, 30), M.SmoothPlastic, CYL)

	-- ---------------- the roof: steel trusses, purlins, corrugated sheet, the glazed monitor ----------------
	local RISE = 8
	local MZ = 12                       -- the monitor's sides
	local function topY(z) return HT + RISE * (1 - math.abs(z) / (D / 2)) end
	local MON_H = 4
	for k = 1, W / BAY - 1 do
		local x = X0 + k * BAY
		-- chords
		beam("TrussChord", V(x, HT, Z0), V(x, HT, Z1), 0.5, STEEL)
		beam("TrussChord", V(x, HT, Z0), V(x, HT + RISE, 0), 0.5, STEEL)
		beam("TrussChord", V(x, HT, Z1), V(x, HT + RISE, 0), 0.5, STEEL)
		-- verticals and Pratt diagonals, 6 studs apart
		for z = Z0 + 6, Z1 - 6, 6 do
			beam("TrussPost", V(x, HT, z), V(x, topY(z), z), 0.3, STEEL)
			local zi = z - 6 * (z > 0 and 1 or -1) * 0 + (z < 0 and 6 or -6)   -- the next post toward the ridge
			if math.abs(zi) <= math.abs(z) then beam("TrussDiag", V(x, HT, z), V(x, topY(zi), zi), 0.26, STEEL) end
		end
		-- gusset plates where the chords meet, rivet heads
		for _, z in { Z0 + 0.6, Z1 - 0.6, 0 } do
			P("Gusset", Vector3.new(0.12, 1.4, 1.4), CFrame.new(V(x + 0.31, z == 0 and HT + RISE - 0.5 or HT + 0.4, z)), STEEL, M.Metal)
		end
		-- the monitor posts
		for _, z in { -MZ, MZ } do beam("MonitorPost", V(x, topY(z), z), V(x, topY(z) + MON_H, z), 0.35, STEEL) end
		-- crane runway hangers (the runway rails hang under the bottom chords)
		for _, rx in { -8, 12 } do
			if math.abs(rx - x) < BAY / 2 then end
		end
	end
	for _, rx in { -8, 12 } do
		for z = Z0 + 4, Z1 - 4, 12 do beam("RunwayHanger", V(rx, HT - 2.6, z), V(rx, HT, z), 0.18, STEEL_D) end
	end
	-- purlins
	for z = Z0 + 3, Z1 - 3, 6 do
		if math.abs(z) >= MZ then P("Purlin", Vector3.new(W + 2, 0.45, 0.35), CFrame.new(V(0, topY(z) + 0.45, z)), STEEL_D, M.Metal) end
	end
	-- the roof sheets (two slopes, eaves overhanging) and the monitor
	for _, s in { -1, 1 } do
		local zA, zB = s * (D / 2 + 1.2), s * MZ
		local yA, yB = topY(s * D / 2) - RISE / (D / 2) * 1.2 + 0.8, topY(zB) + 0.8
		local a, b = V(0, yA, zA), V(0, yB, zB)
		local len = (b - a).Magnitude
		local cf = CFrame.lookAt((a + b) / 2, b)
		P("RoofSheet", Vector3.new(W + 3, 0.4, len), cf, ROOF, M.CorrodedMetal)
		-- corrugation ridges
		for xx = -W / 2 - 1, W / 2 + 1, 1.5 do
			P("Corrugation", Vector3.new(0.18, 0.12, len), cf * CFrame.new(xx, 0.26, 0), ROOF:Lerp(Color3.new(0, 0, 0), 0.15), M.CorrodedMetal)
		end
		-- a band of roof lights in each slope
		for xx = -W / 2 + 7, W / 2 - 7, 14 do
			local gl = P("RoofLight", Vector3.new(4, 0.45, len * 0.4), cf * CFrame.new(xx, 0.04, len * 0.1), GLASS, M.Glass)
			gl.Transparency = 0.35
		end
		-- monitor glazing (vertical) and its sill / head
		local yb = topY(s * MZ) + 0.2
		local g = P("MonitorGlass", Vector3.new(W, MON_H - 0.4, 0.1), CFrame.new(V(0, yb + (MON_H - 0.4) / 2, s * MZ)), GLASS, M.Glass)
		g.Transparency = 0.4
		for xx = -W / 2, W / 2, 3.5 do P("MonitorBar", Vector3.new(0.18, MON_H - 0.4, 0.2), CFrame.new(V(xx, yb + (MON_H - 0.4) / 2, s * MZ)), STEEL_D, M.Metal) end
		P("MonitorRail", Vector3.new(W, 0.25, 0.25), CFrame.new(V(0, yb + (MON_H - 0.4) / 2, s * MZ)), STEEL_D, M.Metal)
		-- monitor roof
		local m0, m1 = V(0, topY(s * MZ) + MON_H + 0.3, s * (MZ + 0.8)), V(0, topY(s * MZ) + MON_H + 1.6, 0)
		P("MonitorRoof", Vector3.new(W + 1, 0.35, (m1 - m0).Magnitude), CFrame.lookAt((m0 + m1) / 2, m1), ROOF, M.CorrodedMetal)
	end
	P("RidgeCap", Vector3.new(W + 1, 0.4, 0.8), CFrame.new(V(0, topY(MZ) + MON_H + 1.75, 0)), STEEL_D, M.Metal)
	-- gable ends: brick triangles over the side walls, up the roof slope, and the monitor's end walls
	for _, xx in { X0, X1 } do
		for _, s in { -1, 1 } do
			local w = WEDGE("Gable", Vector3.new(T, RISE, D / 2), CFrame.new(V(xx, HT + RISE / 2, s * D / 4)) * CFrame.Angles(0, s > 0 and 0 or math.pi, 0), BRICK, M.Brick)
			w.CFrame = CFrame.new(V(xx, HT + RISE / 2, s * D / 4)) * CFrame.Angles(0, s > 0 and math.pi or 0, 0)
		end
		P("GableMonitor", Vector3.new(T, MON_H, MZ * 2), CFrame.new(V(xx, topY(MZ) + MON_H / 2, 0)), BRICK, M.Brick)
		P("GableCoping", Vector3.new(T + 0.4, 0.4, MZ * 2 + 1), CFrame.new(V(xx, topY(MZ) + MON_H + 0.2, 0)), CONC, M.Concrete)
		-- a round vent in each gable
		local out = xx == X0 and -1 or 1
		P("GableVent", Vector3.new(0.3, 3.2, 3.2), CFrame.new(V(xx + out * 0.62, HT + 3.2, 0)), STEEL_D, M.Metal, CYL)
	end

	-- ---------------- lamps: enamel shades on drop rods ----------------
	for k = 1, W / BAY - 1 do
		local x = X0 + k * BAY
		-- (none over the medium line: the crane runs there)
		if math.abs(x - 2) < 13 then continue end
		for _, z in { -24, 0, 24 } do
			beam("LampRod", V(x, HT - 5.2, z), V(x, HT, z), 0.1, STEEL_D)
			local shade = P("LampShade", Vector3.new(2.6, 0.9, 2.6), CFrame.new(V(x, HT - 5.4, z)), Color3.fromRGB(48, 66, 52), M.Metal, BALL)
			P("ShadeRim", Vector3.new(0.12, 2.65, 2.65), CFrame.new(V(x, HT - 5.65, z)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(226, 224, 214), M.SmoothPlastic, CYL)
			local bulb = P("Bulb", Vector3.new(0.6, 0.6, 0.6), CFrame.new(V(x, HT - 5.85, z)), Color3.fromRGB(255, 236, 196), M.Neon, BALL)
			local pl = Instance.new("PointLight"); pl.Range = 20; pl.Brightness = 0.55; pl.Shadows = false; pl.Color = Color3.fromRGB(255, 228, 186); pl.Parent = bulb
		end
	end

	-- ---------------- inside details ----------------
	-- expansion joints in the floor (a 14-stud grid) and drain grates
	for x = X0 + BAY, X1 - BAY, BAY do P("FloorJoint", Vector3.new(0.14, 0.03, D - 1), CFrame.new(V(x, 0.415, 0)), Color3.fromRGB(70, 70, 68), M.SmoothPlastic) end
	for z = Z0 + BAY, Z1 - BAY, BAY do P("FloorJoint", Vector3.new(W - 1, 0.03, 0.14), CFrame.new(V(0, 0.415, z)), Color3.fromRGB(70, 70, 68), M.SmoothPlastic) end
	for _, g in { { -22, 0 }, { 20, -20 }, { 20, 20 }, { -22, -30 }, { -60, 10 } } do
		P("DrainGrate", Vector3.new(2, 0.05, 1.2), CFrame.new(V(g[1], 0.42, g[2])), STEEL_D, M.DiamondPlate)
	end
	-- the works clock over the back wall
	local clock = P("Clock", Vector3.new(0.3, 3.2, 3.2), CFrame.new(V(0, 16, Z0 + T / 2 + 0.2)) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(236, 232, 220), M.SmoothPlastic, CYL)
	P("ClockRim", Vector3.new(0.25, 3.5, 3.5), clock.CFrame * CFrame.new(0.06, 0, 0), STEEL_D, M.Metal, CYL)
	-- (the face looks into the hall: the clock's -X side)
	P("ClockHand", Vector3.new(0.05, 1.2, 0.12), clock.CFrame * CFrame.new(-0.17, 0.5, 0), Color3.fromRGB(20, 20, 20), M.SmoothPlastic)
	P("ClockHand", Vector3.new(0.05, 0.12, 0.9), clock.CFrame * CFrame.new(-0.17, 0, 0.4), Color3.fromRGB(20, 20, 20), M.SmoothPlastic)
	-- service pipes along the back and side walls (water, compressed air), on brackets
	for i, y in { 9.75, 10.35 } do
		local col = i == 1 and Color3.fromRGB(46, 70, 110) or Color3.fromRGB(150, 128, 40)
		P("Pipe", Vector3.new(W - 3, 0.36, 0.36), CFrame.new(V(0, y, Z0 + T / 2 + 0.55 + i * 0.1)), col, M.Metal, CYL)
	end
	for x = X0 + 4, X1 - 4, 7 do P("PipeBracket", Vector3.new(0.15, 1.3, 0.8), CFrame.new(V(x, 10.05, Z0 + T / 2 + 0.4)), STEEL_D, M.Metal) end
	-- the line boards go under the windows
	for _, c in f:GetChildren() do
		if c:IsA("BasePart") and c.Name:find("^Board_") then c.CFrame = c.CFrame - Vector3.new(0, c.Position.Y - O.Y - 7.8, 0) end
	end
	-- a slogan board and a safety notice (painted, no real organisations)
	local function board(text, x, z, w, h, face, bg, fg)
		local b = P("Notice", Vector3.new(w, h, 0.15), CFrame.new(V(x, 7.6, z)) * CFrame.Angles(0, face, 0), bg, M.SmoothPlastic)
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 24; g.LightInfluence = 1; g.Parent = b
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(0.92, 0.84); t.Position = UDim2.fromScale(0.04, 0.08); t.BackgroundTransparency = 1; t.Text = text
		t.Font = Enum.Font.Bodoni; t.TextScaled = true; t.TextColor3 = fg; t.Parent = g
	end
	board("EVERY TANK COUNTS", X0 + T / 2 + 0.1, -14, 9, 2.4, math.rad(-90), Color3.fromRGB(140, 34, 28), Color3.fromRGB(236, 222, 186))
	board("MIND THE CRANE", X1 - T / 2 - 0.1, -14, 8, 2.2, math.rad(90), Color3.fromRGB(214, 176, 40), Color3.fromRGB(30, 30, 30))

	-- ---------------- the doors: sliding steel leaves on overhead tracks ----------------
	local DZ = Z1 + T / 2 + 0.45
	for i, d in DOORS do
		P("DoorTrack", Vector3.new(40, 0.45, 0.45), CFrame.new(V(d, 14.4, DZ)), STEEL_D, M.Metal)
		P("DoorHead", Vector3.new(19.4, 0.8, T + 0.2), CFrame.new(V(d, 14.4, Z1)), CONC, M.Concrete)
		-- how far each leaf has been slid aside (the middle door wide open, the others part open)
		local open = i == 2 and 1 or 0.55
		for _, s in { -1, 1 } do
			local cx = d + s * (4.6 + 9.4 * open)
			local leaf = P("DoorLeaf", Vector3.new(9.2, 13.6, 0.35), CFrame.new(V(cx, 7.2, DZ)), Color3.fromRGB(70, 80, 70), M.Metal)
			-- framing, cross-bracing, vertical ribs
			for _, yy in { 0.6, 7.2, 13.8 } do P("DoorRail", Vector3.new(9.2, 0.4, 0.2), CFrame.new(V(cx, yy, DZ + 0.25)), STEEL_D, M.Metal) end
			for _, xx in { -4.4, 4.4 } do P("DoorStile", Vector3.new(0.4, 13.6, 0.2), CFrame.new(V(cx + xx, 7.2, DZ + 0.25)), STEEL_D, M.Metal) end
			for _, yy in { 3.9, 10.5 } do
				local a, b = V(cx - 4.2, yy - 3.1, DZ + 0.27), V(cx + 4.2, yy + 3.1, DZ + 0.27)
				P("DoorBrace", Vector3.new(0.3, 0.15, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), STEEL_D, M.Metal)
			end
			for _, xx in { -2.2, 2.2 } do P("DoorHanger", Vector3.new(0.5, 0.8, 0.5), CFrame.new(V(cx + xx, 14.4, DZ)), STEEL_D, M.Metal, CYL).Size = Vector3.new(0.3, 0.8, 0.8) end
		end
		-- a gooseneck lamp over each door
		local la = V(d, 18, Z1 + T / 2)
		beam("Gooseneck", la, la + Vector3.new(0, 0.6, 1.6), 0.15, STEEL_D)
		local sh = P("GooseShade", Vector3.new(1.6, 0.6, 1.6), CFrame.new(la + Vector3.new(0, 0.3, 1.7)), Color3.fromRGB(48, 66, 52), M.Metal, BALL)
		local bl = P("GooseBulb", Vector3.new(0.4, 0.4, 0.4), CFrame.new(la + Vector3.new(0, 0.05, 1.7)), Color3.fromRGB(255, 236, 196), M.Neon, BALL)
		local sp = Instance.new("SpotLight"); sp.Face = Enum.NormalId.Bottom; sp.Range = 22; sp.Angle = 80; sp.Brightness = 0.9; sp.Parent = bl
	end

	-- ---------------- chimneys: banded brick stacks with iron ladders ----------------
	for _, pos in smoke do
		local x, z = pos.X - O.X, pos.Z - O.Z
		P("Chimney", Vector3.new(5, 46, 5), CFrame.new(V(x, 23, z)), BRICK, M.Brick)
		P("ChimneyBase", Vector3.new(6.4, 5, 6.4), CFrame.new(V(x, 2.5, z)), BRICK2, M.Brick)
		for y = 10, 42, 8 do P("ChimneyBand", Vector3.new(5.25, 0.4, 5.25), CFrame.new(V(x, y, z)), STEEL_D, M.Metal) end
		local top = P("ChimneyTop", Vector3.new(5.8, 1.4, 5.8), CFrame.new(V(x, 46.7, z)), Color3.fromRGB(44, 38, 34), M.Brick)
		local sm = Instance.new("Smoke"); sm.Color = Color3.fromRGB(70, 68, 66); sm.Size = 6; sm.RiseVelocity = 7; sm.Opacity = 0.25; sm.Parent = top
		for y = 6, 45, 1.2 do P("LadderRung", Vector3.new(1.2, 0.12, 0.12), CFrame.new(V(x, y, z + 2.75)), STEEL_D, M.Metal) end
		for _, xx in { -0.6, 0.6 } do P("LadderRail", Vector3.new(0.14, 40, 0.14), CFrame.new(V(x + xx, 25.5, z + 2.85)), STEEL_D, M.Metal) end
	end

	-- ---------------- the yard ----------------
	-- yard slabs (joints), a railway siding along the fence with flatcars, a water tower, lamp posts
	for x = -126, 126, 14 do P("YardJoint", Vector3.new(0.18, 0.03, 54), CFrame.new(V(x, 0.015, Z1 + 30)), Color3.fromRGB(78, 76, 72), M.SmoothPlastic) end
	local RZ = Z1 + 58
	for _, s in { -0.75, 0.75 } do P("Rail", Vector3.new(256, 0.25, 0.2), CFrame.new(V(0, 0.42, RZ + s)), Color3.fromRGB(96, 88, 80), M.Metal) end
	for x = -127, 127, 2.2 do P("Sleeper", Vector3.new(0.7, 0.2, 2.6), CFrame.new(V(x, 0.2, RZ)), Color3.fromRGB(70, 56, 42), M.Wood) end
	P("Ballast", Vector3.new(258, 0.18, 3.6), CFrame.new(V(0, 0.06, RZ)), Color3.fromRGB(96, 92, 86), M.Slate)
	local function flatcar(x, load)
		P("FlatcarDeck", Vector3.new(16, 0.5, 3.4), CFrame.new(V(x, 1.65, RZ)), Color3.fromRGB(70, 52, 38), M.WoodPlanks)
		P("FlatcarFrame", Vector3.new(16.2, 0.6, 2.6), CFrame.new(V(x, 1.15, RZ)), STEEL_D, M.Metal)
		for _, bx in { -5.5, 5.5 } do
			P("Bogie", Vector3.new(3, 0.6, 2.2), CFrame.new(V(x + bx, 0.75, RZ)), STEEL_D, M.Metal)
			for _, wx in { -0.9, 0.9 } do for _, wz in { -0.75, 0.75 } do
				P("RailWheel", Vector3.new(1.1, 1.1, 0.2), CFrame.new(V(x + bx + wx, 0.95, RZ + wz)), Color3.fromRGB(44, 42, 40), M.Metal, CYL).CFrame = CFrame.new(V(x + bx + wx, 0.95, RZ + wz)) * CFrame.Angles(0, math.rad(90), 0)
			end end
		end
		for _, ex in { -8.2, 8.2 } do P("Buffer", Vector3.new(0.6, 0.5, 0.5), CFrame.new(V(x + ex, 1.15, RZ - 0.8)), STEEL_D, M.Metal, CYL); P("Buffer", Vector3.new(0.6, 0.5, 0.5), CFrame.new(V(x + ex, 1.15, RZ + 0.8)), STEEL_D, M.Metal, CYL) end
		if load == "Tarp" then
			-- a tank shipped under a tarpaulin, chained down
			P("TarpBody", Vector3.new(9, 2.4, 3.2), CFrame.new(V(x, 3.1, RZ)), Color3.fromRGB(92, 92, 66), M.Fabric)
			P("TarpTurret", Vector3.new(4, 1.4, 2.6), CFrame.new(V(x - 0.5, 4.9, RZ)), Color3.fromRGB(88, 88, 62), M.Fabric)
			P("TarpGun", Vector3.new(5, 0.5, 0.5), CFrame.new(V(x + 3.6, 4.9, RZ)), Color3.fromRGB(86, 86, 60), M.Fabric)
			for _, cx in { -3.5, 3.5 } do for _, cz in { -1.7, 1.7 } do beam("Chain", V(x + cx, 1.95, RZ + cz), V(x + cx * 0.7, 3.4, RZ + cz * 0.9), 0.1, STEEL_D) end end
		else
			for c = -2, 2 do P("CrateLoad", Vector3.new(2.4, 1.8, 2.6), CFrame.new(V(x + c * 2.8, 2.8, RZ)), Color3.fromRGB(102, 96, 64), M.WoodPlanks) end
		end
	end
	flatcar(-60, "Tarp"); flatcar(-43, "Tarp"); flatcar(-26, "Crates")
	-- the water tower
	local TX, TZ = 104, Z1 + 40
	for _, l in { { -3, -3 }, { 3, -3 }, { -3, 3 }, { 3, 3 } } do beam("TowerLeg", V(TX + l[1] * 1.3, 0, TZ + l[2] * 1.3), V(TX + l[1], 22, TZ + l[2]), 0.5, STEEL_D) end
	for _, y in { 7, 14 } do
		local s = 1.3 - (y / 22) * 0.3
		for _, e in { { -3, -3, 3, -3 }, { 3, -3, 3, 3 }, { 3, 3, -3, 3 }, { -3, 3, -3, -3 } } do beam("TowerTie", V(TX + e[1] * s, y, TZ + e[2] * s), V(TX + e[3] * s, y, TZ + e[4] * s), 0.25, STEEL_D) end
	end
	local tank = P("WaterTank", Vector3.new(8, 9.6, 9.6), CFrame.new(V(TX, 26.5, TZ)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(98, 74, 52), M.WoodPlanks, CYL)
	for _, y in { 23.5, 26.5, 29.5 } do P("TankHoop", Vector3.new(0.3, 9.8, 9.8), CFrame.new(V(TX, y, TZ)) * CFrame.Angles(0, 0, math.rad(90)), STEEL_D, M.Metal, CYL) end
	local cone = P("TankRoof", Vector3.new(2.4, 10.2, 10.2), CFrame.new(V(TX, 31.4, TZ)) * CFrame.Angles(0, 0, math.rad(90)), ROOF, M.CorrodedMetal, CYL)
	P("TankFinial", Vector3.new(1.4, 1.4, 1.4), CFrame.new(V(TX, 33, TZ)), STEEL_D, M.Metal, BALL)
	-- lamp posts along the yard
	for x = -110, 110, 36 do
		P("LampPost", Vector3.new(0.4, 10, 0.4), CFrame.new(V(x, 5, Z1 + 24)), STEEL_D, M.Metal, CYL).CFrame = CFrame.new(V(x, 5, Z1 + 24)) * CFrame.Angles(0, 0, math.rad(90))
		beam("LampArm", V(x, 9.6, Z1 + 24), V(x, 10.2, Z1 + 22.4), 0.18, STEEL_D)
		local s2 = P("PostShade", Vector3.new(1.5, 0.5, 1.5), CFrame.new(V(x, 10.1, Z1 + 22.2)), Color3.fromRGB(48, 66, 52), M.Metal, BALL)
		local b2 = P("PostBulb", Vector3.new(0.35, 0.35, 0.35), CFrame.new(V(x, 9.85, Z1 + 22.2)), Color3.fromRGB(255, 236, 196), M.Neon, BALL)
		local pl2 = Instance.new("PointLight"); pl2.Range = 18; pl2.Brightness = 1; pl2.Parent = b2
	end
	return hall
end
return H
