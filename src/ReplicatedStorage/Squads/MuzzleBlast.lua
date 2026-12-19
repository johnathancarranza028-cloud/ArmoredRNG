--[[
	MuzzleBlast - the muzzle blast of a tank gun, shared by the battlefield (StarterPlayerScripts.CombatFX) and the
	Legendary films (LegendaryCutscenes S.gunBlast), so a gun fires the same way in both.
	  the jet:   a fast cone of grey-white propellant smoke punched out along the bore, braking hard in the air so
	             it balloons into a cloud a few lengths in front of the gun
	  the ring:  the gas spilling sideways round the muzzle (a muzzle brake throws it out in a flat star)
	  the cloud: what's left hangs there, spreading and drifting up, and slowly thins over several seconds
	MB.blast(muzzle, dir, k, brake, env)
	  k      the gun's size: MB.kFromCal(cal) - ~0.6 for a 20 mm up to 2 for a big howitzer
	  brake  nil, "Single" or "Double" (MB.BRAKE by gun id, MB.brakeForTank by tank id)
	  env.anchor(pos, life) -> an invisible anchored Part to hang emitters on (each side parents and cleans up its own)
	  env.flash(pos, size, col, life) or nil: the fire flash at a brake's vents (the battlefield's; the films pass none)
	  env.ground(pos, depth) -> the ground point under pos, or nil
	  env.scale  emit-count multiplier (console / low settings), default 1
	  env.smoke  smoke multiplier (a film thins the smoke of a gun that fires often), default 1
	  env.cloud  false: leave out the cloud hanging in front of the gun (the camera would be inside it)
	  env.dust   the colour of the dust the brake blast kicks off the ground
	  env.fire   size of the flame (core and brake vents), default 1 - a film camera right beside the muzzle sees it
	             fill the frame like a flamethrower, so the films shrink it when the lens is close
  env.fireZ  the flame's ZOffset, default 1 (a film camera behind the gun would see it buried in the brake's smoke)
	With env.scale = env.smoke = 1 this is exactly CombatFX's blast as it was (5 Dec 2026).
]]
local MB = {}
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
local MUZZLE_SMOKE = Color3.fromRGB(196, 192, 184)
MB.SMOKE = MUZZLE_SMOKE
-- guns with a muzzle brake. "Double": the big two-baffle brakes (Tiger, Panther, Pz IV G/H/J, IS-2...) throw
-- most of the gas out sideways and a little back in two flat jets; "Single": the ball-shaped / one-baffle
-- brakes (Pz IV F2, StuG F, the US 76 and 90 mm) split it about evenly between the sides and the front
MB.BRAKE = {
	KwK40_43 = "Single", StuK40_43 = "Single",                                  -- Pz IV F2, StuG III F
	KwK40_48 = "Double", StuK40_48 = "Double",                                  -- Pz IV G/H/J, StuG III G
	KwK42 = "Double",                                                           -- Panther
	KwK36_88 = "Double", KwK43 = "Double", PaK43 = "Double",                    -- Tiger, Tiger II, Jagdpanther / Nashorn
	Pak40 = "Double", StuH42_105 = "Double", LeFH18 = "Single",                 -- Marders, StuH 42, Wespe
	D25T = "Double", ML20S = "Double",                                          -- IS-2, ISU-152
	ZiS3_76 = "Single", ZiS3Sh = "Single",                                      -- ZiS-3, SU-76M
	M1_76 = "Single", M3_90 = "Single", T15E1 = "Single",                       -- Easy Eight / Hellcat / Jumbo 76, Pershing / M36
}
-- the blast's size from the gun's calibre (a 20 mm a small puff, a 75 a good cloud, a 152 a huge one)
function MB.kFromCal(cal)
	return math.clamp(((tonumber(cal) or 75) / 75) ^ 0.7, 0.55, 2.0)
end
local Cat
local function cat()
	if Cat == nil then
		local ok, c = pcall(require, script.Parent:WaitForChild("TankCatalog"))
		Cat = ok and c or false
	end
	return Cat
