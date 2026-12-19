--[[
	MortarScreenFX - what the player sees and hears of the free off-map mortar smoke call (First Fight round 5,
	owner 6 Dec 2026). The server (SessionKit.MortarSmoke) sends ONE Fx "MortarScreen" per call with the whole
	timeline; everything here is scheduled from it, against the server clock, so every party member sees the same
	screen at the same moment, and the wall is built from the same sections the server's blocking clouds use.

	plan = { Id, Look = "WP" | "Acid", T0 (server time), Grow, Opaque, Fade, Rise, R, Wind (studs/s), From (the
	         mortars, behind camp), TopUp?, Shots = { {L launch, T impact, P ground, S section, Cap?} },
	         Sections = { {A, B (x along the line), Z, Y, First, Last, Stop, Cap?} } }

	The two looks (Historian, round 5):
	  WP   (Kursk, Soviet 82 mm D-832): a burst of burning phosphorus spraying out on white streamers, a pure white
	        cloud in a fraction of a second, rising fast in ragged pillars; the grass smoulders a while after.
	  Acid (Vienna, German 8 cm Wgr 34 Nb): no flash, no sparks - a small crack, a spurt of dark wet earth, then a
	        grey-white fog welling up out of the crater for several seconds, lying low and wide.
	Sound (Sound Designer pass, 6 Dec 2026 - every sample measured with an AudioAnalyzer, levels set from the measurements):
	  launch - a ripple of hollow tube thumps far behind camp, one per tube, spread left to right like the real line of
	           tubes (the Soviet company's 2 platoons of 3; the German 4 tubes); the GrW 34 a shade higher (shorter tube);
	  flight - silence, then for some bombs a soft hissing swell of under a second that peaks as the bomb lands;
	  burst  - a small charge in earth, then the earth falling back: about half an HE shell's level, and short;
	           Kursk adds the sizzle of burning phosphorus for 3-4.5 s; Vienna a wet thud into mud and a low fog hiss.
	Far bursts arrive a little late and duller (air), and a voice budget keeps 12-14 bursts from smearing the battle.
	Budget: everything event-driven; the only per-frame work is the falling bombs and the streamers (about a second
	each, one shared connection). Phone, console, Low and Potato get fewer, larger particles - never a thinner wall:
	the server blocks sight through it either way. The wall's emitters carry SBKeep, so SmokeBudget never culls them.
Looks (VFX pass, 6 Dec 2026): textures already in the game only. WP: a white-hot flash, ember-textured burning specks,
  Trail streamers (no particles) with spark heads close up, a dense cauliflower-white bloom, then per-bomb pillars that
  climb, lean downwind and burn out at their own times (a torn top); burning lumps smoulder where the streamers land.
  Acid: a dark spurt and clods, a grey fog welling out flat (negative Squash), long low banks. Both: one wall puff per
  bomb (a body plus a 2-particle dense core that keeps it solid on phones), a flat scorch / wet-earth blot for 12-15 s.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local UIS = game:GetService("UserInputService")
local Fx = game.ReplicatedStorage:WaitForChild("Combat"):WaitForChild("Fx")
local player = Players.LocalPlayer

local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local AudioMix = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("AudioMix"))
local ContentProvider = game:GetService("ContentProvider")
-- Every sample is from the free Roblox library (Pro Sound Effects, licensed by Roblox for experiences) or already in
-- the game. Pk = the sample's measured peak RMS (AudioAnalyzer), so a call asks for a LEVEL and gets the same
-- loudness whichever variant is picked; At = where the hit starts in the file; Peak = where a swell peaks.
local function A(id) return "rbxassetid://" .. id end
local SND = {
	-- the tube: "Explosion, Mortar Blasts, Oxyacetylene Gas" - a hollow gas-mortar whump (200-300 Hz), two takes a file
	Thump = { { Id = A(9114361763), At = 0, Pk = 0.52 }, { Id = A(9114361763), At = 1.36, Pk = 0.59 },
		{ Id = A(9114361755), At = 0, Pk = 0.64 }, { Id = A(9114361755), At = 1.52, Pk = 0.67 } },
	-- under it, the bomb leaving the tube: only the metal "tonk" of "Mortar Launches" (cut before its whistle)
	Tonk = { { Id = A(9125698551), At = 0.95, Pk = 0.19 }, { Id = A(9125698572), At = 0.61, Pk = 0.24 } },
	-- the last moment of the fall: "Searing Bursts, hissing pass bys" - takes that swell to a peak (Peak, s into the file)
	Rush = { { Id = A(9118884766), Peak = 1.38, Pk = 0.28 }, { Id = A(9118884760), Peak = 1.08, Pk = 0.11 },
		{ Id = A(9118884760), Peak = 1.95, Pk = 0.15 }, { Id = A(9118884788), Peak = 1.18, Pk = 0.16 }, { Id = A(9118884788), Peak = 3.08, Pk = 0.12 } },
	-- the burst: "Dirt Explosion, sharp bang, fallout" (a small charge in earth, then the earth coming down) and
	-- "Small Explosion" (a short pop; earth added by Clods). Not the game's HE blast: the burster is 66 g
	Crack = { { Id = A(9114086405), At = 0, Pk = 0.34 }, { Id = A(9114086424), At = 0, Pk = 0.33 }, { Id = A(9119236749), At = 0, Pk = 0.13, Clods = true } },
	-- the 3.5 kg bomb's weight going into the ground (cinder block into dirt, sand impact, body fall on dirt)
	Thud = { { Id = A(9113806729), At = 0.12, Pk = 0.36 }, { Id = A(9118767941), At = 0.48, Pk = 0.36 }, { Id = A(9113469691), At = 0.48, Pk = 0.70 } },
	-- Vienna: wet mud ("Cake, wet splats", pitched well down)
	Wet = { { Id = A(9113663393), At = 0, Pk = 0.13 } },
	Clods = { { Id = A(101987590284828), At = 0, Pk = 0.18 }, { Id = A(72423161893546), At = 0, Pk = 0.29 }, { Id = A(74179101862675), At = 0, Pk = 0.32 } }, -- (CombatFX soft impacts)
	-- Kursk: burning phosphorus - "Fireworks, small pinwheel, sparks" pitched down to a fierce sputtering sizzle
	Fizz = { { Id = A(9114447277), From = 0.8, To = 9.0, Pk = 0.05 }, { Id = A(9114447275), From = 0.7, To = 7.2, Pk = 0.055 } },
	-- Vienna: the acid fog welling up - "Medium Pressure Air Release", the steady part only, pitched to a soft hiss
	Hiss = { { Id = A(9116495722), From = 0.4, To = 3.1, Pk = 0.025 }, { Id = A(9116495977), From = 0.4, To = 3.1, Pk = 0.028 },
		{ Id = A(9116496074), From = 0.4, To = 3.1, Pk = 0.025 } },
}
-- per side: the 82-BM-37 (1.22 m tube) and the GrW 34 (1.14 m tube) are near twins - only a shade apart
local SFX = {
	WP = { Thump = 0.86, Tonk = 0.72, ThumpLvl = 0.07, Crack = 0.84, CrackLvl = 0.09, Thud = 0.72 },
	Acid = { Thump = 0.90, Tonk = 0.76, ThumpLvl = 0.065, Crack = 0.80, CrackLvl = 0.075, Thud = 0.62 },
}
task.spawn(function()
	-- (load them before the first call, or the first thumps play late or not at all)
	local list, seen = {}, {}
	for _, set in SND do
		for _, smp in set do
			if not seen[smp.Id] then seen[smp.Id] = true; local s = Instance.new("Sound"); s.SoundId = smp.Id; table.insert(list, s) end
		end
	end
	pcall(function() ContentProvider:PreloadAsync(list) end)
	for _, s in list do s:Destroy() end
end)

local folder = Instance.new("Folder"); folder.Name = "MortarScreenFX"; folder.Parent = workspace
local LN2 = math.log(2)
local NS, NK = NumberSequence.new, NumberSequenceKeypoint.new
local CS, CK = ColorSequence.new, ColorSequenceKeypoint.new

-- ---------- helpers ----------
local function anchor(pos: Vector3, life: number, size: Vector3?)
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Transparency = 1; p.Size = size or Vector3.new(0.2, 0.2, 0.2); p.CFrame = CFrame.new(pos); p.Parent = folder
	-- (not Debris: it keeps only 1000 items and throws the OLDEST out first, so in a busy battle a wall puff meant to
	--  last a minute was destroyed after 20-30 s while still burning. An own timer holds it for its full life)
	task.delay(life, function() if p.Parent then p:Destroy() end end)
	return p
end
local function emitter(parent, props, keep)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	if keep then e:SetAttribute("SBKeep", true) end   -- (SmokeBudget leaves the wall alone: it is cover)
	if props.Squash then
		-- (a squashed puff must stay upright: rotated, a flat bank turns into a spike)
		props.Rotation = NumberRange.new(-12, 12); props.RotSpeed = NumberRange.new(-2, 2)
	end
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end
local function camPos() local c = workspace.CurrentCamera; return c and c.CFrame.Position or Vector3.zero end
-- the voice budget: 12-14 bursts in ~10 s must not smear into one roar or crowd out the guns. Bursts and launches
-- always play; the thud / mud / earth layers, the rush and the long fizz-hiss beds give way first.
local live, beds, maxV = 0, 0, 14
local function room(kind)
	if kind == "key" then return live < maxV end
	if kind == "bed" then return live < maxV - 2 and beds < (maxV > 10 and 4 or 3) end
	if kind == "rush" then return live < maxV - 4 end
	return live < maxV - 3
end
local lastPick = {}
local function pick(set)
	-- (never the same take twice running)
	local i = math.random(#set)
	if #set > 1 and set[i] == lastPick[set] then i = i % #set + 1 end
	lastPick[set] = set[i]
	return set[i]
end
-- smp = a SND entry; level = the loudness wanted at the source (sample peak RMS x Volume); o: Stop (s it plays),
-- Delay, At (file position), FadeIn, FadeOut, Min / Max (rolloff), Hi / Mid / Lo (EQ dB), Far (false: no air
-- loss - the thump is placed at a fixed distance and carries its own), Kind (voice budget)
local function sound(smp, pos, level, pitch, o)
	o = o or {}
	local kind = o.Kind or "body"
	if not room(kind) then return end
	local stop = o.Stop or 1.5
	local delay = o.Delay or 0
	live += 1
	if kind == "bed" then beds += 1 end
	local a = anchor(pos, delay + stop + 1)
	local s = Instance.new("Sound"); s.SoundId = smp.Id; s.PlaybackSpeed = pitch
	-- (the script runs its own volume: Settings "Explosions & bombs" x master, read now; SndSelf keeps MenuClient off it)
	local vol = math.min(3, level / (smp.Pk or 0.25)) * AudioMix.Get("Explosions")
	s.Volume = o.FadeIn and 0 or vol
	s:SetAttribute("SndCat", "Explosions"); s:SetAttribute("SndSelf", true)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = o.Min or 12; s.RollOffMaxDistance = o.Max or 450
	-- air: past ~70 studs the top end goes (far-off bursts sound far off)
	local hi, mid = o.Hi or 0, o.Mid or 0
	if o.Far ~= false then
		local x = math.clamp(((camPos() - pos).Magnitude - 70) / 25, 0, 12)
		hi += x; mid += x * 0.35
	end
	if hi > 0 or mid > 0 or o.Lo then
		local eq = Instance.new("EqualizerSoundEffect"); eq.HighGain = -hi; eq.MidGain = -mid; eq.LowGain = o.Lo or 0; eq.Parent = s
	end
	s.Parent = a
	local function done()
		live -= 1
		if kind == "bed" then beds -= 1 end
		if s.Parent then s:Stop() end
	end
	task.delay(delay, function()
		if not s.Parent then done() return end
		s.TimePosition = o.At or smp.At or 0
		s:Play()
		if o.FadeIn then TweenService:Create(s, TweenInfo.new(o.FadeIn, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Volume = vol }):Play() end
		-- (a fade out instead of a hard cut)
		local fo = math.min(o.FadeOut or 0.15, stop * 0.6)
		task.delay(math.max(0, stop - fo), function() if s.Parent then TweenService:Create(s, TweenInfo.new(fo), { Volume = 0 }):Play() end end)
		task.delay(stop, done)
	end)
	return s
end
-- phones, consoles, Low and Potato: fewer particles (each a little bigger so the wall stays as opaque)
local function quality()
	local light = false
	pcall(function() light = GuiService:IsTenFootInterface() end)
	if UIS.TouchEnabled and not UIS.KeyboardEnabled then light = true end
	if workspace:GetAttribute("ForceConsolePerf") or workspace:GetAttribute("ForceMobile") then light = true end
	local q = light and 0.5 or 1
	local pg = player and player:FindFirstChild("PlayerGui")
	local g = pg and pg:FindFirstChild("Garage")
	if g and g:GetAttribute("Potato") then q = math.min(q, 0.4) elseif g and g:GetAttribute("Detail") == "Low" then q = math.min(q, 0.55) end
	return q
end

-- ---------- movers: falling bombs and phosphorus streamers share one connection, alive only while needed ----------
local movers, moverConn = {}, nil
local function step()
	local now = os.clock()
	for i = #movers, 1, -1 do
		local m = movers[i]
		local t = now - m.T0
		if t >= m.Dur or not m.Part.Parent then
			table.remove(movers, i)
			if m.Done then pcall(m.Done) end
		else
			m.Part.CFrame = m.At(t)
		end
	end
	if #movers == 0 and moverConn then moverConn:Disconnect(); moverConn = nil end
end
local function addMover(part, dur, at, done)
	table.insert(movers, { Part = part, T0 = os.clock(), Dur = dur, At = at, Done = done })
	if not moverConn then moverConn = RunService.RenderStepped:Connect(step) end
end

-- ---------- the looks (VFX pass, 6 Dec 2026) ----------
-- Every texture is already in the game: Roblox built-ins, or assets the place already uses (nothing new uploaded)
local TEX_BILLOW = "rbxassetid://242445104"   -- dense cauliflower billows (the aircraft contrails): WP's pure white cloud
local TEX_RAGGED = "rbxassetid://241594419"   -- a billow with a torn edge (CutsceneTigerII): the ragged pillar tops
local TEX_FOG = "rbxassetid://254711773"      -- a soft, shaded cloud (the aircraft landing dust): the acid fog banks
local TEX_DARK = "rbxasset://textures/particles/explosion01_smoke_main.dds" -- a dark, dense puff: wet earth, scorch
local TEX_EMBER = "rbxasset://textures/particles/fire_sparks_main.dds"     -- scattered specks: burning phosphorus, clods
local TEX_TRAIL = "rbxassetid://4728233934"   -- the soft smoke ribbon (the Flak 88's muzzle trail): the WP streamers
task.spawn(function()
	pcall(function() ContentProvider:PreloadAsync({ TEX_BILLOW, TEX_RAGGED, TEX_FOG, TEX_DARK, TEX_EMBER, TEX_TRAIL, TEX_SMOKE, TEX_SPARK }) end)
end)

local LOOK = {
	WP = {
		-- "very pure white": near-white with a touch of self-light so the shaded side stays white; never additive
		-- (additive smoke reads as glow, not phosphorus smoke)
		Core = Color3.fromRGB(255, 255, 253), Edge = Color3.fromRGB(233, 234, 232), Shade = Color3.fromRGB(216, 218, 218),
		Emission = 0.05, Influence = 0.9, Tex = TEX_BILLOW, TexTop = TEX_RAGGED, Squash = 0,
		Scorch = Color3.fromRGB(22, 20, 18),        -- dry July grass burnt black
		Body = Color3.fromRGB(92, 96, 90),          -- D-832: grey body (the black band is too small to see at this size)
		Drag = 0.8, Thump = 0.78,
	},
	Acid = {
		-- grey-white with the faintest sulphur cast, lit only by the overcast (no self-light): a cold, acrid fog that
		-- lies low and flat (Squash < 0: wider than tall)
		Core = Color3.fromRGB(184, 186, 181), Edge = Color3.fromRGB(164, 166, 163), Shade = Color3.fromRGB(128, 130, 126),
		Emission = 0, Influence = 1, Tex = TEX_FOG, TexTop = TEX_FOG, Squash = -0.55,
		Scorch = Color3.fromRGB(34, 29, 24),        -- the wet black earth the bomb threw out
		Body = Color3.fromRGB(96, 44, 38),          -- Wgr 34 Nb: maroon body
		Drag = 1.4, Thump = 0.9,
	},
}
local TOP = Enum.NormalId.Top
local function off(e)
	-- (switch an emitter off for good: SmokeBudget switches back on one that it had culled, unless SBOff is cleared)
	if e and e.Parent then e:SetAttribute("SBOff", nil); e.Enabled = false end
end
local groundRp = RaycastParams.new()
groundRp.FilterType = Enum.RaycastFilterType.Exclude
groundRp.IgnoreWater = true
local function groundAt(x: number, z: number, y: number)
	-- (where a burning lump comes down: the real ground near the impact height, not a tank or the smoke's own parts)
	local ex = { folder }
	local sq = workspace:FindFirstChild("Squads"); if sq then table.insert(ex, sq) end
	for _, pl in Players:GetPlayers() do if pl.Character then table.insert(ex, pl.Character) end end
	groundRp.FilterDescendantsInstances = ex
	local h = workspace:Raycast(Vector3.new(x, y + 8, z), Vector3.new(0, -20, 0), groundRp)
	return h and Vector3.new(x, h.Position.Y, z) or Vector3.new(x, y, z)
end

-- the bomb's last moment: a short dark shape dropping almost straight down (mortar bombs are no tracers)
local function bombFall(P: Vector3, from: Vector3, L)
	local back = Vector3.new(from.X - P.X, 0, from.Z - P.Z)
	back = back.Magnitude > 1 and back.Unit or Vector3.new(0, 0, 1)
	local start = P + back * 5 + Vector3.new(0, 28, 0)
	local b = Instance.new("Part")
	b.Shape = Enum.PartType.Cylinder; b.Size = Vector3.new(1.0, 0.36, 0.36)
	b.Anchored = true; b.CanCollide = false; b.CanQuery = false; b.CanTouch = false; b.CastShadow = false
	b.Material = Enum.Material.Metal; b.Color = L.Body; b.CFrame = CFrame.new(start); b.Parent = folder
	Debris:AddItem(b, 2)
	local dir = (P - start).Unit
	local rot = CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(0, math.rad(90), 0)
	addMover(b, 0.45, function(t)
		local k = t / 0.45
		return CFrame.new(start:Lerp(P, k * k * 0.35 + k * 0.65)) * rot
	end, function() b:Destroy() end)
end

-- where a bomb bursts, the ground stays marked for 12-15 s: WP chars the dry July grass black, the acid bomb leaves a
-- dark wet splash of mud. Two soft blots lying flat on the ground (no decal, no hard edge), one particle each
local function scorch(P: Vector3, R: number, L)
	local life = 12 + math.random() * 3
	local a = anchor(P + Vector3.new(0, 0.15, 0), life + 1)
	local e = emitter(a, {
		Texture = TEX_DARK, LightInfluence = 1, LightEmission = 0, Color = CS(L.Scorch),
		Orientation = Enum.ParticleOrientation.VelocityPerpendicular, EmissionDirection = TOP,
		Speed = NumberRange.new(0.01), SpreadAngle = Vector2.zero, Drag = 0,
		Size = NS({ NK(0, R * 0.25), NK(0.02, R * 0.55), NK(1, R * 0.62) }),
		Transparency = NS({ NK(0, 0.05), NK(0.75, 0.2), NK(1, 1) }),
		Lifetime = NumberRange.new(life - 1, life), Rotation = NumberRange.new(0, 360),
	})
	e:Emit(2)
end

-- Kursk: a lump of phosphorus that came down on the grass and keeps burning: a thread of smoke and a red glint
-- (the burning bits land where the streamers end, so the patches sit in a ragged ring round each burst)
local smoulders = 0
local function smoulder(P: Vector3, q: number, W: Vector3)
	if smoulders >= math.floor(10 * q + 0.5) then return end
	smoulders += 1
	local life = 10 + math.random() * 5
	local a = anchor(P + Vector3.new(0, 0.2, 0), life + 4, Vector3.new(1.2, 0.2, 1.2))
	local wisp = emitter(a, {
		Texture = TEX_SMOKE, LightInfluence = 1, Color = CS(Color3.fromRGB(222, 220, 214), Color3.fromRGB(168, 166, 162)),
		Size = NS({ NK(0, 0.4), NK(1, 2.6) }), Transparency = NS({ NK(0, 0.45), NK(1, 1) }),
		Lifetime = NumberRange.new(1.8, 2.6), Speed = NumberRange.new(0.6, 1.2), Rate = 1.6, EmissionDirection = TOP,
		Shape = Enum.ParticleEmitterShape.Box, Acceleration = W * 2 + Vector3.new(0, 1.4, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-25, 25),
	})
	local glow = emitter(a, {
		Texture = TEX_EMBER, LightEmission = 1, LightInfluence = 0,
		Color = CS(Color3.fromRGB(255, 200, 120), Color3.fromRGB(255, 90, 30)),
		Size = NS({ NK(0, 0.55), NK(1, 0.2) }), Transparency = NS({ NK(0, 0.15), NK(1, 1) }),
		Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(0.2, 1.2), SpreadAngle = Vector2.new(50, 50), Rate = 2.5,
		Shape = Enum.ParticleEmitterShape.Box, Acceleration = Vector3.new(0, 1.5, 0), Rotation = NumberRange.new(0, 360),
	})
	wisp.Enabled = true; glow.Enabled = true
	task.delay(life * 0.6, function() if glow.Parent then glow.Rate = 1 end end)
	task.delay(life, function() off(wisp); off(glow); smoulders -= 1 end)
end

-- Kursk: the burst - a white-hot flash, burning phosphorus flung out in a spray of specks, and the big lumps arcing
-- out on white smoke streamers (the WP "willow"). The streamers are Trails (ribbons: no particles); only a lump
-- seen close carries a spark head
local function wpBurst(P: Vector3, q: number, R: number, plan, L, near: boolean)
	local hub = anchor(P + Vector3.new(0, 1, 0), 6)
	if near then
		local pl = Instance.new("PointLight"); pl.Color = Color3.fromRGB(255, 240, 215); pl.Brightness = 6; pl.Range = 22; pl.Shadows = false; pl.Parent = hub
		TweenService:Create(pl, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()
		Debris:AddItem(pl, 0.4)
	end
	-- the white-hot heart, gone in a fifth of a second (66 g of burster: no fireball)
	local flash = emitter(hub, {
		Texture = TEX_SMOKE, LightEmission = 1, LightInfluence = 0, Color = CS(Color3.fromRGB(255, 248, 228)),
		Size = NS({ NK(0, 2), NK(1, R * 0.7) }), Transparency = NS({ NK(0, 0.05), NK(1, 1) }),
		Lifetime = NumberRange.new(0.14, 0.2), Speed = NumberRange.new(0), Rotation = NumberRange.new(0, 360),
	})
	flash:Emit(2)
	-- burning phosphorus specks thrown out, white-hot, reddening as they fall
	local spray = emitter(hub, {
		Texture = TEX_EMBER, LightEmission = 1, LightInfluence = 0,
		Color = CS({ CK(0, Color3.fromRGB(255, 255, 245)), CK(0.35, Color3.fromRGB(255, 226, 170)), CK(1, Color3.fromRGB(255, 140, 60)) }),
		Size = NS({ NK(0, 1.8), NK(1, 0.7) }), Transparency = NS({ NK(0, 0), NK(0.6, 0.15), NK(1, 1) }),
		Lifetime = NumberRange.new(0.5, 1.0), Speed = NumberRange.new(16, 30), SpreadAngle = Vector2.new(75, 75),
		EmissionDirection = TOP, Acceleration = Vector3.new(0, -32, 0), Drag = 1.6,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-200, 200),
	})
	spray:Emit(math.max(5, math.floor(12 * q + 0.5)))
	local n = q < 1 and 3 or 5
	local G = 34
	local leave = near and 2 or 0
	for k = 1, n do
		local az = (k / n + math.random() * 0.15) * math.pi * 2
		local el = math.rad(40 + math.random() * 30)
		local sp = 15 + math.random() * 10
		local v0 = Vector3.new(math.cos(az) * math.cos(el), math.sin(el), math.sin(az) * math.cos(el)) * sp
		local dur = 2 * v0.Y / G * (0.9 + math.random() * 0.08)   -- (back down to the ground)
		local P0 = P + Vector3.new(0, 0.4, 0)
		local s = Instance.new("Part")
		s.Size = Vector3.new(0.2, 0.2, 0.2); s.Transparency = 1
		s.Anchored = true; s.CanCollide = false; s.CanQuery = false; s.CanTouch = false; s.CastShadow = false
		s.CFrame = CFrame.new(P0); s.Parent = folder
		Debris:AddItem(s, dur + 4)
		local a0 = Instance.new("Attachment"); a0.Position = Vector3.new(0, 0.55, 0); a0.Parent = s
		local a1 = Instance.new("Attachment"); a1.Position = Vector3.new(0, -0.55, 0); a1.Parent = s
		local tr = Instance.new("Trail")
		-- (the billow texture repeated along the ribbon: a rope of white puffs, soft at the sides, not a tube)
		tr.Texture = TEX_BILLOW; tr.TextureMode = Enum.TextureMode.Wrap; tr.TextureLength = 3.2; tr.FaceCamera = true
		tr.Lifetime = 2.4 + math.random() * 0.8; tr.MinLength = 0.2
		-- (the smoke swells as it ages: thin at the burning lump, a fat white rope behind)
		tr.WidthScale = NS({ NK(0, 0.6), NK(0.12, 1.8), NK(1, 4.5) })
		tr.Transparency = NS({ NK(0, 0.05), NK(0.35, 0.12), NK(0.8, 0.55), NK(1, 1) })
		tr.Color = CS(L.Core); tr.LightEmission = 0.04; tr.LightInfluence = 0.9
		tr.Attachment0 = a0; tr.Attachment1 = a1; tr.Parent = s
		local head
		if near then
			head = emitter(s, {
				Texture = TEX_SPARK, LightEmission = 1, LightInfluence = 0,
				Color = CS(Color3.fromRGB(255, 252, 235), Color3.fromRGB(255, 170, 90)),
				Size = NS({ NK(0, 1.1), NK(1, 0.2) }), Transparency = NS({ NK(0, 0), NK(1, 1) }),
				Lifetime = NumberRange.new(0.12, 0.28), Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180), Rate = 26,
			})
			head.Enabled = true
		end
		local land = P0 + v0 * dur + Vector3.new(0, -0.5 * G * dur * dur, 0)
		local burns = k <= leave
		addMover(s, dur, function(t) return CFrame.new(P0 + v0 * t + Vector3.new(0, -0.5 * G * t * t, 0)) end, function()
			off(head)
			if burns then smoulder(groundAt(land.X, land.Z, P.Y), q, plan.Wind) end
		end)
	end
end

-- Kursk: the white cloud there in a fraction of a second (a ball, a jet thrown up, a ring rolling out low), then a
-- pillar of hot phosphorus smoke climbing from the burning bits for most of the screen's life. The pillar leans
-- downwind as it rises (the wind is stronger up there) and its top is torn
local function wpBloom(P: Vector3, q: number, R: number, plan, L)
	local life = plan.Opaque * (0.55 + math.random() * 0.35)   -- (each pillar burns out at its own time: a ragged top)
	local a = anchor(P + Vector3.new(0, 2.5, 0), life + 14, Vector3.new(1.5, 0.4, 1.5))
	local big = q < 1 and (1 / q) ^ 0.5 or 1
	local W = plan.Wind
	local col = CS({ CK(0, L.Core), CK(0.6, L.Core), CK(1, L.Edge) })
	local ball = emitter(a, {
		Texture = L.Tex, LightInfluence = L.Influence, LightEmission = L.Emission, Color = col,
		Size = NS({ NK(0, R * 0.35), NK(0.04, R * 0.8), NK(1, R * 1.15) }),
		Transparency = NS({ NK(0, 0), NK(0.7, 0.1), NK(1, 1) }),
		Lifetime = NumberRange.new(4, 6), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(60, 60), EmissionDirection = TOP,
		Drag = 2, Acceleration = W * 2 * LN2 + Vector3.new(0, 0.6, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-15, 15),
	})
	ball:Emit(math.max(1, math.floor(2 * q + 0.5)))
	local jet = emitter(a, {
		Texture = L.Tex, LightInfluence = L.Influence, LightEmission = L.Emission, Color = col,
		Size = NS({ NK(0, 1.5), NK(0.12, R * 0.6), NK(1, R * 1.1) }), Squash = NS(0.2),
		Transparency = NS({ NK(0, 0), NK(0.6, 0.08), NK(0.85, 0.5), NK(1, 1) }),
		Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(14, 22), SpreadAngle = Vector2.new(14, 14),
		EmissionDirection = TOP, Drag = 2.4, Acceleration = W * 2.4 * LN2 + Vector3.new(0, 0.6 * plan.Rise, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12),
	})
	jet:Emit(math.max(2, math.floor(3 * q + 0.5)))
	local ring = emitter(a, {
		-- (soft and a little flattened: it rolls out low, where a dense quad cut by the ground would show an edge)
		Texture = TEX_SMOKE, LightInfluence = L.Influence, LightEmission = L.Emission, Color = col, Squash = NS(-0.3),
		Size = NS({ NK(0, R * 0.3), NK(0.25, R * 0.65), NK(1, R * 1.0) }),
		Transparency = NS({ NK(0, 0.05), NK(0.6, 0.1), NK(0.88, 0.5), NK(1, 1) }),
		Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(R * 0.9, R * 1.6), SpreadAngle = Vector2.new(68, 68),
		EmissionDirection = TOP, Drag = 3.2, Acceleration = W * 3.2 * LN2 + Vector3.new(0, 0.5 * plan.Rise, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-10, 10),
	})
	ring:Emit(math.max(2, math.floor(4 * q + 0.5)))
	-- (some bombs throw up a tall column, some a short one: the top of the screen is torn, not a hedge)
	local strong = math.random() < 0.55
	local rise = strong and 3.2 or 1.7
	local pillar = emitter(a, {
		Texture = strong and L.Tex or L.TexTop, LightInfluence = L.Influence, LightEmission = L.Emission, Color = col,
		Size = NS({ NK(0, R * 0.5 * big), NK(0.3, R * 0.8 * big), NK(1, R * 1.25 * big) }),
		Squash = NS({ NK(0, 0.15), NK(1, 0.5) }),
		Transparency = NS({ NK(0, 0.35), NK(0.1, 0.06), NK(0.5, 0.15), NK(0.8, 0.5), NK(1, 1) }),
		Lifetime = NumberRange.new(8, 12), Speed = NumberRange.new(3, 5), SpreadAngle = Vector2.new(8, 8), EmissionDirection = TOP,
		Drag = 0.8, Acceleration = W * (0.8 * LN2 * 2.5) + Vector3.new(0, rise * plan.Rise * 0.8 * LN2, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-8, 8), Rate = (strong and 0.75 or 0.4) * q,
	}, true)
	pillar.Enabled = true
	TweenService:Create(pillar, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Rate = 0.2 * q }):Play()
	task.delay(strong and life or life * 0.7, function() off(pillar) end)
end

-- Vienna: no flash, no sparks. A small crack, a dark spurt of wet earth and clods, then a grey fog welling up out of
-- the crater, spreading flat and low, thickening for the whole grow time
local function acidBurst(P: Vector3, q: number, R: number, plan, L, near: boolean)
	local a = anchor(P + Vector3.new(0, 0.4, 0), plan.Grow + 16, Vector3.new(1.5, 0.3, 1.5))
	if near then
		local crack = emitter(a, {
			Texture = TEX_DARK, LightInfluence = 1, Color = CS(Color3.fromRGB(96, 86, 76), Color3.fromRGB(128, 120, 110)),
			Size = NS({ NK(0, 1), NK(1, 3.4) }), Transparency = NS({ NK(0, 0.2), NK(1, 1) }),
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(5, 9), SpreadAngle = Vector2.new(70, 70),
			EmissionDirection = TOP, Drag = 4, Rotation = NumberRange.new(0, 360),
		})
		crack:Emit(2)
		local clods = emitter(a, {
			Texture = TEX_EMBER, LightInfluence = 1, LightEmission = 0, Color = CS(Color3.fromRGB(34, 28, 23), Color3.fromRGB(50, 42, 34)),
			Size = NS({ NK(0, 1.7), NK(1, 1.2) }), Transparency = NS({ NK(0, 0), NK(0.85, 0.1), NK(1, 1) }),
			Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(12, 22), SpreadAngle = Vector2.new(30, 30),
			EmissionDirection = TOP, Acceleration = Vector3.new(0, -60, 0), Drag = 0.3,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-120, 120),
		})
		clods:Emit(math.max(4, math.floor(9 * q + 0.5)))
	end
	local spurt = emitter(a, {
		Texture = TEX_DARK, LightInfluence = 1, Color = CS(Color3.fromRGB(44, 37, 30), Color3.fromRGB(80, 70, 60)),
		Size = NS({ NK(0, 1), NK(0.3, 2.4), NK(1, 3.4) }), Squash = NS({ NK(0, 0.6), NK(1, 0) }),
		Transparency = NS({ NK(0, 0.05), NK(0.6, 0.2), NK(1, 1) }),
		Lifetime = NumberRange.new(0.8, 1.2), Speed = NumberRange.new(14, 22), SpreadAngle = Vector2.new(10, 10),
		EmissionDirection = TOP, Acceleration = Vector3.new(0, -40, 0), Drag = 0.8, Rotation = NumberRange.new(0, 360),
	})
	spurt:Emit(math.max(2, math.floor(5 * q + 0.5)))
	local big = q < 1 and (1 / q) ^ 0.5 or 1
	local well = emitter(a, {
		Texture = L.Tex, LightInfluence = L.Influence, LightEmission = L.Emission,
		Color = CS({ CK(0, L.Shade), CK(0.25, L.Core), CK(1, L.Edge) }),
		Size = NS({ NK(0, R * 0.3 * big), NK(0.35, R * 1.0 * big), NK(1, R * 1.5 * big) }),
		Squash = NS({ NK(0, 0), NK(0.4, -0.5), NK(1, -0.8) }),
		Transparency = NS({ NK(0, 0.55), NK(0.15, 0.12), NK(0.7, 0.2), NK(1, 1) }),
		Lifetime = NumberRange.new(6, 9), Speed = NumberRange.new(1.5, 3.5), SpreadAngle = Vector2.new(80, 80),
		EmissionDirection = TOP, Drag = L.Drag, Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-5, 5),
		Acceleration = plan.Wind * L.Drag * LN2 + Vector3.new(0, 0.12 * plan.Rise, 0), Rate = 0.35 * q,
	}, true)
	well.Enabled = true
	TweenService:Create(well, TweenInfo.new(plan.Grow, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Rate = 1.1 * q }):Play()
	task.delay(plan.Grow + 2, function() off(well) end)
end

-- ---------- the wall: one puff per bomb, built where it lands, drifting with the wind ----------
-- Each bomb owns a box of the screen (its share of its section, overlapping the next). A body of mid-size puffs
-- plus a core of two big dense ones low down: the core is what makes the wall read solid on a phone, for 2 particles.
-- It stops with its section (the server's blocking clouds end with it), so what you see thin is what stops blocking
local function wallPuff(plan, sh, sec, L, q, width: number)
	local R = plan.R
	local acid = plan.Look == "Acid"
	local lifeMin, lifeMax = plan.Fade * 0.7, plan.Fade * 1.1
	local tall = R * (0.45 + 0.25 * plan.Rise)
	local P = sh.P
	-- (the big puffs are born above the ground: a big quad cut by the ground shows a hard straight line. A skirt of
	--  flattened soft puffs fills the bottom instead)
	local base = Vector3.new(P.X, P.Y + R * 0.6 + tall / 2, P.Z)
	local endT = sec.Stop + lifeMax + 1
	local dur = math.max(1, endT - sh.T)
	local depth = R * (acid and 1.25 or 0.9)
	local box = anchor(base, dur + 2, Vector3.new(width, tall, depth))
	local skirtBase = Vector3.new(P.X, P.Y + R * 0.2, P.Z)
	local foot = anchor(skirtBase, dur + 2, Vector3.new(width, R * 0.2, depth))
	-- (round 5e: a screen laid on any line - SessionKit.MortarSmoke.ScreenAt - gives each bomb's section the line's
	--  Yaw: the puff's box turns to lie along the line instead of along world X)
	local rot = typeof(sec.Yaw) == "number" and CFrame.Angles(0, sec.Yaw, 0) or CFrame.identity
	box.CFrame = CFrame.new(base) * rot
	foot.CFrame = CFrame.new(skirtBase) * rot
	local big = q < 1 and (1 / q) ^ 0.5 or 1
	local W = plan.Wind
	local avg = (lifeMin + lifeMax) / 2
	-- (acid: fewer, bigger, flatter puffs - the same cover for about two thirds of the particles)
	local alive = (acid and 0.62 or 0.95) * width * q
	local bs = big * (acid and 1.25 or 1)
	local body = emitter(box, {
		Texture = L.Tex, LightInfluence = L.Influence, LightEmission = L.Emission,
		Color = CS({ CK(0, L.Core), CK(0.55, L.Core:Lerp(L.Edge, 0.4)), CK(1, L.Edge) }),
		Size = NS({ NK(0, R * 0.8 * bs), NK(0.3, R * 1.1 * bs), NK(1, R * 1.45 * bs) }), Squash = NS(L.Squash),
		Transparency = NS({ NK(0, 0.5), NK(0.07, 0.04), NK(0.6, 0.1), NK(0.85, 0.45), NK(1, 1) }),
		Lifetime = NumberRange.new(lifeMin, lifeMax), Speed = NumberRange.new(0.2, 0.8), SpreadAngle = Vector2.new(70, 70),
		EmissionDirection = TOP, Drag = L.Drag,
		-- (drag x accel: the puffs settle to drift at the wind's speed, like the server's clouds; the body climbs
		--  only slowly - the WP pillars carry the smoke up, the acid fog barely rises)
		Acceleration = W * L.Drag * LN2 + Vector3.new(0, 0.3 * plan.Rise, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-6, 6),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Rate = 0,
	}, true)
	local core = emitter(box, {
		Texture = L.Tex, LightInfluence = L.Influence, LightEmission = L.Emission, Color = CS(L.Core:Lerp(L.Edge, 0.3)),
		Size = NS({ NK(0, R * 1.1), NK(0.25, R * 1.45), NK(1, R * 1.65) }), Squash = NS(L.Squash * 1.2),
		Transparency = NS({ NK(0, 0.6), NK(0.1, 0.02), NK(0.8, 0.08), NK(1, 1) }),
		Lifetime = NumberRange.new(lifeMin, lifeMax), Speed = NumberRange.new(0, 0.3), SpreadAngle = Vector2.new(30, 30),
		EmissionDirection = TOP, Drag = L.Drag, Acceleration = W * L.Drag * LN2 + Vector3.new(0, 0.1 * plan.Rise, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-4, 4),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Rate = 0,
	}, true)
	local nSkirt = math.max(2, 0.22 * width * (q < 1 and 0.75 or 1))
	local skirt = emitter(foot, {
		Texture = TEX_SMOKE, LightInfluence = L.Influence, LightEmission = L.Emission, Color = CS(L.Core:Lerp(L.Edge, 0.5)),
		Size = NS({ NK(0, R * 0.6), NK(1, R * 0.95) }), Squash = NS(-0.45),
		Transparency = NS({ NK(0, 0.6), NK(0.1, 0.12), NK(0.75, 0.2), NK(1, 1) }),
		Lifetime = NumberRange.new(lifeMin, lifeMax), Speed = NumberRange.new(0, 0.2), SpreadAngle = Vector2.new(60, 60),
		EmissionDirection = TOP, Drag = L.Drag, Acceleration = W * L.Drag * LN2,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-4, 4),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Rate = 0,
	}, true)
	-- the boxes drift downwind, so new smoke keeps coming from where the screen is now
	TweenService:Create(box, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(base + W * dur) * rot }):Play()
	TweenService:Create(foot, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(skirtBase + W * dur) * rot }):Play()
	-- a third of the puff at once (the burst), the rest grows in over the grow time
	body:Emit(math.floor(alive * 0.3 + 0.5)); core:Emit(1); skirt:Emit(math.floor(nSkirt * 0.4 + 0.5))
	body.Rate = alive / avg * 0.3; core.Rate = 2 / avg; skirt.Rate = nSkirt / avg
	body.Enabled = true; core.Enabled = true; skirt.Enabled = true
	TweenService:Create(body, TweenInfo.new(plan.Grow, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Rate = alive / avg }):Play()
	return { Body = body, Core = core, Skirt = skirt }
