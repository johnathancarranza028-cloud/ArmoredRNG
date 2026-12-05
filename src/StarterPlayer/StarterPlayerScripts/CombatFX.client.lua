-- CombatFX — client-side visuals and sound for gunfire, shells, rockets, explosions and building damage.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Fx = game.ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Fx")
local player = Players.LocalPlayer

local SND = {
	Cannon = "rbxassetid://119600156281658",
	Explosion = "rbxassetid://138278545827368",
	MG = "rbxassetid://9116358356",
	Rifle = "rbxassetid://98063753863205",
	Ricochet = "rbxassetid://132825961615609",   -- "Tank shell ricochet"
	Clang = "rbxassetid://133529119213142",      -- rico_hit_metalplate_03 (shell fails to get through)
	Pen = "rbxassetid://77397029385902",         -- metal_hit_SFX (shell punches through)
}
-- gun reports by calibre (recorded cannon samples from the Creator Store); each tank's gun picks one by its
-- calibre and barrel length and gets its own pitch, so a 37 mm crack, a 75 L/24 thump and an 88 sound different
local GUN_SND = {
	G37 = "rbxassetid://18304900323",      -- 37 mm KwK 36
	G37Far = "rbxassetid://18304900722",   -- the same gun heard from far off
	G75 = "rbxassetid://18245885467",      -- 75 mm cannon, exterior
	G76 = "rbxassetid://18245544654",      -- 76 mm cannon, exterior
	G88 = "rbxassetid://18221697746",      -- 88 mm cannon, exterior
	G122 = "rbxassetid://121731573890845", -- large-calibre cannon, exterior
}
-- every gun has its own sound profile (ReplicatedStorage.Squads.SoundProfiles): the shooter's model carries
-- the gun's name (GunName), which maps back to the gun id
local SP = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("SoundProfiles"))
local Cat = require(game.ReplicatedStorage.Squads:WaitForChild("TankCatalog"))
local gunIdByName = {}
for id, g in Cat.Guns do if g.Name then gunIdByName[g.Name] = id end end
local function gunProfile(model)
	local cal = model and model:GetAttribute("GunCal") or 75
	local name = model and model:GetAttribute("GunName") or ""
	local id = gunIdByName[name]
	if not id and model then
		-- no shot fired yet this life: the vehicle's own main gun
		local t = Cat.Tanks[model:GetAttribute("TankId") or ""]
		id = t and t.Gun
	end
	return (id and SP.Gun[id]) or SP.GunFallback(cal)
end
local function gunReport(model)
	local p = gunProfile(model)
	return SP.Sounds[p.Snd] or GUN_SND.G75, p.Pitch or 1, p.Vol or 1.5, p.Cut, p
end
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"

local fxFolder = Instance.new("Folder"); fxFolder.Name = "ClientFX"; fxFolder.Parent = workspace
local function anchorAt(pos: Vector3, life: number)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.new(0.1, 0.1, 0.1); p.CFrame = CFrame.new(pos); p.Parent = fxFolder
	Debris:AddItem(p, life or 4)
	return p
end
-- which Settings slider each sound answers to (AudioMix): filled in below, once every sound table exists
local SND_CAT = {}
local function sound(id, pos, vol, pitch, stopAfter, maxDist)
	local a = anchorAt(pos, (stopAfter and stopAfter + 1) or 12)
	local s = Instance.new("Sound"); s.SoundId = id; s.Volume = vol or 1; s.PlaybackSpeed = pitch or 1
	if SND_CAT[id] then s:SetAttribute("SndCat", SND_CAT[id]) end
	s.RollOffMaxDistance = maxDist or 400; s.RollOffMinDistance = 12; s.Parent = a
	s:Play()
	if stopAfter then task.delay(stopAfter, function() s:Stop() end) end
end
local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end
local function smoke(pos: Vector3, n: number, size: number, color: Color3?, velocity: Vector3?, life: number?)
	local a = anchorAt(pos, 6)
	local e = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(color or Color3.fromRGB(110, 106, 100)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(1, size * 1.6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new((life or 2) * 0.6, life or 2), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30), Drag = 2, Acceleration = velocity or Vector3.new(0, 2, 0),
		LightInfluence = 0.6,
	})
	e:Emit(n)
end
local function sparks(pos: Vector3, normal: Vector3, n: number, color: Color3?)
	local a = anchorAt(pos, 2)
	a.CFrame = CFrame.lookAt(pos, pos + normal)
	local e = emitter(a, {
		Texture = TEX_SPARK, Color = ColorSequence.new(color or Color3.fromRGB(255, 200, 120)), LightEmission = 1,
		Size = NumberSequence.new(0.18, 0), Lifetime = NumberRange.new(0.15, 0.4), Speed = NumberRange.new(8, 22),
		SpreadAngle = Vector2.new(50, 50), EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -30, 0),
	})
	e:Emit(n)
end
local function flash(pos: Vector3, size: number, color: Color3, life: number)
	local p = Instance.new("Part"); p.Shape = Enum.PartType.Ball; p.Anchored = true; p.CanCollide = false; p.CanQuery = false
	p.Material = Enum.Material.Neon; p.Color = color; p.Size = Vector3.one * size * 0.4; p.CFrame = CFrame.new(pos); p.CastShadow = false
	p.Parent = fxFolder
	local l = Instance.new("PointLight"); l.Color = color; l.Range = size * 6; l.Brightness = 3; l.Parent = p
	TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * size, Transparency = 1 }):Play()
	TweenService:Create(l, TweenInfo.new(life), { Brightness = 0 }):Play()
	Debris:AddItem(p, life + 0.1)
end
local function tracer(from: Vector3, to: Vector3, color: Color3, speed: number, width: number, len: number, transp: number?)
	local dist = (to - from).Magnitude
	if dist < 0.5 then return end
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CastShadow = false
	p.Material = Enum.Material.Neon; p.Color = color; p.Transparency = transp or 0
	local l = math.min(len, dist)
	p.Size = Vector3.new(width, width, l)
	local dir = (to - from).Unit
	p.CFrame = CFrame.lookAt(from + dir * l / 2, to)
	p.Parent = fxFolder
	local t = dist / speed
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to - dir * l / 2, to + dir) }):Play()
	Debris:AddItem(p, t + 0.05)
end
local shakeT, shakeA = 0, 0
local shakeLen = 0.5
local function shake(pos: Vector3, strength: number, reach: number?, len: number?)
	local cam = workspace.CurrentCamera
	local d = (cam.CFrame.Position - pos).Magnitude
	local R = reach or 60
	if d < R then
		local a = strength * (1 - d / R)
		if a > shakeA * math.max(0, 1 - (os.clock() - shakeT) / shakeLen) then shakeT = os.clock(); shakeA = a; shakeLen = len or 0.5 end
	end
end
RunService.RenderStepped:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local t = os.clock() - shakeT
	if t < shakeLen and shakeA > 0 then
		local a = shakeA * (1 - t / shakeLen)
		hum.CameraOffset = Vector3.new((math.random() - 0.5) * a, (math.random() - 0.5) * a, 0)
	elseif hum.CameraOffset.Magnitude > 0 then
		hum.CameraOffset = Vector3.zero; shakeA = 0
	end
end)

-- crew voice: a shout in the tank's own language, only when the camera is right next to that tank
local lastVoice = setmetatable({}, { __mode = "k" })
local function crewVoice(model)
	if not (model and model.Parent) then return end
	local tid = model:GetAttribute("TankId")
	local t = tid and Cat.Tanks[tid]
	local clips = SP.VoiceFor(tid, t and t.Faction)
	if not clips or #clips == 0 then return end
	local ok, pivot = pcall(model.GetPivot, model)
	if not ok then return end
	local range = SP.VoiceRange or 28
	if (workspace.CurrentCamera.CFrame.Position - pivot.Position).Magnitude > range then return end
	local now = os.clock()
	if lastVoice[model] and now - lastVoice[model] < 3.5 then return end
	lastVoice[model] = now
	local a = anchorAt(pivot.Position + Vector3.new(0, 2, 0), 6)
	local s = Instance.new("Sound")
	s.SoundId = clips[math.random(1, #clips)]
	s:SetAttribute("SndCat", "Voices")
	s.Volume = 0.9; s.PlaybackSpeed = 0.96 + math.random() * 0.08
	s.RollOffMode = Enum.RollOffMode.Linear
	s.RollOffMinDistance = 6; s.RollOffMaxDistance = range
	s.Parent = a
	s:Play()
	-- some recordings are several lines long: keep just the first shout, faded out
	task.delay(2.4, function()
		if s.Parent then TweenService:Create(s, TweenInfo.new(0.4), { Volume = 0 }):Play() end
	end)
end

-- ---------------- what got hit: the surface decides the impact ----------------
-- soft ground throws up a plume of its own dirt / snow / sand; stone and brick spit chips and grey dust;
-- metal sparks; wood splinters; water splashes. Read straight from the world at the impact point.
local SOFT = { Grass = true, LeafyGrass = true, Ground = true, Mud = true, Sand = true, Snow = true, Glacier = true, Salt = true, Fabric = true }
local HARD = { Concrete = true, Brick = true, Cobblestone = true, Slate = true, Rock = true, Pavement = true, Asphalt = true, Basalt = true,
	Granite = true, Limestone = true, Marble = true, Sandstone = true, Plastic = true, SmoothPlastic = true, Pebble = true, CrackedLava = true }
local METAL = { Metal = true, DiamondPlate = true, CorrodedMetal = true, Foil = true }
local WOOD = { Wood = true, WoodPlanks = true }
local TERRAIN_COL = { Grass = Color3.fromRGB(96, 104, 60), Ground = Color3.fromRGB(120, 100, 76), Mud = Color3.fromRGB(86, 70, 54), Sand = Color3.fromRGB(196, 176, 130),
	Snow = Color3.fromRGB(236, 240, 244), Glacier = Color3.fromRGB(210, 226, 236), LeafyGrass = Color3.fromRGB(90, 100, 56) }
local hitRp = RaycastParams.new(); hitRp.FilterType = Enum.RaycastFilterType.Exclude
local function surfaceAt(pos: Vector3, normal: Vector3?)
	normal = (normal and normal.Magnitude > 0.1) and normal.Unit or Vector3.yAxis
	local ex = { fxFolder }
	if player.Character then table.insert(ex, player.Character) end
	hitRp.FilterDescendantsInstances = ex
	local h = workspace:Raycast(pos + normal * 0.6, -normal * 1.6, hitRp) or workspace:Raycast(pos + Vector3.new(0, 1, 0), Vector3.new(0, -3, 0), hitRp)
	if not h then return "Soft", Color3.fromRGB(130, 116, 96), Enum.Material.Ground end
	local mat = h.Material
	local col = h.Instance:IsA("Terrain") and (TERRAIN_COL[mat.Name] or Color3.fromRGB(120, 108, 90)) or h.Instance.Color
	if mat == Enum.Material.Water then return "Water", Color3.fromRGB(220, 230, 236), mat end
	if METAL[mat.Name] then return "Metal", col, mat end
	if WOOD[mat.Name] then return "Wood", col, mat end
	if SOFT[mat.Name] then return "Soft", col, mat end
	if HARD[mat.Name] then return "Hard", col, mat end
	return "Hard", col, mat
end
local IMPACT_SND = {
	Soft = { "rbxassetid://101987590284828", "rbxassetid://72423161893546", "rbxassetid://74179101862675" },
	-- (a round smacking into concrete / brick / stone; pinging off steel; thudding into timber)
	Hard = { "rbxassetid://131554175554758", "rbxassetid://85805517776968", "rbxassetid://78578946566141", "rbxassetid://91269662967532", "rbxassetid://9118598279" },
	Metal = { "rbxassetid://98609496290942", "rbxassetid://110295421669790", "rbxassetid://93157546246483", "rbxassetid://79474907970393" },
	Wood = { "rbxassetid://131036980739699", "rbxassetid://100725736694571", "rbxassetid://85069950880846", "rbxassetid://117023348352622", "rbxassetid://79898560742269" },
	Water = { "rbxassetid://1055287191" },
}
local WHIZ = { "rbxassetid://77736455292000", "rbxassetid://76818267001119", "rbxassetid://110990563863763", "rbxassetid://127145312993877",
	"rbxassetid://108893721768018", "rbxassetid://120992871261386", "rbxassetid://92387458125824", "rbxassetid://107896098783996",
	"rbxassetid://102419286509601", "rbxassetid://98869219249636" }
-- every nation's machine guns sound like their own: the German MG34 / MG42's ripping ~1,200 rounds a minute,
-- the Browning's slower, heavier chug, the Soviet DT / DShK, and the Japanese Type 97 / 92's slow "woodpecker"
local MG_SND = {
	Germany = { { "rbxassetid://204025351", 1.0 }, { "rbxassetid://85306897701063", 1.0 } },
	US = { { "rbxassetid://9116358356", 0.92 } },
	USSR = { { "rbxassetid://9116349147", 0.95 }, { "rbxassetid://9116352428", 0.97 } },
	Japan = { { "rbxassetid://9116336936", 0.78 } },
	-- (the Besa and the Bren: the closest recording is the Browning's)
	UK = { { "rbxassetid://9116358356", 1.0 } },
}
-- a shell going past close by: the supersonic crack and rush of it
local SHELL_CRACK = "rbxassetid://5689401424"
-- the sliders: every gun report and shell strike is Cannon fire; machine guns, rifles, bullet strikes and
-- whizzes are Bullets; the blasts are Explosions
do
	for _, id in SP.Sounds or {} do SND_CAT[id] = "Cannon" end
	for _, id in GUN_SND do SND_CAT[id] = "Cannon" end
	for _, k in { "Cannon", "Ricochet", "Clang", "Pen" } do SND_CAT[SND[k]] = "Cannon" end
	for _, k in { "MG", "Rifle" } do SND_CAT[SND[k]] = "Bullets" end
	SND_CAT[SND.Explosion] = "Explosions"; SND_CAT["rbxassetid://9120888261"] = "Explosions"
	for _, id in WHIZ do SND_CAT[id] = "Bullets" end
	for _, list in MG_SND do for _, e in list do SND_CAT[e[1]] = "Bullets" end end
	SND_CAT[SHELL_CRACK] = "Cannon"
	for _, list in IMPACT_SND do
		if typeof(list) == "table" then for _, id in list do SND_CAT[id] = "Bullets" end elseif typeof(list) == "string" then SND_CAT[list] = "Bullets" end
	end
end
local function pick(t) return t[math.random(1, #t)] end
-- chunks of the surface thrown out of a hit (real little parts, so they bounce)
local function chunks(pos: Vector3, normal: Vector3, n: number, col: Color3, mat: Enum.Material, speed: number, size: number)
	for _ = 1, n do
		local c = Instance.new("Part"); c.Size = Vector3.new(math.random() + 0.4, math.random() * 0.6 + 0.25, math.random() + 0.4) * size
		c.Color = col:Lerp(Color3.new(0, 0, 0), math.random() * 0.35); c.Material = mat; c.CanCollide = true; c.CanQuery = false; c.CanTouch = false
		c.CollisionGroup = "Debris"; c.CastShadow = false
		c.CFrame = CFrame.new(pos + normal * 0.3) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		c.Parent = fxFolder
		local spread = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 1.3
		c.AssemblyLinearVelocity = (normal + spread).Unit * speed * (0.5 + math.random() * 0.7)
		c.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 30
		Debris:AddItem(c, 2.5 + math.random())
	end
end
-- a plume of the surface's own dust thrown up along the normal and falling back
local function plume(pos: Vector3, normal: Vector3, n: number, size: number, col: Color3, speed: number, life: number)
	local a = anchorAt(pos, life + 1)
	a.CFrame = CFrame.lookAt(pos, pos + normal)
	local e = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(col, col:Lerp(Color3.fromRGB(140, 134, 124), 0.5)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35), NumberSequenceKeypoint.new(1, size * 1.5) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(life * 0.5, life), Speed = NumberRange.new(speed * 0.4, speed), SpreadAngle = Vector2.new(28, 28),
		EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -speed * 0.9, 0), Drag = 2.2,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), LightInfluence = 0.8,
	})
	e:Emit(n)
end
-- the fireball itself as fire particles bursting off the surface (not a glowing ball), with a short light
local function burst(pos: Vector3, normal: Vector3, size: number)
	local a = anchorAt(pos + normal * 0.2, 1.5)
	a.CFrame = CFrame.lookAt(a.Position, a.Position + normal)
	local e = emitter(a, {
		Texture = TEX_FIRE, LightEmission = 1, Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 110, 40)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.9), NumberSequenceKeypoint.new(1, size * 0.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.12, 0.28), Speed = NumberRange.new(size * 3, size * 7), SpreadAngle = Vector2.new(55, 55),
		EmissionDirection = Enum.NormalId.Front, Drag = 6, Rotation = NumberRange.new(0, 360),
	})
	e:Emit(math.floor(10 + size * 4))
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 160, 80); l.Range = size * 7; l.Brightness = 4; l.Parent = a
	TweenService:Create(l, TweenInfo.new(0.25), { Brightness = 0 }):Play()
