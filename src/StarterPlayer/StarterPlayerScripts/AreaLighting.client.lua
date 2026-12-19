-- AreaLighting - light, haze, colour, SKY and WEATHER for the front YOU are fighting on (each player can be
-- somewhere else, so it is all set on each client from its own front).
-- Tier-1 lighting pass (owner-approved 10 Dec 2026). The data lives in ReplicatedStorage.Squads.FrontLight:
--   * each front has its real sun height and its real moon height (GeographicLatitude, on the far-side branch so
--     the sun and moon never stand ahead of the attacker), its own weather states on the shared clock (changing at
--     12:00 and 00:00 with a 90 s blend), and a night brightness from its moon phase;
--   * every preset sets Brightness, Ambient, OutdoorAmbient, ColorShift_Top/Bottom, ShadowSoftness, exposure,
--     the Atmosphere, a documentary grade (Leningrad_Color) and Bloom intensity / size / threshold (never Enabled:
--     Potato and ConsolePerf own that).
--   * Settings > Sun in the sky > Hidden (Garage attribute HideSun): no sun disc, no sun rays, no glare. The light,
--     shadows and colour stay.
-- Night lift (owner, 10 Dec 2026): the night grade no longer crushes the darkest tones to pure black, so moonlit
-- tanks read as tank shapes; the moonlit ground stays as bright as before (FrontLight.NIGHT.Lift).
-- Test switches (workspace attributes, server-set like ClockOverride): FidOff_LightPass = true runs the old
-- behaviour (for before / after captures); WeatherOverride = "<state name>" pins the weather; FidOff_NightLift =
-- true turns the night lift off (before / after).
-- The crate scene and the films run their own light (paused while a "CrateCinematic" gui exists); the factory
-- (upgrades) scene keeps a fixed daylight at G 0.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local Defs = require(SQ:WaitForChild("AreaDefs"))
local DayNight = require(SQ:WaitForChild("DayNight"))
local FL = require(SQ:WaitForChild("FrontLight"))
local player = Players.LocalPlayer
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function C(t) return Color3.fromRGB(t[1], t[2], t[3]) end
local BLACK = Color3.new(0, 0, 0)
local MOON_SIZE = 3.5   -- Sky.MoonAngularSize (the place had 11, about 3x the sun disc): see the spec, section 2.3
-- the skyboxes are turned round (180 deg about Y): their painted sun glow and backlit cloud sat toward -Z, where the
-- sun stood at G 0. With the sun now behind the attacker, the glow goes with it and the sky ahead is clean.
local SKY_ROT = Vector3.new(0, 180, 0)

-- the place's own values, for what the old lighting never set (FidOff_LightPass puts them back)
local ORIG = { Ambient = Lighting.Ambient, ShadowSoftness = Lighting.ShadowSoftness, GeographicLatitude = Lighting.GeographicLatitude,
	ColorShift_Bottom = Lighting.ColorShift_Bottom }
do
	local b = Lighting:FindFirstChild("Bloom")
	if b and b:IsA("BloomEffect") then ORIG.Bloom = { b.Intensity, b.Size, b.Threshold } end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	ORIG.Sun = sky and sky.SunAngularSize or 11
	ORIG.Moon = sky and sky.MoonAngularSize or 11
	ORIG.SkyRot = sky and sky.SkyboxOrientation or Vector3.zero
end

-- property writes only when the value really changes (most of them sit still between weather changes)
local function setN(o, k, v) if math.abs(o[k] - v) > 1e-4 then o[k] = v end end
local function setC(o, k, v)
	local c = o[k]
	if math.abs(c.R - v.R) + math.abs(c.G - v.G) + math.abs(c.B - v.B) > 1e-3 then o[k] = v end
end
local function lerp(a, b, t) return a + (b - a) * t end