end
-- a tank's main gun (catalogue id), its calibre and its brake
function MB.gunForTank(tankId)
	local c = cat()
	local t = c and tankId and c.Tanks[tankId]
	return t and t.Gun
end
function MB.brakeForTank(tankId)
	local g = MB.gunForTank(tankId)
	return g and MB.BRAKE[g]
end
function MB.calForTank(tankId)
	local c = cat()
	local g = MB.gunForTank(tankId)
	local gg = g and c.Guns[g]
	return gg and (gg.Cal or gg.Caliber)
end

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do e[k] = v end
	e.Parent = parent
	return e
end
-- a burst's particle count (m = 1: exactly the count asked for)
local function N(x, m)
	local c = math.floor(x)
	if m ~= 1 then c = math.max(1, math.floor(c * m + 0.5)) end
	return c
end

-- the brake's side jets: two flat, fast plumes square to the bore (swept back a little), each with a puff of
-- flame at the vents; they kick up the ground under them when the gun is low
local function brakeJets(muzzle: Vector3, dir: Vector3, k: number, kind: string, env, sc: number, sm: number)
	local f = env.fire or 1
	local double = kind == "Double"
	local side = dir:Cross(Vector3.yAxis)
	side = side.Magnitude > 0.01 and side.Unit or Vector3.xAxis
	local back = double and 0.32 or 0.12             -- how far the jets sweep back toward the gun
	for _, sgn in { 1, -1 } do
		local out = (side * sgn - dir * back).Unit
		local v = env.anchor(muzzle - dir * 0.15 + side * sgn * 0.3 * k, 8)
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
		jet:Emit(N((double and 12 or 7) + (double and 7 or 4) * k, sc * sm))
		-- the flame: the burning propellant gas blasting out of the baffles in a wide, flat wing of fire,
		-- white-yellow at the vent, orange at the tips, gone in a fifth of a second
		local reach = double and 1 or 0.65
		local fire = emitter(v, {
			Texture = TEX_FIRE,
			Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 176, 64)),
				ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 110, 30)) }),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2 * k * f), NumberSequenceKeypoint.new(0.4, 3.0 * k * reach * f), NumberSequenceKeypoint.new(1, 2.2 * k * reach * f) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.2), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.12, 0.24), Speed = NumberRange.new(18 * k * reach * f, 60 * k * reach * f),
			SpreadAngle = Vector2.new(double and 8 or 16, double and 26 or 34),
			EmissionDirection = Enum.NormalId.Front, Drag = 7, LightEmission = 0.7, LightInfluence = 0,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-180, 180), ZOffset = env.fireZ or 1,
		})
		fire:Emit(N((double and 16 or 10) + 6 * k, sc))
		-- the hot white core right at the vent
		local core = emitter(v, {
			Texture = TEX_FIRE, Color = ColorSequence.new(Color3.fromRGB(255, 236, 170), Color3.fromRGB(255, 170, 70)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1 * k * f), NumberSequenceKeypoint.new(1, 0.5 * k * f) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(0.05, 0.1), Speed = NumberRange.new(4 * k, 10 * k), SpreadAngle = Vector2.new(10, 20),
			EmissionDirection = Enum.NormalId.Front, LightEmission = 0.5, LightInfluence = 0, ZOffset = (env.fireZ or 1) + 0.5,
		})
		core:Emit(N(4 + 2 * k, sc))
		if env.flash then env.flash(v.Position + out * 1.2 * k * reach, 2.2 * k * reach, Color3.fromRGB(255, 180, 90), 0.12) end
	end
	-- the blast off the brake hits the ground right under the muzzle hard: a sideways sheet of dust
	local g = env.ground and env.ground(muzzle, 6)
	if g then
		for _, sgn in { 1, -1 } do
			local d = env.anchor(g + Vector3.new(0, 0.3, 0), 6)
			d.CFrame = CFrame.lookAt(d.Position, d.Position + side * sgn - dir * back)
			local dust = emitter(d, {
				Texture = TEX_SMOKE, Color = ColorSequence.new(env.dust or Color3.fromRGB(176, 164, 142)), LightInfluence = 1,
				Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.8 * k), NumberSequenceKeypoint.new(1, 3 * k) }),
				Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
				Lifetime = NumberRange.new(1.2, 2.2), Speed = NumberRange.new(8 * k, 18 * k), SpreadAngle = Vector2.new(30, 8),
				EmissionDirection = Enum.NormalId.Front, Drag = 3, Acceleration = Vector3.new(0, 0.8, 0),
				Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
			})
			dust:Emit(N(4 + 3 * k, sc * sm))
		end
	end