end
local lastImpactSnd, lastWhiz = 0, 0
-- ---- the bigger pieces of a blast ----
-- the fireball: a hot white-yellow core that flashes out and is gone, then rolling orange flame that
-- climbs, darkens and turns into the smoke column
local function fireball(pos: Vector3, normal: Vector3, size: number)
	local a = anchorAt(pos + normal * size * 0.3, 4)
	a.CFrame = CFrame.lookAt(a.Position, a.Position + normal)
	local core = emitter(a, {
		Texture = TEX_FIRE, LightEmission = 1, Color = ColorSequence.new(Color3.fromRGB(255, 252, 230), Color3.fromRGB(255, 190, 90)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.8), NumberSequenceKeypoint.new(0.4, size * 1.5), NumberSequenceKeypoint.new(1, size * 0.6) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.12, 0.22), Speed = NumberRange.new(size * 2, size * 5), SpreadAngle = Vector2.new(180, 180),
		Drag = 8, Rotation = NumberRange.new(0, 360), ZOffset = 1,
	})
	core:Emit(math.floor(8 + size * 3))
	local roll = emitter(a, {
		Texture = TEX_FIRE, LightEmission = 0.6,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 200, 110)), ColorSequenceKeypoint.new(0.35, Color3.fromRGB(240, 110, 40)), ColorSequenceKeypoint.new(1, Color3.fromRGB(70, 50, 40)) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.6), NumberSequenceKeypoint.new(0.5, size * 1.4), NumberSequenceKeypoint.new(1, size * 1.9) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.45, 0.9), Speed = NumberRange.new(size * 1.5, size * 3.5), SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, size * 3, 0), Drag = 4,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-90, 90),
	})
	roll:Emit(math.floor(10 + size * 5))
	-- the light: a hard flash, then the glow of the fire dying
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 170, 90); l.Range = math.min(60, size * 10); l.Brightness = 9; l.Shadows = size >= 3; l.Parent = a
	TweenService:Create(l, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
end
-- the blast wave raising a ring of dust that races out along the ground
local function dustRing(pos: Vector3, normal: Vector3, size: number, col: Color3)
	if normal.Y < 0.6 then return end
	local a = anchorAt(pos + Vector3.new(0, 0.3, 0), 4)
	local e = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(col:Lerp(Color3.fromRGB(170, 160, 146), 0.45)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size * 1.3) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.6), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.8, 1.6), Speed = NumberRange.new(size * 7, size * 11), SpreadAngle = Vector2.new(0, 180),
		EmissionDirection = Enum.NormalId.Right, Drag = 5, Acceleration = Vector3.new(0, 1, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightInfluence = 0.8,
	})
	-- (spun round the vertical so the ring goes out every way)
	for k = 0, 3 do a.CFrame = CFrame.new(a.Position) * CFrame.Angles(0, k * math.pi / 4, 0); e:Emit(math.floor(4 + size * 2)) end
end
-- burning fragments flung out on smoking arcs
local function embers(pos: Vector3, normal: Vector3, n: number, speed: number)
	for _ = 1, n do
		local p = Instance.new("Part"); p.Size = Vector3.one * (0.12 + math.random() * 0.12); p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(255, 150 + math.random(0, 60), 60); p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.CFrame = CFrame.new(pos + normal * 0.4); p.Parent = fxFolder
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.06, 0); a0.Parent = p
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.06, 0); a1.Parent = p
		local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.45; tr.FaceCamera = true
		tr.Color = ColorSequence.new(Color3.fromRGB(255, 190, 110), Color3.fromRGB(90, 84, 78)); tr.LightEmission = 0.5
		tr.Transparency = NumberSequence.new(0.1, 1); tr.WidthScale = NumberSequence.new(1, 3); tr.Parent = p
		local dir = (normal * 1.2 + Vector3.new(math.random() - 0.5, math.random() * 0.6, math.random() - 0.5) * 1.6).Unit
		p.AssemblyLinearVelocity = dir * speed * (0.5 + math.random() * 0.6)
		Debris:AddItem(p, 1.1 + math.random() * 0.6)
	end
end
-- a big blast leaves a column of dark smoke climbing and leaning with the wind, and fire licking at the crater
local function aftermath(pos: Vector3, size: number)
	local life = 6 + size * 1.5
	local a = anchorAt(pos + Vector3.new(0, 0.4, 0), life + 7)
	local col = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(44, 40, 38), Color3.fromRGB(110, 106, 102)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.7), NumberSequenceKeypoint.new(1, size * 3) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.7, 0.7), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(4, 6.5), Speed = NumberRange.new(2.5, 5), SpreadAngle = Vector2.new(12, 12),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(1.4, 1.2, 0.6), Drag = 0.6,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-20, 20), LightInfluence = 0.9, Rate = 6 + size,
	})
	col.Enabled = true
	local fire = emitter(a, {
		Texture = TEX_FIRE, LightEmission = 0.8, Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(230, 90, 30)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.35), NumberSequenceKeypoint.new(1, 0) }),
		Transparency = NumberSequence.new(0.15, 1), Lifetime = NumberRange.new(0.4, 0.8), Speed = NumberRange.new(1.5, 3),
		SpreadAngle = Vector2.new(25, 25), EmissionDirection = Enum.NormalId.Top, Rate = 18,
	})
	fire.Enabled = true
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 140, 60); l.Range = size * 4; l.Brightness = 1.6; l.Parent = a
	task.delay(life * 0.45, function() fire.Enabled = false; TweenService:Create(l, TweenInfo.new(1), { Brightness = 0 }):Play() end)
	task.delay(life, function() col.Enabled = false end)
end

-- the blast wave: a pale expanding shell of compressed air (seen for a split second) and a ring racing out
-- along the ground
local function shockwave(pos: Vector3, normal: Vector3, size: number)
	local b = Instance.new("Part"); b.Shape = Enum.PartType.Ball; b.Anchored = true; b.CanCollide = false; b.CanQuery = false; b.CanTouch = false
	b.CastShadow = false; b.Material = Enum.Material.ForceField; b.Color = Color3.fromRGB(255, 236, 210); b.Transparency = 0.1
	b.Size = Vector3.one * size; b.CFrame = CFrame.new(pos); b.Parent = fxFolder
	TweenService:Create(b, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.one * size * 9, Transparency = 1 }):Play()
	Debris:AddItem(b, 0.4)
	if normal.Y > 0.6 then
		local r = Instance.new("Part"); r.Shape = Enum.PartType.Cylinder; r.Anchored = true; r.CanCollide = false; r.CanQuery = false; r.CanTouch = false
		r.CastShadow = false; r.Material = Enum.Material.SmoothPlastic; r.Color = Color3.fromRGB(190, 176, 156); r.Transparency = 0.45
		r.Size = Vector3.new(0.3, size, size); r.CFrame = CFrame.new(pos + Vector3.new(0, 0.25, 0)) * CFrame.Angles(0, 0, math.rad(90)); r.Parent = fxFolder
		TweenService:Create(r, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.05, size * 11, size * 11), Transparency = 1 }):Play()
		Debris:AddItem(r, 0.6)
	end
end
-- earth thrown up: a dark geyser of soil and the clods that fly out of it trailing dust
-- earth blown out of the ground: a spray of soil grains and clods arcing out in every direction and pattering
-- back down round the crater, a rain of fine dirt falling out of the column, and dust settling over the spot
local function dirtSpray(pos: Vector3, normal: Vector3, size: number, col: Color3, snow: boolean)
	local soil = snow and col:Lerp(Color3.fromRGB(96, 82, 66), 0.3) or col:Lerp(Color3.fromRGB(52, 41, 30), 0.6)
	local dark = soil:Lerp(Color3.new(0, 0, 0), 0.35)
	local g = 55
	local a = anchorAt(pos + normal * 0.25, 6)
	a.CFrame = CFrame.lookAt(a.Position, a.Position + normal)
	-- grains: many small dark specks thrown out on ballistic arcs
	local grains = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(dark, soil), LightInfluence = 1, LightEmission = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12 + size * 0.03), NumberSequenceKeypoint.new(1, 0.2 + size * 0.05) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.85, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.9, 1.4 + size * 0.12), Speed = NumberRange.new(10 + size * 3, 18 + size * 6), SpreadAngle = Vector2.new(55, 55),
		EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -g, 0), Drag = 0.15,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-200, 200),
	})
	grains:Emit(math.floor(30 + size * 16))
	-- clumps: fewer, bigger, slower
	local clumps = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(soil:Lerp(dark, 0.4)), LightInfluence = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35 + size * 0.07), NumberSequenceKeypoint.new(1, 0.5 + size * 0.1) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.8, 0.15), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.0, 1.6 + size * 0.1), Speed = NumberRange.new(8 + size * 2, 13 + size * 4), SpreadAngle = Vector2.new(35, 35),
		EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -g, 0), Drag = 0.25,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120),
	})
	clumps:Emit(math.floor(8 + size * 4))
	-- the fall-out: fine dirt raining back down out of the column for a moment after
	if size >= 1.5 then
		local top = pos + Vector3.new(0, size * 2.6, 0)
		local b = anchorAt(top, 6)
		b.CFrame = CFrame.lookAt(top, top - Vector3.yAxis)
		local rain = emitter(b, {
			Texture = TEX_SMOKE, Color = ColorSequence.new(soil), LightInfluence = 1,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1 + size * 0.02), NumberSequenceKeypoint.new(1, 0.16 + size * 0.03) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.6) }),
			Lifetime = NumberRange.new(0.8, 1.3), Speed = NumberRange.new(2, 6), SpreadAngle = Vector2.new(70, 70),
			EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -30, 0), Rate = 0,
		})
		task.delay(0.35, function()
			rain.Rate = 30 + size * 22; rain.Enabled = true
			task.delay(1.1, function() rain.Enabled = false end)
		end)
		rain.Shape = Enum.ParticleEmitterShape.Disc
		rain.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		b.Size = Vector3.new(size * 2.2, 0.1, size * 2.2)
	end
	-- the dust that hangs low over the spot afterwards, settling
	local d = anchorAt(pos + Vector3.new(0, 0.4, 0), 9)
	local settle = emitter(d, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(soil:Lerp(Color3.fromRGB(150, 138, 120), 0.5)), LightInfluence = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.8), NumberSequenceKeypoint.new(1, size * 2.0) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(0.5, 0.86), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(2.5, 4.5), Speed = NumberRange.new(1, 3), SpreadAngle = Vector2.new(80, 80),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, -0.3, 0), Drag = 0.8,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-10, 10),
	})
	task.delay(0.6, function() settle:Emit(math.floor(2 + size * 0.6)) end)