end

-- the ground creep: a low haze rolling on downwind across the road, so the smoke visibly reaches where the tanks
-- go. On Vienna it is the long grey bank merging into the March haze
local function creep(plan, L, q)
	local A, B, Z, Y, first, stop = math.huge, -math.huge, 0, 0, math.huge, 0
	local n = 0
	for _, s in plan.Sections do
		if not s.Cap then A = math.min(A, s.A); B = math.max(B, s.B); Z += s.Z; Y += s.Y; n += 1; first = math.min(first, s.First); stop = math.max(stop, s.Stop) end
	end
	if n == 0 or plan.Wind.Magnitude < 0.02 then return end
	Z /= n; Y /= n
	local acid = plan.Look == "Acid"
	local down = plan.Wind.Unit
	local base = Vector3.new((A + B) / 2, Y + 0.8, Z) + down * plan.R * 0.7
	local endT = stop + 10
	local box = anchor(base, endT - first + 3, Vector3.new(B - A + (acid and plan.R or 0), 1, acid and 6 or 3))
	local e = emitter(box, {
		Texture = L.Tex, LightInfluence = L.Influence, LightEmission = L.Emission * 0.5, Color = CS(L.Core:Lerp(L.Edge, 0.6)),
		Size = NS({ NK(0, plan.R * (acid and 0.8 or 0.6)), NK(1, plan.R * (acid and 2 or 1.5)) }), Squash = NS(acid and -0.8 or -0.3),
		Transparency = acid and NS({ NK(0, 1), NK(0.2, 0.55), NK(0.7, 0.62), NK(1, 1) }) or NS({ NK(0, 1), NK(0.2, 0.72), NK(0.7, 0.78), NK(1, 1) }),
		Lifetime = acid and NumberRange.new(9, 13) or NumberRange.new(6, 9), Speed = NumberRange.new(0.2, 0.6), SpreadAngle = Vector2.new(30, 30),
		EmissionDirection = TOP, Drag = 1,
		Acceleration = plan.Wind * 2.4 * LN2 + Vector3.new(0, 0.05, 0),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-4, 4),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume, Rate = (acid and 3 or 2) * q * (B - A) / 60,
	}, true)
	local dur = endT - first
	TweenService:Create(box, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(base + plan.Wind * dur) }):Play()
	return e, first + plan.Grow, stop