-- ==================================== presets, compiled once to Color3 ====================================
local PC = {}
for name, p in FL.Presets do
	local a = p.Atm
	PC[name] = { Clock = p.Clock, Bright = p.Bright, Amb = C(p.Amb), Out = C(p.Out), Top = C(p.Top), Bot = C(p.Bot), EnvD = p.EnvD, EnvS = p.EnvS,
		Soft = math.min(p.Soft, 0.6), Exp = p.Exp, AtmD = a[1], AtmO = a[2], AtmC = C(a[3]), AtmDc = C(a[4]), AtmG = a[5], AtmH = a[6],
		CCB = FL.BASE_GRADE.B + p.Mood[1], CCC = FL.BASE_GRADE.C + p.Mood[2], CCS = FL.BASE_GRADE.S + p.Mood[3],
		CCT = rgb(FL.BASE_GRADE.Tint[1] * p.Mood[4][1] / 255, FL.BASE_GRADE.Tint[2] * p.Mood[4][2] / 255, FL.BASE_GRADE.Tint[3] * p.Mood[4][3] / 255),
		BlI = p.Bloom[1], BlS = p.Bloom[2], BlT = p.Bloom[3], Sun = p.Sun and 1 or 0, Cloud = p.Cloud }
end
local N = FL.NIGHT
local NC = { Amb0 = C(N.Amb[1]), Amb1 = C(N.Amb[2]), Out0 = C(N.Out[1]), Out1 = C(N.Out[2]), Moon = C(N.Moon),
	AtmO = N.Atm[2], AtmC = C(N.Atm[3]), AtmDc = C(N.Atm[4]), AtmG = N.Atm[5], AtmH = N.Atm[6], AtmD = N.Atm[1],
	CCB = N.CC[1], CCC = N.CC[2], CCS = N.CC[3], CCT = C(N.CC[4]), BlI = N.Bloom[1], BlS = N.Bloom[2], BlT = N.Bloom[3] }

-- ==================================== the old lighting (FidOff_LightPass) ====================================
local LIGHT = {
	Winter = { 13.5, 1.4, rgb(140, 145, 155), { 0.42, 0.15, rgb(190, 196, 206), rgb(100, 110, 125), 0, 2.2 }, { 0.02, 0.08, -0.4, rgb(228, 235, 248) } },
	Beach  = { 14.5, 2.6, rgb(150, 148, 136), { 0.26, 0.05, rgb(196, 214, 230), rgb(110, 150, 190), 0.4, 0.8 }, { 0.04, 0.06, 0.12, rgb(255, 249, 236) } },
	Desert = { 15, 2.8, rgb(160, 150, 130), { 0.34, 0.1, rgb(232, 214, 176), rgb(196, 160, 110), 0.5, 2.0 }, { 0.05, 0.08, -0.05, rgb(255, 240, 214) } },
	Summer = { 13, 2.3, rgb(145, 145, 140), { 0.28, 0.08, rgb(200, 214, 226), rgb(120, 140, 160), 0.2, 1.0 }, { 0.03, 0.06, 0.0, rgb(255, 250, 240) } },
	Overcast = { 12, 1.6, rgb(140, 142, 140), { 0.4, 0.12, rgb(176, 184, 186), rgb(110, 120, 120), 0, 2.0 }, { 0.0, 0.08, -0.2, rgb(238, 242, 236) } },
	Smoke  = { 16.5, 1.8, rgb(140, 128, 116), { 0.4, 0.15, rgb(150, 136, 122), rgb(110, 86, 70), 0.1, 1.5 }, { 0.0, 0.12, -0.3, rgb(255, 236, 218) } },
}
local THEME_LIGHT = { Beach = "Beach", City = "Summer", Snow = "Winter", Ruins = "Smoke", Desert = "Desert", Steppe = "Summer", Bocage = "Overcast", SnowTown = "Winter", Forest = "Winter", Jungle = "Beach", Ash = "Overcast" }
local OLD_NIGHT = { Bright = 0.6, Outdoor = rgb(44, 52, 76), Atm = { 0.44, 0.05, rgb(40, 48, 70), rgb(22, 28, 42), 0, 1.3 }, CC = { 0, 0.1, -0.45, rgb(176, 196, 255) } }
local OLD_MOON_TINT = rgb(150, 170, 215)
local OLD_SKY_FOR = {
	Pacific = "CloudyDay", Paris = "CloudyDay", Kursk = "CloudyDay", JSaipan = "CloudyDay",
	Leningrad = "Overcast", Moscow = "Overcast", Bastogne = "Overcast", Bulge = "Overcast", Normandy = "Overcast",
	Stalingrad = "Backlit", Tunisia = "AridSky", DDay = "Stormy", Berlin = "Backlit", Okinawa = "Stormy", Vienna = "Overcast", NewGuinea = "Stormy",
	JLuzon = "Backlit", JKyushu = "CloudyDay", JNagasaki = "Overcast", JHiroshima = "Overcast", JTokyo = "Overcast", JIwoJima = "Overcast", JLeyte = "Stormy", JPeleliu = "CloudyDay",
}
local OLD_WEATHER = {
	Moscow = { "Snow" }, Bulge = { "Snow" }, Bastogne = { "Snow" }, Leningrad = { "LightSnow", "LightAsh" },
	Stalingrad = { "Ash", "Smoke" }, Tunisia = { "Dust" }, Kursk = { "Dust", "Smoke" },
	Normandy = { "Drizzle" }, DDay = { "Drizzle", "Smoke" }, Berlin = { "Ash", "Smoke" }, Okinawa = { "Drizzle" }, NewGuinea = { "Drizzle" }, Vienna = { "Drizzle", "Smoke" },
}
local function oldBlend(p, dark)
	local function L(a, b) return a + (b - a) * dark end
	local nv = math.clamp(Lighting:GetAttribute("NVBoost") or 0, 0, 1)
	Lighting.Brightness = L(p[2], OLD_NIGHT.Bright) + 1.3 * nv
	Lighting.ExposureCompensation = 3 * nv
	Lighting.OutdoorAmbient = p[3]:Lerp(OLD_NIGHT.Outdoor, dark):Lerp(rgb(120, 128, 120), 0.75 * nv)
	pcall(function() Lighting.ColorShift_Top = BLACK:Lerp(OLD_MOON_TINT, dark * (1 - nv)) end)
	Lighting.EnvironmentDiffuseScale = L(1, 0.25); Lighting.EnvironmentSpecularScale = L(1, 0.3)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		local a, n = p[4], OLD_NIGHT.Atm
		atm.Density, atm.Offset = L(a[1], n[1]) * (1 - 0.75 * nv), L(a[2], n[2])
		atm.Color = a[3]:Lerp(n[3], dark):Lerp(rgb(96, 104, 98), 0.55 * nv)
		atm.Decay = a[4]:Lerp(n[4], dark):Lerp(rgb(70, 78, 72), 0.55 * nv)
		atm.Glare, atm.Haze = L(a[5], n[5]), L(a[6], n[6]) * (1 - 0.6 * nv)
	end
	local cc = Lighting:FindFirstChild("Leningrad_Color")
	if cc then
		local c, n = p[5], OLD_NIGHT.CC
		cc.Brightness, cc.Contrast, cc.Saturation = L(c[1], n[1]), L(c[2], n[2]), L(c[3], n[3])
		cc.TintColor = c[4]:Lerp(n[4], dark)
	end