end
local function geyser(pos: Vector3, normal: Vector3, size: number, col: Color3, snow: boolean)
	local soil = snow and col:Lerp(Color3.fromRGB(90, 76, 60), 0.35) or col:Lerp(Color3.fromRGB(58, 46, 34), 0.55)
	local a = anchorAt(pos + normal * 0.3, 5)
	a.CFrame = CFrame.lookAt(a.Position, a.Position + normal)
	-- the column: tall, narrow, dark, falls back
	local e = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(soil, soil:Lerp(Color3.fromRGB(150, 140, 125), 0.5)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.5), NumberSequenceKeypoint.new(0.4, size * 1.0), NumberSequenceKeypoint.new(1, size * 1.8) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.0), NumberSequenceKeypoint.new(0.5, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.2, 2.4), Speed = NumberRange.new(size * 5, size * 10), SpreadAngle = Vector2.new(14, 14),
		EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -size * 4.5, 0), Drag = 1.6,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-50, 50), LightInfluence = 1,
	})
	e:Emit(math.floor(10 + size * 5))
	-- the spikes: fast streaks of soil fanning out (the classic shell-burst "crown")
	local spikes = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(soil), LightInfluence = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.25), NumberSequenceKeypoint.new(1, size * 0.7) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.5, 1.1), Speed = NumberRange.new(size * 9, size * 16), SpreadAngle = Vector2.new(40, 40),
		EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -size * 10, 0), Drag = 0.8,
	})
	spikes:Emit(math.floor(12 + size * 4))
	-- clods with dust trails
	for _ = 1, math.floor(3 + size * 1.6) do
		local p = Instance.new("Part"); p.Size = Vector3.one * (0.25 + math.random() * 0.25) * math.clamp(size / 3, 0.7, 2)
		p.Material = Enum.Material.Ground; p.Color = soil:Lerp(Color3.new(0, 0, 0), math.random() * 0.3)
		p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.CFrame = CFrame.new(pos + normal * 0.4); p.Parent = fxFolder
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.1, 0); a0.Parent = p
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.1, 0); a1.Parent = p
		local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Lifetime = 0.7; tr.FaceCamera = true
		tr.Color = ColorSequence.new(soil:Lerp(Color3.fromRGB(150, 140, 125), 0.4)); tr.LightInfluence = 1
		tr.Transparency = NumberSequence.new(0.35, 1); tr.WidthScale = NumberSequence.new(1.5, 5); tr.Parent = p
		local d = (normal * 1.6 + Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 1.8).Unit
		p.AssemblyLinearVelocity = d * (size * 5 + 12) * (0.5 + math.random() * 0.7)
		Debris:AddItem(p, 1.6 + math.random())
	end
end
-- a very big one (bombs): the smoke rolls up into a dark mushroom over the burst and hangs there, and a
-- low haze of dust spreads round the crater
local function bigCloud(pos: Vector3, size: number, col: Color3)
	local life = 10 + size
	local a = anchorAt(pos + Vector3.new(0, 1, 0), life + 12)
	local stem = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(52, 47, 43), Color3.fromRGB(120, 114, 106)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.8), NumberSequenceKeypoint.new(1, size * 2.4) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(3, 5), Speed = NumberRange.new(size * 2.2, size * 3.4), SpreadAngle = Vector2.new(9, 9),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0.8, -size * 0.35, 0.3), Drag = 0.9,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25), LightInfluence = 1,
	})
	stem:Emit(math.floor(14 + size * 2))
	-- the cap: a puff high up that billows out sideways
	task.delay(0.35, function()
		local cap = anchorAt(pos + Vector3.new(0, size * 4.5, 0), life + 8)
		local c = emitter(cap, {
			Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(64, 58, 54), Color3.fromRGB(140, 134, 126)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 1.6), NumberSequenceKeypoint.new(1, size * 4) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.75, 0.6), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(size * 0.6, size * 1.4), SpreadAngle = Vector2.new(180, 25),
			Acceleration = Vector3.new(0.9, 0.3, 0.4), Drag = 0.5, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12), LightInfluence = 1,
		})
		c:Emit(math.floor(10 + size * 1.5))
	end)
	-- the dust haze hugging the ground
	local h = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(col:Lerp(Color3.fromRGB(170, 160, 146), 0.5)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 1.2), NumberSequenceKeypoint.new(1, size * 3.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(6, 10), Speed = NumberRange.new(size * 0.8, size * 1.8), SpreadAngle = Vector2.new(0, 180),
		EmissionDirection = Enum.NormalId.Right, Acceleration = Vector3.new(0.5, 0.15, 0.2), Drag = 1.2,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8), LightInfluence = 1,
	})
	for k = 0, 5 do a.CFrame = CFrame.new(a.Position) * CFrame.Angles(0, k * math.pi / 3, 0); h:Emit(3) end
end

-- the muzzle blast of a tank gun (k: the gun's size, ~0.6 for a 20 mm up to ~2 for a big howitzer):
--   the jet: a fast cone of grey-white propellant smoke punched out along the bore, braking hard in the air so
--     it balloons into a cloud a few lengths in front of the gun
--   the ring: the gas spilling sideways round the muzzle (a muzzle brake throws it out in a flat star)
--   the cloud: what's left hangs there, spreading and drifting up, and slowly thins over several seconds
local MUZZLE_SMOKE = Color3.fromRGB(196, 192, 184)
-- guns with a muzzle brake. "Double": the big two-baffle brakes (Tiger, Panther, Pz IV G/H/J, IS-2...) throw
-- most of the gas out sideways and a little back in two flat jets; "Single": the ball-shaped / one-baffle
-- brakes (Pz IV F2, StuG F, the US 76 and 90 mm) split it about evenly between the sides and the front
local BRAKE = {
	KwK40_43 = "Single", StuK40_43 = "Single",                                  -- Pz IV F2, StuG III F
	KwK40_48 = "Double", StuK40_48 = "Double",                                  -- Pz IV G/H/J, StuG III G
	KwK42 = "Double",                                                           -- Panther
	KwK36_88 = "Double", KwK43 = "Double", PaK43 = "Double",                    -- Tiger, Tiger II, Jagdpanther / Nashorn
	Pak40 = "Double", StuH42_105 = "Double", LeFH18 = "Single",                 -- Marders, StuH 42, Wespe
	D25T = "Double", ML20S = "Double",                                          -- IS-2, ISU-152
	ZiS3_76 = "Single", ZiS3Sh = "Single",                                      -- ZiS-3, SU-76M
	M1_76 = "Single", M3_90 = "Single", T15E1 = "Single",                       -- Easy Eight / Hellcat / Jumbo 76, Pershing / M36
}
local function gunIdOf(model)
	if not model then return nil end
	local id = gunIdByName[model:GetAttribute("GunName") or ""]
	if id then return id end
	local t = Cat.Tanks[model:GetAttribute("TankId") or ""]
	return t and t.Gun
end
-- the brake's side jets: two flat, fast plumes square to the bore (swept back a little), each with a puff of
-- flame at the vents; they kick up the ground under them when the gun is low
local function brakeJets(a, muzzle: Vector3, dir: Vector3, k: number, kind: string)
	local double = kind == "Double"
	local side = dir:Cross(Vector3.yAxis)
	side = side.Magnitude > 0.01 and side.Unit or Vector3.xAxis
	local back = double and 0.32 or 0.12             -- how far the jets sweep back toward the gun
	for _, sgn in { 1, -1 } do
		local out = (side * sgn - dir * back).Unit
		local v = anchorAt(muzzle - dir * 0.15 + side * sgn * 0.3 * k, 8)
		v.CFrame = CFrame.lookAt(v.Position, v.Position + out)
		local jet = emitter(v, {
			Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(228, 222, 210), MUZZLE_SMOKE),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * k), NumberSequenceKeypoint.new(0.25, 2.2 * k), NumberSequenceKeypoint.new(1, 4.2 * k) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.3), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(1.4, 2.6), Speed = NumberRange.new(6 * k, (double and 55 or 38) * k),
			-- flat: wide along the bore, thin up and down (the baffle slot)
			SpreadAngle = Vector2.new(double and 6 or 14, double and 22 or 30),
			EmissionDirection = Enum.NormalId.Front, Drag = 3.8, Acceleration = Vector3.new(0, 1.4, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), LightInfluence = 0.85,
		})
		jet:Emit(math.floor((double and 12 or 7) + (double and 7 or 4) * k))
		-- the flame: the burning propellant gas blasting out of the baffles in a wide, flat wing of fire,
		-- white-yellow at the vent, orange at the tips, gone in a fifth of a second
		local reach = double and 1 or 0.65
		local fire = emitter(v, {
			Texture = TEX_FIRE,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 176, 64)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 110, 30)) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2 * k), NumberSequenceKeypoint.new(0.4, 3.0 * k * reach), NumberSequenceKeypoint.new(1, 2.2 * k * reach) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.2), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.12, 0.24), Speed = NumberRange.new(18 * k * reach, 60 * k * reach),
			SpreadAngle = Vector2.new(double and 8 or 16, double and 26 or 34),
			EmissionDirection = Enum.NormalId.Front, Drag = 7, LightEmission = 0.7, LightInfluence = 0,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-180, 180), ZOffset = 1,
		})
		fire:Emit(math.floor((double and 16 or 10) + 6 * k))
		-- the hot white core right at the vent
		local core = emitter(v, {
			Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 170, 70)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1 * k), NumberSequenceKeypoint.new(1, 0.5 * k) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.05, 0.1), Speed = NumberRange.new(4 * k, 10 * k), SpreadAngle = Vector2.new(10, 20),
			EmissionDirection = Enum.NormalId.Front, LightEmission = 0.5, LightInfluence = 0, ZOffset = 1.5,
		})
		core:Emit(math.floor(4 + 2 * k))
		flash(v.Position + out * 1.2 * k * reach, 2.2 * k * reach, Color3.fromRGB(255, 180, 90), 0.12)
	end
	-- the blast off the brake hits the ground right under the muzzle hard: a sideways sheet of dust
	local g = workspace:Raycast(muzzle, Vector3.new(0, -6, 0))
	if g then
		for _, sgn in { 1, -1 } do
			local d = anchorAt(g.Position + Vector3.new(0, 0.3, 0), 6)
			d.CFrame = CFrame.lookAt(d.Position, d.Position + side * sgn - dir * back)
			local dust = emitter(d, {
				Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(176, 164, 142)), LightInfluence = 1,
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * k), NumberSequenceKeypoint.new(1, 3 * k) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(8 * k, 18 * k), SpreadAngle = Vector2.new(30, 8),
				EmissionDirection = Enum.NormalId.Front, Drag = 3, Acceleration = Vector3.new(0, 0.8, 0),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
			})
			dust:Emit(math.floor(4 + 3 * k))
		end
	end
