local hatchStyle
--[[
	HatchCrew - tank commanders riding head-out in their turret hatches, on every live tank in the battle (yours and
	the enemy's). Purely visual and built here on the client: a small figure (chest, head, arms, the faction's
	tanker headgear) on a joint to the turret, so it turns with it.
	  - out of combat he rides chest-up, forearms on the hatch rim, scanning about; now and then he raises his
	    binoculars for a long look
	  - in a fight (his own gun has fired lately) he drops to eyes-out, and flinches at each shot
	  - hit: he's straight down inside and the hatch stays shut a while before he risks his head again
	  - knocked out: gone
	Where the hatch is: the turret's own Cupola part if it has one, else a spot on the turret roof by nation (German
	commander's cupola rear-left, US and British commanders rear-right, Soviet rear-centre...), found by a ray down
	onto the turret. Casemates (StuG, Jagdpanther, SU-100...) do the same on the superstructure roof and he rides
	on the hull. Open-topped vehicles, towed guns and lorries get none.
]]
local RunService = game:GetService("RunService")
local C = require(game:GetService("ReplicatedStorage"):WaitForChild("Squads"):WaitForChild("TankCatalog"))
local A = CFrame.Angles

local folder = Instance.new("Folder"); folder.Name = "HatchCrew"; folder.Parent = workspace
-- where the commander's hatch is on the turret roof: x across (- = left, as fractions of half the width), z along
-- (+ = toward the rear, fractions of half the length)
local SPOT = { Germany = { -0.25, 0.42 }, US = { 0.3, 0.3 }, UK = { 0.3, 0.3 }, USSR = { 0, 0.4 }, Japan = { 0.25, 0.3 }, France = { 0, 0.2 } }
-- the same for casemates (on the superstructure roof): German left rear, Soviet front right, US right rear,
-- Hungarian rear centre (Crew.md, "Casemate commander hatches (sourced)", 18 Dec)
local CASE_SPOT = { Germany = { -0.45, 0.45 }, USSR = { 0.6, -0.5 }, US = { 0.5, 0.6 }, Hungary = { 0, 0.8 } }
local HUNGARIAN = { ZrinyiII = true, TuranII = true }
-- uniforms: jacket, skin, headgear colour, headgear kind
-- skin tones (each commander gets one)
local SKINS = { Color3.fromRGB(214, 172, 136), Color3.fromRGB(198, 154, 116), Color3.fromRGB(226, 188, 156), Color3.fromRGB(184, 140, 104) }
local SKINS_JP = { Color3.fromRGB(214, 176, 132), Color3.fromRGB(200, 162, 120) }
local rgb = Color3.fromRGB
--[[ uniforms by nation and year - what tank commanders actually wore head-out in the hatch:
  Germany  the black Panzer wrap jacket (short, double-breasted, wide lapels, rose-pink Waffenfarbe piping on
           collar patches and shoulder straps); on the head 1939-40 the padded black beret (Schutzmuetze), 1941-42
           the black side cap (Feldmuetze M40), from 1943 the black M43 field cap with its short peak - always the
           headphone band over it and the throat microphone strapped round the neck
  USSR     the dark blue-grey tanker's overalls (kombinezon) with a brown belt, and the padded shlemofon: ribs of
           padding front to back over the crown, a padded brow roll, big ear flaps with the earphones sewn in
  US       the olive-drab tanker's jacket with dark knit collar and cuffs, and the M1938 tanker helmet: a brown
           fibre shell with ventilation holes, leather ear flaps with the earphones, goggles up on the brow
  UK       khaki battledress, the black Royal Tank Regiment beret pulled down to the right, headset
  Japan    khaki-brown tank crew coverall and the Japanese tank helmet: a cork shell ribbed with padding, ear
           flaps, goggles on the brow
  France   1918: horizon blue and the Adrian helmet with the tank crew's leather crash pad on the front; 1930s-40:
           the brown leather tank crew coat and the Mle 1935 tanker's helmet (Adrian crest, no front peak, leather
           brow pad) in khaki ]]
local function dressFor(spec)
	local f, y = spec.Faction, spec.Year or 1942
	if f == "Germany" then
		return { coat = rgb(30, 30, 32), trim = rgb(214, 120, 150), skin = SKINS, kind = y <= 1940 and "Beret" or (y <= 1942 and "SideCap" or "M43"),
			cap = rgb(24, 24, 26), jacket = "Wrap" }
	elseif f == "USSR" then
		return { coat = rgb(58, 64, 78), belt = rgb(92, 62, 36), skin = SKINS, kind = "Shlem", cap = y <= 1941 and rgb(34, 30, 28) or rgb(64, 60, 52),
			jacket = "Overall" }
	elseif f == "Japan" then
		return { coat = rgb(122, 104, 66), belt = rgb(88, 60, 34), skin = SKINS_JP, kind = "JpHelmet", cap = rgb(150, 128, 86), jacket = "Overall" }
	elseif f == "France" then
		if y <= 1925 then return { coat = rgb(108, 128, 152), skin = SKINS, kind = "Adrian", cap = rgb(96, 112, 128), jacket = "Tunic" } end
		return { coat = rgb(92, 62, 40), skin = SKINS, kind = "Adrian", cap = rgb(98, 92, 66), jacket = "Leather" }
	elseif f == "UK" then
		return { coat = rgb(124, 110, 78), belt = rgb(110, 104, 78), skin = SKINS, kind = "RTR", cap = rgb(22, 22, 26), jacket = "Overall" }
	end
	return { coat = rgb(98, 92, 62), knit = rgb(52, 50, 40), skin = SKINS, kind = "M1938", cap = rgb(84, 62, 40), jacket = "Tanker" }
end

local function part(name, size, color, parent)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.Color = color; p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function joint(name, p0, p1, c0, c1)
	local m = Instance.new("Motor6D"); m.Name = name; m.Part0 = p0; m.Part1 = p1; m.C0 = c0; m.C1 = c1 or CFrame.identity; m.Parent = p1
	return m
end