end

-- ==================================== the player's front ====================================
local curArea, curFront, curRow, curTut, curOld
local function readFront()
	local area = player:GetAttribute("Area")
	local def = area and Defs.Get(area)
	if not def then curArea = nil; return end
	curArea = area
	-- (the tutorial flag is the MAP's, as on the server: TankCombat.darkness reads ZoneMap.Def; JGuadalcanal and the
	--  Test Range stay at a fixed 14:30)
	curTut = def.Tutorial == true
	curFront, curRow = FL.FrontOf(area, player:GetAttribute("Campaign"))
	curOld = LIGHT[({ Leningrad = "Winter", DDay = "Overcast" })[area] or THEME_LIGHT[def.Theme] or "Summer"]
end

-- ==================================== sky ====================================
local SKIES = game.ReplicatedStorage:WaitForChild("AreaSkies", 10)
local FACES = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
local NIGHT_SKY = { SkyboxBk = "rbxasset://textures/sky/sky512_bk.tex", SkyboxDn = "rbxasset://textures/sky/sky512_dn.tex", SkyboxFt = "rbxasset://textures/sky/sky512_ft.tex",
	SkyboxLf = "rbxasset://textures/sky/sky512_lf.tex", SkyboxRt = "rbxasset://textures/sky/sky512_rt.tex", SkyboxUp = "rbxasset://textures/sky/sky512_up.tex" }
local skyMode
local function getSky()
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then sky = Instance.new("Sky"); sky.Parent = Lighting end
	return sky