end
local function muzzleBlast(muzzle: Vector3, dir: Vector3, k: number, brake: string?)
	local a = anchorAt(muzzle + dir * 0.4, 9)
	a.CFrame = CFrame.lookAt(a.Position, a.Position + dir)
	local jet = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(226, 220, 208), MUZZLE_SMOKE),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * k), NumberSequenceKeypoint.new(0.2, 2.8 * k), NumberSequenceKeypoint.new(1, 5 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.4, 0.3), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.8, 3.2), Speed = NumberRange.new(5 * k, 70 * k), SpreadAngle = Vector2.new(7, 7),
		EmissionDirection = Enum.NormalId.Front, Drag = 3.6, Acceleration = Vector3.new(0, 1.2, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60), LightInfluence = 0.85,
	})
	-- (a brake strips most of the gas off sideways before it leaves the bore: much less goes forward)
	jet:Emit(math.floor((16 + 10 * k) * (brake == "Double" and 0.35 or brake == "Single" and 0.6 or 1)))
	-- the hot core right at the muzzle: brief, bright-edged
	local fwd = brake == "Double" and 0.5 or brake == "Single" and 0.75 or 1
	local core = emitter(a, {
		Texture = TEX_FIRE,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 176, 64)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 110, 30)) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4 * k), NumberSequenceKeypoint.new(0.4, 3.2 * k * fwd), NumberSequenceKeypoint.new(1, 2.4 * k * fwd) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.12, 0.24), Speed = NumberRange.new(10 * k * fwd, 45 * k * fwd), SpreadAngle = Vector2.new(14, 14),
		EmissionDirection = Enum.NormalId.Front, Drag = 7, LightEmission = 0.7, LightInfluence = 0,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-180, 180), ZOffset = 1,
	})
	core:Emit(math.floor((10 + 6 * k) * fwd))
	-- the side ring: puffs thrown out round the muzzle, square to the bore
	local ring = emitter(a, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(MUZZLE_SMOKE),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * k), NumberSequenceKeypoint.new(1, 2.8 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.0, 1.8), Speed = NumberRange.new(14 * k, 26 * k), SpreadAngle = Vector2.new(0, 180),
		EmissionDirection = Enum.NormalId.Top, Drag = 6, Acceleration = Vector3.new(0, 1, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightInfluence = 0.85,
	})
	if brake then
		brakeJets(a, muzzle, dir, k, brake)
	else
		-- (Top with a 180° spread in one axis = a flat fan; turn the anchor round the bore for a full ring)
		for r = 0, 3 do
			a.CFrame = CFrame.lookAt(a.Position, a.Position + dir) * CFrame.Angles(0, 0, r * math.pi / 4)
			ring:Emit(math.floor(2 + k))
		end
		a.CFrame = CFrame.lookAt(a.Position, a.Position + dir)
	end
	-- the cloud left hanging in front of the gun
	local hang = anchorAt(muzzle + dir * (7 + 6 * k), 12)
	local cloud = emitter(hang, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(MUZZLE_SMOKE, Color3.fromRGB(176, 172, 166)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3 * k), NumberSequenceKeypoint.new(1, 7 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.5), NumberSequenceKeypoint.new(0.6, 0.72), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.5, 1.6), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0.4, 0.7, 0.2), Drag = 0.6,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12), LightInfluence = 0.9,
	})
	cloud:Emit(math.floor(4 + 3 * k))
end
local H = {}
function H.Cannon(model, muzzle: Vector3, dir: Vector3, which)
	crewVoice(model)
	dir = (dir and dir.Magnitude > 0.01) and dir.Unit or Vector3.new(0, 0, -1)
	local sid, pitch, vol, cut, prof = gunReport(model)
	-- the size of the blast from the gun's calibre (a 20 mm a small puff, a 75 a good cloud, a 152 a huge one)
	local cal = model and model:GetAttribute("GunCal")
	if not cal and model then
		local t = Cat.Tanks[model:GetAttribute("TankId") or ""]
		local g = t and Cat.Guns[t.Gun]
		cal = g and (g.Cal or g.Caliber)
	end
	local k = math.clamp(((tonumber(cal) or 75) / 75) ^ 0.7, 0.55, 2.0)
	if prof and prof.Rocket then k = 0.7 end
	flash(muzzle + dir * 0.6, 2.2 * k, Color3.fromRGB(255, 190, 90), 0.18)
	muzzleBlast(muzzle, dir, k, BRAKE[gunIdOf(model) or ""])
	-- blast kicks dust off the ground under the muzzle
	local g = workspace:Raycast(muzzle, Vector3.new(0, -8, 0))
	if g then smoke(g.Position, math.floor(8 + 4 * k), 1.0 * k, Color3.fromRGB(170, 160, 140), dir * 3 + Vector3.new(0, 0.5, 0), 1.8) end
	-- big guns carry further: a howitzer is heard right across the map, a 37 mm only nearby
	local reach = math.clamp(250 + vol * 160, 300, 640)
	sound(sid, muzzle, vol, pitch * (0.97 + math.random() * 0.06), cut, reach)
	-- far away you mostly hear the rolling echo (not for each rocket of a salvo)
	local camPos = workspace.CurrentCamera.CFrame.Position
	if not prof.Rocket and (camPos - muzzle).Magnitude > 160 then sound(GUN_SND.G37Far, muzzle, vol * 0.6, pitch * 0.85, nil, reach) end
	-- (the turret's second gun - the Maus's 75, the Nb.Fz.'s 37 - kicks only its own barrel back)
	if model and model.Parent then model:SetAttribute(which == 2 and "Recoil2T" or "RecoilT", os.clock()) end
	-- the bore keeps smoking for a few seconds after the shot, and a slow cloud hangs in front of the gun
	local barrel = model and model:FindFirstChild("Turret") and model.Turret:FindFirstChild("Gun") and model.Turret.Gun:FindFirstChild("Barrel")
	if barrel then
		local att = Instance.new("Attachment")
		att.WorldCFrame = CFrame.lookAt(muzzle, muzzle + dir)
		att.Parent = barrel
		local e = emitter(att, {
			Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(175, 170, 160)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 0.9) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(1.2, 2), Speed = NumberRange.new(0.3, 0.8), SpreadAngle = Vector2.new(20, 20),
			Acceleration = Vector3.new(0, 1.4, 0), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
			EmissionDirection = Enum.NormalId.Front, Rate = 9, LightInfluence = 0.6,
		})
		e.Enabled = true
		task.delay(2.2, function() e.Rate = 4 end)
		task.delay(4, function() e.Enabled = false end)
		Debris:AddItem(att, 6.5)
	end
	shake(muzzle, 0.6)
end
-- tracer colours are the firing nation's (Tracers module, sent by the server): German green, American red,
-- Soviet yellow (12.7 mm red, 14.5 mm green). A faint wider glow rides around the hot core so the colour reads.
local function nationTracer(from, to, col, speed, width, len, transp)
	tracer(from, to, col:Lerp(Color3.new(1, 1, 1), 0.35), speed, width, len, transp)
	tracer(from, to, col, speed, width * 2.4, len * 0.9, math.max(transp or 0, 0.55))
end
-- a tank shell in flight: the round itself at its calibre (a little larger than life so the eye can follow it -
-- a 75 mm round is a finger-length dart at this scale), steel body, copper driving band, ballistic nose, and the
-- tracer burning in its base, drawing a short glowing streak behind it in the nation's tracer colour
local liveShells = {}
local SHELL_SPEED = 420
local function shellFlight(from: Vector3, to: Vector3, col: Color3, cal: number?)
	local dist = (to - from).Magnitude
	if dist < 0.5 then return end
	local dir = (to - from).Unit
	local d = math.clamp((cal or 75) / 1000 * 1.44 * 1.8, 0.08, 0.46)   -- (studs: 1.44 to the metre, 1.8x for visibility)
	local L = d * 4.3
	local m = Instance.new("Model"); m.Name = "ShellInFlight"
	local function P(name, size, col3, mat, shape)
		local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.CastShadow = false; p.Size = size; p.Color = col3; p.Material = mat
		if shape then p.Shape = shape end
		p.Parent = m
		return p
	end
	-- (all laid along +X, the cylinder's axis; the model is turned to point down the line of flight)
	local body = P("Body", Vector3.new(L * 0.62, d, d), Color3.fromRGB(78, 80, 78), Enum.Material.Metal, Enum.PartType.Cylinder)
	local band = P("Band", Vector3.new(L * 0.06, d * 1.04, d * 1.04), Color3.fromRGB(176, 104, 62), Enum.Material.Metal, Enum.PartType.Cylinder)
	local nose = P("Nose", Vector3.new(L * 0.5, d, d), Color3.fromRGB(96, 98, 94), Enum.Material.Metal)
	local nm = Instance.new("SpecialMesh"); nm.MeshType = Enum.MeshType.Sphere; nm.Parent = nose
	local glow = P("Tracer", Vector3.new(d * 0.8, d * 0.8, d * 0.8), col, Enum.Material.Neon, Enum.PartType.Ball)
	local light = Instance.new("PointLight"); light.Color = col; light.Range = 5; light.Brightness = 1.6; light.Shadows = false; light.Parent = glow
	-- the glowing streak: a trail from the tracer pellet
	local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, d * 0.35, 0); a0.Parent = glow
	local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -d * 0.35, 0); a1.Parent = glow
	local tr = Instance.new("Trail"); tr.Attachment0 = a0; tr.Attachment1 = a1
	tr.Color = ColorSequence.new(col:Lerp(Color3.new(1, 1, 1), 0.45), col); tr.LightEmission = 1; tr.LightInfluence = 0
	tr.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	tr.Lifetime = 0.07; tr.FaceCamera = true; tr.MinLength = 0.05
	tr.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.3) })
	tr.Parent = glow
	m.Parent = fxFolder
	local rel = {
		{ body, CFrame.new(-L * 0.06, 0, 0) },
		{ band, CFrame.new(L * 0.1, 0, 0) },
		{ nose, CFrame.new(L * 0.25 + L * 0.0, 0, 0) },
		{ glow, CFrame.new(-L * 0.38 - d * 0.2, 0, 0) },
	}
	-- the X axis down the line of flight
	local rot = CFrame.fromMatrix(Vector3.zero, dir, (math.abs(dir.Y) < 0.95 and Vector3.yAxis or Vector3.xAxis):Cross(dir).Unit:Cross(dir) * -1)
	table.insert(liveShells, { M = m, Rel = rel, From = from, Dir = dir, Dist = dist, T = 0, Rot = rot, Trail = tr })
end
RunService.RenderStepped:Connect(function(dt)
	if #liveShells == 0 then return end
	local parts, cfs = {}, {}
	for k = #liveShells, 1, -1 do
		local sh = liveShells[k]
		sh.T += dt
		local s0 = sh.T * SHELL_SPEED
		if s0 >= sh.Dist then
			-- (arrived: the round is gone; the streak fades out behind it)
			if not sh.Done then
				sh.Done = true
				for _, e in sh.Rel do if e[1] ~= sh.Rel[4][1] then e[1]:Destroy() end end
				sh.Rel[4][1].Transparency = 1
				local l = sh.Rel[4][1]:FindFirstChildOfClass("PointLight"); if l then l.Enabled = false end
				Debris:AddItem(sh.M, 0.15)
			end
			table.remove(liveShells, k)
		else
			local c = CFrame.new(sh.From + sh.Dir * s0) * sh.Rot
			for _, e in sh.Rel do table.insert(parts, e[1]); table.insert(cfs, c * e[2]) end
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)
function H.Tracer(from: Vector3, to: Vector3, kind, col: Color3?, cal: number?)
	if kind == "Shell" then
		shellFlight(from, to, col or Color3.fromRGB(255, 120, 60), cal)
		-- a shell passing close: the crack and rush of it, bigger and lower for a bigger gun
		local cam = workspace.CurrentCamera.CFrame.Position
		local d = to - from
		if d:Dot(d) > 1 then
			local s = math.clamp((cam - from):Dot(d) / d:Dot(d), 0, 1)
			local near = from + d * s
			local dist = (cam - near).Magnitude
			if dist < 22 and s > 0.08 and s < 0.95 then
				local big = math.clamp((tonumber(cal) or 75) / 75, 0.5, 2)
				task.delay((near - from).Magnitude / 700, function()
					sound(SHELL_CRACK, near, 1.1 * (1 - dist / 26) * math.min(big, 1.4), 0.62 / math.sqrt(big), nil, 60)
				end)
			end
		end
		return
	end
	if col then nationTracer(from, to, col, 420, 0.2, 3.0) else tracer(from, to, Color3.fromRGB(255, 220, 150), 420, 0.22, 3.0) end
