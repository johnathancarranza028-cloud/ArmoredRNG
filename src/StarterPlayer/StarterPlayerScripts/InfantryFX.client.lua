--[[
	InfantryFX - a sub-machine gun's burst on screen (Coder, 15 Dec 2026). The server sends ONE Fx "Burst" a burst
	(SessionKit.InfantryRoles: from, to, rounds, gap between rounds, "Body" | "Miss" | "Spark"); this draws each
	round at the gun's own rate: a muzzle flash, a faint streak, the report (a pistol round: lighter and sharper than
	a rifle's) and where it lands - dust, or sparks off armour. CombatFX ignores the kind; this script handles only it.
	Cheap: one shared flash rig (emitted particles keep their own place), one streak part a round (gone in < 0.1 s),
	nothing at all past 300 studs from the camera.
]]
local Fx = game.ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Fx")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
local REPORT = "rbxassetid://98063753863205"   -- (CombatFX's rifle report, pitched up for a pistol-calibre round)
local FAR = 300

local folder = Instance.new("Folder"); folder.Name = "InfantryFX"; folder.Parent = workspace
local function E(parent, props) local e = Instance.new("ParticleEmitter"); e.Enabled = false; for k, v in props do e[k] = v end; e.Parent = parent; return e end
local rig
local function getRig()
	if rig and rig.Part.Parent then return rig end
	local p = Instance.new("Part"); p.Name = "BurstRig"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.Transparency = 1; p.Size = Vector3.one * 0.1; p.Parent = folder
	local a = Instance.new("Attachment"); a.Parent = p
	local b = Instance.new("Attachment"); b.Parent = p
	rig = { Part = p, At = a, Hit = b,
		Star = E(a, { Texture = TEX_SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 228, 160), Color3.fromRGB(255, 150, 60)),
			Size = NumberSequence.new(0.26, 0.08), Lifetime = NumberRange.new(0.03, 0.045), Speed = NumberRange.new(0),
			LightEmission = 1, LightInfluence = 0, Rotation = NumberRange.new(0, 360), ZOffset = 0.2 }),
		Tongue = E(a, { Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 120, 40)),
			Size = NumberSequence.new(0.13, 0.02), Lifetime = NumberRange.new(0.03, 0.05), Speed = NumberRange.new(7, 10),
			SpreadAngle = Vector2.new(8, 8), EmissionDirection = Enum.NormalId.Front, LightEmission = 1, LightInfluence = 0, Drag = 8 }),
		Wisp = E(a, { Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(196, 192, 184)),
			Size = NumberSequence.new(0.1, 0.55), Transparency = NumberSequence.new(0.75, 1), Lifetime = NumberRange.new(0.4, 0.8),
			Speed = NumberRange.new(0.8, 2), SpreadAngle = Vector2.new(25, 25), EmissionDirection = Enum.NormalId.Front, Drag = 3,
			Acceleration = Vector3.new(0, 1, 0), LightInfluence = 0.8, Rotation = NumberRange.new(0, 360) }),
		Dust = E(b, { Texture = TEX_SMOKE, Color = ColorSequence.new(Color3.fromRGB(150, 138, 116)),
			Size = NumberSequence.new(0.2, 0.7), Transparency = NumberSequence.new(0.45, 1), Lifetime = NumberRange.new(0.4, 0.8),
			Speed = NumberRange.new(2, 5), SpreadAngle = Vector2.new(30, 30), EmissionDirection = Enum.NormalId.Front, Drag = 3,
			Acceleration = Vector3.new(0, -4, 0), LightInfluence = 0.7 }),
		Spark = E(b, { Texture = TEX_SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 200, 120)), LightEmission = 1,
			Size = NumberSequence.new(0.14, 0), Lifetime = NumberRange.new(0.12, 0.3), Speed = NumberRange.new(8, 18),
			SpreadAngle = Vector2.new(50, 50), EmissionDirection = Enum.NormalId.Front, Acceleration = Vector3.new(0, -30, 0) }),
		Light = (function() local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(255, 190, 110); l.Range = 6; l.Brightness = 0; l.Parent = a; return l end)(),
		Clock = 0,
	}
	return rig
end
local function report(pos)
	local s = Instance.new("Sound"); s.SoundId = REPORT; s.Volume = 0.3; s.PlaybackSpeed = 1.4 + math.random() * 0.12
	s.RollOffMinDistance = 10; s.RollOffMaxDistance = 250; s:SetAttribute("SndCat", "Bullets")   -- (AudioMix: the Bullets slider)
	local a = Instance.new("Attachment"); a.WorldPosition = pos; a.Parent = workspace.Terrain
	s.Parent = a; s:Play()
	Debris:AddItem(a, 1.5)
end
local function streak(from, to)
	local d = to - from
	local dist = d.Magnitude
	if dist < 1 then return end
	local dir = d / dist
	local l = math.min(1.1, dist)
	local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Material = Enum.Material.Neon; p.Color = Color3.fromRGB(255, 236, 205); p.Transparency = 0.5
	p.Size = Vector3.new(0.035, 0.035, l); p.CFrame = CFrame.lookAt(from + dir * l / 2, to); p.Parent = folder
	local t = dist / 550
	TweenService:Create(p, TweenInfo.new(t, Enum.EasingStyle.Linear), { CFrame = CFrame.lookAt(to - dir * l / 2, to + dir) }):Play()
	Debris:AddItem(p, t + 0.05)
end
local function round(from, to, landKind, last)
	local R = getRig()
	local d = to - from
	local dir = d.Magnitude > 0.01 and d.Unit or Vector3.zAxis
	R.At.WorldCFrame = CFrame.lookAt(from, from + dir)
	R.Star:Emit(1); R.Tongue:Emit(2)
	if last or math.random() < 0.3 then R.Wisp:Emit(1) end
	R.Light.Brightness = 1.3
	local c = os.clock(); R.Clock = c
	task.delay(0.035, function() if R.Clock == c then R.Light.Brightness = 0 end end)
	report(from)
	streak(from, to)
	task.delay(d.Magnitude / 550, function()
		if not R.Part.Parent then return end
		R.Hit.WorldCFrame = CFrame.lookAt(to, to - dir)
		if landKind == "Spark" then R.Spark:Emit(3) elseif landKind ~= "Body" or math.random() < 0.5 then R.Dust:Emit(2) end
	end)
end
-- from, to: Vector3; n rounds, gap s between them; kind: "Body" (the burst hit him) | "Miss" | "Spark" (on armour)
Fx.OnClientEvent:Connect(function(kind, from, to, n, gap, hit)
	if kind ~= "Burst" then return end
	if typeof(from) ~= "Vector3" or typeof(to) ~= "Vector3" then return end
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - from).Magnitude > FAR then return end
	n = math.clamp(math.floor(tonumber(n) or 3), 1, 8)
	gap = math.clamp(tonumber(gap) or 0.1, 0.04, 0.2)
	-- (the rounds walk: the first ones off the mark, climbing with the muzzle; on a hit the last ones land on him)
	local dist = (to - from).Magnitude
	local spread = math.clamp(dist * 0.06, 0.4, 1.6)
	for i = 1, n do
		task.delay((i - 1) * gap, function()
			local on = hit ~= "Miss" and i >= n - 1
			local at = on and to or to + Vector3.new((math.random() - 0.5) * 2 * spread, (math.random() - 0.3) * spread + i * 0.08, (math.random() - 0.5) * 2 * spread)
			round(from, at, on and hit or "Miss", i == n)
		end)
	end
end)