end

-- ---------- one call ----------
local function run(plan)
	if typeof(plan) ~= "table" or typeof(plan.Shots) ~= "table" or typeof(plan.Sections) ~= "table" then return end
	if typeof(plan.T0) ~= "number" or typeof(plan.Wind) ~= "Vector3" or typeof(plan.From) ~= "Vector3" then return end
	local L = LOOK[plan.Look] or LOOK.WP
	local q = quality()
	local R = plan.R or 7.5
	maxV = q < 1 and 9 or 14      -- (phones, consoles, Low, Potato: fewer voices at once)
	local SF = SFX[plan.Look] or SFX.WP
	-- which tube of its ripple fired each bomb (the plan is in firing order; ripples are over a second apart): so the
	-- thumps come from a line of tubes, left to right, not one point
	local tubeOf, rippleN = {}, {}
	do
		local r, i, lastL = 0, 0, nil
		for k, sh in plan.Shots do
			if typeof(sh.L) == "number" then
				if lastL == nil or sh.L - lastL > 0.9 then r += 1; i = 0 end
				i += 1; lastL = sh.L
				tubeOf[k] = { R = r, I = i }
				rippleN[r] = i
			end
		end
	end
	local function tubeAngle(k)
		local tb = tubeOf[k]
		if not tb then return 0 end
		local n = rippleN[tb.R] or 1
		local f = (tb.I - 0.5) / n
		-- (6 tubes: the Soviet company's two platoons of 3, a gap between them; 4 or fewer: one even line)
		if n >= 6 then return (f < 0.5 and -11 or 11) + ((f * 2) % 1 - 0.5) * 7 end
		return (f - 0.5) * 16
	end
	local function at(off, fn)
		local d = plan.T0 + off - workspace:GetServerTimeNow()
		if d < -1.5 then return end      -- (long past: a late packet; don't fire it all at once)
		task.delay(math.max(0, d), function()
			local ok, err = pcall(fn)
			if not ok then warn("[FX] MortarScreen: " .. tostring(err)) end
		end)
	end
	-- the wall: each bomb builds its own puff of the screen where it lands (see the impact below); each puff stops
	-- with its section (the server's blocking clouds end with it), at that section's own ragged moment
	local count = {}
	for _, sh in plan.Shots do count[sh.S] = (count[sh.S] or 0) + 1 end
	local walls = {}
	for k, sh in plan.Shots do
		local sec = plan.Sections[sh.S]
		if sec and typeof(sec.Stop) == "number" then
			at(sec.Stop, function() local w = walls[k]; if w then off(w.Body); off(w.Core); off(w.Skirt) end end)
		end
	end
	if not plan.TopUp then
		local e -- (only the emitter: naming creep()'s other returns 'off' would hide the off() helper)
		local A = math.huge
		for _, s in plan.Sections do A = math.min(A, s.First) end
		at(A + plan.Grow, function() e = creep(plan, L, q); if e then e.Enabled = true end end)
		local stop = 0
		for _, s in plan.Sections do stop = math.max(stop, s.Stop) end
		at(stop - plan.Fade * 0.3, function() if e then off(e) end end)
	end
	-- (sound reaches you late from far off: none within 40 studs, ~0.4 s at 150, at most 1 s - a compressed speed
	--  of sound, so the flash leads the crack only where the gap reads as distance)
	local function lag(d) return math.clamp((d - 40) * 0.004, 0, 1) end
	for k, sh in plan.Shots do
		local P = sh.P
		if typeof(P) == "Vector3" then
			-- the tube, far behind camp: a hollow thump from the direction of the mortars, each tube from its own place
			-- in the line; a duller, distant layer under it is the bomb's metal "tonk" leaving the tube
			at(sh.L, function()
				local cam = camPos()
				local to = plan.From - cam
				local dir = Vector3.new(to.X, 0, to.Z)
				dir = dir.Magnitude > 1 and dir.Unit or Vector3.new(0, 0, 1)
				dir = CFrame.Angles(0, math.rad(tubeAngle(k)), 0):VectorToWorldSpace(dir)
				local where = cam + dir * (86 + math.random() * 10) + Vector3.new(0, 10, 0)
				local p = SF.Thump * (0.96 + math.random() * 0.08)
				sound(pick(SND.Thump), where, SF.ThumpLvl, p, { Stop = 0.75, FadeOut = 0.3, Min = 45, Max = 600, Hi = 10, Mid = 3, Lo = 2, Far = false, Kind = "key" })
				sound(pick(SND.Tonk), where, 0.014, SF.Tonk * (0.97 + math.random() * 0.06), { Stop = 0.32, FadeOut = 0.12, Min = 45, Max = 600, Hi = 16, Mid = 6, Far = false })
			end)
			-- the bomb coming down: no whistle ("they gave you no warning") - for most bombs, if you are close, a soft
			-- hissing swell of 0.8 s that peaks as it lands, cut by the burst
			at(sh.T - 0.8, function()
				local d = (camPos() - P).Magnitude
				if d < 110 and math.random() < 0.7 then
					local smp = pick(SND.Rush)
					local p = 0.74 + math.random() * 0.1
					sound(smp, P + Vector3.new(0, 10, 0), 0.07, p, { At = math.max(0, smp.Peak - 0.8 * p), Delay = lag(d), Stop = 0.86, FadeOut = 0.08, Min = 8, Max = 110, Hi = 4, Kind = "rush" })
				end
			end)
			at(sh.T - 0.45, function() if (camPos() - P).Magnitude < 320 then bombFall(P, plan.From, L) end end)
			at(sh.T, function()
				local near = (camPos() - P).Magnitude < 420
				local d = (camPos() - P).Magnitude
				local dl = lag(d)
				local acid = plan.Look == "Acid"
				-- the burst: a small bang in earth and the earth coming back down (about half an HE shell, and short)
				local c = pick(SND.Crack)
				sound(c, P + Vector3.new(0, 1, 0), SF.CrackLvl, SF.Crack + math.random() * 0.12, { Stop = 1.7, FadeOut = 0.5, Delay = dl, Min = 14, Max = 520, Kind = "key" })
				if d < 180 then sound(pick(SND.Thud), P, 0.05, SF.Thud + math.random() * 0.14, { Stop = 0.45, FadeOut = 0.15, Delay = dl, Min = 10, Max = 180, Lo = 2 }) end
				if c.Clods and d < 160 then sound(pick(SND.Clods), P, 0.05, 0.85 + math.random() * 0.25, { Stop = 0.7, Delay = dl + 0.3, Min = 8, Max = 160 }) end
				if acid then
					-- Vienna: no crackle - a wet slap of mud, then the acid fog hissing softly as it wells up
					if d < 120 then sound(SND.Wet[1], P, 0.035, 0.55 + math.random() * 0.1, { Stop = 0.6, Delay = dl + 0.04, Min = 8, Max = 120, Hi = 6 }) end
					if d < 140 then
						local smp = pick(SND.Hiss)
						local p = 0.5 + math.random() * 0.1
						local len = math.clamp((plan.Grow or 5) + 0.5, 3.5, 6)
						local at0 = smp.From + math.random() * math.max(0, (smp.To - smp.From) - len * p)
						sound(smp, P + Vector3.new(0, 1, 0), 0.03, p, { At = at0, Delay = dl + 0.3, Stop = len, FadeIn = 1.0, FadeOut = 1.5, Min = 8, Max = 140, Hi = 6, Kind = "bed" })
					end
				else
					-- Kursk: the phosphorus burning - a sputtering sizzle that dies down over 3-4.5 s
					if d < 170 then
						local smp = pick(SND.Fizz)
						local p = 0.72 + math.random() * 0.14
						local len = 3 + math.random() * 1.5
						local at0 = smp.From + math.random() * math.max(0, (smp.To - smp.From) - len * p)
						sound(smp, P + Vector3.new(0, 0.5, 0), 0.05, p, { At = at0, Delay = dl + 0.05, Stop = len, FadeIn = 0.12, FadeOut = 1.4, Min = 8, Max = 170, Kind = "bed" })
					end
				end
				if acid then
					acidBurst(P, q, R, plan, L, near)
				else
					wpBurst(P, q, R, plan, L, near)
					wpBloom(P, q, R, plan, L)
				end
				scorch(P, R, L)
				local sec = plan.Sections[sh.S]
				if sec then
					-- (this bomb's share of its section, overlapping its neighbours; the acid banks a little longer)
					local width = math.clamp(math.max(8, (sec.B or 0) - (sec.A or 0)) / (count[sh.S] or 1) * 1.6, 8, 16) * (acid and 1.25 or 1)
					walls[k] = wallPuff(plan, sh, sec, L, q, width)
				end
			end)
		end
	end
end

Fx.OnClientEvent:Connect(function(kind, plan)
	if kind ~= "MortarScreen" then return end
	local ok, err = pcall(run, plan)
	if not ok then warn("[FX] MortarScreen: " .. tostring(err)) end
end)
