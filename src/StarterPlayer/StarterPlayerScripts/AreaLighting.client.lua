-- AreaLighting — light, haze, colour, SKY and WEATHER for the front YOU are fighting on (each player can be
-- somewhere else, so it is all set on each client from its own area).
--   Sky     : a skybox per front (ReplicatedStorage.AreaSkies): grey winter overcast, Stalingrad's burning
--             orange haze, Tunisia's pale desert sky, a storm front over Omaha, fair-weather cloud elsewhere
--   Weather : particles in a box that rides above the camera — snow (Moscow, the Ardennes, Bastogne,
--             Leningrad), ash and embers (Stalingrad, a little over Leningrad), blowing dust (Tunisia, Kursk),
--             drifting battle smoke (Kursk), drizzle (Normandy, D-Day). Off inside the factory.
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local Defs = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("AreaDefs"))
local player = Players.LocalPlayer
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local LIGHT = {
	Winter = { 13.5, 1.4, rgb(140, 145, 155), { 0.42, 0.15, rgb(190, 196, 206), rgb(100, 110, 125), 0, 2.2 }, { 0.02, 0.08, -0.4, rgb(228, 235, 248) } },
	Beach  = { 14.5, 2.6, rgb(150, 148, 136), { 0.26, 0.05, rgb(196, 214, 230), rgb(110, 150, 190), 0.4, 0.8 }, { 0.04, 0.06, 0.12, rgb(255, 249, 236) } },
	Desert = { 15, 2.8, rgb(160, 150, 130), { 0.34, 0.1, rgb(232, 214, 176), rgb(196, 160, 110), 0.5, 2.0 }, { 0.05, 0.08, -0.05, rgb(255, 240, 214) } },
	Summer = { 13, 2.3, rgb(145, 145, 140), { 0.28, 0.08, rgb(200, 214, 226), rgb(120, 140, 160), 0.2, 1.0 }, { 0.03, 0.06, 0.0, rgb(255, 250, 240) } },
	Overcast = { 12, 1.6, rgb(140, 142, 140), { 0.4, 0.12, rgb(176, 184, 186), rgb(110, 120, 120), 0, 2.0 }, { 0.0, 0.08, -0.2, rgb(238, 242, 236) } },
	Smoke  = { 16.5, 1.8, rgb(140, 128, 116), { 0.4, 0.15, rgb(150, 136, 122), rgb(110, 86, 70), 0.1, 1.5 }, { 0.0, 0.12, -0.3, rgb(255, 236, 218) } },
}
local THEME_LIGHT = { Beach = "Beach", City = "Summer", Snow = "Winter", Ruins = "Smoke", Desert = "Desert", Steppe = "Summer", Bocage = "Overcast", SnowTown = "Winter", Forest = "Winter", Jungle = "Beach", Ash = "Overcast" }
-- day / night: one clock for everyone (DayNight). Each front keeps its own daylight preset; at night every
-- preset fades to the same moonlit dark (blue-black ambient, thick low haze, washed-out colour): the moon
-- throws a faint cold light and soft shadows - enough to make out the ground, a road, the shape of a tank
-- close by - while the flares, headlights, muzzle flashes and fires still do the real lighting. The tutorial
-- beach stays in daylight.
local DayNight = require(game.ReplicatedStorage.Squads:WaitForChild("DayNight"))
local NIGHT = { Bright = 0.6, Outdoor = rgb(44, 52, 76), Atm = { 0.44, 0.05, rgb(40, 48, 70), rgb(22, 28, 42), 0, 1.3 }, CC = { 0, 0.1, -0.45, rgb(176, 196, 255) } }
-- (the moon itself: a cool blue-white directional light from where it stands in the sky)
local MOON_TINT = rgb(150, 170, 215)
local cur, curId, curTut
local function blend(dark)
	local p = cur
	if not p then return end
	local function L(a, b) return a + (b - a) * dark end
	-- night vision (Settings; the NightVision script sets NVBoost 0..1 as it fades in): the image intensifier
	-- opens up the dark - more light and ambient, a thinner haze - and NightVision tints it green
	local nv = math.clamp(Lighting:GetAttribute("NVBoost") or 0, 0, 1)
	Lighting.Brightness = L(p[2], NIGHT.Bright) + 1.3 * nv
	-- (the exposure is owned here, absolutely: 0 on the battlefield plus the intensifier's 3 stops of gain - so
	--  whatever a crate opening or cutscene left behind is put right on the next tick)
	Lighting.ExposureCompensation = 3 * nv
	Lighting.OutdoorAmbient = p[3]:Lerp(NIGHT.Outdoor, dark):Lerp(Color3.fromRGB(120, 128, 120), 0.75 * nv)
	-- moonlight: the light that comes down from the sky goes cold blue at night (day: plain white sunlight)
	pcall(function() Lighting.ColorShift_Top = Color3.new(0, 0, 0):Lerp(MOON_TINT, dark * (1 - nv)) end)
	Lighting.EnvironmentDiffuseScale = L(1, 0.25); Lighting.EnvironmentSpecularScale = L(1, 0.3)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		local a, n = p[4], NIGHT.Atm
		-- (night vision's gain brightens haze as much as the ground: the night haze is thinned right down under it,
		--  or the picture turns into a glowing green wall a few tanks away)
		atm.Density, atm.Offset = L(a[1], n[1]) * (1 - 0.75 * nv), L(a[2], n[2])
		-- (through the intensifier the night haze reads as a pale glow, not a black wall over everything far off)
		atm.Color = a[3]:Lerp(n[3], dark):Lerp(Color3.fromRGB(96, 104, 98), 0.55 * nv)
		atm.Decay = a[4]:Lerp(n[4], dark):Lerp(Color3.fromRGB(70, 78, 72), 0.55 * nv)
		atm.Glare, atm.Haze = L(a[5], n[5]), L(a[6], n[6]) * (1 - 0.6 * nv)
	end
	local cc = Lighting:FindFirstChild("Leningrad_Color")
	if cc then
		local c, n = p[5], NIGHT.CC
		cc.Brightness, cc.Contrast, cc.Saturation = L(c[1], n[1]), L(c[2], n[2]), L(c[3], n[3])
		cc.TintColor = c[4]:Lerp(n[4], dark)
	end