end
-- faces: "night" (the engine's own sky: stars and the moon) or an AreaSkies name. Swapped only when it changes.
local function setFaces(sky, mode)
	if mode == skyMode then return end
	if mode == "night" then
		for _, f in FACES do sky[f] = NIGHT_SKY[f] end
	else
		local src = SKIES and SKIES:FindFirstChild(mode)
		if not src then return end
		for _, f in FACES do sky[f] = src[f] end
	end
	skyMode = mode
end
local function setSkyBits(sky, celestial, stars, sunSize, moonSize)
	if sky.CelestialBodiesShown ~= celestial then sky.CelestialBodiesShown = celestial end
	if sky.StarCount ~= stars then sky.StarCount = stars end
	if sky.SunAngularSize ~= sunSize then sky.SunAngularSize = sunSize end
	if sky.MoonAngularSize ~= moonSize then sky.MoonAngularSize = moonSize end
	if sky.SkyboxOrientation ~= SKY_ROT then sky.SkyboxOrientation = SKY_ROT end
end

-- ==================================== weather particles ====================================
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local function NS(...) return NumberSequence.new(...) end
-- each kind: a list of emitter settings (the box is 150 x 50 x 150 studs, centred 22 studs above the camera)
local KINDS = {
	Snow = { { Texture = SMOKE, Color = ColorSequence.new(rgb(250, 252, 255)), LightEmission = 0.25, LightInfluence = 0.6,
		Size = NS(0.24), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.05), NumberSequenceKeypoint.new(0.85, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(7, 10), Rate = 420, Speed = NumberRange.new(4, 6), SpreadAngle = Vector2.new(15, 15),
		Acceleration = Vector3.new(1.2, -0.6, 0.6), RotSpeed = NumberRange.new(-90, 90), Rotation = NumberRange.new(0, 360) },
		-- a few bigger clumps closer to the eye
		{ Texture = SMOKE, Color = ColorSequence.new(rgb(245, 248, 255)), LightInfluence = 0.6, Size = NS(0.42),
		Transparency = NS(0.15, 0.6), Lifetime = NumberRange.new(6, 8), Rate = 60, Speed = NumberRange.new(5, 7), SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(1.5, -0.5, 0.8), RotSpeed = NumberRange.new(-60, 60) } },
	LightSnow = { { Texture = SMOKE, Color = ColorSequence.new(rgb(250, 252, 255)), LightEmission = 0.2, LightInfluence = 0.6,
		Size = NS(0.2), Transparency = NS(0.05, 0.7), Lifetime = NumberRange.new(8, 11), Rate = 170, Speed = NumberRange.new(3, 5),
		SpreadAngle = Vector2.new(20, 20), Acceleration = Vector3.new(0.8, -0.4, 0.4), RotSpeed = NumberRange.new(-90, 90) } },
	Ash = { { Texture = SMOKE, Color = ColorSequence.new(rgb(60, 58, 56), rgb(190, 184, 176)), LightInfluence = 0.5,
		Size = NS(0.22), Transparency = NS(0, 0.5), Lifetime = NumberRange.new(9, 13), Rate = 300, Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(1.4, -0.25, 0.9), RotSpeed = NumberRange.new(-150, 150), Rotation = NumberRange.new(0, 360) },
		-- glowing embers carried on the hot wind
		{ Texture = FIRE, Color = ColorSequence.new(rgb(255, 170, 70), rgb(255, 90, 30)), LightEmission = 1, LightInfluence = 0,
		Size = NS(0.1, 0.03), Transparency = NS(0, 1), Lifetime = NumberRange.new(4, 7), Rate = 30, Speed = NumberRange.new(1, 2.5),
		SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(2, 0.3, 1.2), RotSpeed = NumberRange.new(-200, 200) } },
	LightAsh = { { Texture = SMOKE, Color = ColorSequence.new(rgb(110, 106, 102)), LightInfluence = 0.8,
		Size = NS(0.11), Transparency = NS(0.2, 0.8), Lifetime = NumberRange.new(9, 12), Rate = 35, Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(1, -0.25, 0.6), RotSpeed = NumberRange.new(-150, 150) } },
	Dust = { { Texture = SMOKE, Color = ColorSequence.new(rgb(214, 190, 146)), LightInfluence = 1,
		Size = NS(4, 9), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(6, 9), Rate = 24, Speed = NumberRange.new(6, 10), SpreadAngle = Vector2.new(10, 10),
		Acceleration = Vector3.new(7, -0.4, 2), RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360) },
		-- fine grit streaming past
		{ Texture = SMOKE, Color = ColorSequence.new(rgb(196, 170, 126)), LightInfluence = 1, Size = NS(0.1),
		Transparency = NS(0.15, 0.8), Lifetime = NumberRange.new(3, 5), Rate = 160, Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(30, 30),
		Acceleration = Vector3.new(14, -1, 4) } },
	Smoke = { { Texture = SMOKE, Color = ColorSequence.new(rgb(96, 90, 84)), LightInfluence = 1,
		Size = NS(6, 14), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.88), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(10, 14), Rate = 4, Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(2.5, 0.2, 1), RotSpeed = NumberRange.new(-10, 10), Rotation = NumberRange.new(0, 360) } },
	Drizzle = { { Texture = SMOKE, Color = ColorSequence.new(rgb(200, 210, 220)), LightInfluence = 0.7,
		Size = NS(0.09), Squash = NS(3), Transparency = NS(0.25, 0.55), Lifetime = NumberRange.new(1.3, 1.6), Rate = 420,
		Speed = NumberRange.new(38, 46), SpreadAngle = Vector2.new(4, 4), Acceleration = Vector3.new(0, -10, 0), Orientation = Enum.ParticleOrientation.VelocityParallel } },
}
local box = Instance.new("Part"); box.Name = "WeatherBox"; box.Anchored = true; box.CanCollide = false; box.CanQuery = false; box.CanTouch = false
box.Transparency = 1; box.Size = Vector3.new(150, 50, 150); box.CastShadow = false
-- groups[key] = { em = {emitters}, base = {their full rates} }. key = "<state>:<kind>" (old lighting: "old:<kind>").
-- During a weather change both states' emitters run, each at rate x its state's weight; the old state's are
-- destroyed when the change is over. Rates move smoothly; nothing is Clear()ed except in the crate and factory.
local groups = {}
local function clearWeather()
	for _, g in groups do for _, e in g.em do e:Destroy() end end
	table.clear(groups)
	box.Parent = nil
