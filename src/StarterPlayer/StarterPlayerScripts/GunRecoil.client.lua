-- GunRecoil: a tank gun whose barrel is on a RecoilJoint (WheelRig.RigRecoil) slides back along its bore when it
-- fires (CombatFX stamps RecoilT on the vehicle) and runs out again on its recuperator: a hard ~60 ms kick back,
-- then a smooth return over most of a second.
local RunService = game:GetService("RunService")
local squads = workspace:WaitForChild("Squads")
local joints = {}   -- [Motor6D] = model
local function add(j)
	if j:IsA("Motor6D") and j.Name == "RecoilJoint" then
		local m = j:FindFirstAncestorWhichIsA("Model")
		while m and not m:GetAttribute("TankId") and m.Parent and m.Parent ~= squads do m = m.Parent:FindFirstAncestorWhichIsA("Model") or m.Parent end
		joints[j] = m
	end
end
local lids = {}   -- [HingeJoint] = model
local addRecoil = add
add = function(j)
	addRecoil(j)
	if j:IsA("Motor6D") and j.Name == "HingeJoint" then
		local m = j.Parent and j.Parent.Parent
		lids[j] = { Model = m, A = 0 }
	end
end
for _, d in squads:GetDescendants() do add(d) end
squads.DescendantAdded:Connect(add)
local KICK, BACK = 0.06, 0.85
RunService.RenderStepped:Connect(function()
	local now = os.clock()
	for j, m in joints do
		if not j.Parent or not m or not m.Parent then joints[j] = nil continue end
		local rt = m:GetAttribute(j:GetAttribute("Second") and "Recoil2T" or "RecoilT")
		local d = 0
		if rt then
			local e = now - rt
			if e >= 0 and e < KICK then d = math.sin(e / KICK * math.pi / 2)
			elseif e >= KICK and e < KICK + BACK then local u = (e - KICK) / BACK; d = 1 - u * u * (3 - 2 * u) end
		end
		local back = j:GetAttribute("Back") or Vector3.new(0, 0, 1)
		j.Transform = CFrame.new(back * (j:GetAttribute("Dist") or 0.5) * d)
	end
	-- the roof plate rides up on the breech: shut while the gun is level or raised, lifting its rear edge as the gun
	-- dips (the breech end comes up under it); eased so it never snaps
	for j, st in lids do
		local m = st.Model
		if not j.Parent or not m or not m.Parent then lids[j] = nil continue end
		local root = m:FindFirstChild("Root")
		local barrel = m:FindFirstChild("Turret") and m.Turret:FindFirstChild("Gun") and m.Turret.Gun:FindFirstChild("Barrel")
		if not (root and barrel) then continue end
		local elev = math.deg(math.asin(math.clamp(barrel.CFrame.LookVector:Dot(root.CFrame.UpVector), -1, 1)))
		local want = math.clamp(-elev, 0, 20)
		st.A += (want - st.A) * 0.2
		j.Transform = CFrame.Angles(-math.rad(st.A), 0, 0)
	end
end)