-- the figure: an R15 crewman (the gun crews' rig, at the tank crews' size), stripped to the waist up, in his
-- nation's tank uniform; torso origin = the middle of the chest, joints as any R15 figure
local RIG = game:GetService("ReplicatedStorage"):WaitForChild("Squads"):WaitForChild("GunCrew")
local CREW_SCALE = 0.584          -- the tank crew size (CrewTemplates: a crewman's chest is 0.62 studs across)
local KEEP = { Head = true, UpperTorso = true, LowerTorso = true, RightUpperArm = true, RightLowerArm = true, RightHand = true,
	LeftUpperArm = true, LeftLowerArm = true, LeftHand = true }
local function build(dress, s, seed)
	local f = RIG:Clone(); f.Name = "Commander"
	-- (the Humanoid goes first: left in, it re-applies its own body scales over ScaleTo)
	for _, c in f:GetChildren() do
		if not (c:IsA("BasePart") and KEEP[c.Name]) then c:Destroy() end
	end
	-- scaled down to the crew size by hand (sizes, joint offsets, attachments)
	local sc = CREW_SCALE * s
	for _, p in f:GetDescendants() do
		if p:IsA("BasePart") then
			p.Size = p.Size * sc
		elseif p:IsA("Motor6D") then
			p.C0 = CFrame.new(p.C0.Position * sc) * (p.C0 - p.C0.Position)
			p.C1 = CFrame.new(p.C1.Position * sc) * (p.C1 - p.C1.Position)
		elseif p:IsA("Attachment") then
			p.Position = p.Position * sc
		end
	end
	local R = Random.new(math.floor((seed or 0) * 1000))
	local skin = dress.skin[R:NextInteger(1, #dress.skin)]
	local coat, dark = dress.coat, dress.coat:Lerp(Color3.new(0, 0, 0), 0.35)
	local fabric = Enum.Material.SmoothPlastic
	local leather = Enum.Material.Leather
	for _, p in f:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = false; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true
			if p.Name:find("Hand") then p.Color = skin
			elseif p.Name ~= "Head" then p.Color = coat; p.Material = dress.jacket == "Leather" and leather or fabric end
		elseif p:IsA("BallSocketConstraint") or p:IsA("NoCollisionConstraint") or p:IsA("WrapTarget") or p:IsA("FaceControls") then
			p:Destroy()
		end
	end
	local head, torso, lower = f.Head, f.UpperTorso, f.LowerTorso
	-- (the rig's head texture is opaque white and hides the skin colour: it comes off, the head takes the
	--  man's skin tone and a plain face goes on as a decal)
	if head:IsA("MeshPart") then head.TextureID = "" end
	head.Color = skin
	local face = Instance.new("Decal"); face.Name = "face"; face.Face = Enum.NormalId.Front
	face.Texture = "rbxasset://textures/face.png"; face.Parent = head
	local J = { torso = torso, Head = head, Neck = head:FindFirstChild("Neck"),
		RS = f.RightUpperArm:FindFirstChild("RightShoulder"), LS = f.LeftUpperArm:FindFirstChild("LeftShoulder"),
		RE = f.RightLowerArm:FindFirstChild("RightElbow"), LE = f.LeftLowerArm:FindFirstChild("LeftElbow"),
		RHand = f.RightHand }
	local V = function(x, y, z) return Vector3.new(x, y, z) * s end
	-- a detail welded onto a body part: shape "Ball" (an ellipsoid), "Cyl" (a disc / rod along x), "Wedge" or a block
	local function bit(name, on, size, color, cf, shape, mat)
		local p = part(name, V(size.X, size.Y, size.Z), color, f)
		p.CastShadow = false
		if mat then p.Material = mat end
		if shape == "Ball" then
			local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.Sphere; m.Parent = p
		elseif shape == "Cyl" then
			local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.Cylinder; m.Parent = p
		elseif shape == "Wedge" then
			local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.Wedge; m.Parent = p
		end
		local w = Instance.new("Weld"); w.Part0 = on; w.Part1 = p
		w.C0 = CFrame.new(cf.Position * s) * (cf - cf.Position); w.Parent = p
		return p
	end
	local function cf(x, y, z, rx, ry, rz) return CFrame.new(x, y, z) * CFrame.Angles(rx or 0, ry or 0, rz or 0) end

	-- ---- headgear ----
	local k, cap = dress.kind, dress.cap
	local function phones(onTop)
		-- headphone band over the top and an earpiece over each ear (the German set: two black cups on a band)
		-- (Dfh.b headset: a sprung steel band, each earphone a round bakelite cup in a thick rubber ear pad -
		--  modelled as a cup, a pad ring and a cap with a centre boss, in dark greys, so it reads as a
		--  headphone and not as a hole in his head)
		local band = rgb(40, 40, 40)
		local pad = rgb(34, 32, 30)
		local cupC = rgb(58, 56, 52)
		local top = onTop or 0.2
		bit("PhoneBand", head, Vector3.new(0.16, 0.025, 0.04), band, cf(0, top, 0.03), nil, Enum.Material.Metal)
		local dx, dy = 0.12, top - 0.07
		local len, ang = math.sqrt(dx * dx + dy * dy), math.atan2(dx, dy)
		for _, sg in { -1, 1 } do
			bit("PhoneStrap", head, Vector3.new(0.025, len, 0.04), band, cf((0.08 + dx / 2) * sg, 0.07 + dy / 2, 0.03, 0, 0, -ang * sg), nil, Enum.Material.Metal)
			bit("EarPad", head, Vector3.new(0.035, 0.105, 0.105), pad, cf(0.196 * sg, 0.0, 0.03), "Cyl", Enum.Material.SmoothPlastic)
			bit("Earphone", head, Vector3.new(0.045, 0.085, 0.085), cupC, cf(0.222 * sg, 0.0, 0.03), "Cyl", Enum.Material.Plastic)
			bit("EarBoss", head, Vector3.new(0.02, 0.035, 0.035), rgb(82, 80, 76), cf(0.247 * sg, 0.0, 0.03), "Cyl", Enum.Material.Metal)
		end
	end
	local function goggles(y, tilt)
		local g = rgb(70, 58, 40)
		bit("GoggleStrap", head, Vector3.new(0.04, 0.43, 0.41), g, cf(0, y, 0.01, tilt, 0, math.pi / 2), "Cyl")
		for _, sg in { -1, 1 } do
			bit("GoggleLens", head, Vector3.new(0.04, 0.09, 0.09), rgb(40, 52, 50), cf(0.075 * sg, y + 0.015, -0.205, tilt, math.pi / 2, 0), "Cyl", Enum.Material.Glass)
			bit("GoggleRim", head, Vector3.new(0.03, 0.105, 0.105), rgb(60, 54, 44), cf(0.075 * sg, y + 0.015, -0.195, tilt, math.pi / 2, 0), "Cyl", Enum.Material.Metal)
		end
	end
	if k == "Shlem" or k == "JpHelmet" then
		-- the padded crown and the ribs of padding over it, front to back
		bit("Helmet", head, Vector3.new(0.41, 0.26, 0.42), cap, cf(0, 0.13, 0.035), "Ball", leather)
		local ribs = k == "Shlem" and { -0.11, 0, 0.11 } or { -0.08, 0.08 }
		for _, x in ribs do
			bit("Rib", head, Vector3.new(0.075, 0.08, 0.42), cap:Lerp(rgb(0, 0, 0), 0.12), cf(x, 0.235 - math.abs(x) * 0.5, 0.04, 0, 0, -x * 2.2), "Ball", leather)
		end
		-- brow roll and the ear flaps with the earphones
		bit("BrowRoll", head, Vector3.new(0.37, 0.07, 0.09), cap:Lerp(rgb(0, 0, 0), 0.1), cf(0, 0.15, -0.14, 0.2, 0, 0), "Ball", leather)
		for _, sg in { -1, 1 } do
			bit("EarFlap", head, Vector3.new(0.08, 0.24, 0.19), cap, cf(0.195 * sg, 0.0, 0.045), "Ball", leather)
			bit("Earphone", head, Vector3.new(0.05, 0.1, 0.1), cap:Lerp(rgb(0, 0, 0), 0.3), cf(0.23 * sg, -0.005, 0.03), "Cyl", leather)
			bit("ChinStrap", head, Vector3.new(0.025, 0.14, 0.035), cap, cf(0.165 * sg, -0.1, 0.0, 0, 0, -0.2 * sg))
		end
		if k == "JpHelmet" then goggles(0.16, 0.25) end
	elseif k == "M1938" then
		-- the fibre shell with its ventilation holes, the leather ear flaps, goggles up on the brow
		bit("Helmet", head, Vector3.new(0.42, 0.26, 0.43), cap, cf(0, 0.135, 0.035), "Ball", Enum.Material.Plastic)
		bit("Crest", head, Vector3.new(0.05, 0.05, 0.36), cap:Lerp(rgb(0, 0, 0), 0.15), cf(0, 0.26, 0.03), "Ball")
		for i = -2, 2 do
			bit("Vent", head, Vector3.new(0.025, 0.025, 0.025), rgb(28, 24, 20), cf(i * 0.06, 0.235 - math.abs(i) * 0.03, -0.08 + math.abs(i) * 0.02), "Ball")
		end
		for _, sg in { -1, 1 } do
			bit("EarFlap", head, Vector3.new(0.07, 0.22, 0.17), cap:Lerp(rgb(40, 28, 20), 0.4), cf(0.195 * sg, -0.02, 0.03), "Ball", leather)
			bit("Earphone", head, Vector3.new(0.05, 0.09, 0.09), rgb(30, 28, 26), cf(0.225 * sg, -0.02, 0.03), "Cyl")
		end
		goggles(0.16, 0.3)
	elseif k == "Adrian" then
		-- the Adrian shell and its crest, a short brim at the back only, the leather crash pad on the brow
		bit("Helmet", head, Vector3.new(0.43, 0.27, 0.44), cap, cf(0, 0.16, 0.035), "Ball", Enum.Material.Metal)
		bit("Crest", head, Vector3.new(0.05, 0.12, 0.36), cap, cf(0, 0.28, 0.035), "Ball", Enum.Material.Metal)
		bit("BackBrim", head, Vector3.new(0.43, 0.02, 0.16), cap, cf(0, 0.07, 0.17, -0.35, 0, 0), "Ball", Enum.Material.Metal)
		bit("CrashPad", head, Vector3.new(0.33, 0.065, 0.08), rgb(66, 44, 30), cf(0, 0.14, -0.16, 0.25, 0, 0), "Ball", leather)
		for _, sg in { -1, 1 } do bit("ChinStrap", head, Vector3.new(0.025, 0.2, 0.035), rgb(66, 44, 30), cf(0.17 * sg, -0.05, 0.0, 0, 0, -0.15 * sg)) end
	elseif k == "M43" then
		-- the M43 field cap: a soft crown, the turned-up band round it, a short stiff peak
		bit("Cap", head, Vector3.new(0.38, 0.15, 0.4), cap, cf(0, 0.215, 0.015), "Ball", fabric)
		bit("CapBand", head, Vector3.new(0.075, 0.37, 0.39), cap, cf(0, 0.165, 0.015, 0, 0, math.pi / 2), "Cyl", fabric)
		bit("Peak", head, Vector3.new(0.28, 0.03, 0.14), cap, cf(0, 0.15, -0.205, -0.15, 0, 0), "Ball", fabric)
		phones(0.21)
	elseif k == "SideCap" then
		-- the M40 Feldmuetze: a boat-shaped side cap, worn tipped to the right
		-- (it sits down over the head: the turned-up flap wider than the skull all round, the crown rising to a
		--  ridge front to back like a boat, the national cockade and eagle on the front)
		bit("CapBase", head, Vector3.new(0.09, 0.4, 0.42), cap, cf(0.01, 0.15, 0.01, 0, 0, math.pi / 2 - 0.1), "Cyl", fabric)
		bit("CapFlap", head, Vector3.new(0.405, 0.07, 0.43), cap:Lerp(rgb(0, 0, 0), 0.12), cf(0.01, 0.17, 0.01, 0, 0, -0.1), "Ball", fabric)
		bit("CapCrown", head, Vector3.new(0.3, 0.17, 0.41), cap, cf(0.02, 0.225, 0.01, 0, 0, -0.1), "Ball", fabric)
		bit("CapRidge", head, Vector3.new(0.08, 0.06, 0.4), cap, cf(0.035, 0.3, 0.01, 0, 0, -0.1), "Ball", fabric)
		bit("CapCockade", head, Vector3.new(0.02, 0.04, 0.04), rgb(180, 40, 36), cf(0.01, 0.16, -0.215, 0, math.pi / 2, 0), "Cyl")
		bit("CapEagle", head, Vector3.new(0.09, 0.025, 0.015), rgb(170, 168, 160), cf(0.015, 0.215, -0.208))
		-- (the headset band went over the top of the cap)
		phones(0.315)
	elseif k == "Beret" then
		-- the 1930s Panzer beret: a large padded black beret over a crash liner
		bit("Beret", head, Vector3.new(0.47, 0.16, 0.47), cap, cf(0, 0.2, 0.01), "Ball", fabric)
		bit("BeretBand", head, Vector3.new(0.06, 0.4, 0.41), cap, cf(0, 0.15, 0.01, 0, 0, math.pi / 2), "Cyl", fabric)
		phones(0.24)
	elseif k == "RTR" then
		bit("Beret", head, Vector3.new(0.45, 0.1, 0.45), cap, cf(0.05, 0.2, 0.0, 0, 0, -0.3), "Ball", fabric)
		bit("BeretBand", head, Vector3.new(0.05, 0.37, 0.39), cap, cf(0, 0.16, 0.01, 0, 0, math.pi / 2), "Cyl", fabric)
		bit("CapBadge", head, Vector3.new(0.05, 0.06, 0.02), rgb(180, 180, 172), cf(-0.08, 0.18, -0.2), nil, Enum.Material.Metal)
		phones(0.18)
	end
	if dress.trim then
		-- throat microphone (German crews)
		bit("ThroatMic", torso, Vector3.new(0.04, 0.19, 0.19), rgb(26, 26, 26), cf(0, 0.3, 0, 0, 0, math.pi / 2), "Cyl")
	end

	-- ---- jacket ----
	local jk = dress.jacket
	if jk == "Wrap" then
		-- double-breasted, the wide lapels open in a V, pink-piped collar patches and shoulder straps
		for _, sg in { -1, 1 } do
			bit("Lapel", torso, Vector3.new(0.17, 0.3, 0.03), dark, cf(0.1 * sg, 0.12, -0.165, 0, 0, 0.35 * sg), "Wedge", fabric)
			bit("CollarPatch", torso, Vector3.new(0.07, 0.045, 0.02), dress.trim, cf(0.12 * sg, 0.18, -0.175, 0, 0, 0.3 * sg))
			bit("ShoulderStrap", torso, Vector3.new(0.08, 0.02, 0.2), dress.trim:Lerp(coat, 0.55), cf(0.22 * sg, 0.27, 0, 0, 0, -0.15 * sg))
		end
		bit("Undershirt", torso, Vector3.new(0.09, 0.1, 0.02), rgb(70, 72, 62), cf(0, 0.22, -0.162))
		bit("Wrap", torso, Vector3.new(0.02, 0.36, 0.02), dark, cf(0.09, 0.0, -0.165, 0, 0, 0.08))
		for i = 0, 2 do bit("Button", torso, Vector3.new(0.035, 0.035, 0.02), dark, cf(-0.03, 0.02 - i * 0.1, -0.165), "Ball") end
	elseif jk == "Overall" then
		bit("Collar", torso, Vector3.new(0.07, 0.3, 0.3), dark, cf(0, 0.27, 0, 0, 0, math.pi / 2), "Cyl")
		bit("Placket", torso, Vector3.new(0.035, 0.5, 0.02), dark, cf(0, 0, -0.163))
		for _, sg in { -1, 1 } do
			bit("Pocket", torso, Vector3.new(0.14, 0.13, 0.02), coat, cf(0.15 * sg, 0.07, -0.165))
			bit("PocketFlap", torso, Vector3.new(0.15, 0.04, 0.025), dark, cf(0.15 * sg, 0.14, -0.168))
		end
		if dress.belt then
			bit("Belt", lower, Vector3.new(0.08, 0.66, 0.34), dress.belt, cf(0, 0.02, 0, 0, 0, math.pi / 2), "Cyl", leather)
			bit("Buckle", lower, Vector3.new(0.08, 0.07, 0.02), rgb(150, 136, 90), cf(0, 0.02, -0.172), nil, Enum.Material.Metal)
		end
	elseif jk == "Tanker" then
		-- the US tanker's jacket: knit collar, a zip down the front, slash pockets, knit waistband
		bit("KnitCollar", torso, Vector3.new(0.08, 0.32, 0.32), dress.knit, cf(0, 0.27, 0, 0, 0, math.pi / 2), "Cyl", fabric)
		bit("Zip", torso, Vector3.new(0.025, 0.52, 0.02), dark, cf(0, 0, -0.163), nil, Enum.Material.Metal)
		for _, sg in { -1, 1 } do bit("Pocket", torso, Vector3.new(0.02, 0.14, 0.02), dark, cf(0.17 * sg, -0.1, -0.163, 0, 0, -0.4 * sg)) end
		bit("KnitWaist", lower, Vector3.new(0.09, 0.66, 0.34), dress.knit, cf(0, 0.03, 0, 0, 0, math.pi / 2), "Cyl", fabric)
	elseif jk == "Leather" then
		bit("Collar", torso, Vector3.new(0.09, 0.4, 0.34), dark, cf(0, 0.26, 0.01, 0, 0, math.pi / 2), "Cyl", leather)
		for _, sg in { -1, 1 } do bit("Lapel", torso, Vector3.new(0.14, 0.24, 0.03), dark, cf(0.08 * sg, 0.14, -0.165, 0, 0, 0.3 * sg), "Wedge", leather) end
		for i = 0, 2 do bit("Button", torso, Vector3.new(0.04, 0.04, 0.02), rgb(40, 30, 22), cf(0.07, 0.02 - i * 0.1, -0.165), "Ball") end
	elseif jk == "Tunic" then
		bit("Collar", torso, Vector3.new(0.08, 0.3, 0.3), dark, cf(0, 0.27, 0, 0, 0, math.pi / 2), "Cyl", fabric)
		for i = 0, 3 do bit("Button", torso, Vector3.new(0.035, 0.035, 0.02), rgb(150, 140, 110), cf(0, 0.18 - i * 0.1, -0.165), "Ball", Enum.Material.Metal) end
	end
	-- cuffs (knit on the US jacket)
	for _, side in { "Right", "Left" } do
		local la = f:FindFirstChild(side .. "LowerArm")
		if la then bit("Cuff", la, Vector3.new(0.06, la.Size.X / s + 0.01, la.Size.Z / s + 0.01), dress.knit or dark, cf(0, -la.Size.Y / s / 2 + 0.03, 0, 0, 0, math.pi / 2), "Cyl", fabric) end
	end

	-- binoculars (in the right hand, shown only while he's using them): two barrels and the hinge
	-- the binoculars hang on their strap on his chest; he lifts them to his eyes for a look (BinoJ is moved
	-- every frame between the two, so they travel up with his hands)
	local bino = part("Binoculars", V(0.06, 0.08, 0.14), rgb(30, 30, 28), f)
	bino.Transparency = 1
	J.Bino = bino
	J.BinoJ = joint("BinoJ", J.torso, bino, CFrame.new(0, 0.05, -0.24) * CFrame.Angles(math.pi / 2, 0, 0))
	for _, sg in { -1, 1 } do
		bit("BinoStrap", torso, Vector3.new(0.022, 0.26, 0.012), rgb(52, 38, 26), cf(0.075 * sg, 0.17, -0.172, 0, 0, 0.32 * sg), nil, leather)
	end
	J.BinoBits = {}
	for _, sg in { -1, 1 } do
		local b = bit("BinoBarrel", bino, Vector3.new(0.2, 0.09, 0.09), rgb(30, 30, 28), cf(0.07 * sg, 0, 0, 0, math.pi / 2, 0), "Cyl", Enum.Material.Metal)
		local l = bit("BinoLens", bino, Vector3.new(0.01, 0.07, 0.07), rgb(70, 90, 96), cf(0.07 * sg, 0, -0.1, 0, math.pi / 2, 0), "Cyl", Enum.Material.Glass)
		table.insert(J.BinoBits, b); table.insert(J.BinoBits, l)
	end
	return f, J
end

local tanks = {}

-- find the commander's hatch: (turret base part, turret motor, spot in the turret's frame, turret width, yaw)
-- The turret roof is mapped with a grid of rays straight down (what the turret's own parts show from above,
-- the gun left out). On that map:
--   1. a modelled part named for a cupola / hatch, nearest where this nation's commander sat, wins
--   2. else a cupola: a round raised dome or ring standing proud of the roof round it (how nearly every
--      commander's station shows from above), the one nearest this nation's spot, out of the front of the roof
--   3. else this nation's spot, measured on the roof as it really is (not on a box round every part)
--   (a template's "CmdHatch" attribute - x across, z along the turret, studs from the ring centre - overrides all)
-- A casemate (no turret plating, only the gun) maps its superstructure roof the same way and rides on the hull.
local function hatchSpot(m, spec)
	local root = m:FindFirstChild("Root"); local tur = m:FindFirstChild("Turret")
	local tm = root and root:FindFirstChild("TurretMotor")
	-- (a template's "CmdMount" names the secondary turret the commander rides in instead - the M3 Lee's
	--  commander sat in the cupola on top of the little 37 mm turret, not in the hull)
	local mount = m:GetAttribute("CmdMount")
	local sec = mount and m:FindFirstChild("Secondary") and m.Secondary:FindFirstChild(mount)
	if sec and root and root:FindFirstChild("Sec_" .. mount) then tur = sec; tm = root["Sec_" .. mount] end
	local tb = tm and tm.Part1
	if not (tb and tur) then return nil end
	local ring = tb.CFrame * tm.C1
	local gun = tur:FindFirstChild("Gun")
	local yaw = 0
	local barrel = gun and gun:FindFirstChild("Barrel")
	if sec and tur == sec then barrel = nil end
	if barrel then
		local s = barrel.Size
		local ax = (s.X >= s.Y and s.X >= s.Z) and barrel.CFrame.RightVector * s.X / 2 or (s.Y >= s.Z and barrel.CFrame.UpVector * s.Y / 2 or barrel.CFrame.LookVector * s.Z / 2)
		local a, b = ring:PointToObjectSpace(barrel.Position + ax), ring:PointToObjectSpace(barrel.Position - ax)
		local tip = (Vector3.new(a.X, 0, a.Z).Magnitude > Vector3.new(b.X, 0, b.Z).Magnitude) and a or b
		if Vector3.new(tip.X, 0, tip.Z).Magnitude > 0.2 then yaw = math.atan2(-tip.X, -tip.Z) end
	end
	local yawCF = CFrame.Angles(0, yaw, 0)
	ring = ring * yawCF
	local parts, hatches, lo, hi, boxes
	local function collect(from, near)
		parts, hatches, boxes = {}, {}, {}
		lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
		for _, p in from:GetDescendants() do
			if p:IsA("BasePart") and not (gun and p:IsDescendantOf(gun)) and p.Transparency < 0.9
				and not (near and (p.Position - ring.Position).Magnitude > near) then
				table.insert(parts, p)
				local n = p.Name:lower()
				if n:find("cupola") or n:find("hatch") then table.insert(hatches, p) end
				local c, h = p.CFrame, p.Size / 2
				local a, b = Vector3.one * math.huge, -Vector3.one * math.huge
				for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
					local w = ring:PointToObjectSpace(c:PointToWorldSpace(Vector3.new(h.X * sx, h.Y * sy, h.Z * sz)))
					a = a:Min(w); b = b:Max(w)
				end end end
				lo = lo:Min(a); hi = hi:Max(b)
				boxes[p] = { a, b }
			end
		end
	end
	collect(tur)
	-- a casemate (StuG, Jagdpanther, SU-100, Ferdinand...): its "turret" is only the gun on its mount, and the
	-- commander's hatch is in the fixed superstructure roof. So map the whole vehicle's roof instead, and ride
	-- on the hull (the Root), not on the gun mount - he mustn't swing with the gun's few degrees of traverse.
	-- (Before this, a casemate gave up here: no commander ever showed on one.)
	local casemate = #parts == 0 and (spec.Type == "TD" or spec.Type == "SPG")
	if casemate then
		local hull = tm.Part0
		if not hull then return nil end
		-- (forward is the hull's own: a casemate's "Barrel" part is sometimes the stubby mantlet, whose far end
		--  points back. Squared to a quarter turn.)
		local r0 = hull.CFrame * tm.C0
		local fl = r0:VectorToObjectSpace(hull.CFrame.LookVector)
		yaw = math.floor(math.atan2(-fl.X, -fl.Z) / (math.pi / 2) + 0.5) * (math.pi / 2)
		yawCF = CFrame.Angles(0, yaw, 0)
		ring = r0 * yawCF
		tb = hull; tm = { C1 = tm.C0 }
		-- (the vehicle's own plating only: nothing parked or pooled far off - the Ferdinand's spare track-link
		--  pieces sit at the world origin)
		collect(m, 20)
	end
	if #parts == 0 then return nil end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
	local drop = hi.Y - lo.Y + 3
	local function probe(x, z)
		local hit = workspace:Raycast(ring:PointToWorldSpace(Vector3.new(x, hi.Y + 1.5, z)), -ring.UpVector * drop, rp)
		return hit and ring:PointToObjectSpace(hit.Position).Y or nil
	end
	if casemate then
		-- the superstructure roof: a coarse look down over the whole vehicle in rows across it. Each row's height
		-- is its upper quartile (the side slopes drop away); the roof is the unbroken run of rows within 0.2 of
		-- the highest (the engine deck behind and the glacis in front sit lower), and only that gets the fine map
		local S = 0.25
		local rows, best, bestY = {}, nil, -math.huge
		for j = 0, math.floor((hi.Z - lo.Z) / S) do
			local z = lo.Z + j * S
			local cells, hs = {}, {}
			for i = 0, math.floor((hi.X - lo.X) / S) do
				local y = probe(lo.X + i * S, z)
				if y then table.insert(cells, Vector2.new(lo.X + i * S, y)); table.insert(hs, y) end
			end
			table.sort(hs)
			local rh = #hs >= 3 and hs[math.ceil(#hs * 0.75)] or nil
			rows[j] = { z = z, cells = cells, h = rh }
			if rh and rh > bestY then best, bestY = j, rh end
		end
		if not best then return nil end
		local j0, j1 = best, best
		while rows[j0 - 1] and rows[j0 - 1].h and rows[j0 - 1].h > bestY - 0.2 do j0 -= 1 end
		while rows[j1 + 1] and rows[j1 + 1].h and rows[j1 + 1].h > bestY - 0.2 do j1 += 1 end
		local a, b = math.huge, -math.huge
		for j = j0, j1 do
			for _, c in rows[j].cells do if c.Y > bestY - 0.3 then a = math.min(a, c.X); b = math.max(b, c.X) end end
		end
		if a > b then return nil end
		lo = Vector3.new(a - S / 2, lo.Y, rows[j0].z - S / 2)
		hi = Vector3.new(b + S / 2, hi.Y, rows[j1].z + S / 2)
	end
	local G = math.clamp(math.max(hi.X - lo.X, hi.Z - lo.Z) / 40, 0.05, 0.12)
	local nx, nz = math.floor((hi.X - lo.X) / G) + 1, math.floor((hi.Z - lo.Z) / G) + 1
	local H, xs, zs = {}, {}, {}
	local n = 0
	for i = 0, nx - 1 do
		H[i] = {}
		for j = 0, nz - 1 do
			local y = probe(lo.X + i * G, lo.Z + j * G)
			H[i][j] = y
			if y then n += 1; table.insert(xs, lo.X + i * G); table.insert(zs, lo.Z + j * G) end
		end
	end
	if n < 8 then return nil end
	table.sort(xs); table.sort(zs)
	local function pct(t, q) return t[math.clamp(math.floor(#t * q + 0.5), 1, #t)] end
	local x0, x1, z0, z1 = pct(xs, 0.04), pct(xs, 0.96), pct(zs, 0.04), pct(zs, 0.96)
	-- (a casemate's fighting compartment roof starts at the gun mount and runs back: the smooth collision hull
	--  would otherwise carry the "roof" down the glacis)
	if casemate and z1 > 0.8 then z0 = math.max(z0, 0) end
	local W, L = x1 - x0, z1 - z0
	local mid = Vector3.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
	local sp = SPOT[spec.Faction] or { 0, 0.3 }
	if casemate then
		-- (a casemate commander's usual seat, Tank Expert 18 Dec (Crew.md, "Casemate commander hatches"): German left
		--  rear, Soviet front right, American right rear, the Hungarian Zrinyi rear centre. Each sourced vehicle
		--  carries its own CmdHatch; this is only for the rest)
		sp = CASE_SPOT[HUNGARIAN[spec.Id or ""] and "Hungary" or spec.Faction] or sp
	end
	local at = Vector3.new(mid.X + sp[1] * W / 2, 0, mid.Z + sp[2] * L / 2)
	local how = "nation"
	local fixed = m:GetAttribute("CmdHatch")
	if typeof(fixed) == "Vector3" then
		at = Vector3.new(fixed.X, 0, fixed.Z); how = "fixed"
	else
		local best, bd = nil, math.huge
		-- (on a casemate roof, a part named for the commander's own hatch or cupola beats the loader's and the
		--  rear hatches)
		local own = {}
		for _, h in (casemate and hatches or {}) do
			local n = h.Name:lower()
			if n:find("cupola") or n:find("cmd") or n:find("command") then table.insert(own, h) end
		end
		if #own > 0 then hatches = own end
		for _, h in hatches do
			local l = ring:PointToObjectSpace(h.Position)
			local dd = (Vector3.new(l.X, 0, l.Z) - at).Magnitude
			if l.Y > (lo.Y + hi.Y) / 2 and dd < bd and dd < math.max(W, L) * 0.6 then best, bd = l, dd end
		end
		if best then
			at = Vector3.new(best.X, 0, best.Z); how = "part"
		elseif casemate then
			-- a casemate's hull and superstructure are one or two big meshes whose collision is a smooth hull, so
			-- the roof map shows no cupola (and its edges read as false ones). A cupola modelled as its own small
			-- piece is used when it stands within 0.7 studs of this nation's spot - the tallest there (a cupola
			-- stands proudest; the gunner's sight hood and the loader's hatch sit lower). Which hatch was really the
			-- commander's differs from vehicle to vehicle: a template's CmdHatch (or a part named CmdHatch / Cupola)
			-- is the sure way, and this is only the fallback.
			local cb, ct = nil, -math.huge
			for p, bx in boxes do
				local a, b = bx[1], bx[2]
				local ex, ez = b.X - a.X, b.Z - a.Z
				local cx, cz = (a.X + b.X) / 2, (a.Z + b.Z) / 2
				-- (on the commander's side of the roof only, and standing proud of the roof round it: a cupola drum
				--  rises clear of the plate, a loader's or crew hatch lies nearly flush - it must never be taken for his)
				local side = sp[1] == 0 or (cx - mid.X) * sp[1] > 0
				if side and math.max(ex, ez) >= 0.35 and math.max(ex, ez) <= 1.3 and math.max(ex, ez) < 1.9 * math.min(ex, ez)
					and (Vector3.new(cx, 0, cz) - at).Magnitude < 0.7 and b.Y > ct then
					local ry = probe(cx, cz)
					local around = {}
					for _, o in { Vector2.new(a.X - 0.2, cz), Vector2.new(b.X + 0.2, cz), Vector2.new(cx, a.Z - 0.2), Vector2.new(cx, b.Z + 0.2) } do
						local y = probe(o.X, o.Y)
						if y then table.insert(around, y) end
					end
					table.sort(around)
					local base = around[math.ceil(#around / 2)]
					if ry and ry > b.Y - 0.25 and base and b.Y - base >= 0.12 then cb, ct = Vector3.new(cx, 0, cz), b.Y end
				end
			end
			if cb then at = cb; how = "piece" end
		else
			-- cupolas: cells standing proud of the roof half a stud round them, grouped into blobs
			local R = math.max(2, math.floor(0.45 / G + 0.5))
			local proud = {}
			for i = 0, nx - 1 do
				for j = 0, nz - 1 do
					local y = H[i][j]
					if y then
						local around = {}
						for a = 0, 7 do
							local ang = a / 8 * math.pi * 2
							local ii, jj = i + math.floor(math.cos(ang) * R + 0.5), j + math.floor(math.sin(ang) * R + 0.5)
							local v = H[ii] and H[ii][jj]
							table.insert(around, v or (y - 1))
						end
						table.sort(around)
						if y - around[5] > 0.09 then proud[i * 10000 + j] = true end
					end
				end
			end
			local seen, cb, cd = {}, nil, math.huge
			for key in proud do
				if not seen[key] then
					local stack, cells = { key }, {}
					seen[key] = true
					while #stack > 0 do
						local k = table.remove(stack)
						table.insert(cells, k)
						local i, j = math.floor(k / 10000), k % 10000
						for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
							local kk = (i + d[1]) * 10000 + (j + d[2])
							if proud[kk] and not seen[kk] then seen[kk] = true; table.insert(stack, kk) end
						end
					end
					local sx, sz = 0, 0
					local bx0, bx1, bz0, bz1 = math.huge, -math.huge, math.huge, -math.huge
					for _, k in cells do
						local x, z = lo.X + math.floor(k / 10000) * G, lo.Z + (k % 10000) * G
						sx += x; sz += z
						bx0, bx1, bz0, bz1 = math.min(bx0, x), math.max(bx1, x), math.min(bz0, z), math.max(bz1, z)
					end
					local cx, cz = sx / #cells, sz / #cells
					local ex, ez = bx1 - bx0 + G, bz1 - bz0 + G
					-- a cupola: round-ish, 0.35..1.3 studs across, on the roof (not its edge), not in its front quarter
					local round = math.max(ex, ez) < 1.9 * math.min(ex, ez)
					local size = math.max(ex, ez) >= 0.35 and math.max(ex, ez) <= 1.3
					local inside = cx > x0 + 0.12 * W and cx < x1 - 0.12 * W and cz > z0 + 0.25 * L and cz < z1 - 0.05 * L
					if round and size and inside then
						local dd = (Vector3.new(cx, 0, cz) - at).Magnitude
						if dd < cd then cb, cd = Vector3.new(cx, 0, cz), dd end
					end
				end
			end
			if cb and cd < math.max(W, L) * 0.55 then at = cb; how = "cupola" end
		end
	end
	-- the roof there: the middle height of what rays round the spot find
	local hs = {}
	for _, o in { Vector3.zero, Vector3.new(0.35, 0, 0), Vector3.new(-0.35, 0, 0), Vector3.new(0, 0, 0.35), Vector3.new(0, 0, -0.35) } do
		local y = probe(at.X + o.X, at.Z + o.Z)
		if y then table.insert(hs, y) end
	end
	if #hs == 0 then
		-- (the hatch is in a roof that isn't the turret's - a casemate: any of the vehicle's own plating under it)
		local all = {}
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Transparency < 0.9 and not (gun and p:IsDescendantOf(gun)) then table.insert(all, p) end
		end
		local rp2 = RaycastParams.new(); rp2.FilterType = Enum.RaycastFilterType.Include; rp2.FilterDescendantsInstances = all
		for _, o in { Vector3.zero, Vector3.new(0.25, 0, 0), Vector3.new(-0.25, 0, 0), Vector3.new(0, 0, 0.25), Vector3.new(0, 0, -0.25) } do
			local hit = workspace:Raycast(ring:PointToWorldSpace(Vector3.new(at.X + o.X, hi.Y + 3, at.Z + o.Z)), -ring.UpVector * (drop + 6), rp2)
			if hit then table.insert(hs, ring:PointToObjectSpace(hit.Position).Y) end
		end
	end
	table.sort(hs)
	local y = #hs > 0 and hs[math.ceil(#hs / 2 + 0.5)] or hi.Y
	return tb, tm, Vector3.new(at.X, y, at.Z), W, yawCF, how
end

-- how each tank's commander's hatch opened
local SPLIT = { PzIIIE = 1, PzIIIJ1 = 1, PzIIIL = 1, PzIIIM = 1, PzIIIN = 1, PzIV = 1, PzIVF2 = 1, PzIVG = 1,
	T34_1943 = 1, T3485 = 1, M4A1 = 1, M4A2 = 1, M4S = 1 }
local SWING = { PzIVH = 1, PzIVJ = 1, Panther = 1, PantherA = 1, PantherG = 1, PantherSperber = 1, TigerII = 1 }
local FRONT = { T34 = 1, T34_1940 = 1, T34_1942 = 1 }
hatchStyle = function(m, spec)
	local a = m:GetAttribute("HatchStyle")
	if a then return a end
	local id = m:GetAttribute("TankId") or ""
	return SPLIT[id] and "Split" or SWING[id] and "Swing" or FRONT[id] and "Front" or "Single"
end
local LIDPAINT = { Germany = Color3.fromRGB(74, 74, 70), US = Color3.fromRGB(76, 78, 52), USSR = Color3.fromRGB(70, 80, 52), Japan = Color3.fromRGB(110, 98, 70), France = Color3.fromRGB(92, 96, 72), UK = Color3.fromRGB(98, 94, 70) }
-- the binocular pose: shoulders forward / elbows bent / arms turned in / upper arms out (elbows up and wide);
-- where the glasses sit in front of the eyes
local BINO_POSE = { sh = 1.55, el = 1.75, yin = 0.95, out = 0.3, y = 0.1, z = 0.3 }
_G.HatchBinoPose = BINO_POSE
_G.HatchTanks = function() return tanks end
local OPEN = 1.95          -- the lid stood up on its hinge, leaning back a little
-- a half disc (thickness X, diameter Y, radius Z; the straight edge on -Z) for the two-piece cupola lids
local HALF = game:GetService("ReplicatedStorage"):WaitForChild("Squads"):WaitForChild("HatchHalfDisc", 10)
local HATCH_R = 0.42       -- the hatch opening's radius (a man's shoulders just go through)
local function add(m, tries)
	if tanks[m] then return end
	local spec = C.Tanks[m:GetAttribute("TankId") or ""]
	-- (NoHatch: no commander's hatch on the vehicle at all - the Ho-Ri's crew only show through its roof opening)
	if not spec or spec.NoHatch or spec.OpenTop or spec.Static or spec.Soft or spec.Type == "Truck" then return end
	if (m:GetAttribute("Health") or 1) <= 0 then return end
	local tb, tm, at, W, yawCF = hatchSpot(m, spec)
	if not tb then
		-- (a tank that's still streaming in has no turret plating to measure yet: look again shortly)
		tries = (tries or 0) + 1
		if tries < 6 and m.Parent then task.delay(0.6 * tries, add, m, tries) end
		return
	end
	-- every commander is the same size as the other crewmen (the light tanks too small to take him were scaled up)
	local s = 1
	local seed = math.random() * 100
	local f, J = build(dressFor(spec), s, seed)
	local ringInTb = tm.C1 * yawCF
	local hatchC0 = ringInTb * CFrame.new(at)
	J.Root = joint("Root", tb, J.torso, hatchC0)
	-- the hatch lid: a round steel lid on a hinge at the back of the opening, in the turret's paint
	-- (the turret mesh's own colour is usually white under its texture: the lid takes the nation's usual paint)
	-- HatchPaint: the colour of this tank's own turret roof, measured off its texture (so a dunkelgelb or
	-- camouflaged Panzer gets a dunkelgelb lid, not a panzer-grey one)
	local pc = m:GetAttribute("WheelPaint") or m:GetAttribute("HatchPaint") or LIDPAINT[spec.Faction] or Color3.fromRGB(78, 80, 62)
	local paint = pc
	local R = HATCH_R * s
	-- this tank's own hatch, measured off the model: its shape (Round / Oval / Rect), width across and length
	-- fore-and-aft (a man's shoulders need at least ~0.62 to go through)
	local shape = m:GetAttribute("HatchShape") or "Round"
	local HW = math.max(m:GetAttribute("HatchW") or R * 2.05, 0.62) * s
	local HL = math.max(m:GetAttribute("HatchL") or R * 2.05, 0.62) * s
	local round = shape ~= "Rect"
	-- the dark inside of the hatch: what you see past him down into the turret
	local well = part("HatchWell", Vector3.new(0.02, HW * 0.92, HL * 0.92), Color3.new(0.02, 0.02, 0.02), f)
	well.CastShadow = false
	if round then local wm = Instance.new("SpecialMesh"); wm.MeshType = Enum.MeshType.Cylinder; wm.Parent = well end
	joint("WellJ", tb, well, hatchC0 * CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, math.pi / 2))
	-- the lid, as this tank's hatch really opened (HatchStyle)
	local style = hatchStyle(m, spec)
	local leaves = {}
	-- the inside of the lid is painted as the inside of the tank was: ivory in German tanks, white in American
	-- ones, pale green-grey in Soviet ones - you see it when the lid stands open
	local INSIDE = { Germany = Color3.fromRGB(222, 212, 182), US = Color3.fromRGB(224, 222, 210), USSR = Color3.fromRGB(176, 188, 166), Japan = Color3.fromRGB(214, 206, 178), UK = Color3.fromRGB(230, 228, 216) }
	local inside = INSIDE[spec.Faction] or Color3.fromRGB(200, 198, 184)
	local dark = Color3.new(pc.R * 0.62, pc.G * 0.62, pc.B * 0.62)
	-- a proper armoured lid (part frame: +X = the outside face when shut, the hinge along Z = +depth/2, width
	-- along Y): a thick plate with a raised centre boss, the hinge knuckles on its hinge edge, the painted inside
	-- face and the grab handle on it. half = a D-shaped half lid (the straight edge is the split down the middle).
	local function leaf(name, along, depth, hinge, yaw, half)
		local p = part(name, Vector3.new(0.09, along, depth), paint, f)
		p.Material = Enum.Material.Metal
		local function kid(nm, size, cf, col, mat, cyl, shape)
			local q = part(name .. nm, size, col, f)
			q.Material = mat or Enum.Material.Metal
			if cyl then local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Cylinder; mesh.Parent = q end
			if shape then q.Shape = shape end
			joint(name .. nm .. "J", p, q, cf)
			return q
		end
		if half then
			-- the D: a true half circle (Squads.HatchHalfDisc, a disc cut in half), so the two halves make a round
			-- lid when shut and each is a smooth semicircle standing open
			p.Transparency = 1
			local function halfDisc(nm, size, z, x, col, mat)
				local q = HALF:Clone(); q.Name = name .. nm; q.Size = size; q.Color = col; q.Material = mat or Enum.Material.Metal
				q.CastShadow = true; q.Parent = f
				joint(name .. nm .. "J", p, q, CFrame.new(x, 0, z))
				return q
			end
			if HALF then
				halfDisc("Plate", Vector3.new(0.09, along, depth), 0, 0, paint)
				halfDisc("Boss", Vector3.new(0.03, along * 0.62, depth * 0.62), -depth / 2 + depth * 0.31, 0.055, dark)
				halfDisc("In", Vector3.new(0.012, along * 0.88, depth * 0.88), -depth / 2 + depth * 0.44, -0.05, inside, Enum.Material.SmoothPlastic)
			else
				local N = 10
				for k = 1, N do
					local t = (k - 0.5) / N
					local len = along * math.sqrt(math.max(0.05, 1 - t * t))
					kid("Slat" .. k, Vector3.new(0.09, len, depth / N + 0.004), CFrame.new(0, 0, -depth / 2 + t * depth), paint)
				end
			end
			-- a strip of reinforcing along the split edge, with the overlap lip the other half closes onto
			kid("Edge", Vector3.new(0.05, along * 0.96, 0.06), CFrame.new(0.06, 0, -depth / 2 + 0.03), dark)
			kid("Lip", Vector3.new(0.03, along * 0.9, 0.05), CFrame.new(-0.03, 0, -depth / 2 - 0.02), dark)
			-- bolt heads round the curved edge (the lid's cast-in hinge arm is bolted on)
			for k = 1, 5 do
				local a = (k - 3) / 2 * 1.1                  -- -1.1 .. 1.1 rad round the curve
				local r = 0.82
				local y = math.sin(a) * along / 2 * r
				local z = -depth / 2 + math.cos(a) * depth * r
				kid("Bolt" .. k, Vector3.new(0.045, 0.045, 0.045), CFrame.new(0.055, y, z), dark, nil, false, Enum.PartType.Ball)
			end
			-- the inside: a rubber seal along the curve and the locking lever by the split
			kid("Seal", Vector3.new(0.02, along * 0.8, 0.035), CFrame.new(-0.055, 0, depth / 2 - 0.08), Color3.fromRGB(24, 22, 20), Enum.Material.SmoothPlastic)
			kid("LockHub", Vector3.new(0.05, 0.07, 0.07), CFrame.new(-0.07, along * 0.2, -depth * 0.2), Color3.fromRGB(46, 46, 44), nil, false, Enum.PartType.Cylinder)
			kid("LockBar", Vector3.new(0.025, 0.03, depth * 0.45), CFrame.new(-0.095, along * 0.2, -depth * 0.32), Color3.fromRGB(46, 46, 44))
		else
			if round then local mesh = Instance.new("SpecialMesh"); mesh.MeshType = Enum.MeshType.Cylinder; mesh.Parent = p end
			-- the raised centre boss (the cast lid is thicker in the middle) and the painted inside face
			kid("Boss", Vector3.new(0.035, along * 0.6, depth * 0.6), CFrame.new(0.055, 0, 0), dark, nil, round)
			kid("In", Vector3.new(0.012, along * 0.86, depth * 0.86), CFrame.new(-0.05, 0, 0), inside, Enum.Material.SmoothPlastic, round)
			-- the rim: a slightly bigger, darker lip under the plate where it seats on the ring
			kid("Rim", Vector3.new(0.03, along * 1.05, depth * 1.05), CFrame.new(-0.03, 0, 0), dark, nil, round)
			-- bolt heads round the boss
			for k = 1, 8 do
				local a = k / 8 * math.pi * 2
				kid("Bolt" .. k, Vector3.new(0.045, 0.045, 0.045), CFrame.new(0.06, math.cos(a) * along * 0.37, math.sin(a) * depth * 0.37), dark, nil, false, Enum.PartType.Ball)
			end
			-- a lifting lug on top, by the edge away from the hinge
			kid("Lug", Vector3.new(0.07, 0.12, 0.04), CFrame.new(0.07, 0, -depth * 0.38), dark)
			-- the inside: rubber seal ring, and the locking wheel in the middle with its two dogs
			kid("Seal", Vector3.new(0.015, along * 0.92, depth * 0.92), CFrame.new(-0.042, 0, 0), Color3.fromRGB(24, 22, 20), Enum.Material.SmoothPlastic, round)
			kid("In2", Vector3.new(0.012, along * 0.8, depth * 0.8), CFrame.new(-0.052, 0, 0), inside, Enum.Material.SmoothPlastic, round)
			kid("LockHub", Vector3.new(0.05, 0.1, 0.1), CFrame.new(-0.075, 0, 0), Color3.fromRGB(46, 46, 44), nil, false, Enum.PartType.Cylinder)
			kid("LockBar", Vector3.new(0.025, along * 0.62, 0.035), CFrame.new(-0.09, 0, 0) * CFrame.Angles(math.rad(30), 0, 0), Color3.fromRGB(46, 46, 44))
		end
		-- the hinge: two knuckles on the hinge edge, a pin through them
		for _, sy in { -1, 1 } do
			kid("Knuckle" .. (sy > 0 and "A" or "B"), Vector3.new(along * 0.16, 0.1, 0.1),
				CFrame.new(0, sy * along * 0.27, depth / 2 - 0.02) * CFrame.Angles(0, 0, math.pi / 2), dark, nil, false, Enum.PartType.Cylinder)
		end
		kid("Pin", Vector3.new(along * 0.7, 0.04, 0.04), CFrame.new(0, 0, depth / 2 - 0.02) * CFrame.Angles(0, 0, math.pi / 2), dark, nil, false, Enum.PartType.Cylinder)
		-- the counterbalance spring alongside the hinge (it takes the lid's weight so one man can lift it)
		kid("Spring", Vector3.new(along * 0.34, 0.07, 0.07), CFrame.new(-0.06, 0, depth / 2 - 0.1) * CFrame.Angles(0, 0, math.pi / 2), Color3.fromRGB(56, 54, 50), Enum.Material.DiamondPlate, false, Enum.PartType.Cylinder)
		for _, sy in { -1, 1 } do
			kid("Arm" .. (sy > 0 and "A" or "B"), Vector3.new(0.05, 0.04, 0.16), CFrame.new(0, sy * along * 0.27, depth / 2 - 0.1), dark)
		end
		-- the grab handle on the inside face: a bar on two short legs
		local hz = half and -depth * 0.1 or 0
		kid("Handle", Vector3.new(0.03, along * 0.32, 0.03), CFrame.new(-0.11, 0, hz), Color3.fromRGB(40, 40, 38))
		for _, sy in { -1, 1 } do kid("Leg" .. (sy > 0 and "A" or "B"), Vector3.new(0.07, 0.03, 0.03), CFrame.new(-0.08, sy * along * 0.15, hz), Color3.fromRGB(40, 40, 38)) end
		local T = CFrame.new(0, 0, -depth / 2) * CFrame.Angles(0, 0, math.pi / 2)
		local j = joint(name .. "J", tb, p, hatchC0 * CFrame.new(hinge) * CFrame.Angles(0, yaw, 0), T:Inverse())
		-- the fixed half of the hinge: two brackets on the hatch ring the knuckles turn between
		for _, sy in { -1, 1 } do
			local br = part(name .. "Bracket" .. (sy > 0 and "A" or "B"), Vector3.new(along * 0.08, 0.12, 0.1), dark, f)
			br.Material = Enum.Material.Metal
			joint(name .. "BracketJ" .. sy, tb, br, hatchC0 * CFrame.new(hinge) * CFrame.Angles(0, yaw, 0) * CFrame.new(sy * along * 0.4, 0.02, 0.03))
		end
		table.insert(leaves, j)
		return p
	end
	local grip
	if style == "Split" then
		-- two half lids hinged at the sides, each standing up beside him (Panzer III / IV cupola to 1943,
		-- the early Sherman's commander's hatch, the T-34's two-flap cupola)
		leaf("HatchLid", HL, HW / 2, Vector3.new(-HW / 2, 0.05, 0), -math.pi / 2, round)
		leaf("HatchLid2", HL, HW / 2, Vector3.new(HW / 2, 0.05, 0), math.pi / 2, round)
	elseif style == "Swing" then
		-- the late German cupola: the one-piece lid lifts a little and swings round flat to the rear on a side pivot
		grip = leaf("HatchLid", HL, HW, Vector3.new(-HW / 2, 0.05, 0), -math.pi / 2)
	elseif style == "Front" then
		-- the big turret hatch hinged at the front, swung up forward (the early T-34's)
		grip = leaf("HatchLid", HW, HL, Vector3.new(0, 0.05, -HL / 2), math.pi)
	else
		grip = leaf("HatchLid", HW, HL, Vector3.new(0, 0.05, HL / 2), 0)
	end
	-- the late German cupola lid rides on a pivot post at its side: lifted up the post, then swung round
	if grip and style == "Swing" then
		local post = part("HatchLidPost", Vector3.new(0.22, 0.1, 0.1), Color3.new(pc.R * 0.6, pc.G * 0.6, pc.B * 0.6), f)
		post.Shape = Enum.PartType.Cylinder; post.Material = Enum.Material.Metal
		joint("PostJ", tb, post, hatchC0 * CFrame.new(-HW / 2, 0.12, 0) * CFrame.Angles(0, 0, math.pi / 2))
	end
	J.Leaves, J.Style = leaves, style
	-- the lid and the dark opening are only drawn while the hatch is open: shut, the tank's own modelled hatch is
	-- what shows, so nothing flat sits on top of the turret
	J.LidParts = {}
	for _, p in f:GetChildren() do
		if p:IsA("BasePart") and (p.Name:find("^HatchLid") or p.Name == "LidGrip" or p.Name == "HatchWell") then table.insert(J.LidParts, p) end
	end
	J.LidShown = true
	f.Parent = folder
	local now = os.clock()
	local st = { m = m, f = f, J = J, s = s, hatchC0 = hatchC0, tb = tb, seed = math.random() * 100,
		hp = m:GetAttribute("Health") or 0, hitAt = -99, downUntil = 0, last = now,
		up = 1, lid = OPEN, head = 0, body = 0, pitch = 0, bw = 0, reach = 0, leanP = 0, leanR = 0,
		lookAt = 0, lookPitch = 0, nextLook = now + 1 + math.random() * 2, binoAt = now + 3 + math.random() * 5, binoUntil = 0 }
	tanks[m] = st
end
local function remove(m)
	local st = tanks[m]
	if st then st.f:Destroy(); tanks[m] = nil end
end

local function consider(d)
	if d.Name == "TurretMotor" and d:IsA("Motor6D") then
		local m = d.Parent and d.Parent.Parent
		if m and m:IsA("Model") and m:GetAttribute("TankId") then task.defer(add, m) end
	end
end
workspace.DescendantAdded:Connect(consider)
for _, d in workspace:GetDescendants() do consider(d) end

-- a critically damped spring: x chases target with no overshoot, at a rate set by w (higher = snappier)
local function spring(st, k, target, w, dt)
	local x, v = st[k], st[k .. "V"] or 0
	local a = w * w * (target - x) - 2 * w * v
	v += a * dt; x += v * dt
	st[k], st[k .. "V"] = x, v
	return x
end
local function lerp(a, b, t) return a + (b - a) * t end

local frame = 0
RunService.RenderStepped:Connect(function()
	frame += 1
	local now = os.clock()
	local cam = workspace.CurrentCamera
	local camPos, camLook = cam.CFrame.Position, cam.CFrame.LookVector
	for m, st in tanks do
		if not m.Parent or not st.J.torso.Parent then remove(m) continue end
		local hp = m:GetAttribute("Health") or 1
		if hp <= 0 or m:GetAttribute("Destroyed") then remove(m) continue end
		if hp < st.hp - 0.5 then st.hitAt = now end
		st.hp = hp
		local p = st.J.torso.Position
		local off = p - camPos
		local d = off.Magnitude
		if d > 260 then continue end
		local onScreen = d < 12 or off.Unit:Dot(camLook) > 0.45
		-- (off screen: barely updated; far away: a few times a second is all the eye can tell)
		local every = (not onScreen) and 20 or (d > 120 and 4 or (d > 60 and 2 or 1))
		if frame % every ~= 0 then continue end
		local dtAll = math.min(now - st.last, 0.5); st.last = now
		local s = st.s
		-- out only while the crew is searching: once a target's found (or the tank's been hit) he drops inside and
		-- pulls the lid shut behind him, and stays buttoned up a while after it goes quiet
		local combat = m:GetAttribute("Combat") == true
		local manned = m:GetAttribute("CrewC") ~= false
		if combat or now - st.hitAt < 9 or not manned then
			st.downUntil = math.max(st.downUntil, now + 4 + (st.seed % 1) * 4)
		end
		local wantOut = manned and now > st.downUntil
		-- the tank's own motion: he sways with its acceleration (a little behind it, like a man braced in a hatch)
		local vel = st.tb.AssemblyLinearVelocity
		local acc = st.lastVel and (vel - st.lastVel) / math.max(dtAll, 1e-3) or Vector3.zero
		st.lastVel = vel
		local frameCF = st.tb.CFrame * st.hatchC0
		local la = frameCF:VectorToObjectSpace(acc)
		local leanPT = math.clamp(la.Z * 0.018, -0.3, 0.3)
		local leanRT = math.clamp(la.X * 0.018, -0.25, 0.25)
		-- scanning: pick somewhere new to look every few seconds; the eyes and head get there first, the body
		-- turns after them, part of the way
		if now > st.nextLook then
			st.nextLook = now + 1.4 + math.random() * 3
			st.lookAt = (math.random() * 2 - 1) * (math.random() < 0.25 and 2.2 or 1.3)
			st.lookPitch = math.random() * 0.18 - 0.06
		end
		if wantOut and now > st.binoAt and st.up > 0.9 then
			-- a long look through the glasses: a slow sweep across one sector, then they come down onto his chest
			st.binoUntil = now + 4.5 + math.random() * 4; st.binoAt = st.binoUntil + 5 + math.random() * 9
			st.lookAt = (math.random() * 2 - 1) * 1.1; st.nextLook = st.binoUntil + 0.6
			st.sweepDir = math.random() < 0.5 and -1 or 1; st.binoFrom = now
		end
		local test = workspace:GetAttribute("HatchBinoTest")
		if test ~= nil then
			wantOut = true
			if test and now > st.binoUntil then st.binoUntil = now + 8; st.binoFrom = now; st.sweepDir = 1; st.lookAt = 0 end
			if not test then st.binoUntil = 0 end
			for k in BINO_POSE do local v = workspace:GetAttribute("BinoPose_" .. k); if v then BINO_POSE[k] = v end end
		end
		local bino = (now < st.binoUntil and wantOut) and 1 or 0
		-- step the springs in small pieces (a far / off-screen man is updated rarely)
		local n = math.max(1, math.ceil(dtAll / 0.02))
		local dt = dtAll / n
		for _ = 1, n do
			if wantOut then
				-- push the lid open first, then come up through the hatch
				spring(st, "lid", OPEN, 4.5, dt)
				spring(st, "up", st.lid > OPEN * 0.7 and 1 or -0.2, 2.6, dt)
			else
				-- down fast, dragging the lid shut over his head as he goes
				spring(st, "up", -0.25, 8.5, dt)
				spring(st, "lid", OPEN * math.clamp((st.up - 0.05) / 0.65, 0, 1), 11, dt)
			end
			local reachT = 0
			if not wantOut and st.up > 0.02 and st.up < 0.95 then reachT = 1 end          -- hand up on the lid, pulling it down
			if wantOut and st.lid < OPEN * 0.85 and st.up < 0.35 then reachT = 1 end     -- pushing it open
			spring(st, "reach", reachT, 9, dt)
			spring(st, "bw", bino, 3.6, dt)
			-- with the glasses up the whole upper body turns as one, slowly, sweeping the sector
			local sweep = st.binoFrom and math.clamp((now - st.binoFrom) / 6, 0, 1) * 0.7 * (st.sweepDir or 1) or 0
			spring(st, "head", st.lookAt + (sweep - 0.35 * (st.sweepDir or 1)) * st.bw, 6.5 - 4 * st.bw, dt)
			spring(st, "body", st.head * 0.45, 2.2, dt)
			spring(st, "pitch", st.lookPitch, 4, dt)
			spring(st, "leanP", leanPT, 4.5, dt)
			spring(st, "leanR", leanRT, 4.5, dt)
		end
		local J = st.J
		local t = now + st.seed
		local breathe = math.sin(t * 1.35) * 0.022
		local up = st.up
		J.Root.C0 = st.hatchC0 * CFrame.new(0, 0.22 * s + (math.min(up, 1) - 1) * 1.3 * s, 0)
			* A(0, st.body, 0) * A(-0.05 + breathe + st.leanP * up, 0, st.leanR * up)
		local u = math.clamp(st.lid / OPEN, 0, 1)
		local showLid = u > 0.04 or up > 0.02
		if showLid ~= J.LidShown then
			J.LidShown = showLid
			for _, p in J.LidParts do p.LocalTransparencyModifier = showLid and 0 or 1 end
		end
		if J.Style == "Swing" then
			-- up off its seat first, then round
			J.Leaves[1].Transform = CFrame.new(0, 0.1 * math.min(1, u * 3), 0) * A(0, -1.75 * math.clamp((u - 0.15) / 0.85, 0, 1), 0)
		elseif J.Style == "Split" then
			-- (the two halves stand up past the vertical and lean out to the sides, clear of his shoulders)
			for _, l in J.Leaves do l.Transform = A(2.05 * u, 0, 0) end
		else
			J.Leaves[1].Transform = A((J.Style == "Front" and 1.75 or 1.8) * u, 0, 0)
		end
		-- through the glasses the head is held still (no idle wander), chin a touch down into them
		local b, r = st.bw, st.reach
		local calm = 1 - b
		J.Neck.Transform = A(0, (st.head - st.body) * (1 - 0.5 * b), 0) * A(st.pitch * calm + breathe * 0.5 + math.noise(t * 0.4, 3.3) * 0.04 * calm + b * 0.04, 0, math.noise(t * 0.3, 7.1) * 0.05 * calm)
		-- arms: forearms on the hatch rim (shifting with the body's turn) / both hands bring the binoculars to
		-- the eyes, elbows up and out / right hand up on the lid
		local e = b * b * (3 - 2 * b)
		local shift = math.clamp(st.body * 0.35, -0.3, 0.3)
		local BS, BE, BY, BO = BINO_POSE.sh, BINO_POSE.el, BINO_POSE.yin, BINO_POSE.out
		local shR = lerp(lerp(0.55 - shift, BS, e), 2.75, r)
		local elR = lerp(lerp(1.15, BE, e), 0.35, r)
		local shL = lerp(0.55 + shift, BS, e)
		local elL = lerp(1.15, BE, e)
		local yin = BY * e
		local out = lerp(0.12, BO, e)
		J.RS.Transform = A(0, yin, 0) * A(shR + breathe, 0, out + 0.15 * r)
		J.LS.Transform = A(0, -yin, 0) * A(shL + breathe, 0, -out)
		J.RE.Transform = A(elR, 0, 0)
		J.LE.Transform = A(elL, 0, 0)
		-- the binoculars: on the chest strap, carried up with the hands to the eyes
		local chest = CFrame.new(0, 0.02 * s, -0.225 * s) * A(math.pi / 2, 0, 0)
		local face = J.torso.CFrame:ToObjectSpace(J.Head.CFrame) * CFrame.new(0, BINO_POSE.y * s, -BINO_POSE.z * s)
		J.BinoJ.C0 = chest:Lerp(face, e)
		local tv = up > 0.05 and 0 or 1
		if J.Bino.Transparency ~= tv then J.Bino.Transparency = tv; for _, q in J.BinoBits do q.Transparency = tv end end
	end
end)
