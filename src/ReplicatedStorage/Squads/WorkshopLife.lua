--[[
	WorkshopLife - the Tank Works hall at work (client only, built into FactoryClient's scene).
	  W.Build(f, at)       add the people, machines and clutter (at(x,y,z,yaw) = hall-space CFrame)
	  W.SetActive(f, on)   start / stop the animation, the radio and the night lamps (while the hall is open)
	What moves:
	  - the overhead crane: the bridge runs along its rails, the hoist pays out cable and test-fits the turret
	    over the stripped T-34 hull, lifts it again and parks it at the empty end of the line
	  - three mechanics in coveralls walk between jobs (R15, the default walk / idle animations); one grinds a
	    weld seam on a KV-1 (sparks), one works on the stripped hull, one keeps going back to the radio
	  - a 1940s counterbalance fork truck shuttles a pallet of crates between the stores and the heavy line,
	    forks raised when loaded, driven by a seated mechanic
	  - the radio on the bench plays quietly (a band tune, filtered thin like a valve set)
	  - after dark the tripod work lamps beside the stands come on
]]
local W = {}
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")

local FLOOR = 0.4               -- the hall floor's top (hall space); x LK once the life-size hall is built
-- The hall, its lines and vehicles are built LK times bigger than these coordinates (life-size tanks); people and
-- their kit stay man-sized. S() puts a spot from the old plan into the big hall; BW / LW / RW keep something at its
-- distance from the back / left / right wall.
local LK = 1
local function S(v) return v * LK end
local function BW(z) return -42 * LK + (z + 42) end
local function LW(x) return -70 * LK + (x + 70) end
local function RW(x) return 70 * LK - (70 - x) end
local ANIM = { Walk = "rbxassetid://507777826", Idle = "rbxassetid://507766388", Sit = "rbxassetid://2506281703" }
local RADIO_TUNE = "rbxassetid://1844644501"      -- (APM "Ballroom Fox": a foxtrot)

local function mk(parent, name, size, cf, color, mat, shape)
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
local function wedge(parent, name, size, cf, color, mat)
	local p = Instance.new("WedgePart"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false
	p.Size = size; p.CFrame = cf; p.Color = color; p.Material = mat or Enum.Material.SmoothPlastic; p.Parent = parent
	return p
end
local CYL = Enum.PartType.Cylinder
local BALL = Enum.PartType.Ball
local M = Enum.Material

-- ---------------- people ----------------
local SKIN = { Color3.fromRGB(206, 164, 128), Color3.fromRGB(190, 146, 110), Color3.fromRGB(214, 172, 136), Color3.fromRGB(150, 104, 72) }
local OVERALL = { Color3.fromRGB(54, 64, 86), Color3.fromRGB(70, 74, 60), Color3.fromRGB(60, 58, 54) }
-- ---------------- work clothes ----------------
-- Each man dressed for his job, period working clothes built onto the R15 rig (welded, they move with him):
--   Mechanic1  blue denim bib-and-brace overalls over a grey work shirt, sleeves rolled, leather boots
--   Mechanic2  khaki boiler suit under a leather welder's apron, gauntlets, goggles pushed up on the cap
--   Mechanic3  navy boiler suit, collar and chest pocket, leather belt with a tool pouch, red neckerchief,
--              sleeves rolled, a knitted wool cap, a moustache
--   Driver     khaki shirt under a buttoned leather jerkin, olive trousers, wool scarf, tweed cap, gloves
local LEATHER = Color3.fromRGB(96, 64, 40)
local BOOT = Color3.fromRGB(58, 40, 28)
local BRASS = Color3.fromRGB(176, 146, 72)
local function wear(r, limb, name, size, off, color, mat, shape)
	local l = r:FindFirstChild(limb)
	if not l then return nil end
	local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = l.CFrame * off; p.Color = color
	p.Material = mat or M.SmoothPlastic; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.Anchored = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.CastShadow = size.Magnitude > 0.5
	if shape then p.Shape = shape end
	local w = Instance.new("WeldConstraint"); w.Part0 = l; w.Part1 = p; w.Parent = p
	p.Parent = r
	return p
end
local function colour(r, list, c, mat)
	for _, n in list do local p = r:FindFirstChild(n); if p then p.Color = c; if mat then p.Material = mat end end end
end
local ARMS_U = { "LeftUpperArm", "RightUpperArm" }
local ARMS_L = { "LeftLowerArm", "RightLowerArm" }
local LEGS = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" }
local function sz(r, n) local p = r:FindFirstChild(n); return p and p.Size or Vector3.one end
-- rolled-up sleeves: bare forearms, a rolled cuff round each upper arm
local function rolled(r, sleeve, skin)
	colour(r, ARMS_L, skin, M.SmoothPlastic)
	for _, a in ARMS_U do
		local s = sz(r, a)
		wear(r, a, "RolledCuff", Vector3.new(s.X + 0.08, 0.26, s.Z + 0.08), CFrame.new(0, -s.Y / 2 + 0.14, 0), sleeve:Lerp(Color3.new(1, 1, 1), 0.08))
	end
end
local function boots(r, col)
	colour(r, { "LeftFoot", "RightFoot" }, col or BOOT, M.Leather)
	for _, n in { "LeftLowerLeg", "RightLowerLeg" } do
		local s = sz(r, n)
		wear(r, n, "BootTop", Vector3.new(s.X + 0.02, 0.42, s.Z + 0.06), CFrame.new(0, -s.Y / 2 + 0.21, 0), col or BOOT, M.Leather)
	end
end
local function capOff(r) for _, n in { "Cap", "Brim" } do local c = r:FindFirstChild(n); if c then c:Destroy() end end end
local CLOTH = M.SmoothPlastic
-- head gear: real cap meshes from the catalogue (the classic newsboy cap, a knitted watch cap), welded to the head
local NEWSBOY, TWEED, PLAID = "rbxassetid://10519380", "rbxassetid://10519388", "rbxassetid://44480632"
local WATCHCAP, WATCHTEX = "rbxassetid://8220359068", "rbxassetid://8220160801"
local function hat(r, name, meshId, tex, scale, off, vcol)
	local head = r:FindFirstChild("Head")
	if not head then return nil end
	local p = Instance.new("Part"); p.Name = name; p.Size = Vector3.one; p.CFrame = head.CFrame * off
	p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; p.Anchored = false
	local m = Instance.new("SpecialMesh"); m.MeshType = Enum.MeshType.FileMesh; m.MeshId = meshId; m.TextureId = tex or ""
	m.Scale = Vector3.one * (scale or 1); if vcol then m.VertexColor = vcol end; m.Parent = p
	local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = p; w.Parent = p
	p.Parent = r
	return p
end
local CAP_OFF = CFrame.new(0, 0.56, -0.05)
-- round 1940s welding goggles: two blackened steel cups with dark green filter glass, a bridge and an elastic strap,
-- pushed up and resting on the front of his cap
local function weldingGoggles(r)
	local head = r:FindFirstChild("Head")
	if not head then return end
	local STEEL_B, GLASS, STRAP = Color3.fromRGB(34, 34, 32), Color3.fromRGB(38, 72, 52), Color3.fromRGB(46, 40, 34)
	local base = CFrame.new(0, 0.74, -0.5) * CFrame.Angles(math.rad(-38), 0, 0)   -- on the sloping front of the crown
	local function g(name, size, cf, col, mat, shape) return wear(r, "Head", name, size, base * cf, col, mat, shape) end
	for _, sx in { -0.24, 0.24 } do
		g("GoggleCup", Vector3.new(0.16, 0.36, 0.36), CFrame.new(sx, 0, -0.02) * CFrame.Angles(0, math.rad(90), 0), STEEL_B, M.Metal, Enum.PartType.Cylinder)
		g("GoggleRim", Vector3.new(0.05, 0.4, 0.4), CFrame.new(sx, 0, -0.12) * CFrame.Angles(0, math.rad(90), 0), BRASS:Lerp(STEEL_B, 0.5), M.Metal, Enum.PartType.Cylinder)
		g("GoggleLens", Vector3.new(0.02, 0.27, 0.27), CFrame.new(sx, 0, -0.155) * CFrame.Angles(0, math.rad(90), 0), GLASS, M.Glass, Enum.PartType.Cylinder)
	end
	g("GoggleBridge", Vector3.new(0.14, 0.06, 0.08), CFrame.new(0, 0.02, -0.06), STEEL_B, M.Metal)
	-- the strap round the cap
	for _, sx in { -1, 1 } do
		wear(r, "Head", "GoggleStrap", Vector3.new(0.05, 0.1, 0.8), CFrame.new(sx * 0.66, 0.4, 0.22), STRAP, M.Fabric)
	end
	wear(r, "Head", "GoggleStrap", Vector3.new(1.3, 0.1, 0.05), CFrame.new(0, 0.4, 0.66), STRAP, M.Fabric)
end
-- a 1940s fibre welding helmet: a moulded shell over the face with a dark filter-glass window, hinged at the
-- temples on a headband (the HoodHinge weld's C0 turns to flip it up between runs)
local function weldingHood(r)
	local head = r:FindFirstChild("Head")
	if not head then return end
	local h = head.Size
	local FIB = Color3.fromRGB(30, 28, 26)
	local shell = Instance.new("Part"); shell.Name = "HoodShell"; shell.Size = Vector3.new(h.X + 0.14, h.Y + 0.04, 0.08)
	shell.CFrame = head.CFrame * CFrame.new(0, -0.04, -h.Z / 2 - 0.1); shell.Color = FIB; shell.Material = M.SmoothPlastic
	shell.CanCollide = false; shell.CanQuery = false; shell.CanTouch = false; shell.Massless = true
	shell.Parent = r
	local function on(name, size, off, col, mat, shape)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = shell.CFrame * off; p.Color = col; p.Material = mat or M.SmoothPlastic
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Massless = true; if shape then p.Shape = shape end
		local w = Instance.new("WeldConstraint"); w.Part0 = shell; w.Part1 = p; w.Parent = p; p.Parent = r
		return p
	end
	for _, sx in { -1, 1 } do on("HoodSide", Vector3.new(0.07, h.Y - 0.02, h.Z * 0.62), CFrame.new(sx * (h.X / 2 + 0.075), 0, h.Z * 0.31 + 0.02), FIB) end
	on("HoodChin", Vector3.new(h.X + 0.14, 0.07, h.Z * 0.5), CFrame.new(0, -(h.Y + 0.04) / 2 + 0.025, h.Z * 0.25), FIB)
	on("HoodFrame", Vector3.new(0.66, 0.3, 0.05), CFrame.new(0, 0.16, -0.06), Color3.fromRGB(60, 60, 58), M.Metal)
	on("HoodGlass", Vector3.new(0.54, 0.2, 0.02), CFrame.new(0, 0.16, -0.09), Color3.fromRGB(20, 44, 30), M.Glass).Reflectance = 0.25
	for _, sx in { -1, 1 } do
		wear(r, "Head", "HoodBand", Vector3.new(0.03, 0.12, h.Z + 0.04), CFrame.new(sx * (h.X / 2 + 0.015), 0.18, 0.02), FIB)
		wear(r, "Head", "HoodKnob", Vector3.new(0.08, 0.2, 0.2), CFrame.new(sx * (h.X / 2 + 0.155), 0.12, -0.05), Color3.fromRGB(50, 50, 48), M.Metal, Enum.PartType.Cylinder)
	end
	wear(r, "Head", "HoodBand", Vector3.new(h.X + 0.06, 0.12, 0.03), CFrame.new(0, 0.18, h.Z / 2 + 0.015), FIB)
	wear(r, "Head", "HoodCrown", Vector3.new(0.12, 0.04, h.Z + 0.04), CFrame.new(0, h.Y / 2 + 0.02, 0.02), FIB)
	local pivot = CFrame.new(0, 0.12, -0.05)
	local wd = Instance.new("Weld"); wd.Name = "HoodHinge"; wd.Part0 = head; wd.Part1 = shell
	wd.C0 = pivot; wd.C1 = shell.CFrame:ToObjectSpace(head.CFrame * pivot); wd.Parent = shell
end
local function dress(r, who, skin)
	local ut, lt = sz(r, "UpperTorso"), sz(r, "LowerTorso")
	local FZ = -ut.Z / 2 - 0.03            -- just in front of the chest
	local bc = r:FindFirstChildOfClass("BodyColors"); if bc then bc:Destroy() end
	colour(r, { "LeftHand", "RightHand", "Head" }, skin, M.SmoothPlastic)
	capOff(r)
	local oldRag = r:FindFirstChild("Rag"); if oldRag and who == "Mechanic2" then oldRag:Destroy() end
	-- (the people added by WorkshopExtras bring their own outfits)
	local xd = W.Dressers and W.Dressers[(who:gsub("%d+$", ""))]
	if xd then xd(r, skin); return end
	if who == "Mechanic1" then
		local SHIRT, DENIM = Color3.fromRGB(92, 102, 114), Color3.fromRGB(46, 62, 92)
		colour(r, { "UpperTorso" }, SHIRT, CLOTH); colour(r, ARMS_U, SHIRT, CLOTH)
		colour(r, { "LowerTorso" }, DENIM, CLOTH); colour(r, LEGS, DENIM, CLOTH)
		rolled(r, SHIRT, skin)
		-- the bib, its pocket and brass buttons, the braces over the shoulders crossing at the back
		wear(r, "UpperTorso", "Bib", Vector3.new(1.3, 0.95, 0.06), CFrame.new(0, -0.27, FZ), DENIM, CLOTH)
		wear(r, "UpperTorso", "BibPocket", Vector3.new(0.6, 0.4, 0.05), CFrame.new(0.1, -0.2, FZ - 0.056), DENIM:Lerp(Color3.new(0, 0, 0), 0.18), CLOTH)
		for _, sx in { -0.5, 0.5 } do
			wear(r, "UpperTorso", "Brace", Vector3.new(0.2, 0.62, 0.05), CFrame.new(sx, 0.5, FZ), DENIM, CLOTH)
			wear(r, "UpperTorso", "BraceTop", Vector3.new(0.2, 0.05, ut.Z + 0.1), CFrame.new(sx, ut.Y / 2 + 0.02, 0), DENIM, CLOTH)
			wear(r, "UpperTorso", "BraceButton", Vector3.new(0.14, 0.14, 0.05), CFrame.new(sx, 0.22, FZ - 0.05) * CFrame.Angles(0, math.rad(90), 0), BRASS, M.Metal, Enum.PartType.Cylinder)
			wear(r, "UpperTorso", "BraceBack", Vector3.new(0.2, 1.3, 0.05), CFrame.new(0, 0.05, ut.Z / 2 + (sx > 0 and 0.03 or 0.08)) * CFrame.Angles(0, 0, math.rad(sx > 0 and 28 or -28)), DENIM, CLOTH)
		end
		local ll = sz(r, "LeftUpperLeg")
		wear(r, "LeftUpperLeg", "HipPocket", Vector3.new(0.5, 0.4, 0.05), CFrame.new(0, ll.Y / 2 - 0.3, ll.Z / 2 + 0.03), DENIM:Lerp(Color3.new(0, 0, 0), 0.18), CLOTH)
		-- blue-grey tweed flat cap
		hat(r, "FlatCap", NEWSBOY, TWEED, 1.03, CAP_OFF)
		boots(r)
	elseif who == "Mechanic2" then
		local SUIT = Color3.fromRGB(98, 94, 64)
		colour(r, { "UpperTorso", "LowerTorso" }, SUIT, CLOTH); colour(r, ARMS_U, SUIT, CLOTH); colour(r, ARMS_L, SUIT, CLOTH); colour(r, LEGS, SUIT, CLOTH)
		-- the leather apron: bib, neck strap, ties, and a split skirt -- one panel on each thigh so his legs never pass through it
		wear(r, "UpperTorso", "Apron", Vector3.new(1.4, 1.3, 0.07), CFrame.new(0, 0, FZ - 0.01), LEATHER, M.Leather)
		wear(r, "UpperTorso", "ApronStrap", Vector3.new(0.14, 0.05, ut.Z + 0.1), CFrame.new(0.45, ut.Y / 2 + 0.02, 0) * CFrame.Angles(0, 0, math.rad(-12)), LEATHER, M.Leather)
		wear(r, "UpperTorso", "ApronStrap", Vector3.new(0.14, 0.05, ut.Z + 0.1), CFrame.new(-0.45, ut.Y / 2 + 0.02, 0) * CFrame.Angles(0, 0, math.rad(12)), LEATHER, M.Leather)
		wear(r, "LowerTorso", "ApronWaist", Vector3.new(1.5, 0.26, 0.07), CFrame.new(0, -0.04, -lt.Z / 2 - 0.08), LEATHER, M.Leather)
		for _, leg in { "LeftUpperLeg", "RightUpperLeg" } do
			local s = sz(r, leg)
			wear(r, leg, "ApronLeg", Vector3.new(s.X + 0.04, s.Y * 0.7, 0.07), CFrame.new(0, -s.Y * 0.05, -s.Z / 2 - 0.08), LEATHER, M.Leather)
		end
		wear(r, "LowerTorso", "ApronTie", Vector3.new(lt.X + 0.08, 0.12, lt.Z + 0.08), CFrame.new(0, 0.12, 0), LEATHER:Lerp(Color3.new(0, 0, 0), 0.2), M.Leather)
		-- gauntlets
		colour(r, { "LeftHand", "RightHand" }, Color3.fromRGB(104, 80, 54), M.Leather)
		for _, a in ARMS_L do
			local s = sz(r, a)
			wear(r, a, "GauntletCuff", Vector3.new(s.X + 0.08, 0.5, s.Z + 0.08), CFrame.new(0, -s.Y / 2 + 0.25, 0), Color3.fromRGB(104, 80, 54), M.Leather)
		end
		-- a brown flat cap with his welding goggles pushed up on it
		hat(r, "FlatCap", NEWSBOY, TWEED, 1.03, CAP_OFF, Vector3.new(0.85, 0.6, 0.4))
		weldingGoggles(r)
		boots(r, Color3.fromRGB(44, 34, 26))
	elseif who == "Mechanic3" then
		local NAVY = Color3.fromRGB(30, 38, 56)
		colour(r, { "UpperTorso", "LowerTorso" }, NAVY, CLOTH); colour(r, ARMS_U, NAVY, CLOTH); colour(r, LEGS, NAVY, CLOTH)
		rolled(r, NAVY, skin)
		-- collar, chest pocket with its flap, button placket
		wear(r, "UpperTorso", "Collar", Vector3.new(1.1, 0.16, ut.Z + 0.14), CFrame.new(0, ut.Y / 2 - 0.06, 0), NAVY:Lerp(Color3.new(0, 0, 0), 0.25), CLOTH)
		wear(r, "UpperTorso", "ChestPocket", Vector3.new(0.5, 0.48, 0.05), CFrame.new(-0.45, 0.2, FZ), NAVY:Lerp(Color3.new(0, 0, 0), 0.15), CLOTH)
		wear(r, "UpperTorso", "PocketFlap", Vector3.new(0.54, 0.14, 0.07), CFrame.new(-0.45, 0.42, FZ - 0.02), NAVY:Lerp(Color3.new(0, 0, 0), 0.3), CLOTH)
		wear(r, "UpperTorso", "Pencil", Vector3.new(0.05, 0.36, 0.05), CFrame.new(-0.32, 0.52, FZ - 0.06), Color3.fromRGB(200, 170, 60), M.Wood)
		wear(r, "UpperTorso", "Placket", Vector3.new(0.12, ut.Y - 0.4, 0.05), CFrame.new(0.1, -0.05, FZ), NAVY:Lerp(Color3.new(0, 0, 0), 0.3), CLOTH)
		-- red neckerchief
		wear(r, "UpperTorso", "Neckerchief", Vector3.new(0.44, 0.36, 0.08), CFrame.new(0, ut.Y / 2 - 0.22, FZ - 0.07) * CFrame.Angles(0, 0, math.rad(45)), Color3.fromRGB(160, 40, 34), CLOTH)
		-- belt, buckle, and a tool pouch at the back of the left hip (clear of the swinging arm)
		wear(r, "LowerTorso", "Belt", Vector3.new(lt.X + 0.08, 0.18, lt.Z + 0.08), CFrame.new(0, 0.03, 0), LEATHER, M.Leather)
		wear(r, "LowerTorso", "Buckle", Vector3.new(0.26, 0.18, 0.06), CFrame.new(0, 0.03, -lt.Z / 2 - 0.06), BRASS, M.Metal)
		wear(r, "LowerTorso", "ToolPouch", Vector3.new(0.5, 0.55, 0.18), CFrame.new(-0.52, -0.16, lt.Z / 2 + 0.13), LEATHER, M.Leather)
		wear(r, "LowerTorso", "PouchFlap", Vector3.new(0.54, 0.12, 0.22), CFrame.new(-0.52, 0.12, lt.Z / 2 + 0.13), LEATHER:Lerp(Color3.new(0, 0, 0), 0.25), M.Leather)
		wear(r, "LowerTorso", "PouchSpanner", Vector3.new(0.1, 0.4, 0.06), CFrame.new(-0.66, 0.3, lt.Z / 2 + 0.13), Color3.fromRGB(120, 122, 124), M.Metal)
		-- a knitted watch cap, and a moustache
		local h = sz(r, "Head")
		-- (the mesh is modelled facing +Z: turned round so the fringe is at the back, and sat up off his brow)
		hat(r, "WatchCap", WATCHCAP, WATCHTEX, 1, CFrame.new(0, 0.58, 0.02) * CFrame.Angles(0, math.pi, 0))
		wear(r, "Head", "Moustache", Vector3.new(0.5, 0.1, 0.05), CFrame.new(0, -0.17, -h.Z / 2 - 0.02), Color3.fromRGB(70, 50, 36), CLOTH)
		boots(r)
	elseif who == "Fitter" then
		-- the running-gear fitter: collarless shirt, sleeves rolled, a dark waistcoat, corduroy trousers, a brown cap
		local SHIRT, WAIST, CORD = Color3.fromRGB(196, 186, 164), Color3.fromRGB(54, 50, 46), Color3.fromRGB(96, 74, 52)
		colour(r, { "UpperTorso" }, SHIRT, CLOTH); colour(r, ARMS_U, SHIRT, CLOTH)
		colour(r, { "LowerTorso" }, CORD, M.Fabric); colour(r, LEGS, CORD, M.Fabric)
		rolled(r, SHIRT, skin)
		for _, sx in { -0.5, 0.5 } do wear(r, "UpperTorso", "Waistcoat", Vector3.new(0.86, ut.Y - 0.25, 0.06), CFrame.new(sx * 1.08, -0.1, FZ), WAIST, CLOTH) end
		wear(r, "UpperTorso", "WaistcoatBack", Vector3.new(ut.X - 0.02, ut.Y - 0.25, 0.06), CFrame.new(0, -0.1, ut.Z / 2 + 0.03), WAIST, CLOTH)
		for i = 0, 3 do wear(r, "UpperTorso", "WaistcoatButton", Vector3.new(0.1, 0.1, 0.04), CFrame.new(0.1, 0.4 - i * 0.3, FZ - 0.045), Color3.fromRGB(30, 26, 22), M.SmoothPlastic) end
		wear(r, "UpperTorso", "WatchChain", Vector3.new(0.5, 0.04, 0.03), CFrame.new(-0.3, -0.3, FZ - 0.045) * CFrame.Angles(0, 0, math.rad(-12)), BRASS, M.Metal)
		hat(r, "FlatCap", NEWSBOY, TWEED, 1.03, CAP_OFF, Vector3.new(0.75, 0.58, 0.42))
		boots(r)
	elseif who == "Painter" then
		-- the sprayer: white overalls freckled with paint, a cloth cap, a rubber respirator with its filter, rubber gloves
		local WH = Color3.fromRGB(214, 212, 204)
		colour(r, { "UpperTorso", "LowerTorso" }, WH, CLOTH); colour(r, ARMS_U, WH, CLOTH); colour(r, ARMS_L, WH, CLOTH); colour(r, LEGS, WH, CLOTH)
		colour(r, { "LeftHand", "RightHand" }, Color3.fromRGB(40, 40, 38), M.Rubber)
		wear(r, "UpperTorso", "Collar", Vector3.new(1.1, 0.16, ut.Z + 0.14), CFrame.new(0, ut.Y / 2 - 0.06, 0), WH:Lerp(Color3.new(0, 0, 0), 0.12), CLOTH)
		local rng = Random.new(7)
		for i = 1, 14 do
			local limb = ({ "UpperTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" })[rng:NextInteger(1, 5)]
			local ls = sz(r, limb)
			wear(r, limb, "Speck", Vector3.new(0.09, 0.09, 0.02), CFrame.new(rng:NextNumber(-0.4, 0.4) * ls.X, rng:NextNumber(-0.4, 0.4) * ls.Y, -ls.Z / 2 - 0.012),
				(i % 3 == 0) and Color3.fromRGB(78, 92, 58) or Color3.fromRGB(236, 236, 230), M.SmoothPlastic)
		end
		local cap = hat(r, "ClothCap", NEWSBOY, "", 1.03, CAP_OFF)
		if cap then cap.Color = Color3.fromRGB(222, 220, 212) end
		local h = sz(r, "Head")
		wear(r, "Head", "Respirator", Vector3.new(0.6, 0.34, 0.12), CFrame.new(0, -0.27, -h.Z / 2 - 0.05), Color3.fromRGB(50, 50, 48), M.Rubber)
		wear(r, "Head", "RespFilter", Vector3.new(0.16, 0.3, 0.3), CFrame.new(0, -0.28, -h.Z / 2 - 0.18) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(70, 72, 66), M.Metal, Enum.PartType.Cylinder)
		for _, sx in { -1, 1 } do wear(r, "Head", "RespStrap", Vector3.new(0.03, 0.08, h.Z * 0.7), CFrame.new(sx * (h.X / 2 + 0.015), -0.2, -0.1), Color3.fromRGB(40, 40, 38), M.Rubber) end
		boots(r, Color3.fromRGB(40, 38, 36))
	elseif who == "TestDriver" then
		-- the works test driver: dark blue tank overalls and the padded tank helmet (the shlemofon: ridged crown, ear flaps)
		local NAVY = Color3.fromRGB(34, 40, 58)
		colour(r, { "UpperTorso", "LowerTorso" }, NAVY, CLOTH); colour(r, ARMS_U, NAVY, CLOTH); colour(r, ARMS_L, NAVY, CLOTH); colour(r, LEGS, NAVY, CLOTH)
		colour(r, { "LeftHand", "RightHand" }, Color3.fromRGB(60, 44, 32), M.Leather)
		wear(r, "UpperTorso", "Collar", Vector3.new(1.1, 0.16, ut.Z + 0.14), CFrame.new(0, ut.Y / 2 - 0.06, 0), NAVY:Lerp(Color3.new(0, 0, 0), 0.25), CLOTH)
		local h = sz(r, "Head")
		local HEL = Color3.fromRGB(30, 30, 30)
		wear(r, "Head", "HelmetShell", Vector3.new(h.X + 0.1, 0.5, h.Z + 0.1), CFrame.new(0, h.Y / 2 - 0.12, 0.02), HEL, M.Leather)
		for _, sx in { -0.32, 0, 0.32 } do wear(r, "Head", "HelmetRidge", Vector3.new(0.16, 0.16, h.Z + 0.12), CFrame.new(sx, h.Y / 2 + 0.17, 0.02), HEL:Lerp(Color3.new(1, 1, 1), 0.06), M.Leather) end
		for _, sx in { -1, 1 } do
			wear(r, "Head", "HelmetFlap", Vector3.new(0.1, 0.6, 0.62), CFrame.new(sx * (h.X / 2 + 0.05), -0.05, 0.08), HEL, M.Leather)
			wear(r, "Head", "HelmetEarpiece", Vector3.new(0.06, 0.3, 0.3), CFrame.new(sx * (h.X / 2 + 0.12), -0.05, 0.08), Color3.fromRGB(70, 70, 68), M.Metal, Enum.PartType.Cylinder)
		end
		wear(r, "Head", "HelmetBrow", Vector3.new(h.X + 0.12, 0.14, 0.1), CFrame.new(0, h.Y / 2 - 0.3, -h.Z / 2 - 0.06), HEL, M.Leather)
		boots(r)
	elseif who == "Slinger" then
		-- the crane slinger: grey cotton boiler suit, sleeves rolled, leather gloves and belt, a dark flat cap
		local SUIT = Color3.fromRGB(86, 90, 96)
		colour(r, { "UpperTorso", "LowerTorso" }, SUIT, CLOTH); colour(r, ARMS_U, SUIT, CLOTH); colour(r, LEGS, SUIT, CLOTH)
		rolled(r, SUIT, skin)
		wear(r, "UpperTorso", "Collar", Vector3.new(1.1, 0.16, ut.Z + 0.14), CFrame.new(0, ut.Y / 2 - 0.06, 0), SUIT:Lerp(Color3.new(0, 0, 0), 0.25), CLOTH)
		wear(r, "UpperTorso", "Placket", Vector3.new(0.12, ut.Y - 0.4, 0.05), CFrame.new(0.1, -0.05, FZ), SUIT:Lerp(Color3.new(0, 0, 0), 0.3), CLOTH)
		wear(r, "LowerTorso", "Belt", Vector3.new(lt.X + 0.08, 0.18, lt.Z + 0.08), CFrame.new(0, 0.03, 0), LEATHER, M.Leather)
		colour(r, { "LeftHand", "RightHand" }, Color3.fromRGB(120, 92, 60), M.Leather)
		hat(r, "FlatCap", NEWSBOY, TWEED, 1.03, CAP_OFF, Vector3.new(0.5, 0.5, 0.52))
		boots(r)
	elseif who:match("^Welder") then
		-- an arc welder: leather jacket, leather apron, gauntlets, dark wool trousers, the helmet
		local JACKET, TROUSER = Color3.fromRGB(74, 54, 38), Color3.fromRGB(56, 56, 58)
		colour(r, { "UpperTorso" }, JACKET, M.Leather); colour(r, ARMS_U, JACKET, M.Leather); colour(r, ARMS_L, JACKET, M.Leather)
		colour(r, { "LowerTorso" }, TROUSER, CLOTH); colour(r, LEGS, TROUSER, CLOTH)
		wear(r, "UpperTorso", "JacketCollar", Vector3.new(1.1, 0.18, ut.Z + 0.12), CFrame.new(0, ut.Y / 2 - 0.07, 0), JACKET:Lerp(Color3.new(0, 0, 0), 0.25), M.Leather)
		wear(r, "UpperTorso", "JacketFlap", Vector3.new(0.08, ut.Y - 0.3, 0.05), CFrame.new(0.02, -0.05, FZ), JACKET:Lerp(Color3.new(0, 0, 0), 0.2), M.Leather)
		for i = 0, 3 do wear(r, "UpperTorso", "Stud", Vector3.new(0.1, 0.1, 0.04), CFrame.new(0.02, 0.5 - i * 0.38, FZ - 0.045), BRASS, M.Metal) end
		wear(r, "LowerTorso", "ApronWaist", Vector3.new(1.5, 0.26, 0.07), CFrame.new(0, -0.04, -lt.Z / 2 - 0.08), LEATHER, M.Leather)
		for _, leg in { "LeftUpperLeg", "RightUpperLeg" } do
			local s = sz(r, leg)
			wear(r, leg, "ApronLeg", Vector3.new(s.X + 0.04, s.Y * 0.7, 0.07), CFrame.new(0, -s.Y * 0.05, -s.Z / 2 - 0.08), LEATHER, M.Leather)
		end
		local GL = Color3.fromRGB(140, 110, 74)
		colour(r, { "LeftHand", "RightHand" }, GL, M.Leather)
		for _, a in ARMS_L do
			local s = sz(r, a)
			wear(r, a, "GauntletCuff", Vector3.new(s.X + 0.08, 0.5, s.Z + 0.08), CFrame.new(0, -s.Y / 2 + 0.25, 0), GL, M.Leather)
		end
		-- a black knitted cap under the helmet (keeps sparks out of his hair)
		hat(r, "WatchCap", WATCHCAP, WATCHTEX, 1, CFrame.new(0, 0.58, 0.02) * CFrame.Angles(0, math.pi, 0))
		weldingHood(r)
		boots(r)
	else
		-- the driver
		local SHIRT, TROUSER = Color3.fromRGB(128, 116, 84), Color3.fromRGB(64, 68, 50)
		colour(r, { "UpperTorso" }, SHIRT, CLOTH); colour(r, ARMS_U, SHIRT, CLOTH); colour(r, ARMS_L, SHIRT, CLOTH)
		colour(r, { "LowerTorso" }, TROUSER, CLOTH); colour(r, LEGS, TROUSER, CLOTH)
		-- leather jerkin, front and back, with its buttons
		for _, sx in { -0.5, 0.5 } do wear(r, "UpperTorso", "Jerkin", Vector3.new(0.86, ut.Y - 0.3, 0.07), CFrame.new(sx * 1.08, 0.05, FZ), Color3.fromRGB(88, 60, 38), M.Leather) end
		wear(r, "UpperTorso", "JerkinBack", Vector3.new(ut.X - 0.02, ut.Y - 0.3, 0.07), CFrame.new(0, 0.05, ut.Z / 2 + 0.03), Color3.fromRGB(88, 60, 38), M.Leather)
		for i = 0, 3 do wear(r, "UpperTorso", "JerkinButton", Vector3.new(0.12, 0.12, 0.05), CFrame.new(0.12, 0.45 - i * 0.36, FZ - 0.05), Color3.fromRGB(40, 30, 22), M.SmoothPlastic) end
		-- wool scarf, tweed cap, driving gloves
		wear(r, "UpperTorso", "Scarf", Vector3.new(1.2, 0.26, ut.Z + 0.18), CFrame.new(0, ut.Y / 2 - 0.08, 0), Color3.fromRGB(70, 96, 70), M.Fabric)
		wear(r, "UpperTorso", "ScarfEnd", Vector3.new(0.28, 0.6, 0.07), CFrame.new(-0.3, ut.Y / 2 - 0.45, FZ - 0.08), Color3.fromRGB(70, 96, 70), M.Fabric)
		-- a check tweed flat cap
		hat(r, "FlatCap", NEWSBOY, PLAID, 1.03, CAP_OFF)
		colour(r, { "LeftHand", "RightHand" }, Color3.fromRGB(60, 44, 32), M.Leather)
		boots(r)
	end
end
local function mechanic(parent, name, k)
	local src = SQ:FindFirstChild("ParadeRig")
	if not src then return nil end
	local r = src:Clone(); r.Name = name
	local skin, suit = SKIN[(k - 1) % #SKIN + 1], OVERALL[(k - 1) % #OVERALL + 1]
	local bc = r:FindFirstChildOfClass("BodyColors")
	if bc then
		bc.HeadColor3 = skin
		bc.TorsoColor3, bc.LeftArmColor3, bc.RightArmColor3, bc.LeftLegColor3, bc.RightLegColor3 = suit, suit, suit, suit, suit
	end
	for _, p in r:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.Anchored = p.Name == "HumanoidRootPart"; p.Massless = true
			if p.Name:find("Hand") then p.Color = skin end
			if p.Name:find("Foot") then p.Color = Color3.fromRGB(46, 36, 28) end
		end
	end
	-- cloth cap + a rag in the back pocket
	local head = r:FindFirstChild("Head")
	if head then
		local top = head.Size.Y / 2
		local cap = mk(r, "Cap", Vector3.new(0.22, head.Size.X * 1.06, head.Size.X * 1.06), head.CFrame * CFrame.new(0, top - 0.02, 0.02) * CFrame.Angles(0, 0, math.rad(90)), suit:Lerp(Color3.new(0, 0, 0), 0.25), M.Fabric, CYL)
		local brim = mk(r, "Brim", Vector3.new(head.Size.X * 0.8, 0.06, 0.38), head.CFrame * CFrame.new(0, top - 0.1, -head.Size.Z / 2 - 0.12) * CFrame.Angles(math.rad(-10), 0, 0), suit:Lerp(Color3.new(0, 0, 0), 0.3), M.Fabric)
		for _, c in { cap, brim } do
			c.Anchored = false; c.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = c; w.Parent = c
		end
	end
	-- the rag hangs from the back pocket on the right thigh, so it swings with the leg instead of the leg passing through it
	local lt = r:FindFirstChild("RightUpperLeg")
	if lt then
		local rag = mk(r, "Rag", Vector3.new(0.3, 0.4, 0.05), lt.CFrame * CFrame.new(0.1, lt.Size.Y / 2 - 0.36, lt.Size.Z / 2 + 0.04), Color3.fromRGB(170, 60, 50), M.Fabric)
		rag.Anchored = false; rag.Massless = true
		local w = Instance.new("WeldConstraint"); w.Part0 = lt; w.Part1 = rag; w.Parent = rag
	end
	local hum = r:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		if not hum:FindFirstChildOfClass("Animator") then Instance.new("Animator").Parent = hum end
	end
	r.Parent = parent
	-- how high the root sits above the soles
	local hrp = r.HumanoidRootPart
	local lo = math.huge
	for _, n in { "LeftFoot", "RightFoot" } do
		local f = r:FindFirstChild(n)
		if f then lo = math.min(lo, f.Position.Y - f.Size.Y / 2) end
	end
	r:SetAttribute("RootH", lo < math.huge and (hrp.Position.Y - lo) or 3)
	pcall(dress, r, name, skin)
	return r
end
local function tracks(r)
	local hum = r:FindFirstChildOfClass("Humanoid")
	local an = hum and hum:FindFirstChildOfClass("Animator")
	if not an then return {} end
	local t = {}
	for k, id in ANIM do
		local a = Instance.new("Animation"); a.AnimationId = id
		local ok, tr = pcall(function() return an:LoadAnimation(a) end)
		if ok and tr then tr.Looped = true; t[k] = tr end
	end
	return t
end

-- ---------------- work animations ----------------
-- Each man's job is animated by hand, joint by joint (R15 Motor6D.Transform, written every frame): kneeling
-- at a jig ratcheting a spanner, grinding a weld seam, hammering a chisel, tuning the radio and tapping along,
-- driving the fork truck (steering with the curve, looking back over his shoulder in reverse, working the
-- lift lever). Walking still uses the standard walk; the work poses blend in and out of it.
local function A(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end
local JN = { Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	LeftShoulder = "LeftUpperArm", LeftElbow = "LeftLowerArm", LeftWrist = "LeftHand",
	RightShoulder = "RightUpperArm", RightElbow = "RightLowerArm", RightWrist = "RightHand",
	LeftHip = "LeftUpperLeg", LeftKnee = "LeftLowerLeg", LeftAnkle = "LeftFoot",
	RightHip = "RightUpperLeg", RightKnee = "RightLowerLeg", RightAnkle = "RightFoot" }
local function rigOf(r)
	local js = {}
	for j, p in JN do
		local part = r:FindFirstChild(p)
		local m = part and part:FindFirstChild(j)
		-- (Motor6D rigs, and the newer AnimationConstraint rigs: both take a Transform)
		if m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint")) then js[j] = m end
	end
	-- the leg lengths (hip -> knee -> ankle), for keeping the feet on the floor in a crouch
	local function jp(m)
		if m:IsA("Motor6D") then return m.Part1.CFrame * m.C1.Position end
		return m.Attachment1 and m.Attachment1.WorldPosition or Vector3.zero
	end
	local L1 = (js.RightHip and js.RightKnee) and (jp(js.RightHip) - jp(js.RightKnee)).Magnitude or 1.1
	local L2 = (js.RightKnee and js.RightAnkle) and (jp(js.RightKnee) - jp(js.RightAnkle)).Magnitude or 1.1
	return { js = js, L1 = L1, L2 = L2, w = 0, target = 0 }
end
local function wave(t, f, ph) return math.sin(t * f + (ph or 0)) end
local function smooth01(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
-- both legs bent by hip h / knee k (degrees): the pelvis drops and moves back so the feet stay put, flat
local function crouch(R, p, h, k, side)
	local hr, kr = math.rad(h), math.rad(h + k)
	local drop = (R.L1 + R.L2) - (R.L1 * math.cos(hr) + R.L2 * math.cos(kr))
	local fwd = R.L1 * math.sin(hr) + R.L2 * math.sin(kr)
	p.Root = CFrame.new(side or 0, -drop, fwd * 0.85)
	p.LeftHip, p.RightHip = A(h), A(h)
	p.LeftKnee, p.RightKnee = A(k), A(k)
	p.LeftAnkle, p.RightAnkle = A(-(h + k)), A(-(h + k))
end
-- down on the right knee, left foot planted in front
local function kneel(R, p)
	local drop = (R.L1 + R.L2) * 0.5 + 0.05
	p.Root = CFrame.new(0, -drop, 0.15)
	p.LeftHip, p.LeftKnee, p.LeftAnkle = A(95), A(-92), A(-3)
	p.RightHip, p.RightKnee, p.RightAnkle = A(-8), A(-88), A(40)
end
local POSE = {}
-- the light-line fitter: on one knee at the jig, ratcheting a spanner on a road-wheel nut, the other hand
-- braced on the hull; every so often he sits back and checks it
function POSE.Wrench(R, t)
	local p = {}
	kneel(R, p)
	local cyc = t % 9
	if cyc < 7 then
		local ph = (t % 1.1) / 1.1
		local s = ph < 0.35 and smooth01(ph / 0.35) or 1 - smooth01((ph - 0.35) / 0.65)
		p.Waist = A(-20 + 2 * wave(t, 0.7), 6 * wave(t, 0.3), 0) * A(0, 0, -3 * s)
		p.Neck = A(-14, -6, 0)
		p.RightShoulder = A(52 + 12 * s, 0, 10)
		p.RightElbow = A(48 - 28 * s)
		p.RightWrist = A(0, 0, -25 + 45 * s)
		p.LeftShoulder = A(72, 0, -14)
		p.LeftElbow = A(22)
		p.LeftWrist = A(-25)
	else
		-- sits back, looks it over, wipes his hands
		local u = (cyc - 7) / 2
		p.Waist = A(-4, 0, 0)
		p.Neck = A(-6, 14 * wave(t, 2.2), 0)
		local rub = wave(t, 14) * 6
		p.RightShoulder = A(34 + rub, 0, 8)
		p.RightElbow = A(70)
		p.LeftShoulder = A(34 - rub, 0, -8)
		p.LeftElbow = A(70)
		p.RightWrist = A(0, 0, -20)
		p.LeftWrist = A(0, 0, 20)
		p.Root = p.Root * CFrame.new(0, 0.05 * math.sin(u * math.pi), 0.1 * math.sin(u * math.pi))
	end
	return p
end
-- the KV-1 fitter: legs braced, leaning in, both hands on the grinder sweeping it along the seam; it bucks
-- in his hands while it cuts; between passes he lifts it off and looks at the weld
function POSE.Grind(R, t, on)
	local p = {}
	crouch(R, p, 26, -46)
	p.LeftHip = p.LeftHip * A(0, 0, -6); p.RightHip = p.RightHip * A(0, 0, 6)
	if on then
		local j = function() return (math.random() - 0.5) * 2.4 end
		local sweep = 12 * wave(t, 0.9)
		p.Waist = A(-30 + j() * 0.3, sweep, 0)
		p.Neck = A(-18, -sweep * 0.5, 0)
		p.RightShoulder = A(68 + j(), j(), 6)
		p.RightElbow = A(58 + j())
		p.LeftShoulder = A(76 + j(), j(), -22)
		p.LeftElbow = A(62 + j())
		p.RightWrist = A(j(), 0, -10)
	else
		p.Waist = A(-14, 6 * wave(t, 0.8), 0)
		p.Neck = A(-10, 10 * wave(t, 1.3), 0)
		p.RightShoulder = A(40, 0, 10)
		p.RightElbow = A(85)
		p.LeftShoulder = A(30, 0, -10)
		p.LeftElbow = A(40)
	end
	return p
end
-- the man at the stripped hull: cold chisel held on the seam in his left hand, hammer swung down onto it -
-- a slow lift, a quick blow - four blows, then a look
function POSE.Hammer(R, t)
	local p = {}
	crouch(R, p, 18, -30)
	p.Waist = A(-18, -8, 0)
	p.Neck = A(-16, -6, 0)
	p.LeftShoulder = A(66, 0, -16)
	p.LeftElbow = A(36)
	p.LeftWrist = A(-10)
	local cyc = t % 5.2
	if cyc < 3.6 then
		local ph = (cyc % 0.9) / 0.9
		local up = ph < 0.72 and smooth01(ph / 0.72) or 1 - ((ph - 0.72) / 0.28) ^ 2
		p.RightShoulder = A(55 + 75 * up, 0, 12)
		p.RightElbow = A(20 + 70 * up)
		p.RightWrist = A(-20 + 40 * up)
		p.Waist = p.Waist * A(3 * up, 0, 0)
	else
		p.RightShoulder = A(40, 0, 14)
		p.RightElbow = A(50)
		p.Neck = A(-22, 12 * wave(t, 1.7), 0)
	end
	return p
end
-- at the radio: leaning on the bench on one hand, tuning the dial, then nodding and tapping a foot to the band
function POSE.Radio(R, t)
	local p = {}
	p.Waist = A(-24, 4, 0)
	p.LeftShoulder = A(58, 0, -6)
	p.LeftElbow = A(8)
	p.LeftWrist = A(-30)
	p.LeftHip, p.LeftKnee = A(4), A(-6)
	p.RightHip, p.RightKnee = A(-2), A(-14)
	if t % 10 < 3.5 then
		p.RightShoulder = A(62, 0, -8)
		p.RightElbow = A(42)
		p.RightWrist = A(0, 0, 40 * wave(t, 1.6))
		p.Neck = A(-16, 4, 0)
	else
		local beat = math.abs(math.sin(t * 2.7))
		p.Neck = A(-6 + 7 * beat, 3 * wave(t, 1.35), 0)
		p.RightShoulder = A(8, 0, 6)
		p.RightElbow = A(14 + 6 * beat)
		p.RightAnkle = A(14 * math.max(0, math.sin(t * 5.4)))
		p.Waist = p.Waist * A(0, 0, 2 * wave(t, 2.7))
	end
	return p
end
-- standing back from a job: hand to the chin, weight on one leg, looking it over
function POSE.Inspect(R, t)
	local p = {}
	local sway = wave(t, 0.6)
	p.Root = CFrame.new(0.08 * sway, 0, 0) * A(0, 0, 2 * sway)
	p.LeftHip, p.RightHip = A(0, 0, -2 * sway), A(0, 0, -2 * sway)
	p.Waist = A(-4, 6 * wave(t, 0.4), -2 * sway)
	p.Neck = A(-8 + 4 * wave(t, 0.9), 18 * wave(t, 0.5), 0)
	p.RightShoulder = A(58, 0, -24)
	p.RightElbow = A(118)
	p.RightWrist = A(-20)
	p.LeftShoulder = A(28, 0, 22)
	p.LeftElbow = A(88)
	return p
end
-- the fork-truck driver: seated, hands on the wheel turning it with the curve; in reverse he twists round
-- and looks back over his right shoulder; the right hand goes to the lift lever while the forks move
function POSE.Drive(R, t, d)
	local p = {}
	p.Root = CFrame.new(0, -0.15, 0)
	p.LeftHip, p.RightHip = A(88, 0, -4), A(88, 0, 4)
	p.LeftKnee, p.RightKnee = A(-82), A(-82)
	p.LeftAnkle, p.RightAnkle = A(-6), A(-6)
	local steer = math.clamp(d.Steer or 0, -1, 1)
	p.Waist = A(-4, steer * 6, 0)
	p.Neck = A(-6, steer * 14 + 10 * wave(t, 0.35), 0)
	p.LeftShoulder = A(56 + 10 * steer, 0, -10 - 14 * steer)
	p.LeftElbow = A(38)
	p.RightShoulder = A(56 - 10 * steer, 0, 10 - 14 * steer)
	p.RightElbow = A(38)
	if d.Rev then
		p.Waist = A(-2, 32, 0)
		p.Neck = A(-4, 52, 0)
		-- (right arm hooked back over the seat back as he twists round)
		p.RightShoulder = A(-28, 0, 24)
		p.RightElbow = A(55)
	end
	if d.Lever then
		p.RightShoulder = A(34 + 6 * wave(t, 3), 0, 26)
		p.RightElbow = A(28)
		p.Neck = A(-10, -18, 0)
	end
	return p
end
-- write a worker's pose, blended over whatever the walk animation is doing
local function applyPose(R, p)
	for j, m in R.js do
		local want = p[j] or CFrame.identity
		if R.w >= 0.999 then m.Transform = want else m.Transform = m.Transform:Lerp(want, R.w) end
	end
end

-- ---- the Blender clips (WorkshopAnims): walk, idle and the jobs, keyframed in Blender and baked ----
-- sampled with Catmull-Rom between the baked samples (loops seamlessly), crossfaded from one clip to the next
local ANIMS = require(SQ:WaitForChild("WorkshopAnims"))
local CLIPC = {}
local function compiled(name)
	local c = CLIPC[name]
	if c then return c end
	local src = ANIMS[name]
	if not src then return nil end
	c = { n = src.n, fps = src.fps, joints = {} }
	for j, axes in src.ch do
		c.joints[j] = { x = axes.x or 0, y = axes.y or 0, z = axes.z or 0 }
	end
	CLIPC[name] = c
	return c
end
local function catmull(arr, i, u, n)
	if type(arr) == "number" then return arr end
	local p0, p1, p2, p3 = arr[(i - 1) % n + 1], arr[i % n + 1], arr[(i + 1) % n + 1], arr[(i + 2) % n + 1]
	local u2, u3 = u * u, u * u * u
	return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u2 + (-p0 + 3 * p1 - 3 * p2 + p3) * u3)
end
local function sampleClip(name, t)
	local c = compiled(name)
	if not c then return {} end
	local x = (t * c.fps) % c.n
	local i = math.floor(x)
	local u = x - i
	local p = {}
	local rp = c.joints.RootPos
	for j, ax in c.joints do
		if j ~= "RootPos" then
			p[j] = A(catmull(ax.x, i, u, c.n), catmull(ax.y, i, u, c.n), catmull(ax.z, i, u, c.n))
		end
	end
	if rp then
		local off = CFrame.new(catmull(rp.x, i, u, c.n) / 100, catmull(rp.y, i, u, c.n) / 100, catmull(rp.z, i, u, c.n) / 100)
		p.Root = off * (p.Root or CFrame.identity)
	end
	return p
end
local function clipLength(name) local c = ANIMS[name]; return c and c.n / c.fps or 1 end
local WALK_SPEED_CLIP = ANIMS.Walk and ANIMS.Walk.speed or 2.65
-- a worker's pose this frame (its job, Blender clip or the driver's live pose)
local function poseOf(R, job, t0, arg, now)
	if job == "Drive" then return POSE.Drive(R, now - t0, arg) end
	local xp = W.Poses and W.Poses[job]
	if xp then return xp(R, now - t0, arg, now) end
	if job == "Weld" then
		-- arc welding: the steady two-handed hold, the body turning slowly to run the rod along the seam
		-- (one frame of the grinder hold, kept still: a welder holds his arc length steady, the rod tip a
		-- hair off the plate; only a slow breath in the shoulders)
		local p = sampleClip("GrindRest", 0)
		p.Waist = (p.Waist or CFrame.identity) * A(math.sin((now - t0) * 1.6) * 0.6, arg and arg.sweep or 0, 0)
		if p.RightShoulder then p.RightShoulder = p.RightShoulder * A((math.random() - 0.5) * 0.7, (math.random() - 0.5) * 0.7, 0) end
		return p
	end
	local name = job
	if job == "Grind" and not arg then name = "GrindRest" end
	local p = sampleClip(name, (now - t0) * (job == "Walk" and (R.rate or 1) or 1))
	if job == "Grind" and arg then
		-- the grinder bucks in his hands while it cuts
		local j = function() return math.rad((math.random() - 0.5) * 2.2) end
		if p.RightShoulder then p.RightShoulder = p.RightShoulder * CFrame.Angles(j(), j(), 0) end
		if p.LeftShoulder then p.LeftShoulder = p.LeftShoulder * CFrame.Angles(j(), j(), 0) end
	end
	return p
end
-- change a worker's clip: the old one fades out over FADE seconds
local FADE = 0.4
local function setJob(R, job, arg)
	if R.job == job and R.arg == arg then return end
	local now = os.clock()
	if R.job then R.prev = { job = R.job, t0 = R.t0, arg = R.arg }; R.fadeT = now end
	-- (Grind <-> GrindRest keep their own clock so the sweep doesn't jump)
	if not (R.job == job) then R.t0 = now end
	R.job, R.arg = job, arg
end
local function stepWorker(R, now)
	if not R.job then return end
	local p = poseOf(R, R.job, R.t0, R.arg, now)
	if R.prev and R.fadeT then
		local f = (now - R.fadeT) / FADE
		if f >= 1 then R.prev = nil
		else
			f = f * f * (3 - 2 * f)
			local q = poseOf(R, R.prev.job, R.prev.t0, R.prev.arg, now)
			for j in R.js do
				local a, b = q[j] or CFrame.identity, p[j] or CFrame.identity
				p[j] = a:Lerp(b, f)
			end
		end
	end
	for j, m in R.js do m.Transform = p[j] or CFrame.identity end
end

-- ---------------- the fork truck (a 1940s counterbalance truck: no overhead guard, solid tyres) ----------------
local TRUCK_S = 1.4
local function forkTruck(parent, cf)
	local m = Instance.new("Model"); m.Name = "ForkTruck"
	local BODY, DARK, RUB = Color3.fromRGB(176, 142, 58), Color3.fromRGB(44, 44, 42), Color3.fromRGB(28, 28, 28)
	-- (local frame: forks toward -Z, y = 0 at the floor)
	local function L(x, y, z, rx, ry, rz) return cf * CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0)) end
	mk(m, "Chassis", Vector3.new(2.6, 0.7, 4.2), L(0, 0.95, 0.4), BODY, M.Metal)
	mk(m, "Counterweight", Vector3.new(2.7, 1.5, 1.1), L(0, 1.35, 2.35), DARK, M.Metal)
	mk(m, "CounterRound", Vector3.new(2.7, 1.5, 1.5), L(0, 1.35, 2.9), DARK, M.Metal, CYL)
	mk(m, "Hood", Vector3.new(2.3, 0.75, 1.7), L(0, 1.65, 1.15), BODY, M.Metal)
	for i = -3, 3 do mk(m, "Louvre", Vector3.new(0.05, 0.08, 1.2), L(1.16, 1.65 + i * 0.09, 1.15), DARK, M.Metal) end
	mk(m, "Floorboard", Vector3.new(2.2, 0.12, 1.6), L(0, 1.36, -0.75), Color3.fromRGB(60, 58, 52), M.DiamondPlate)
	mk(m, "SeatBase", Vector3.new(1.1, 0.5, 0.9), L(0, 2.2, 0.55), DARK, M.Metal)
	mk(m, "Seat", Vector3.new(1.2, 0.22, 1), L(0, 2.55, 0.5), Color3.fromRGB(70, 52, 36), M.Leather)
	mk(m, "SeatBack", Vector3.new(1.2, 0.9, 0.2), L(0, 3.05, 1.02, -12), Color3.fromRGB(70, 52, 36), M.Leather)
	mk(m, "Column", Vector3.new(0.14, 1.9, 0.14), L(0, 2.25, -0.95, -30), DARK, M.Metal)
	-- the steering wheel: rim, two spokes and a spinner knob (it turns with the driver's hands)
	local hwf = L(0, 3.05, -0.45, -30, 0, 90)
	for _, q in {
		mk(m, "Wheel", Vector3.new(0.08, 1.1, 1.1), hwf, Color3.fromRGB(30, 30, 30), M.Metal, CYL),
		mk(m, "Hub", Vector3.new(0.14, 0.2, 0.2), hwf * CFrame.new(0.02, 0, 0), Color3.fromRGB(150, 140, 110), M.Metal, CYL),
		mk(m, "Spoke", Vector3.new(0.1, 1.0, 0.07), hwf, Color3.fromRGB(60, 60, 58), M.Metal),
		mk(m, "Spoke", Vector3.new(0.1, 0.07, 1.0), hwf, Color3.fromRGB(60, 60, 58), M.Metal),
		mk(m, "Spinner", Vector3.new(0.24, 0.1, 0.1), hwf * CFrame.new(0.12, 0.46, 0), Color3.fromRGB(150, 30, 26), M.SmoothPlastic, CYL),
	} do q:SetAttribute("HandWheel", true) end
	mk(m, "Exhaust", Vector3.new(1.6, 0.14, 0.14), L(-1.05, 2.6, 1.6, 0, 0, 90), DARK, M.Metal, CYL)
	local ec = mk(m, "ExhaustCap", Vector3.new(0.14, 0.2, 0.2), L(-1.05, 3.42, 1.6, 0, 0, 90), RUB, M.Metal, CYL)
	local ex = Instance.new("ParticleEmitter"); ex.Name = "Exhaust"; ex.Rate = 2; ex.Lifetime = NumberRange.new(1.2, 2); ex.Speed = NumberRange.new(1, 1.8)
	ex.EmissionDirection = Enum.NormalId.Right; ex.Acceleration = Vector3.new(0, 0.8, 0); ex.Drag = 1; ex.SpreadAngle = Vector2.new(12, 12)
	ex.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.9) })
	ex.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) })
	ex.Color = ColorSequence.new(Color3.fromRGB(110, 108, 104)); ex.RotSpeed = NumberRange.new(-30, 30); ex.Parent = ec
	local lamp = mk(m, "Headlamp", Vector3.new(0.25, 0.32, 0.32), L(0.95, 2.1, -0.15, 0, 90, 0), Color3.fromRGB(210, 205, 180), M.Glass, CYL)
	local sl = Instance.new("SpotLight"); sl.Name = "Beam"; sl.Face = Enum.NormalId.Left; sl.Range = 18; sl.Angle = 50; sl.Brightness = 0; sl.Parent = lamp
	-- solid tyres with tread bars, pressed-steel rims with lightening holes, hub caps and wheel nuts: each wheel's
	-- parts carry WheelIdx so they can roll on the axle (front pair drives, rear pair steers)
	for i, w in { { -1.2, -0.95, 1.2 }, { 1.2, -0.95, 1.2 }, { -1.15, 1.75, 0.95, true }, { 1.15, 1.75, 0.95, true } } do
		local c = L(w[1], w[3] / 2, w[2])
		local R = w[3] / 2
		local function add(p) p:SetAttribute("WheelIdx", i); return p end
		local ty = add(mk(m, "Tyre", Vector3.new(0.6, w[3], w[3]), c, RUB, M.Rubber, CYL))
		ty:SetAttribute("WheelC", Vector3.new(w[1], R, w[2])); ty:SetAttribute("WheelR", R); ty:SetAttribute("Steer", w[4] == true)
		add(mk(m, "Rim", Vector3.new(0.62, w[3] * 0.55, w[3] * 0.55), c, BODY:Lerp(DARK, 0.4), M.Metal, CYL))
		add(mk(m, "HubCap", Vector3.new(0.7, w[3] * 0.22, w[3] * 0.22), c, DARK, M.Metal, CYL))
		for k = 0, 4 do add(mk(m, "WheelNut", Vector3.new(0.68, 0.07, 0.07), c * CFrame.Angles(math.rad(k * 72), 0, 0) * CFrame.new(0, R * 0.36, 0), Color3.fromRGB(150, 140, 110), M.Metal, CYL)) end
		for k = 0, 3 do add(mk(m, "RimHole", Vector3.new(0.64, w[3] * 0.1, w[3] * 0.1), c * CFrame.Angles(math.rad(k * 90 + 45), 0, 0) * CFrame.new(0, w[3] * 0.19, 0), Color3.fromRGB(18, 18, 18), M.SmoothPlastic, CYL)) end
		for k = 0, 11 do add(mk(m, "Tread", Vector3.new(0.5, 0.05, 0.13), c * CFrame.Angles(math.rad(k * 30), 0, 0) * CFrame.new(0, R + 0.012, 0), Color3.fromRGB(36, 36, 36), M.Rubber)) end
	end
	-- the mast: two channel uprights, cross ties, the lift chain
	for _, sx in { -0.75, 0.75 } do
		mk(m, "Upright", Vector3.new(0.22, 5.2, 0.3), L(sx, 2.75, -1.75), DARK, M.Metal)
		mk(m, "Chain", Vector3.new(0.08, 4.4, 0.08), L(sx * 0.6, 2.9, -1.55), Color3.fromRGB(70, 68, 64), M.Metal)
	end
	mk(m, "MastTieTop", Vector3.new(1.72, 0.22, 0.26), L(0, 5.25, -1.75), DARK, M.Metal)
	mk(m, "MastTieLow", Vector3.new(1.72, 0.22, 0.26), L(0, 0.9, -1.75), DARK, M.Metal)
	mk(m, "TiltRam", Vector3.new(0.12, 0.12, 1.0), L(0.5, 1.4, -1.2), Color3.fromRGB(160, 160, 160), M.Metal)
	-- the carriage and forks (a separate model, so it can run up and down the mast)
	local car = Instance.new("Model"); car.Name = "Carriage"
	mk(car, "CarriagePlate", Vector3.new(1.9, 0.9, 0.18), L(0, 0.75, -2.0), DARK, M.Metal)
	for _, sx in { -0.55, 0.55 } do
		mk(car, "ForkShank", Vector3.new(0.3, 1.1, 0.12), L(sx, 0.7, -2.15), Color3.fromRGB(60, 60, 58), M.Metal)
		mk(car, "Tine", Vector3.new(0.3, 0.1, 3.0), L(sx, 0.2, -3.65), Color3.fromRGB(60, 60, 58), M.Metal)
	end
	car.Parent = m
	m.Parent = parent
	-- (built small, then brought up to a man's size: a Clark truck stood about as tall as its driver)
	m.WorldPivot = cf
	m:ScaleTo(TRUCK_S)
	m:SetAttribute("BaseCF", cf)
	return m, car
end
local function pallet(parent, cf)
	local m = Instance.new("Model"); m.Name = "PalletLoad"
	local WOOD = Color3.fromRGB(150, 118, 80)
	for i = -1, 1 do mk(m, "Runner", Vector3.new(0.35, 0.35, 2.8), cf * CFrame.new(i * 1.1, 0.175, 0), WOOD:Lerp(Color3.new(0, 0, 0), 0.15), M.WoodPlanks) end
	for i = -3, 3 do mk(m, "Deck", Vector3.new(2.6, 0.08, 0.32), cf * CFrame.new(0, 0.39, i * 0.4), WOOD, M.WoodPlanks) end
	local CR = Color3.fromRGB(102, 96, 64)
	local a = mk(m, "Crate", Vector3.new(2.3, 1.2, 1.25), cf * CFrame.new(0, 1.03, -0.62), CR, M.WoodPlanks)
	local b = mk(m, "Crate", Vector3.new(2.3, 1.2, 1.25), cf * CFrame.new(0, 1.03, 0.66), CR:Lerp(Color3.new(0, 0, 0), 0.08), M.WoodPlanks)
	local c = mk(m, "Crate", Vector3.new(2.1, 1.0, 1.15), cf * CFrame.new(0.05, 2.13, -0.1) * CFrame.Angles(0, math.rad(4), 0), CR:Lerp(Color3.new(1, 1, 1), 0.06), M.WoodPlanks)
	for _, cr in { a, b, c } do
		mk(m, "Stencil", Vector3.new(0.9, 0.35, 0.02), cr.CFrame * CFrame.new(0, 0.05, -cr.Size.Z / 2 - 0.011), Color3.fromRGB(226, 216, 180), M.SmoothPlastic)
		mk(m, "Strap", Vector3.new(0.08, cr.Size.Y + 0.02, cr.Size.Z + 0.02), cr.CFrame * CFrame.new(cr.Size.X * 0.3, 0, 0), Color3.fromRGB(56, 56, 54), M.Metal)
		mk(m, "Strap", Vector3.new(0.08, cr.Size.Y + 0.02, cr.Size.Z + 0.02), cr.CFrame * CFrame.new(-cr.Size.X * 0.3, 0, 0), Color3.fromRGB(56, 56, 54), M.Metal)
	end
	m.Parent = parent
	return m
end

-- the fork truck's run (hall space): set further down, after polyline
local truckPath
local SHELF = 2.6        -- the rack's lower shelf: top of its beams above the floor

-- a steel pallet rack at the end of the truck's run: four angle-iron uprights, beam pairs at two levels, braced
-- sides. The truck puts the pallet on the lower shelf and takes it down again. slot = the pallet's floor frame.
local function storesRack(parent, slot)
	local GRN, DK = Color3.fromRGB(64, 80, 68), Color3.fromRGB(40, 42, 40)
	local function L(x, y, z, rx) return slot * CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), 0, 0) end
	local X, Z = 2.2, 2.2
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			mk(parent, "RackPost", Vector3.new(0.22, 7.8, 0.22), L(sx * X, 3.9, sz * Z), GRN, M.Metal)
			mk(parent, "RackFoot", Vector3.new(0.5, 0.06, 0.5), L(sx * X, 0.03, sz * Z), DK, M.Metal)
		end
		-- the side frame: ties and a zigzag of braces between the front and back posts
		for _, y in { 0.5, 3.75, 7.6 } do mk(parent, "RackTie", Vector3.new(0.12, 0.12, 2 * Z), L(sx * X, y, 0), GRN, M.Metal) end
		local ys = { 0.5, 2.1, 3.75, 5.7, 7.6 }
		for k = 1, #ys - 1 do
			local y0, y1 = ys[k], ys[k + 1]
			local z0, z1 = (k % 2 == 1) and -Z or Z, (k % 2 == 1) and Z or -Z
			local a = slot * Vector3.new(sx * X, y0, z0)
			local b = slot * Vector3.new(sx * X, y1, z1)
			mk(parent, "RackBrace", Vector3.new(0.08, 0.08, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), GRN, M.Metal)
		end
	end
	-- beam pairs (front and back) the pallet runners rest on; an orange safety stripe on the front ones
	-- (the top level sits clear above a full pallet on the shelf: its crates stand ~3.7 high)
	for _, y in { SHELF, 7.0 } do
		for _, sz in { -1, 1 } do
			mk(parent, "RackBeam", Vector3.new(2 * X + 0.1, 0.3, 0.16), L(0, y - 0.15, sz * 1.75), GRN, M.Metal)
		end
		mk(parent, "RackStripe", Vector3.new(2 * X + 0.1, 0.08, 0.02), L(0, y - 0.15, 1.75 + 0.09), Color3.fromRGB(200, 120, 30), M.SmoothPlastic)
	end
	-- top level: boarded, with crates of spares; floor level: a pallet of track links
	for i = -3, 3 do mk(parent, "RackBoard", Vector3.new(0.55, 0.06, 3.7), L(i * 0.62, 7.03, 0), Color3.fromRGB(130, 100, 66), M.WoodPlanks) end
	mk(parent, "RackCrate", Vector3.new(1.8, 1.2, 1.7), L(-1.0, 7.66, -0.4), Color3.fromRGB(110, 98, 66), M.WoodPlanks)
	mk(parent, "RackCrate", Vector3.new(1.6, 0.9, 1.5), L(1.05, 7.51, 0.3), Color3.fromRGB(100, 90, 60), M.WoodPlanks)
	for i = -1, 1 do mk(parent, "FloorRunner", Vector3.new(0.45, 0.45, 3.6), L(i * 1.4, 0.225, 0), Color3.fromRGB(120, 96, 66), M.WoodPlanks) end
	mk(parent, "FloorDeck", Vector3.new(3.5, 0.1, 3.6), L(0, 0.5, 0), Color3.fromRGB(140, 110, 76), M.WoodPlanks)
	for i = -1, 1 do
		for k = 0, 5 do
			mk(parent, "TrackLink", Vector3.new(0.95, 0.14, 1.0), L(i * 1.1, 0.62 + k * 0.15, (k % 2) * 0.08 - 0.6), Color3.fromRGB(58, 56, 52), M.Metal)
			mk(parent, "TrackLink", Vector3.new(0.95, 0.14, 1.0), L(i * 1.1, 0.62 + k * 0.15, (k % 2) * 0.08 + 0.6), Color3.fromRGB(64, 60, 56), M.Metal)
		end
	end
	local sign = mk(parent, "RackSign", Vector3.new(1.6, 0.5, 0.04), L(0, 6.45, Z + 0.13), Color3.fromRGB(230, 222, 196), M.SmoothPlastic)
	local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Back; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 60; g.Parent = sign
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Text = "STORES  BAY 4"; t.Font = Enum.Font.Bodoni
	t.TextScaled = true; t.TextColor3 = Color3.fromRGB(40, 40, 36); t.Parent = g