end
local lastMG = {}
-- a machine gun's muzzle flash: a white-hot star at the muzzle, a forward tongue of flame, the four side
-- petals a flash hider throws out, a flicker of light and a wisp of smoke. One pooled rig of emitters,
-- re-aimed and burst for every round, so a long burst costs nothing.
local MGF
local function mgRig()
	if MGF and MGF.Part.Parent then return MGF end
	local p = Instance.new("Part"); p.Name = "MGFlash"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.one * 0.1; p.Parent = fxFolder
	local a = Instance.new("Attachment"); a.Parent = p
	local function E(props) local e = Instance.new("ParticleEmitter"); e.Enabled = false; for k, v in props do e[k] = v end; e.Parent = a; return e end
	MGF = { Part = p, At = a,
		Star = E({ Texture = TEX_SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 226, 150), Color3.fromRGB(255, 150, 60)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.34), NumberSequenceKeypoint.new(1, 0.1) }),
			Lifetime = NumberRange.new(0.035, 0.05), Speed = NumberRange.new(0), LightEmission = 1, LightInfluence = 0,
			Rotation = NumberRange.new(0, 360), ZOffset = 0.3, Brightness = 1 }),
		Core = E({ Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 236, 180), Color3.fromRGB(255, 170, 70)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.04) }),
			Lifetime = NumberRange.new(0.03, 0.045), Speed = NumberRange.new(0), LightEmission = 0.8, LightInfluence = 0, Brightness = 1.2,
			Rotation = NumberRange.new(0, 360) }),
		Tongue = E({ Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 120, 40)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.17), NumberSequenceKeypoint.new(0.4, 0.12), NumberSequenceKeypoint.new(1, 0.02) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 0.6) }),
			Lifetime = NumberRange.new(0.04, 0.06), Speed = NumberRange.new(9, 13), SpreadAngle = Vector2.new(4, 4),
			EmissionDirection = Enum.NormalId.Front, LightEmission = 1, LightInfluence = 0, Brightness = 1, Drag = 8, Rotation = NumberRange.new(0, 360) }),
		Petal = E({ Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 228, 160), Color3.fromRGB(255, 140, 50)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.02) }),
			Lifetime = NumberRange.new(0.03, 0.045), Speed = NumberRange.new(8, 12), SpreadAngle = Vector2.new(80, 80),
			EmissionDirection = Enum.NormalId.Front, LightEmission = 1, LightInfluence = 0, Brightness = 0.9, Drag = 10 }),
		Wisp = E({ Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(196, 192, 184)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 0.7) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(1, 2.5), SpreadAngle = Vector2.new(25, 25),
			EmissionDirection = Enum.NormalId.Front, Drag = 3, Acceleration = Vector3.new(0, 1, 0), LightInfluence = 0.8,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-60, 60) }),
		Light = (function() local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 190, 110); l.Range = 7; l.Brightness = 0; l.Parent = a; return l end)(),
		Clock = 0,
	}
	return MGF
end
local function mgFlash(pos: Vector3, dir: Vector3)
	if (workspace.CurrentCamera.CFrame.Position - pos).Magnitude > 450 then return end
	local R = mgRig()
	-- (emitted particles keep their own position and velocity, so one rig serves every gun, even in the same frame)
	R.At.WorldCFrame = CFrame.lookAt(pos, pos + dir)
	R.Star:Emit(1); R.Core:Emit(2); R.Tongue:Emit(3); R.Petal:Emit(4)
	if math.random() < 0.5 then R.Wisp:Emit(1) end
	R.Light.Brightness = 1.6
	local c = os.clock(); R.Clock = c
	task.delay(0.045, function() if R.Clock == c then R.Light.Brightness = 0 end end)
end
-- whose machine gun: the tracer colour says it outright for the Germans (green) and the Soviets (yellow);
-- red is American or Japanese (or a Soviet 12.7) - then it's whichever side fired: one of your own tanks, or theirs
local ZoneMapC = require(game.ReplicatedStorage.Squads:WaitForChild("ZoneMap"))
local function natOf(f)
	f = tostring(f or "")
	if f:find("Germany") or f == "Hungary" or f == "Italy" or f == "Romania" or f == "Finland" or f == "France" then return "Germany" end
	if f:find("USSR") then return "USSR" end
	if f == "Japan" then return "Japan" end
	return "US"
end
local function ownGunAt(p)
	local sq = workspace:FindFirstChild("Squads")
	if not sq then return false end
	for _, f in sq:GetChildren() do
		for _, m in f:GetChildren() do
			local pp = m:IsA("Model") and m.PrimaryPart
			if pp and (pp.Position - p).Magnitude < 14 then return true end
		end
	end
	return false
end
local function mgNation(col, from)
	if col then
		if col.G > col.R + 0.2 then return "Germany" end
		if col.R > 0.9 and col.G > 0.8 then return "USSR" end
	end
	local def = ZoneMapC.Def
	local P, En = natOf(def and def.Player), natOf(def and def.Enemy)
	if P == En then return P end
	return ownGunAt(from) and P or En
end
-- the crack and whine of a round passing close to you (any bullet: tank MGs, rifles, aircraft guns)
local lastWhiz2 = 0
local function whizBy(from, to, loud)
	local cam = workspace.CurrentCamera.CFrame.Position
	local d = to - from
	if d:Dot(d) < 1 then return end
	local s = math.clamp((cam - from):Dot(d) / d:Dot(d), 0, 1)
	local near = from + d * s
	local dist = (cam - near).Magnitude
	local now = os.clock()
	if dist < 14 and dist > 0.8 and s > 0.05 and s < 0.98 and now - lastWhiz2 > 0.08 then
		lastWhiz2 = now
		sound(WHIZ[math.random(#WHIZ)], near, (loud or 0.8) * (1 - dist / 16), 0.9 + math.random() * 0.3, nil, 30)
	end
end
-- where a round lands near you: the sound of what it hit (dirt, stone, steel, wood, water)
local lastImpact2 = 0
local function impactAt(to, from, kindHint)
	local cam = workspace.CurrentCamera.CFrame.Position
	if (cam - to).Magnitude > 120 then return end
	local now = os.clock()
	if now - lastImpact2 < 0.05 then return end
	lastImpact2 = now
	local kind = kindHint
	if not kind then kind = surfaceAt(to, (from - to).Magnitude > 0.01 and (from - to).Unit or Vector3.yAxis) end
	local list = IMPACT_SND[kind] or IMPACT_SND.Soft
	sound(list[math.random(#list)], to, 0.5, 0.9 + math.random() * 0.25, nil, 120)
end
function H.MG(from: Vector3, to: Vector3, hitKind: string, first: boolean, kind, col: Color3?)
	local d = to - from
	mgFlash(from, d.Magnitude > 0.01 and d.Unit or Vector3.zAxis)
	if col then nationTracer(from, to, col, 520, 0.07, 1.8) else tracer(from, to, Color3.fromRGB(255, 160, 70), 520, 0.07, 1.6) end
	if first then
		local set = MG_SND[mgNation(col, from)] or MG_SND.US
		local e = set[math.random(#set)]
		sound(e[1], from, 0.85, e[2] * (0.97 + math.random() * 0.06), 0.8)
	end
	-- (each round: the crack if it passes you, the smack where it lands)
	whizBy(from, to)
	if hitKind ~= "Body" then impactAt(to, from, hitKind == "Spark" and "Metal" or nil) end
	if hitKind == "Spark" then sparks(to, (from - to).Unit, 4)
	elseif hitKind == "Body" then smoke(to, 3, 0.4, Color3.fromRGB(150, 140, 120), nil, 0.8) end
end
function H.Rifle(from: Vector3, to: Vector3)
	flash(from, 0.45, Color3.fromRGB(255, 210, 140), 0.05)
	tracer(from, to, Color3.fromRGB(255, 240, 220), 600, 0.04, 1.2, 0.4)
	sparks(to, (from - to).Unit, 3)
	sound(SND.Rifle, from, 0.35, 1.1 + math.random() * 0.15)
	whizBy(from, to, 0.7)
	impactAt(to, from)
end
function H.Rocket(from: Vector3, to: Vector3, t: number, warhead: Instance?)
	local dir = (to - from).Unit
	smoke(from - dir * 1.5, 12, 1.0, Color3.fromRGB(190, 185, 175), -dir * 6, 1.6)   -- back-blast
	flash(from - dir * 0.8, 1.2, Color3.fromRGB(255, 170, 80), 0.12)
	sound(SND.Cannon, from, 0.5, 1.9)
	local r, rel
	if warhead and warhead:IsA("BasePart") and warhead.Parent then
		-- the Panzerfaust's own warhead (with its tail boom) leaves the tube: a copy of it flies, nose first,
		-- from where it sat on the launcher (the real one is hidden on the tube by the server)
		r = warhead:Clone()
		for _, c in r:GetChildren() do if not c:IsA("SurfaceAppearance") and not c:IsA("SpecialMesh") then c:Destroy() end end
		r.Anchored = true; r.CanCollide = false; r.CanQuery = false; r.CanTouch = false; r.Transparency = 0
		from = warhead.Position
		dir = (to - from).Unit
		-- (its orientation relative to the line of flight, kept all the way)
		local look = CFrame.lookAt(from, from + dir)
		rel = look:ToObjectSpace(warhead.CFrame).Rotation
		-- line its nose up with the flight (the long axis is the part's X)
		local ax = rel.RightVector
		if math.abs(ax.Z) < 0.8 then rel = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, ax.Z < 0 and -1 or 1), Vector3.yAxis) end
		r.CFrame = look * rel
		r.Parent = fxFolder
	else
		r = Instance.new("Part"); r.Anchored = true; r.CanCollide = false; r.CanQuery = false; r.Size = Vector3.new(0.35, 0.35, 0.9)
		r.Color = Color3.fromRGB(70, 78, 50); r.Material = Enum.Material.Metal; r.CFrame = CFrame.lookAt(from, to); r.Parent = fxFolder
		rel = CFrame.identity
	end
	local a = Instance.new("Attachment"); a.Parent = r
	a.WorldPosition = r.Position - dir * 0.45
	local trail = Instance.new("ParticleEmitter"); trail.Texture = TEX_SMOKE; trail.Rate = 60; trail.Lifetime = NumberRange.new(0.6, 1.0)
	trail.Size = NumberSequence.new(0.35, 1.0); trail.Speed = NumberRange.new(0.5); trail.Color = ColorSequence.new(Color3.fromRGB(200, 196, 188))
	trail.Transparency = NumberSequence.new(0.3, 1); trail.Parent = a
	local fire = Instance.new("ParticleEmitter"); fire.Texture = TEX_FIRE; fire.Rate = 50; fire.Lifetime = NumberRange.new(0.08, 0.15)
	fire.Size = NumberSequence.new(0.4, 0.1); fire.Speed = NumberRange.new(2); fire.LightEmission = 1; fire.EmissionDirection = Enum.NormalId.Back
	fire.Color = ColorSequence.new(Color3.fromRGB(255, 170, 60)); fire.Parent = a
	TweenService:Create(r, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to, to + dir) * rel }):Play()
	task.delay(t, function() trail.Enabled = false; fire.Enabled = false; r.Transparency = 1 end)
	Debris:AddItem(r, t + 1.2)
end
-- a flamethrower's rod of fire (the Churchill Crocodile's hull projector): a long jet of burning fuel that arcs
-- out over ~0.5 s, splashes where it lands and keeps burning there with thick black smoke
function H.Flame(model, from: Vector3, to: Vector3)
	local d = to - from
	local dist = d.Magnitude
	if dist < 0.5 then return end
	local T = math.clamp(dist / 110, 0.18, 0.7)
	local arc = math.min(6, dist * 0.06)
	sound(SND.Cannon, from, 0.35, 0.42)
	flash(from, 1.4, Color3.fromRGB(255, 180, 70), 0.15)
	-- the jet: a dozen gobs of burning fuel, one after another, each flying the arc and trailing fire
	for k = 0, 11 do
		task.delay(k * 0.035, function()
			local g = Instance.new("Part"); g.Anchored = true; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
			g.Transparency = 1; g.Size = Vector3.one * 0.3; g.CFrame = CFrame.new(from); g.Parent = fxFolder
			local a = Instance.new("Attachment"); a.Parent = g
			local f = Instance.new("ParticleEmitter"); f.Texture = TEX_FIRE; f.Rate = 90; f.Lifetime = NumberRange.new(0.25, 0.45)
			f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 2.2) }); f.Speed = NumberRange.new(0.5, 1.5)
			f.SpreadAngle = Vector2.new(20, 20); f.LightEmission = 0.9; f.Rotation = NumberRange.new(0, 360)
			f.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 230, 140)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 120, 30)), ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 40, 20)) })
			f.Transparency = NumberSequence.new(0.1, 1); f.Parent = a
			local t0 = os.clock()
			local c
			c = game:GetService("RunService").RenderStepped:Connect(function()
				local s = math.clamp((os.clock() - t0) / T, 0, 1)
				g.CFrame = CFrame.new(from + d * s + Vector3.new(0, arc * 4 * s * (1 - s), 0))
				if s >= 1 then c:Disconnect(); f.Enabled = false end
			end)
			Debris:AddItem(g, T + 0.6)
		end)
	end
	-- the splash: a patch of burning fuel that sticks, and its oily smoke
	task.delay(T, function()
		local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Transparency = 1; p.Size = Vector3.one * 0.3; p.CFrame = CFrame.new(to); p.Parent = fxFolder
		local a = Instance.new("Attachment"); a.Parent = p
		local f = Instance.new("ParticleEmitter"); f.Texture = TEX_FIRE; f.Rate = 45; f.Lifetime = NumberRange.new(0.5, 0.9)
		f.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 0.4) }); f.Speed = NumberRange.new(1.5, 3)
		f.SpreadAngle = Vector2.new(25, 25); f.EmissionDirection = Enum.NormalId.Top; f.LightEmission = 0.8
		f.Color = ColorSequence.new(Color3.fromRGB(255, 150, 50), Color3.fromRGB(200, 60, 20)); f.Transparency = NumberSequence.new(0.15, 1)
		f.Shape = Enum.ParticleEmitterShape.Sphere; f.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		a.WorldPosition = to
		f.Parent = a
		local sm = Instance.new("ParticleEmitter"); sm.Texture = TEX_SMOKE; sm.Rate = 8; sm.Lifetime = NumberRange.new(2.5, 4)
		sm.Size = NumberSequence.new(1.5, 5); sm.Speed = NumberRange.new(2, 4); sm.EmissionDirection = Enum.NormalId.Top
		sm.Color = ColorSequence.new(Color3.fromRGB(30, 28, 26)); sm.Transparency = NumberSequence.new(0.35, 1); sm.Parent = a
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 140, 60); l.Range = 14; l.Brightness = 2; l.Parent = p
		task.delay(4, function() f.Enabled = false; sm.Enabled = false; l.Enabled = false end)
		Debris:AddItem(p, 9)
	end)