end
local function apply()
	local id = player:GetAttribute("Area")
	local def = id and Defs.Get(id)
	if not def then return end
	-- per-front overrides: Leningrad's winter siege, the grey storm front over Omaha on 6 June
	cur = LIGHT[({ Leningrad = "Winter", DDay = "Overcast" })[id] or THEME_LIGHT[def.Theme] or "Summer"]
	curId, curTut = id, def.Tutorial == true
	blend(DayNight.Dark(curTut))
end

-- ---------------- sky ----------------
local SKIES = game.ReplicatedStorage:WaitForChild("AreaSkies", 10)
local SKY_FOR = {
	Pacific = "CloudyDay", Paris = "CloudyDay", Kursk = "CloudyDay", JSaipan = "CloudyDay",
	Leningrad = "Overcast", Moscow = "Overcast", Bastogne = "Overcast", Bulge = "Overcast", Normandy = "Overcast",
	Stalingrad = "Backlit", Tunisia = "AridSky", DDay = "Stormy", Berlin = "Backlit", Okinawa = "Stormy", Vienna = "Overcast", NewGuinea = "Stormy",
}
SKY_FOR.JLuzon = "Backlit"; SKY_FOR.JKyushu = "CloudyDay"; SKY_FOR.JNagasaki = "Overcast"; SKY_FOR.JHiroshima = "Overcast"; SKY_FOR.JTokyo = "Overcast"
SKY_FOR.JIwoJima = "Overcast"
SKY_FOR.JLeyte = "Stormy"
SKY_FOR.JPeleliu = "CloudyDay"
local FACES = { "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }
local NIGHT_SKY = { SkyboxBk = "rbxasset://textures/sky/sky512_bk.tex", SkyboxDn = "rbxasset://textures/sky/sky512_dn.tex", SkyboxFt = "rbxasset://textures/sky/sky512_ft.tex",
	SkyboxLf = "rbxasset://textures/sky/sky512_lf.tex", SkyboxRt = "rbxasset://textures/sky/sky512_rt.tex", SkyboxUp = "rbxasset://textures/sky/sky512_up.tex" }
local skyMode
local function setSky(id, night)
	local mode = (night and "night" or (SKY_FOR[id] or "CloudyDay"))
	if mode == skyMode then return end
	skyMode = mode
	local sky = Lighting:FindFirstChildOfClass("Sky")
	if not sky then sky = Instance.new("Sky"); sky.Parent = Lighting end
	if night then
		-- the engine's own sky goes dark with the clock and shows the stars and moon
		for _, f in FACES do sky[f] = NIGHT_SKY[f] end
		sky.CelestialBodiesShown = true; sky.StarCount = 2500
		return
	end
	local src = SKIES and SKIES:FindFirstChild(mode)
	if not src then return end
	for _, f in FACES do sky[f] = src[f] end
	-- no sun disc through smoke, cloud cover or snow cloud
	sky.CelestialBodiesShown = mode == "CloudyDay" or mode == "AridSky"; sky.StarCount = 0
end

-- ---------------- weather ----------------
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local function NS(...) return NumberSequence.new(...) end
-- each kind: a list of emitter settings (the box is 150 x 50 x 150 studs, centred 22 studs above the camera)
local KINDS = {
	Snow = { { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(250, 252, 255)), LightEmission = 0.25, LightInfluence = 0.6,
		Size = NS(0.24), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.1, 0.05), NumberSequenceKeypoint.new(0.85, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(7, 10), Rate = 420, Speed = NumberRange.new(4, 6), SpreadAngle = Vector2.new(15, 15),
		Acceleration = Vector3.new(1.2, -0.6, 0.6), RotSpeed = NumberRange.new(-90, 90), Rotation = NumberRange.new(0, 360) },
		-- a few bigger clumps closer to the eye
		{ Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(245, 248, 255)), LightInfluence = 0.6, Size = NS(0.42),
		Transparency = NS(0.15, 0.6), Lifetime = NumberRange.new(6, 8), Rate = 60, Speed = NumberRange.new(5, 7), SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(1.5, -0.5, 0.8), RotSpeed = NumberRange.new(-60, 60) } },
	LightSnow = { { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(250, 252, 255)), LightEmission = 0.2, LightInfluence = 0.6,
		Size = NS(0.2), Transparency = NS(0.05, 0.7), Lifetime = NumberRange.new(8, 11), Rate = 170, Speed = NumberRange.new(3, 5),
		SpreadAngle = Vector2.new(20, 20), Acceleration = Vector3.new(0.8, -0.4, 0.4), RotSpeed = NumberRange.new(-90, 90) } },
	Ash = { { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(60, 58, 56), Color3.fromRGB(190, 184, 176)), LightInfluence = 0.5,
		Size = NS(0.22), Transparency = NS(0, 0.5), Lifetime = NumberRange.new(9, 13), Rate = 300, Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(1.4, -0.25, 0.9), RotSpeed = NumberRange.new(-150, 150), Rotation = NumberRange.new(0, 360) },
		-- glowing embers carried on the hot wind
		{ Texture = FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 170, 70), Color3.fromRGB(255, 90, 30)), LightEmission = 1, LightInfluence = 0,
		Size = NS(0.1, 0.03), Transparency = NS(0, 1), Lifetime = NumberRange.new(4, 7), Rate = 30, Speed = NumberRange.new(1, 2.5),
		SpreadAngle = Vector2.new(60, 60), Acceleration = Vector3.new(2, 0.3, 1.2), RotSpeed = NumberRange.new(-200, 200) } },
	LightAsh = { { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(110, 106, 102)), LightInfluence = 0.8,
		Size = NS(0.11), Transparency = NS(0.2, 0.8), Lifetime = NumberRange.new(9, 12), Rate = 35, Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.new(40, 40), Acceleration = Vector3.new(1, -0.25, 0.6), RotSpeed = NumberRange.new(-150, 150) } },
	Dust = { { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(214, 190, 146)), LightInfluence = 1,
		Size = NS(4, 9), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.72), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(6, 9), Rate = 24, Speed = NumberRange.new(6, 10), SpreadAngle = Vector2.new(10, 10),
		Acceleration = Vector3.new(7, -0.4, 2), RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360) },
		-- fine grit streaming past
		{ Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(196, 170, 126)), LightInfluence = 1, Size = NS(0.1),
		Transparency = NS(0.15, 0.8), Lifetime = NumberRange.new(3, 5), Rate = 160, Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(30, 30),
		Acceleration = Vector3.new(14, -1, 4) } },
	Smoke = { { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(96, 90, 84)), LightInfluence = 1,
		Size = NS(6, 14), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.88), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(10, 14), Rate = 4, Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(20, 20),
		Acceleration = Vector3.new(2.5, 0.2, 1), RotSpeed = NumberRange.new(-10, 10), Rotation = NumberRange.new(0, 360) } },
	Drizzle = { { Texture = SMOKE, Color = ColorSequence.new(Color3.fromRGB(200, 210, 220)), LightInfluence = 0.7,
		Size = NS(0.09), Squash = NS(3), Transparency = NS(0.25, 0.55), Lifetime = NumberRange.new(1.3, 1.6), Rate = 420,
		Speed = NumberRange.new(38, 46), SpreadAngle = Vector2.new(4, 4), Acceleration = Vector3.new(0, -10, 0), Orientation = Enum.ParticleOrientation.VelocityParallel } },
}
local WEATHER = {
	Moscow = { "Snow" }, Bulge = { "Snow" }, Bastogne = { "Snow" }, Leningrad = { "LightSnow", "LightAsh" },
	Stalingrad = { "Ash", "Smoke" }, Tunisia = { "Dust" }, Kursk = { "Dust", "Smoke" },
	Normandy = { "Drizzle" }, DDay = { "Drizzle", "Smoke" }, Berlin = { "Ash", "Smoke" }, Okinawa = { "Drizzle" }, NewGuinea = { "Drizzle" }, Vienna = { "Drizzle", "Smoke" },
}
local box = Instance.new("Part"); box.Name = "WeatherBox"; box.Anchored = true; box.CanCollide = false; box.CanQuery = false; box.CanTouch = false
box.Transparency = 1; box.Size = Vector3.new(150, 50, 150); box.CastShadow = false
local emitters = {}
local function setWeather(id)
	for _, e in emitters do e:Destroy() end
	table.clear(emitters)
	for _, kind in WEATHER[id] or {} do
		for _, props in KINDS[kind] or {} do
			local e = Instance.new("ParticleEmitter")
			e.Shape = Enum.ParticleEmitterShape.Box; e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
			e.EmissionDirection = Enum.NormalId.Bottom; e.LockedToPart = false
			for k, v in props do e[k] = v end
			e.Parent = box
			table.insert(emitters, e)
		end
	end
	box.Parent = #emitters > 0 and workspace.CurrentCamera or nil