end

-- an arc welding set (a 1940s transformer welder on a little wheeled skid): returns the attachments for the
-- electrode cable and the earth cable
local function weldingSet(parent, cf)
	local G, DK = Color3.fromRGB(84, 92, 80), Color3.fromRGB(40, 42, 40)
	local function L(x, y, z, rx, ry, rz) return cf * CFrame.new(x, y, z) * CFrame.Angles(math.rad(rx or 0), math.rad(ry or 0), math.rad(rz or 0)) end
	mk(parent, "SetSkid", Vector3.new(1.7, 0.16, 1.3), L(0, 0.28, 0), DK, M.Metal)
	mk(parent, "SetBody", Vector3.new(1.5, 1.8, 1.1), L(0, 1.26, 0), G, M.Metal)
	for _, sx in { -1, 1 } do
		for i = -3, 3 do mk(parent, "SetLouvre", Vector3.new(0.04, 0.06, 0.8), L(sx * 0.77, 1.3 + i * 0.18, 0), DK, M.Metal) end
		mk(parent, "SetWheel", Vector3.new(0.12, 0.44, 0.44), L(sx * 0.8, 0.22, 0.42), DK, M.Metal, CYL)
		mk(parent, "SetHandlePost", Vector3.new(0.07, 0.5, 0.07), L(sx * 0.5, 2.3, 0.5), DK, M.Metal)
	end
	mk(parent, "SetHandle", Vector3.new(1.07, 0.07, 0.07), L(0, 2.55, 0.5), DK, M.Metal)
	for _, sx in { -0.36, 0.36 } do
		mk(parent, "SetDialRim", Vector3.new(0.05, 0.4, 0.4), L(sx, 1.62, -0.565, 0, 90, 0), DK, M.Metal, CYL)
		mk(parent, "SetDial", Vector3.new(0.05, 0.32, 0.32), L(sx, 1.62, -0.58, 0, 90, 0), Color3.fromRGB(226, 220, 200), M.SmoothPlastic, CYL)
		mk(parent, "SetNeedle", Vector3.new(0.02, 0.13, 0.01), L(sx, 1.66, -0.61, 0, 0, sx * 60), Color3.fromRGB(20, 20, 20), M.SmoothPlastic)
	end
	mk(parent, "SetKnob", Vector3.new(0.18, 0.36, 0.36), L(0, 1.12, -0.6, 0, 90, 0), DK, M.Metal, CYL)
	mk(parent, "SetPlate", Vector3.new(0.7, 0.18, 0.02), L(0, 2.0, -0.56), Color3.fromRGB(176, 146, 72), M.Metal)
	mk(parent, "SetCrank", Vector3.new(0.5, 0.07, 0.07), L(0.2, 2.2, -0.1), DK, M.Metal)
	mk(parent, "SetCrankKnob", Vector3.new(0.18, 0.1, 0.1), L(0.45, 2.3, -0.1, 0, 0, 90), Color3.fromRGB(30, 30, 30), M.SmoothPlastic, CYL)
	local tA = mk(parent, "SetTerminal", Vector3.new(0.12, 0.14, 0.14), L(-0.36, 0.72, -0.6, 0, 90, 0), Color3.fromRGB(176, 146, 72), M.Metal, CYL)
	local tB = mk(parent, "SetTerminal", Vector3.new(0.12, 0.14, 0.14), L(0.36, 0.72, -0.6, 0, 90, 0), Color3.fromRGB(176, 146, 72), M.Metal, CYL)
	local a = Instance.new("Attachment"); a.Parent = tA; a.WorldAxis = Vector3.new(0, -1, 0)
	local b = Instance.new("Attachment"); b.Parent = tB; b.WorldAxis = Vector3.new(0, -1, 0)
	return a, b