end
function H.Explosion(pos: Vector3, normal: Vector3, size: number)
	size = size or 2
	normal = (normal and normal.Magnitude > 0.1) and normal.Unit or Vector3.yAxis
	local kind, col, mat = surfaceAt(pos, normal)
	local snow = mat == Enum.Material.Snow or mat == Enum.Material.Glacier
	-- the flash: a white-hot core for an instant
	if size >= 2 then flash(pos + normal * size * 0.25, size * 1.4, Color3.fromRGB(255, 244, 214), 0.09) end
	-- fire bursting off the surface, the fireball rolling up out of it, the blast wave's dust ring
	burst(pos, normal, size)
	if size >= 1.2 then
		fireball(pos, normal, size)
		if kind ~= "Water" then dustRing(pos, normal, size, col) end
		embers(pos, normal, math.floor(2 + size * 1.5), 14 + size * 5)
	end
	if size >= 2.5 then shockwave(pos, normal, size) end
	if size >= 3 and kind ~= "Water" then aftermath(pos, size) end
	if size >= 7 and kind ~= "Water" then bigCloud(pos, size, col) end
	-- what the surface throws up
	-- on open ground the blast digs: earth sprays out and rains back down (any ground, paved or not)
	if kind ~= "Water" and normal.Y > 0.6 and (kind == "Soft" or kind == "Hard") then
		local earth = kind == "Soft" and col or col:Lerp(Color3.fromRGB(90, 74, 56), 0.6)
		dirtSpray(pos, normal, size, earth, snow)
	end
	if kind == "Soft" then
		plume(pos, normal, math.floor(14 + size * 6), size * 1.1, col, 10 + size * 4, 2.6)
		if size >= 1.6 then geyser(pos, normal, size, col, snow) end
		chunks(pos, normal, math.floor(3 + size * 2), col, snow and Enum.Material.Snow or Enum.Material.Ground, 18 + size * 4, 0.35)
	elseif kind == "Hard" then
		plume(pos, normal, math.floor(10 + size * 4), size * 0.9, col:Lerp(Color3.fromRGB(150, 146, 138), 0.5), 8 + size * 3, 2.2)
		chunks(pos, normal, math.floor(5 + size * 2.5), col, mat, 22 + size * 4, 0.3)
		sparks(pos, normal, math.floor(6 + size * 3), Color3.fromRGB(255, 200, 120))
		if size >= 3 then geyser(pos, normal, size * 0.8, col:Lerp(Color3.fromRGB(150, 146, 138), 0.4), false) end
	elseif kind == "Metal" then
		sparks(pos, normal, math.floor(18 + size * 6), Color3.fromRGB(255, 200, 110))
	elseif kind == "Wood" then
		chunks(pos, normal, math.floor(6 + size * 2), col, Enum.Material.Wood, 20 + size * 4, 0.25)
		plume(pos, normal, 8, size * 0.7, Color3.fromRGB(150, 130, 100), 6, 1.6)
	elseif kind == "Water" then
		plume(pos, Vector3.yAxis, math.floor(16 + size * 6), size, Color3.fromRGB(230, 236, 240), 16 + size * 4, 1.6)
		geyser(pos, Vector3.yAxis, size, Color3.fromRGB(235, 240, 244), true)
	end
	-- the smoke of the burst: dark, rising and spreading
	smoke(pos + normal * 0.5, math.floor(10 + size * 4), size * 0.8, Color3.fromRGB(58, 54, 50), normal * 2.5 + Vector3.new(0, 3, 0), 3.5)
	-- (the crater itself is left by the server: Destruction.Crater)
	sound(SND.Explosion, pos, 1.2 * math.clamp(size / 2, 0.5, 1.6), 1.1 - math.min(size, 3) * 0.08)
	-- big ones carry: a low rolling boom you hear right across the map
	if size >= 3 then sound(SND.Explosion, pos, 1.4, 0.55, nil, 1400) end
	if size >= 7 then sound(SND.Explosion, pos, 1.6, 0.4, nil, 2200) end
	shake(pos, size * 0.5, 60 + size * 22, 0.5 + math.min(size, 10) * 0.06)
end
-- a building coming down: the roar and rumble, a wall of dust rolling out from its foot in every direction,
-- masonry dropping off the top and a cloud that hangs over the ruin
function H.BuildingCollapse(center: Vector3, size: Vector3, base: number)
	local foot = Vector3.new(center.X, base + 0.5, center.Z)
	local span = math.max(size.X, size.Z)
	local dust = Color3.fromRGB(158, 148, 132)
	sound(SND.Explosion, foot, 1.6, 0.42, nil, 1200)
	task.delay(0.25, function() sound("rbxassetid://9120888261", foot, 1.4, 0.6, nil, 600) end)
	task.delay(0.6, function() sound(SND.Explosion, foot, 1.2, 0.33, nil, 900) end)
	shake(foot, 2.2, 90 + span * 2, 2.4)
	-- the rolling wall of dust: emitters round the footprint pushing outwards, building as it falls
	local pts = {}
	for k = 0, 7 do
		local a = k * math.pi / 4
		table.insert(pts, foot + Vector3.new(math.cos(a) * size.X * 0.5, 0, math.sin(a) * size.Z * 0.5))
	end
	for i, p in pts do
		local a = anchorAt(p, 16)
		a.CFrame = CFrame.lookAt(p, p + (p - foot) * Vector3.new(1, 0, 1) + Vector3.new(0, 0.001, 0))
		local e = emitter(a, {
			Texture = TEX_SMOKE, Color = ColorSequence.new(dust:Lerp(Color3.fromRGB(110, 102, 92), math.random() * 0.4), dust),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, span * 0.18), NumberSequenceKeypoint.new(1, span * 0.55) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(5, 9), Speed = NumberRange.new(span * 0.4, span * 0.9), SpreadAngle = Vector2.new(35, 10),
			EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, 0.6, 0), Drag = 1.1,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15), LightInfluence = 1, Rate = 14,
		})
		e.Enabled = true
		task.delay(2.6, function() e.Enabled = false end)
	end
	-- the cloud climbing over the ruin
	local top = anchorAt(foot + Vector3.new(0, size.Y * 0.4, 0), 20)
	local c = emitter(top, {
		Texture = TEX_SMOKE, Color = ColorSequence.new(dust, Color3.fromRGB(176, 168, 156)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, span * 0.35), NumberSequenceKeypoint.new(1, span * 0.9) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.6, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(7, 11), Speed = NumberRange.new(1, 4), SpreadAngle = Vector2.new(180, 180),
		Acceleration = Vector3.new(0.6, 0.9, 0.3), Drag = 0.6, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8),
		LightInfluence = 1, Rate = 8,
	})
	c.Enabled = true
	task.delay(4, function() c.Enabled = false end)
	-- masonry dropping off the top as it goes
	for k = 1, 22 do
		task.delay(math.random() * 1.6, function()
			local at = center + Vector3.new((math.random() - 0.5) * size.X, size.Y * (0.1 + math.random() * 0.4), (math.random() - 0.5) * size.Z)
			local q = Instance.new("Part"); q.Size = Vector3.new(0.6 + math.random() * 1.4, 0.5 + math.random(), 0.6 + math.random() * 1.4)
			q.Color = dust:Lerp(Color3.fromRGB(90, 80, 70), math.random()); q.Material = Enum.Material.Brick
			q.CanCollide = true; q.CanQuery = false; q.CanTouch = false; q.CollisionGroup = "Debris"
			q.CFrame = CFrame.new(at) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6); q.Parent = fxFolder
			q.AssemblyLinearVelocity = Vector3.new((math.random() - 0.5) * 10, -4, (math.random() - 0.5) * 10)
			q.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 6
			Debris:AddItem(q, 5)
		end)
	end
end
-- a machine-gun round from an aircraft (strafing run): no visible tracer, just the hit - a quick kick of the
-- surface (dust, chips, sparks), the sound of what it hit, and a whizz if it went past close to you
function H.AirRound(from: Vector3, to: Vector3, normal: Vector3, hk, traced, col: Color3?)
	normal = (normal and normal.Magnitude > 0.1) and normal.Unit or Vector3.yAxis
	local kind, col, mat = surfaceAt(to, normal)
	-- every third round a tracer streaks down from the wing guns, so you see the burst walk along the line
	if traced then
		if col then nationTracer(from, to, col, 900, 0.14, 7, 0.1) else tracer(from, to, Color3.fromRGB(255, 190, 90), 900, 0.14, 7, 0.1) end
	end
	-- (on snow the kicked-up spray is snow and frozen earth, darker than the snow, or you'd never see it)
	local spray = (mat == Enum.Material.Snow or mat == Enum.Material.Glacier) and col:Lerp(Color3.fromRGB(96, 84, 70), 0.45) or col
	-- the hit leaves a small dark mark in the ground for a while: the strafed line stays visible
	if normal.Y > 0.7 and hk ~= "Body" then
		local mk = Instance.new("Part"); mk.Shape = Enum.PartType.Cylinder; mk.Anchored = true; mk.CanCollide = false; mk.CanQuery = false; mk.CanTouch = false
		mk.CastShadow = false; mk.Material = Enum.Material.Ground; mk.Color = spray:Lerp(Color3.fromRGB(30, 26, 22), 0.55); mk.Transparency = 0.25
		local d = 0.7 + math.random() * 0.5
		mk.Size = Vector3.new(0.04, d, d); mk.CFrame = CFrame.new(to + normal * 0.03) * CFrame.Angles(0, 0, math.rad(90)); mk.Parent = fxFolder
		task.delay(10, function() if mk.Parent then TweenService:Create(mk, TweenInfo.new(4), { Transparency = 1 }):Play() end end)
		Debris:AddItem(mk, 14.5)
	end
	if hk == "Body" then
		smoke(to, 3, 0.4, Color3.fromRGB(150, 140, 120), nil, 0.8)
	elseif kind == "Soft" or kind == "Water" then
		plume(to, normal, 9, 0.85, spray, 11, 1.1)
		if math.random() < 0.6 then chunks(to, normal, 2, spray, Enum.Material.Ground, 12, 0.2) end
	elseif kind == "Metal" then
		sparks(to, normal, 6)
	else
		plume(to, normal, 3, 0.45, col:Lerp(Color3.fromRGB(150, 146, 138), 0.5), 7, 0.8)
		if math.random() < 0.6 then chunks(to, normal, 1, col, mat, 12, 0.15) end
		if kind == "Hard" then sparks(to, normal, 2) end
	end
	local now = os.clock()
	local cam = workspace.CurrentCamera.CFrame.Position
	if now - lastImpactSnd > 0.045 and (cam - to).Magnitude < 160 then
		lastImpactSnd = now
		sound(pick(IMPACT_SND[kind] or IMPACT_SND.Soft), to, 0.55, 0.9 + math.random() * 0.25, nil, 160)
	end
	-- whizz: the bullet's path passed close to the camera
	local d = to - from
	local s = math.clamp((cam - from):Dot(d) / d:Dot(d), 0, 1)
	local near = from + d * s
	local dist = (cam - near).Magnitude
	if dist < 14 and dist > 1 and s > 0.05 and s < 0.98 and now - lastWhiz > 0.09 then
		lastWhiz = now
		sound(pick(WHIZ), near, 0.8 * (1 - dist / 16), 0.9 + math.random() * 0.3, nil, 30)
	end
end
-- ammunition rack: fireball, a jet of flame out of the hatches, then rounds cooking off
function H.AmmoRack(pos: Vector3, model)
	flash(pos, 9, Color3.fromRGB(255, 140, 50), 0.55)
	flash(pos, 5, Color3.fromRGB(255, 235, 170), 0.2)
	flash(pos + Vector3.new(0, 4, 0), 7, Color3.fromRGB(255, 110, 40), 0.7)
	sparks(pos, Vector3.yAxis, 70, Color3.fromRGB(255, 190, 90))
	smoke(pos + Vector3.new(0, 3, 0), 40, 3.2, Color3.fromRGB(30, 27, 25), Vector3.new(0, 7, 0), 6)
	smoke(pos, 20, 2.0, Color3.fromRGB(150, 140, 120), Vector3.new(0, 1, 0), 3)
	sound(SND.Explosion, pos, 2.2, 0.62)
	sound(SND.Explosion, pos, 1.6, 0.9)
	shake(pos, 2.2)
	-- the flame jet roaring up out of the open hull for a couple of seconds
	local a = anchorAt(pos + Vector3.new(0, 0.8, 0), 4)
	a.CFrame = CFrame.lookAt(a.Position, a.Position + Vector3.yAxis)
	local jet = emitter(a, {
		Texture = TEX_FIRE, LightEmission = 1, Color = ColorSequence.new(Color3.fromRGB(255, 220, 140), Color3.fromRGB(255, 90, 30)),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4), NumberSequenceKeypoint.new(1, 3.2) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.35, 0.6), Speed = NumberRange.new(26, 38), SpreadAngle = Vector2.new(12, 12),
		EmissionDirection = Enum.NormalId.Front, Rate = 160,
	})
	jet.Enabled = true
	local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 140, 60); l.Range = 30; l.Brightness = 4; l.Parent = a
	task.delay(1.6, function() jet.Rate = 50 end)
	task.delay(2.6, function() jet.Enabled = false; l.Enabled = false end)
	-- cook-off: rounds popping in the wreck
	for k = 1, 5 do
		task.delay(0.8 + k * (0.35 + math.random() * 0.5), function()
			local p = pos + Vector3.new(math.random() - 0.5, math.random() * 0.8, math.random() - 0.5) * 2
			flash(p, 1.6, Color3.fromRGB(255, 170, 70), 0.12)
			sparks(p, Vector3.new(math.random() - 0.5, 1, math.random() - 0.5).Unit, 14)
			sound(SND.Pen, p, 0.9, 0.8 + math.random() * 0.4)
		end)
	end
