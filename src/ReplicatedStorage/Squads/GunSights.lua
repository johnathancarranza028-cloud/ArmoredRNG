--[[
	GunSights - the gunner's sight of every vehicle: which telescope it really had, its magnification(s), and its
	reticle, drawn exactly centred on the eyepiece (the aim point is the eyepiece's centre - the screen centre).

	GS.For(tankId, spec)      -> sight { Name, Style, Zooms = { 2.5, 5 }, Scale = range-scale label }
	GS.Draw(eyeFrame, sight)  -> handle { Frame, SetAimColor(c3), Destroy() }

	Reticles (drawn from the real ones, simplified to what reads at game size):
	  TZF        German tank telescopes (TZF 4 - TZF 12a): the big aiming triangle, three smaller lead triangles
	             either side, the range scale round the top of the field (hundreds of metres)
	  Sfl        German assault-gun / anti-tank sights (Sfl.ZF 1a, ZF 3x8, WZF): an aiming chevron, a fine
	             horizontal line with lead marks, a range ladder at the side
	  Soviet     TOD-6 / TMFD-7 / TSh-15/16/17 / OP-2: the aiming chevron, lead scales of thousandths either
	             side with a gap, a fine line below; range scales by ammunition down the left (Б = AP, О = HE)
	  SovietTOP  the early TOP telescope: a plain cross with mil graduations
	  US         M70 / M71 / M76 telescopes: horizontal mil scale (5-mil marks, longer every 10), the vertical
	             range line below the centre marked in hundreds of yards
	  British    No.33 / No.50 / No.43: the central aiming post rising to a point at the centre, a lead line
	             with marks, range lines
	  Japanese   Type 94 / Type 97: a cross in a ring, graduated
	  French     L.711 / L.739 / L.767: a fine cross with a small ring at the centre, graduated
]]
local GS = {}

-- the sights themselves: style, magnification(s) (the first is the default), the range scale's unit
local S = {
	-- Germany
	["TZF 2"] = { Style = "TZF", Zooms = { 2.5 } },
	["TZF 3a"] = { Style = "TZF", Zooms = { 2.5 } },
	["TZF (t)"] = { Style = "TZF", Zooms = { 2.6 } },
	["Sfl.Z.F.1a"] = { Style = "Sfl", Zooms = { 5 } },
	["TZF 4"] = { Style = "TZF", Zooms = { 2.5 } },
	["TZF 5a"] = { Style = "TZF", Zooms = { 2.5 } },
	["TZF 5b"] = { Style = "TZF", Zooms = { 2.5 } },
	["TZF 5e"] = { Style = "TZF", Zooms = { 2.4 } },
	["TZF 5f"] = { Style = "TZF", Zooms = { 2.4 } },
	["TZF 5f/1"] = { Style = "TZF", Zooms = { 2.4 } },
	["TZF 6/38"] = { Style = "TZF", Zooms = { 2.5 } },
	["TZF 38(t)"] = { Style = "TZF", Zooms = { 2.6 } },
	["TZF 9b"] = { Style = "TZF", Zooms = { 2.5 } },
	["TZF 9c"] = { Style = "TZF", Zooms = { 2.5, 5 } },
	["TZF 9d"] = { Style = "TZF", Zooms = { 3, 6 } },
	["TZF 12"] = { Style = "TZF", Zooms = { 2.5 } },
	["TZF 12a"] = { Style = "TZF", Zooms = { 2.5, 5 } },
	["Sfl.ZF 1a"] = { Style = "Sfl", Zooms = { 5 } },
	["Sfl.ZF 5"] = { Style = "Sfl", Zooms = { 5 } },
	["WZF 2/1"] = { Style = "Sfl", Zooms = { 5, 10 } },
	["ZF 3x8"] = { Style = "Sfl", Zooms = { 3 } },
	["ZF 20E"] = { Style = "Sfl", Zooms = { 4 } },
	["Rblf 36"] = { Style = "Sfl", Zooms = { 4 } },
	-- Soviet Union
	["TOP"] = { Style = "SovietTOP", Zooms = { 2.5 } },
	["TOD-6"] = { Style = "Soviet", Zooms = { 2.5 } },
	["TMFD"] = { Style = "Soviet", Zooms = { 2.5 } },
	["TMFD-7"] = { Style = "Soviet", Zooms = { 2.5 } },
	["TMFP"] = { Style = "Soviet", Zooms = { 2.5 } },
	["TSh-15"] = { Style = "Soviet", Zooms = { 4 } },
	["TSh-16"] = { Style = "Soviet", Zooms = { 4 } },
	["TSh-17"] = { Style = "Soviet", Zooms = { 4 } },
	["TSh-19"] = { Style = "Soviet", Zooms = { 4 } },
	["ST-10"] = { Style = "Soviet", Zooms = { 4 } },
	["OP-2"] = { Style = "Soviet", Zooms = { 3.5 } },
	-- United States
	["M5"] = { Style = "US", Zooms = { 2 } },
	["M54"] = { Style = "US", Zooms = { 3 } },
	["M21A1"] = { Style = "US", Zooms = { 2.5 } },
	["M70F"] = { Style = "US", Zooms = { 3 } },
	["M70D"] = { Style = "US", Zooms = { 3 } },
	["M70G"] = { Style = "US", Zooms = { 3 } },
	["M71D"] = { Style = "US", Zooms = { 5 } },
	["M71C"] = { Style = "US", Zooms = { 5 } },
	["M71K"] = { Style = "US", Zooms = { 5 } },
	["M76F"] = { Style = "US", Zooms = { 5 } },
	["M33"] = { Style = "US", Zooms = { 3 } },
	["M18A1"] = { Style = "US", Zooms = { 3 } },
	["M12 panoramic"] = { Style = "US", Zooms = { 4 } },
	-- Britain
	["No.33"] = { Style = "British", Zooms = { 1.9 } },
	["No.50x3"] = { Style = "British", Zooms = { 3 } },
	["No.43x3"] = { Style = "British", Zooms = { 3 } },
	-- Japan
	["Type 94"] = { Style = "Japanese", Zooms = { 2.5 } },
	["Type 97"] = { Style = "Japanese", Zooms = { 4 } },
	["Type 1 panoramic"] = { Style = "Japanese", Zooms = { 4 } },
	-- France
	["L.711"] = { Style = "French", Zooms = { 1.6 } },
	["L.739"] = { Style = "French", Zooms = { 2.5 } },
	["L.767"] = { Style = "French", Zooms = { 2.5 } },
}
for n, s in S do s.Name = n end
GS.Sights = S

-- every vehicle's own sight
GS.Tank = {
	-- Germany
	PzIIIE = "TZF 5a", Pz38t = "TZF 38(t)", PzII = "TZF 4", PzIV = "TZF 5b",
	PzIIIJ1 = "TZF 5e", PzIIIL = "TZF 5e", PzIIIM = "TZF 5e", PzIIIN = "TZF 5e",
	PzIVF2 = "TZF 5f", PzIVG = "TZF 5f", PzIVH = "TZF 5f/1", PzIVJ = "TZF 5f/1",
	Tiger = "TZF 9b", TigerE = "TZF 9c", TigerII = "TZF 9d",
	NbFz = "TZF 2", Maus = "TZF 12", PantherII = "TZF 12a", TigerP = "TZF 9b", Brummbar = "Sfl.Z.F.1a", Hummel = "Rblf 36", Pz35t = "TZF (t)", Sdkfz222 = "TZF 3a",
	KV220 = "TOD-6", T50 = "TOP", T3457 = "TMFD", SU122 = "ST-10", SU100 = "TSh-19", SU85M = "TSh-15", IS3 = "TSh-17",
	M6A1 = "M70F", T95 = "M76F", M8LAC = "M70D",
	PzIIIF = "TZF 5a", M5A1 = "M70D", M4A2_76 = "M71D", Calliope = "M70F", HoNiII = "Type 1 panoramic", HaTo = "Type 1 panoramic",
	Panther = "TZF 12", PantherA = "TZF 12a", PantherG = "TZF 12a", PantherSperber = "TZF 12a",
	Puma = "TZF 6/38", TuranII = "TZF 5f",
	StuG = "Sfl.ZF 1a", StuGF = "Sfl.ZF 1a", StuGG = "Sfl.ZF 1a", StuH42 = "Sfl.ZF 1a", ZrinyiII = "Sfl.ZF 1a",
	JgPzIV = "Sfl.ZF 1a", PzIV70 = "Sfl.ZF 1a", Hetzer = "Sfl.ZF 1a", Ferdinand = "Sfl.ZF 1a", Nashorn = "Sfl.ZF 1a",
	Sturmtiger = "Sfl.ZF 1a", Jagdpanther = "Sfl.ZF 5", Jagdtiger = "WZF 2/1",
	Marder2 = "ZF 3x8", Marder3 = "ZF 3x8", Marder3H = "ZF 3x8", PzJgI = "ZF 3x8", Sdkfz251_22 = "ZF 3x8",
	Pak38 = "ZF 3x8", Pak40 = "ZF 3x8", Flak88 = "ZF 20E",
	Bison = "Rblf 36", Wespe = "Rblf 36", PW42 = "Rblf 36",
	-- Soviet Union
	T26 = "TOP", BT5 = "TOP", BT7 = "TOP", T28 = "TOP", T35 = "TOP", SMK = "TOD-6",
	KV1 = "TOD-6", KV2 = "TOD-6", T34_1940 = "TOD-6", T34 = "TOD-6", KV1Z = "TOD-6", SU100Y = "TOD-6",
	T60 = "TMFP", T34_1942 = "TMFD", T34_1943 = "TMFD-7",
	KV85 = "TSh-15", T3485 = "TSh-16", IS2 = "TSh-17", ISU152 = "ST-10",
	SU76M = "OP-2", ZiS3 = "OP-2", BM13 = "OP-2",
	MatildaII = "No.33", Valentine = "No.33",
	-- Britain: the 2-pdr's No.33; the 75 mm's No.50x3 (Cromwell, Churchill); the 17-pdr's and 77 mm's No.43x3
	MatildaUK = "No.33", ValentineUK = "No.33", StuartUK = "M54", ShermanUK = "M70F",
	Cromwell = "No.50x3", ChurchillVII = "No.50x3", Crocodile = "No.50x3", Firefly = "No.43x3", Comet = "No.43x3", TOGII = "No.43x3", BlackPrince = "No.43x3",
	-- United States
	M2A4 = "M5", M3Stuart = "M54", M3Lee = "M21A1", LVT = "M54", M3GMC = "M33",
	M4S = "M70F", M4A1 = "M70F", M4A2 = "M70F", Jumbo75 = "M70F",
	Jumbo = "M71D", M4A1_76W = "M71D", M4A3_76W = "M71D", M4A3E8 = "M71D",
	M10 = "M70G", M18 = "M76F", M36 = "M76F", M24 = "M71K", M26 = "M71C", T26E4 = "M71C",
	M7 = "M12 panoramic", M1AT57 = "M18A1",
	-- Japan
	Type89 = "Type 94", HaGo = "Type 94", ChiHa = "Type 97", KeNi = "Type 97", HoNi = "Type 1 panoramic", HoRo = "Type 1 panoramic", Type1AT = "Type 97",
	-- France
	FT17 = "L.711", R35 = "L.739", H39 = "L.739", S35 = "L.767", CharB1 = "L.767",
}
-- (anything not listed: the usual sight of its nation and period)
local function byNation(spec)
	local f, y = spec and spec.Faction or "", spec and spec.Year or 1942
	if f == "Germany" then return y <= 1941 and "TZF 5b" or (y <= 1943 and "TZF 5f" or "TZF 12a") end
	if f == "USSR" then return y <= 1941 and "TOD-6" or (y <= 1943 and "TMFD-7" or "TSh-16") end
	if f == "US" then return y <= 1943 and "M70F" or "M71D" end
	if f == "UK" then return y <= 1942 and "No.33" or "No.50x3" end
	if f == "Japan" then return "Type 97" end
	if f == "France" then return "L.739" end
	return "TZF 5f"
end
function GS.For(id, spec)
	local n = GS.Tank[id or ""] or byNation(spec)
	return S[n] or S["TZF 5f"]
end

-- ---------------- drawing ----------------
-- all positions in the eyepiece's own square frame: (0, 0) is its centre (= the aim point), +-0.5 its edge,
-- y down. Line widths in pixels.
local function newFrame(parent, col)
	local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = col; f.AnchorPoint = Vector2.new(0.5, 0.5); f.Parent = parent
	return f
end
function GS.Draw(eye, sight)
	local INK = Color3.fromRGB(16, 16, 14)
	local root = Instance.new("Frame"); root.Name = "Reticle"; root.BackgroundTransparency = 1; root.Size = UDim2.fromScale(1, 1)
	root.AnchorPoint = Vector2.new(0.5, 0.5); root.Position = UDim2.fromScale(0.5, 0.5); root.Parent = eye
	local aimParts = {}
	local function line(x1, y1, x2, y2, w, aim)
		local dx, dy = x2 - x1, y2 - y1
		local len = math.sqrt(dx * dx + dy * dy)
		local f = newFrame(root, INK)
		f.Size = UDim2.new(len, w, 0, w)
		f.Position = UDim2.fromScale(0.5 + (x1 + x2) / 2, 0.5 + (y1 + y2) / 2)
		f.Rotation = math.deg(math.atan2(dy, dx))
		if aim then table.insert(aimParts, f) end
		return f
	end
	local function hline(x1, x2, y, w, aim) return line(x1, y, x2, y, w, aim) end
	local function vline(x, y1, y2, w, aim)
		-- (vertical: drawn unrotated, so the pixel width stays crisp)
		local f = newFrame(root, INK)
		f.Size = UDim2.new(0, w, y2 - y1, 0)
		f.Position = UDim2.fromScale(0.5 + x, 0.5 + (y1 + y2) / 2)
		if aim then table.insert(aimParts, f) end
		return f
	end
	-- a solid triangle pointing up, its tip exactly at (x, y): stacked slices
	local function triangle(x, y, w, h, aim)
		local N = 12
		for i = 0, N - 1 do
			local f = newFrame(root, INK)
			local ww = w * (i + 0.5) / N
			f.Size = UDim2.new(ww, 0, h / N, 1)
			f.Position = UDim2.fromScale(0.5 + x, 0.5 + y + h * (i + 0.5) / N)
			if aim then table.insert(aimParts, f) end
		end
	end
	local function chevron(x, y, w, h, t, aim)
		line(x, y, x - w / 2, y + h, t, aim); line(x, y, x + w / 2, y + h, t, aim)
	end
	local function text(x, y, s, size)
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Text = s; l.Font = Enum.Font.GothamBold
		l.TextColor3 = INK; l.TextSize = size or 12; l.AnchorPoint = Vector2.new(0.5, 0.5)
		l.Size = UDim2.fromOffset(40, 16); l.Position = UDim2.fromScale(0.5 + x, 0.5 + y); l.Parent = root
		return l
	end
	local style = sight.Style
	if style == "TZF" then
		-- the aiming triangle (tip = point of aim), three lead triangles each side on the same line
		triangle(0, 0, 0.075, 0.06, true)
		for i = 1, 3 do
			triangle(-0.1 * i, 0, 0.04, 0.032); triangle(0.1 * i, 0, 0.04, 0.032)
		end
		-- the range scale round the top of the field (hundreds of metres; the gunner sets it to the range)
		for i = 0, 20 do
			local a = math.rad(-60 + i * 6)
			local r1, r2 = 0.43, (i % 2 == 0) and 0.405 or 0.418
			line(math.sin(a) * r1, -math.cos(a) * r1, math.sin(a) * r2, -math.cos(a) * r2, 2)
			if i % 4 == 0 then text(math.sin(a) * 0.38, -math.cos(a) * 0.38, tostring(i * 2), 11) end
		end
	elseif style == "Sfl" then
		-- the aiming chevron on a fine horizontal line with lead marks, a range ladder at the left
		chevron(0, 0, 0.06, 0.05, 3, true)
		hline(-0.27, -0.05, 0.012, 2); hline(0.05, 0.4, 0.012, 2)
		for i = 1, 6 do
			if i > 3 then
				vline(0.05 + i * 0.055, 0.012 - (i % 2 == 0 and 0.03 or 0.018), 0.012, 2)
				continue
			end
			vline(-0.05 - i * 0.055, 0.012 - (i % 2 == 0 and 0.03 or 0.018), 0.012, 2)
			vline(0.05 + i * 0.055, 0.012 - (i % 2 == 0 and 0.03 or 0.018), 0.012, 2)
		end
		vline(-0.36, -0.3, 0.3, 2)
		for i = 0, 12 do
			local y = -0.3 + i * 0.05
			hline(-0.36, -0.36 + (i % 2 == 0 and 0.03 or 0.017), y, 2)
			if i % 2 == 0 and i ~= 6 then text(-0.3, y, tostring(i * 2), 11) end
		end
	elseif style == "Soviet" then
		-- the aiming chevron (tip = point of aim), lead scales either side after a gap, a fine line below
		chevron(0, 0, 0.05, 0.035, 3, true)
		hline(-0.26, -0.06, 0, 2); hline(0.06, 0.36, 0, 2)
		for i = 1, 6 do
			local big = i % 2 == 0
			if i > 4 then
				vline(0.06 + i * 0.05, -(big and 0.03 or 0.016), 0, 2)
				if big then text(0.06 + i * 0.05, -0.05, tostring(i * 4), 10) end
				continue
			end
			vline(-0.06 - i * 0.05, -(big and 0.03 or 0.016), 0, 2); vline(0.06 + i * 0.05, -(big and 0.03 or 0.016), 0, 2)
			if big then text(-0.06 - i * 0.05, -0.05, tostring(i * 4), 10); text(0.06 + i * 0.05, -0.05, tostring(i * 4), 10) end
		end
		vline(0, 0.06, 0.3, 2)
		-- range scales down the left side, one per kind of round (Б armour-piercing, О high-explosive)
		for c, lab in { "Б", "О" } do
			local x = -0.39 + (c - 1) * 0.065
			text(x, -0.28, lab, 13)
			vline(x, -0.25, 0.25, 2)
			for i = 0, 10 do
				local y = -0.25 + i * 0.05
				hline(x, x + (i % 2 == 0 and 0.025 or 0.014), y, 2)
				if i % 4 == 0 and c == 1 then text(x - 0.035, y, tostring(i * 2), 10) end
			end
		end
	elseif style == "SovietTOP" then
		vline(0, -0.38, 0.38, 2, true); hline(-0.38, 0.38, 0, 2, true)
		for i = 1, 7 do
			local k = i % 2 == 0 and 0.022 or 0.013
			vline(i * 0.05, -k, k, 2); vline(-i * 0.05, -k, k, 2)
			hline(-k, k, i * 0.05, 2)
		end
	elseif style == "US" then
		-- the mil scale across (5-mil marks, longer every 10), the range line down from the centre
		hline(-0.38, -0.012, 0, 2, true); hline(0.012, 0.38, 0, 2, true)
		for i = 1, 14 do
			local k = i % 2 == 0 and 0.024 or 0.012
			vline(i * 0.026, -k, 0, 2); vline(-i * 0.026, -k, 0, 2)
			if i % 4 == 0 then text(i * 0.026, -0.045, tostring(i * 5), 10); text(-i * 0.026, -0.045, tostring(i * 5), 10) end
		end
		vline(0, 0.012, 0.38, 2, true)
		for i = 1, 9 do
			local y = i * 0.04
			local k = i % 2 == 0 and 0.03 or 0.017
			hline(-k, k, y, 2)
			if i % 2 == 0 then text(0.065, y, tostring(i), 10) end
		end
	elseif style == "British" then
		-- the aiming post rising to a point at the centre, the lead line with its marks, range lines
		local f = newFrame(root, INK); f.Size = UDim2.new(0.018, 0, 0.34, 0); f.Position = UDim2.fromScale(0.5, 0.5 + 0.04 + 0.17); table.insert(aimParts, f)
		chevron(0, 0, 0.022, 0.04, 3, true)
		hline(-0.38, -0.05, 0, 2); hline(0.05, 0.38, 0, 2)
		for i = 1, 4 do
			vline(-0.05 - i * 0.07, -0.035, 0.035, 2); vline(0.05 + i * 0.07, -0.035, 0.035, 2)
			text(-0.05 - i * 0.07, -0.06, tostring(i), 10); text(0.05 + i * 0.07, -0.06, tostring(i), 10)
		end
		for i = 1, 4 do hline(-0.03 - i * 0.012, 0.03 + i * 0.012, 0.08 * i, 2) end
	elseif style == "Japanese" then
		vline(0, -0.4, 0.4, 2, true); hline(-0.4, 0.4, 0, 2, true)
		local ring = newFrame(root, INK); ring.BackgroundTransparency = 1; ring.Size = UDim2.fromScale(0.16, 0.16); ring.Position = UDim2.fromScale(0.5, 0.5)
		local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0.5, 0); rc.Parent = ring
		local st = Instance.new("UIStroke"); st.Thickness = 2; st.Color = INK; st.Parent = ring
		for i = 1, 7 do
			vline(i * 0.05, -0.012, 0.012, 2); vline(-i * 0.05, -0.012, 0.012, 2)
			hline(-0.012, 0.012, i * 0.05, 2); hline(-0.012, 0.012, -i * 0.05, 2)
		end
	else -- French
		vline(0, -0.4, -0.02, 1, true); vline(0, 0.02, 0.4, 1, true); hline(-0.4, -0.02, 0, 1, true); hline(0.02, 0.4, 0, 1, true)
		local ring = newFrame(root, INK); ring.BackgroundTransparency = 1; ring.Size = UDim2.fromScale(0.04, 0.04); ring.Position = UDim2.fromScale(0.5, 0.5)
		local rc = Instance.new("UICorner"); rc.CornerRadius = UDim.new(0.5, 0); rc.Parent = ring
		local st = Instance.new("UIStroke"); st.Thickness = 1.5; st.Color = INK; st.Parent = ring
		for i = 1, 8 do vline(i * 0.045, -0.01, 0.01, 1); vline(-i * 0.045, -0.01, 0.01, 1) end
	end
	-- the sight's name on the eyepiece edge, as engraved
	local nm = text(0, 0.445, sight.Name, 12); nm.Size = UDim2.fromOffset(160, 16); nm.TextTransparency = 0.25
	local h = { Frame = root }
	function h.SetAimColor(c) for _, f in aimParts do f.BackgroundColor3 = c end end
	function h.Destroy() root:Destroy() end
	return h
end

return GS