end
local function cable(a0, a1, c0, c1)
	local b = Instance.new("Beam"); b.Name = "Cable"; b.Attachment0 = a0; b.Attachment1 = a1
	b.Width0 = 0.09; b.Width1 = 0.09; b.Color = ColorSequence.new(Color3.fromRGB(22, 22, 22)); b.Transparency = NumberSequence.new(0)
	b.FaceCamera = true; b.Segments = 16; b.CurveSize0 = c0; b.CurveSize1 = c1; b.LightInfluence = 1
	b.Parent = a0.Parent
	return b
end

-- a V-2 tank diesel (the T-34's V12) for the crane to carry: cast-aluminium crankcase and cylinder blocks in a
-- vee, valve covers, the big air cleaner on top, exhaust manifolds down the outside of the vee, flywheel housing at
-- the back, lifting eyes front and rear. cf = the bottom centre, long axis along cf's Z
local function v2Engine(parent, cf)
	local m = Instance.new("Model"); m.Name = "CraneEngine"
	local AL, DKG, OL, RUST = Color3.fromRGB(150, 152, 148), Color3.fromRGB(70, 72, 72), Color3.fromRGB(84, 92, 64), Color3.fromRGB(112, 74, 52)
	local function P(name, size, off, col, mat, shape) return mk(m, name, size, cf * off, col, mat or M.Metal, shape) end
	P("Sump", Vector3.new(1.0, 0.4, 2.6), CFrame.new(0, 0.2, 0), AL)
	P("Crankcase", Vector3.new(1.5, 0.8, 3.0), CFrame.new(0, 0.8, 0), AL)
	for _, s in { -1, 1 } do
		P("MountRail", Vector3.new(0.25, 0.2, 3.2), CFrame.new(s * 0.85, 0.9, 0), DKG)
		local bank = CFrame.new(s * 0.42, 1.55, 0) * CFrame.Angles(0, 0, math.rad(-s * 28))
		P("Block", Vector3.new(0.6, 0.85, 2.9), bank, AL)
		P("ValveCover", Vector3.new(0.62, 0.16, 2.8), bank * CFrame.new(0, 0.5, 0), DKG)
		for i = -2, 2 do P("CoverNut", Vector3.new(0.08, 0.06, 0.08), bank * CFrame.new(0, 0.6, i * 0.6), Color3.fromRGB(160, 150, 120)) end
		local man = bank * CFrame.new(s * 0.42, 0.05, 0)
		P("Manifold", Vector3.new(2.8, 0.2, 0.2), man * CFrame.Angles(0, math.rad(90), 0), RUST, M.Metal, CYL)
		local out = P("ExhaustOut", Vector3.new(0.35, 0.22, 0.22), man * CFrame.new(0, 0, -1.55) * CFrame.Angles(0, math.rad(90), 0), RUST, M.Metal, CYL)
		local sm = Instance.new("ParticleEmitter"); sm.Name = "RunSmoke"; sm.Rate = 0; sm.EmissionDirection = Enum.NormalId.Right
		sm.Lifetime = NumberRange.new(1, 1.8); sm.Speed = NumberRange.new(2, 3.5); sm.SpreadAngle = Vector2.new(15, 15); sm.Drag = 1.5
		sm.Acceleration = Vector3.new(0, 1.2, 0); sm.RotSpeed = NumberRange.new(-40, 40); sm.Rotation = NumberRange.new(0, 360)
		sm.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1.4) })
		sm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
		sm.Color = ColorSequence.new(Color3.fromRGB(60, 58, 56), Color3.fromRGB(120, 118, 114)); sm.Parent = out
	end
	P("FuelPump", Vector3.new(0.35, 0.35, 1.4), CFrame.new(0, 1.65, 0.2), DKG)
	P("AirCleaner", Vector3.new(0.35, 1.0, 1.0), CFrame.new(0, 2.25, 0.4) * CFrame.Angles(0, 0, math.rad(90)), OL, M.Metal, CYL)
	P("AirCleanerLid", Vector3.new(0.06, 1.04, 1.04), CFrame.new(0, 2.44, 0.4) * CFrame.Angles(0, 0, math.rad(90)), DKG, M.Metal, CYL)
	local fly = P("Flywheel", Vector3.new(0.35, 1.5, 1.5), CFrame.new(0, 0.95, -1.68) * CFrame.Angles(0, math.rad(90), 0), AL, M.Metal, CYL)
	P("GearCase", Vector3.new(1.2, 1.1, 0.3), CFrame.new(0, 1.05, 1.62), AL)
	P("Starter", Vector3.new(0.6, 0.3, 0.3), CFrame.new(0.55, 0.8, -1.25) * CFrame.Angles(0, math.rad(90), 0), DKG, M.Metal, CYL)
	P("DataPlate", Vector3.new(0.02, 0.25, 0.45), CFrame.new(0.76, 0.85, 0.6), Color3.fromRGB(176, 146, 72))
	for _, z in { -1.2, 1.2 } do
		local e = P("LiftEye", Vector3.new(0.08, 0.36, 0.36), CFrame.new(0, 2.15, z), Color3.fromRGB(90, 90, 86), M.Metal, CYL)
		local a = Instance.new("Attachment"); a.Name = "Lug"; a.Position = Vector3.new(0, 0.16, 0); a.Parent = e
	end
	local tp = Instance.new("Attachment"); tp.Name = "TagPoint"; tp.Parent = fly
	local snd = Instance.new("Sound"); snd.Name = "RunSound"; snd.SoundId = "rbxassetid://81463666314251"; snd.Looped = true; snd.Volume = 0
	snd.RollOffMinDistance = 8; snd.RollOffMaxDistance = 60; snd.Parent = m:FindFirstChild("Crankcase")
	m:SetAttribute("LugTop", 2.33)
	m.WorldPivot = cf
	m.Parent = parent
	return m