end
function H.Spark(pos: Vector3, normal: Vector3, n)
	sparks(pos, normal, (n or 1) * 8)
end
function H.Glass(pos: Vector3, normal: Vector3)
	for _ = 1, 8 do
		local g = Instance.new("Part"); g.Size = Vector3.new(0.3, 0.3, 0.04) * (0.6 + math.random()); g.Material = Enum.Material.Glass
		g.Color = Color3.fromRGB(150, 175, 190); g.Transparency = 0.35; g.CanCollide = true; g.CanQuery = false; g.CollisionGroup = "Debris"
		g.CFrame = CFrame.new(pos + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5)) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		g.Parent = fxFolder
		g.AssemblyLinearVelocity = (normal or Vector3.zero) * 6 + Vector3.new(math.random() * 4 - 2, 2, math.random() * 4 - 2)
		Debris:AddItem(g, 3)
	end
end
-- a tank running down light cover: a crunch and a low puff of dust (and straw, splinters) from under the tracks
function H.Crush(pos: Vector3, id: string?, kind: string?)
	local col = kind == "Soft" and Color3.fromRGB(150, 136, 110) or Color3.fromRGB(128, 116, 98)
	smoke(pos, kind == "Wire" and 6 or 14, 1.6, col, Vector3.new(0, 0.4, 0), 2.2)
	if id then sound(id, pos, kind == "Soft" and 0.9 or 0.75, kind == "Soft" and 0.55 or (0.8 + math.random() * 0.2), nil, 220) end
end
function H.Collapse(pos: Vector3)
	smoke(pos, 40, 2.8, Color3.fromRGB(150, 142, 128), Vector3.new(0, 0.6, 0), 5)
	sound(SND.Explosion, pos, 0.9, 0.55)
	shake(pos, 0.8)
end
-- armour results
-- ---------- hit marks on the armour ----------
-- Where a shell struck a tank, the plate keeps the mark for the rest of the fight (they ride on the part that
-- was hit, so they turn with the turret and move with the hull):
--   Scratch: a ricochet gouges a bright streak of bare steel along the line it skidded off, paint flaked round it
--   Dent   : a round that failed to get through leaves a shallow crater of bare, scorched steel
--   Hole   : a penetration leaves a black hole with a burnt, blistered ring of paint round it
-- Sized by the calibre. A tank keeps its last 30 marks; they go with the tank.
local MARK_MAX = 30
local marksOf = setmetatable({}, { __mode = "k" })
-- (the marks are anchored and carried along with the part they're on every frame - a weld to a part the
--  server moves doesn't drag a client-made part along with it)
local MARKS = {}        -- mark part -> { host, rel }
local function markPart(host: BasePart, size: Vector3, cf: CFrame, col: Color3, mat, shape)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.CastShadow = false; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.Metal
	if shape then p.Shape = shape end
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = fxFolder
	MARKS[p] = { host, host.CFrame:ToObjectSpace(cf) }
	return p
end
game:GetService("RunService").RenderStepped:Connect(function()
	local parts, cfs = {}, {}
	for p, e in MARKS do
		local h = e[1]
		if not p.Parent or not h.Parent then MARKS[p] = nil; if p.Parent then p:Destroy() end
		else table.insert(parts, p); table.insert(cfs, h.CFrame * e[2]) end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)
local function hitMark(host, pos: Vector3, normal: Vector3, kind: string, cal: number?, along: Vector3?)
	if typeof(host) ~= "Instance" or not host:IsA("BasePart") or not host:IsDescendantOf(workspace) then return end
	if host.Transparency > 0.9 or host.LocalTransparencyModifier > 0.5 or host.Name == "Track" or host.Name == "Link" then return end
	normal = (normal and normal.Magnitude > 0.1) and normal.Unit or Vector3.yAxis
	local model = host:FindFirstAncestorWhichIsA("Model")
	while model and model.Parent and model.Parent:IsA("Model") do model = model.Parent end
	if not model then return end
	local k = math.clamp((cal or 50) / 75, 0.45, 2)
	local made = {}
	local base = CFrame.lookAt(pos + normal * 0.012, pos + normal * 2)       -- LookVector = out of the plate
	local disc = function(d, off, col, mat, dx, dy, tr)
		-- a flat disc on the plate (a cylinder's axis is its X: turned to lie along the normal), optionally
		-- shifted across the plate (dx, dy) and see-through (tr) so overlapping blotches make an uneven stain
		local p = markPart(host, Vector3.new(0.02, d, d), base * CFrame.new(dx or 0, dy or 0, -off) * CFrame.Angles(0, math.rad(90), 0), col, mat, Enum.PartType.Cylinder)
		if tr then p.Transparency = tr end
		return p
	end
	-- an irregular stain: a handful of overlapping blotches round the strike
	local function stain(n, spread, d0, d1, col, mat, off, tr)
		for _ = 1, n do
			local a, r = math.random() * math.pi * 2, math.random() * spread
			table.insert(made, disc(d0 + math.random() * (d1 - d0), off, col, mat, math.cos(a) * r, math.sin(a) * r, tr))
		end
	end
	local paint = host.Color
	if kind == "Scratch" then
		-- the skid line: along the deflection, flattened onto the plate
		local a = along and (along - normal * along:Dot(normal)) or Vector3.zero
		if a.Magnitude < 0.05 then a = normal:Cross(Vector3.yAxis); if a.Magnitude < 0.05 then a = Vector3.xAxis end end
		a = a.Unit
		local len = (0.25 + math.random() * 0.2) * k
		local cf = CFrame.lookAt(pos + normal * 0.012 + a * len * 0.4, pos + normal * 0.012 + a * len * 1.4, normal)
		local m1 = markPart(host, Vector3.new(0.14 * k, 0.02, len * 1.15), cf, paint:Lerp(Color3.fromRGB(70, 64, 56), 0.5), Enum.Material.SmoothPlastic); m1.Transparency = 0.3
		table.insert(made, m1)
		table.insert(made, markPart(host, Vector3.new(0.05 * k, 0.024, len), cf * CFrame.new(0, 0.003, 0), Color3.fromRGB(150, 150, 146), Enum.Material.Metal))
	elseif kind == "Dent" then
		local d = 0.16 * k
		-- paint knocked off in flakes round it, a little soot, then the bright gouged cup in the middle
		stain(4, d * 0.7, d * 0.7, d * 1.3, paint:Lerp(Color3.fromRGB(58, 54, 50), 0.6), Enum.Material.SmoothPlastic, 0, 0.35)
		stain(3, d * 0.35, d * 0.5, d * 0.9, Color3.fromRGB(128, 126, 120), Enum.Material.Metal, 0.004, 0.15)
		table.insert(made, disc(d * 0.55, 0.008, Color3.fromRGB(84, 82, 78), Enum.Material.Metal))
	else
		local d = 0.15 * k
		-- soot and blistered paint spattered round it, a ring of torn bare steel, and the black hole
		stain(5, d * 1.1, d * 1.0, d * 1.8, paint:Lerp(Color3.fromRGB(26, 22, 18), 0.75), Enum.Material.SmoothPlastic, 0, 0.3)
		stain(3, d * 0.3, d * 1.0, d * 1.25, Color3.fromRGB(96, 86, 76), Enum.Material.Metal, 0.004, 0.1)
		table.insert(made, disc(d * 0.85, 0.008, Color3.fromRGB(6, 6, 6), Enum.Material.SmoothPlastic))
	end
	local list = marksOf[model]
	if not list then
		list = {}; marksOf[model] = list
		model.Destroying:Connect(function() for _, g in list do for _, p in g do p:Destroy() end end; table.clear(list) end)
		model.AncestryChanged:Connect(function(_, par) if not par then for _, g in list do for _, p in g do p:Destroy() end end; table.clear(list) end end)
	end
	table.insert(list, made)
	while #list > MARK_MAX do for _, p in table.remove(list, 1) do p:Destroy() end end
end
function H.Ricochet(pos: Vector3, inDir: Vector3, outDir: Vector3, big: boolean, part, normal, cal)
	pcall(hitMark, part, pos, normal or -inDir, "Scratch", cal, outDir)
	sparks(pos, outDir, 30, Color3.fromRGB(255, 225, 160))
	sparks(pos, (outDir - inDir).Unit, 12, Color3.fromRGB(255, 245, 210))
	smoke(pos, 4, 0.5, Color3.fromRGB(140, 134, 124), outDir * 2, 0.9)
	-- the deflected shell keeps going, glowing, off at a new angle
	tracer(pos, pos + outDir * 60, Color3.fromRGB(255, 210, 140), 300, 0.18, 2.4)
	sound(SND.Ricochet, pos, 1.4, 0.9 + math.random() * 0.2)
	shake(pos, 0.35)
end
-- shell strikes armour and fails: a hard spray of sparks off the plate, paint and scale puffing off, and the
-- shell (or its HE filler) breaking up against the face
function H.NonPen(pos: Vector3, normal: Vector3, cal: number, part)
	pcall(hitMark, part, pos, normal, "Dent", cal)
	local k = math.clamp((cal or 50) / 75, 0.5, 1.8)
	normal = (normal and normal.Magnitude > 0.1) and normal.Unit or Vector3.yAxis
	sparks(pos, normal, math.floor(20 * k), Color3.fromRGB(255, 210, 140))
	burst(pos, normal, 0.6 * k)
	plume(pos, normal, math.floor(5 * k), 0.6 * k, Color3.fromRGB(150, 144, 132), 6, 1.0)
	sound(SND.Clang, pos, 1.1, math.clamp(1.25 - (cal or 50) / 200, 0.7, 1.3))
end
-- shell punches through: a white-hot strike, molten spall spraying back off the plate, the hole glowing
-- for a moment, and black smoke puffing out of it
function H.Pen(pos: Vector3, normal: Vector3, cal: number, part)
	pcall(hitMark, part, pos, normal, "Hole", cal)
	local k = math.clamp((cal or 50) / 75, 0.5, 1.8)
	normal = (normal and normal.Magnitude > 0.1) and normal.Unit or Vector3.yAxis
	sparks(pos, normal, math.floor(16 * k), Color3.fromRGB(255, 170, 70))
	sparks(pos, -normal, math.floor(8 * k), Color3.fromRGB(255, 120, 40))
	burst(pos, normal, 0.9 * k)
	-- the glowing hole
	local g = Instance.new("Part"); g.Shape = Enum.PartType.Cylinder; g.Anchored = true; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false
	g.CastShadow = false; g.Material = Enum.Material.Neon; g.Color = Color3.fromRGB(255, 150, 60)
	g.Size = Vector3.new(0.06, 0.35 * k, 0.35 * k); g.CFrame = CFrame.lookAt(pos + normal * 0.03, pos + normal * 2) * CFrame.Angles(0, math.rad(90), 0); g.Parent = fxFolder
	TweenService:Create(g, TweenInfo.new(1.4), { Color = Color3.fromRGB(60, 30, 20), Transparency = 1 }):Play()
	Debris:AddItem(g, 1.5)
	smoke(pos, math.floor(6 * k), 0.7 * k, Color3.fromRGB(42, 38, 36), normal * 1.5 + Vector3.new(0, 1, 0), 2.4)
	sound(SND.Pen, pos, 1.2, math.clamp(1.2 - (cal or 50) / 250, 0.6, 1.2))
	shake(pos, 0.3)
end
function H.Text(pos: Vector3, text: string, color: Color3)
	local a = anchorAt(pos, 2.2)
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(220, 30); bb.AlwaysOnTop = true; bb.MaxDistance = 250; bb.Parent = a
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(1, 1); l.Font = Enum.Font.GothamBlack
	l.TextSize = 17; l.Text = text; l.TextColor3 = color or Color3.new(1, 1, 1); l.TextStrokeTransparency = 0.2; l.Parent = bb
	TweenService:Create(bb, TweenInfo.new(2), { StudsOffset = Vector3.new(0, 3, 0) }):Play()
	TweenService:Create(l, TweenInfo.new(2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
end

-- illumination flare: a streak up from the lines, a pop, then a blinding magnesium star drifting down under
-- its little parachute, lighting the ground under it (a second light rides lower so the ground really lights)
-- snow throws the light straight back at the camera: on winter fronts the flares burn much dimmer
local FlareDefs = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("AreaDefs"))
local SNOW_THEMES = { Snow = true, SnowTown = true, Forest = true }
local function onSnow()
	local id = game.Players.LocalPlayer:GetAttribute("Area")
	local def = id and FlareDefs.Get(id)
	return id == "Leningrad" or (def ~= nil and SNOW_THEMES[def.Theme] == true)
end
local liveFlares = 0
function H.Flare(pos: Vector3, life: number, fall: number)
	life = life or 9; fall = fall or 2.2
	-- light budget: full strength on dark ground, ~40% on snow; and the more flares already burning,
	-- the less each new one adds (several overlapping used to stack into a white-out)
	local snow = onSnow()
	local B1, B2 = snow and 1.5 or 3.0, snow and 0.45 or 1.2
	local crowd = 1 / (1 + 0.6 * liveFlares)
	B1 *= crowd; B2 *= crowd
	local from = pos - Vector3.new(math.random(-20, 20), pos.Y - 2, math.random(-20, 20))
	tracer(from, pos, Color3.fromRGB(255, 240, 200), 90, 0.18, 6, 0.2)
	task.delay((pos - from).Magnitude / 90, function()
		sound(SND.MG, pos, 0.35, 0.45)
		local star = Instance.new("Part"); star.Shape = Enum.PartType.Ball; star.Anchored = true; star.CanCollide = false; star.CanQuery = false; star.CanTouch = false
		star.Material = Enum.Material.Neon; star.Color = Color3.fromRGB(255, 250, 230); star.Size = Vector3.one * 0.9; star.CastShadow = false
		star.CFrame = CFrame.new(pos); star.Parent = fxFolder
		liveFlares += 1
		local l1 = Instance.new("PointLight"); l1.Range = 60; l1.Brightness = 0; l1.Color = Color3.fromRGB(255, 244, 220); l1.Shadows = true; l1.Parent = star
		-- the helper light that reaches the ground rides well up (close to the ground it made a blown-out hot spot)
		local low = Instance.new("Part"); low.Anchored = true; low.CanCollide = false; low.CanQuery = false; low.CanTouch = false; low.Transparency = 1
		low.Size = Vector3.one * 0.2; low.CFrame = CFrame.new(pos - Vector3.new(0, (pos.Y - 4) * 0.45, 0)); low.Parent = fxFolder
		local l2 = Instance.new("PointLight"); l2.Range = snow and 45 or 55; l2.Brightness = 0; l2.Color = Color3.fromRGB(255, 240, 214); l2.Parent = low
		local chute = Instance.new("Part"); chute.Anchored = true; chute.CanCollide = false; chute.CanQuery = false; chute.CanTouch = false
		chute.Size = Vector3.new(1.6, 0.5, 1.6); chute.Shape = Enum.PartType.Ball; chute.Color = Color3.fromRGB(200, 196, 180); chute.Material = Enum.Material.Fabric
		chute.CFrame = CFrame.new(pos + Vector3.new(0, 2.2, 0)); chute.Parent = fxFolder
		local e = emitter(star, { Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(220, 216, 206)), Size = NumberSequence.new(0.5, 2.2),
			Transparency = NumberSequence.new(0.5, 1), Lifetime = NumberRange.new(2, 3), Speed = NumberRange.new(0.2, 0.6), LightEmission = 0.3 })
		e.Rate = 12; e.Enabled = true
		local sp = emitter(star, { Texture = TEX_SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 240, 200)), LightEmission = 1, Size = NumberSequence.new(0.15, 0),
			Lifetime = NumberRange.new(0.3, 0.6), Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(180, 180), Acceleration = Vector3.new(0, -12, 0) })
		sp.Rate = 25; sp.Enabled = true
		local drop = Vector3.new(0, -fall * life, 0)
		local ti = TweenInfo.new(life, Enum.EasingStyle.Linear)
		TweenService:Create(star, ti, { CFrame = star.CFrame + drop }):Play()
		TweenService:Create(chute, ti, { CFrame = chute.CFrame + drop }):Play()
		TweenService:Create(low, ti, { CFrame = low.CFrame + drop * 0.4 }):Play()
		-- ignites over half a second, flickers, then gutters out over the last third of its burn; everything is
		-- removed the moment it's out (and on a hard deadline, so a flare can never hang about)
		local function cleanup()
			if not star.Parent then return end
			liveFlares = math.max(0, liveFlares - 1)
			l1.Brightness = 0; l2.Brightness = 0
			star:Destroy(); low:Destroy(); chute:Destroy()
		end
		Debris:AddItem(star, life + 1); Debris:AddItem(low, life + 1); Debris:AddItem(chute, life + 1)
		task.delay(life + 0.9, cleanup)
		task.spawn(function()
			local t0 = os.clock()
			local fadeT = life * 0.35
			while os.clock() - t0 < life and star.Parent do
				local t = os.clock() - t0
				local k = math.min(1, t / 0.5) * math.clamp((life - t) / fadeT, 0, 1)
				local f = (0.85 + math.random() * 0.15) * k
				l1.Brightness = B1 * f; l2.Brightness = B2 * f
				star.Transparency = 1 - math.clamp(k * 1.2, 0, 1)
				if t > life - fadeT then e.Enabled = false; sp.Enabled = false end
				task.wait(0.08)
			end
			cleanup()
		end)
	end)