end
local function syncWeather(want)   -- want[key] = { kind, rate multiplier }
	for key, g in groups do
		if not want[key] then for _, e in g.em do e:Destroy() end; groups[key] = nil end
	end
	for key, w in want do
		local g = groups[key]
		if not g then
			g = { em = {}, base = {} }
			for _, props in KINDS[w[1]] or {} do
				local e = Instance.new("ParticleEmitter")
				e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
				e.EmissionDirection = Enum.NormalId.Bottom; e.LockedToPart = false
				for k, v in props do e[k] = v end
				table.insert(g.em, e); table.insert(g.base, props.Rate or 0)
				e.Rate = 0; e.Parent = box
			end
			groups[key] = g
		end
		for i, e in g.em do
			local r = g.base[i] * math.clamp(w[2], 0, 1)
			if math.abs(e.Rate - r) > 0.25 then e.Rate = r end
		end
	end
	box.Parent = next(groups) and workspace.CurrentCamera or nil
end
-- the box rides with the camera; weather stops while the factory (upgrades) scene or the crate scene is open
RunService.RenderStepped:Connect(function()
	if not box.Parent then return end
	local cam = workspace.CurrentCamera
	local p = cam.CFrame.Position + cam.CFrame.LookVector * 30
	box.CFrame = CFrame.new(p.X, cam.CFrame.Position.Y + 22, p.Z)
	local pg = player:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("Garage")
	local on = not (g and g:GetAttribute("InFactory")) and not (pg and pg:FindFirstChild("CrateCinematic"))
	-- (turning off also clears what's already falling: no snowflakes drifting through the crate scene)
	for _, gr in groups do for _, e in gr.em do if e.Enabled ~= on then e.Enabled = on; if not on then e:Clear() end end end end
end)

-- ==================================== sun rays ====================================
-- (owner, 10 Dec 2026: back on, subtle, on PC only.) On a PC, only where the sun is out (a sky that shows the sun and
-- a state with Sun = true, faded by the weather blend), in daylight. Off under overcast, storm, smoke and at night,
-- in the factory, in the crate scene and in films, on consoles and phones, with Potato, and with Hide the sun.
-- Test switch: workspace attribute FidOff_SunRays.
local RAYS_I, RAYS_S = 0.025, 0.2 -- (tried in Play at Kursk: 0.04+ washed the tank against the sun; 0.025 is a soft glow)
local raysPC = true
do
	local console = false
	pcall(function() console = game:GetService("GuiService"):IsTenFootInterface() end)
	if workspace:GetAttribute("ForceConsolePerf") then console = true end
	local UIS = game:GetService("UserInputService")
	local mobile = (UIS.TouchEnabled and not UIS.KeyboardEnabled and not console) or workspace:GetAttribute("ForceMobile") == true
	raysPC = not console and not mobile
end
local sunVis = 0       -- 0..1: how much sun this sky and weather show (set by the light tick)
local function sunRays()
	local rays = Lighting:FindFirstChild("SunRays")
	if not (rays and rays:IsA("SunRaysEffect")) then return end
	local pg = player:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("Garage")
	local on = raysPC and curArea ~= nil and not workspace:GetAttribute("FidOff_SunRays")
		and not (g and (g:GetAttribute("Potato") or g:GetAttribute("InFactory") or g:GetAttribute("HideSun")))
		and not (pg and pg:FindFirstChild("CrateCinematic")) and not player:GetAttribute("InCutscene")
		and sunVis > 0.05 and DayNight.Dark(curTut) < 0.35
	-- (owned here: whatever a film's restore or Potato's restore left switched on is put right on the next tick)
	if on then
		local i = RAYS_I * sunVis
		if math.abs(rays.Intensity - i) > 1e-4 then rays.Intensity = i end
		if rays.Spread ~= RAYS_S then rays.Spread = RAYS_S end
	end
	if rays.Enabled ~= on then rays.Enabled = on end
end

-- ==================================== the light tick ====================================
local mode            -- "new" / "old": which lighting ran last (switching puts the other one's leftovers right)
local function putBackOriginals()
	Lighting.Ambient = ORIG.Ambient; Lighting.ShadowSoftness = ORIG.ShadowSoftness
	Lighting.GeographicLatitude = ORIG.GeographicLatitude; Lighting.ColorShift_Bottom = ORIG.ColorShift_Bottom
	local b = Lighting:FindFirstChild("Bloom")
	if b and b:IsA("BloomEffect") and ORIG.Bloom then b.Intensity, b.Size, b.Threshold = ORIG.Bloom[1], ORIG.Bloom[2], ORIG.Bloom[3] end
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if sky then sky.SunAngularSize = ORIG.Sun; sky.MoonAngularSize = ORIG.Moon; sky.SkyboxOrientation = ORIG.SkyRot end
end

local function oldTick(inFactory)
	local dark = inFactory and 0 or DayNight.Dark(curTut)
	Lighting.ClockTime = (curTut or inFactory) and curOld[1] or DayNight.Clock()
	oldBlend(curOld, dark)
	local sky = getSky()
	local night = dark > 0.55
	setFaces(sky, night and "night" or (OLD_SKY_FOR[curArea] or "CloudyDay"))
	if night then
		if not sky.CelestialBodiesShown then sky.CelestialBodiesShown = true end
		if sky.StarCount ~= 2500 then sky.StarCount = 2500 end
	else
		local shows = skyMode == "CloudyDay" or skyMode == "AridSky"
		if sky.CelestialBodiesShown ~= shows then sky.CelestialBodiesShown = shows end
		if sky.StarCount ~= 0 then sky.StarCount = 0 end
		sunVis = shows and 1 or 0
	end
	if night then sunVis = 0 end
	local want = {}
	for _, kind in OLD_WEATHER[curArea] or {} do want["old:" .. kind] = { kind, 1 } end
	syncWeather(want)
end

local lastInfo = {}      -- what the tick decided, for tests (AreaLighting.Info)
local function newTick(inFactory, hideSun)
	local row = curRow
	local A, B, mix = FL.StateAt(row, curFront)
	local pa, pb = PC[A.Preset] or PC.ClearSummer, PC[B.Preset] or PC.ClearSummer
	local function n(k) return pa[k] + (pb[k] - pa[k]) * mix end
	local function c(k) return pa[k]:Lerp(pb[k], mix) end
	local clock = (curTut or inFactory) and n("Clock") or DayNight.Clock()
	local dark = inFactory and 0 or DayNight.Dark(curTut)
	local nv = math.clamp(Lighting:GetAttribute("NVBoost") or 0, 0, 1)
	setN(Lighting, "ClockTime", clock)
	-- the sun and moon: behind or beside the attacker, at the front's real heights (factory: today's G 0)
	setN(Lighting, "GeographicLatitude", inFactory and 0 or FL.GAt(row, clock))
	-- night light from the front's moon
	local cloud = n("Cloud")
	local nl = FL.NightLight(row, cloud)
	local nB = N.BrightLo + N.BrightK * nl
	-- the night lift: 0..1, by moonlight (never under night vision, which has its own gain)
	local LF = N.Lift
	local lift = (LF and not workspace:GetAttribute("FidOff_NightLift")) and (LF.Min + (1 - LF.Min) * nl) * (1 - nv) or 0
	setN(Lighting, "Brightness", lerp(n("Bright"), nB, dark) + 1.3 * nv)
	setC(Lighting, "Ambient", c("Amb"):Lerp(NC.Amb0:Lerp(NC.Amb1, nl), dark):Lerp(rgb(60, 66, 60), 0.5 * nv))
	setC(Lighting, "OutdoorAmbient", c("Out"):Lerp(NC.Out0:Lerp(NC.Out1, nl), dark):Lerp(rgb(120, 128, 120), 0.75 * nv))
	pcall(function()
		setC(Lighting, "ColorShift_Top", c("Top"):Lerp(NC.Moon, dark):Lerp(BLACK, nv))
		setC(Lighting, "ColorShift_Bottom", c("Bot"):Lerp(BLACK, dark))
	end)
	setN(Lighting, "EnvironmentDiffuseScale", lerp(n("EnvD"), N.EnvD, dark))
	setN(Lighting, "EnvironmentSpecularScale", lerp(n("EnvS"), N.EnvS, dark))
	setN(Lighting, "ShadowSoftness", math.min(0.6, lerp(n("Soft"), lerp(N.SoftNoMoon, N.Soft, nl), dark)))
	setN(Lighting, "ExposureCompensation", lerp(n("Exp"), N.Exp + (LF and LF.Exp or 0) * lift, dark) + 3 * nv)
	-- the sky changes under a short haze veil (a skybox can't blend): swapped as the weather blend crosses half-way
	local dom = mix < 0.5 and A or B
	local bump = (A.Sky ~= B.Sky and not inFactory) and math.sin(math.pi * mix) or 0
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		local dD = n("AtmD") + 0.06 * bump
		setN(atm, "Density", lerp(dD, math.max(NC.AtmD, 0.9 * dD), dark) * (1 - 0.75 * nv))
		setN(atm, "Offset", lerp(n("AtmO"), NC.AtmO, dark))
		setC(atm, "Color", c("AtmC"):Lerp(NC.AtmC, dark):Lerp(rgb(96, 104, 98), 0.55 * nv))
		setC(atm, "Decay", c("AtmDc"):Lerp(NC.AtmDc, dark):Lerp(rgb(70, 78, 72), 0.55 * nv))
		setN(atm, "Glare", hideSun and 0 or lerp(n("AtmG"), NC.AtmG, dark))
		setN(atm, "Haze", lerp(n("AtmH") + 1.2 * bump, NC.AtmH, dark) * (1 - 0.6 * nv))
	end
	local cc = Lighting:FindFirstChild("Leningrad_Color")
	if cc then
		setN(cc, "Brightness", lerp(n("CCB"), NC.CCB, dark)); setN(cc, "Contrast", lerp(n("CCC"), NC.CCC + ((LF and LF.C or NC.CCC) - NC.CCC) * lift, dark))
		setN(cc, "Saturation", lerp(n("CCS"), NC.CCS, dark)); setC(cc, "TintColor", c("CCT"):Lerp(NC.CCT, dark))
	end
	local bl = Lighting:FindFirstChild("Bloom")
	if bl and bl:IsA("BloomEffect") then
		setN(bl, "Intensity", lerp(n("BlI"), NC.BlI, dark)); setN(bl, "Size", lerp(n("BlS"), NC.BlS, dark)); setN(bl, "Threshold", lerp(n("BlT"), NC.BlT, dark))
	end
	-- sky, sun disc, moon, stars
	local sky = getSky()
	local night = dark > 0.55
	local showsSun = dom.Sky == "CloudyDay" or dom.Sky == "AridSky"
	local sunState = n("Sun")
	if night then
		if cloud < 0.5 then
			setFaces(sky, "night")
			setSkyBits(sky, (row.Moon or 0) >= 0.25, math.floor(2500 * (1 - cloud)), hideSun and 0 or ORIG.Sun, MOON_SIZE)
		else
			-- a cloudy night: the state's own sky goes black under the clock (verified 10 Dec, V6): no stars, no moon
			setFaces(sky, dom.Sky)
			setSkyBits(sky, false, 0, hideSun and 0 or ORIG.Sun, MOON_SIZE)
		end
		sunVis = 0
	else
		setFaces(sky, dom.Sky)
		setSkyBits(sky, showsSun and sunState >= 0.5, 0, hideSun and 0 or ORIG.Sun, MOON_SIZE)
		local skyAB = ((A.Sky == "CloudyDay" or A.Sky == "AridSky") and 1 or 0) * (1 - mix) + ((B.Sky == "CloudyDay" or B.Sky == "AridSky") and 1 or 0) * mix
		sunVis = inFactory and 0 or math.min(skyAB, sunState)
	end
	-- weather particles: both states during a change, each at its weight
	local want = {}
	local function add(st, w)
		if w <= 0.001 then return end
		for _, x in st.Wx do want[st.Name .. ":" .. x[1]] = { x[1], x[2] * w } end
	end
	if A == B then add(A, 1) else add(A, 1 - mix); add(B, mix) end
	syncWeather(want)
	lastInfo.Front, lastInfo.A, lastInfo.B, lastInfo.Mix, lastInfo.Clock, lastInfo.Dark, lastInfo.NightLight = curFront, A.Name, B.Name, mix, clock, dark, nl
	lastInfo.NightLift = lift
end

local function tick()
	if not curArea then sunRays(); return end
	local pg = player:FindFirstChild("PlayerGui")
	-- the crate cutscene and the films run their own light on their own set
	if pg and pg:FindFirstChild("CrateCinematic") then sunRays(); return end
	local g = pg and pg:FindFirstChild("Garage")
	local inFactory = g and g:GetAttribute("InFactory") == true
	local hideSun = g and g:GetAttribute("HideSun") == true
	if workspace:GetAttribute("FidOff_LightPass") then
		if mode ~= "old" then mode = "old"; skyMode = nil; clearWeather(); putBackOriginals() end
		oldTick(inFactory)
	else
		if mode ~= "new" then mode = "new"; skyMode = nil; clearWeather() end
		newTick(inFactory, hideSun)
	end
	sunRays()
end

-- the front changed: Area and Campaign are written one after the other (SessionManager, AreaServer), so the
-- re-light waits a frame for both
local pending = false
local function apply()
	if pending then return end
	pending = true
	task.defer(function()
		pending = false
		local was = curFront
		readFront()
		if curFront ~= was then skyMode = nil; clearWeather() end
		tick()
	end)
end
player:GetAttributeChangedSignal("Area"):Connect(apply)
player:GetAttributeChangedSignal("Campaign"):Connect(apply)
workspace:GetAttributeChangedSignal("FidOff_LightPass"):Connect(apply)
workspace:GetAttributeChangedSignal("WeatherOverride"):Connect(apply)
workspace:GetAttributeChangedSignal("FidOff_NightLift"):Connect(apply)
-- night vision fading in / out: re-light at once (not on the half-second clock tick)
Lighting:GetAttributeChangedSignal("NVBoost"):Connect(tick)
-- Hide the sun changed in Settings: at once
task.spawn(function()
	local g = player:WaitForChild("PlayerGui"):WaitForChild("Garage", 60)
	if g then g:GetAttributeChangedSignal("HideSun"):Connect(tick) end
end)
apply()
-- the clock runs: sun position, light, sky and weather follow it
task.spawn(function()
	while true do
		task.wait(0.5)
		tick()
	end
end)

-- (for tests: what the light tick decided last - script.LightInfo:Invoke())
local info = Instance.new("BindableFunction"); info.Name = "LightInfo"
info.OnInvoke = function() return table.clone(lastInfo) end
info.Parent = script