end
-- the crane's bottom block: sheave block with painted cheek plates, the hook with its spring latch. K = the top
-- (where the cable runs in); the "Throat" attachment is where the slings hang
local function hookBlock(parent, K)
	local m = Instance.new("Model"); m.Name = "HookBlock"
	local DK, YEL = Color3.fromRGB(50, 50, 48), Color3.fromRGB(214, 168, 40)
	mk(m, "HookSheave", Vector3.new(0.7, 0.9, 0.45), K * CFrame.new(0, -0.45, 0), DK, M.Metal)
	for _, s in { -1, 1 } do mk(m, "HookCheek", Vector3.new(0.06, 0.95, 0.55), K * CFrame.new(s * 0.38, -0.45, 0), YEL, M.Metal) end
	mk(m, "HookPin", Vector3.new(0.9, 0.16, 0.16), K * CFrame.new(0, -0.3, 0), Color3.fromRGB(150, 150, 146), M.Metal, CYL)
	mk(m, "HookNut", Vector3.new(0.3, 0.12, 0.3), K * CFrame.new(0, -0.96, 0), DK, M.Metal)
	mk(m, "HookShank", Vector3.new(0.16, 0.45, 0.16), K * CFrame.new(0, -1.2, 0), DK, M.Metal)
	mk(m, "HookBack", Vector3.new(0.2, 0.5, 0.2), K * CFrame.new(-0.1, -1.6, 0), DK, M.Metal)
	local bow = mk(m, "HookBow", Vector3.new(0.55, 0.2, 0.2), K * CFrame.new(0.1, -1.9, 0), DK, M.Metal)
	mk(m, "HookPoint", Vector3.new(0.18, 0.35, 0.18), K * CFrame.new(0.33, -1.73, 0) * CFrame.Angles(0, 0, math.rad(-12)), DK, M.Metal)
	mk(m, "HookLatch", Vector3.new(0.4, 0.04, 0.08), K * CFrame.new(0.12, -1.52, 0) * CFrame.Angles(0, 0, math.rad(-15)), Color3.fromRGB(150, 150, 146), M.Metal)
	local th = Instance.new("Attachment"); th.Name = "Throat"; th.Position = Vector3.new(0, 0.1, 0); th.Parent = bow
	m:SetAttribute("K0", K)
	m:SetAttribute("Throat", 1.8)
	m.Parent = parent
	return m, th
end
local function chain(a0, a1, name, forName, col, width, sag)
	local b = Instance.new("Beam"); b.Name = name; b.Attachment0 = a0; b.Attachment1 = a1
	b.Width0 = width; b.Width1 = width; b.Color = ColorSequence.new(col); b.Transparency = NumberSequence.new(0)
	b.FaceCamera = true; b.Segments = sag and 12 or 1; b.CurveSize0 = sag or 0; b.CurveSize1 = sag and -sag or 0; b.LightInfluence = 1
	b.Enabled = false; b:SetAttribute("For", forName); b.Parent = a0.Parent
	return b
end