end

-- a tank lays smoke (TankCombat.Smoke): the grenades / bombs arc out of the launchers and burst into thick
-- white clouds that billow up, hang (the server's sight-blocking spheres are the same size and last as long)
-- and drift off thinning; Soviet smoke canisters pour it out of the back deck instead.
-- clouds: { {centre, radius, life, delay, grow, groundY}, ... }
function H.TankSmoke(model, kind, from: Vector3, clouds)
	if typeof(from) ~= "Vector3" or typeof(clouds) ~= "table" then return end
	local cam = workspace.CurrentCamera
	local near = (cam.CFrame.Position - from).Magnitude < 260
	-- the launch: a dull thump (or the hiss of the canisters being lit)
	-- (the canisters are lit quietly; the launchers go off with a dull thump)
	if near and kind ~= "BDSh" then
		local n = kind == "NbK" and 3 or 1
		for k = 1, n do task.delay((k - 1) * 0.07, function() sound(SND.Cannon, from, 0.32, 2.6 + math.random() * 0.3, 0.6, 220) end) end
	end
	local WIND = Vector3.new(0.35, 0, 0.18)
	for _, c in clouds do
		local P, R, life, delay, grow, gy = c[1], c[2], c[3], c[4] or 0.6, c[5] or 2.5, c[6] or c[1].Y
		local from = typeof(c[7]) == "Vector3" and c[7] or from
		local land = Vector3.new(P.X, gy + 0.2, P.Z)
		-- the grenade in flight (not for the canisters on the back deck)
		if kind ~= "BDSh" and near then
			local g = Instance.new("Part"); g.Shape = Enum.PartType.Cylinder; g.Size = Vector3.new(0.5, 0.26, 0.26)
			g.Anchored = true; g.CanCollide = false; g.CanQuery = false; g.CanTouch = false; g.CastShadow = false
			g.Color = Color3.fromRGB(70, 72, 62); g.Material = Enum.Material.Metal; g.CFrame = CFrame.new(from); g.Parent = fxFolder
			local tr = anchorAt(from, delay + 1.5)
			local trail = emitter(tr, {
				Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(230, 230, 226)), LightInfluence = 1,
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.45) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(0.25, 0.45), Speed = NumberRange.new(0, 0.3), Rate = 30,
			})
			trail.Enabled = true
			-- (lobbed high, like a real discharger: the grenades climb well above the tank before dropping)
			local apex = math.max(6, (land - from).Magnitude * 0.55)
			local t0 = os.clock()
			local conn
			conn = game:GetService("RunService").RenderStepped:Connect(function()
				local t = math.clamp((os.clock() - t0) / math.max(delay, 0.05), 0, 1)
				local p = from:Lerp(land, t) + Vector3.new(0, apex * 4 * t * (1 - t), 0)
				g.CFrame = CFrame.new(p) * CFrame.Angles(t * 9, t * 5, 0); tr.CFrame = g.CFrame
				if t >= 1 then conn:Disconnect(); g:Destroy(); trail.Enabled = false end
			end)
		end
		-- the cloud: emitted through a volume the size of the screen, billowing out and up, drifting downwind
		task.delay(kind == "BDSh" and 0 or delay, function()
			local hold = math.max(1, life - 6)
			-- (a low, wide volume on the ground: the cloud is a broad cauliflower dome, wider than it is tall)
			local box = Instance.new("Part"); box.Anchored = true; box.CanCollide = false; box.CanQuery = false; box.CanTouch = false
			box.Transparency = 1; box.Size = Vector3.new(R * 1.2, R * 0.25, R * 1.2)
			box.CFrame = CFrame.new(Vector3.new(P.X, gy + R * 0.2, P.Z)); box.Parent = fxFolder
			Debris:AddItem(box, life + 16)
			local k = (R / 6.5) ^ 2
			-- dense, bright white puffs with crisp edges, not a grey haze
			local WHITE = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 250, 248)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(238, 238, 235)), ColorSequenceKeypoint.new(1, Color3.fromRGB(214, 214, 210)) })
			local e = emitter(box, {
				Texture = TEX_SMOKE, LightInfluence = 0.85, LightEmission = 0.08, Color = WHITE,
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, R * 0.3), NumberSequenceKeypoint.new(0.3, R * 0.6), NumberSequenceKeypoint.new(1, R * 0.85) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.08, 0), NumberSequenceKeypoint.new(0.65, 0.05), NumberSequenceKeypoint.new(0.88, 0.45), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(9, 13), Speed = NumberRange.new(0.3, 1.0), SpreadAngle = Vector2.new(45, 45),
				EmissionDirection = Enum.NormalId.Top,
				Acceleration = WIND + Vector3.new(0, 0.32, 0), Drag = 0.9, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8),
				Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
				Rate = 9 * k,
			})
			-- the burst as it goes off: puffs thrown out sideways and up, braking hard into a billowing dome
			if kind ~= "BDSh" then
				local burst = emitter(box, {
					Texture = TEX_SMOKE, LightInfluence = 0.85, LightEmission = 0.08, Color = WHITE,
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, R * 0.3), NumberSequenceKeypoint.new(0.15, R * 0.6), NumberSequenceKeypoint.new(1, R * 0.85) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.65, 0.05), NumberSequenceKeypoint.new(0.88, 0.45), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(10, 15), Speed = NumberRange.new(R * 0.3, R * 1.0), SpreadAngle = Vector2.new(60, 60),
					EmissionDirection = Enum.NormalId.Top,
					Acceleration = WIND + Vector3.new(0, 0.25, 0), Drag = 1.8, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-14, 14),
				})
				burst:Emit(math.floor(40 * k + 0.5))
				if near then sound(SND.Explosion, land, 0.2, 2.4, 0.5, 160) end
			end
			e.Enabled = true
			-- (the canisters: the cloud grows slowly from the back deck as the smoke pours out)
			if kind == "BDSh" then
				e.Rate = 4 * k
				local src = anchorAt(from, life + 10)
				local jet = emitter(src, {
					Texture = TEX_SMOKE, LightInfluence = 1, Color = ColorSequence.new(Color3.fromRGB(226, 224, 218)),
					Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8), NumberSequenceKeypoint.new(1, R * 1.2) }),
					Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.6, 0.35), NumberSequenceKeypoint.new(1, 1) }),
					Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(2, 4), SpreadAngle = Vector2.new(25, 25),
					Acceleration = WIND + Vector3.new(0, 0.4, 0), Drag = 0.7, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-10, 10),
					Rate = 9,
				})
				src.CFrame = CFrame.lookAt(from, from + Vector3.new(0, 1, 0)); jet.Enabled = true
				-- (the canisters ride on the tank: the jet follows it while they burn)
				local rel = model and model.PrimaryPart and model.PrimaryPart.CFrame:ToObjectSpace(CFrame.new(from))
				local t0 = os.clock()
				local conn
				conn = game:GetService("RunService").Heartbeat:Connect(function()
					if os.clock() - t0 > hold or not src.Parent then conn:Disconnect(); jet.Enabled = false return end
					if rel and model.PrimaryPart then src.CFrame = CFrame.lookAt((model.PrimaryPart.CFrame * rel).Position, (model.PrimaryPart.CFrame * rel).Position + Vector3.yAxis) end
				end)
				task.delay(grow, function() e.Rate = 11 * k end)
			end
			task.delay(hold, function() e.Enabled = false end)
		end)
	end
end
Fx.OnClientEvent:Connect(function(kind, ...)
	local h = H[kind]
	if h then
		local ok, err = pcall(h, ...)
		if not ok then warn("[FX] " .. kind .. ": " .. tostring(err)) end
	end
end)