end

function MB.blast(muzzle: Vector3, dir: Vector3, k: number, brake: string?, env)
	local sc, sm = env.scale or 1, env.smoke or 1
	local a = env.anchor(muzzle + dir * 0.4, 9)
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
	jet:Emit(N((16 + 10 * k) * (brake == "Double" and 0.35 or brake == "Single" and 0.6 or 1), sc * sm))
	-- the hot core right at the muzzle: brief, bright-edged
	local fwd = brake == "Double" and 0.5 or brake == "Single" and 0.75 or 1
	local f = env.fire or 1
	local core = emitter(a, {
		Texture = TEX_FIRE,
		Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 180)), ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 176, 64)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(240, 110, 30)) }),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.4 * k * f), NumberSequenceKeypoint.new(0.4, 3.2 * k * fwd * f), NumberSequenceKeypoint.new(1, 2.4 * k * fwd * f) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.12, 0.24), Speed = NumberRange.new(10 * k * fwd * f, 45 * k * fwd * f), SpreadAngle = Vector2.new(14, 14),
		EmissionDirection = Enum.NormalId.Front, Drag = 7, LightEmission = 0.7, LightInfluence = 0,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-180, 180), ZOffset = env.fireZ or 1,
	})
	core:Emit(N((10 + 6 * k) * fwd, sc))
	if brake then
		brakeJets(muzzle, dir, k, brake, env, sc, sm)
	else
		-- the side ring: puffs thrown out round the muzzle, square to the bore
		local ring = emitter(a, {
			Texture = TEX_SMOKE, Color = ColorSequence.new(MUZZLE_SMOKE),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * k), NumberSequenceKeypoint.new(1, 2.8 * k) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.45), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(1.0, 1.8), Speed = NumberRange.new(14 * k, 26 * k), SpreadAngle = Vector2.new(0, 180),
			EmissionDirection = Enum.NormalId.Top, Drag = 6, Acceleration = Vector3.new(0, 1, 0),
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), LightInfluence = 0.85,
		})
		-- (Top with a 180° spread in one axis = a flat fan; turn the anchor round the bore for a full ring)
		for r = 0, 3 do
			a.CFrame = CFrame.lookAt(a.Position, a.Position + dir) * CFrame.Angles(0, 0, r * math.pi / 4)
			ring:Emit(N(2 + k, sc * sm))
		end
		a.CFrame = CFrame.lookAt(a.Position, a.Position + dir)
	end
	-- the cloud left hanging in front of the gun
	if env.cloud ~= false then
		local hang = env.anchor(muzzle + dir * (7 + 6 * k), 12)
		local cloud = emitter(hang, {
			Texture = TEX_SMOKE, Color = ColorSequence.new(MUZZLE_SMOKE, Color3.fromRGB(176, 172, 166)),
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 3 * k), NumberSequenceKeypoint.new(1, 7 * k) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0.5), NumberSequenceKeypoint.new(0.6, 0.72), NumberSequenceKeypoint.new(1, 1) }),
			Lifetime = NumberRange.new(4, 7), Speed = NumberRange.new(0.5, 1.6), SpreadAngle = Vector2.new(180, 180),
			Acceleration = Vector3.new(0.4, 0.7, 0.2), Drag = 0.6,
			Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-12, 12), LightInfluence = 0.9,
		})
		cloud:Emit(N(4 + 3 * k, sc * sm))
	end
end

return MB