end
-- the box rides with the camera; weather stops while the factory (upgrades) scene is open
game:GetService("RunService").RenderStepped:Connect(function()
	if not box.Parent then return end
	local cam = workspace.CurrentCamera
	local p = cam.CFrame.Position + cam.CFrame.LookVector * 30
	box.CFrame = CFrame.new(p.X, cam.CFrame.Position.Y + 22, p.Z)
	local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
	local on = not (g and g:GetAttribute("InFactory")) and not (player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("CrateCinematic"))
	-- (turning off also clears what's already falling: no snowflakes drifting through the crate scene)
	for _, e in emitters do if e.Enabled ~= on then e.Enabled = on; if not on then e:Clear() end end end
end)

local baseApply = apply
apply = function()
	baseApply()
	local id = player:GetAttribute("Area")
	if not id then return end
	skyMode = nil
	setSky(id, DayNight.Dark(curTut) > 0.55)
	setWeather(id)
end
player:GetAttributeChangedSignal("Area"):Connect(apply)
-- night vision fading in / out: re-light at once (not on the half-second clock tick)
Lighting:GetAttributeChangedSignal("NVBoost"):Connect(function()
	if not curId or (player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("CrateCinematic")) then return end
	local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
	if g and g:GetAttribute("InFactory") then return end
	blend(DayNight.Dark(curTut))
end)
apply()
-- the clock runs: sun position, light and sky follow it (the factory scene keeps its own daylight)
task.spawn(function()
	while true do
		task.wait(0.5)
		-- the crate cutscene runs its own light on its own set
		if curId and not (player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("CrateCinematic")) then
			local g = player:FindFirstChild("PlayerGui") and player.PlayerGui:FindFirstChild("Garage")
			local inFactory = g and g:GetAttribute("InFactory")
			local dark = inFactory and 0 or DayNight.Dark(curTut)
			Lighting.ClockTime = (curTut or inFactory) and cur[1] or DayNight.Clock()
			blend(dark)
			setSky(curId, dark > 0.55)
		end
	end
end)