-- ---------------- build ----------------
function W.Build(f, at)
	LK = f:GetAttribute("LayoutK") or 1
	FLOOR = 0.4 * LK
	local life = Instance.new("Folder"); life.Name = "Life"; life.Parent = f
	local STEEL = Color3.fromRGB(70, 74, 76)
	local WOOD = Color3.fromRGB(112, 86, 58)
	-- benches along the back wall: the radio bench and the fitter's bench with a vice; pegboards above
	local function bench(x, z)
		x, z = S(x), BW(z)
		mk(life, "BenchTop", Vector3.new(7, 0.3, 2.2), at(x, FLOOR + 3, z), WOOD, M.WoodPlanks)
		mk(life, "BenchShelf", Vector3.new(6.6, 0.2, 2), at(x, FLOOR + 0.9, z), WOOD:Lerp(Color3.new(0, 0, 0), 0.2), M.WoodPlanks)
		for _, c in { { -3.2, -0.9 }, { 3.2, -0.9 }, { -3.2, 0.9 }, { 3.2, 0.9 } } do mk(life, "BenchLeg", Vector3.new(0.3, 2.85, 0.3), at(x + c[1], FLOOR + 1.43, z + c[2]), STEEL, M.Metal) end
		local board = mk(life, "Pegboard", Vector3.new(7, 4, 0.15), at(x, FLOOR + 6.2, BW(-41.3)), Color3.fromRGB(150, 128, 96), M.Wood)
		-- tools hung on it (spanners, a hammer, a hand drill, files) with their painted outlines
		for i = 1, 7 do
			local tx = x - 3 + i * 0.75
			local len = 0.8 + (i % 3) * 0.35
			mk(life, "ToolShadow", Vector3.new(0.3, len + 0.12, 0.02), at(tx, FLOOR + 6.6, BW(-41.2)), Color3.fromRGB(40, 40, 38), M.SmoothPlastic)
			mk(life, "Tool", Vector3.new(0.18, len, 0.12), at(tx, FLOOR + 6.6, BW(-41.13)), Color3.fromRGB(120, 122, 124), M.Metal)
		end
		mk(life, "Hammer", Vector3.new(0.14, 1.2, 0.12), at(x + 2.6, FLOOR + 5.3, BW(-41.13)), WOOD, M.Wood)
		mk(life, "HammerHead", Vector3.new(0.6, 0.22, 0.2), at(x + 2.6, FLOOR + 5.95, BW(-41.13)), Color3.fromRGB(60, 60, 60), M.Metal)
		-- bits on the bench
		mk(life, "OilCan", Vector3.new(0.5, 0.42, 0.42), at(x + 2.6, FLOOR + 3.4, z + 0.3, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150, 40, 34), M.Metal, CYL)
		mk(life, "Rags", Vector3.new(0.9, 0.15, 0.6), at(x - 1.8, FLOOR + 3.22, z + 0.4, 20), Color3.fromRGB(180, 170, 150), M.Fabric)
		return board
	end
	bench(-30, -39.6)
	bench(22, -39.6)
	-- the fitter's vice
	mk(life, "ViceBody", Vector3.new(0.7, 0.5, 0.9), at(S(22) + 3, FLOOR + 3.4, BW(-38.8)), Color3.fromRGB(40, 60, 90), M.Metal)
	mk(life, "ViceJaw", Vector3.new(0.7, 0.4, 0.15), at(S(22) + 3, FLOOR + 3.5, BW(-38.25)), Color3.fromRGB(40, 60, 90), M.Metal)
	mk(life, "ViceScrew", Vector3.new(0.9, 0.08, 0.08), at(S(22) + 3, FLOOR + 3.4, BW(-37.9), 90), Color3.fromRGB(160, 160, 160), M.Metal, CYL)
	mk(life, "Workpiece", Vector3.new(1.4, 0.2, 0.2), at(S(22) + 3, FLOOR + 3.75, BW(-38.5)), Color3.fromRGB(110, 110, 104), M.Metal)
	-- the radio: a wooden valve set with a cloth grille and a lit dial
	local rcf = at(S(-30) - 1.5, FLOOR + 3.15, BW(-40.1))
	local radio = mk(life, "Radio", Vector3.new(1.6, 1.15, 0.9), rcf * CFrame.new(0, 0.575, 0), Color3.fromRGB(96, 62, 36), M.Wood)
	local ra = wedge(life, "RadioTop", Vector3.new(1.6, 0.3, 0.9), rcf * CFrame.new(0, 1.3, 0) , Color3.fromRGB(96, 62, 36), M.Wood)
	ra.CFrame = rcf * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, math.rad(180), 0)
	mk(life, "Grille", Vector3.new(0.9, 0.6, 0.02), rcf * CFrame.new(-0.25, 0.7, 0.46), Color3.fromRGB(170, 140, 100), M.Fabric)
	local dial = mk(life, "Dial", Vector3.new(0.4, 0.25, 0.02), rcf * CFrame.new(0.45, 0.8, 0.46), Color3.fromRGB(255, 214, 140), M.Neon)
	for i = -1, 1, 2 do mk(life, "Knob", Vector3.new(0.08, 0.16, 0.16), rcf * CFrame.new(0.3 + i * 0.15, 0.35, 0.47) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(40, 30, 24), M.Wood, CYL) end
	local pl = Instance.new("PointLight"); pl.Range = 3; pl.Brightness = 0.6; pl.Color = Color3.fromRGB(255, 200, 130); pl.Parent = dial
	local snd = Instance.new("Sound"); snd.Name = "RadioSound"; snd.SoundId = RADIO_TUNE; snd.Looped = true; snd.Volume = 0
	snd.RollOffMode = Enum.RollOffMode.InverseTapered; snd.RollOffMinDistance = 12; snd.RollOffMaxDistance = 140
	local eq = Instance.new("EqualizerSoundEffect"); eq.LowGain = -18; eq.MidGain = 2; eq.HighGain = -14; eq.Parent = snd
	local ds = Instance.new("DistortionSoundEffect"); ds.Level = 0.12; ds.Parent = snd
	snd.Parent = radio
	-- oil drums, a stack of road wheels on a rack, fire buckets on the wall, oil stains on the floor
	for i, d in { { 64, -34 }, { 65.4, -32.6 }, { 63.2, -31.9 }, { 64.8, -36 } } do
		local dr = mk(life, "Drum", Vector3.new(2.6, 1.7, 1.7), at(RW(d[1]), FLOOR + 1.3, BW(d[2])) * CFrame.Angles(0, 0, math.rad(90)), i % 2 == 0 and Color3.fromRGB(70, 82, 56) or Color3.fromRGB(120, 40, 34), M.Metal, CYL)
		for _, h in { -0.8, 0.8 } do mk(life, "DrumRib", Vector3.new(0.06, 1.76, 1.76), dr.CFrame * CFrame.new(h, 0, 0), dr.Color:Lerp(Color3.new(0, 0, 0), 0.25), M.Metal, CYL) end
	end
	for i = 0, 3 do mk(life, "FireBucket", Vector3.new(0.7, 0.8, 0.8), at(LW(-60) + i * 1.1, FLOOR + 4.2, BW(-41.1)), Color3.fromRGB(190, 40, 30), M.Metal) end
	mk(life, "BucketRail", Vector3.new(4.6, 0.15, 0.2), at(LW(-58.35), FLOOR + 4.7, BW(-41.25)), STEEL, M.Metal)
	local rng = Random.new(7)
	for i = 1, 14 do
		local x, z = rng:NextNumber(-62, 62), rng:NextNumber(-36, 36)
		local s = rng:NextNumber(1.2, 3.4)
		local st = mk(life, "OilStain", Vector3.new(0.02, s, s * rng:NextNumber(0.6, 1)), at(S(x), FLOOR + 0.07, S(z), rng:NextNumber(0, 180)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 28, 24), M.SmoothPlastic, CYL)
		st.Transparency = rng:NextNumber(0.55, 0.75)
	end
	-- tripod work lamps by the stands (lit after dark)
	local lamps = {}
	for _, l in { { -7.5, -14, 0 }, { -7.5, 10, 0 }, { 31, -5, 0 }, { 31, 10, 0 }, { -36.5, -21, 180 }, { -36.5, 17, 180 } } do
		local base = at(S(l[1]), FLOOR, S(l[2]), l[3])
		for a = 0, 2 do
			local ang = math.rad(a * 120)
			local foot = base * CFrame.new(math.cos(ang) * 0.9, 0, math.sin(ang) * 0.9)
			local top = base * CFrame.new(0, 4.6, 0)
			local mid = (foot.Position + top.Position) / 2
			mk(life, "TripodLeg", Vector3.new(0.1, (top.Position - foot.Position).Magnitude, 0.1), CFrame.lookAt(mid, top.Position) * CFrame.Angles(math.rad(90), 0, 0), STEEL, M.Metal)
		end
		mk(life, "LampPole", Vector3.new(0.1, 1.2, 0.1), base * CFrame.new(0, 5.2, 0), STEEL, M.Metal)
		local head = mk(life, "WorkLampHead", Vector3.new(0.9, 0.7, 0.7), base * CFrame.new(0, 5.9, 0) * CFrame.Angles(0, 0, math.rad(-28)), Color3.fromRGB(60, 66, 56), M.Metal, CYL)
		mk(life, "LampYoke", Vector3.new(0.08, 0.9, 0.9), head.CFrame * CFrame.new(-0.1, 0, 0), STEEL, M.Metal).Size = Vector3.new(0.9, 0.08, 0.95)
		local lens = mk(life, "WorkLampLens", Vector3.new(0.05, 0.62, 0.62), head.CFrame * CFrame.new(0.46, 0, 0), Color3.fromRGB(120, 118, 110), M.Glass, CYL)
		local sp = Instance.new("SpotLight"); sp.Face = Enum.NormalId.Right; sp.Range = 24; sp.Angle = 70; sp.Brightness = 0; sp.Color = Color3.fromRGB(255, 226, 170); sp.Shadows = true; sp.Parent = lens
		mk(life, "LampCable", Vector3.new(0.06, 0.06, 4.6), base * CFrame.new(0.3, 0.05, 2.3), Color3.fromRGB(24, 24, 24), M.Rubber)
		table.insert(lamps, { lens = lens, light = sp })
		lens:SetAttribute("Line", l[1] < -20 and "Light" or (l[1] > 20 and "Heavy" or "Medium"))
	end
	life:SetAttribute("Lamps", #lamps)

	-- the fork truck and its load
	local tcf = at(S(-56), FLOOR, S(37), -90)
	local truck, car = forkTruck(life, tcf)
	local load = pallet(life, tcf * CFrame.new(0, 0, -3.65 * TRUCK_S))
	load.WorldPivot = tcf * CFrame.new(0, 0, -3.65 * TRUCK_S)
	load:ScaleTo(TRUCK_S)
	local driver = mechanic(truck, "Driver", 2)
	-- on the seat, hands on the wheel
	local seat = truck:FindFirstChild("Seat")
	if driver and seat then
		local p = seat.Position + Vector3.new(0, seat.Size.Y / 2 + 1.0, 0) + tcf.LookVector * 0.15
		driver:PivotTo(CFrame.lookAt(p, p + tcf.LookVector))
	end
	-- three mechanics
	local crew = {}
	for k = 1, 3 do crew[k] = mechanic(life, "Mechanic" .. k, k + 2) end
	-- an angle grinder in the KV fitter's hand
	local g = crew[2]
	if g and g:FindFirstChild("RightHand") then
		local h = g.RightHand
		local body = mk(g, "Grinder", Vector3.new(0.75, 0.2, 0.22), h.CFrame * CFrame.new(0, -0.15, -0.3), Color3.fromRGB(60, 74, 60), M.Metal)
		local disc = mk(g, "GrinderDisc", Vector3.new(0.04, 0.5, 0.5), body.CFrame * CFrame.new(0.35, 0, -0.2), Color3.fromRGB(90, 90, 88), M.Metal, CYL)
		for _, q in { body, disc } do
			q.Anchored = false; q.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = h; w.Part1 = q; w.Parent = q
		end
		local pe = Instance.new("ParticleEmitter"); pe.Name = "GrindSparks"; pe.Rate = 0; pe.Lifetime = NumberRange.new(0.25, 0.6); pe.Speed = NumberRange.new(9, 16)
		pe.SpreadAngle = Vector2.new(25, 25); pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.07), NumberSequenceKeypoint.new(1, 0.02) })
		-- (streaks along their flight, like hot grit off a disc)
		pe.Orientation = Enum.ParticleOrientation.VelocityParallel; pe.Squash = NumberSequence.new(-1.6)
		pe.LightEmission = 1; pe.Color = ColorSequence.new(Color3.fromRGB(255, 236, 160), Color3.fromRGB(255, 120, 40)); pe.Acceleration = Vector3.new(0, -30, 0)
		pe.Drag = 1; pe.EmissionDirection = Enum.NormalId.Back; pe.Parent = disc
		local gl = Instance.new("PointLight"); gl.Name = "GrindGlow"; gl.Range = 7; gl.Brightness = 0; gl.Color = Color3.fromRGB(255, 190, 110); gl.Parent = disc
	end
	-- hand tools: welded in the hand (hand frame: -Y down the fingers, -Z forward)
	local function inHand(r, hand, list)
		local h = r and r:FindFirstChild(hand)
		if not h then return {} end
		local out = {}
		for _, d in list do
			local q = mk(r, d[1], d[2], h.CFrame * d[3], d[4], d[5], d[6])
			q.Anchored = false; q.Massless = true
			local w = Instance.new("WeldConstraint"); w.Part0 = h; w.Part1 = q; w.Parent = q
			out[d[1]] = q
		end
		return out
	end
	local STEELT = Color3.fromRGB(120, 122, 124)
	-- the light-line fitter's ratchet spanner
	inHand(crew[1], "RightHand", {
		{ "SpannerShaft", Vector3.new(0.09, 0.09, 0.95), CFrame.new(0, -0.2, -0.38), STEELT, M.Metal },
		{ "SpannerHead", Vector3.new(0.12, 0.26, 0.26), CFrame.new(0, -0.2, -0.88) * CFrame.Angles(0, 0, math.rad(90)), STEELT, M.Metal, CYL },
	})
	-- the hull man's hammer (right) and cold chisel (left), sparks off the chisel on each blow
	inHand(crew[3], "RightHand", {
		{ "HammerShaft", Vector3.new(0.08, 0.08, 1.0), CFrame.new(0, -0.18, -0.4), Color3.fromRGB(120, 86, 52), M.Wood },
		{ "HammerHeadPart", Vector3.new(0.18, 0.38, 0.18), CFrame.new(0, -0.18, -0.9), Color3.fromRGB(56, 56, 56), M.Metal },
	})
	local ch = inHand(crew[3], "LeftHand", {
		{ "Chisel", Vector3.new(0.07, 0.07, 0.6), CFrame.new(0, -0.2, -0.25), STEELT, M.Metal },
	})
	if ch.Chisel then
		local a = Instance.new("Attachment"); a.Name = "Tip"; a.Position = Vector3.new(0, 0, -0.3); a.Parent = ch.Chisel
		local pe = Instance.new("ParticleEmitter"); pe.Name = "BlowSparks"; pe.Rate = 0; pe.Lifetime = NumberRange.new(0.15, 0.35); pe.Speed = NumberRange.new(5, 9)
		pe.SpreadAngle = Vector2.new(70, 70); pe.Size = NumberSequence.new(0.05); pe.LightEmission = 1; pe.Color = ColorSequence.new(Color3.fromRGB(255, 220, 140))
		pe.Orientation = Enum.ParticleOrientation.VelocityParallel; pe.Squash = NumberSequence.new(-1.2)
		pe.Acceleration = Vector3.new(0, -30, 0); pe.Parent = a
	end

	-- ---- the crane's jobs: a turret on its cradle and an engine on blocks at the back of the medium line, an engine
	-- run-up stand in the gap between the stands, the hook block and slings, the operator's cab, the slinger ----
	do
		local bridge, hoist, cload = f:FindFirstChild("CraneBridge"), f:FindFirstChild("Hoist"), f:FindFirstChild("CraneLoad")
		if bridge and hoist and cload then
			local OO = at(0, 0, 0).Position
			local DK = Color3.fromRGB(52, 52, 50)
			-- the turret: its body (ring) part, its lowest / highest points
			local piv = cload:GetPivot()
			local ring, best = nil, 0
			for _, d in cload:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 0.9 then
					if d.Name == "TurretBase" then ring = d; break end
					local v = d.Size.X * d.Size.Y * d.Size.Z
					if v > best and not d.Name:find("Barrel") and not d.Name:find("Gun") then best = v; ring = d end
				end
			end
			local lo, hi = math.huge, -math.huge
			local tparts = {}
			for _, d in cload:GetDescendants() do
				if d:IsA("BasePart") then
					table.insert(tparts, d)
					if d.Transparency < 0.95 then
						local h = d.Size / 2
						for _, c in { Vector3.new(1, 1, 1), Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, -1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, 1) } do
							local y = d.CFrame:PointToWorldSpace(h * c).Y
							lo = math.min(lo, y); hi = math.max(hi, y)
						end
					end
				end
			end
			local rc = ring and ring.Position or cload:GetBoundingBox().Position
			-- the hull top under the ring (where it seats when fitted)
			local hullTop
			for _, m in f:GetChildren() do
				if m:IsA("Model") and m.Name == "T34" then
					local c = m:GetBoundingBox().Position
					if Vector2.new(c.X - rc.X, c.Z - rc.Z).Magnitude < 8 then
						local parts = {}
						for _, d in m:GetDescendants() do if d:IsA("BasePart") then table.insert(parts, d); d.CanQuery = true end end
						local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
						local ys = {}
						for _, o in { Vector3.zero, Vector3.new(0.7, 0, 0), Vector3.new(-0.7, 0, 0), Vector3.new(0, 0, 0.7), Vector3.new(0, 0, -0.7) } do
							local h = workspace:Raycast(Vector3.new(rc.X, lo + 1, rc.Z) + o, Vector3.new(0, -14, 0), rp)
							if h then table.insert(ys, h.Position.Y) end
						end
						for _, d in parts do d.CanQuery = false end
						if #ys > 0 then table.sort(ys); hullTop = ys[math.ceil(#ys / 2)] end
					end
				end
			end
			hullTop = hullTop or (lo - 6.9)
			-- lifting lugs on the turret roof (found by casting down onto it)
			local was = {}
			for _, d in tparts do was[d] = d.CanQuery; d.CanQuery = true end
			local rp2 = RaycastParams.new(); rp2.FilterType = Enum.RaycastFilterType.Include; rp2.FilterDescendantsInstances = tparts
			local lugTop = lo
			local tlugs = {}
			for i, o in { Vector3.new(0.8, 0, 0.85), Vector3.new(-0.8, 0, 0.85), Vector3.new(0.8, 0, -0.85), Vector3.new(-0.8, 0, -0.85) } do
				local h = workspace:Raycast(Vector3.new(rc.X + o.X, hi + 1, rc.Z + o.Z), Vector3.new(0, -(hi - lo) - 2, 0), rp2)
				local y = h and h.Position.Y or (lo + hi) / 2
				local e = mk(cload, "LiftLug", Vector3.new(0.08, 0.3, 0.3), CFrame.new(rc.X + o.X, y + 0.13, rc.Z + o.Z), Color3.fromRGB(90, 90, 86), M.Metal, CYL)
				local a = Instance.new("Attachment"); a.Name = "Lug"; a.Position = Vector3.new(0, 0.14, 0); a.Parent = e
				tlugs[i] = a
				lugTop = math.max(lugTop, y + 0.27)
			end
			for d, v in was do d.CanQuery = v end
			local ttag = Instance.new("Attachment"); ttag.Name = "TagPoint"; ttag.Parent = tlugs[3].Parent
			-- tank-sized fixtures are drawn at the old size round their anchor and then scaled up with the tanks
			local function fixture(name, anchor, build)
				local m = Instance.new("Model"); m.Name = name
				build(function(pname, size, off, col, mat, shape) return mk(m, pname, size, anchor * off, col, mat, shape) end)
				m.Parent = life
				m.WorldPivot = anchor
				if LK ~= 1 then m:ScaleTo(LK) end
				return m
			end
			-- the turret cradle at the back of the line, the turret set on it to start with
			local CA = at(S(5), FLOOR, S(-36))
			local CH = 2.4
			local cradle = fixture("TurretCradle", CA, function(P)
				local G = Color3.fromRGB(70, 80, 72)
				P("CradleBase", Vector3.new(3.2, 0.2, 3.2), CFrame.new(0, 0.1, 0), DK, M.Metal)
				for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do P("CradleLeg", Vector3.new(0.3, CH, 0.3), CFrame.new(sx * 1.15, CH / 2, sz * 1.15), G, M.Metal) end end
				for _, sx in { -1, 1 } do P("CradleBrace", Vector3.new(0.12, 0.12, 2.3), CFrame.new(sx * 1.15, 0.9, 0), G, M.Metal) end
				P("CradleRing", Vector3.new(0.25, 2.8, 2.8), CFrame.new(0, CH + 0.125, 0) * CFrame.Angles(0, 0, math.rad(90)), G, M.Metal, CYL)
				P("CradlePad", Vector3.new(0.04, 2.5, 2.5), CFrame.new(0, CH + 0.27, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 96, 66), M.WoodPlanks, CYL)
			end)
			local pad = cradle:FindFirstChild("CradlePad")
			local seatY = pad.Position.Y + pad.Size.X / 2
			local cw = CA.Position
			cload:PivotTo(piv + Vector3.new(cw.X - rc.X, seatY - lo, cw.Z - rc.Z))
			cload:SetAttribute("CradleSeat", Vector3.new(cw.X, seatY, cw.Z))
			cload:SetAttribute("HullSeat", Vector3.new(rc.X, hullTop, rc.Z))
			cload:SetAttribute("LugTop", lugTop - lo)
			-- the engine on timber blocks beside it, and the run-up stand in the gap between the stands
			local ES = at(S(-1), FLOOR, S(-36))
			fixture("EngineBlocks", ES, function(P)
				for _, sx in { -1, 1 } do P("Cribbing", Vector3.new(0.5, 0.8, 3.0), CFrame.new(sx * 0.85, 0.4, 0), Color3.fromRGB(120, 96, 66), M.WoodPlanks) end
			end)
			local eng = v2Engine(life, ES)
			if LK ~= 1 then eng:ScaleTo(LK) end
			eng:SetAttribute("LugTop", 2.33 * LK)
			eng:SetAttribute("Store", ES.Position)
			local ET = at(S(2), FLOOR, S(-13))
			eng:SetAttribute("Stand", ET.Position)
			fixture("RunUpStand", ET, function(P)
				for _, sx in { -1, 1 } do P("TestRail", Vector3.new(0.4, 0.8, 3.6), CFrame.new(sx * 0.85, 0.4, 0), Color3.fromRGB(64, 70, 66), M.Metal) end
				for _, sz in { -1, 1 } do P("TestCross", Vector3.new(2.4, 0.3, 0.3), CFrame.new(0, 0.15, sz * 2.0), Color3.fromRGB(64, 70, 66), M.Metal) end
				P("TestRadiator", Vector3.new(1.8, 1.6, 0.35), CFrame.new(0, 1.1, 2.45), Color3.fromRGB(40, 42, 40), M.Metal)
				for i = -4, 4 do P("RadiatorFin", Vector3.new(0.03, 1.4, 0.37), CFrame.new(i * 0.18, 1.1, 2.45), Color3.fromRGB(80, 82, 80), M.Metal) end
				P("TestStack", Vector3.new(3.2, 0.25, 0.25), CFrame.new(0, 1.6, -2.3) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 70, 56), M.Metal, CYL)
				P("FuelDrum", Vector3.new(1.2, 0.9, 0.9), CFrame.new(1.9, 0.6, -1.4) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(130, 40, 34), M.Metal, CYL)
				P("GaugePost", Vector3.new(0.15, 1.8, 0.15), CFrame.new(1.7, 0.9, 1.0), DK, M.Metal)
				P("GaugeBoard", Vector3.new(0.1, 0.6, 0.8), CFrame.new(1.7, 1.9, 1.0), DK, M.Metal)
				for _, dz in { -0.2, 0.2 } do P("Gauge", Vector3.new(0.04, 0.26, 0.26), CFrame.new(1.63, 1.95, 1.0 + dz), Color3.fromRGB(226, 220, 200), M.SmoothPlastic, CYL) end
			end)
			-- the hook block (crane-sized), the chain slings (hooked on by the slinger) and his tag lines
			local K = CFrame.new(hoist.Position.X, OO.Y + 15.5 * LK, hoist.Position.Z)
			local hookM, throat = hookBlock(life, K)
			hookM.WorldPivot = K
			if LK ~= 1 then hookM:ScaleTo(LK) end
			hookM:SetAttribute("Throat", 1.8 * LK)
			local CH2 = Color3.fromRGB(70, 66, 60)
			for _, a in tlugs do chain(throat, a, "Sling", "CraneLoad", CH2, 0.07 * LK) end
			for _, d in eng:GetDescendants() do if d:IsA("Attachment") and d.Name == "Lug" then chain(throat, d, "Sling", "CraneEngine", CH2, 0.07 * LK) end end
			-- the operator's cab, hung under the bridge girder at one end
			local bcf = bridge.CFrame
			local cc = bcf * CFrame.new(-6.6 * LK, -bridge.Size.Y / 2 - 3.0, bridge.Size.Z / 2 + 1.05)
			local CABC = Color3.fromRGB(196, 150, 40)
			local function C(name, size, off, col, mat, shape) return mk(life, name, size, cc * off, col, mat or M.Metal, shape) end
			-- (wide enough for the controller columns either side of his seat: hoist on one, travel on the other)
			C("CabFloor", Vector3.new(3.2, 0.15, 4.2), CFrame.new(0, -1.93, 0), DK)
			C("CabRoof", Vector3.new(3.4, 0.15, 4.4), CFrame.new(0, 2.93, 0), CABC)
			for _, sx in { -1, 1 } do for _, sz in { -1, 1 } do C("CabPost", Vector3.new(0.15, 4.7, 0.15), CFrame.new(sx * 1.525, 0.5, sz * 2.025), CABC) end end
			C("CabPanel", Vector3.new(0.08, 1.5, 3.9), CFrame.new(1.56, -1.1, 0), CABC)
			C("CabPanel", Vector3.new(2.9, 1.5, 0.08), CFrame.new(0, -1.1, 2.06), CABC)
			C("CabPanel", Vector3.new(2.9, 1.5, 0.08), CFrame.new(0, -1.1, -2.06), CABC)
			C("CabBack", Vector3.new(0.08, 4.7, 3.9), CFrame.new(-1.56, 0.5, 0), CABC)
			for _, w in { { CFrame.new(1.56, 1.25, 0), Vector3.new(0.04, 3.0, 3.9) }, { CFrame.new(0, 1.25, 2.06), Vector3.new(2.9, 3.0, 0.04) }, { CFrame.new(0, 1.25, -2.06), Vector3.new(2.9, 3.0, 0.04) } } do
				C("CabGlass", w[2], w[1], Color3.fromRGB(170, 190, 196), M.Glass).Transparency = 0.7
			end
			local seat = C("CabSeat", Vector3.new(0.9, 0.2, 0.9), CFrame.new(-0.95, -0.62, 0), Color3.fromRGB(70, 52, 36), M.Leather)
			C("CabSeatBack", Vector3.new(0.15, 0.9, 0.9), CFrame.new(-1.45, -0.07, 0), Color3.fromRGB(70, 52, 36), M.Leather)
			C("CabSeatPost", Vector3.new(0.2, 1.2, 0.2), CFrame.new(-0.95, -1.32, 0), DK)
			C("CabController", Vector3.new(0.45, 0.7, 1.6), CFrame.new(1.25, -1.5, 0), DK)
			for _, sz in { -1, 1 } do
				C("CabColumn", Vector3.new(0.4, 2.2, 0.4), CFrame.new(0.62, -0.79, sz * 1.73), DK)
				C("CabDrum", Vector3.new(0.3, 0.5, 0.5), CFrame.new(0.62, 0.15, sz * 1.73) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(70, 72, 70), M.Metal, CYL)
				C("CabLever", Vector3.new(0.07, 0.55, 0.07), CFrame.new(0.62, 0.55, sz * 1.73) * CFrame.Angles(0, 0, math.rad(-10)), DK)
				C("CabKnob", Vector3.new(0.16, 0.16, 0.16), CFrame.new(0.67, 0.82, sz * 1.73), Color3.fromRGB(30, 30, 30), M.SmoothPlastic, BALL)
			end
			for _, sx in { -1, 1 } do C("CabHanger", Vector3.new(0.15, 0.25, 0.15), CFrame.new(sx * 1.2, 3.1, -0.6), DK) end
			local gong = C("CabBell", Vector3.new(0.5, 0.25, 0.5), CFrame.new(0.4, -2.12, 0.6), BRASS, M.Metal, BALL)
			local bs = Instance.new("Sound"); bs.Name = "BellSound"; bs.SoundId = "rbxassetid://107815736713362"; bs.Volume = 0.25
			bs.RollOffMinDistance = 10; bs.RollOffMaxDistance = 90; bs.Parent = gong
			local op = mechanic(life, "CraneOp", 4)
			if op then
				local p = seat.Position + Vector3.new(0, 0.1 + 1.0, 0)
				op:PivotTo(CFrame.lookAt(p, p + Vector3.new(1, 0, 0)))
			end
			-- the slinger, waiting by the turret cradle with his tag line coiled
			local sl = mechanic(life, "Slinger", 1)
			if sl then
				local rh = sl:GetAttribute("RootH") or 3
				local p = at(S(5) - 3.6, FLOOR + rh, S(-36) + 3.6).Position
				sl:PivotTo(CFrame.lookAt(p, p + Vector3.new(1, 0, 0)))
				local lh = sl:FindFirstChild("LeftHand")
				if lh then
					local ra = Instance.new("Attachment"); ra.Name = "RopeHand"; ra.Position = Vector3.new(0, -0.15, 0); ra.Parent = lh
					local HEMP = Color3.fromRGB(150, 128, 90)
					chain(ra, ttag, "TagLine", "CraneLoad", HEMP, 0.05, 0.9)
					chain(ra, eng.Flywheel.TagPoint, "TagLine", "CraneEngine", HEMP, 0.05, 0.9)
				end
			end
		end
	end

	-- ---- the medium line as stations: running gear at the M4 (first stand), the T-34 hull (welders, crane, engine
	-- run-up), paint at the Panzer IV (last stand), and a finished T-34 at the end that goes out on test runs ----
	do
		local MX, STAND_TOP = S(2), 1.6 * LK
		-- (half-widths of the display tanks on their stands, life-size: M4, T-34, Panzer IV)
		local M4H, T34H, PZH, STAND_H = 3.05 * LK, 3.05 * LK, 2.75 * LK, 5 * LK
		local DK = Color3.fromRGB(52, 52, 50)
		-- 1. running gear: a fitter kneeling on the stand beside the bogies with his spanner; spare road wheels, a
		-- run of track and a bogie jack on the stand's other margin
		local fit = mechanic(life, "Fitter", 3)
		if fit then
			local rh = fit:GetAttribute("RootH") or 3
			local p = at(MX - M4H - 1.25, STAND_TOP + rh, S(-24) + 1.5).Position
			fit:PivotTo(CFrame.lookAt(p, p + Vector3.new(1, 0, 0)))
			inHand(fit, "RightHand", {
				{ "SpannerShaft", Vector3.new(0.09, 0.09, 0.95), CFrame.new(0, -0.2, -0.38), Color3.fromRGB(120, 122, 124), M.Metal },
				{ "SpannerHead", Vector3.new(0.12, 0.26, 0.26), CFrame.new(0, -0.2, -0.88) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(120, 122, 124), M.Metal, CYL },
			})
		end
		-- (road wheels and track are the tank's own size: life-size)
		local GX = MX + (M4H + STAND_H) / 2
		for k = 0, 2 do
			mk(life, "SpareRoadWheel", Vector3.new(0.4, 1.5, 1.5) * LK, at(GX, STAND_TOP + (0.2 + k * 0.4) * LK, S(-29.4)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(58, 60, 56), M.Metal, CYL)
			mk(life, "SpareTyre", Vector3.new(0.38, 1.6, 1.6) * LK, at(GX, STAND_TOP + (0.2 + k * 0.4) * LK, S(-29.4)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(30, 30, 30), M.Rubber, CYL)
		end
		for k = 0, 7 do mk(life, "LooseTrack", Vector3.new(1.3, 0.14, 0.55) * LK, at(GX, STAND_TOP + 0.07 * LK, S(-21.5 + k * 0.58)), Color3.fromRGB(60, 56, 52), M.Metal) end
		mk(life, "BogieJack", Vector3.new(0.5, 0.9, 0.5), at(GX, STAND_TOP + 0.45, S(-25.8)), Color3.fromRGB(150, 40, 34), M.Metal)
		mk(life, "BogieJackHandle", Vector3.new(0.08, 0.08, 1.1), at(GX, STAND_TOP + 0.3, S(-25.8) + 0.7) * CFrame.Angles(math.rad(15), 0, 0), DK, M.Metal)

		-- timber steps up onto the T-34's stand, on its left side
		do
			local rise = (STAND_TOP - FLOOR) / 3
			local edge = MX - STAND_H
			for k = 1, 3 do
				mk(life, "StandStep", Vector3.new(0.8, rise * k, 1.8), at(edge - 0.4 - (3 - k) * 0.8, FLOOR + rise * k / 2, S(-3)), Color3.fromRGB(120, 94, 62), M.WoodPlanks)
			end
		end
		-- 2. paint: a sprayer on the floor beside the Panzer IV with a pressure pot and compressor; a drop sheet
		local pnt = mechanic(life, "Painter", 1)
		if pnt then
			local rh = pnt:GetAttribute("RootH") or 3
			local p = at(MX - PZH - 2.6, STAND_TOP + rh, S(20) - 1).Position
			pnt:PivotTo(CFrame.lookAt(p, p + Vector3.new(1, 0, 0)))
			-- (the gun's frame in the hand, worked out from his spraying pose so the gun points level at the hull side,
			-- cup hanging underneath, the nozzle angled a little down onto the plate)
			local BODY = CFrame.new(-0.012, -0.327, 0.019) * CFrame.fromEulerAnglesXYZ(math.rad(-77.1), math.rad(-6.4), math.rad(1.9))
			local gun = inHand(pnt, "RightHand", {
				{ "GunBody", Vector3.new(0.12, 0.22, 0.42), BODY, Color3.fromRGB(110, 112, 110), M.Metal },
				{ "GunGrip", Vector3.new(0.1, 0.34, 0.14), BODY * CFrame.new(0, -0.24, 0.14) * CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(60, 58, 54), M.Metal },
				{ "GunCup", Vector3.new(0.32, 0.26, 0.26), BODY * CFrame.new(0, -0.3, -0.08) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150, 150, 146), M.Metal, CYL },
				{ "GunNozzle", Vector3.new(0.08, 0.08, 0.24), BODY * CFrame.new(0, 0.04, -0.3) * CFrame.Angles(math.rad(-38), 0, 0), Color3.fromRGB(176, 146, 72), M.Metal },
			})
			if gun.GunNozzle then
				local a = Instance.new("Attachment"); a.Name = "SprayTip"; a.Position = Vector3.new(0, 0, -0.12); a.Axis = Vector3.new(0, 0, -1); a.SecondaryAxis = Vector3.new(0, 1, 0); a.Parent = gun.GunNozzle
				local NS, NSK = NumberSequence.new, NumberSequenceKeypoint.new
				local WHITE = Color3.fromRGB(236, 236, 228)
				local mist = Instance.new("ParticleEmitter"); mist.Name = "SprayMist"; mist.Rate = 0; mist.EmissionDirection = Enum.NormalId.Right
				mist.Lifetime = NumberRange.new(0.35, 0.8); mist.Speed = NumberRange.new(6, 9); mist.Drag = 4; mist.SpreadAngle = Vector2.new(9, 9)
				mist.Size = NS({ NSK(0, 0.15), NSK(1, 1.3) }); mist.Transparency = NS({ NSK(0, 0.3), NSK(1, 1) }); mist.Color = ColorSequence.new(WHITE)
				mist.Acceleration = Vector3.new(0, -0.6, 0); mist.Rotation = NumberRange.new(0, 360); mist.RotSpeed = NumberRange.new(-60, 60); mist.Parent = a
				local haze = Instance.new("ParticleEmitter"); haze.Name = "SprayHaze"; haze.Rate = 0; haze.EmissionDirection = Enum.NormalId.Right
				haze.Lifetime = NumberRange.new(2.5, 4.5); haze.Speed = NumberRange.new(1.5, 2.5); haze.Drag = 1.5; haze.SpreadAngle = Vector2.new(40, 40)
				haze.Size = NS({ NSK(0, 0.6), NSK(1, 2.6) }); haze.Transparency = NS({ NSK(0, 0.82), NSK(1, 1) }); haze.Color = ColorSequence.new(WHITE)
				haze.Acceleration = Vector3.new(0, 0.15, 0); haze.Rotation = NumberRange.new(0, 360); haze.RotSpeed = NumberRange.new(-20, 20); haze.Parent = a
				-- the pressure pot and the compressor, the hoses
				local pot = at(MX - STAND_H - 1.4, FLOOR, S(20) + 1.6)
				mk(life, "PaintPot", Vector3.new(1.1, 0.8, 0.8), pot * CFrame.new(0, 0.55, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(90, 96, 84), M.Metal, CYL)
				mk(life, "PaintPotLid", Vector3.new(0.12, 0.86, 0.86), pot * CFrame.new(0, 1.16, 0) * CFrame.Angles(0, 0, math.rad(90)), DK, M.Metal, CYL)
				mk(life, "PaintPotGauge", Vector3.new(0.05, 0.22, 0.22), pot * CFrame.new(0.1, 1.38, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(226, 220, 200), M.SmoothPlastic, CYL)
				local potOut = mk(life, "PaintPotValve", Vector3.new(0.2, 0.14, 0.14), pot * CFrame.new(0.42, 1.0, 0), Color3.fromRGB(176, 146, 72), M.Metal)
				local comp = at(MX - STAND_H - 1.6, FLOOR, S(20) - 3.4)
				mk(life, "CompTank", Vector3.new(1.8, 0.8, 0.8), comp * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(110, 40, 34), M.Metal, CYL)
				mk(life, "CompMotor", Vector3.new(0.6, 0.55, 0.7), comp * CFrame.new(0, 1.26, -0.3), DK, M.Metal)
				mk(life, "CompHead", Vector3.new(0.5, 0.6, 0.5), comp * CFrame.new(0, 1.3, 0.45), Color3.fromRGB(120, 122, 120), M.Metal)
				mk(life, "CompWheel", Vector3.new(0.12, 0.5, 0.5), comp * CFrame.new(0.45, 0.25, 0.7), DK, M.Metal, CYL)
				mk(life, "CompWheel", Vector3.new(0.12, 0.5, 0.5), comp * CFrame.new(-0.45, 0.25, 0.7), DK, M.Metal, CYL)
				local ga = Instance.new("Attachment"); ga.Name = "HoseIn"; ga.Position = Vector3.new(0, 0, 0.2); ga.Axis = Vector3.new(0, 0, -1); ga.Parent = gun.GunBody
				local pa = Instance.new("Attachment"); pa.Parent = potOut; pa.WorldAxis = Vector3.new(0, -1, 0)
				local hose = cable(pa, ga, 1.2, 1.0); hose.Width0 = 0.07; hose.Width1 = 0.07; hose.Color = ColorSequence.new(Color3.fromRGB(120, 36, 30))
				local cOut = mk(life, "CompValve", Vector3.new(0.14, 0.14, 0.2), comp * CFrame.new(0, 0.6, 0.98), Color3.fromRGB(176, 146, 72), M.Metal)
				local ca = Instance.new("Attachment"); ca.Parent = cOut; ca.WorldAxis = Vector3.new(0, -1, 0)
				local pb = Instance.new("Attachment"); pb.Parent = potOut; pb.WorldAxis = Vector3.new(0, -1, 0)
				local air = cable(ca, pb, 0.8, -0.8); air.Width0 = 0.07; air.Width1 = 0.07
			end
			mk(life, "DropSheet", Vector3.new(3.4, 0.03, 4.6), at(MX - PZH - 2.2, STAND_TOP + 0.015, S(20) - 0.4), Color3.fromRGB(206, 198, 176), M.Fabric)
			local rng = Random.new(11)
			for k = 1, 9 do
				local d = rng:NextNumber(0.2, 0.55)
				mk(life, "PaintDrip", Vector3.new(0.01, d, d), at(MX - PZH - 2.2 + rng:NextNumber(-1.3, 1.3), STAND_TOP + 0.035, S(20) - 0.4 + rng:NextNumber(-2, 2)) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(232, 232, 224), M.SmoothPlastic, CYL)
			end
			for k = 0, 2 do mk(life, "PaintTin", Vector3.new(0.5, 0.45, 0.45), at(MX - STAND_H + 0.5 + k * 0.5, STAND_TOP + 0.25, S(20) + 2.6) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(150 + k * 30, 150 + k * 30, 140 + k * 30), M.Metal, CYL) end
		end

		-- 3. the finished T-34, parked across the end of the line with its test driver up in the turret hatch
		local src = SQ:FindFirstChild("TankPreviews") and SQ.TankPreviews:FindFirstChild("T34")
		if src then
			local m = src:Clone(); m.Name = "TestTank"
			-- (the same life size as every other vehicle in the works: display scale x layout scale)
			m:ScaleTo(m:GetScale() * 1.4 * LK)
			for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.Anchored = true; d.CanQuery = false; d.CanTouch = false; d.CanCollide = false end end
			m.Parent = life
			-- which way she faces: along the gun (the preview's Root doesn't follow the hull on every model)
			local c = m:GetBoundingBox().Position
			local barrel = m:FindFirstChild("Turret") and m.Turret:FindFirstChild("Barrel", true)
			local look = barrel and (barrel.Position - c) * Vector3.new(1, 0, 1) or Vector3.new(0, 0, -1)
			if look.Magnitude < 0.1 then look = Vector3.new(0, 0, -1) end
			local want = Vector3.new(-1, 0, 0)                 -- parked facing west, across the line end
			local ang = math.atan2(want.X, want.Z) - math.atan2(look.X, look.Z)
			m:PivotTo(CFrame.new(c) * CFrame.Angles(0, ang, 0) * CFrame.new(-c) * m:GetPivot())
			local lo = math.huge
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 0.95 then
					local h = d.Size / 2
					for _, cc in { Vector3.new(1, 1, 1), Vector3.new(-1, -1, -1), Vector3.new(1, -1, 1), Vector3.new(-1, -1, 1), Vector3.new(1, -1, -1), Vector3.new(-1, 1, -1), Vector3.new(1, 1, -1), Vector3.new(-1, 1, 1) } do
						lo = math.min(lo, d.CFrame:PointToWorldSpace(h * cc).Y)
					end
				end
			end
			c = m:GetBoundingBox().Position
			local spot = at(MX, FLOOR, S(31.3)).Position
			m:PivotTo(m:GetPivot() + Vector3.new(spot.X - c.X, spot.Y - lo, spot.Z - c.Z))
			local ground = CFrame.lookAt(spot, spot + want)
			m:SetAttribute("Rel", ground:ToObjectSpace(m:GetPivot()))
			m:SetAttribute("Park", spot)
			-- each road wheel's place in the ground frame, so it can be rolled as she drives
			for _, d in m:GetDescendants() do
				if d:IsA("BasePart") and d.Name == "Wheel" then d:SetAttribute("WG", ground:ToObjectSpace(d.CFrame)) end
			end
			-- exhaust smoke at the rear deck, dust off the tracks, the engine
			local _, size = m:GetBoundingBox()
			local function fx(name, off)
				local p = Instance.new("Part"); p.Name = name; p.Size = Vector3.one * 0.2; p.Transparency = 1; p.Anchored = true
				p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CFrame = ground * off; p.Parent = m
				return p
			end
			local L = math.max(size.X, size.Z)
			local NS, NSK = NumberSequence.new, NumberSequenceKeypoint.new
			for _, sx in { -0.9, 0.9 } do
				local e = fx("TTExhaust", CFrame.new(sx, 2.6, L * 0.42) * CFrame.Angles(math.rad(-60), 0, 0))
				local sm = Instance.new("ParticleEmitter"); sm.Name = "Exhaust"; sm.Rate = 0; sm.EmissionDirection = Enum.NormalId.Back
				sm.Lifetime = NumberRange.new(1.2, 2.2); sm.Speed = NumberRange.new(2, 3.5); sm.SpreadAngle = Vector2.new(15, 15); sm.Drag = 1.2
				sm.Acceleration = Vector3.new(0, 1.4, 0); sm.Rotation = NumberRange.new(0, 360); sm.RotSpeed = NumberRange.new(-40, 40)
				sm.Size = NS({ NSK(0, 0.4), NSK(1, 2.2) }); sm.Transparency = NS({ NSK(0, 0.5), NSK(1, 1) })
				sm.Color = ColorSequence.new(Color3.fromRGB(52, 50, 48), Color3.fromRGB(120, 118, 114)); sm.Parent = e
				local d = fx("TTDust", CFrame.new(sx * 2.4, 0.3, L * 0.45))
				local du = Instance.new("ParticleEmitter"); du.Name = "Dust"; du.Rate = 0; du.EmissionDirection = Enum.NormalId.Top
				du.Lifetime = NumberRange.new(1, 2); du.Speed = NumberRange.new(0.5, 1.5); du.SpreadAngle = Vector2.new(60, 60); du.Drag = 1
				du.Acceleration = Vector3.new(0, 0.4, 0); du.Rotation = NumberRange.new(0, 360)
				du.Size = NS({ NSK(0, 0.6), NSK(1, 2.4) }); du.Transparency = NS({ NSK(0, 0.7), NSK(1, 1) })
				du.Color = ColorSequence.new(Color3.fromRGB(150, 140, 120)); du.Parent = d
			end
			local snd = Instance.new("Sound"); snd.Name = "EngineSound"; snd.SoundId = "rbxassetid://81463666314251"; snd.Looped = true; snd.Volume = 0
			snd.RollOffMinDistance = 10; snd.RollOffMaxDistance = 120; snd.Parent = fx("TTEngine", CFrame.new(0, 1.5, L * 0.3))
			-- the test driver, head and shoulders out of the turret hatch
			local tur = m:FindFirstChild("Turret")
			local drv = mechanic(life, "TestDriver", 2)
			if drv and tur then
				-- (the hatch over the turret body, not the middle of its box: that includes the long gun)
				local body, best = nil, 0
				for _, d in tur:GetDescendants() do
					if d:IsA("BasePart") and d.Transparency < 0.9 and not d.Name:find("Barrel") and not d.Name:find("Gun") then
						if d.Name == "TurretBase" then body = d; break end
						local v = d.Size.X * d.Size.Y * d.Size.Z
						if v > best then best = v; body = d end
					end
				end
				local tc, ts = tur:GetBoundingBox()
				local hrp = drv:FindFirstChild("HumanoidRootPart")
				local top = tc.Position.Y + ts.Y / 2
				local hatch = tur:FindFirstChild("Hatch", true)
				local bc = hatch and hatch.Position or (body and body.Position) or tc.Position
				if hatch then top = hatch.Position.Y + hatch.Size.Y / 2 end
				-- head and shoulders out of the turret hatch
				local base = Vector3.new(bc.X, top - 1.15, bc.Z) - want * 0.2
				drv:PivotTo(CFrame.lookAt(base, base + want))
				if hrp then m:SetAttribute("DriverRel", ground:ToObjectSpace(hrp.CFrame)) end
			end
		end
	end

	-- the stores rack at the end of the fork truck's run
	do
		local pAt, ptotal = truckPath()
		local pe, pd = pAt(ptotal)
		local tE = at(pe.X, FLOOR, pe.Y, math.deg(math.atan2(-pd.X, -pd.Y)))
		storesRack(life, tE * CFrame.new(0, 0, -3.65 * TRUCK_S))
	end

	-- arc welders beside the medium line: each at a welding jig where two armour plates for a hull side are
	-- being joined (a 1940s sub-assembly: plates set up in a steel frame, strongbacks tacked across the seam).
	-- They replace the bare torches FactoryClient left on the hull sides. The arc itself runs in SetActive.
	local O = at(0, 0, 0).Position
	local spots = {}
	for _, w in f:GetChildren() do if w.Name == "Welder" and w:IsA("BasePart") then table.insert(spots, w.Position) end end
	table.sort(spots, function(a, b) return a.Z < b.Z end)
	local SEAM = FLOOR + 5.32   -- seam height (hall space): where a man's rod sits in the steady two-handed hold
	local PX = S(7) + 2.0       -- the plate face (hall x), two studs off the stand's edge, facing the aisle
	for i, spot in spots do
		for _, q in f:GetChildren() do
			if q:IsA("BasePart") and (q.Name == "Welder" or q.Name == "Torch" or q.Name == "Hose" or q.Name == "TrolleyBase" or q.Name == "GasBottle") and (q.Position - spot).Magnitude < 7 * LK then q:Destroy() end
		end
		local zc = spot.Z - O.Z
		-- the jig: two I-section uprights on base rails, a top beam, the plates
		local FR = Color3.fromRGB(70, 78, 72)
		local PL = Color3.fromRGB(78, 82, 86)
		for _, dz in { -2.65, 2.65 } do
			mk(life, "JigPost", Vector3.new(0.5, 6.6, 0.16), at(PX - 0.75, FLOOR + 3.3, zc + dz), FR, M.Metal)
			mk(life, "JigFlange", Vector3.new(0.08, 6.6, 0.5), at(PX - 0.53, FLOOR + 3.3, zc + dz), FR, M.Metal)
			mk(life, "JigFlange", Vector3.new(0.08, 6.6, 0.5), at(PX - 0.97, FLOOR + 3.3, zc + dz), FR, M.Metal)
			mk(life, "JigRail", Vector3.new(2.2, 0.3, 0.5), at(PX - 0.9, FLOOR + 0.15, zc + dz), FR, M.Metal)
		end
		mk(life, "JigTop", Vector3.new(0.5, 0.45, 5.8), at(PX - 0.75, FLOOR + 6.8, zc), FR, M.Metal)
		local lower = mk(life, "JigPlate", Vector3.new(0.4, SEAM - FLOOR - 0.6, 4.8), at(PX - 0.2, (SEAM + FLOOR + 0.6) / 2, zc), PL, M.Metal)
		local upper = mk(life, "JigPlate", Vector3.new(0.4, 1.4, 4.8), at(PX - 0.2, SEAM + 0.7, zc), PL:Lerp(Color3.new(0, 0, 0), 0.06), M.Metal)
		-- the bevelled joint between them, strongbacks across it, tack welds, a run already finished at one end
		mk(life, "JigSeam", Vector3.new(0.03, 0.1, 4.8), at(PX + 0.005, SEAM, zc), Color3.fromRGB(34, 34, 36), M.Metal)
		for _, dz in { -1.9, 1.9 } do
			mk(life, "Strongback", Vector3.new(0.14, 1.0, 0.24), at(PX + 0.07, SEAM, zc + dz), Color3.fromRGB(64, 66, 66), M.Metal)
			mk(life, "Wedge", Vector3.new(0.18, 0.2, 0.08), at(PX + 0.1, SEAM - 0.2, zc + dz + 0.16), Color3.fromRGB(90, 90, 86), M.Metal)
		end
		for _, dz in { -1.3, -0.95 } do mk(life, "TackWeld", Vector3.one * 0.14, at(PX + 0.03, SEAM, zc + dz), Color3.fromRGB(84, 80, 74), M.Metal, BALL) end
		for k = 0, 16 do mk(life, "ColdBead", Vector3.one * 0.15, at(PX + 0.03, SEAM, zc + 0.75 + k * 0.08), Color3.fromRGB(84, 80, 74), M.Metal, BALL) end
		-- chalk marks and the plate's number
		for _, c in { { 0, FLOOR + 3.6, -1.5 }, { 0, FLOOR + 2.8, 1.2 } } do mk(life, "Chalk", Vector3.new(0.01, 0.06, 0.7), at(PX + 0.005, c[2], zc + c[3]), Color3.fromRGB(230, 230, 220), M.SmoothPlastic) end
		local tag = mk(life, "PlateTag", Vector3.new(0.01, 0.5, 1.4), at(PX + 0.005, FLOOR + 2.2, zc - 1.2), Color3.fromRGB(78, 82, 86), M.SmoothPlastic)
		tag.Transparency = 1
		local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Right; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 50; g.LightInfluence = 1; g.Parent = tag
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1; t.Text = "HULL SIDE  L.H.  No." .. (40 + i * 3)
		t.Font = Enum.Font.SpecialElite; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(235, 235, 225); t.Parent = g

		local man = mechanic(life, "Welder" .. i, i + 1)
		if man then
			local rh = man:GetAttribute("RootH") or 3
			local p = (at(PX + 1.8, FLOOR + rh, zc + 1.2)).Position
			man:PivotTo(CFrame.lookAt(p, p + Vector3.new(-1, 0, 0)))
			-- electrode holder: insulated grip, copper jaws, a 14-inch stick rod
			local tools = inHand(man, "RightHand", {
				{ "HolderGrip", Vector3.new(0.14, 0.14, 0.5), CFrame.new(0, -0.2, -0.28), Color3.fromRGB(26, 24, 22), M.SmoothPlastic },
				{ "HolderJaw", Vector3.new(0.15, 0.12, 0.22), CFrame.new(0, -0.2, -0.62), Color3.fromRGB(150, 92, 52), M.Metal },
				{ "Electrode", Vector3.new(0.035, 0.035, 0.95), CFrame.new(0, -0.32, -1.18) * CFrame.Angles(math.rad(-16), 0, 0), Color3.fromRGB(128, 126, 120), M.Metal },
			})
			local setA, setB = weldingSet(life, at(PX + 3.9, FLOOR, zc + 3.3, 90))
			if tools.HolderGrip then
				local ha = Instance.new("Attachment"); ha.Name = "CableA"; ha.Position = Vector3.new(0, 0, 0.25); ha.Axis = Vector3.new(0, 0, -1); ha.Parent = tools.HolderGrip
				cable(setA, ha, 1.6, 1.4)
			end
			-- the earth lead clamped to the jig
			local clamp = mk(life, "EarthClamp", Vector3.new(0.34, 0.3, 0.18), at(PX - 0.75, FLOOR + 1.2, zc + 2.4), Color3.fromRGB(150, 92, 52), M.Metal)
			local ea = Instance.new("Attachment"); ea.Parent = clamp; ea.WorldAxis = Vector3.new(0, -1, 0)
			cable(setB, ea, 1.2, -0.8)
		end
	end
	-- the rest of the works' people and jobs (tally board, shift whistle, the light / heavy / assault-gun / artillery areas,
	-- the foreman, the upgrade weld and stencil): WorkshopExtras
	local okX, errX = pcall(function() require(SQ:WaitForChild("WorkshopExtras")).Build(f, at, life, W.Kit) end)
	if not okX then warn("[Workshop] extras: " .. tostring(errX)) end
	return life
end

-- ---------------- motion ----------------
local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end

-- a path of 2D points (x, z) in hall space -> position / heading at distance s
local function polyline(pts)
	local segs, total = {}, 0
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local l = (b - a).Magnitude
		table.insert(segs, { a = a, b = b, l = l, s0 = total })
		total += l
	end
	local function at(s)
		s = math.clamp(s, 0, total)
		for _, g in segs do
			if s <= g.s0 + g.l or g == segs[#segs] then
				local u = g.l > 0 and (s - g.s0) / g.l or 0
				return g.a:Lerp(g.b, u), (g.b - g.a).Unit
			end
		end
	end
	return at, total
end

truckPath = function()
	-- along the front of the hall, a rounded turn, down the aisle between the medium and heavy lines
	local pts = { Vector2.new(-62, 37) }
	local R, cx, cz = 5, 12, 32
	for a = 90, 0, -10 do table.insert(pts, Vector2.new(cx + math.cos(math.rad(a)) * R, cz + math.sin(math.rad(a)) * R)) end
	table.insert(pts, Vector2.new(17, -16))
	for i, p in pts do pts[i] = p * LK end
	return polyline(pts)
end

local running = {}
local HOOK_REL = setmetatable({}, { __mode = "k" })
function W.SetActive(f, on)
	local life = f and f:FindFirstChild("Life")
	if not life then return end
	if running[life] then running[life].alive = false; running[life] = nil end
	local snd = life:FindFirstChild("RadioSound", true)
	do
		local okX, errX = pcall(function() require(SQ:WaitForChild("WorkshopExtras")).SetActive(f, on, life, W.Kit) end)
		if not okX then warn("[Workshop] extras: " .. tostring(errX)) end
	end
	if not on then
		if snd then snd:Stop() end
		return
	end
	local state = { alive = true }
	running[life] = state
	local O = f:GetAttribute("Origin") or Vector3.new(0, 0, 2600)
	local function H(x, y, z) return O + Vector3.new(x, y, z) end
	local function vol()
		local pl = game.Players.LocalPlayer
		local g = pl:FindFirstChild("PlayerGui") and pl.PlayerGui:FindFirstChild("Garage")
		return (g and g:GetAttribute("Volume")) or 1
	end
	if snd then snd.Volume = 0.22 * vol(); if not snd.IsPlaying then snd:Play() end end

	-- ---- people: walk a loop of waypoints, stop at each job for a while ----
	-- (spots in the big hall; job spots sit a reach from the tank they work on. A waypoint's 6th value is the height
	-- of the floor under his feet there: the hull fitter climbs the steps onto the T-34's stand)
	local STAND_TOP = 1.6 * LK
	local T34L = S(2) - 3.05 * LK
	local STEP0, STEP1 = S(2) - 5 * LK - 2.8, S(2) - 5 * LK + 0.6
	local ROUTES = {
		-- the light-line fitter: up and down the aisle, stops at two of the jigs
		{ { S(-22), S(-26) }, { S(-41.5) + 1.1, S(-11), 11, 90, "Wrench" }, { S(-22), 0 }, { S(-22), S(24) }, { S(-41.5) + 1.1, S(27), 9, 90, "Wrench" }, { S(-22), S(14), 4, 180, "Inspect" } },
		-- the KV-1 fitter with the grinder
		{ { S(26.5), S(-14) }, { S(36.5) - 3.4 * LK - 1.9, S(1), 12, -90, "Grind" }, { S(26.5), S(14) }, { S(28.5), S(24), 5, -90, "Inspect" }, { S(26.5), S(6) } },
		-- the man who keeps going back to the radio, and up the steps to chisel at the T-34 hull
		{ { S(-30), BW(-37.4), 10, 0, "Radio" }, { S(-18), S(-28) }, { STEP0, S(-3) }, { STEP1, S(-3), nil, nil, nil, STAND_TOP },
			{ T34L - 1.3, S(-3), 11, -90, "Hammer", STAND_TOP }, { STEP1, S(-3), nil, nil, nil, STAND_TOP }, { STEP0, S(-3) }, { S(-14), S(-16) } },
	}
	-- every worker's pose is written here, once a frame (blending in / out of the walk)
	local workers = {}
	local poseConn
	poseConn = RunService.RenderStepped:Connect(function(dt)
		if not state.alive then poseConn:Disconnect() return end
		local now = os.clock()
		for _, R in workers do pcall(stepWorker, R, now) end
	end)
	for k = 1, 3 do
		local r = life:FindFirstChild("Mechanic" .. k)
		if r then
			task.spawn(function()
				local tr = {}           -- (no Roblox animation tracks: every movement is a Blender clip)
				local R = rigOf(r)
				R.rate = 1.1
				setJob(R, "Idle")
				workers[k] = R
				local tip = r:FindFirstChild("Chisel") and r.Chisel:FindFirstChild("Tip")
				local blow = tip and tip:FindFirstChild("BlowSparks")
				local hrp = r.HumanoidRootPart
				local rh = r:GetAttribute("RootH") or 3
				local route = ROUTES[k]
				local i = 1
				local pos = Vector3.new(route[1][1], route[1][6] or FLOOR, route[1][2])
				local disc = r:FindFirstChild("GrinderDisc")
				local pe = disc and disc:FindFirstChild("GrindSparks")
				local glow = disc and disc:FindFirstChild("GrindGlow")
				local function place(p, dir)
					hrp.CFrame = CFrame.lookAt(H(p.X, p.Y + rh, p.Z), H(p.X, p.Y + rh, p.Z) + Vector3.new(dir.X, 0, dir.Z))
				end
				local dir = Vector3.new(0, 0, 1)
				place(pos, dir)
				while state.alive and r.Parent do
					i = i % #route + 1
					local wp = route[i]
					local goal = Vector3.new(wp[1], wp[6] or FLOOR, wp[2])
					local d = goal - pos
					local len = d.Magnitude
					if tr.Idle then tr.Idle:Stop(0.25) end
					-- (straightens up out of the job pose as he sets off: the clips crossfade)
					setJob(R, "Walk")
					-- walking pace matched to the stride, so the planted foot doesn't slide
					local speed = WALK_SPEED_CLIP * R.rate
					local from, fromDir = pos, dir
					local t0 = os.clock()
					local T = len / speed
					while state.alive and os.clock() - t0 < T do
						local u = (os.clock() - t0) / T
						pos = from:Lerp(goal, u)
						-- turn into the walk over the first half second
						local flat = Vector3.new(d.X, 0, d.Z)
						local want = flat.Magnitude > 0.1 and flat.Unit or dir
						dir = fromDir:Lerp(want, smooth((os.clock() - t0) / 0.5))
						if dir.Magnitude < 0.05 then dir = want end
						place(pos, dir.Unit)
						RunService.RenderStepped:Wait()
					end
					pos = goal
					local wait = wp[3] or 0
					if wait <= 0 then setJob(R, "Idle") end
					if wait > 0 then
						-- turn to the job
						local fy = math.rad(wp[4] or 0)
						local face = Vector3.new(-math.sin(fy), 0, -math.cos(fy))
						local a = dir
						local t1 = os.clock()
						while state.alive and os.clock() - t1 < 0.6 do
							local v = a:Lerp(face, smooth((os.clock() - t1) / 0.6))
							if v.Magnitude > 0.05 then dir = v.Unit end
							place(pos, dir)
							RunService.RenderStepped:Wait()
						end
						dir = face; place(pos, dir)
						-- the job itself
						local job = wp[5] or "Inspect"
						if job == "Grind" and pe then
							-- bursts of grinding, short pauses between (the grinder lifts off the work)
							setJob(R, "Grind", false)
							local t2 = os.clock()
							task.wait(0.6)
							while state.alive and os.clock() - t2 < wait do
								setJob(R, "Grind", true)
								task.wait(0.3)
								pe.Rate = 140; if glow then glow.Brightness = 2.5 end
								task.wait(1.4 + math.random() * 1.4)
								pe.Rate = 0; if glow then glow.Brightness = 0 end
								setJob(R, "Grind", false)
								task.wait(1.2 + math.random() * 0.8)
							end
						elseif job == "Hammer" and blow then
							-- a spurt of sparks off the chisel at each blow (the clip's impact times)
							setJob(R, "Hammer")
							local L = clipLength("Hammer")
							local hits = (ANIMS.Hammer and ANIMS.Hammer.impacts) or { 0, 0.9, 1.8, 2.7 }
							local t2 = os.clock()
							while state.alive and os.clock() - t2 < wait do
								local cyc = (os.clock() - R.t0) % L
								local nextHit = L
								for _, h in hits do if h > cyc + 0.01 then nextHit = h break end end
								task.wait(nextHit - cyc)
								if state.alive and R.job == "Hammer" and os.clock() - t2 < wait + 0.1 then blow:Emit(6) end
							end
						else
							setJob(R, ANIMS[job] and job or "Inspect")
							task.wait(wait)
						end
					end
				end
				for _, t in tr do t:Stop(0) end
				if pe then pe.Rate = 0 end
			end)
		end
	end

	-- ---- the fork truck: takes the pallet from the stores door down to the rack, puts it up on the shelf,
	-- later takes it down again and brings it back. Wheels roll, the rear pair steers, the handwheel turns ----
	local truck = life:FindFirstChild("ForkTruck")
	local load = life:FindFirstChild("PalletLoad")
	if truck and load then
		task.spawn(function()
			local pathAt, total = truckPath()
			local sA, sB = 6, total
			local car = truck:FindFirstChild("Carriage")
			local driver = truck:FindFirstChild("Driver")
			local DR = driver and rigOf(driver)
			local dstate = { Steer = 0, Rev = false, Lever = false }
			if DR then setJob(DR, "Drive", dstate); table.insert(workers, DR) end
			local function yawAt(s) local _, d = pathAt(s); return math.atan2(-d.X, -d.Y) end
			local base = truck:GetAttribute("BaseCF") or truck:GetPivot()
			-- the wheels (each rolls about its own axle) and the handwheel, kept apart from the rigid body
			local wheels, hw = {}, {}
			for _, p in truck:GetDescendants() do
				if p:IsA("BasePart") then
					local wi = p:GetAttribute("WheelIdx")
					if wi then
						wheels[wi] = wheels[wi] or { parts = {} }
						table.insert(wheels[wi].parts, p)
						if p:GetAttribute("WheelC") then
							wheels[wi].c = p:GetAttribute("WheelC"); wheels[wi].r = p:GetAttribute("WheelR"); wheels[wi].steer = p:GetAttribute("Steer")
						end
					elseif p:GetAttribute("HandWheel") then
						table.insert(hw, p)
					end
				end
			end
			for _, w in wheels do
				w.c0 = CFrame.new((w.c or Vector3.zero) * TRUCK_S)
				w.rel = {}
				local wc = base * w.c0
				for _, p in w.parts do w.rel[p] = wc:ToObjectSpace(p.CFrame) end
			end
			local hwC = CFrame.new(Vector3.new(0, 3.05, -0.45) * TRUCK_S) * CFrame.Angles(math.rad(-30), 0, math.rad(90))
			local hwRel = {}
			for _, p in hw do hwRel[p] = (base * hwC):ToObjectSpace(p.CFrame) end
			local rel = {}
			for _, p in truck:GetDescendants() do
				if p:IsA("BasePart") and (p.Anchored or p.Name == "HumanoidRootPart") and not p:IsDescendantOf(car)
					and not p:GetAttribute("WheelIdx") and not p:GetAttribute("HandWheel") then
					rel[p] = base:ToObjectSpace(p.CFrame)
				end
			end
			local crel = {}
			for _, p in car:GetDescendants() do if p:IsA("BasePart") then crel[p] = base:ToObjectSpace(p.CFrame) end end
			local lrel = {}
			for _, p in load:GetDescendants() do if p:IsA("BasePart") then lrel[p] = base:ToObjectSpace(p.CFrame) end end
			local exhaust = truck:FindFirstChild("ExhaustCap") and truck.ExhaustCap:FindFirstChild("Exhaust")

			local lift = 0         -- the pallet's underside above the floor while it rides the forks
			local loaded = true
			local dist, lastS, steerA = 0, nil, 0
			local beam = truck:FindFirstChild("Headlamp") and truck.Headlamp:FindFirstChild("Beam")
			local function pose(s)
				local p, d = pathAt(s)
				local yaw = math.atan2(-d.X, -d.Y)
				local cf = CFrame.new(H(p.X, FLOOR, p.Y)) * CFrame.Angles(0, yaw, 0)
				if lastS then dist += s - lastS end
				lastS = s
				-- rear-wheel steer: the angle that keeps the back axle on the curve (wheelbase 2.7 x scale)
				local k = ((yawAt(s + 0.6) - yawAt(s - 0.6) + math.pi) % (2 * math.pi) - math.pi) / 1.2
				steerA += (-math.atan(2.7 * TRUCK_S * k) - steerA) * 0.2
				local parts, cfs = {}, {}
				for q, r in rel do table.insert(parts, q); table.insert(cfs, cf * r) end
				for _, w in wheels do
					local spin = -dist / ((w.r or 0.5) * TRUCK_S)
					local wcf = cf * w.c0 * CFrame.Angles(0, w.steer and steerA or 0, 0) * CFrame.Angles(spin, 0, 0)
					for q, r in w.rel do table.insert(parts, q); table.insert(cfs, wcf * r) end
				end
				local hcf = cf * hwC * CFrame.Angles(math.rad(-dstate.Steer * 110), 0, 0)
				for q, r in hwRel do table.insert(parts, q); table.insert(cfs, hcf * r) end
				local up = CFrame.new(0, lift, 0)
				for q, r in crel do table.insert(parts, q); table.insert(cfs, cf * up * r) end
				if loaded then for q, r in lrel do table.insert(parts, q); table.insert(cfs, cf * up * r) end end
				workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
				return cf
			end
			local function drive(s0, s1, speed)
				local T = math.abs(s1 - s0) / speed + 1.2
				local t0 = os.clock()
				dstate.Rev = s1 < s0
				if exhaust then exhaust.Rate = 7 end
				while state.alive and os.clock() - t0 < T do
					local u = (os.clock() - t0) / T
					local s = s0 + (s1 - s0) * smooth(u)
					pose(s)
					local ahead = (s1 > s0) and 2.5 or -2.5
					local dy = (yawAt(s + ahead) - yawAt(s) + math.pi) % (2 * math.pi) - math.pi
					local want = math.clamp(dy * 3 * (s1 > s0 and 1 or -1), -1, 1)
					dstate.Steer += (want - dstate.Steer) * 0.12
					RunService.RenderStepped:Wait()
				end
				pose(s1)
				dstate.Rev = false
				if exhaust then exhaust.Rate = 2 end
			end
			local function forks(to, s)
				dstate.Lever = true
				local from = lift
				local t0 = os.clock()
				local T = math.abs(to - from) / 0.9 + 0.2
				task.delay(T + 0.1, function() dstate.Lever = false end)
				while state.alive and os.clock() - t0 < T do
					lift = from + (to - from) * smooth((os.clock() - t0) / T)
					pose(s)
					RunService.RenderStepped:Wait()
				end
				lift = to; pose(s)
			end
			local TRAVEL, LOW = 0.9, SHELF - 0.2      -- carrying height; tines just clear of the front beam
			local IN = 4.6                            -- how far he backs off the rack
			local function pause(t) local t0 = os.clock(); while state.alive and os.clock() - t0 < t do task.wait(0.1) end end
			pose(sA)
			while state.alive and truck.Parent do
				if beam then beam.Brightness = (Lighting.ClockTime < 6.3 or Lighting.ClockTime > 18.2) and 2 or 0 end
				-- 1. lift the pallet off the floor at the stores door
				loaded = true
				forks(TRAVEL, sA)
				-- 2. down to the rack, raise it to the shelf, run in and set it down on the beams
				drive(sA, sB - IN, 4.2)
				forks(SHELF + 0.2, sB - IN)
				drive(sB - IN, sB, 1.1)
				forks(SHELF, sB)
				loaded = false
				forks(LOW, sB)
				drive(sB, sB - IN, 1.1)
				forks(0.35, sB - IN)
				pause(7)
				if not state.alive then break end
				-- 3. take it down again: forks under it, lift it off the beams, back out, lower to carry
				forks(LOW, sB - IN)
				drive(sB - IN, sB, 1.1)
				forks(SHELF, sB)
				loaded = true
				forks(SHELF + 0.2, sB)
				drive(sB, sB - IN, 1.1)
				forks(TRAVEL, sB - IN)
				-- 4. back to the stores in reverse and set it down on the floor
				drive(sB - IN, sA, 3.6)
				forks(0, sA)
				loaded = false
				drive(sA, sA - 5, 2.5)
				forks(0.35, sA - 5)
				pause(5)
				if not state.alive then break end
				forks(0, sA - 5)
				drive(sA - 5, sA, 2.5)
			end
		end)
	end

	-- ---- the arc welders: the rod run along a seam on the hull side in slow passes, the arc crackling blue-white,
	-- spatter and fume coming off it, the bead glowing and cooling behind; between runs the hood comes up ----
	local function welderLoop(r)
		local R = rigOf(r); R.rate = 1
		local wst = { sweep = 0 }
		setJob(R, "Weld", wst)
		table.insert(workers, R)
		local hrp = r:FindFirstChild("HumanoidRootPart")
		local rod = r:FindFirstChild("Electrode")
		local shell = r:FindFirstChild("HoodShell")
		local hinge = shell and shell:FindFirstChild("HoodHinge")
		local hinge0 = hinge and hinge.C0
		if not (hrp and rod) then return end
		local function hood(a) if hinge then hinge.C0 = hinge0 * CFrame.Angles(math.rad(a), 0, 0) end end
		local function flip(a0, a1, T)
			local t0 = os.clock()
			while state.alive and os.clock() - t0 < T do hood(a0 + (a1 - a0) * smooth((os.clock() - t0) / T)); RunService.RenderStepped:Wait() end
			hood(a1)
		end
		local function frames(n) for _ = 1, n do RunService.RenderStepped:Wait() end end
		local function pause(t) local t0 = os.clock(); while state.alive and os.clock() - t0 < t do task.wait(0.1) end end
		local function tipPos() return (rod.CFrame * CFrame.new(0, 0, -rod.Size.Z / 2)).Position end
		frames(4)
		-- the plate in front of him (tank parts nearby, queryable just for this)
		local near, was = {}, {}
		local spot = hrp.Position
		for _, d in life:GetChildren() do
			if d.Name == "JigPlate" and (d.Position - spot).Magnitude < 10 then table.insert(near, d) end
		end
		for _, d in near do was[d] = d.CanQuery; d.CanQuery = true end
		local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = near
		local fwd = hrp.CFrame.LookVector
		local function hit(p) return workspace:Raycast(p - fwd * 1.5, fwd * 5, rp) end
		-- step up to the work so the rod just touches the plate (never onto the stand)
		local h0 = hit(tipPos())
		if h0 then
			local sh = (h0.Position - fwd * 0.06) - tipPos()
			sh = Vector3.new(sh.X, 0, sh.Z)
			if sh.Magnitude > 1.2 then sh = sh.Unit * 1.2 end
			hrp.CFrame += sh
			frames(4)
		end
		local pts = {}
		for k = 0, 8 do
			wst.sweep = -14 + k * 3.5
			frames(3)
			local hh = hit(tipPos())
			pts[k + 1] = hh and { p = hh.Position + hh.Normal * 0.02, n = hh.Normal } or { p = tipPos(), n = -fwd }
		end
		for d, v in was do d.CanQuery = v end
		wst.sweep = -14
		-- the run follows the joint line, level (the rod's sweep isn't quite flat)
		local seamY
		for _, d in life:GetChildren() do
			if d.Name == "JigSeam" and (d.Position - spot).Magnitude < 10 then seamY = d.Position.Y end
		end
		if seamY then for _, q in pts do q.p = Vector3.new(q.p.X, seamY, q.p.Z) end end

		-- the arc and everything coming off it
		local ap = Instance.new("Part"); ap.Name = "ArcPoint"; ap.Size = Vector3.one * 0.1; ap.Transparency = 1; ap.Anchored = true
		ap.CanCollide = false; ap.CanQuery = false; ap.CanTouch = false; ap.CFrame = CFrame.new(pts[1].p); ap.Parent = life
		local core = mk(life, "ArcCore", Vector3.one * 0.2, ap.CFrame, Color3.fromRGB(215, 232, 255), M.Neon, BALL)
		core.CastShadow = false; core.Transparency = 1
		local light = Instance.new("PointLight"); light.Range = 16; light.Color = Color3.fromRGB(180, 205, 255); light.Shadows = true; light.Brightness = 0; light.Parent = ap
		local function emitter(name, props)
			local e = Instance.new("ParticleEmitter"); e.Name = name; e.Rate = 0; e.LightInfluence = 0
			for k, v in props do e[k] = v end
			e.Parent = ap
			return e
		end
		local NS, NSK = NumberSequence.new, NumberSequenceKeypoint.new
		local glow = emitter("ArcGlow", { LightEmission = 1, Lifetime = NumberRange.new(0.05, 0.1), Speed = NumberRange.new(0),
			Size = NS({ NSK(0, 0.9), NSK(1, 1.6) }), Transparency = NS({ NSK(0, 0.25), NSK(1, 1) }), Color = ColorSequence.new(Color3.fromRGB(200, 222, 255)),
			ZOffset = 0.4, Rotation = NumberRange.new(0, 360) })
		local spat = emitter("ArcSpatter", { LightEmission = 1, Lifetime = NumberRange.new(0.25, 0.7), Speed = NumberRange.new(4, 11),
			SpreadAngle = Vector2.new(75, 75), Acceleration = Vector3.new(0, -32, 0), Drag = 0.6, EmissionDirection = Enum.NormalId.Front,
			Size = NS({ NSK(0, 0.06), NSK(1, 0.015) }), Color = ColorSequence.new(Color3.fromRGB(255, 240, 190), Color3.fromRGB(255, 130, 40)),
			Orientation = Enum.ParticleOrientation.VelocityParallel, Squash = NS(-1.4) })
		local drops = emitter("ArcDrops", { LightEmission = 1, Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(0.5, 2),
			SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(0, -40, 0), EmissionDirection = Enum.NormalId.Front,
			Size = NS(0.06), Color = ColorSequence.new(Color3.fromRGB(255, 170, 70)) })
		local fume = emitter("ArcFume", { LightEmission = 0, LightInfluence = 1, Lifetime = NumberRange.new(1.8, 3), Speed = NumberRange.new(0.3, 0.9),
			SpreadAngle = Vector2.new(30, 30), Acceleration = Vector3.new(0, 1.6, 0), Drag = 0.5, EmissionDirection = Enum.NormalId.Top,
			Size = NS({ NSK(0, 0.2), NSK(1, 1.6) }), Transparency = NS({ NSK(0, 0.6), NSK(1, 1) }), Color = ColorSequence.new(Color3.fromRGB(170, 170, 165)),
			RotSpeed = NumberRange.new(-30, 30), Rotation = NumberRange.new(0, 360) })
		local snd = Instance.new("Sound"); snd.Name = "ArcSound"; snd.SoundId = "rbxassetid://132585245765788"; snd.Looped = true; snd.Volume = 0
		snd.RollOffMinDistance = 6; snd.RollOffMaxDistance = 45; snd.Parent = ap
		local arcOn = false
		local function setArc(on)
			arcOn = on
			glow.Rate = on and 45 or 0; spat.Rate = on and 55 or 0; drops.Rate = on and 7 or 0; fume.Rate = on and 9 or 0
			if on then snd.Volume = 0.28 * vol(); if not snd.IsPlaying then snd:Play() end else snd:Stop() end
		end
		-- the bead: laid along the seam, white-hot at the arc, cooling through orange and dull red to grey slag
		local beads = {}
		local N = 14
		local fl
		fl = RunService.RenderStepped:Connect(function()
			if not state.alive or not r.Parent then
				fl:Disconnect(); snd:Stop(); light.Brightness = 0; core.Transparency = 1
				for _, e in { glow, spat, drops, fume } do e.Rate = 0 end
				return
			end
			if arcOn then
				local k = math.random()
				light.Brightness = 1.5 + k * 3.5
				core.Transparency = k < 0.12 and 0.85 or 0
				core.Size = Vector3.one * (0.14 + k * 0.14)
				core.CFrame = ap.CFrame
			else
				light.Brightness = 0; core.Transparency = 1
			end
			local now = os.clock()
			for _, b in beads do
				local age = now - b.t
				if age < 3.8 then
					b.p.Material = M.Neon
					b.p.Color = age < 0.3 and Color3.fromRGB(255, 244, 220)
						or Color3.fromRGB(255, 150, 60):Lerp(Color3.fromRGB(110, 26, 8), math.clamp((age - 0.3) / 3.5, 0, 1))
				elseif not b.cold then
					b.cold = true; b.p.Material = M.Metal; b.p.Color = Color3.fromRGB(84, 80, 74)
				end
			end
		end)
		local dir = 1
		while state.alive and r.Parent do
			setJob(R, "Weld", wst)
			pause(0.7)
			if not state.alive then break end
			setArc(true)
			local T = 7 + math.random() * 2
			local t0 = os.clock()
			local lastBi
			while state.alive and os.clock() - t0 < T do
				local u = (os.clock() - t0) / T
				local v = dir > 0 and u or 1 - u
				wst.sweep = -14 + 28 * v
				local fi = v * 8 + 1
				local i0 = math.clamp(math.floor(fi), 1, 8)
				local fr = math.clamp(fi - i0, 0, 1)
				local a, b = pts[i0], pts[i0 + 1]
				local p = a.p:Lerp(b.p, fr)
				local n = a.n:Lerp(b.n, fr); n = n.Magnitude > 0.01 and n.Unit or -fwd
				ap.CFrame = CFrame.lookAt(p, p + n)
				local bi = math.clamp(math.floor(v * N) + 1, 1, N)
				if bi ~= lastBi then
					lastBi = bi
					local bd = beads[bi]
					if not bd then
						bd = { p = mk(life, "WeldBead", Vector3.one * 0.15, CFrame.new(p - n * 0.02), Color3.fromRGB(255, 244, 220), M.Neon, BALL) }
						bd.p.CastShadow = false
						beads[bi] = bd
					end
					bd.t = os.clock(); bd.cold = false
				end
				RunService.RenderStepped:Wait()
			end
			setArc(false)
			dir = -dir
			pause(0.8)
			if not state.alive then break end
			-- lifts the hood to look at the run, then a nod snaps it down again
			flip(0, 105, 0.35)
			setJob(R, "Inspect")
			pause(3 + math.random() * 1.5)
			setJob(R, "Weld", wst)
			pause(0.6)
			flip(105, 0, 0.22)
		end
		setArc(false)
	end
	for _, r in life:GetChildren() do
		if r:IsA("Model") and r.Name:match("^Welder%d") then task.spawn(welderLoop, r) end
	end

	-- ---- the overhead crane: the operator in his cab runs the bridge and trolley, the slinger hooks on and walks
	-- the load along on a tag line. Four jobs round and round: the turret from its cradle onto the T-34 hull (a
	-- test fit), the engine from its blocks to the run-up stand (it's started up), the turret back, the engine back ----
	local bridge, hoist, cable = f:FindFirstChild("CraneBridge"), f:FindFirstChild("Hoist"), f:FindFirstChild("Cable")
	local cload = f:FindFirstChild("CraneLoad")
	local eng = life:FindFirstChild("CraneEngine")
	local hookM = life:FindFirstChild("HookBlock")
	if bridge and hoist and cable and cload and eng and hookM and cload:GetAttribute("HullSeat") then
		task.spawn(function()
			local function pause(t) local t0 = os.clock(); while state.alive and os.clock() - t0 < t do task.wait(0.1) end end
			local b0, h0 = bridge.CFrame, hoist.CFrame
			local hoistBottom = h0.Position.Y - hoist.Size.Y / 2
			local cabRel = {}
			for _, p in life:GetChildren() do
				if p:IsA("BasePart") and p.Name:sub(1, 3) == "Cab" then cabRel[p] = b0:ToObjectSpace(p.CFrame) end
			end
			local op = life:FindFirstChild("CraneOp")
			local opHrp = op and op:FindFirstChild("HumanoidRootPart")
			local opRel = opHrp and b0:ToObjectSpace(opHrp.CFrame)
			local ostate = { Steer = 0, Rev = false, Lever = false }
			if op then local OR = rigOf(op); setJob(OR, "Drive", ostate); table.insert(workers, OR) end
			local K0 = hookM:GetAttribute("K0")
			-- (the hook block's shape is taken once, while it still hangs where it was built: measured again on a later
			-- visit it would carry wherever the last visit left it, and the hook would wander off further every time)
			local hrel = HOOK_REL[hookM]
			if not hrel then
				hrel = {}
				for _, p in hookM:GetDescendants() do if p:IsA("BasePart") then hrel[p] = K0:ToObjectSpace(p.CFrame) end end
				HOOK_REL[hookM] = hrel
			end
			local slings, ropes = {}, {}
			for _, d in life:GetDescendants() do
				if d:IsA("Beam") and d.Name == "Sling" then table.insert(slings, d) end
				if d:IsA("Beam") and d.Name == "TagLine" then table.insert(ropes, d) end
			end
			local bell = hookM.Parent:FindFirstChild("CabBell") and hookM.Parent.CabBell:FindFirstChild("BellSound")

			local BZ, TX, HY = b0.Position.Z, h0.Position.X, K0.Position.Y
			local sway, swayV = Vector3.zero, Vector3.zero
			local lastP, lastV = Vector3.new(TX, 0, BZ), Vector3.zero
			local carried, carriedOff
			local function hookCF() return CFrame.new(TX + sway.X, HY, BZ + sway.Z) end
			local conn
			conn = RunService.RenderStepped:Connect(function(dt)
				if not state.alive then conn:Disconnect() return end
				dt = math.min(dt, 0.1)
				-- the hook swings a little behind the trolley's starts and stops, and settles (damped pendulum)
				local p = Vector3.new(TX, 0, BZ)
				local v = dt > 0 and (p - lastP) / dt or Vector3.zero
				local acc = dt > 0 and (v - lastV) / dt or Vector3.zero
				lastP, lastV = p, v
				local k = 26 / math.max(2, hoistBottom - HY)
				swayV += (-acc * 0.3 - sway * k - swayV * 1.1) * dt
				sway += swayV * dt
				sway = Vector3.new(math.clamp(sway.X, -0.7, 0.7), 0, math.clamp(sway.Z, -0.7, 0.7))
				local parts, cfs = {}, {}
				local bcf = b0 + Vector3.new(0, 0, BZ - b0.Position.Z)
				table.insert(parts, bridge); table.insert(cfs, bcf)
				for q, r in cabRel do table.insert(parts, q); table.insert(cfs, bcf * r) end
				table.insert(parts, hoist); table.insert(cfs, CFrame.new(TX, h0.Position.Y, BZ) * h0.Rotation)
				local K = hookCF()
				for q, r in hrel do table.insert(parts, q); table.insert(cfs, K * r) end
				local top, bot = Vector3.new(TX, hoistBottom, BZ), K.Position
				cable.Size = Vector3.new(cable.Size.X, math.max(0.3, (top - bot).Magnitude), cable.Size.Z)
				table.insert(parts, cable); table.insert(cfs, CFrame.lookAt((top + bot) / 2, bot) * CFrame.Angles(math.rad(90), 0, 0))
				workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged)
				if opHrp then opHrp.CFrame = bcf * opRel end
				if carried then carried:PivotTo(K * carriedOff) end
			end)
			local function ease(T, set)
				local t0 = os.clock()
				while state.alive and os.clock() - t0 < T do set(smooth((os.clock() - t0) / T)); RunService.RenderStepped:Wait() end
				set(1)
			end
			-- bridge and trolley together; the warning bell as the bridge sets off
			local function travel(x, z)
				local dz, dx = math.abs(z - BZ), math.abs(x - TX)
				if dz < 0.05 and dx < 0.05 then return end
				if bell and dz > 3 then
					task.spawn(function() for _ = 1, 3 do if not state.alive then break end bell.Volume = 0.22 * vol(); bell:Play(); task.wait(0.6) end end)
					pause(0.8)
				end
				local z0, x0 = BZ, TX
				ostate.Steer = (z > z0) and 0.12 or -0.12      -- (a nudge on the controller handles)
				ease(math.max(1.5 * dz / 2.9, 1.5 * dx / 1.3) + 0.6, function(u) BZ = z0 + (z - z0) * u; TX = x0 + (x - x0) * u end)
				ostate.Steer = 0
			end
			local function hoistTo(y, speed)
				local y0 = HY
				if math.abs(y - y0) < 0.02 then return end
				ease(math.abs(y - y0) / (speed or 1.1) + 0.4, function(u) HY = y0 + (y - y0) * u end)
			end
			local function attach(load)
				carried = load; carriedOff = hookCF():ToObjectSpace(load:GetPivot())
				for _, b in slings do b.Enabled = b:GetAttribute("For") == load.Name end
			end
			local function detach() carried = nil; for _, b in slings do b.Enabled = false end end
			local function rope(load, on) for _, r in ropes do r.Enabled = on and r:GetAttribute("For") == load.Name end end

			-- the slinger: walks a lane down the left of the line, steps in to each job
			local sl = life:FindFirstChild("Slinger")
			local SR = sl and rigOf(sl)
			local shrp = sl and sl:FindFirstChild("HumanoidRootPart")
			local srh = sl and sl:GetAttribute("RootH") or 3
			if SR then SR.rate = 1.1; setJob(SR, "Inspect"); table.insert(workers, SR) end
			local LANE = S(-5.8)
			local SPOT = {
				Cradle = { lane = S(-36) + 3.6, x = S(5) - 3.6, z = S(-36) + 3.6, face = Vector3.new(1, 0, -1).Unit },
				Engine = { lane = S(-36), x = S(-1) - 2.8, z = S(-36), face = Vector3.new(1, 0, 0) },
				Hull = { lane = S(-9), x = S(2) - 5 * LK - 2.2, z = S(-9), face = Vector3.new(1, 0, 1).Unit },
				Stand = { lane = S(-13), x = S(2) - 1.2 * LK - 1.4, z = S(-13), face = Vector3.new(1, 0, 0) },
			}
			local cur = SPOT.Cradle
			local spos = Vector3.new(cur.x, 0, cur.z)
			local sdir = cur.face
			local sBusy = false
			local function splace() if shrp then shrp.CFrame = CFrame.lookAt(H(spos.X, FLOOR + srh, spos.Z), H(spos.X, FLOOR + srh, spos.Z) + sdir) end end
			local function walkTo(goal)
				local d = goal - spos
				local len = d.Magnitude
				if len < 0.05 then return end
				setJob(SR, "Walk")
				local speed = WALK_SPEED_CLIP * SR.rate
				local from, fromDir = spos, sdir
				local t0 = os.clock()
				local T = len / speed
				while state.alive and os.clock() - t0 < T do
					spos = from:Lerp(goal, (os.clock() - t0) / T)
					local v = fromDir:Lerp(d.Unit, smooth((os.clock() - t0) / 0.4))
					if v.Magnitude > 0.05 then sdir = v.Unit end
					splace(); RunService.RenderStepped:Wait()
				end
				spos = goal; splace()
			end
			local function go(spot)
				if not SR or spot == cur then return end
				sBusy = true
				task.spawn(function()
					walkTo(Vector3.new(LANE, 0, cur.lane))
					walkTo(Vector3.new(LANE, 0, spot.lane))
					walkTo(Vector3.new(spot.x, 0, spot.z))
					local a, b = sdir, spot.face
					local t1 = os.clock()
					while state.alive and os.clock() - t1 < 0.5 do
						local v = a:Lerp(b, smooth((os.clock() - t1) / 0.5)); if v.Magnitude > 0.05 then sdir = v.Unit end
						splace(); RunService.RenderStepped:Wait()
					end
					sdir = b; splace()
					setJob(SR, "Inspect")
					cur = spot
					sBusy = false
				end)
			end
			local function waitSlinger() while state.alive and sBusy do task.wait(0.1) end end
			local function sjob(j) if SR then setJob(SR, j) end end

			local SLING = 1.6 * LK
			local TH = hookM:GetAttribute("Throat") or 1.8
			local EMPTY = O.Y + 15.5 * LK
			local function hookOver(seatY, lugT) return seatY + lugT + SLING + TH end
			-- one job: pick the load up at 'from', set it down at 'to'
			local function job(load, from, to, spFrom, spTo, lugT, liftTo)
				go(spFrom)
				hoistTo(EMPTY)
				travel(from.X, from.Z)
				waitSlinger()
				if not state.alive then return end
				hoistTo(hookOver(from.Y, lugT) + 0.7, 1.4)
				hoistTo(hookOver(from.Y, lugT), 0.35)
				sjob("GrindRest")            -- hooking the slings on
				pause(2.2)
				attach(load)
				sjob("Inspect")
				hoistTo(hookOver(from.Y, lugT) + 0.5, 0.25)   -- takes the weight
				pause(0.6)
				hoistTo(liftTo + lugT + SLING + TH, 1.1)
				rope(load, true)
				go(spTo)
				travel(to.X, to.Z)
				waitSlinger()
				if not state.alive then return end
				sjob("GrindRest")            -- steadying it in on the tag line
				hoistTo(hookOver(to.Y, lugT) + 0.6, 1.0)
				hoistTo(hookOver(to.Y, lugT), 0.22)
				rope(load, false)
				pause(1.2)
				detach()
				sjob("Inspect")
				pause(1.2)
				hoistTo(EMPTY, 1.2)
			end
			local function runUp(t)
				local snd = eng:FindFirstChild("RunSound", true)
				local smokes = {}
				for _, e in eng:GetDescendants() do if e:IsA("ParticleEmitter") and e.Name == "RunSmoke" then table.insert(smokes, e) end end
				pause(1.5)
				if snd then snd.Volume = 0.3 * vol(); snd:Play() end
				for _, e in smokes do e:Emit(14); e.Rate = 10 end     -- a black cough as it catches, then a steady haze
				local base = eng:GetPivot()
				local t0 = os.clock()
				while state.alive and os.clock() - t0 < t do
					eng:PivotTo(base * CFrame.new((math.random() - 0.5) * 0.025, (math.random() - 0.5) * 0.015, 0))
					RunService.RenderStepped:Wait()
				end
				eng:PivotTo(base)
				for _, e in smokes do e.Rate = 0 end
				if snd then snd:Stop() end
			end
			local TC, THull = cload:GetAttribute("CradleSeat"), cload:GetAttribute("HullSeat")
			local ES, ET = eng:GetAttribute("Store"), eng:GetAttribute("Stand")
			local LT, LE = cload:GetAttribute("LugTop") or 1.4, eng:GetAttribute("LugTop") or 2.33
			local LIFT_T, LIFT_E = O.Y + 10.2 * LK, O.Y + 10.6 * LK
			while state.alive and bridge.Parent do
				job(cload, TC, THull, SPOT.Cradle, SPOT.Hull, LT, LIFT_T)       -- the turret onto the hull
				pause(2)
				job(eng, ES, ET, SPOT.Engine, SPOT.Stand, LE, LIFT_E)           -- the engine to the run-up stand
				if not state.alive then break end
				runUp(10)
				job(cload, THull, TC, SPOT.Hull, SPOT.Cradle, LT, LIFT_T)       -- the turret back to its cradle
				job(eng, ET, ES, SPOT.Stand, SPOT.Engine, LE, LIFT_E)           -- the engine back on its blocks
				pause(3)
			end
		end)
	end

	-- ---- the medium line stations ----
	local function waitT(t) local t0 = os.clock(); while state.alive and os.clock() - t0 < t do task.wait(0.1) end end
	-- the running-gear fitter: spanner on the bogie bolts, now and then he sits back to look
	local fit = life:FindFirstChild("Fitter")
	if fit then
		task.spawn(function()
			local R = rigOf(fit); R.rate = 1
			table.insert(workers, R)
			while state.alive and fit.Parent do
				setJob(R, "Wrench"); waitT(14 + math.random() * 8)
				setJob(R, "Inspect"); waitT(3 + math.random() * 2)
			end
		end)
	end
	-- the sprayer: even passes along the hull side, gun on, gun off, a step back to look at the coat
	local pnt = life:FindFirstChild("Painter")
	if pnt then
		task.spawn(function()
			local R = rigOf(pnt); R.rate = 1
			local pst = { sweep = 0 }
			setJob(R, "Weld", pst)
			table.insert(workers, R)
			local tip = pnt:FindFirstChild("SprayTip", true)
			local mist = tip and tip:FindFirstChild("SprayMist")
			local haze = tip and tip:FindFirstChild("SprayHaze")
			local dir = 1
			local n = 0
			while state.alive and pnt.Parent do
				setJob(R, "Weld", pst)
				waitT(0.6)
				if mist then mist.Rate = 140 end
				if haze then haze.Rate = 6 end
				local T = 3.6
				local t0 = os.clock()
				while state.alive and os.clock() - t0 < T do
					local u = (os.clock() - t0) / T
					pst.sweep = (dir > 0 and -20 + 40 * u) or (20 - 40 * u)
					RunService.RenderStepped:Wait()
				end
				if mist then mist.Rate = 0 end
				if haze then haze.Rate = 0 end
				dir = -dir
				n += 1
				if n % 4 == 0 then setJob(R, "Inspect"); waitT(3.5) else waitT(0.5) end
			end
		end)
	end
	-- the finished T-34: every few minutes the test driver starts her up and takes her out of the middle door for a
	-- run up the yard, turns on the spot and brings her back. (It waits for the fork truck to be well clear before
	-- crossing the truck's lane.)
	local tt = life:FindFirstChild("TestTank")
	if tt and tt:GetAttribute("Rel") then
		task.spawn(function()
			local rel = tt:GetAttribute("Rel")
			local park = tt:GetAttribute("Park")
			local drv = life:FindFirstChild("TestDriver")
			local dhrp = drv and drv:FindFirstChild("HumanoidRootPart")
			local drel = tt:GetAttribute("DriverRel")
			if drv then local R = rigOf(drv); setJob(R, "Idle"); table.insert(workers, R) end
			local exh, dust = {}, {}
			for _, d in tt:GetDescendants() do
				if d:IsA("ParticleEmitter") and d.Name == "Exhaust" then table.insert(exh, d) end
				if d:IsA("ParticleEmitter") and d.Name == "Dust" then table.insert(dust, d) end
			end
			local eng = tt:FindFirstChild("EngineSound", true)
			local Y = park.Y
			local pos2 = Vector2.new(park.X - O.X, park.Z - O.Z)      -- hall x, z
			local yaw = math.atan2(1, 0)                               -- facing west
			local pitch = 0
			-- road wheels: each side rolls by how far its track has gone (opposite ways in a neutral turn)
			local wheels, halfW = {}, 0
			for _, d in tt:GetDescendants() do
				local wg = d:IsA("BasePart") and d.Name == "Wheel" and d:GetAttribute("WG")
				if wg then
					table.insert(wheels, { p = d, wg = wg, r = math.max(0.1, d.Size.Y / 2), side = wg.Position.X > 0 and 1 or -1 })
					halfW = math.max(halfW, math.abs(wg.Position.X))
				end
			end
			local distL, distR, lastYaw = 0, 0, yaw
			local wparts, wcfs = {}, {}
			local function put(fwd)
				local g = CFrame.new(O.X + pos2.X, Y, O.Z + pos2.Y) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(pitch, 0, 0)
				tt:PivotTo(g * rel)
				if dhrp and drel then dhrp.CFrame = g * drel end
				local dy = (yaw - lastYaw + math.pi) % (2 * math.pi) - math.pi
				lastYaw = yaw
				distR += (fwd or 0) + halfW * dy
				distL += (fwd or 0) - halfW * dy
				table.clear(wparts); table.clear(wcfs)
				for _, w in wheels do
					local a = -(w.side > 0 and distR or distL) / w.r
					table.insert(wparts, w.p)
					table.insert(wcfs, g * CFrame.new(w.wg.Position) * CFrame.Angles(a, 0, 0) * w.wg.Rotation)
				end
				if #wparts > 0 then workspace:BulkMoveTo(wparts, wcfs, Enum.BulkMoveMode.FireCFrameChanged) end
			end
			local function engine(on, idle)
				for _, e in exh do e.Rate = on and (idle and 4 or 12) or 0 end
				if eng then
					if on then eng.Volume = (idle and 0.25 or 0.4) * vol(); eng.PlaybackSpeed = idle and 0.9 or 1.1; if not eng.IsPlaying then eng:Play() end
					else eng:Stop() end
				end
			end
			local function truckClear()
				local ft = life:FindFirstChild("ForkTruck")
				local c = ft and ft:FindFirstChild("Chassis")
				if not c then return true end
				local p = c.Position - O
				return p.Z < S(-8) or p.X < S(-40)
			end
			local function turnTo(y1, rate)
				local y0 = yaw
				local d = (y1 - y0 + math.pi) % (2 * math.pi) - math.pi
				local T = math.abs(d) / math.rad(rate or 22) + 0.3
				local t0 = os.clock()
				for _, e in dust do e.Rate = 5 end
				while state.alive and os.clock() - t0 < T do yaw = y0 + d * smooth((os.clock() - t0) / T); put(); RunService.RenderStepped:Wait() end
				yaw = y0 + d; put()
				for _, e in dust do e.Rate = 0 end
			end
			local function run(pts, speed, dustOn)
				local at2, total = polyline(pts)
				local T = total / speed + 2
				local t0 = os.clock()
				local lastS = 0
				for _, e in dust do e.Rate = dustOn and 10 or 0 end
				while state.alive and os.clock() - t0 < T do
					local u = (os.clock() - t0) / T
					local s2 = total * smooth(u)
					local p, d = at2(s2)
					pos2 = p
					yaw = math.atan2(-d.X, -d.Y)
					-- the hull squats back as she pulls away and dips as she stops
					local a = (s2 - lastS)
					lastS = s2
					pitch = math.clamp(-(u < 0.15 and (0.15 - u) or 0) * 0.15 + (u > 0.85 and (u - 0.85) or 0) * 0.15, -0.03, 0.03)
					put(a)
					RunService.RenderStepped:Wait()
				end
				pitch = 0; put()
				for _, e in dust do e.Rate = 0 end
			end
			put()
			local OUT = { Vector2.new(2, 31.3), Vector2.new(2, 46) }
			for a = 165, 90, -15 do table.insert(OUT, Vector2.new(8 + math.cos(math.rad(a)) * 6, 46 + math.sin(math.rad(a)) * 6)) end
			table.insert(OUT, Vector2.new(78, 52))
			for i, p in OUT do OUT[i] = p * LK end
			local BACK = {}
			for k = #OUT, 1, -1 do table.insert(BACK, OUT[k]) end
			waitT(20 + math.random() * 20)
			while state.alive and tt.Parent do
				-- start up: a cough of black smoke, then a steady idle
				engine(true, true)
				for _, e in exh do e:Emit(10) end
				waitT(4)
				turnTo(math.atan2(0, -1))                -- face the door
				while state.alive and not truckClear() do task.wait(0.3) end
				engine(true, false)
				run(OUT, 3.6, false)
				engine(true, true)
				waitT(1)
				turnTo(yaw + math.pi, 26)                -- turns on the spot out in the yard
				waitT(2)
				engine(true, false)
				local BACK1 = {}
				for k = 1, #BACK - 1 do table.insert(BACK1, BACK[k]) end
				run(BACK1, 3.6, false)
				engine(true, true)
				while state.alive and not truckClear() do task.wait(0.3) end
				engine(true, false)
				run({ BACK[#BACK - 1], BACK[#BACK] }, 2.4, false)
				engine(true, true)
				turnTo(math.atan2(1, 0))                 -- back across the line end
				waitT(3)
				engine(false)
				waitT(110 + math.random() * 60)
			end
		end)
	end

	-- ---- night: the work lamps come on ----
	task.spawn(function()
		while state.alive do
			local dark = Lighting.ClockTime < 6.3 or Lighting.ClockTime > 18.2
			local sel = f:GetAttribute("SelectedLine")
			for _, q in life:GetChildren() do
				if q.Name == "WorkLampLens" then
					-- (after dark, and on the line you've picked: its lamps swing on over the work)
					local night = dark or (sel ~= nil and q:GetAttribute("Line") == sel)
					local sp = q:FindFirstChildOfClass("SpotLight")
					if sp then sp.Brightness = night and 3 or 0 end
					q.Material = night and M.Neon or M.Glass
					q.Color = night and Color3.fromRGB(255, 232, 180) or Color3.fromRGB(120, 118, 110)
				end
			end
			if snd then snd.Volume = 0.22 * vol() end
			task.wait(0.5)
		end
	end)
end
-- the shared kit, for WorkshopExtras
W.Kit = {
	W = W, mk = mk, wedge = wedge, CYL = CYL, BALL = BALL, M = M, SKIN = SKIN,
	wear = wear, colour = colour, sz = sz, rolled = rolled, boots = boots, hat = hat, CAP_OFF = CAP_OFF,
	NEWSBOY = NEWSBOY, TWEED = TWEED, PLAID = PLAID, WATCHCAP = WATCHCAP, WATCHTEX = WATCHTEX,
	CLOTH = CLOTH, ARMS_U = ARMS_U, ARMS_L = ARMS_L, LEGS = LEGS, LEATHER = LEATHER, BRASS = BRASS, BOOT = BOOT,
	mechanic = mechanic, rigOf = rigOf, setJob = setJob, stepWorker = stepWorker, sampleClip = sampleClip,
	clipLength = clipLength, ANIMS = ANIMS, A = A, polyline = polyline, smooth = smooth,
	WALK_SPEED = WALK_SPEED_CLIP, cable = cable,
	LK = function() return LK end,
}
return W
