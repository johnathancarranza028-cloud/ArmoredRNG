-- AAEmplacementBuilder: turns an AA gun mount (taken off a vehicle, a towed gun or a library model) into a
-- placeable emplacement with the same rig as SupportModels.AAGun: Root (at the ground, under the traverse axis)
-- -> AAYawJoint -> AAYaw -> AAPitchJoint -> AAPitch (barrels along -Z), Muzzle1..n in AAPitch space.
local B = {}
local function P(parent, name, size, cf, col, mat, shape)
	local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or Enum.Material.Metal
	p.Anchored = true; p.CanCollide = true; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
B.P = P
-- opts: Name, Parts = { {Part, Grp="Base"|"Yaw"|"Pitch"} } (world space, already parented anywhere), YawPos (world),
--   PitchCF (world, -Z down the barrel at rest), Muzzles (world points), GroundY, Forward (flat world dir), Scale,
--   RestPitch
function B.Build(o)
	local m = Instance.new("Model"); m.Name = o.Name
	local s = o.Scale or 1
	local fwd = Vector3.new(o.Forward.X, 0, o.Forward.Z).Unit
	local origin = Vector3.new(o.YawPos.X, o.GroundY, o.YawPos.Z)
	local frame = CFrame.lookAt(origin, origin + fwd)
	local function sc(cf) -- scale a world CFrame about the root
		local l = frame:ToObjectSpace(cf)
		return frame * (CFrame.new(l.Position * s) * l.Rotation)
	end
	local function scp(p) return frame:PointToWorldSpace(frame:PointToObjectSpace(p) * s) end
	local root = P(m, "Root", Vector3.one * 0.12, frame, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	root.Transparency = 1; root.CanCollide = false
	m.PrimaryPart = root
	local yawCF = sc(CFrame.lookAt(o.YawPos, o.YawPos + fwd))
	local yaw = P(m, "AAYaw", Vector3.one * 0.2, yawCF, Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	yaw.Transparency = 1; yaw.CanCollide = false; yaw.Anchored = false; yaw:SetAttribute("AAMount", true)
	local pitch = P(m, "AAPitch", Vector3.one * 0.2, sc(o.PitchCF), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic)
	pitch.Transparency = 1; pitch.CanCollide = false; pitch.Anchored = false; pitch:SetAttribute("AAMount", true)
	for _, e in o.Parts do
		local q = e.Part
		q.CFrame = sc(q.CFrame); q.Size = q.Size * s
		for _, sm in q:GetChildren() do if sm:IsA("SpecialMesh") then sm.Scale = sm.Scale * s end end
		for _, j in q:GetChildren() do if j:IsA("JointInstance") or j:IsA("WeldConstraint") then j:Destroy() end end
		q.Parent = m
		if e.Grp == "Base" then
			q.Anchored = true
		else
			q.Anchored = false; q.CanCollide = false; q.Massless = true
			q:SetAttribute("AAMount", true)
			local w = Instance.new("WeldConstraint"); w.Part0 = e.Grp == "Yaw" and yaw or pitch; w.Part1 = q; w.Parent = q
		end
	end
	local yj = Instance.new("Motor6D"); yj.Name = "AAYawJoint"; yj.Part0 = root; yj.Part1 = yaw
	yj.C0 = root.CFrame:ToObjectSpace(yaw.CFrame); yj.C1 = CFrame.identity; yj.Parent = root
	local pj = Instance.new("Motor6D"); pj.Name = "AAPitchJoint"; pj.Part0 = yaw; pj.Part1 = pitch
	pj.C0 = yaw.CFrame:ToObjectSpace(pitch.CFrame); pj.C1 = CFrame.identity; pj.Parent = yaw
	pitch:SetAttribute("Muzzles", #o.Muzzles)
	for i, mz in o.Muzzles do pitch:SetAttribute("Muzzle" .. i, pitch.CFrame:PointToObjectSpace(scp(mz))) end
	m:SetAttribute("RestYaw", 0); m:SetAttribute("RestPitch", o.RestPitch or 0)
	return m
end
-- a cruciform gun platform: four outrigger arms with levelling jacks, and a pedestal up to the traverse ring
function B.Cruciform(m, frame, armLen, armW, pedH, pedD, col, opts)
	opts = opts or {}
	local base = P(m, "Platform", Vector3.new(armW * 2.2, armW * 0.55, armW * 2.2), frame * CFrame.new(0, armW * 0.3, 0), col)
	for k = 0, 3 do
		local a = math.rad(45 + k * 90 + (opts.ArmRot or 0))
		local arm = P(m, "Outrigger", Vector3.new(armW, armW * 0.42, armLen), frame * CFrame.Angles(0, a, 0) * CFrame.new(0, armW * 0.24, -armLen / 2 - armW * 0.6), col)
		P(m, "Jack", Vector3.new(armW * 0.9, armW * 0.18, armW * 0.9), frame * CFrame.Angles(0, a, 0) * CFrame.new(0, armW * 0.09, -armLen - armW * 0.35), col:Lerp(Color3.new(0, 0, 0), 0.3), Enum.Material.Metal, Enum.PartType.Cylinder).CFrame =
			frame * CFrame.Angles(0, a, 0) * CFrame.new(0, armW * 0.09, -armLen - armW * 0.35) * CFrame.Angles(0, 0, math.rad(90))
		P(m, "JackScrew", Vector3.new(armW * 0.6, armW * 0.18, armW * 0.18), frame * CFrame.Angles(0, a, 0) * CFrame.new(0, armW * 0.5, -armLen - armW * 0.35) * CFrame.Angles(0, 0, math.rad(90)), col:Lerp(Color3.new(0, 0, 0), 0.4), Enum.Material.Metal, Enum.PartType.Cylinder)
	end
	local ped = P(m, "Pedestal", Vector3.new(pedH, pedD, pedD), frame * CFrame.new(0, armW * 0.55 + pedH / 2, 0) * CFrame.Angles(0, 0, math.rad(90)), col, Enum.Material.Metal, Enum.PartType.Cylinder)
	P(m, "Ring", Vector3.new(pedD * 0.12, pedD * 1.25, pedD * 1.25), frame * CFrame.new(0, armW * 0.55 + pedH - pedD * 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)), col:Lerp(Color3.new(0, 0, 0), 0.15), Enum.Material.Metal, Enum.PartType.Cylinder)
	return armW * 0.55 + pedH
end
return B
