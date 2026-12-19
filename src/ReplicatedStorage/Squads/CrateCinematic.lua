--[[
	CrateCinematic — opening a Supply Crate, in 3D, as a cutscene on its own set: the screen fades to black and
	cuts to the supply drop zone (a floodlit concrete pad in a sandbagged depot at dusk, red marker smoke, crates
	and drums, a tree line in the haze — far south of every battlefield, next to nothing), then fades back.
	The set is built once on the client and reused; the scene's own light replaces the area's while it runs.
	  1. the crate drops out of the sky and slams into the ground: a burst of whatever you're standing on
	     (dust, snow, sand, mud) and chunks of it, a shock ring, the camera shakes
	  2. it's chained shut with a padlock in the middle: the padlock springs open, the chains slither off
	  3. the crate strains (harder for rarer tanks), light leaks out of the seams in the rarity's colour
	  4. the lid blows open, a pillar of light, the walls fall outward
	  5. the tank rises out of the crate onto a turntable and turns slowly, like a showcase, with its name,
	     rarity, odds (1 in N) and stats beside it
	CrateCinematic.Play(opts) yields until the player dismisses it; returns "again" or "done".
	opts = { TankId, Name, Rarity, RarityColor, RarityRank (1..n), Odds (number: 1 in N), New, Count, TypeName,
	         GunText, CrateName, DrawStats = function(frame) ... end, CanAgain = function() -> bool, Volume }
	Click / tap / Space / Enter / controller A skip ahead while it plays.
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local player = Players.LocalPlayer
local Previews = script.Parent:WaitForChild("TankPreviews")
local Input = require(script.Parent:WaitForChild("InputMode"))

local M = {}
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SND = {
	Slam = "rbxassetid://138278545827368", Click = "rbxassetid://133529119213142", Chain = "rbxassetid://9116684830",
	Burst = "rbxassetid://77397029385902", Whoosh = "rbxassetid://9119720940", Wood = "rbxassetid://9120888261",
	-- Legendary and above (Pro Sound Effects / APM library sounds)
	ThunderFar = "rbxassetid://9120016037", Thunder2 = "rbxassetid://9120016256", Strike = "rbxassetid://9126082854",
	Zap = "rbxassetid://9114246605", Hum = "rbxassetid://9125674129", Riser = "rbxassetid://1837834284",
	Impact = "rbxassetid://1843025542", RumbleSlam = "rbxassetid://1843023670", Shale = "rbxassetid://9119037874",
	Rocks = "rbxassetid://9118693444", Wind = "rbxassetid://81404060588532",
	-- every crate
	WoodBreak = "rbxassetid://9120801590", WoodCrash = "rbxassetid://9120957463", Unlock = "rbxassetid://9116836003",
	Cloth = "rbxassetid://9120772681", Plane = "rbxassetid://86789153907970",
}

local function tw(o, t, props, style, dir)
	local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	x:Play()
	return x
end

-- ================= the set: the supply drop zone =================
local STAGE_O = Vector3.new(0, 0, 4400)     -- far south of every battlefield (the factory hall is at z 2600)
local STAGE_SPOT = STAGE_O + Vector3.new(0, 0.43, 0)
local stageModel
local function SP(parent, name, size, cf, col, mat, shape)
	local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
	p.Anchored = true; p.CanCollide = true; p.CanQuery = false; p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
local function getStage()
	if stageModel then return stageModel end
	local m = Instance.new("Model"); m.Name = "CrateStage"
	local O = STAGE_O
	local rng = Random.new(41)
	local flat = CFrame.Angles(0, 0, math.rad(90))   -- a cylinder lying flat (axis up)
	local function disc(name, d, y, pos, col, mat) return SP(m, name, Vector3.new(y, d, d), CFrame.new(pos) * flat, col, mat, Enum.PartType.Cylinder) end
	-- ground, churned mud
	SP(m, "Ground", Vector3.new(1000, 2, 1000), CFrame.new(O + Vector3.new(0, -1, 0)), Color3.fromRGB(72, 66, 52), Enum.Material.Ground)
	for _ = 1, 16 do
		local a, r = rng:NextNumber() * math.pi * 2, rng:NextNumber(28, 80)
		disc("Mud", rng:NextNumber(8, 22), 0.06, O + Vector3.new(math.cos(a) * r, 0.01, math.sin(a) * r), Color3.fromRGB(56, 48, 38), Enum.Material.Mud)
	end
	-- the concrete drop pad, slab seams, a painted ring and hazard edging
	local padCol = Color3.fromRGB(112, 110, 102)
	SP(m, "Pad", Vector3.new(46, 0.4, 46), CFrame.new(O + Vector3.new(0, 0.2, 0)), padCol, Enum.Material.Concrete)
	for k = -2, 2 do
		SP(m, "Seam", Vector3.new(46, 0.01, 0.18), CFrame.new(O + Vector3.new(0, 0.405, k * 9.2)), Color3.fromRGB(78, 76, 70), Enum.Material.Concrete)
		SP(m, "Seam", Vector3.new(0.18, 0.01, 46), CFrame.new(O + Vector3.new(k * 9.2, 0.405, 0)), Color3.fromRGB(78, 76, 70), Enum.Material.Concrete)
	end
	disc("Ring", 22, 0.01, O + Vector3.new(0, 0.415, 0), Color3.fromRGB(196, 160, 52), Enum.Material.Concrete)
	disc("RingIn", 20.4, 0.01, O + Vector3.new(0, 0.425, 0), padCol, Enum.Material.Concrete)
	for e = 0, 3 do
		local rot = CFrame.new(O) * CFrame.Angles(0, e * math.pi / 2, 0)
		for s = 0, 21 do
			local x = -21 + s * 2
			SP(m, "Hazard", Vector3.new(2, 0.01, 0.9), rot * CFrame.new(x, 0.405, 22.3), s % 2 == 0 and Color3.fromRGB(200, 164, 50) or Color3.fromRGB(34, 32, 28), Enum.Material.Concrete)
		end
	end
	-- props from the cutscene kit (real meshes: sandbags, trees, shrubs, grass) - a clone placed standing on the
	-- ground at p, turned and scaled
	local PROPS = script.Parent:FindFirstChild("CutsceneProps")
	local function prop(name, p, yaw, scale)
		local src = PROPS and PROPS:FindFirstChild(name)
		if not src then return nil end
		local c = src:Clone()
		for _, d in c:GetDescendants() do
			if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			elseif d:IsA("LuaSourceContainer") then d:Destroy() end
		end
		if c:IsA("Model") then
			if scale and scale ~= 1 then pcall(function() c:ScaleTo(c:GetScale() * scale) end) end
			c:PivotTo(CFrame.new(p) * CFrame.Angles(0, yaw, 0))
			local bcf, bsz = c:GetBoundingBox()
			c:PivotTo(c:GetPivot() + Vector3.new(0, p.Y - (bcf.Position.Y - bsz.Y / 2), 0))
		end
		c.Parent = m
		return c
	end
	-- sandbag wall: an arc of real sacks behind the pad (the camera looks from +Z towards -Z), laid in a brick
	-- bond, each row stepped back a little and every sack a slightly different size, sag and shade
	local R = 28
	for row = 0, 3 do
		local Rr = R + row * 0.18
		local n = 30 - row
		for i = 0, n - 1 do
			local a = math.rad(-72 + (i + (row % 2) * 0.5) / (n - 1) * 144)
			local L, Hh, Dd = rng:NextNumber(2.15, 2.35), rng:NextNumber(0.72, 0.8), rng:NextNumber(1.2, 1.32)
			local p = O + Vector3.new(math.sin(a) * Rr, 0.4 + row * 0.76 + Hh / 2, -math.cos(a) * Rr)
			local cf = CFrame.lookAt(p, Vector3.new(O.X, p.Y, O.Z)) * CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), math.rad(rng:NextNumber(-4, 4)), math.rad(rng:NextNumber(-3, 3)))
			local col = Color3.fromRGB(158, 140, 104):Lerp(Color3.fromRGB(112, 98, 72), rng:NextNumber())
			local src = PROPS and PROPS:FindFirstChild("Bag")
			if src then
				-- (the sack mesh lies along its own Y, its thickness along Z: turn it so its length runs along the arc)
				local b = src:Clone(); b.Anchored = true; b.CanCollide = false; b.CanQuery = false; b.CanTouch = false
				b.CFrame = cf * CFrame.fromMatrix(Vector3.zero, Vector3.zAxis, Vector3.xAxis)
				local sm = b:FindFirstChildOfClass("SpecialMesh"); if sm then sm.Scale = Vector3.new(Dd, L, Hh) end
				b.Size = Vector3.new(Dd, L, Hh); b.Color = col; b.Name = "Sandbag"; b.Parent = m
			else
				SP(m, "Sandbag", Vector3.new(L, Hh, Dd), cf, col, Enum.Material.Fabric)
			end
		end
	end
	-- stacked supply crates and fuel drums either side
	local woods = { Color3.fromRGB(122, 98, 64), Color3.fromRGB(104, 84, 54), Color3.fromRGB(92, 96, 64) }
	local function crateBox(cf, s)
		local col = woods[rng:NextInteger(1, #woods)]
		SP(m, "SupplyCrate", s, cf, col, Enum.Material.WoodPlanks)
		for _, y in { -s.Y * 0.3, s.Y * 0.3 } do
			SP(m, "Band", Vector3.new(s.X + 0.06, 0.2, s.Z + 0.06), cf * CFrame.new(0, y, 0), Color3.fromRGB(52, 52, 50), Enum.Material.Metal)
		end
	end
	for _, side in { -1, 1 } do
		for i = 0, 3 do
			local z = -10 + i * 5.2 + rng:NextNumber(-0.6, 0.6)
			local x = side * (17.5 + rng:NextNumber(0, 2.5))
			local h = 0
			for lvl = 1, rng:NextInteger(1, 3) do
				local s = Vector3.new(rng:NextNumber(3.2, 4.4), rng:NextNumber(2.6, 3.6), rng:NextNumber(3.2, 4.4)) * (lvl == 1 and 1 or 0.85)
				crateBox(CFrame.new(O + Vector3.new(x, h + s.Y / 2, z)) * CFrame.Angles(0, rng:NextNumber(-0.25, 0.25), 0), s)
				h += s.Y
			end
		end
		for d = 0, 4 do
			local p = O + Vector3.new(side * (23 + (d % 2) * 2.3), 1.6, -16 + d * 1.9)
			local col = d % 3 == 0 and Color3.fromRGB(120, 44, 36) or Color3.fromRGB(66, 74, 48)
			SP(m, "Drum", Vector3.new(3.2, 2.1, 2.1), CFrame.new(p) * flat, col, Enum.Material.Metal, Enum.PartType.Cylinder)
			SP(m, "DrumRim", Vector3.new(0.12, 2.2, 2.2), CFrame.new(p + Vector3.new(0, 0.9, 0)) * flat, col:Lerp(Color3.new(), 0.35), Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	-- a ridge tent and a radio table behind the wall
	do
		local cf = CFrame.new(O + Vector3.new(-24, 0, -34)) * CFrame.Angles(0, math.rad(25), 0)
		local canvas = Color3.fromRGB(88, 92, 62)
		local w1 = Instance.new("WedgePart"); w1.Size = Vector3.new(10, 4.2, 3.6); w1.CFrame = cf * CFrame.new(0, 2.1, -1.8); w1.Color = canvas; w1.Material = Enum.Material.Fabric; w1.Anchored = true; w1.Parent = m
		local w2 = w1:Clone(); w2.CFrame = cf * CFrame.new(0, 2.1, 1.8) * CFrame.Angles(0, math.pi, 0); w2.Parent = m
		SP(m, "Pole", Vector3.new(0.25, 4.6, 0.25), cf * CFrame.new(-5.1, 2.3, 0), Color3.fromRGB(70, 56, 40), Enum.Material.Wood)
		SP(m, "Pole", Vector3.new(0.25, 4.6, 0.25), cf * CFrame.new(5.1, 2.3, 0), Color3.fromRGB(70, 56, 40), Enum.Material.Wood)
		local t = CFrame.new(O + Vector3.new(22, 0, -33)) * CFrame.Angles(0, math.rad(-20), 0)
		SP(m, "Table", Vector3.new(5, 0.25, 2.4), t * CFrame.new(0, 2.6, 0), Color3.fromRGB(96, 78, 54), Enum.Material.WoodPlanks)
		for _, q in { Vector3.new(-2.2, 1.25, -1), Vector3.new(2.2, 1.25, -1), Vector3.new(-2.2, 1.25, 1), Vector3.new(2.2, 1.25, 1) } do
			SP(m, "Leg", Vector3.new(0.22, 2.5, 0.22), t * CFrame.new(q), Color3.fromRGB(80, 64, 44), Enum.Material.Wood)
		end
		SP(m, "Radio", Vector3.new(1.8, 1.3, 1.1), t * CFrame.new(-0.8, 3.4, 0), Color3.fromRGB(64, 70, 50), Enum.Material.Metal)
		SP(m, "Dial", Vector3.new(0.3, 0.3, 0.05), t * CFrame.new(-1.2, 3.5, -0.57), Color3.fromRGB(255, 190, 90), Enum.Material.Neon)
		SP(m, "Aerial", Vector3.new(0.06, 5, 0.06), t * CFrame.new(-0.2, 6.4, 0.3), Color3.fromRGB(40, 40, 38), Enum.Material.Metal)
	end
	-- barbed-wire fence round the back and sides
	do
		local R2 = 50
		local prev
		for deg = -120, 120, 12 do
			local a = math.rad(deg)
			local p = O + Vector3.new(math.sin(a) * R2, 2, -math.cos(a) * R2)
			SP(m, "Post", Vector3.new(0.35, 4, 0.35), CFrame.new(p) * CFrame.Angles(rng:NextNumber(-0.06, 0.06), 0, rng:NextNumber(-0.06, 0.06)), Color3.fromRGB(78, 62, 44), Enum.Material.Wood)
			if prev then
				for _, y in { -0.9, 0.2, 1.3 } do
					local a1, b1 = prev + Vector3.new(0, y, 0), p + Vector3.new(0, y + rng:NextNumber(-0.15, 0.15), 0)
					local wire = SP(m, "Wire", Vector3.new(0.06, 0.06, (b1 - a1).Magnitude), CFrame.lookAt((a1 + b1) / 2, b1), Color3.fromRGB(70, 66, 62), Enum.Material.Metal)
					wire.CanCollide = false
				end
			end
			prev = p
		end
	end
	-- floodlights on timber poles, aimed at the pad
	for _, q in { Vector3.new(-21, 0, -15), Vector3.new(21, 0, -15), Vector3.new(-24, 0, 14), Vector3.new(24, 0, 14) } do
		local base = O + q
		SP(m, "LightPole", Vector3.new(0.7, 18, 0.7), CFrame.new(base + Vector3.new(0, 9, 0)), Color3.fromRGB(70, 56, 40), Enum.Material.Wood)
		SP(m, "Cross", Vector3.new(4, 0.35, 0.35), CFrame.lookAt(base + Vector3.new(0, 16.6, 0), Vector3.new(O.X, base.Y + 16.6, O.Z)), Color3.fromRGB(70, 56, 40), Enum.Material.Wood)
		for _, off in { -1.3, 1.3 } do
			local side = CFrame.lookAt(base, Vector3.new(O.X, base.Y, O.Z)).RightVector * off
			local at = base + Vector3.new(0, 17.4, 0) + side
			local head = CFrame.lookAt(at, O + Vector3.new(0, 1.5, 0) + side * 2)
			local h = SP(m, "Lamp", Vector3.new(1.6, 1.3, 1.2), head, Color3.fromRGB(46, 48, 44), Enum.Material.Metal)
			local lens = SP(m, "Lens", Vector3.new(1.3, 1.0, 0.1), head * CFrame.new(0, 0, -0.62), Color3.fromRGB(150, 132, 104), Enum.Material.Neon)
			lens.CastShadow = false
			-- (dimmed: eight lamps at 7 flooded the pad white and the lenses blew out the sky in every shot)
			local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Range = 55; sl.Angle = 48; sl.Brightness = 1.6
			sl.Color = Color3.fromRGB(255, 228, 184); sl.Shadows = true; sl.Parent = h
		end
	end
	-- red marker smoke at the edge of the drop zone
	do
		local p = O + Vector3.new(-15, 0.75, -15)
		SP(m, "Flare", Vector3.new(0.9, 0.6, 0.6), CFrame.new(p) * flat, Color3.fromRGB(120, 34, 28), Enum.Material.Metal, Enum.PartType.Cylinder)
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE
		e.Color = ColorSequence.new(Color3.fromRGB(214, 62, 50), Color3.fromRGB(150, 100, 100)); e.LightInfluence = 0.8
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 7) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.6, 0.6), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(6, 9); e.Rate = 14; e.Speed = NumberRange.new(3, 5); e.SpreadAngle = Vector2.new(12, 12)
		e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(-1.4, 0.7, -1.6); e.Drag = 0.4
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-25, 25)
		local holder = SP(m, "FlareSmoke", Vector3.one * 0.2, CFrame.new(p + Vector3.new(0, 0.4, 0)), Color3.new(), nil); holder.Transparency = 1; holder.CanCollide = false
		e.Parent = holder
		local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 80, 60); pl.Range = 10; pl.Brightness = 1.2; pl.Parent = holder
	end
	-- low ground haze
	do
		local h = SP(m, "Haze", Vector3.new(170, 1, 170), CFrame.new(O + Vector3.new(0, 1, -20)), Color3.new(), nil); h.Transparency = 1; h.CanCollide = false
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		e.Color = ColorSequence.new(Color3.fromRGB(150, 132, 140)); e.LightInfluence = 1
		e.Size = NumberSequence.new(14, 22); e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.86), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(10, 14); e.Rate = 8; e.Speed = NumberRange.new(0.3, 0.8); e.Acceleration = Vector3.new(0.6, 0, 0.2)
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-6, 6); e.Parent = h
	end
	-- the tree line: real trees (oaks, birches, pines) in layers going back into the haze, thickest behind the
	-- pad where the camera looks; shrubs along the wire and clumps of grass and fern on the dirt round the pad
	local TREES = { "Oak1", "Oak2", "Oak3", "Oak5", "Birch1", "Birch2", "Birch3", "Pine2", "Pine4", "Pine6", "Pine8" }
	local BIG = { "Oak4", "Oak6", "LeafTree" }
	local function ring(count, r0, r1, spanDeg, list, s0, s1)
		for i = 1, count do
			local a = math.rad(-spanDeg + (i - 0.5) / count * spanDeg * 2 + rng:NextNumber(-3, 3))
			local r = rng:NextNumber(r0, r1)
			prop(list[rng:NextInteger(1, #list)], O + Vector3.new(math.sin(a) * r, 0, -math.cos(a) * r), rng:NextNumber() * math.pi * 2, rng:NextNumber(s0, s1))
		end
	end
	ring(26, 60, 80, 115, TREES, 0.7, 1.0)
	ring(30, 85, 120, 125, TREES, 0.85, 1.2)
	ring(10, 125, 170, 130, BIG, 0.7, 1.0)
	ring(18, 70, 160, 180, TREES, 0.8, 1.1)
	ring(22, 52, 58, 118, { "Shrub1", "Shrub3", "Shrub4", "Shrub5", "Shrub6", "Shrub7" }, 0.35, 0.55)
	for _ = 1, 34 do
		local a, r = rng:NextNumber() * math.pi * 2, rng:NextNumber(25.5, 46)
		local p = O + Vector3.new(math.sin(a) * r, 0, -math.cos(a) * r)
		-- (none in the camera's foreground)
		if p.Z - O.Z < 8 then prop(({ "Grass1", "Grass2", "Fern1", "Fern2", "Fern3" })[rng:NextInteger(1, 5)], p, rng:NextNumber() * math.pi * 2, rng:NextNumber(0.35, 0.6)) end
	end
	-- low rolling hills on the horizon (wide, flattened domes in the haze, not balls)
	for k = 0, 9 do
		local a = k / 10 * math.pi * 2 + 0.3
		local h = SP(m, "Hill", Vector3.new(rng:NextNumber(420, 620), rng:NextNumber(70, 120), rng:NextNumber(300, 420)), CFrame.new(O + Vector3.new(math.sin(a) * 430, -8, -math.cos(a) * 430)) * CFrame.Angles(0, -a, 0), Color3.fromRGB(58, 68, 46):Lerp(Color3.fromRGB(70, 76, 52), rng:NextNumber()), Enum.Material.Grass)
		local sm = Instance.new("SpecialMesh"); sm.MeshType = Enum.MeshType.Sphere; sm.Parent = h
	end
	-- a soft warm key light from the camera side and a cool rim light from behind, so the crate and tank read
	for _, L in { { Vector3.new(6, 12, 20), Color3.fromRGB(255, 232, 205), 3.5 }, { Vector3.new(-8, 9, -14), Color3.fromRGB(190, 210, 255), 2.5 } } do
		local k = SP(m, "StageLight", Vector3.one * 0.2, CFrame.lookAt(STAGE_SPOT + L[1], STAGE_SPOT + Vector3.new(0, 2, 0)), Color3.new(), nil)
		k.Transparency = 1; k.CanCollide = false
		local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Range = 45; sl.Angle = 60; sl.Brightness = L[3]
		sl.Color = L[2]; sl.Shadows = true; sl.Parent = k
	end
	for _, d in m:GetDescendants() do if d:IsA("BasePart") then d.CanQuery = false; d.CanTouch = false end end
	stageModel = m
	return m
end
-- the set's own light: dusk, warm haze; returns a function that puts the area's light back
local function stageLighting()
	local keys = { "ClockTime", "Brightness", "Ambient", "OutdoorAmbient", "FogColor", "FogStart", "FogEnd", "ExposureCompensation", "EnvironmentDiffuseScale", "EnvironmentSpecularScale",
		"GeographicLatitude", "ShadowSoftness", "ColorShift_Top", "ColorShift_Bottom" }
	local keep = {}
	for _, k in keys do keep[k] = Lighting[k] end
	-- (the front's light pass moves the sun, softens shadows under cloud and grades the bloom per front: the crate
	--  scene pins the look it was made with - G 0, shadow softness 0.2, no colour shift, bloom 0.9 / 24 / 1.7 - so a
	--  crate opens the same on every front)
	local bloom = Lighting:FindFirstChild("Bloom")
	local bloomKeep = bloom and bloom:IsA("BloomEffect") and { bloom.Intensity, bloom.Size, bloom.Threshold }
	if bloomKeep then bloom.Intensity, bloom.Size, bloom.Threshold = 0.9, 24, 1.7 end
	Lighting.GeographicLatitude = 0; Lighting.ShadowSoftness = 0.2
	Lighting.ColorShift_Top = Color3.new(0, 0, 0); Lighting.ColorShift_Bottom = Color3.new(0, 0, 0)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	local made = false
	if not atm then atm = Instance.new("Atmosphere"); atm.Parent = Lighting; made = true end
	local akeys = { "Density", "Offset", "Color", "Decay", "Glare", "Haze" }
	local akeep = {}
	for _, k in akeys do akeep[k] = atm[k] end
	-- the area's own colour grading is switched off while the scene runs (the scene grades itself)
	local offCC = {}
	for _, c in Lighting:GetChildren() do
		if c:IsA("ColorCorrectionEffect") and c.Enabled and c.Name ~= "CrateCC" then c.Enabled = false; table.insert(offCC, c) end
	end
	-- the front's scenery past its edge (Outskirts, AreaBackdrop, the DistantWar flak and smoke) is built on this screen out to the horizon - its
	-- ground runs ~8000 studs, under the stage too (Leningrad's snow fields lit by the stage's low sun blew the
	-- whole picture out white). It's put away while the scene runs and comes back exactly as it was.
	local stash = {}
	local STASH = { Outskirts = true, AreaBackdrop = true, DistantWar = true }
	for _, f in workspace:GetChildren() do
		if STASH[f.Name] and f:IsA("Folder") then f.Parent = game.ReplicatedStorage; table.insert(stash, f) end
	end
	-- (the outskirts are built up to a minute after you join a front - open a crate before then and they arrived
	--  in the middle of the scene: Leningrad's snow fields rose up over the pad and buried the tank to its turret)
	local addConn = workspace.ChildAdded:Connect(function(f)
		if STASH[f.Name] and f:IsA("Folder") then
			task.defer(function() if f.Parent == workspace then f.Parent = game.ReplicatedStorage; table.insert(stash, f) end end)
		end
	end)
	-- golden hour: a low warm sun, warm haze
	Lighting.ClockTime = 17.1; Lighting.Brightness = 2.6; Lighting.ExposureCompensation = 0.15
	Lighting.Ambient = Color3.fromRGB(78, 70, 74); Lighting.OutdoorAmbient = Color3.fromRGB(150, 128, 118)
	Lighting.EnvironmentDiffuseScale = 0.6; Lighting.EnvironmentSpecularScale = 0.5
	Lighting.FogColor = Color3.fromRGB(176, 136, 112); Lighting.FogStart = 200; Lighting.FogEnd = 1200
	atm.Density = 0.28; atm.Offset = 0.1; atm.Color = Color3.fromRGB(232, 176, 132); atm.Decay = Color3.fromRGB(120, 86, 92); atm.Glare = 0.6; atm.Haze = 1.4
	return function()
		addConn:Disconnect()
		for k, v in keep do Lighting[k] = v end
		if bloomKeep and bloom.Parent then bloom.Intensity, bloom.Size, bloom.Threshold = bloomKeep[1], bloomKeep[2], bloomKeep[3] end
		for _, c in offCC do if c.Parent then c.Enabled = true end end
		if made then atm:Destroy() else for k, v in akeep do atm[k] = v end end
		for _, f in stash do pcall(function() if f.Parent == game.ReplicatedStorage then f.Parent = workspace end end) end
		table.clear(stash)
	end
end

M.BuildStage = getStage   -- (for previewing the set in Studio)

-- what the running cutscene has changed, so a crash part-way can undo exactly that (see M.Play below)
local current
-- put the camera back the way it looked before the scene, before it's handed back to the player: the default
-- camera takes its heading from wherever the camera is when it's switched back, so without this it came back
-- facing wherever the last crate shot pointed (Bug Audit C2). After a reset the same view is set up round the
-- new body.
local function restoreView(cam, A)
	if not A.oldCF then return end
	local ch = player.Character
	local root = ch and ch:FindFirstChild("HumanoidRootPart")
	if root and A.oldRel then
		cam.CFrame = CFrame.new(root.Position + A.oldRel) * A.oldCF.Rotation
	else
		cam.CFrame = A.oldCF
	end
end
local function play(opts)
	local A = {}; current = A
	local vol = opts.Volume or 1
	local cam = workspace.CurrentCamera
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local rank = opts.RarityRank or 1
	local rcol = opts.RarityColor or Color3.fromRGB(200, 200, 200)

	-- ---------- cut to black, then to the drop zone ----------
	local pg = player:WaitForChild("PlayerGui")
	local ui = Instance.new("ScreenGui"); ui.Name = "CrateCinematic"; ui.IgnoreGuiInset = true; ui.DisplayOrder = 100; ui.ResetOnSpawn = false; ui.Parent = pg
	local fade = Instance.new("Frame"); fade.Name = "Fade"; fade.BackgroundColor3 = Color3.new(0, 0, 0); fade.BorderSizePixel = 0
	fade.Size = UDim2.fromScale(1, 1); fade.BackgroundTransparency = 1; fade.ZIndex = 50; fade.Parent = ui
	tw(fade, 0.35, { BackgroundTransparency = 0 }); task.wait(0.37)
	local stage = getStage(); stage.Parent = workspace
	local restoreLight = stageLighting()
	A.ui, A.stage, A.restoreLight = ui, stage, restoreLight
	local flatLook = Vector3.new(0, 0, -1)
	local spot = STAGE_SPOT
	local gmat = Enum.Material.Concrete
	local gcol = Color3.fromRGB(112, 110, 102)
	local dustCol = Color3.fromRGB(150, 138, 120)
	-- the crate faces the camera
	local base = CFrame.lookAt(spot, spot - flatLook)

	-- ---------- take over the screen ----------
	local hidden = {}
	for _, g in pg:GetChildren() do
		if g:IsA("ScreenGui") and g.Enabled and g.Name ~= "CrateCinematic" then g.Enabled = false; table.insert(hidden, g) end
	end
	local oldType, oldCF, oldSubject = cam.CameraType, cam.CFrame, cam.CameraSubject
	-- (a second opening straight after the first finds him still stopped: his real speed, not 0, is what comes back)
	local oldWalk = hum and (hum.WalkSpeed > 0.5 and hum.WalkSpeed or game:GetService("StarterPlayer").CharacterWalkSpeed)
	if hum then hum.WalkSpeed = 0 end
	A.hidden, A.hum, A.oldWalk, A.oldType = hidden, hum, oldWalk, oldType
	-- (the view to come back to, as a heading and an offset from the body, so it still fits a body that has respawned)
	A.oldCF, A.oldRel = oldCF, hrp and (oldCF.Position - hrp.Position)
	-- your own character steps out of shot
	local hiddenChar = {}
	if char then
		for _, d in char:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then table.insert(hiddenChar, d); d.LocalTransparencyModifier = 1 end
		end
	end
	local nextGuiCheck = 0
	-- (only the game's own screens that were up when the scene began are kept off: the film's own overlays -
	--  subtitles, gun sights, binocular view, title cards, letterbox - are made AFTER this and must stay on)
	local wasUp = {}
	for _, g in hidden do wasUp[g] = true end
	local GAME_GUIS = { Tutorial = true, TutorialPointers = true, Banners = true, Events = true, AreaTitle = true, GamepadHUD = true, ClockHUD = true }
	local charConn = RunService.RenderStepped:Connect(function()
		for _, d in hiddenChar do if d.Parent then d.LocalTransparencyModifier = 1 end end
		-- (and any screen that switches itself back on part-way - the tutorial does - goes straight back off,
		-- to be restored with the rest at the end)
		if os.clock() >= nextGuiCheck then
			nextGuiCheck = os.clock() + 0.2
			for _, g in pg:GetChildren() do
				if g:IsA("ScreenGui") and g.Enabled and (wasUp[g] or GAME_GUIS[g.Name]) and g.Name ~= "CrateCinematic" and g.Name ~= "ConsoleDiag" then
					g.Enabled = false
					if not table.find(hidden, g) then table.insert(hidden, g) end
				end
			end
		end
	end)
	A.hiddenChar = hiddenChar
	A.conns = { charConn }
	-- (Esc > Reset during the scene: the new body is kept out of shot and standing still like the old one, and at
	--  the end the camera and the walk speed go to the body the player has then, not the dead one)
	A.respawnConns = {}
	local function takeChar(c)
		local function hide(d) if d:IsA("BasePart") or d:IsA("Decal") then table.insert(hiddenChar, d); d.LocalTransparencyModifier = 1 end end
		for _, d in c:GetDescendants() do hide(d) end
		table.insert(A.respawnConns, c.DescendantAdded:Connect(hide))
		local h = c:FindFirstChildOfClass("Humanoid") or c:WaitForChild("Humanoid", 5)
		if h and current == A then h.WalkSpeed = 0 end
	end
	table.insert(A.respawnConns, player.CharacterAdded:Connect(function(c) task.spawn(takeChar, c) end))
	cam.CameraType = Enum.CameraType.Scriptable
	local cc = Instance.new("ColorCorrectionEffect"); cc.Name = "CrateCC"; cc.Contrast = 0.1; cc.Saturation = 0.05; cc.Brightness = 0.03
	cc.TintColor = Color3.fromRGB(255, 240, 222); cc.Parent = Lighting
	local dof = Instance.new("DepthOfFieldEffect"); dof.Name = "CrateDOF"; dof.FarIntensity = 0.07; dof.FocusDistance = 15; dof.InFocusRadius = 14; dof.NearIntensity = 0; dof.Parent = Lighting
	-- (a gentle focus only: at 0.22 with a fixed 14-stud band everything past ~30 studs went to mush at high graphics.
	--  The in-focus band grows with the distance to the subject, so the crate, the tank and the ground around them stay sharp)
	local dofMinR = 14
	A.cc, A.dof = cc, dof
	-- a soft bloom so the rarity light really glows, and the score: a low tension bed under the drop and the
	-- strain, cut dead for the beat before the burst; a brass theme for the reveal
	local bloom = Instance.new("BloomEffect"); bloom.Name = "CrateBloom"; bloom.Intensity = 0.3; bloom.Size = 24; bloom.Threshold = 1.8; bloom.Parent = Lighting
	A.bloom = bloom
	A.oldFov = cam.FieldOfView
	local function music(id, v0)
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Looped = true; s.Volume = v0 or 0; s.Parent = ui; s:Play()
		return s
	end
	-- (no music on the crate itself: just the sound of it)
	local tension = { Volume = 0 }
	local revealMusic
	local PALETTE = { Color3.fromRGB(190, 190, 186), Color3.fromRGB(96, 206, 96), Color3.fromRGB(72, 146, 255), Color3.fromRGB(176, 92, 255), Color3.fromRGB(255, 190, 52), Color3.fromRGB(255, 72, 60) }

	local barT = Instance.new("Frame"); barT.BackgroundColor3 = Color3.new(0, 0, 0); barT.BorderSizePixel = 0; barT.Size = UDim2.new(1, 0, 0, 0); barT.Parent = ui
	local barB = barT:Clone(); barB.AnchorPoint = Vector2.new(0, 1); barB.Position = UDim2.fromScale(0, 1); barB.Parent = ui
	tw(barT, 0.5, { Size = UDim2.new(1, 0, 0.09, 0) }); tw(barB, 0.5, { Size = UDim2.new(1, 0, 0.09, 0) })
	-- (a plain label, never a button: skipping is read straight from the input below. As a button with no text
	-- (no pass) it was an invisible 480-px button a console controller's selection could land on - and then
	-- Cross pressed that instead of the scene, and the player was stuck on the card)
	local skipLbl = Instance.new("TextLabel"); skipLbl.Selectable = false; skipLbl.Active = false; skipLbl.BackgroundTransparency = 1; skipLbl.AnchorPoint = Vector2.new(1, 1)
	skipLbl.Position = UDim2.new(1, -20, 1, -10); skipLbl.Size = UDim2.fromOffset(480, 24); skipLbl.Font = Enum.Font.GothamBold; skipLbl.TextSize = 14
	skipLbl.TextColor3 = Color3.fromRGB(200, 200, 190); skipLbl.TextXAlignment = Enum.TextXAlignment.Right; skipLbl.ZIndex = 5; skipLbl.Parent = ui
	-- skipping is the Auto Skip Crates pass's perk (Squads.PassConfig; PassServer sets the CanSkipCrate attribute)
	local PC = require(script.Parent:WaitForChild("PassConfig"))
	local passId = PC.AutoSkipPassId or 0
	local function canSkip() return player:GetAttribute("CanSkipCrate") == true end
	-- the prompt follows the device: [Cross] on PlayStation, [A] on Xbox, a tap on a phone, a click / Space on PC
	local function skipText()
		local m = Input.Mode()
		-- no pass: a locked SKIP, so players know it exists (trying to skip pops up the pass, once per opening)
		if not canSkip() then
			if passId <= 0 then return "" end
			return "\u{1F512} SKIP"
		end
		if m == "Gamepad" then return Input.Hint(nil, "A") .. "  skip" end
		if m == "Touch" then return "tap to skip" end
		return "click or [Space] to skip"
	end
	skipLbl.Text = skipText()
	-- (the locked version is greyed out)
	local function tintSkip() skipLbl.TextColor3 = canSkip() and Color3.fromRGB(200, 200, 190) or Color3.fromRGB(140, 140, 132) end
	tintSkip()
	-- (once per cutscene, so mashing the button doesn't keep re-opening it)
	local offered = false
	local function offerPass()
		if canSkip() or passId <= 0 or offered then return end
		offered = true
		pcall(function() game:GetService("MarketplaceService"):PromptGamePassPurchase(player, passId) end)
	end
	local passConn = player:GetAttributeChangedSignal("CanSkipCrate"):Connect(function() skipLbl.Text = skipText(); tintSkip() end)
	table.insert(A.conns, passConn)

	local fx = Instance.new("Folder"); fx.Name = "CrateFX"; fx.Parent = workspace
	A.fx = fx
	local function P(name, size, cf, col, mat, shape, parent)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.SmoothPlastic
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = parent or fx
		return p
	end
	local function sound(id, pos, v, pitch)
		local a = P("Snd", Vector3.one * 0.2, CFrame.new(pos), Color3.new(), nil); a.Transparency = 1
		local s = Instance.new("Sound"); s.SoundId = id; s.Volume = (v or 1) * vol; s.PlaybackSpeed = pitch or 1
		s.RollOffMinDistance = 30; s.Parent = a; s:Play()
		Debris:AddItem(a, 6)
		return s
	end

	-- a non-positional sound (thunder rolling over the whole sky, the hum, the riser)
	local function sfx(id, v, pitch, delay, keep)
		local s = Instance.new("Sound"); s.SoundId = id; s.Volume = (v or 1) * vol; s.PlaybackSpeed = pitch or 1; s.Parent = ui
		if delay and delay > 0 then task.delay(delay, function() if s.Parent then s:Play() end end) else s:Play() end
		-- (one-shots clean themselves up; looping beds live as long as the scene)
		if not keep then Debris:AddItem(s, 16) end
		return s
	end

	-- a shock wave racing out across the ground: a true ring (thin segments round a growing circle), never a
	-- filled disc - a flat disc of colour that size just floods the pad
	local function shockRing(y, r1, T, col, mat, width, tr0)
		tr0 = tr0 or 0.2
		local n = 56
		local segs = {}
		for i = 1, n do
			local s = P("Shock", Vector3.new(width, 0.04, 0.1), CFrame.new(spot), col, mat or Enum.Material.Neon); s.CastShadow = false; s.Transparency = 1
			segs[i] = s
		end
		task.spawn(function()
			local el = 0
			while el < T and fx.Parent do
				local k = el / T
				local r = 1.5 + (r1 - 1.5) * (1 - (1 - k) ^ 2)
				local chord = 2 * r * math.sin(math.pi / n) - 0.01
				for i, s in segs do
					local a = (i - 0.5) / n * math.pi * 2
					s.Size = Vector3.new(width * (1 - 0.6 * k), 0.04, math.max(0.05, chord))
					s.CFrame = CFrame.new(spot + Vector3.new(math.cos(a) * r, y, math.sin(a) * r)) * CFrame.Angles(0, -a, 0)
					s.Transparency = tr0 + (1 - tr0) * k
				end
				el += RunService.RenderStepped:Wait()
			end
			for _, s in segs do s:Destroy() end
		end)
	end

	-- skipping: compresses the waits
	-- (a Common, or a tank you already have below Legendary, gets the quick version: the same opening at a
	-- little over twice the pace, so the full show stays special)
	local quick = rank <= 1 or (opts.New == false and rank < 5)
	local speed = (opts.TimeScale or 1) * (quick and 2.1 or 1)
	local skipConn = UIS.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
			or i.KeyCode == Enum.KeyCode.Space or i.KeyCode == Enum.KeyCode.Return or i.KeyCode == Enum.KeyCode.ButtonA then
			-- skipping is the pass's perk: without it, trying to skip pops the pass up instead
			if canSkip() then speed = 4 else offerPass() end
		end
	end)
	table.insert(A.conns, skipConn)
	local function wait(t) local t0 = os.clock(); local e = 0; while e < t do local dt = RunService.RenderStepped:Wait(); e += dt * speed end end

	-- ---------- camera: a slow, low dolly with a shake channel ----------
	local shakeAmt = 0
	local camRoll, camFov = 0, 70
	cam.FieldOfView = 70
	local camFrom = base * CFrame.new(5, 6.5, -17)
	local camAt = (base * CFrame.new(0, 3, 0)).Position
	local camPos = camFrom.Position
	local camTarget, focus = camPos, camAt
	local cineHold = false        -- a legendary's own cutscene has the camera
	-- (everything eases: the camera glides to where it's sent, the aim follows the subject with a little lag
	-- instead of snapping, shake is smooth noise rather than per-frame jitter, a faint handheld drift keeps the
	-- shot alive, and the focus racks to whatever it's looking at)
	local focusS = focus
	local camT = 0
	-- a hard cut: the camera is simply somewhere else, no glide
	local function cut(pos, at, fov)
		camPos = pos; camTarget = pos; focus = at; focusS = at
		if fov then camFov = fov; cam.FieldOfView = fov end
	end
	local camConn = RunService.RenderStepped:Connect(function(dt)
		if cineHold then return end
		camT += dt
		camPos = camPos:Lerp(camTarget, 1 - math.exp(-dt * 2.4))
		focusS = focusS:Lerp(focus, 1 - math.exp(-dt * 6))
		local sh = Vector3.zero
		if shakeAmt > 0 then
			local f = camT * 22
			sh = Vector3.new(math.noise(f, 0.3), math.noise(f, 7.1), math.noise(f, 13.7)) * shakeAmt * 1.7
		end
		local roll = camRoll + math.noise(camT * 0.25, 9.9) * 0.006 + (shakeAmt > 0 and math.noise(camT * 20, 4.4) * shakeAmt * 0.012 or 0)
		shakeAmt = math.max(0, shakeAmt - dt * 2.4)
		local drift = Vector3.new(math.noise(camT * 0.35, 2.2), math.noise(camT * 0.3, 5.5), 0) * 0.18
		cam.FieldOfView += (camFov - cam.FieldOfView) * (1 - math.exp(-dt * 3.5))
		cam.CFrame = CFrame.lookAt(camPos + sh + drift, focusS) * CFrame.Angles(0, 0, roll)
		dof.FocusDistance = (focusS - cam.CFrame.Position).Magnitude
		dof.InFocusRadius = math.max(dofMinR, dof.FocusDistance * 0.6)
	end)
	table.insert(A.conns, camConn)
	camPos = (base * CFrame.new(7, 9, -22)).Position
	camTarget = camFrom.Position
	cam.CFrame = CFrame.lookAt(camPos, camAt)
	if rank < 5 then
		-- (the parachute drop opens on a low shot already looking up at it, so nothing swings round as it fades in)
		camPos = (base * CFrame.new(6, 2.6, -24)).Position; camTarget = camPos
		focus = (base * CFrame.new(0, 29.6, 0)).Position; focusS = focus
		camFov = 58; cam.FieldOfView = 58
		cam.CFrame = CFrame.lookAt(camPos, focus)
	end
	tw(fade, 0.6, { BackgroundTransparency = 1 })

	-- ---------- the crate ----------
	local W, H, D = 8, 5.2, 9.2
	local crate = Instance.new("Model"); crate.Name = "Crate"; crate.Parent = fx
	local woodA, woodB = Color3.fromRGB(122, 96, 62), Color3.fromRGB(104, 80, 50)
	local iron = Color3.fromRGB(56, 56, 54)
	local parts = {}       -- part -> local CFrame (relative to the crate's base)
	local walls = { Front = {}, Back = {}, Left = {}, Right = {} }
	local function add(part, rel, group)
		parts[part] = rel
		if group then table.insert(group, part) end
		part.Parent = crate
		return part
	end
	-- floor / pallet
	local pallet = add(P("Pallet", Vector3.new(W, 0.4, D), CFrame.new(), woodB, Enum.Material.WoodPlanks), CFrame.new(0, 0.2, 0))
	local palletTop = 0.4
	local plinthW, plinthD = W, D
	-- walls: four planks each with a gap between, and a steel frame bolted ON the outer face. Nothing overlaps
	-- anything else and no two faces share a plane (that's what made the wood and steel flicker through each
	-- other): the planks are the wall, the corner irons and bands sit proud of them at different depths, the bands
	-- run between the corner irons rather than through them, and the side walls fit between the front and back.
	local T, CW = 0.24, 0.34                 -- plank thickness, corner iron width
	local GAP = 0.06                         -- the gap under the lid the light leaks out of
	local boltCol = Color3.fromRGB(78, 78, 74)
	local function bolt3(group, cf) add(P("Bolt", Vector3.new(0.05, 0.12, 0.12), CFrame.new(), boltCol, Enum.Material.Metal, Enum.PartType.Cylinder), cf * CFrame.Angles(0, math.rad(90), 0), group) end
	local function wall(group, w, rel, rotY, wrap)
		local f = rel * CFrame.Angles(0, rotY, 0)      -- (its local -Z faces out of the crate)
		local ph = (H - 0.4 - GAP) / 4
		for k = 0, 3 do
			add(P("Plank", Vector3.new(w, ph - 0.05, T), CFrame.new(), k % 2 == 0 and woodA or woodB, Enum.Material.WoodPlanks),
				f * CFrame.new(0, 0.4 + ph * (k + 0.5), 0), group)
		end
		-- corner irons, full height; on the side walls they wrap round the crate's edge over the ends of the front
		-- and back planks (an angle iron), still never inside them
		local cw = wrap and (CW + T + 0.1) or CW
		for _, sx in { -1, 1 } do
			local cx = wrap and sx * (w / 2 - CW + cw / 2) or sx * (w / 2 - CW / 2)
			add(P("Corner", Vector3.new(cw, H - 0.4, 0.1), CFrame.new(), iron, Enum.Material.Metal), f * CFrame.new(cx, 0.4 + (H - 0.4) / 2, -T / 2 - 0.05), group)
			for _, y in { 0.75, 0.4 + (H - 0.4) / 2, H - 0.4 } do bolt3(group, f * CFrame.new(sx * (w / 2 - CW / 2), y, -T / 2 - 0.13)) end
		end
		-- two bands between them, a little less proud than the irons, bolted at each end
		for _, y in { 1.3, H - 1.1 } do
			add(P("Band", Vector3.new(w - CW * 2, 0.24, 0.07), CFrame.new(), iron, Enum.Material.Metal), f * CFrame.new(0, y, -T / 2 - 0.035), group)
			for _, sx in { -1, 1 } do bolt3(group, f * CFrame.new(sx * (w / 2 - CW - 0.2), y, -T / 2 - 0.1)) end
		end
	end
	wall(walls.Front, W, CFrame.new(0, 0, -D / 2 + T / 2), 0)
	wall(walls.Back, W, CFrame.new(0, 0, D / 2 - T / 2), math.pi)
	wall(walls.Left, D - T * 2, CFrame.new(-W / 2 + T / 2, 0, 0), math.pi / 2, true)
	wall(walls.Right, D - T * 2, CFrame.new(W / 2 - T / 2, 0, 0), -math.pi / 2, true)
	-- stencil on the front
	do
		local st = add(P("Stencil", Vector3.new(W - 1.2, 2.1, 0.04), CFrame.new(), woodA, Enum.Material.WoodPlanks), CFrame.new(0, H * 0.55, -D / 2 - 0.03), walls.Front)
		st.Transparency = 1
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.CanvasSize = Vector2.new(520, 140); sg.LightInfluence = 1; sg.Parent = st
		local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 0.6); t.Font = Enum.Font.GothamBlack; t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(28, 24, 18); t.TextTransparency = 0.15; t.Text = "SUPPLY CRATE"; t.Parent = sg
		local t2 = t:Clone(); t2.Position = UDim2.fromScale(0, 0.62); t2.Size = UDim2.fromScale(1, 0.32); t2.Parent = sg
		-- (the crate's own name under it - unless that just says "Supply Crate" again: then depot markings)
		local cn = (opts.CrateName or ""):upper()
		t2.Text = (cn == "" or cn:find("SUPPLY CRATE", 1, true)) and ("ORDNANCE DEPT.  ·  LOT " .. math.random(100, 999)) or cn
	end
	-- the lid (hinged at the back top edge)
	local lid = {}
	-- (it sits exactly on the corner irons; its bands sit on top of it and run just past its edges)
	add(P("Lid", Vector3.new(W + 0.2, 0.3, D + 0.2), CFrame.new(), woodA, Enum.Material.WoodPlanks), CFrame.new(0, H + 0.15, 0), lid)
	for _, z in { -D / 2 + 0.7, 0, D / 2 - 0.7 } do
		add(P("LidBand", Vector3.new(W + 0.26, 0.1, 0.4), CFrame.new(), iron, Enum.Material.Metal), CFrame.new(0, H + 0.35, z), lid)
	end
	-- light leaking out of the lid seam
	local seam = add(P("Seam", Vector3.new(W - 0.03, GAP - 0.01, D - 0.03), CFrame.new(), rcol, Enum.Material.Neon), CFrame.new(0, H - GAP / 2, 0))
	seam.Transparency = 1
	-- (the glow sits up under the lid and shines UP and out of the seam: a point light low inside the crate
	-- leaked out under the walls and flooded the floor round the base)
	local inner = add(P("Inner", Vector3.one * 0.2, CFrame.new(), rcol, nil), CFrame.new(0, H - 0.3, 0)); inner.Transparency = 1
	local glow = Instance.new("SpotLight"); glow.Face = Enum.NormalId.Top; glow.Angle = 100; glow.Color = rcol; glow.Range = 0; glow.Brightness = 0; glow.Shadows = true; glow.Parent = inner
	-- chains: heavy forged iron links (each an oval ring, every other one turned 90 degrees), two runs crossing in
	-- an X on the front face and over the lid to the back, with a padlock hung where they cross
	local rigs = {}            -- rigid bits that move as one: { parts = { {p, off} }, cf = crate-local CFrame }
	local chainRigs = {}
	local LINK_L, LINK_W, WIRE = 0.8, 0.48, 0.115
	local PITCH = LINK_L - WIRE * 2.2
	local function rig(cf)
		local r = { parts = {}, cf = cf }
		table.insert(rigs, r)
		return r
	end
	local function rigPart(r, p, off)
		table.insert(r.parts, { p, off })
		add(p, r.cf * off)
		return p
	end
	-- a cylinder of thickness th from local point u to v (a bar of a link, a segment of the shackle)
	local function bar(r, name, u: Vector3, v: Vector3, th, col, mat)
		local d = v - u
		local p = P(name, Vector3.new(d.Magnitude + th * 0.3, th, th), CFrame.new(), col, mat or Enum.Material.Metal, Enum.PartType.Cylinder)
		p.CastShadow = false
		-- (the cylinder's axis is its X: point X along u->v)
		local mid = (u + v) / 2
		local look = CFrame.lookAt(mid, mid + d) * CFrame.Angles(0, math.rad(90), 0)
		return rigPart(r, p, look)
	end
	local function link(cf, col)
		local r = rig(cf)
		local sx, sz = LINK_W / 2 - WIRE / 2, LINK_L / 2 - WIRE / 2
		local c = math.min(sx, sz) * 0.6
		-- an octagon of round bar in the link's XZ plane: two long sides, two ends, four corners
		local pts = {
			Vector3.new(sx, 0, -sz + c), Vector3.new(sx, 0, sz - c), Vector3.new(sx - c, 0, sz), Vector3.new(-sx + c, 0, sz),
			Vector3.new(-sx, 0, sz - c), Vector3.new(-sx, 0, -sz + c), Vector3.new(-sx + c, 0, -sz), Vector3.new(sx - c, 0, -sz),
		}
		for k = 1, 8 do bar(r, "Link", pts[k], pts[k % 8 + 1], WIRE, col) end
		table.insert(chainRigs, r)
		return r
	end
	local ironA, ironB = Color3.fromRGB(86, 86, 84), Color3.fromRGB(70, 70, 68)
	-- each chain is one continuous string of interlinked links, running OUT from the padlock: the four chains
	-- are joined only by the lock's shackle, so when it opens they come apart and fall away as whole chains
	local chains = {}
	local function chainPath(pts, flatFirst)
		local ch = { nodes = {} }
		local k = 0
		for i = 1, #pts - 1 do
			local a, b = pts[i], pts[i + 1]
			local d = b - a
			local n = math.max(1, math.floor(d.Magnitude / PITCH + 0.5))
			for j = 0, n - 1 do
				local pos = a + d * ((j + 0.5) / n)
				local turn = ((k + (flatFirst and 1 or 0)) % 2) * math.pi / 2
				local r = link(CFrame.lookAt(pos, pos + d) * CFrame.Angles(0, 0, turn), (k % 3 == 0) and ironB or ironA)
				table.insert(ch.nodes, { r = r, p = pos, pp = pos, turn = turn })
				k += 1
			end
		end
		for i = 2, #ch.nodes do ch.nodes[i].L = (ch.nodes[i].p - ch.nodes[i - 1].p).Magnitude end
		table.insert(chains, ch)
	end
	-- (the chains are kept clear of the frame and lid: a link is LINK_W across when it stands on edge)
	local fz, top = -D / 2 - 0.1 - LINK_W / 2 - 0.04, H + 0.4 + LINK_W / 2 + 0.03
	-- where the two runs cross on the front face: the padlock's shackle passes through the end link of each chain
	local cross = Vector3.new(0, (0.75 + top) / 2, fz)
	-- up to the top corners and over the lid to the back; down to the bottom corners
	local sxo, bzo = W / 2 + 0.1 + LINK_W / 2 + 0.04, D / 2 + 0.1 + LINK_W / 2 + 0.04
	chainPath({ cross, Vector3.new(sxo, top, fz), Vector3.new(sxo, top, bzo) })
	chainPath({ cross, Vector3.new(-sxo, top, fz), Vector3.new(-sxo, top, bzo) }, true)
	chainPath({ cross, Vector3.new(-sxo, 0.75, fz) }, true)
	chainPath({ cross, Vector3.new(sxo, 0.75, fz) })
	-- the padlock: a heavy brass body with rounded sides, a steel shackle threaded through both chains where they
	-- cross. The shackle has a long leg (it pivots on that, in the body) and a short one that springs free.
	local lockCF = CFrame.new(cross + Vector3.new(0, 0, -0.32))
	local lock = rig(lockCF)
	local brass, brassD = Color3.fromRGB(176, 136, 58), Color3.fromRGB(128, 96, 40)
	local steel = Color3.fromRGB(176, 178, 182)
	local SR, ST = 0.3, 0.17           -- shackle radius, thickness
	local arcY = -0.18                 -- centre of the shackle's arc (the chains pass through the top of it)
	local bodyTop = arcY - 0.42
	local BW, BH, BD = 0.86, 1.2, 0.5
	-- a laminated body: a stack of brass plates with a hairline between each (every piece stands on the one
	-- below, none inside another), a heavier lip plate top and bottom
	local lockBody
	do
		local NPL, inner = 7, BH - 0.2
		local plh = inner / NPL
		for i = 0, NPL - 1 do
			local pl = rigPart(lock, P("LockBody", Vector3.new(BW + BD - 0.04, plh - 0.012, BD - 0.02), CFrame.new(), i % 2 == 0 and brass or brass:Lerp(brassD, 0.25), Enum.Material.Metal),
				CFrame.new(0, bodyTop - 0.1 - plh * (i + 0.5), 0))
			lockBody = lockBody or pl
		end
	end
	rigPart(lock, P("LockTop", Vector3.new(BW + BD, 0.1, BD), CFrame.new(), brassD, Enum.Material.Metal), CFrame.new(0, bodyTop - 0.05, 0))
	rigPart(lock, P("LockBase", Vector3.new(BW + BD, 0.1, BD), CFrame.new(), brassD, Enum.Material.Metal), CFrame.new(0, bodyTop - BH + 0.05, 0))
	-- keyhole: a round escutcheon on the face, and on that the hole with its slot below (touching, not stacked)
	local fzL = -(BD - 0.02) / 2
	local kY = bodyTop - BH * 0.6
	rigPart(lock, P("Escutcheon", Vector3.new(0.04, 0.34, 0.34), CFrame.new(), brassD, Enum.Material.Metal, Enum.PartType.Cylinder), CFrame.new(0, kY, fzL - 0.02) * CFrame.Angles(0, math.rad(90), 0))
	rigPart(lock, P("Keyhole", Vector3.new(0.012, 0.14, 0.14), CFrame.new(), Color3.fromRGB(24, 18, 10), nil, Enum.PartType.Cylinder), CFrame.new(0, kY, fzL - 0.046) * CFrame.Angles(0, math.rad(90), 0))
	rigPart(lock, P("Keyhole", Vector3.new(0.05, 0.09, 0.012), CFrame.new(), Color3.fromRGB(24, 18, 10), nil), CFrame.new(0, kY - 0.07 - 0.045, fzL - 0.046))
	-- the shackle (its own rig, so it can lift and swing; offsets relative to the long leg's axis at the arc's height)
	local pivot0 = CFrame.new(SR, arcY, 0)
	local shackle = rig(lockCF * pivot0)
	shackle.parent = lock
	local function sbar(u, v) bar(shackle, "Shackle", u - pivot0.Position, v - pivot0.Position, ST, steel) end
	local NSEG = 8
	for k = 0, NSEG - 1 do
		local t0, t1 = math.pi * k / NSEG, math.pi * (k + 1) / NSEG
		sbar(Vector3.new(SR * math.cos(t0), arcY + SR * math.sin(t0), 0), Vector3.new(SR * math.cos(t1), arcY + SR * math.sin(t1), 0))
	end
	sbar(Vector3.new(SR, arcY, 0), Vector3.new(SR, bodyTop - 0.75, 0))      -- long leg (pivot), deep in the body
	sbar(Vector3.new(-SR, arcY, 0), Vector3.new(-SR, bodyTop - 0.3, 0))     -- short leg, latched
	local lockC = cross + Vector3.new(0, -0.5, -0.32)

	-- loose pieces (chains, padlock, lid, ground chunks) fly on a little hand-rolled ballistic sim: the set is too
	-- far from your character for Roblox physics to run on it
	local loose, flying = {}, {}
	local floorY = spot.Y
	local GRAV = 140
	-- what loose things land on (in the crate's frame): the pallet in the middle, and once they're down, the
	-- fallen walls round it - so nothing ever comes to rest inside either
	local wallsDown = false
	local rubbleL = {}      -- broken concrete lying round a legendary's landing: { local pos, radius, top }
	local function floorLocal(lp)
		local ax, az = math.abs(lp.X), math.abs(lp.Z)
		if ax < plinthW / 2 and az < plinthD / 2 then return palletTop end
		if wallsDown then
			local L = H - 0.2
			if (ax < W / 2 + 0.15 and az < D / 2 + L) or (az < D / 2 + 0.15 and ax < W / 2 + L) then return 0.68 end
		end
		-- (chains and the padlock come to rest ON the rubble, not inside it)
		for _, r in rubbleL do
			local dx, dz = lp.X - r[1].X, lp.Z - r[1].Z
			if dx * dx + dz * dz < r[2] * r[2] then return r[3] end
		end
		-- (just above the hairline cracks on the concrete)
		return 0.012
	end
	local function fling(p, v, w)
		p.Anchored = true; p.CanCollide = false
		loose[p] = true
		table.insert(flying, { p = p, v = v, w = w or Vector3.zero })
	end
	local physConn = RunService.RenderStepped:Connect(function(dt)
		-- (scene time: debris hangs in the air through the slow motion too)
		dt = math.min(dt, 1 / 30) * speed
		for i = #flying, 1, -1 do
			local f = flying[i]
			local p = f.p
			if not p.Parent then table.remove(flying, i); continue end
			f.v += Vector3.new(0, -GRAV * dt, 0)
			local pos = p.Position + f.v * dt
			local half = math.min(p.Size.X, p.Size.Y, p.Size.Z) / 2
			local rest = false
			local fl = floorY + floorLocal(base:PointToObjectSpace(pos))
			if pos.Y < fl + half then
				pos = Vector3.new(pos.X, fl + half, pos.Z)
				if math.abs(f.v.Y) < 6 then
					f.v = Vector3.new(f.v.X * 0.4, 0, f.v.Z * 0.4); f.w *= 0.3
					rest = f.v.Magnitude < 0.6
				else
					f.v = Vector3.new(f.v.X * 0.6, -f.v.Y * 0.3, f.v.Z * 0.6); f.w *= 0.55
				end
			end
			p.CFrame = CFrame.new(pos) * p.CFrame.Rotation * CFrame.Angles(f.w.X * dt, f.w.Y * dt, f.w.Z * dt)
			if rest then table.remove(flying, i) end
		end
	end)
	table.insert(A.conns, physConn)
	local function rnd3(s) return Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * s end

	local crateCF = base * CFrame.new(0, 48, 0) * CFrame.Angles(0.25, 0.6, -0.15)
	local function placeAll() for p, rel in parts do if not loose[p] then p.CFrame = crateCF * rel end end end
	placeAll()

	-- ---------- 1. the drop ----------
	-- (the parachute drop starts under the fade-in, already on its way down)
	wait(rank >= 5 and 0.5 or 0)
	-- LEGENDARY AND ABOVE: a drop of its own. The depot goes dark, the floodlights die one by one, thunder rolls,
	-- a shaft of light comes down out of the sky onto the pad, a target ring pulses on the concrete - and the
	-- crate, banded in the rarity's metal, comes slowly down the shaft before it slams in
	local legend = rank >= 5
	-- how far above Legendary: 1 Legendary, 2 Mythic, 3 Unique, 4 Exotic. Everything scales with it.
	local tier = math.max(0, rank - 4)
	local LEVH = 2.6 + math.max(0, tier - 1) * 0.5
	-- a lightning bolt from the clouds to a point on the ground (Mythic and above)
	-- (a jagged main stroke that forks: a thin white-hot core, a soft glow in the rarity's colour round every
	-- stroke, a double flicker, a strike crack and a crackle where it lands and the thunder rolling in after)
	local function bolt(to, power)
		power = power or 1
		local from = to + Vector3.new(math.random(-20, 20), 120, math.random(-20, 20))
		local function path(a, b, n, jag)
			local pts = { a }
			for i = 1, n - 1 do
				table.insert(pts, a:Lerp(b, i / n) + Vector3.new(math.random() - 0.5, (math.random() - 0.5) * 0.25, math.random() - 0.5) * jag * (1 - i / n * 0.5))
			end
			table.insert(pts, b)
			return pts
		end
		local core = rcol:Lerp(Color3.new(1, 1, 1), 0.75)
		local segs, glows = {}, {}
		local function draw(pts, th)
			for i = 1, #pts - 1 do
				local a, b = pts[i], pts[i + 1]
				local s = P("Bolt", Vector3.new(th, th, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), core, Enum.Material.Neon)
				s.CastShadow = false; table.insert(segs, s)
			end
			local h = P("BoltGlow", Vector3.one * 0.2, CFrame.new(pts[1]), Color3.new(), nil); h.Transparency = 1
			local prev
			for _, q in pts do
				local at = Instance.new("Attachment"); at.Position = q - pts[1]; at.Parent = h
				if prev then
					local bm = Instance.new("Beam"); bm.Attachment0 = prev; bm.Attachment1 = at; bm.FaceCamera = true; bm.Segments = 1
					bm.Width0 = th * 9; bm.Width1 = th * 9; bm.LightEmission = 1; bm.LightInfluence = 0; bm.Brightness = 2
					bm.Color = ColorSequence.new(rcol:Lerp(Color3.new(1, 1, 1), 0.3)); bm.Transparency = NumberSequence.new(0.45)
					bm.Texture = TEX_SMOKE; bm.TextureMode = Enum.TextureMode.Stretch; bm.Parent = h
					table.insert(glows, bm)
				end
				prev = at
			end
			table.insert(segs, h)
		end
		local main = path(from, to, 16, 10)
		draw(main, 0.22 * power)
		-- forks off the main stroke, heading down and away
		for _ = 1, 2 + math.random(0, 1) do
			local i = math.random(4, 12)
			local a = main[i]
			local dir = (main[i + 1] - a).Unit + Vector3.new(math.random() - 0.5, -0.2, math.random() - 0.5) * 1.4
			draw(path(a, a + dir.Unit * (8 + math.random() * 14), 6, 3), 0.11 * power)
		end
		local lp = P("BoltLight", Vector3.one * 0.2, CFrame.new(to + Vector3.new(0, 6, 0)), Color3.new(), nil); lp.Transparency = 1
		local pl = Instance.new("PointLight"); pl.Range = 60; pl.Brightness = math.min(5, 3.5 * power); pl.Color = rcol:Lerp(Color3.new(1, 1, 1), 0.5); pl.Parent = lp
		local fl = Instance.new("Frame"); fl.BorderSizePixel = 0; fl.Size = UDim2.fromScale(1, 1); fl.BackgroundColor3 = Color3.new(1, 1, 1); fl.BackgroundTransparency = 0.82; fl.ZIndex = 39; fl.Parent = ui
		tw(fl, 0.22, { BackgroundTransparency = 1 }); Debris:AddItem(fl, 0.3)
		sound(SND.Strike, to, 0.9 * power, 0.9 + math.random() * 0.25)
		sound(SND.Zap, to, 0.6, 0.8 + math.random() * 0.3)
		sfx(SND.ThunderFar, 0.28 * power, 0.85 + math.random() * 0.25, 0.35 + math.random() * 0.5)
		-- the flicker: on, off, on again, then gone
		task.delay(0.06, function() for _, s in segs do if s:IsA("BasePart") then s.Transparency = 1 end end; for _, g in glows do g.Enabled = false end; pl.Enabled = false end)
		task.delay(0.1, function() for _, s in segs do if s:IsA("BasePart") and s.Name == "Bolt" then s.Transparency = 0 end end; for _, g in glows do g.Enabled = true end; pl.Enabled = true end)
		task.delay(0.2, function() for _, s in segs do if s.Parent and s.Name == "Bolt" then tw(s, 0.18, { Transparency = 1 }) end end; for _, g in glows do g.Transparency = NumberSequence.new(0.8) end; tw(pl, 0.18, { Brightness = 0 }) end)
		task.delay(0.42, function() for _, s in segs do if s.Parent then s:Destroy() end end; lp:Destroy() end)
		local sp = P("BoltHit", Vector3.one * 0.2, CFrame.new(to + Vector3.new(0, 0.3, 0)), Color3.new(), nil); sp.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SPARK; e.Color = ColorSequence.new(rcol, Color3.new(1, 1, 1)); e.LightEmission = 1
		e.Size = NumberSequence.new(0.4, 0); e.Lifetime = NumberRange.new(0.3, 0.7); e.Speed = NumberRange.new(8, 18); e.SpreadAngle = Vector2.new(70, 70)
		e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0, -30, 0); e.Parent = sp; e:Emit(18)
		Debris:AddItem(sp, 1.2)
	end
	local L0 = { Brightness = Lighting.Brightness, ExposureCompensation = Lighting.ExposureCompensation, OutdoorAmbient = Lighting.OutdoorAmbient, Ambient = Lighting.Ambient }
	local stageLights = {}
	local landed = false
	local skyBeam
	local skyLights = {}
	if legend then
		-- (each floodlight: its light and its glowing lens go out together)
		for _, l in stage:GetDescendants() do
			if l:IsA("Light") then
				local lens = l.Parent and l.Parent:IsA("BasePart") and l.Parent.Material == Enum.Material.Neon and l.Parent or nil
				if not lens and l.Parent then for _, s in l.Parent.Parent and l.Parent.Parent:GetChildren() or {} do if s.Name == "Lens" and (s.Position - l.Parent.Position).Magnitude < 2 then lens = s end end end
				table.insert(stageLights, { l, l.Brightness, l.Enabled, lens, lens and lens.Material, lens and lens.Color })
			end
		end
		A.stageLights = stageLights
		tw(Lighting, 1.6, { Brightness = 0.45, ExposureCompensation = -0.7, OutdoorAmbient = Color3.fromRGB(60, 54, 62), Ambient = Color3.fromRGB(40, 36, 44) })
		for i, e in stageLights do
			task.delay((0.25 + i * 0.14) / speed, function()
				if not e[1].Parent then return end
				e[1].Enabled = false
				if e[4] then e[4].Material = Enum.Material.Glass; e[4].Color = Color3.fromRGB(40, 38, 34) end
				if e[1].Parent:IsA("BasePart") then sound(SND.Click, e[1].Parent.Position, 0.7, 0.55) end
			end)
		end
		-- thunder rolling in, the wind getting up, the clouds closing over
		sfx(SND.ThunderFar, 0.75, 1)
		sfx(SND.Thunder2, 0.55, 0.85, 1.4 / speed)
		local wind = sfx(SND.Wind, 0, 1, nil, true); wind.Looped = true; wind.TimePosition = math.random(5, 60)
		tw(wind, 2, { Volume = 0.32 * vol }); A.wind = wind
		do
			local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds")
			local made = false
			if not clouds then clouds = Instance.new("Clouds"); clouds.Cover = 0; clouds.Density = 0; clouds.Parent = workspace.Terrain; made = true end
			local c0 = { Cover = clouds.Cover, Density = clouds.Density, Color = clouds.Color }
			local en0 = clouds.Enabled
			clouds.Enabled = true
			tw(clouds, 1.8, { Cover = math.min(0.9, 0.7 + tier * 0.05), Density = 0.6, Color = Color3.fromRGB(104, 98, 116):Lerp(rcol, 0.12) })
			A.cloudsBack = function(t)
				if not clouds.Parent then return end
				if t then tw(clouds, t, c0) else for k, v in c0 do clouds[k] = v end; clouds.Enabled = en0; if made then clouds:Destroy() end end
			end
		end
		-- the shaft of light out of the sky
		local b0 = P("SkyBeamBase", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 0.3, 0)), Color3.new(), nil); b0.Transparency = 1
		local b1 = P("SkyBeamTop", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 160, 0)), Color3.new(), nil); b1.Transparency = 1
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment"); a0.Parent = b0; a1.Parent = b1
		skyBeam = Instance.new("Beam"); skyBeam.Attachment0 = a0; skyBeam.Attachment1 = a1; skyBeam.FaceCamera = true; skyBeam.Width0 = 5; skyBeam.Width1 = 9
		skyBeam.LightEmission = 1; skyBeam.LightInfluence = 0; skyBeam.Brightness = 2; skyBeam.Color = ColorSequence.new(rcol:Lerp(Color3.new(1, 1, 1), 0.4), rcol)
		skyBeam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.35, 0.78), NumberSequenceKeypoint.new(1, 1) })
		skyBeam.Texture = "rbxasset://textures/particles/smoke_main.dds"; skyBeam.TextureMode = Enum.TextureMode.Stretch; skyBeam.TextureSpeed = 0.15
		-- dust motes hanging in the shaft
		local mo = P("Motes", Vector3.new(4, 30, 4), CFrame.new(spot + Vector3.new(0, 15, 0)), Color3.new(), nil); mo.Transparency = 1
		local me = Instance.new("ParticleEmitter"); me.Texture = TEX_SPARK; me.Color = ColorSequence.new(rcol:Lerp(Color3.new(1, 1, 1), 0.5)); me.LightEmission = 1
		me.Size = NumberSequence.new(0.18, 0); me.Lifetime = NumberRange.new(2, 4); me.Speed = NumberRange.new(0.3, 1); me.Rate = 30; me.Shape = Enum.ParticleEmitterShape.Box; me.Parent = mo
		task.delay(6, function() me.Enabled = false end); skyBeam.Parent = b0
		local bl = Instance.new("SpotLight"); bl.Face = Enum.NormalId.Bottom; bl.Angle = 40; bl.Range = 40; bl.Brightness = 2; bl.Color = rcol; bl.Parent = b1
		local bl2 = P("SkyBeamLight", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 18, 0)), Color3.new(), nil); bl2.Transparency = 1
		local sl2 = Instance.new("SpotLight"); sl2.Face = Enum.NormalId.Bottom; sl2.Angle = 50; sl2.Range = 30; sl2.Brightness = 2; sl2.Color = rcol; sl2.Parent = bl2
		skyLights = { bl, sl2 }
		-- the target ring pulsing out on the concrete until it lands
		task.spawn(function()
			while not landed and fx.Parent do
				shockRing(0.03, 10, 1.2, rcol, Enum.Material.Neon, 0.3, 0.45)
				task.wait(0.45 / speed)
			end
		end)
		-- MYTHIC and above: a storm. Lightning strikes all round the pad until the crate lands (more, closer and
		-- heavier the rarer it is)
		if tier >= 2 then
			task.spawn(function()
				task.wait(0.7 / speed)
				while not landed and fx.Parent do
					local a, r = math.random() * math.pi * 2, math.random(14, 46 - tier * 5)
					bolt(spot + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), 0.7 + tier * 0.15)
					task.wait((1.3 - tier * 0.25) * (0.5 + math.random()) / speed)
				end
			end)
		end
		-- UNIQUE and above: the whole sky takes on the rarity's colour
		if tier >= 3 then tw(cc, 2, { TintColor = rcol:Lerp(Color3.new(1, 1, 1), 0.8), Saturation = 0.1 }) end
		-- EXOTIC: two more shafts spiral down round the main one
		if tier >= 4 then
			for k = 1, 2 do
				local t0 = P("Spiral", Vector3.one * 0.2, CFrame.new(spot), Color3.new(), nil); t0.Transparency = 1
				local t1 = P("Spiral", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 140, 0)), Color3.new(), nil); t1.Transparency = 1
				local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment"); a0.Parent = t0; a1.Parent = t1
				local bm = skyBeam:Clone(); bm.Attachment0 = a0; bm.Attachment1 = a1; bm.Width0 = 2; bm.Width1 = 4; bm.Parent = t0
				local ph = k * math.pi
				local c
				c = RunService.RenderStepped:Connect(function()
					if landed or not t0.Parent then c:Disconnect(); if t0.Parent then t0:Destroy(); t1:Destroy() end return end
					local a = os.clock() * 1.6 + ph
					t0.CFrame = CFrame.new(spot + Vector3.new(math.cos(a) * 7, 0.3, math.sin(a) * 7))
					t1.CFrame = CFrame.new(spot + Vector3.new(math.cos(a + 1.2) * 24, 140, math.sin(a + 1.2) * 24))
				end)
				table.insert(A.conns, c)
			end
			skyBeam.Width0 = 8; skyBeam.Width1 = 13
		end
		-- the crate: its bands and corner irons in the rarity's metal, a glowing trim
		for p in parts do
			if p.Name == "Band" or p.Name == "Corner" then p.Color = rcol:Lerp(Color3.fromRGB(40, 32, 20), 0.35); p.Material = Enum.Material.Metal; p.Reflectance = 0.25 end
		end
		camTarget = (base * CFrame.new(3, 2.2, -14)).Position
		wait(2.4)
	end
	if legend then
		sound(SND.Whoosh, spot + Vector3.new(0, 20, 0), 1.0, 0.4)
		local t0 = os.clock()
		local FALL = 2.1
		while true do
			local t = (os.clock() - t0) * speed
			if t >= FALL then break end
			local s = t / FALL
			local y = 48 * (1 - s * s)
			crateCF = base * CFrame.new(0, y, 0) * CFrame.Angles(0.25 * (1 - s), 0.6 * (1 - s), -0.15 * (1 - s))
			-- (the camera follows it down out of the sky)
			focus = (crateCF * CFrame.new(0, H * 0.5, 0)).Position:Lerp(camAt, s * s)
			placeAll()
			RunService.RenderStepped:Wait()
		end
	else
		-- BELOW LEGENDARY: a proper supply drop. The crate comes down out of the sky under a cargo parachute,
		-- swinging; a few metres up the risers are cut and it drops the rest of the way and slams in
		local chute = {}            -- canopy panel -> CFrame relative to the canopy's rim centre
		local CR, CH = 8.6, 4.2     -- canopy radius and height
		local NG, NB = 14, 4        -- gores round, bands up
		local cloth = { Color3.fromRGB(212, 204, 180), Color3.fromRGB(100, 104, 72) }
		local function sph(l, a) return Vector3.new(math.cos(l) * CR * math.cos(a), CH * math.sin(a), math.sin(l) * CR * math.cos(a)) end
		for b = 0, NB - 1 do
			local a0, a1 = b / NB * math.rad(84), (b + 1) / NB * math.rad(84)
			for g = 0, NG - 1 do
				local l0, l1 = g / NG * math.pi * 2, (g + 1) / NG * math.pi * 2
				local bl, br, tl, tr = sph(l0, a0), sph(l1, a0), sph(l0, a1), sph(l1, a1)
				local bot, top = (bl + br) / 2, (tl + tr) / 2
				local right = (br - bl).Unit
				local up = (top - bot)
				local rel = CFrame.fromMatrix((bot + top) / 2, right, up.Unit)
				-- (each panel is its gore's exact tapered shape - a strip as wide as the gore's top edge and a thin
				-- wedge either side out to the wider bottom corners - so neighbours meet edge to edge, never over
				-- one another)
				local wt, wb, h = (tr - tl).Magnitude, (br - bl).Magnitude, up.Magnitude * 0.985
				local col = cloth[g % 2 + 1]
				local p = P("Canopy", Vector3.new(wt * 0.995, h, 0.02), rel, col, Enum.Material.Fabric)
				chute[p] = rel
				local a = (wb - wt) / 2 * 0.99
				if a > 0.01 then
					for _, sd in { 1, -1 } do
						local wr = rel * CFrame.fromMatrix(Vector3.new(sd * (wt / 2 + a / 2), 0, 0), Vector3.new(0, 0, sd), Vector3.yAxis)
						local wdg = Instance.new("WedgePart"); wdg.Name = "Canopy"; wdg.Size = Vector3.new(0.02, h, a); wdg.Color = col; wdg.Material = Enum.Material.Fabric
						wdg.Anchored = true; wdg.CanCollide = false; wdg.CanQuery = false; wdg.CanTouch = false; wdg.CFrame = wr; wdg.Parent = fx
						chute[wdg] = wr
					end
				end
			end
		end
		do
			local rel = CFrame.new(0, CH * math.sin(math.rad(84)) + 0.06, 0) * CFrame.Angles(0, 0, math.rad(90))
			local v = P("Canopy", Vector3.new(0.06, CR * math.cos(math.rad(84)) * 2, CR * math.cos(math.rad(84)) * 2), rel, cloth[2], Enum.Material.Fabric, Enum.PartType.Cylinder)
			chute[v] = rel
		end
		-- shroud lines from every gore to a confluence above the crate, and four webbing risers down to its corners
		local rimA = P("ChuteRim", Vector3.one * 0.2, CFrame.new(), Color3.new(), nil); rimA.Transparency = 1
		local conf = P("ChuteConf", Vector3.one * 0.2, CFrame.new(), Color3.new(), nil); conf.Transparency = 1
		local ris = P("ChuteRiser", Vector3.one * 0.2, CFrame.new(), Color3.new(), nil); ris.Transparency = 1
		local ca = Instance.new("Attachment"); ca.Parent = conf
		local lines, risers = {}, {}
		local function line(a0, a1, w, col)
			local bm = Instance.new("Beam"); bm.Attachment0 = a0; bm.Attachment1 = a1; bm.Width0 = w; bm.Width1 = w; bm.FaceCamera = true; bm.Segments = 1
			bm.Color = ColorSequence.new(col); bm.LightInfluence = 1; bm.Transparency = NumberSequence.new(0); bm.Parent = a0.Parent
			return bm
		end
		for g = 0, NG - 1 do
			local a = Instance.new("Attachment"); a.Position = sph(g / NG * math.pi * 2, 0) * 0.98; a.Parent = rimA
			table.insert(lines, line(a, ca, 0.045, Color3.fromRGB(196, 190, 170)))
		end
		for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			local a = Instance.new("Attachment"); a.Position = Vector3.new(c[1] * (W / 2 - 0.35), H + 0.4, c[2] * (D / 2 - 0.35)); a.Parent = ris
			table.insert(risers, line(a, ca, 0.14, Color3.fromRGB(82, 84, 58)))
		end
		local HANG = H + 2.6 + 10.5      -- crate base to the canopy rim
		local function placeChute(canopyCF)
			local list, cfs = {}, {}
			-- (the canopy breathes as the air spills and refills it)
			local bth = 1 + math.sin(os.clock() * 4.2) * 0.025
			for p, rel in chute do table.insert(list, p); table.insert(cfs, canopyCF * CFrame.new(rel.Position * Vector3.new(bth, 1 / bth, bth)) * rel.Rotation) end
			workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
			rimA.CFrame = canopyCF
		end
		-- (a low camera looking up into the sky at it, the lens a little long)
		camTarget = (base * CFrame.new(6, 2.6, -24)).Position
		camFov = 58
		sound(SND.Whoosh, spot + Vector3.new(0, 30, 0), 0.55, 0.32)
		-- the transport droning away overhead, and the canopy snapping full of air
		sfx(SND.Plane, 0.45, 0.9)
		sfx(SND.Cloth, 0.55, 1.1)
		local DESC, Y0, Y1 = 1.35, 24, 6.5
		local t0 = os.clock()
		local nextFlap = 0.3
		local pivotCF, swing
		while true do
			local t = (os.clock() - t0) * speed
			if t >= DESC then break end
			local s = t / DESC
			-- (it's still slowing as the canopy bites at first, then sinks steadily)
			local sy = s * 0.7 + (1 - (1 - s) ^ 2) * 0.3
			local y = Y0 + (Y1 - Y0) * sy
			swing = Vector3.new(math.sin(t * 1.9 + 0.6) * 0.07, 0, math.sin(t * 2.3) * 0.13 * (1 - s * 0.4))
			pivotCF = base * CFrame.new(math.sin(t * 0.9) * 1.4 - 1.4 * (1 - s), y + HANG, 0) * CFrame.Angles(0, t * 0.25, 0)
			crateCF = pivotCF * CFrame.Angles(swing.X, 0, swing.Z) * CFrame.new(0, -HANG, 0)
			placeChute(pivotCF * CFrame.Angles(swing.X * 0.35, 0, swing.Z * 0.35) * CFrame.Angles(math.sin(t * 5.1) * 0.015, 0, math.sin(t * 4.3) * 0.015))
			conf.CFrame = crateCF * CFrame.new(0, H + 2.6, 0); ris.CFrame = crateCF
			focus = (crateCF * CFrame.new(0, H * 0.5 + 3, 0)).Position:Lerp(camAt, s * s * 0.6)
			if t >= nextFlap then
				sound(SND.Whoosh, crateCF.Position + Vector3.new(0, HANG, 0), 0.22, 0.45 + math.random() * 0.2)
				nextFlap = t + 0.45 + math.random() * 0.3
			end
			placeAll()
			RunService.RenderStepped:Wait()
		end
		-- the risers are cut: they whip up and away, the canopy sails off downwind and collapses
		sound(SND.Click, crateCF.Position + Vector3.new(0, H + 2, 0), 1.1, 1.35)
		sound(SND.Chain, crateCF.Position + Vector3.new(0, H + 2, 0), 0.5, 1.4)
		sound(SND.Whoosh, crateCF.Position, 0.8, 0.85)
		for _, r in risers do r:Destroy() end
		do
			local c0 = pivotCF * CFrame.Angles(swing.X * 0.35, 0, swing.Z * 0.35)
			local conf0 = conf.CFrame
			local rels = {}
			for p, rel in chute do rels[p] = rel end
			task.spawn(function()
				local el = 0
				while el < 2.4 and rimA.Parent do
					local k = el / 2.4
					local off = base:VectorToWorldSpace(Vector3.new(-16 * k, 5 * k - 12 * k * k, 5 * k))
					local cf = CFrame.new(c0.Position + off) * c0.Rotation * CFrame.Angles(0, 0, math.rad(80) * k * k) * CFrame.Angles(math.rad(-25) * k, 0, 0)
					placeChute(cf)
					conf.CFrame = conf0:Lerp(cf * CFrame.new(0, -5, 0), math.min(1, k * 2.5))
					if k > 0.55 then
						local f = (k - 0.55) / 0.45
						for p in chute do p.Transparency = f end
						for _, l in lines do l.Transparency = NumberSequence.new(f) end
					end
					el += RunService.RenderStepped:Wait() * speed
				end
				for p in chute do p:Destroy() end
				rimA:Destroy(); conf:Destroy(); ris:Destroy()
			end)
		end
		-- ... and the crate drops the last few metres, righting itself as it falls
		camTarget = camFrom.Position; camFov = 70
		local cf0 = crateCF
		local FALL = 0.36
		local tf = os.clock()
		while true do
			local t = (os.clock() - tf) * speed
			if t >= FALL then break end
			local s = t / FALL
			local p = cf0.Position:Lerp(base.Position, s) 
			p = Vector3.new(p.X, base.Position.Y + (cf0.Position.Y - base.Position.Y) * (1 - s * s), p.Z)
			crateCF = CFrame.new(p) * cf0.Rotation:Lerp(base.Rotation, s)
			focus = (crateCF * CFrame.new(0, H * 0.5, 0)).Position:Lerp(camAt, s)
			placeAll()
			RunService.RenderStepped:Wait()
		end
	end
	crateCF = base; placeAll()
	-- ---------- the slam ----------
	focus = camAt
	cam.FieldOfView = 84
	shakeAmt = 1.6
	landed = true
	if legend then
		-- the rarer it is, the harder it hits
		shakeAmt = 2.6 + (tier - 1) * 0.8
		cam.FieldOfView = 84 + tier * 4
		if tier >= 2 then
			-- a bolt hits the crate itself as it lands
			bolt(spot + Vector3.new(0, H, 0), 1 + tier * 0.2)
			for k = 1, 10 * tier do
				local c = P("Chunk", Vector3.new(math.random() + 0.3, math.random() * 0.5 + 0.2, math.random() + 0.3) * 0.5, CFrame.new(spot + Vector3.new(0, 0.6, 0)), gcol:Lerp(Color3.new(0, 0, 0), math.random() * 0.3), Enum.Material.Concrete)
				local ang = math.random() * math.pi * 2
				fling(c, Vector3.new(math.cos(ang), 0, math.sin(ang)) * (16 + math.random() * 14 * tier) + Vector3.new(0, 20 + math.random() * 18 * tier, 0), rnd3(25))
				task.delay(1.4, function() if c.Parent then tw(c, 0.5, { Transparency = 1 }) end end)
				Debris:AddItem(c, 2)
			end
		end
		if tier >= 3 then
			-- the shock blows the dust off everything in a wall
			local a = P("DustWall", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 0.6, 0)) * CFrame.Angles(math.rad(90), 0, 0), Color3.new(), nil); a.Transparency = 1
			local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(dustCol)
			e.Size = NumberSequence.new(3, 9); e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(1.6, 3); e.Speed = NumberRange.new(30, 46); e.Drag = 3; e.SpreadAngle = Vector2.new(180, 6)
			e.EmissionDirection = Enum.NormalId.Front; e.Rotation = NumberRange.new(0, 360); e.Parent = a; e:Emit(60 + tier * 15)
			Debris:AddItem(a, 4)
		end
		-- the pad shatters round it: broken concrete lying on the slab in a ring, every piece clear of the others
		do
			local placed = {}
			local nR = 12 + tier * 6
			for i = 1, nR * 2 do
				if #placed >= nR then break end
				local a = math.random() * math.pi * 2
				local dx, dz = math.cos(a), math.sin(a)
				local kk = 1 / math.max(math.abs(dx) / (W / 2), math.abs(dz) / (D / 2)) + 2.1 + math.random() * 1.4
				local sz = Vector3.new(0.45 + math.random() * 0.55, 0.16 + math.random() * 0.2, 0.35 + math.random() * 0.45)
				local pos = spot + Vector3.new(dx * kk, 0.012 + sz.Y / 2, dz * kk)
				local rad = Vector3.new(sz.X, 0, sz.Z).Magnitude / 2
				local ok = true
				for _, q in placed do if (q[1] - pos).Magnitude < q[2] + rad + 0.05 then ok = false; break end end
				if ok then
					table.insert(placed, { pos, rad })
					local lpos = base:PointToObjectSpace(pos)
					table.insert(rubbleL, { lpos, rad, lpos.Y + sz.Y / 2 + 0.01 })
					local rb = P("Rubble", sz, CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi * 2, 0), gcol:Lerp(Color3.new(0, 0, 0), math.random() * 0.3), Enum.Material.Concrete)
					rb.Size = sz * 0.3
					tw(rb, 0.12, { Size = sz })
				end
			end
		end
		sfx(SND.Impact, 1.0, 1)
		sound(SND.Shale, spot, 1.3, 0.85)
		sfx(SND.RumbleSlam, 0.55, 1, 0.05)
		sound(SND.Rocks, spot, 0.8, 1, nil)
		-- a crack of lightning with the impact
		local fl = Instance.new("Frame"); fl.BorderSizePixel = 0; fl.Size = UDim2.fromScale(1, 1); fl.BackgroundColor3 = Color3.new(1, 1, 1); fl.BackgroundTransparency = 0.55; fl.ZIndex = 40; fl.Parent = ui
		tw(fl, 0.25, { BackgroundTransparency = 1 }); Debris:AddItem(fl, 0.4)
		sound(SND.Burst, spot, 1.3, 0.4)
		if skyBeam then tw(skyBeam, 1.5, { Width0 = 3, Width1 = 5 }) end
	end
	sound(SND.Slam, spot, 1.6, 0.55)
	sound(SND.Wood, spot, 1.2, 0.7)
	if not legend then
		shakeAmt = 1.5 + rank * 0.2
		-- hairline cracks run out across the pad from the edge of the pallet, each at its own angle so none
		-- cross another, each in two or three pieces with a hair's break between them
		local nc = 8 + rank * 2
		for i = 1, nc do
			local a = (i - 0.5) / nc * math.pi * 2 + (math.random() - 0.5) * 0.25
			local dx, dz = math.cos(a), math.sin(a)
			local k = 1 / math.max(math.abs(dx) / (W / 2), math.abs(dz) / (D / 2))
			local q0 = Vector3.new(dx * k, 0, dz * k) + Vector3.new(dx, 0, dz) * 0.12
			for _ = 0, math.random(1, 2) do
				local a2 = a + (math.random() - 0.5) * 0.5
				local q1 = q0 + Vector3.new(math.cos(a2), 0, math.sin(a2)) * (0.7 + math.random() * 1.2)
				local w0, w1 = base * q0 + Vector3.new(0, 0.006, 0), base * q1 + Vector3.new(0, 0.006, 0)
				local c = P("Crack", Vector3.new(0.04 + math.random() * 0.02, 0.008, (w1 - w0).Magnitude), CFrame.lookAt((w0 + w1) / 2, w1), Color3.fromRGB(70, 68, 62), Enum.Material.Concrete)
				c.CastShadow = false
				q0 = q1 + (q1 - q0).Unit * 0.08
			end
		end
		-- splinters knocked off the pallet
		for _ = 1, 6 + rank * 2 do
			local a = math.random() * math.pi * 2
			-- (they start just outside the crate's frame, never inside it)
			local dx, dz = math.cos(a), math.sin(a)
			local kk = 1 / math.max(math.abs(dx) / (W / 2), math.abs(dz) / (D / 2)) + 0.7
			local s = P("Splinter", Vector3.new(0.08, 0.06, 0.3 + math.random() * 0.5), CFrame.new(spot + Vector3.new(dx * kk, 0.45, dz * kk)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0), woodB, Enum.Material.Wood)
			fling(s, Vector3.new(math.cos(a) * (8 + math.random() * 8), 8 + math.random() * 10, math.sin(a) * (8 + math.random() * 8)), rnd3(30))
			task.delay(1.4, function() if s.Parent then tw(s, 0.5, { Transparency = 1 }) end end)
			Debris:AddItem(s, 2)
		end
	end
	do
		local a = P("Dust", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 0.3, 0)), Color3.new(), nil); a.Transparency = 1
		local ring = Instance.new("ParticleEmitter"); ring.Texture = TEX_SMOKE; ring.Color = ColorSequence.new(dustCol)
		ring.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 5) })
		ring.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.7, 0.6), NumberSequenceKeypoint.new(1, 1) })
		ring.Lifetime = NumberRange.new(1.6, 2.8); ring.Speed = NumberRange.new(18, 30); ring.Drag = 3.5
		ring.SpreadAngle = Vector2.new(180, 8); ring.EmissionDirection = Enum.NormalId.Front
		ring.Rotation = NumberRange.new(0, 360); ring.RotSpeed = NumberRange.new(-50, 50); ring.Acceleration = Vector3.new(0, 1.5, 0)
		ring.Parent = a; a.CFrame = CFrame.new(spot + Vector3.new(0, 0.4, 0)) * CFrame.Angles(math.rad(90), 0, 0)
		ring:Emit(70)
		local up = ring:Clone(); up.SpreadAngle = Vector2.new(35, 35); up.EmissionDirection = Enum.NormalId.Top; up.Speed = NumberRange.new(8, 16)
		up.Acceleration = Vector3.new(0, -6, 0); up.Parent = a; up:Emit(30)
		Debris:AddItem(a, 4)
		-- chunks of the ground
		for k = 1, 16 do
			local c = Instance.new("Part"); c.Name = "Chunk"; c.Size = Vector3.new(math.random() + 0.3, math.random() * 0.5 + 0.2, math.random() + 0.3) * 0.6
			c.Color = gcol:Lerp(Color3.new(0, 0, 0), math.random() * 0.3); c.Material = (gmat and gmat ~= Enum.Material.Air) and gmat or Enum.Material.Ground
			c.CanQuery = false; c.CanTouch = false; c.CastShadow = false
			local ang = k / 16 * math.pi * 2
			-- (thrown up from just outside the crate's frame)
			local kk = 1 / math.max(math.abs(math.cos(ang)) / (W / 2), math.abs(math.sin(ang)) / (D / 2)) + 0.9
			c.CFrame = CFrame.new(spot + Vector3.new(math.cos(ang) * kk, 0.5, math.sin(ang) * kk))
			c.Parent = fx
			fling(c, Vector3.new(math.cos(ang) * 14, 16 + math.random() * 12, math.sin(ang) * 14), rnd3(20))
			-- (gone before the chains come down on the ground round the crate)
			task.delay(1.4, function() if c.Parent then tw(c, 0.5, { Transparency = 1 }) end end)
			Debris:AddItem(c, 2)
		end
		-- shock ring on the ground
		shockRing(0.03, 17, 0.7, dustCol, Enum.Material.SmoothPlastic, 1.2, 0.45)
	end
	-- a small bounce
	do
		local tb = os.clock()
		while (os.clock() - tb) * speed < 0.35 do
			local t = (os.clock() - tb) * speed / 0.35
			crateCF = base * CFrame.new(0, math.sin(t * math.pi) * 0.45, 0) * CFrame.Angles(math.sin(t * math.pi) * 0.03, 0, 0)
			placeAll(); RunService.RenderStepped:Wait()
		end
		crateCF = base; placeAll()
	end
	wait(legend and 0.45 or 0.25)

	-- ---------- 2. unlock ----------
	if legend then
		camTarget = (base * CFrame.new(1.8, 3.6, -12.5)).Position
		focus = (base * CFrame.new(lockC)).Position:Lerp((base * CFrame.new(0, H * 0.5, 0)).Position, 0.35)
	else
		-- cut in tight on the padlock
		cut((base * CFrame.new(lockC.X + 1.3, lockC.Y + 0.55, lockC.Z - 5.4)).Position, (base * CFrame.new(lockC)).Position, 44)
		camTarget = (base * CFrame.new(lockC.X + 1.0, lockC.Y + 0.45, lockC.Z - 4.8)).Position
	end
	wait(legend and 0.75 or 0.4)
	-- rigid bits on a little sim of their own (in the crate's frame): gravity, the ground, the lid top and the
	-- crate's sides, a bounce and friction, so links slither off and heap up and the lock tumbles down
	local LID_TOP = H + 0.4
	local bulgeNow = 0        -- (how far the walls are pushed out while it strains: loose things keep clear of that too)
	local crateGone = false   -- (once it bursts, the chains no longer rest on it)
	local G = 75
	local simming = {}
	local function placeRig(r)
		local list, cfs = {}, {}
		local w = base * r.cf
		for _, e in r.parts do table.insert(list, e[1]); table.insert(cfs, w * e[2]) end
		workspace:BulkMoveTo(list, cfs, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- how far below its centre a rig's lowest point is in a given attitude (so a tumbling padlock touches the
	-- ground with its corner, never sinks into it)
	local function lowExt(r, rot)
		local lo = 0
		for _, e in r.parts do
			local cf = rot * e[2]
			local s = e[1].Size
			local ext = math.abs(cf.RightVector.Y) * s.X / 2 + math.abs(cf.UpVector.Y) * s.Y / 2 + math.abs(cf.LookVector.Y) * s.Z / 2
			lo = math.max(lo, ext - cf.Position.Y)
		end
		return lo + 0.005
	end
	-- (and its reach sideways, for keeping it off the crate's walls)
	local function sideExt(r, rot)
		local hi = 0
		for _, e in r.parts do
			local cf = rot * e[2]
			local s = e[1].Size
			for _, n in { Vector3.xAxis, Vector3.zAxis } do
				local ext = math.abs(cf.RightVector:Dot(n)) * s.X / 2 + math.abs(cf.UpVector:Dot(n)) * s.Y / 2 + math.abs(cf.LookVector:Dot(n)) * s.Z / 2
				hi = math.max(hi, ext + math.abs(cf.Position:Dot(n)))
			end
		end
		return hi + 0.01
	end
	local function flatOf(r)
		local x = Vector3.new(r.rot.XVector.X, 0, r.rot.XVector.Z)
		if x.Magnitude < 0.1 then x = Vector3.new(r.rot.ZVector.X, 0, r.rot.ZVector.Z) end
		if x.Magnitude < 0.05 then x = Vector3.xAxis end
		x = x.Unit
		if r.lieOnBack then
			-- (a padlock lies on its back: its face up)
			local y = Vector3.yAxis:Cross(x).Unit
			return CFrame.fromMatrix(Vector3.zero, x, y)
		end
		return CFrame.fromMatrix(Vector3.zero, x, Vector3.yAxis)
	end
	local function release(r, vel, spin, rad)
		for _, e in r.parts do loose[e[1]] = true end
		r.pos = r.cf.Position; r.rot = r.cf.Rotation; r.vel = vel; r.w = spin; r.rad = rad or 0.14
		simming[r] = true
	end
	local simConn = RunService.RenderStepped:Connect(function(dt)
		dt = math.min(dt, 1 / 30) * speed
		for r in simming do
			local prevY = r.pos.Y
			r.vel += Vector3.new(0, -G * dt, 0)
			local p = r.pos + r.vel * dt
			local onSomething = false
			-- the crate: land on the lid, or be pushed off its sides
			local exH = r.dyn and sideExt(r, r.rot) or r.rad
			local inX, inZ = math.abs(p.X) < (W / 2 + 0.1 + bulgeNow + exH), math.abs(p.Z) < (D / 2 + 0.1 + bulgeNow + exH)
			if not crateGone and inX and inZ and p.Y < LID_TOP + r.rad then
				if prevY >= LID_TOP + r.rad - 0.08 then
					p = Vector3.new(p.X, LID_TOP + r.rad, p.Z); r.vel = Vector3.new(r.vel.X * (1 - 0.6 * dt), 0, r.vel.Z * (1 - 0.6 * dt)); onSomething = true
					-- (the chain's weight hanging over the edge drags the rest off)
					local o = Vector3.new(p.X, 0, p.Z); if o.Magnitude > 0.05 then r.vel += o.Unit * 6 * dt end
				else
					local ox, oz = (W / 2 + 0.1 + bulgeNow + exH) - math.abs(p.X), (D / 2 + 0.1 + bulgeNow + exH) - math.abs(p.Z)
					if ox < oz then p = Vector3.new(math.sign(p.X) * (W / 2 + 0.1 + bulgeNow + exH), p.Y, p.Z); r.vel = Vector3.new(0, r.vel.Y, r.vel.Z)
					else p = Vector3.new(p.X, p.Y, math.sign(p.Z) * (D / 2 + 0.1 + bulgeNow + exH)); r.vel = Vector3.new(r.vel.X, r.vel.Y, 0) end
				end
			end
			-- the ground
			local fl = floorLocal(p) + (r.dyn and lowExt(r, r.rot) or r.rad)
			if p.Y < fl then
				p = Vector3.new(p.X, fl, p.Z)
				if r.vel.Y < -6 then
					r.vel = Vector3.new(r.vel.X * 0.55, -r.vel.Y * 0.22, r.vel.Z * 0.55); r.w *= 0.5
				else
					r.vel = Vector3.new(r.vel.X * (1 - 5 * dt), 0, r.vel.Z * (1 - 5 * dt)); r.w *= (1 - 6 * dt); onSomething = true
					-- lying down: settle flat
					r.rot = r.rot:Lerp(flatOf(r), math.min(1, 8 * dt))
				end
			end
			r.pos = p
			if r.w.Magnitude > 0.01 then r.rot = CFrame.fromAxisAngle(r.w.Unit, r.w.Magnitude * dt) * r.rot end
			r.cf = CFrame.new(r.pos) * r.rot
			placeRig(r)
			if onSomething and r.vel.Magnitude < 0.3 and p.Y < fl + 0.3 then
				r.rot = flatOf(r)
				local fl2 = floorLocal(p) + (r.dyn and lowExt(r, r.rot) or r.rad)
				r.cf = CFrame.new(Vector3.new(p.X, fl2, p.Z)) * r.rot; placeRig(r)
				simming[r] = nil
			end
		end
	end)
	table.insert(A.conns, simConn)
	local function ease(k) return 1 - (1 - k) ^ 3 end
	local function back(k) local c = 2.2; return 1 + (c + 1) * (k - 1) ^ 3 + c * (k - 1) ^ 2 end
	local function anim(T, f)
		local t0 = os.clock()
		while true do
			local k = math.min(1, (os.clock() - t0) * speed / T)
			f(k); RunService.RenderStepped:Wait()
			if k >= 1 then break end
		end
	end
	-- a brass key slides into the padlock and turns
	do
		local kcol = Color3.fromRGB(204, 166, 80)
		local keyParts = {}
		local function kp(size, off, shape)
			local p = P("Key", size, CFrame.new(), kcol, Enum.Material.Metal, shape); p.CastShadow = false; p.Reflectance = 0.15
			table.insert(keyParts, { p, off })
		end
		-- (in the key's own frame +Z runs into the lock: a round shaft, its bit, and a flat round bow outside)
		kp(Vector3.new(0.4, 0.07, 0.07), CFrame.new(0, 0, 0.2) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		kp(Vector3.new(0.05, 0.1, 0.06), CFrame.new(0, -0.085, 0.32))
		kp(Vector3.new(0.05, 0.3, 0.3), CFrame.new(0, 0, -0.025) * CFrame.Angles(0, math.rad(90), 0), Enum.PartType.Cylinder)
		local keyBase = CFrame.new(0, kY, fzL - 0.052)
		local function placeKey(z, turn)
			local k = base * lock.cf * keyBase * CFrame.new(0, 0, z) * CFrame.Angles(0, 0, turn)
			for _, e in keyParts do e[1].CFrame = k * e[2] end
		end
		placeKey(-0.9, 0)
		anim(0.32 / (quick and 1 or 1), function(k) placeKey(-0.9 + 0.9 * ease(k), 0) end)
		sound(SND.Click, focus, 0.7, 2.2)
		sfx(SND.Unlock, 0.8, 1.05)
		anim(0.22, function(k) placeKey(0, math.rad(90) * ease(k)) end)
		-- (from here the key is part of the lock: it falls with it)
		for _, e in keyParts do table.insert(lock.parts, { e[1], keyBase * CFrame.Angles(0, 0, math.rad(90)) * e[2] }) end
		placeRig(lock)
	end
	-- the key turns: the lock gives a little jolt
	sound(SND.Click, focus, 1.2, 1.7)
	local lock0, sh0 = lock.cf, shackle.cf
	anim(0.16, function(k)
		local j = math.sin(k * math.pi * 3) * (1 - k) * 0.12
		lock.cf = lock0 * CFrame.Angles(0, 0, j); shackle.cf = lock.cf * pivot0
		placeRig(lock); placeRig(shackle)
	end)
	lock.cf = lock0
	-- the shackle springs up out of the body ...
	anim(0.2, function(k)
		shackle.cf = lock.cf * pivot0 * CFrame.new(0, 0.42 * back(k), 0)
		placeRig(lock); placeRig(shackle)
	end)
	do
		local a = P("Glint", Vector3.one * 0.2, CFrame.new((base * (lock.cf * CFrame.new(0, bodyTop + 0.1, -0.35))).Position), Color3.new(), nil); a.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SPARK; e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 190)); e.LightEmission = 1
		e.Size = NumberSequence.new(0.45, 0); e.Lifetime = NumberRange.new(0.25, 0.45); e.Speed = NumberRange.new(2, 5); e.SpreadAngle = Vector2.new(180, 180); e.Parent = a; e:Emit(12)
		Debris:AddItem(a, 2)
	end
	-- ... and swings open on its long leg, the short leg coming round towards you
	anim(0.3, function(k)
		shackle.cf = lock.cf * pivot0 * CFrame.new(0, 0.42, 0) * CFrame.Angles(0, -math.rad(150) * ease(k), 0)
		placeRig(shackle)
	end)
	wait(0.15)
	-- the open lock slides off the chain and drops (shackle and body together)
	local shOff = lock.cf:ToObjectSpace(shackle.cf)
	for _, e in shackle.parts do table.insert(lock.parts, { e[1], shOff * e[2] }) end
	shackle.parts = {}
	do
		local dy = bodyTop - BH / 2 + 0.15
		lock.cf = lock.cf * CFrame.new(0, dy, 0)
		for _, e in lock.parts do e[2] = CFrame.new(0, -dy, 0) * e[2] end
		lock.lieOnBack = true
	end
	lock.dyn = true
	release(lock, Vector3.new(0.4, 2.5, -2.4), Vector3.new(4, 1.5, 6), BD / 2 + 0.02)
	sound(SND.Click, focus, 0.9, 0.9)
	-- the chains go slack and slither off: from the crossing outwards, the links on the face slump and fall,
	-- the ones on the lid slide off over the edges
	-- (a chain is a string of points held at their link spacing: gravity pulls it, the crate's lid and sides and
	-- the ground hold it up, and each link is turned to lie along the chain, alternate ones at 90 degrees)
	do
		local CR = LINK_W / 2
		for _, ch in chains do
			for _, nd in ch.nodes do
				for _, e in nd.r.parts do loose[e[1]] = true end
				-- the end at the lock drops free first: a small nudge away from the crate face to start it falling
				nd.pp = nd.p - Vector3.new(0, 0, -0.012) * speed
				-- (how far its centre sits off whatever it lies on: a flat link is only as thick as its bar, one on
				-- edge is as tall as the link is wide)
				nd.rad = nd.turn == 0 and (WIRE / 2 + 0.01) or (LINK_W / 2 + 0.01)
			end
		end
		local t0c = os.clock()
		-- (a link's reach from its centre along a direction, from how it's turned right now: 0.8 long, 0.48 wide,
		-- one bar thick - so a link lying end-on to the crate keeps its whole half-length off it)
		local function linkExt(rot, n)
			return math.abs(rot.RightVector:Dot(n)) * LINK_W / 2 + math.abs(rot.UpVector:Dot(n)) * (WIRE / 2 + 0.02) + math.abs(rot.LookVector:Dot(n)) * (LINK_L / 2 + 0.02) + 0.01
		end
		local function collide(p, prev, rot)
			local ey = linkExt(rot, Vector3.yAxis)
			local touch = false
			local fl = floorLocal(p) + ey
			if p.Y < fl then p = Vector3.new(p.X, fl, p.Z); touch = "ground" end
			-- (the crate's outside is its steel frame, 0.1 proud of the planks, plus however far it's bulging)
			local hx, hz = W / 2 + 0.1 + bulgeNow + linkExt(rot, Vector3.xAxis), D / 2 + 0.1 + bulgeNow + linkExt(rot, Vector3.zAxis)
			local r = ey
			if not crateGone and math.abs(p.X) < hx and math.abs(p.Z) < hz and p.Y < LID_TOP + r then
				local dy, dx, dz = LID_TOP + r - p.Y, hx - math.abs(p.X), hz - math.abs(p.Z)
				if prev.Y >= LID_TOP + r - 0.05 or (dy < dx and dy < dz) then
					p = Vector3.new(p.X, LID_TOP + r, p.Z); touch = "lid"
				elseif dx < dz then p = Vector3.new(math.sign(p.X) * hx, p.Y, p.Z); touch = "side"
				else p = Vector3.new(p.X, p.Y, math.sign(p.Z) * hz); touch = "side" end
			end
			return p, touch
		end
		local chainConn
		local chainEl = 0
		chainConn = RunService.RenderStepped:Connect(function(dt)
			dt = math.min(dt, 1 / 30) * speed
			chainEl += dt
			-- links don't pass through one another (other chains, or the same chain folded back on itself), or
			-- through the padlock once it's down: overlapping links are eased apart, mostly by position so a
			-- heap settles instead of buzzing
			do
				local all = {}
				for ci, ch in chains do for i, nd in ch.nodes do table.insert(all, { nd, ci, i }) end end
				local MIN = 0.46
				local lp = lock.cf.Position
				local lockDown = lp.Y < 1.0 or crateGone
				for _ = 1, 2 do
					for a = 1, #all do
						local A = all[a]; local na = A[1]
						for b = a + 1, #all do
							local B = all[b]
							if A[2] ~= B[2] or math.abs(A[3] - B[3]) >= 2 then
								local nb = B[1]
								local d = nb.p - na.p
								local m = d.Magnitude
								if m < MIN then
									if m < 1e-3 then d = Vector3.new(0.01, 0, 0.004); m = d.Magnitude end
									local c = d * ((MIN - m) / m * 0.5)
									na.p -= c; nb.p += c; na.pp -= c * 0.85; nb.pp += c * 0.85
								end
							end
						end
						if lockDown then
							local h = Vector3.new(na.p.X - lp.X, 0, na.p.Z - lp.Z)
							local hm = h.Magnitude
							if hm < 1.15 and math.abs(na.p.Y - lp.Y) < 0.75 then
								local np = Vector3.new(lp.X, na.p.Y, lp.Z) + (hm > 1e-3 and h / hm or Vector3.xAxis) * 1.15
								na.pp += (np - na.p) * 0.85; na.p = np
							end
						end
					end
				end
			end
			local g = Vector3.new(0, -G * 0.9 * dt * dt, 0)
			for _, ch in chains do
				for _, nd in ch.nodes do
					-- (iron on the ground stops dead; on the lid's planks it slides, dragged off by the hanging weight)
					local v = (nd.p - nd.pp) * (nd.touch == "ground" and 0.75 or nd.touch and 0.97 or 0.995)
					nd.pp = nd.p
					nd.p = nd.p + v + g
					if nd.touch == "lid" then
						local o = Vector3.new(nd.p.X * 0.35, 0, nd.p.Z); if o.Magnitude > 0.05 then nd.p += o.Unit * 3.5 * dt * dt end
					end
				end
				for _ = 1, 8 do
					for i = 2, #ch.nodes do
						local a, b = ch.nodes[i - 1], ch.nodes[i]
						local d = b.p - a.p
						local m = d.Magnitude
						if m > 1e-4 then
							local c = d * ((m - b.L) / m * 0.5)
							a.p += c; b.p -= c
						end
					end
					for _, nd in ch.nodes do nd.p, nd.touch = collide(nd.p, nd.pp, nd.r.cf) end
				end
				-- each link along its chain, every other one turned through 90 degrees
				local n = #ch.nodes
				for i, nd in ch.nodes do
					local a, b = ch.nodes[math.max(1, i - 1)].p, ch.nodes[math.min(n, i + 1)].p
					local d = b - a
					-- (a link lying on something lies level on it)
					if nd.touch == "ground" or nd.touch == "lid" then d = Vector3.new(d.X, 0, d.Z) end
					if d.Magnitude < 1e-3 then d = Vector3.zAxis end
					d = d.Unit
					local up = math.abs(d.Y) > 0.95 and Vector3.zAxis or Vector3.yAxis
					nd.r.cf = CFrame.lookAt(nd.p, nd.p + d, up) * CFrame.Angles(0, 0, nd.turn)
					placeRig(nd.r)
				end
			end
			-- (scene time, so slow motion or skipping can't freeze a chain in mid-air; and only once every link
			-- has come to rest)
			if chainEl > 12 and crateGone then
				local still = true
				for _, ch in chains do for _, nd in ch.nodes do if (nd.p - nd.pp).Magnitude > 0.002 or not nd.touch then still = false; break end end end
				if still or chainEl > 40 then chainConn:Disconnect() end
			end
		end)
		table.insert(A.conns, chainConn)
	end
	for k = 0, 5 do task.delay((0.05 + k * 0.16) / speed, function() sound(SND.Chain, spot + Vector3.new(0, 1.5, -3), 0.75, 0.85 + math.random() * 0.45) end) end
	wait(legend and 1.3 or 0.85)

	-- ---------- 3. it strains: harder and longer for rarer tanks ----------
	camTarget = (base * CFrame.new(4, 6, -15)).Position
	focus = (base * CFrame.new(0, H * 0.6, 0)).Position
	local strain = legend and (1.4 + rank * 0.45) or (1.0 + rank * 0.3)
	local beams = {}
	local hum, riserOn
	local floaters, vortex = {}, {}
	do
		-- blades of light forcing out between the planks, and up through the lid seam
		local ph = (H - 0.4) / 4
		-- (each a soft shaft of light that fans out and fades to nothing, not a solid slab)
		local function beam(origin, w, maxL)
			local b = add(P("LightBlade", Vector3.one * 0.1, CFrame.new(), rcol, nil), origin)
			b.Transparency = 1; b.CastShadow = false
			local a0 = Instance.new("Attachment"); a0.Parent = b
			local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, 0, -0.05); a1.Parent = b
			local bm = Instance.new("Beam"); bm.Attachment0 = a0; bm.Attachment1 = a1; bm.FaceCamera = true
			bm.Width0 = w * 0.18; bm.Width1 = w * 0.9; bm.LightEmission = 1; bm.LightInfluence = 0; bm.Brightness = 2.2
			bm.Color = ColorSequence.new(rcol); bm.Transparency = NumberSequence.new(1); bm.Segments = 4; bm.Parent = b
			-- (a smoke texture stretched along it gives the shaft soft, broken edges instead of a hard wedge)
			bm.Texture = TEX_SMOKE; bm.TextureMode = Enum.TextureMode.Stretch; bm.TextureLength = 1; bm.TextureSpeed = 0.25 + math.random() * 0.3
			-- and a wider, fainter halo round each one
			local bm2 = bm:Clone(); bm2.Width0 = w * 0.5; bm2.Width1 = w * 2.2; bm2.Brightness = 0.8; bm2.Parent = b
			table.insert(beams, { p = b, a1 = a1, bm = bm, bm2 = bm2, o = origin, w = w, L = maxL, n = math.random() * 10 })
		end
		-- (all of it forces out of the gap under the lid, round the top of the crate: fanning out and up from the
		-- seam on every side, the front ones splayed sideways so they don't read as flat wedges at the lens)
		local yS = H - 0.04
		-- (no more than a handful a side however rare it is: stacked additive light just whites the screen out)
		local n = 2 + math.min(rank, 3)
		for i = 1, n do
			local u = (i - 0.5) / n - 0.5
			local fx0 = u * (W - 1.2) + (math.random() - 0.5) * 0.6
			beam(CFrame.new(fx0, yS, -D / 2 - 0.02) * CFrame.Angles(0, math.rad((fx0 >= 0 and -1 or 1) * (30 + math.random() * 35)), 0) * CFrame.Angles(math.rad(18 + math.random() * 30), 0, 0), 0.8 + math.random() * 1.2, 2.2 + rank * 0.7)
			beam(CFrame.new(u * (W - 1.2), yS, D / 2 + 0.02) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(math.rad(18 + math.random() * 30), 0, 0), 0.9 + math.random() * 1.4, 2.4 + rank * 0.8)
			local z = u * (D - 1.4) + (math.random() - 0.5) * 0.6
			beam(CFrame.new(-W / 2 - 0.02, yS, z) * CFrame.Angles(0, math.pi / 2, 0) * CFrame.Angles(math.rad(18 + math.random() * 30), 0, 0), 0.9 + math.random() * 1.4, 2.4 + rank * 0.8)
			beam(CFrame.new(W / 2 + 0.02, yS, -z) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(math.rad(18 + math.random() * 30), 0, 0), 0.9 + math.random() * 1.4, 2.4 + rank * 0.8)
		end
		-- and great shafts straight up out of the seam at the edges of the lid
		for i = 1, 2 + math.min(rank, 3) do
			local a = i / (2 + math.min(rank, 3)) * math.pi * 2 + math.random() * 0.4
			local ex, ez = math.cos(a), math.sin(a)
			local k = 1 / math.max(math.abs(ex) / (W / 2), math.abs(ez) / (D / 2))
			local p = Vector3.new(ex * k, H + 0.05, ez * k)
			beam(CFrame.lookAt(p, p + Vector3.new(ex * 0.35, 1, ez * 0.35)), 1.2 + math.random() * 1.8, 4 + rank * 1.4)
		end
		-- the walls bulge as whatever's inside pushes
		local from, normal = {}, {}
		for g, n in { [walls.Front] = Vector3.new(0, 0, -1), [walls.Back] = Vector3.new(0, 0, 1), [walls.Left] = Vector3.new(-1, 0, 0), [walls.Right] = Vector3.new(1, 0, 0) } do
			for _, p in g do from[p] = parts[p]; normal[p] = n end
		 end
		-- UNIQUE and above: orbs of light circling the rising crate, trailing light, closing in as it strains
		if tier >= 3 then
			local orbs = {}
			for i = 1, tier do
				local o = P("Orb", Vector3.one * 0.5, CFrame.new(spot), rcol:Lerp(Color3.new(1, 1, 1), 0.5), Enum.Material.Neon, Enum.PartType.Ball); o.CastShadow = false
				local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.22, 0); a1.Position = Vector3.new(0, -0.22, 0); a0.Parent = o; a1.Parent = o
				local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.5; tr.LightEmission = 1; tr.Color = ColorSequence.new(rcol)
				tr.Transparency = NumberSequence.new(0.1, 1); tr.WidthScale = NumberSequence.new(1, 0); tr.FaceCamera = true; tr.Parent = o
				local pl = Instance.new("PointLight"); pl.Range = 8; pl.Brightness = 2; pl.Color = rcol; pl.Parent = o
				table.insert(orbs, o)
			end
			local t0o = os.clock()
			local oc
			oc = RunService.RenderStepped:Connect(function()
				if crateGone then oc:Disconnect(); for _, o in orbs do o:Destroy() end; return end
				local t = (os.clock() - t0o)
				local k = math.min(1, t * speed / strain)
				local c = (crateCF * CFrame.new(0, H * 0.5, 0)).Position
				for i, o in orbs do
					local a = t * (2 + k * 5) + i / #orbs * math.pi * 2
					local r = 9 - k * 3
					o.CFrame = CFrame.new(c + Vector3.new(math.cos(a) * r, math.sin(a * 1.7 + i) * 1.6, math.sin(a) * r))
				end
			end)
			table.insert(A.conns, oc)
		end
		-- LEGENDARY AND ABOVE: a deep hum, stones lifting off the ground round it, dust and sparks drawn in
		if legend then
			hum = sfx(SND.Hum, 0.35, 0.75, nil, true); hum.Looped = true
			local nF = 10 + tier * 4
			for i = 1, nF do
				local a = (i - 0.5) / nF * math.pi * 2 + (math.random() - 0.5) * 0.15
				local r = 9.6 + math.random() * 2.8
				local sz = Vector3.new(0.3 + math.random() * 0.45, 0.22 + math.random() * 0.3, 0.3 + math.random() * 0.45)
				local p0 = spot + Vector3.new(math.cos(a) * r, 0.012 + sz.Y / 2, math.sin(a) * r)
				local rot = CFrame.Angles(0, math.random() * math.pi * 2, 0)
				local rock = P("Floater", sz, CFrame.new(p0) * rot, gcol:Lerp(Color3.new(0, 0, 0), math.random() * 0.35), Enum.Material.Slate)
				table.insert(floaters, { p = rock, p0 = p0, a = a, r = r, rot = rot, h = 1.4 + math.random() * (2.4 + tier * 0.6), spin = rnd3(1.4), ph = math.random() * 6 })
			end
			local vz = P("Vortex", Vector3.new(26, 0.3, 26), CFrame.new(spot + Vector3.new(0, 0.5, 0)), Color3.new(), nil); vz.Transparency = 1
			local ve = Instance.new("ParticleEmitter"); ve.Name = "VD"; ve.Texture = TEX_SMOKE; ve.Shape = Enum.ParticleEmitterShape.Cylinder
			ve.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward; ve.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
			ve.Color = ColorSequence.new(dustCol); ve.Size = NumberSequence.new(1.4, 0.5)
			ve.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) })
			ve.Lifetime = NumberRange.new(0.9, 1.2); ve.Speed = NumberRange.new(9, 12); ve.Rate = 0; ve.Rotation = NumberRange.new(0, 360); ve.Parent = vz
			local vs = ve:Clone(); vs.Name = "VS"; vs.Texture = TEX_SPARK; vs.LightEmission = 1; vs.Color = ColorSequence.new(rcol, Color3.new(1, 1, 1))
			vs.Size = NumberSequence.new(0.3, 0.05); vs.Transparency = NumberSequence.new(0, 0.3); vs.Speed = NumberRange.new(10, 14); vs.Acceleration = Vector3.new(0, 4, 0); vs.Parent = vz
			vortex = { ve, vs }
		end
		local cam0 = legend and (base * CFrame.new(4, 6, -15)).Position or (base * CFrame.new(-4.8, 1.5, -13.8)).Position
		local cam1 = legend and (base * CFrame.new(3.5, 3.2, -17)).Position or (base * CFrame.new(-3.4, 1.25, -11.4)).Position
		-- (below Legendary: cut to a low hero angle looking up at it as it strains)
		if not legend then cut(cam0, (base * CFrame.new(0, H * 0.62, 0)).Position, 68) end
		local ts = os.clock()
		local nextBeat, nextPop, nextCreak = 0, 0.5, 0.2
		while (os.clock() - ts) * speed < strain do
			local el = (os.clock() - ts) * speed
			local k = el / strain
			local j = (0.012 + rank * 0.006) * k
			-- (a legendary rises off the pad and hangs there turning, as if something inside is lifting it)
			local lev = legend and LEVH * (k * k * (3 - 2 * k)) or 0
			crateCF = base * CFrame.new(0, lev, 0) * CFrame.Angles(0, legend and math.sin(el * 1.2) * 0.3 * k or 0, 0)
				* CFrame.Angles(math.noise(el * 15, 1.3) * j * 1.3, math.noise(el * 15, 4.7) * j * 1.3, math.noise(el * 15, 8.1) * j * 1.3)
			if legend then focus = (base * CFrame.new(0, H * 0.55 + lev, 0)).Position end
			-- the light inside: it cycles up through the rarities - and stops on yours
			local pt = math.min(rank, 1 + math.floor(k * k * (rank + 0.6)))
			local col = (pt >= rank) and rcol or PALETTE[math.clamp(pt, 1, #PALETTE)]
			if legend then
				-- the hum climbs, the dust and sparks pour in faster, the stones lift and circle
				if hum then hum.PlaybackSpeed = 0.75 + k * 0.55; hum.Volume = (0.35 + 0.45 * k) * vol end
				for _, e in vortex do e.Rate = (e.Name == "VS" and 26 * (1 + tier * 0.4) or 34) * k end
				local lift = math.clamp((k - 0.08) / 0.55, 0, 1); lift = lift * lift * (3 - 2 * lift)
				for _, f in floaters do
					local a = f.a + el * 0.22 * (0.5 + k) * lift
					local r = f.r * (1 - 0.12 * lift)
					local y = f.p0.Y + (f.h + math.sin(el * 2 + f.ph) * 0.18) * lift
					f.p.CFrame = CFrame.new(spot.X + math.cos(a) * r, y, spot.Z + math.sin(a) * r) * f.rot * CFrame.Angles(f.spin.X * el * lift, f.spin.Y * el * lift, f.spin.Z * el * lift)
				end
				-- the riser is timed so its hard stop lands on the burst
				if not riserOn and el >= strain + 0.2 + (0.4 + tier * 0.2) - 4.0 then riserOn = true; sfx(SND.Riser, 0.85, 1) end
			end
			seam.Color = col; glow.Color = col
			seam.Transparency = 1 - k * 0.85
			glow.Range = 6 + k * 14; glow.Brightness = k * (1.2 + math.min(rank, 4) * 0.3)
			local pulse = math.max(0, math.sin(el * (6 + k * 10))) ^ 4
			bulgeNow = k * 0.1 + pulse * 0.06 * k
			for p, f in from do parts[p] = CFrame.new(normal[p] * bulgeNow) * f end
			for _, b in beams do
				local L = b.L * k ^ 1.3 * (0.75 + 0.25 * math.noise(el * 3, b.n))
				b.a1.Position = Vector3.new(0, 0, -math.max(0.05, L))
				b.bm.Color = ColorSequence.new(col:Lerp(Color3.new(1, 1, 1), 0.35), col)
				local t0b = 1 - 0.92 * math.min(1, k * 2) * (0.8 + 0.2 * math.noise(el * 9, b.n))
				b.bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, t0b), NumberSequenceKeypoint.new(0.6, 1 - (1 - t0b) * 0.35), NumberSequenceKeypoint.new(1, 1) })
				b.bm2.Color = b.bm.Color
				local h0 = 1 - (1 - t0b) * 0.45
				b.bm2.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, h0), NumberSequenceKeypoint.new(0.5, 1 - (1 - h0) * 0.4), NumberSequenceKeypoint.new(1, 1) })
			end
			-- a slow push in, tilting, the lens closing in on it
			camTarget = cam0:Lerp(cam1, k)
			camFov = 70 - (legend and 16 or 11) * k
			camRoll = math.rad(-3.5) * k
			shakeAmt = math.max(shakeAmt, 0.08 * k * rank)
			-- a heartbeat that quickens
			if el >= nextBeat then
				sound(SND.Slam, spot, 0.35 + 0.35 * k, 0.42, nil)
				nextBeat = el + math.max(0.22, 0.75 - k * 0.55)
			end
			-- the planks creak and groan
			if el >= nextCreak then
				sound(SND.Wood, spot + Vector3.new(0, 3, 0), 0.25 + 0.4 * k, 0.45 + math.random() * 0.25)
				nextCreak = el + 0.25 + math.random() * (0.6 - k * 0.4)
			end
			-- nails pop out of the boards, puffs of dust from the joints
			if el >= nextPop and k > 0.3 then
				nextPop = el + math.max(0.08, 0.5 - k * 0.4) * (0.6 + math.random() * 0.8)
				local side = math.random(1, 3)
				local lp = side == 1 and Vector3.new((math.random() - 0.5) * (W - 1), 0.6 + math.random() * (H - 1), -D / 2 - 0.3)
					or side == 2 and Vector3.new(-W / 2 - 0.3, 0.6 + math.random() * (H - 1), (math.random() - 0.5) * (D - 1))
					or Vector3.new(W / 2 + 0.3, 0.6 + math.random() * (H - 1), (math.random() - 0.5) * (D - 1))
				local out = side == 1 and Vector3.new(0, 0, -1) or side == 2 and Vector3.new(-1, 0, 0) or Vector3.new(1, 0, 0)
				local wp = (crateCF * CFrame.new(lp)).Position
				local nail = P("Nail", Vector3.new(0.06, 0.06, 0.32), CFrame.new(wp), Color3.fromRGB(70, 68, 64), Enum.Material.Metal)
				fling(nail, crateCF:VectorToWorldSpace(out * (8 + math.random() * 8) + Vector3.new((math.random() - 0.5) * 4, 6 + math.random() * 6, 0)), rnd3(40))
				Debris:AddItem(nail, 3)
				sound(SND.Click, wp, 0.35, 2 + math.random() * 0.6)
				local a = P("Puff", Vector3.one * 0.2, CFrame.lookAt(wp, wp + crateCF:VectorToWorldSpace(out)), Color3.new(), nil); a.Transparency = 1
				local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(176, 160, 130))
				e.Size = NumberSequence.new(0.3, 1.4); e.Transparency = NumberSequence.new(0.5, 1); e.Lifetime = NumberRange.new(0.5, 0.9); e.Speed = NumberRange.new(2, 5)
				e.SpreadAngle = Vector2.new(30, 30); e.EmissionDirection = Enum.NormalId.Front; e.Drag = 3; e.Parent = a; e:Emit(6)
				Debris:AddItem(a, 1.5)
			end
			placeAll(); RunService.RenderStepped:Wait()
		end
		if legend then
			-- it drops back onto the pad like a hammer: the concrete cracks open round it, glowing
			local ty = os.clock()
			while (os.clock() - ty) * speed < 0.2 do
				local q = (os.clock() - ty) * speed / 0.2
				crateCF = base * CFrame.new(0, LEVH * (1 - q * q), 0); placeAll(); RunService.RenderStepped:Wait()
			end
			sound(SND.Slam, spot, 1.6, 0.42); sfx(SND.Impact, 0.9, 1.08); sound(SND.Shale, spot, 1.1, 0.7)
			shakeAmt = math.max(shakeAmt, 2 + (tier - 1) * 0.7)
			cam.FieldOfView = 80 + tier * 4
			if tier >= 2 then bolt(spot + Vector3.new(0, H, 0), 1 + tier * 0.25) end
			-- the stones that were circling it drop out of the air
			for _, f in floaters do
				if f.p.Parent then
					local o = Vector3.new(f.p.Position.X - spot.X, 0, f.p.Position.Z - spot.Z).Unit
					fling(f.p, o * (2 + math.random() * 4) + Vector3.new(0, -6, 0), rnd3(6))
					task.delay(1.1, function() if f.p.Parent then tw(f.p, 0.5, { Transparency = 1 }) end end)
					Debris:AddItem(f.p, 1.7)
				end
			end
			sound(SND.Rocks, spot, 0.7, 1.1, nil)
			-- glowing cracks run out across the pad from the crate's edge, each on its own line, in two or three
			-- pieces with a hair's break between (flat on the concrete, under the rubble)
			local nc = 14 + tier * 4
			for i = 1, nc do
				local a = (i - 0.5) / nc * math.pi * 2 + (math.random() - 0.5) * 0.15
				local dx, dz = math.cos(a), math.sin(a)
				local kk = 1 / math.max(math.abs(dx) / (W / 2), math.abs(dz) / (D / 2)) + 0.15
				local q0 = Vector3.new(dx * kk, 0, dz * kk)
				for _ = 0, 2 do
					local a2 = a + (math.random() - 0.5) * 0.45
					local q1 = q0 + Vector3.new(math.cos(a2), 0, math.sin(a2)) * (1.0 + math.random() * 1.4)
					local w0, w1 = base * q0 + Vector3.new(0, 0.006, 0), base * q1 + Vector3.new(0, 0.006, 0)
					local c = P("Crack", Vector3.new(0.08, 0.008, (w1 - w0).Magnitude), CFrame.lookAt((w0 + w1) / 2, w1), rcol, Enum.Material.Neon)
					c.CastShadow = false; c.Transparency = 0.1
					task.delay(2.5, function() if c.Parent then tw(c, 1.5, { Transparency = 1, Color = Color3.fromRGB(30, 26, 22) }) end end)
					Debris:AddItem(c, 4.5)
					q0 = q1 + (q1 - q0).Unit * 0.1
				end
			end
		end
		crateCF = base; placeAll()
		-- the beat: everything holds its breath - the music cuts, the light at full
		tension.Volume = 0
		seam.Color = rcol; glow.Color = rcol; seam.Transparency = 0.05
		glow.Brightness = 1.6 + math.min(rank, 4) * 0.3
		local th = os.clock()
		while (os.clock() - th) * speed < 0.4 + tier * 0.2 do
			local e2 = (os.clock() - th) * 30
			crateCF = base * CFrame.Angles(math.noise(e2, 2.2) * 0.009, 0, math.noise(e2, 6.6) * 0.009); placeAll()
			RunService.RenderStepped:Wait()
		end
		for p, f in from do parts[p] = f end
		bulgeNow = 0
		crateCF = base; placeAll()
	end

	-- ---------- 4. it bursts ----------
	crateGone = true
	shakeAmt = 0.9 + rank * 0.2
	-- (the blades of light don't just vanish: they flare out over a few frames under the flash)
	task.spawn(function()
		local t0b = os.clock()
		while os.clock() - t0b < 0.18 do
			local f = (os.clock() - t0b) / 0.18
			for _, b in beams do
				if b.bm.Parent then
					b.bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3 + 0.7 * f), NumberSequenceKeypoint.new(1, 1) })
					b.bm2.Transparency = NumberSequence.new(0.7 + 0.3 * f, 1)
				end
			end
			RunService.RenderStepped:Wait()
		end
		for _, b in beams do b.p:Destroy() end
	end)
	-- the blast: a flash of the rarity's colour across the screen, the lens punched wide, splinters everywhere
	camRoll = 0; cam.FieldOfView = 88; camFov = 64
	-- (cut wide on the blast - the flash covers the cut)
	cut((base * CFrame.new(5.5, 7.8, -20)).Position, (base * CFrame.new(0, 2.6, 0)).Position)
	camTarget = (base * CFrame.new(5, 7.5, -19)).Position
	do
		local fl = Instance.new("Frame"); fl.BorderSizePixel = 0; fl.Size = UDim2.fromScale(1, 1); fl.BackgroundColor3 = rcol:Lerp(Color3.new(1, 1, 1), 0.55)
		-- (a quick punch of colour, not a white-out: it's gone in a third of a second)
		fl.BackgroundTransparency = 0.45; fl.ZIndex = 40; fl.Parent = ui
		tw(fl, 0.32 + math.min(rank, 8) * 0.02, { BackgroundTransparency = 1 })
		Debris:AddItem(fl, 1.5)
		local bt = bloom.Intensity
		bloom.Intensity = 1.25; tw(bloom, 0.8, { Intensity = bt })
		sound(SND.Burst, spot + Vector3.new(0, 3, 0), 1.2, 0.55)
		sound(SND.Whoosh, spot + Vector3.new(0, 4, 0), 1.0, 0.5)
		-- splinters and boards
		local nSpl = 26 + rank * 8
		for iS = 1, nSpl do
			local sz = Vector3.new(0.08 + math.random() * 0.14, 0.08 + math.random() * 0.1, 0.4 + math.random() * 1.1)
			-- (they burst out over the top edge of the crate, clear of the walls and the lid, spread evenly round
			-- it so no two start in the same place)
			local ang = (iS - 0.5) / nSpl * math.pi * 2 + (math.random() - 0.5) * 0.06
			local kk = 1 / math.max(math.abs(math.cos(ang)) / (W / 2), math.abs(math.sin(ang)) / (D / 2)) + 0.9
			local p0 = spot + Vector3.new(math.cos(ang) * kk, H + 0.6 + math.random() * 0.8, math.sin(ang) * kk)
			local s = P("Splinter", sz, CFrame.new(p0) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6), (math.random() < 0.5 and woodA or woodB):Lerp(Color3.fromRGB(196, 170, 128), math.random() * 0.4), Enum.Material.Wood)
			local out = (p0 - spot) * Vector3.new(1, 0, 1)
			out = out.Magnitude > 0.1 and out.Unit or Vector3.xAxis
			fling(s, out * (14 + math.random() * 22) + Vector3.new(0, 18 + math.random() * 26, 0), rnd3(30))
			-- (and they're gone before they come down)
			task.delay(0.45, function() if s.Parent then tw(s, 0.4, { Transparency = 1 }) end end)
			Debris:AddItem(s, 0.9)
		end
		-- a ring of light racing out across the pad, and a burst of dust
		shockRing(0.04, 23, 0.9, rcol:Lerp(Color3.new(1, 1, 1), 0.25), Enum.Material.Neon, 0.7, 0.15)
		local a = P("BurstDust", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 1, 0)), Color3.new(), nil); a.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(dustCol:Lerp(rcol, 0.15))
		e.Size = NumberSequence.new(2, 7); e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(1.4, 2.6); e.Speed = NumberRange.new(14, 26); e.SpreadAngle = Vector2.new(180, 30); e.Drag = 3
		e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-40, 40); e.Parent = a; e:Emit(40 + rank * 6)
		Debris:AddItem(a, 4)
		-- god rays fanning up out of the open crate, turning slowly (rarer pulls get more): soft shafts of light,
		-- narrow at the crate and spreading as they climb
		local rays = {}
		for i = 1, 5 + rank * 2 do
			local r = P("Ray", Vector3.one * 0.2, CFrame.new(spot), Color3.new(), nil); r.Transparency = 1
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment"); a1.Position = Vector3.new(0, 26 + math.random() * 18, 0); a0.Parent = r; a1.Parent = r
			local bm = Instance.new("Beam"); bm.Attachment0 = a0; bm.Attachment1 = a1; bm.FaceCamera = true; bm.Segments = 6
			bm.Width0 = 0.6 + math.random() * 0.6; bm.Width1 = 4 + math.random() * 4; bm.LightEmission = 1; bm.LightInfluence = 0; bm.Brightness = 1.6
			bm.Color = ColorSequence.new(rcol:Lerp(Color3.new(1, 1, 1), 0.45), rcol)
			bm.Texture = TEX_SMOKE; bm.TextureMode = Enum.TextureMode.Stretch; bm.TextureSpeed = 0.2; bm.Parent = r
			table.insert(rays, { r, i / (5 + rank * 2) * math.pi * 2 + math.random() * 0.3, math.rad(8 + math.random() * 24), bm })
		end
		local t0r = os.clock()
		local rc
		rc = RunService.RenderStepped:Connect(function()
			local t = os.clock() - t0r
			if t > 3.2 then rc:Disconnect(); for _, x in rays do x[1]:Destroy() end; return end
			local f = math.min(1, t / 3.2)
			for _, x in rays do
				x[1].CFrame = CFrame.new(spot + Vector3.new(0, 1.5, 0)) * CFrame.Angles(0, x[2] + t * 0.35, 0) * CFrame.Angles(x[3], 0, 0)
				local tr = 0.25 + 0.75 * f
				x[4].Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, tr), NumberSequenceKeypoint.new(0.5, 1 - (1 - tr) * 0.5), NumberSequenceKeypoint.new(1, 1) })
			end
		end)
		table.insert(A.conns, rc)
		-- a sphere of the shock wave and a flash of light that lights up the whole depot in the rarity's colour
		local sph = P("ShockSphere", Vector3.one * 3, CFrame.new(spot + Vector3.new(0, H * 0.5, 0)), rcol:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.ForceField, Enum.PartType.Ball)
		sph.CastShadow = false; sph.Transparency = 0
		tw(sph, 0.55 + rank * 0.05, { Size = Vector3.one * (22 + rank * 5), Transparency = 1 }); Debris:AddItem(sph, 1)
		local fp = P("Flash", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, H + 1, 0)), Color3.new(), nil); fp.Transparency = 1
		-- (a warm white flash with a tint of the rarity, short: a saturated light this size floods the whole pad
		-- in one flat colour)
		local fpl = Instance.new("PointLight"); fpl.Range = 28; fpl.Brightness = math.min(2 + rank * 0.3, 3.5); fpl.Color = rcol:Lerp(Color3.fromRGB(255, 240, 220), 0.6); fpl.Shadows = true; fpl.Parent = fp
		tw(fpl, 0.9, { Brightness = 0, Range = 14 }); Debris:AddItem(fp, 1.1)
		-- embers drifting up for the rare ones
		if rank >= 4 then
			local ea = P("Embers", Vector3.new(W, 0.2, D), CFrame.new(spot + Vector3.new(0, 1, 0)), Color3.new(), nil); ea.Transparency = 1
			local em = Instance.new("ParticleEmitter"); em.Texture = TEX_SPARK; em.Color = ColorSequence.new(rcol, Color3.new(1, 1, 1)); em.LightEmission = 1
			em.Size = NumberSequence.new(0.35, 0); em.Lifetime = NumberRange.new(2, 4); em.Speed = NumberRange.new(2, 6); em.Rate = 40
			em.Acceleration = Vector3.new(0, 3, 0); em.SpreadAngle = Vector2.new(30, 30); em.EmissionDirection = Enum.NormalId.Top; em.Shape = Enum.ParticleEmitterShape.Box; em.Parent = ea
			task.delay(5, function() em.Enabled = false end)
		end
	end
	if legend then
		-- the blast rolls out in three rings, the shaft of light flares and is gone
		for k2 = 1, 2 + tier do
			task.delay(k2 * 0.18, function()
				shockRing(0.05 + k2 * 0.25, 30, 1.1, rcol:Lerp(Color3.new(1, 1, 1), 0.3), Enum.Material.Neon, 0.6, 0.25)
			end)
		end
		if skyBeam then skyBeam.Width0 = 16 + tier * 6; skyBeam.Width1 = 22 + tier * 8; tw(skyBeam, 1.6 + tier * 0.3, { Width0 = 0, Width1 = 0 }) end
		for _, l in skyLights do tw(l, 0.8, { Brightness = 0 }) end
		sound(SND.Burst, spot + Vector3.new(0, 10, 0), 1.2, 0.35)
		-- the sound of it: the hum cut dead, a deep impact and the thunder right overhead
		if hum then hum:Stop() end
		if A.wind then tw(A.wind, 1.5, { Volume = 0 }) end
		for _, e in vortex do e.Rate = 0 end
		sfx(SND.Impact, 1.1, 0.85)
		sfx(SND.Thunder2, 0.75, 1.05, 0.05)
		-- a column of raw energy punches up out of the open crate and narrows to nothing
		do
			local c0 = P("Column", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 0.6, 0)), Color3.new(), nil); c0.Transparency = 1
			local c1 = P("Column", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, 110, 0)), Color3.new(), nil); c1.Transparency = 1
			local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment"); a0.Parent = c0; a1.Parent = c1
			for layer = 1, 2 do
				local cb = Instance.new("Beam"); cb.Attachment0 = a0; cb.Attachment1 = a1; cb.FaceCamera = true; cb.Segments = 8
				cb.Width0 = layer == 1 and W * 0.9 or W * 1.8; cb.Width1 = layer == 1 and W * 1.6 or W * 3.2
				cb.LightEmission = 1; cb.LightInfluence = 0; cb.Brightness = layer == 1 and 2.2 or 1
				cb.Color = ColorSequence.new(rcol:Lerp(Color3.new(1, 1, 1), layer == 1 and 0.6 or 0.2), rcol)
				cb.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, layer == 1 and 0.15 or 0.55), NumberSequenceKeypoint.new(0.5, 0.7), NumberSequenceKeypoint.new(1, 1) })
				cb.Texture = TEX_SMOKE; cb.TextureMode = Enum.TextureMode.Stretch; cb.TextureSpeed = 2.2; cb.Parent = c0
				tw(cb, 1.3 + tier * 0.25, { Width0 = 0, Width1 = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end
			Debris:AddItem(c0, 2.6); Debris:AddItem(c1, 2.6)
		end
		-- the rubble round it is blown away by the blast
		table.clear(rubbleL)
		for _, p in fx:GetChildren() do
			if p.Name == "Rubble" and p:IsA("BasePart") then
				local o = Vector3.new(p.Position.X - spot.X, 0, p.Position.Z - spot.Z).Unit
				fling(p, o * (18 + math.random() * 12) + Vector3.new(0, 10 + math.random() * 10, 0), rnd3(20))
				task.delay(0.35, function() if p.Parent then tw(p, 0.35, { Transparency = 1 }) end end)
				Debris:AddItem(p, 0.8)
			end
		end
		shakeAmt = math.max(shakeAmt, 2.4 + tier * 0.5)
		-- Mythic and above: a ring of lightning strikes round the crate as it goes
		if tier >= 2 then
			for i = 1, tier * 2 do
				task.delay(i * 0.09, function()
					local a = i / (tier * 2) * math.pi * 2
					bolt(spot + Vector3.new(math.cos(a) * 9, 0, math.sin(a) * 9), 0.8 + tier * 0.15)
				end)
			end
		end
		-- Unique and above: the sky's tint flashes out to white and settles back
		if tier >= 3 then cc.TintColor = Color3.new(1, 1, 1); tw(cc, 2.5, { TintColor = Color3.fromRGB(255, 240, 222), Saturation = 0.05 }) end
	end
	-- slow motion through the blast for the rare pulls
	local slowmo = rank >= 3 and speed == 1
	-- (rarer pulls hang longer in it, and deeper)
	local slowK = tier >= 4 and 0.16 or tier >= 3 and 0.22 or tier >= 2 and 0.28 or 0.35
	-- (and eases back up to speed rather than snapping out of it)
	if slowmo then
		speed = slowK
		task.delay(0.6 + tier * 0.25, function()
			if speed ~= slowK then return end
			local t0s = os.clock()
			while os.clock() - t0s < 0.4 do
				if speed > 1.01 or speed < slowK - 0.001 then return end
				local k = (os.clock() - t0s) / 0.4
				speed = slowK + (1 - slowK) * k * k * (3 - 2 * k)
				RunService.RenderStepped:Wait()
			end
			if speed < 1 then speed = 1 end
		end)
	end
	-- the blast throws the chains and the padlock clear, out past where the walls will fall
	do
		local step = (1 / 60) * speed
		for _, ch in chains do
			local c = Vector3.zero
			for _, nd in ch.nodes do c += nd.p end
			c /= #ch.nodes
			local o = Vector3.new(c.X, 0, c.Z); o = o.Magnitude > 0.1 and o.Unit or Vector3.new(0, 0, -1)
			local v = o * (15 + math.random() * 4) + Vector3.new(0, 12 + math.random() * 3, 0)
			for _, nd in ch.nodes do nd.pp = nd.p - v * step end
		end
		local lo = Vector3.new(lock.cf.Position.X, 0, lock.cf.Position.Z)
		lo = lo.Magnitude > 0.1 and lo.Unit or Vector3.new(0, 0, -1)
		release(lock, lo * 15 + Vector3.new(1.5, 12, 0), Vector3.new(8, 3, 6), BD / 2 + 0.02)
	end
	sound(SND.Burst, spot + Vector3.new(0, 3, 0), 1.4, 0.75)
	sound(SND.Slam, spot, 0.9, 1.1)
	seam.Transparency = 1
	-- the lid flies off backwards, tumbling
	-- the lid blows off up and away, tumbling, and is gone before it lands
	local lidSpin = Vector3.new(6, (math.random() - 0.5) * 3, 0)
	local lidVel = base:VectorToWorldSpace(Vector3.new((math.random() - 0.5) * 8, 40, 26))
	-- (as one rigid piece: the bands ride on the lid instead of each tumbling about its own centre)
	do
		local lidMain = lid[1]
		local offs = {}
		for _, p in lid do offs[p] = lidMain.CFrame:ToObjectSpace(p.CFrame); loose[p] = true end
		local lcf, lv = lidMain.CFrame, lidVel
		local lc
		lc = RunService.RenderStepped:Connect(function(dt)
			if not lidMain.Parent then lc:Disconnect(); return end
			dt = math.min(dt, 1 / 30) * speed
			lv += Vector3.new(0, -GRAV * dt, 0)
			lcf = CFrame.new(lcf.Position + lv * dt) * lcf.Rotation * CFrame.Angles(lidSpin.X * dt, lidSpin.Y * dt, lidSpin.Z * dt)
			for p, o in offs do if p.Parent then p.CFrame = lcf * o end end
		end)
		table.insert(A.conns, lc)
		-- (and it's gone before it comes down)
		for _, p in lid do
			task.delay(0.3, function() if p.Parent then tw(p, 0.28, { Transparency = 1 }) end end)
			Debris:AddItem(p, 0.62)
		end
	end
	-- a pillar of light in the rarity's colour + sparkles
	local pillar = P("Pillar", Vector3.new(60, 4.5, 4.5), CFrame.new(spot + Vector3.new(0, 30, 0)) * CFrame.Angles(0, 0, math.rad(90)), rcol, Enum.Material.Neon, Enum.PartType.Cylinder)
	pillar.Transparency = 0.25; pillar.CastShadow = false
	tw(pillar, 1.6, { Transparency = 1, Size = Vector3.new(60, 1, 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	do
		local a = P("Spark", Vector3.one * 0.2, CFrame.new(spot + Vector3.new(0, H, 0)), Color3.new(), nil); a.Transparency = 1
		local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SPARK; e.Color = ColorSequence.new(rcol, Color3.new(1, 1, 1)); e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 0) }); e.Lifetime = NumberRange.new(1.2, 2.4)
		e.Speed = NumberRange.new(10, 26); e.SpreadAngle = Vector2.new(40, 40); e.EmissionDirection = Enum.NormalId.Top; e.Drag = 1.2
		e.Acceleration = Vector3.new(0, -9, 0); e.Parent = a; e:Emit(30 + rank * 20)
		Debris:AddItem(a, 4)
	end
	glow.Range = 26; glow.Brightness = 3.5
	tw(glow, 2.5, { Brightness = 0.8, Range = 16 })
	-- the crate tears itself apart: most planks snap in two (each half exactly where it was, a hair apart),
	-- the corner irons and bands are ripped off, and all of it is hurled outward, turning over - and gone
	-- before it comes down. What's left is the pallet, which grows into the showcase plinth.
	do
		local outN = { { walls.Front, Vector3.new(0, 0, -1) }, { walls.Back, Vector3.new(0, 0, 1) }, { walls.Left, Vector3.new(-1, 0, 0) }, { walls.Right, Vector3.new(1, 0, 0) } }
		local pieces = {}
		for _, gw in outN do
			local wn = base:VectorToWorldSpace(gw[2])
			for _, p in gw[1] do
				if p.Parent then
					parts[p] = nil; loose[p] = true
					if p.Name == "Stencil" then
						p:Destroy()
					elseif p.Name == "Plank" and math.random() < 0.8 then
						local f = 0.3 + math.random() * 0.4
						local L = p.Size.X
						for side = 0, 1 do
							local len = (side == 0 and f or 1 - f) * L - 0.03
							local cx = side == 0 and (-L / 2 + len / 2) or (L / 2 - len / 2)
							local q = P("PlankBit", Vector3.new(len, p.Size.Y, p.Size.Z), p.CFrame * CFrame.new(cx, 0, 0), p.Color, p.Material)
							table.insert(pieces, { q, wn, p.CFrame.RightVector * math.sign(cx) })
						end
						p:Destroy()
					else
						table.insert(pieces, { p, wn, Vector3.zero })
					end
				end
			end
		end
		for _, e in pieces do
			local q, wn, side = e[1], e[2], e[3]
			local h = q.Position.Y - spot.Y
			local v = wn * (13 + math.random() * 15) + side * (3 + math.random() * 5) + Vector3.new(0, 9 + h * 2.2 + math.random() * 10, 0)
			fling(q, v, rnd3(16) + Vector3.new(0, 0, 0))
			task.delay(0.5 + math.random() * 0.25, function() if q.Parent then tw(q, 0.3, { Transparency = 1 }) end end)
			Debris:AddItem(q, 1.2)
		end
		sound(SND.WoodBreak, spot + Vector3.new(0, 2, 0), 1.2, 0.95)
		sound(SND.WoodCrash, spot + Vector3.new(0, 2, 0), 1.0, 1.05)
		sound(SND.Chain, spot, 0.5, 0.7)
		shakeAmt = math.max(shakeAmt, 0.6)
		-- the pallet grows into the plinth: square, big enough for this tank and the ring of light round it
		local side = math.max(W, D)
		do
			local srcT = Previews:FindFirstChild(opts.TankId)
			if srcT then local ok, sz = pcall(function() return srcT:GetExtentsSize() end); if ok then side = math.max(side, math.max(sz.X, sz.Z) + 2.2) end end
		end
		task.spawn(function()
			local er = 0
			local w0, d0 = W, D
			while er < 0.5 and fx.Parent do
				local q = er / 0.5
				q = q * q * (3 - 2 * q)
				local top = 0.4 + 0.3 * q
				local dy = top - palletTop
				palletTop = top
				plinthW, plinthD = w0 + (side - w0) * q, d0 + (side - d0) * q
				pallet.Size = Vector3.new(plinthW, top, plinthD); parts[pallet] = CFrame.new(0, top / 2, 0); pallet.CFrame = crateCF * parts[pallet]
				-- (carrying anything lying on it)
				for _, p in fx:GetChildren() do
					if p:IsA("BasePart") and loose[p] and p ~= pallet then
						local lp = base:PointToObjectSpace(p.Position)
						if math.abs(lp.X) < plinthW / 2 and math.abs(lp.Z) < plinthD / 2 and lp.Y < top + 0.6 then p.CFrame = p.CFrame + Vector3.new(0, math.max(dy, top + 0.05 - lp.Y), 0) end
					end
				end
				er += RunService.RenderStepped:Wait() * speed
			end
			palletTop = 0.7; plinthW, plinthD = side, side
			pallet.Size = Vector3.new(side, 0.7, side); parts[pallet] = CFrame.new(0, 0.35, 0); pallet.CFrame = crateCF * parts[pallet]
		end)
	end

	-- ---------- 4b. Legendary and above: the tank's own cutscene (LegendaryCutscenes) ----------
	-- to black, the film, and back to the crate - where the tank then rises
	do
		local LCm = script.Parent:FindFirstChild("LegendaryCutscenes")
		local okR, CS = pcall(function() return LCm and require(LCm) end)
		-- (opts.SkipFilm: the player turned these off in Settings - straight on to the reveal)
		if okR and CS and CS.Has(opts.TankId) and not opts.SkipFilm then
			tw(fade, 0.4, { BackgroundTransparency = 0 }); task.wait(0.42)
			cineHold = true
			local hadStage = stage.Parent
			stage.Parent = nil; fx.Parent = nil
			-- (put back as it was, not forced on: ConsolePerf keeps the crate's focus off on consoles)
			local dofWas = dof.Enabled
			dof.Enabled = false
			local first = opts.FirstFilm == true
			local okP, err = pcall(CS.Play, opts.TankId, { Cam = cam, Fade = fade, Volume = vol, Speed = function() return speed end, Character = char, NoSkip = first })
			if not okP then warn("[Crate] cutscene: " .. tostring(err)) end
			-- (watched through once: tell the profile, so next time it can be skipped)
			if okP and first then
				task.spawn(function()
					local G = script.Parent:FindFirstChild("Garage")
					if G then pcall(function() G:InvokeServer("FilmSeen", opts.TankId) end) end
				end)
			end
			fade.BackgroundTransparency = 0
			stage.Parent = hadStage; fx.Parent = workspace
			dof.Enabled = dofWas
			cineHold = false
			speed = opts.TimeScale or 1
			cam.CFrame = CFrame.lookAt(camPos, focus)
			task.wait(0.15)
			tw(fade, 0.6, { BackgroundTransparency = 1 })
		end
	end

	-- ---------- 5. the tank rises onto a turntable and turns ----------
	if legend then
		-- the depot's lights come back on one by one round the showcase; the storm clears and the wind drops
		tw(Lighting, 1.4, L0)
		if A.cloudsBack then A.cloudsBack(2.5) end
		if A.wind then tw(A.wind, 2, { Volume = 0 }) end
		for i, e in stageLights do
			task.delay(0.3 + i * 0.12, function() if e[1].Parent then e[1].Enabled = e[3]; e[1].Brightness = e[2]; if e[4] then e[4].Material = e[5]; e[4].Color = e[6] end; if e[1].Parent:IsA("BasePart") then sound(SND.Click, e[1].Parent.Position, 0.5, 0.7) end end end)
		end
	end
	-- the theme comes in as it rises
	camFov = 62
	-- a rim light behind it in the rarity's colour, and sparkles swirling round the turntable
	do
		-- (a rim from high behind, aimed at the turret, so it edges the tank instead of flooding the floor; and a
		-- soft warm key from the camera's side so its face isn't lost in shadow)
		local rl = P("RimLight", Vector3.one * 0.2, CFrame.lookAt((base * CFrame.new(-2, 9, 10)).Position, spot + Vector3.new(0, 3, 0)), Color3.new(), nil); rl.Transparency = 1
		local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Angle = 30; sl.Range = 24; sl.Brightness = 0; sl.Color = rcol; sl.Parent = rl
		tw(sl, 1.2, { Brightness = 1.2 + rank * 0.25 })
		local kl = P("KeyLight", Vector3.one * 0.2, CFrame.lookAt((base * CFrame.new(6, 6, -12)).Position, spot + Vector3.new(0, 2, 0)), Color3.new(), nil); kl.Transparency = 1
		local ks = Instance.new("SpotLight"); ks.Face = Enum.NormalId.Front; ks.Angle = 40; ks.Range = 30; ks.Brightness = 0; ks.Color = Color3.fromRGB(255, 232, 205); ks.Parent = kl
		tw(ks, 1.2, { Brightness = 1.3 })
		if rank >= 2 then
			local sa = P("Swirl", Vector3.new(8, 0.2, 8), CFrame.new(spot + Vector3.new(0, 0.5, 0)), Color3.new(), nil); sa.Transparency = 1
			local se = Instance.new("ParticleEmitter"); se.Texture = TEX_SPARK; se.Color = ColorSequence.new(rcol, Color3.new(1, 1, 1)); se.LightEmission = 1
			se.Size = NumberSequence.new(0.25, 0); se.Lifetime = NumberRange.new(1.5, 3); se.Speed = NumberRange.new(1, 3); se.Rate = 8 + rank * 6
			se.Acceleration = Vector3.new(0, 1.5, 0); se.EmissionDirection = Enum.NormalId.Top; se.Shape = Enum.ParticleEmitterShape.Box; se.Parent = sa
		end
	end
	local tank
	local src = Previews:FindFirstChild(opts.TankId)
	local turnY = 0
	local deck = base * CFrame.new(0, 0.72, 0)
	local tsize = Vector3.new(4, 3, 8)
	if src then
		tank = src:Clone(); tank.Name = "Showcase"
		for _, d in tank:GetDescendants() do
			if d:IsA("BasePart") then d.Anchored = true; d.CanCollide = false; d.CanQuery = false; d.CanTouch = false
			elseif d:IsA("LuaSourceContainer") then d:Destroy() end
		end
		local cf, size = tank:GetBoundingBox()
		tsize = size
		-- keep the model's own pivot offset from the bottom-centre of its box
		tank:SetAttribute("_off", 0)
		tank.Parent = fx
		local rel = cf:ToObjectSpace(tank:GetPivot())
		local bottom = Vector3.new(0, size.Y / 2, 0)
		tank:SetAttribute("_ok", true)
		-- it comes up three-quarters on to the camera
		turnY = math.rad(-35)
		-- it materialises out of the light just above the plinth and settles onto it - it never passes through
		-- anything on the way (it used to rise up through the pallet)
		local tvis = {}
		for _, d in tank:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then table.insert(tvis, d); d.LocalTransparencyModifier = 1 end
		end
		local LIFT = 2.4
		tank:PivotTo(deck * CFrame.new(0, LIFT, 0) * CFrame.Angles(0, turnY, 0) * CFrame.new(bottom) * rel)
		local tr = os.clock()
		local TR = 1.15
		while (os.clock() - tr) * speed < TR do
			local k0 = (os.clock() - tr) * speed / TR
			local k = 1 - (1 - k0) ^ 3
			local vis = math.min(1, k0 / 0.4)
			vis = vis * vis * (3 - 2 * vis)
			for _, d in tvis do d.LocalTransparencyModifier = 1 - vis end
			turnY += 0.01
			tank:PivotTo(deck * CFrame.new(0, LIFT * (1 - k), 0) * CFrame.Angles(0, turnY, 0) * CFrame.new(bottom) * rel)
			RunService.RenderStepped:Wait()
		end
		for _, d in tvis do d.LocalTransparencyModifier = 0 end
		tank:PivotTo(deck * CFrame.Angles(0, turnY, 0) * CFrame.new(bottom) * rel)
		-- (a soft settle: a breath of dust off the plinth)
		sound(SND.Slam, spot, 0.45, 0.7)
		do
			local a = P("SettleDust", Vector3.new(size.X, 0.2, size.Z), deck * CFrame.new(0, 0.1, 0), Color3.new(), nil); a.Transparency = 1
			local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(dustCol)
			e.Size = NumberSequence.new(0.6, 2.2); e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
			e.Lifetime = NumberRange.new(0.8, 1.4); e.Speed = NumberRange.new(1.5, 3.5); e.Drag = 2; e.SpreadAngle = Vector2.new(80, 80)
			e.Shape = Enum.ParticleEmitterShape.Box; e.Rotation = NumberRange.new(0, 360); e.Parent = a; e:Emit(14)
			Debris:AddItem(a, 2)
		end
		tank:SetAttribute("_rel", true)
		-- it comes alive: the engine turns over with a cough of exhaust and a shudder, the headlamps flick on, and
		-- the turret swings round to look at you - and keeps watching you as the turntable turns - with a nod
		-- of the gun
		local root = tank:FindFirstChild("Root")
		local turret = tank:FindFirstChild("Turret")
		local gun = (turret and turret:FindFirstChild("Gun", true)) or tank:FindFirstChild("Gun", true)
		local piv0 = tank:GetPivot()
		-- (which way the gun points: from the turret's centre out to the farthest piece of the gun - the muzzle.
		-- Models disagree about which way their hull block faces, the barrel never lies)
		-- the turret turns about its RING: the turret base's centre (or the turret body without the gun). The
		-- turret's whole bounding box reaches out along the barrel, and swinging about that point slid the turret
		-- off its ring - it looked broken off the hull, with the empty ring showing behind it (T-60 crate reveal)
		local ringW = piv0.Position
		if turret then
			local tb = turret:FindFirstChild("TurretBase")
			if tb and tb:IsA("BasePart") then
				ringW = tb.Position
			else
				local lo, hi
				for _, q in turret:GetDescendants() do
					if q:IsA("BasePart") and not q:FindFirstAncestor("Gun") then
						lo = lo and lo:Min(q.Position) or q.Position; hi = hi and hi:Max(q.Position) or q.Position
					end
				end
				ringW = lo and (lo + hi) / 2 or turret:GetBoundingBox().Position
			end
		end
		local hullF = root and root.CFrame.LookVector or piv0.LookVector
		local trunW
		if gun then
			-- (the barrel's long axis, and whichever end of it is farther from the turret's centre is the muzzle;
			-- no part called a barrel: the long axis of the whole gun)
			local axisCF, len
			local best = 0
			for _, q in gun:GetDescendants() do
				if q:IsA("BasePart") and q.Name:lower():find("barrel") then
					local l = math.max(q.Size.X, q.Size.Y, q.Size.Z)
					if l > best then best = l; axisCF = q.CFrame; len = q.Size end
				end
			end
			if not axisCF then axisCF, len = gun:GetBoundingBox() end
			local ax = (len.X >= len.Y and len.X >= len.Z) and axisCF.RightVector or (len.Y >= len.Z and axisCF.UpVector or axisCF.LookVector)
			local L = math.max(len.X, len.Y, len.Z)
			local e1, e2 = axisCF.Position + ax * L / 2, axisCF.Position - ax * L / 2
			local function hd(p) return Vector3.new(p.X - ringW.X, 0, p.Z - ringW.Z).Magnitude end
			local muzzle = hd(e1) >= hd(e2) and e1 or e2
			local nearD = math.huge
			if hd(muzzle) > 0.3 then
				local dir = Vector3.new(muzzle.X - ringW.X, 0, muzzle.Z - ringW.Z).Unit
				hullF = dir
				-- the trunnions: where the gun's nearest pieces sit along that line
				for _, q in gun:GetDescendants() do
					if q:IsA("BasePart") then
						local pr = (q.Position - ringW):Dot(dir)
						if pr < nearD then nearD = pr end
					end
				end
				local gy = 0; local gn = 0
				for _, q in gun:GetDescendants() do if q:IsA("BasePart") then gy += q.Position.Y; gn += 1 end end
				trunW = Vector3.new(ringW.X, gy / math.max(1, gn), ringW.Z) + dir * math.max(0, nearD)
			end
		end
		hullF = Vector3.new(hullF.X, 0, hullF.Z).Unit
		local fwdL = piv0:VectorToObjectSpace(hullF)
		local ringL = turret and piv0:PointToObjectSpace(ringW) or nil
		local trunL = trunW and piv0:PointToObjectSpace(trunW) or nil
		local st = { yaw = 0, applied = 0, pitch = 0, appliedP = 0, rockT = -1, track = false }
		local spin
		spin = RunService.RenderStepped:Connect(function(dt)
			if not tank.Parent then spin:Disconnect() return end
			turnY += dt * 0.38
			-- (the engine catching: a short shudder through the hull)
			local rock = CFrame.new()
			if st.rockT >= 0 then
				st.rockT += dt
				local a = math.max(0, 1 - st.rockT / 0.9)
				rock = CFrame.Angles(math.sin(st.rockT * 38) * 0.012 * a, 0, math.sin(st.rockT * 31) * 0.008 * a)
			end
			local pv = deck * CFrame.Angles(0, turnY, 0) * CFrame.new(bottom) * rock * rel
			tank:PivotTo(pv)
			-- the turret tracks the camera (no faster than a real traverse), within reason either side
			if turret and ringL then
				if st.track then
					local f = pv:VectorToWorldSpace(fwdL)
					local c = pv * ringL
					local toCam = cam.CFrame.Position - c
					toCam = Vector3.new(toCam.X, 0, toCam.Z).Unit
					local want = math.atan2(f:Cross(toCam).Y, f:Dot(toCam))
					-- (the short way round, eased: quick through the middle of the swing, settling onto you)
					local diff = (want - st.yaw + math.pi) % (2 * math.pi) - math.pi
					local step = math.rad(80) * dt
					st.yaw += math.clamp(diff * math.min(1, dt * 3.2), -step, step)
				end
				local d = st.yaw - st.applied
				if math.abs(d) > 1e-5 then
					local c = pv * ringL
					turret:PivotTo(CFrame.new(c) * CFrame.Angles(0, d, 0) * CFrame.new(-c) * turret:GetPivot())
					st.applied = st.yaw
				end
			end
			-- the gun's nod, about its trunnions
			if gun and trunL then
				local dp = st.pitch - st.appliedP
				if math.abs(dp) > 1e-5 then
					local c = ringL and (pv * ringL) or pv.Position
					local ry = CFrame.Angles(0, st.applied, 0)
					local tw0 = pv * trunL
					local trun = c + ry:VectorToWorldSpace(tw0 - c)
					local fwd = ry:VectorToWorldSpace(pv:VectorToWorldSpace(fwdL))
					local right = fwd:Cross(Vector3.yAxis)
					if right.Magnitude > 0.01 then
						gun:PivotTo(CFrame.new(trun) * CFrame.fromAxisAngle(right.Unit, dp) * CFrame.new(-trun) * gun:GetPivot())
					end
					st.appliedP = st.pitch
				end
			end
		end)
		task.spawn(function()
			task.wait(0.2)
			if not tank.Parent then return end
			-- the engine: this tank's own (TankAudio's sound profiles), cranked over, revved, settling to idle
			local okSP, SPm = pcall(function() return require(script.Parent:WaitForChild("SoundProfiles", 2)) end)
			local vt = (opts.TypeName or ""):find("Heavy") and "Heavy" or (opts.TypeName or ""):find("Light") and "Light" or (opts.TypeName or ""):find("Truck") and "Truck" or "Medium"
			local eid, epitch, evol = "rbxassetid://8213083943", 1, 1
			if okSP and SPm and SPm.EngineFor then pcall(function() eid, epitch, evol = SPm.EngineFor(opts.TankId, vt) end) end
			local eng = sfx(eid, 0, 0.35 * (epitch or 1), nil, true); eng.Looped = true
			tw(eng, 0.3, { Volume = 0.5 * (evol or 1) * vol })
			tw(eng, 0.55, { PlaybackSpeed = 1.3 * (epitch or 1) })
			task.delay(0.6, function() if eng.Parent then tw(eng, 0.9, { PlaybackSpeed = 0.95 * (epitch or 1), Volume = 0.32 * (evol or 1) * vol }) end end)
			st.rockT = 0
			-- a cough of black exhaust from the back deck, then a thin haze
			if root then
				local _, bs = tank:GetBoundingBox()
				local ex = Instance.new("Attachment"); ex.Position = Vector3.new(0, bs.Y * 0.1, bs.Z * 0.46); ex.Parent = root
				local e = Instance.new("ParticleEmitter"); e.Texture = TEX_SMOKE; e.Color = ColorSequence.new(Color3.fromRGB(46, 44, 42), Color3.fromRGB(120, 116, 110))
				e.Size = NumberSequence.new(0.6, 3.4); e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
				e.Lifetime = NumberRange.new(1.2, 2.2); e.Speed = NumberRange.new(2, 5); e.SpreadAngle = Vector2.new(25, 25); e.Drag = 1.5
				e.EmissionDirection = Enum.NormalId.Top; e.Acceleration = Vector3.new(0, 1.5, 0); e.Rotation = NumberRange.new(0, 360); e.RotSpeed = NumberRange.new(-30, 30)
				e.Rate = 0; e.Parent = ex; e:Emit(22)
				task.delay(0.5, function() if e.Parent then e.Rate = 3; e.Color = ColorSequence.new(Color3.fromRGB(110, 106, 100), Color3.fromRGB(150, 146, 140)) end end)
			end
			task.wait(0.55)
			-- the headlamps flick on (two at the front of the hull, found the way TankAudio finds them)
			if root and tank.Parent then
				local _, bs = tank:GetBoundingBox()
				local named = {}
				for _, q in tank:GetDescendants() do
					if q:IsA("BasePart") and not (turret and q:IsDescendantOf(turret)) then
						local n = q.Name:lower()
						if n:find("headl") or n:find("lamp") then table.insert(named, root.CFrame:PointToObjectSpace(q.Position)) end
					end
				end
				local spots = {}
				if #named >= 2 then
					table.sort(named, function(a, b) return a.Z < b.Z end)
					local l, r
					for _, p in named do if p.X < 0 and not l then l = p elseif p.X >= 0 and not r then r = p end end
					if l and r then spots = { l, r } end
				end
				if #spots == 0 then spots = { Vector3.new(-bs.X * 0.3, bs.Y * 0.05, -bs.Z * 0.5), Vector3.new(bs.X * 0.3, bs.Y * 0.05, -bs.Z * 0.5) } end
				local lamps = {}
				for _, sp in spots do
					local a = Instance.new("Attachment"); a.Position = sp + Vector3.new(0, 0, -0.1); a.Parent = root
					local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Range = 26; sl.Angle = 38; sl.Brightness = 0; sl.Color = Color3.fromRGB(255, 232, 190); sl.Parent = a
					local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromScale(1.1, 1.1); bb.LightInfluence = 0; bb.Adornee = a; bb.Parent = a
					local img = Instance.new("ImageLabel"); img.BackgroundTransparency = 1; img.Size = UDim2.fromScale(1, 1); img.Image = TEX_SPARK; img.ImageColor3 = sl.Color; img.ImageTransparency = 1; img.Parent = bb
					table.insert(lamps, { sl, img })
				end
				local function set(on) for _, l in lamps do l[1].Brightness = on and 1.6 or 0; l[2].ImageTransparency = on and 0.1 or 1 end end
				sound(SND.Click, spot, 0.5, 1.4)
				set(true); task.wait(0.06); set(false); task.wait(0.09); set(true); task.wait(0.05); set(false); task.wait(0.12); set(true)
			end
			task.wait(0.35)
			-- the turret comes round to look at you
			st.track = true
			task.wait(1.6)
			-- and the gun dips in a nod
			if gun and trunL then
				local t0n = os.clock()
				while os.clock() - t0n < 0.9 and tank.Parent do
					local q = (os.clock() - t0n) / 0.9
					st.pitch = -math.rad(7) * math.sin(q * math.pi)
					RunService.RenderStepped:Wait()
				end
				st.pitch = 0
			end
		end)
	end
	-- turntable ring under it in the rarity's colour
	local ringPart = P("Turntable", Vector3.new(0.12, math.max(tsize.X, tsize.Z) + 1.6, math.max(tsize.X, tsize.Z) + 1.6), deck * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.rad(90)), rcol, Enum.Material.Neon, Enum.PartType.Cylinder)
	-- (just a thin glowing ring at its rim: a filled neon disc washed the whole floor in the rarity colour)
	ringPart.Transparency = 1; ringPart.CastShadow = false
	do
		local R0 = math.max(tsize.X, tsize.Z) / 2 + 0.8
		local n = 48
		for i = 0, n - 1 do
			local a0, a1 = i / n * math.pi * 2, (i + 1) / n * math.pi * 2
			local p0, p1 = Vector3.new(math.cos(a0) * R0, 0.05, math.sin(a0) * R0), Vector3.new(math.cos(a1) * R0, 0.05, math.sin(a1) * R0)
			local seg = P("TurnRing", Vector3.new(0.12, 0.05, (p1 - p0).Magnitude - 0.012), deck * CFrame.lookAt((p0 + p1) / 2, p1), rcol, Enum.Material.Neon)
			seg.CastShadow = false; seg.Transparency = 0.15
		end
	end
	-- frame the showcase: off to the left so the info panel sits on the right
	local r = math.max(tsize.Magnitude * 1.05, 11)
	camTarget = (base * CFrame.new(r * 0.35, r * 0.32 + 1, -r)).Position
	focus = (base * CFrame.new(-r * 0.22, tsize.Y * 0.45 + 0.4, 0)).Position
	dof.FocusDistance = r; dofMinR = tsize.Magnitude; dof.InFocusRadius = math.max(dofMinR, r * 0.6)
	skipLbl.Visible = false
	speed = 1
	wait(0.35)

	-- ---------- the card ----------
	local panel = Instance.new("Frame"); panel.AnchorPoint = Vector2.new(1, 0.5); panel.Position = UDim2.new(1, 60, 0.5, 0)
	panel.Size = UDim2.fromOffset(380, 440); panel.BackgroundColor3 = Color3.fromRGB(22, 23, 20); panel.BackgroundTransparency = 0.12; panel.Parent = ui
	local pc = Instance.new("UICorner"); pc.CornerRadius = UDim.new(0, 10); pc.Parent = panel
	local ps = Instance.new("UIStroke"); ps.Color = rcol; ps.Thickness = 2.5; ps.Parent = panel
	local scale = Instance.new("UIScale"); scale.Parent = panel
	local vp = cam.ViewportSize
	scale.Scale = math.clamp(math.min(vp.X / 1500, vp.Y / 820), 0.6, 1.2)
	local function L(text, y, size, col, font, h)
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Position = UDim2.fromOffset(18, y); l.Size = UDim2.new(1, -36, 0, h or size + 6)
		l.Font = font or Enum.Font.GothamBold; l.TextSize = size; l.TextColor3 = col or Color3.fromRGB(235, 232, 220)
		l.TextXAlignment = Enum.TextXAlignment.Left; l.TextWrapped = true; l.Text = text; l.Parent = panel
		return l
	end
	L((opts.Rarity or ""):upper(), 14, 30, rcol, Enum.Font.GothamBlack)
	if tonumber(opts.Odds) and tonumber(opts.Odds) >= 1 then
		local n = tonumber(opts.Odds)
		local txt = n >= 1000 and string.format("1 in %s", tostring(math.floor(n + 0.5)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")) or ("1 in " .. math.floor(n + 0.5))
		L(txt, 50, 16, Color3.fromRGB(200, 196, 180), Enum.Font.GothamBold)
	end
	L(opts.Name or opts.TankId, 76, 26, nil, Enum.Font.GothamBlack, 34)
	L(opts.TypeName or "", 112, 14, Color3.fromRGB(170, 170, 160), Enum.Font.Gotham)
	if opts.GunText and opts.GunText ~= "" then L(opts.GunText, 132, 13, Color3.fromRGB(210, 206, 194), Enum.Font.Gotham) end
	local tag = L(opts.New and "NEW VEHICLE!" or ("+1  ·  you now have " .. (opts.Count or 1)), 154, 16, opts.New and Color3.fromRGB(150, 240, 130) or Color3.fromRGB(240, 200, 90), Enum.Font.GothamBlack)
	local statsF = Instance.new("Frame"); statsF.BackgroundTransparency = 1; statsF.Position = UDim2.fromOffset(18, 190); statsF.Size = UDim2.new(1, -36, 0, 130); statsF.Parent = panel
	if opts.DrawStats then pcall(opts.DrawStats, statsF) end
	-- rare pulls: how many of these were ever built
	if (opts.RarityRank or 1) >= 3 and opts.TankId then
		local okC, Cat = pcall(require, game:GetService("ReplicatedStorage").Squads.TankCatalog)
		local bt = okC and Cat.BuiltText and Cat.BuiltText(opts.TankId)
		if bt then
			local bl = L(bt, 330, 15, rcol:Lerp(Color3.fromRGB(245, 240, 225), 0.35), Enum.Font.GothamBold, 40)
			bl.Name = "BuiltLine"; bl.TextYAlignment = Enum.TextYAlignment.Top
		end
	end
	local function btn(text, x, col)
		local b = Instance.new("TextButton"); b.Size = UDim2.fromOffset(168, 42); b.Position = UDim2.new(0, x, 1, -58); b.BackgroundColor3 = col
		b.TextColor3 = Color3.fromRGB(245, 240, 225); b.Font = Enum.Font.GothamBlack; b.TextSize = 13; b.TextWrapped = true; b.Text = text; b.AutoButtonColor = true; b.Parent = panel
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 8); c.Parent = b
		return b
	end
	local cont = btn("CONTINUE", 18, Color3.fromRGB(70, 86, 56)); cont.Name = "ContinueBtn"
	local again = (opts.CanAgain and opts.CanAgain()) and btn("OPEN ANOTHER", 194, Color3.fromRGB(160, 116, 40)) or nil
	if again then again.Name = "AgainBtn" end
	panel.Name = "CardPanel"
	-- button prompts for the device in hand: CONTINUE [A]/[Cross] or [Enter], OPEN ANOTHER [Y]/[Triangle] or [R]
	local function labelButtons()
		local h1, h2 = Input.Hint("Enter", "A"), Input.Hint("R", "Y")
		cont.Text = h1 ~= "" and ("CONTINUE  " .. h1) or "CONTINUE"
		if again then again.Text = h2 ~= "" and ("OPEN ANOTHER  " .. h2) or "OPEN ANOTHER" end
		skipLbl.Text = skipText()
	end
	labelButtons()
	local inputConn = Input.Changed:Connect(labelButtons)
	tw(panel, 0.45, { Position = UDim2.new(1, -40, 0.5, 0) }, Enum.EasingStyle.Back)
	pcall(function() GuiService.SelectedObject = cont end)
	-- (nothing else in the scene may take the selection)
	for _, d in ui:GetDescendants() do if d:IsA("GuiButton") and d ~= cont and d ~= again then d.Selectable = false end end

	local result
	local bound = Instance.new("BindableEvent")
	cont.Activated:Connect(function() result = result or "done"; bound:Fire() end)
	if again then again.Activated:Connect(function() result = result or "again"; bound:Fire() end) end
	local keyConn = UIS.InputBegan:Connect(function(i, gp)
		-- (controller buttons count even when the UI has claimed them - wherever the selection sits, Cross / A
		-- carries on and Triangle / Y opens another; the card can never swallow them and strand the player)
		local pad = i.UserInputType.Name:find("Gamepad") ~= nil
		if gp and not pad then return end
		if i.KeyCode == Enum.KeyCode.ButtonB or i.KeyCode == Enum.KeyCode.Escape or i.KeyCode == Enum.KeyCode.Return or i.KeyCode == Enum.KeyCode.ButtonA then result = result or "done"; bound:Fire()
		elseif again and (i.KeyCode == Enum.KeyCode.ButtonY or i.KeyCode == Enum.KeyCode.R) then result = result or "again"; bound:Fire() end
	end)
	skipConn:Disconnect(); passConn:Disconnect()
	table.insert(A.conns, keyConn); table.insert(A.conns, inputConn)
	if not result then bound.Event:Wait() end
	keyConn:Disconnect(); inputConn:Disconnect()

	-- ---------- back to the game ----------
	pcall(function() GuiService.SelectedObject = nil end)
	tw(barT, 0.35, { Size = UDim2.new(1, 0, 0, 0) }); tw(barB, 0.35, { Size = UDim2.new(1, 0, 0, 0) })
	tw(panel, 0.3, { Position = UDim2.new(1, 420, 0.5, 0) })
	tw(fade, 0.35, { BackgroundTransparency = 0 })
	if revealMusic then tw(revealMusic, 0.35, { Volume = 0 }) end
	task.wait(0.37)
	camConn:Disconnect(); charConn:Disconnect(); physConn:Disconnect()
	for _, e in A.stageLights or {} do if e[1].Parent then e[1].Brightness = e[2]; e[1].Enabled = e[3] end; if e[4] then e[4].Material = e[5]; e[4].Color = e[6] end end
	bloom:Destroy(); cam.FieldOfView = A.oldFov or 70
	for _, d in hiddenChar do if d.Parent then d.LocalTransparencyModifier = 0 end end
	fx:Destroy(); cc:Destroy(); dof:Destroy()
	stage.Parent = nil
	restoreLight()
	if A.cloudsBack then pcall(A.cloudsBack) end
	restoreView(cam, A)
	cam.CameraType = oldType ~= Enum.CameraType.Scriptable and oldType or Enum.CameraType.Custom
	for _, c in A.respawnConns do c:Disconnect() end
	-- (to the body the player has NOW: after a reset during the scene the old humanoid is dead and gone, and a
	--  camera left on it stays stuck where he died)
	local nowHum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if nowHum then cam.CameraSubject = nowHum end
	if hum and oldWalk and hum:IsDescendantOf(workspace) then hum.WalkSpeed = oldWalk end
	if nowHum and nowHum ~= hum then nowHum.WalkSpeed = oldWalk or game:GetService("StarterPlayer").CharacterWalkSpeed end
	for _, g in hidden do if g.Parent then g.Enabled = true end end
	barT:Destroy(); barB:Destroy(); panel:Destroy()
	tw(fade, 0.45, { BackgroundTransparency = 1 })
	task.delay(0.5, function() ui:Destroy() end)
	current = nil
	return result
end

-- if the cutscene ever errors part-way, undo exactly what it changed: your camera, your character, the
-- screens IT hid (and only those), the area's light, the set
local function emergency(A)
	for _, c in A.conns or {} do pcall(function() c:Disconnect() end) end
	for _, d in A.hiddenChar or {} do if d.Parent then d.LocalTransparencyModifier = 0 end end
	for _, k in { "fx", "cc", "dof", "bloom" } do if A[k] then pcall(function() A[k]:Destroy() end) end end
	if A.oldFov then workspace.CurrentCamera.FieldOfView = A.oldFov end
	for _, e in A.stageLights or {} do if e[1].Parent then e[1].Brightness = e[2]; e[1].Enabled = e[3] end; if e[4] then e[4].Material = e[5]; e[4].Color = e[6] end end
	if A.stage then A.stage.Parent = nil end
	if A.restoreLight then pcall(A.restoreLight) end
	if A.cloudsBack then pcall(A.cloudsBack) end
	local cam = workspace.CurrentCamera
	pcall(restoreView, cam, A)
	cam.CameraType = (A.oldType and A.oldType ~= Enum.CameraType.Scriptable) and A.oldType or Enum.CameraType.Custom
	for _, c in A.respawnConns or {} do pcall(function() c:Disconnect() end) end
	local nowHum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if nowHum then cam.CameraSubject = nowHum end
	if A.hum and A.oldWalk and A.hum:IsDescendantOf(workspace) then A.hum.WalkSpeed = A.oldWalk end
	if nowHum and nowHum ~= A.hum then nowHum.WalkSpeed = A.oldWalk or game:GetService("StarterPlayer").CharacterWalkSpeed end
	for _, g in A.hidden or {} do if g.Parent then g.Enabled = true end end
	if A.ui then A.ui:Destroy() end
end
-- (the player's InCutscene attribute is on for the whole scene, cleared on every way out: NightVision,
--  MenuClient and GamepadControls stand down for it. A film inside the crate leaves it to the crate.)
function M.Play(opts)
	local setFlag = player:GetAttribute("InCutscene") ~= true
	if setFlag then player:SetAttribute("InCutscene", true) end
	local ok, res = pcall(play, opts)
	if setFlag then player:SetAttribute("InCutscene", nil) end
	if ok then return res end
	if current then pcall(emergency, current); current = nil end
	error(res, 0)
end

return M
