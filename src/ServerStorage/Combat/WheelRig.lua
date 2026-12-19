--[[
	WheelRig — finds the separate wheel parts of any vehicle model (road wheels, sprockets, idlers, return rollers,
	truck wheels, gun-carriage wheels) and hangs each on a Motor6D to the Root, axle along the hull's X axis.
	The client (TankFX) turns them from the "Speed" attribute, so every current and future model that has its
	wheels as separate parts gets spinning wheels without any per-model setup.
	A wheel is either named like one (wheel / sprocket / idler / roller / bogie) or shaped like one: round in
	the hull's side view, thinner than it is tall, low and out at the sides. Long merged meshes (a whole
	side's wheels in one part) are skipped — they can't spin about one centre.
	Call after the model is welded together: Rig(model, root) -> number of wheels.
]]
local W = {}
local NAMES = { "wheel", "sprocket", "idler", "roller" }
-- round-looking parts that are NOT wheels and must never spin (the Bison's coil springs, shock absorbers, swing arms)
local NOT_WHEELS = { "susp", "spring", "shock", "arm", "damper", "coil", "leaf", "torsion", "hatch", "lamp", "light",
	"hinge", "steering", "turn", "spare", "wheelbase", "bogie", "fender", "mud", "transmission", "winch", "drum",
	"reel", "spool", "cable", "jack", "crane", "boom", "cap", "headlight", "periscope" }
local function excluded(p)
	if p:GetAttribute("NoSpin") then return true end
	-- ("return" holds "turn": without this every ReturnRoller was taken for a turn signal and never spun)
	local n = (p.Name:lower():gsub("return", "ret"))
	for _, k in NOT_WHEELS do if n:find(k, 1, true) then return true end end
	return false
end
local function named(p)
	local n = p.Name:lower()
	for _, k in NAMES do if n:find(k, 1, true) then return true end end
	return false
end
local function extents(rootCF, p)
	local R = rootCF:ToObjectSpace(p.CFrame).Rotation
	local s = p.Size
	return Vector3.new(
		math.abs(R.RightVector.X) * s.X + math.abs(R.UpVector.X) * s.Y + math.abs(R.LookVector.X) * s.Z,
		math.abs(R.RightVector.Y) * s.X + math.abs(R.UpVector.Y) * s.Y + math.abs(R.LookVector.Y) * s.Z,
		math.abs(R.RightVector.Z) * s.X + math.abs(R.UpVector.Z) * s.Y + math.abs(R.LookVector.Z) * s.Z)
end
-- a wheel is round: the corners of its square side-on outline are empty. A square plate (an idler cover, a
-- side skirt panel) passes the bounding-box test but is solid there - probe the four corners side-on.
-- Only the part's own collision geometry knows which it is (a round wheel mesh and a square plate have the same
-- Size), so the probe needs a world. Tanks are rigged before they're parented, so a part outside Workspace is
-- probed as a copy in a private WorldModel (made once per Find, destroyed at its end). Before Dec 2026 this
-- probe was skipped outside Workspace, i.e. on every battle tank, and square plates spun as wheels.
local probeWorld
local function squareFace(root, p, e)
	local world, target, tmp = workspace, p, nil
	if not p:IsDescendantOf(workspace) then
		tmp = p:Clone()
		if not tmp then return false end   -- (not Archivable: can't probe, trust the shape test)
		tmp:ClearAllChildren()
		if not probeWorld or not probeWorld.Parent then
			probeWorld = Instance.new("WorldModel"); probeWorld.Name = "WheelRigProbe"
			probeWorld.Parent = game:GetService("ServerStorage")
		end
		tmp.Anchored = true; tmp.CFrame = p.CFrame; tmp.Parent = probeWorld
		world, target = probeWorld, tmp
	end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { target }
	local was = target.CanQuery; target.CanQuery = true
	local R = root.CFrame.Rotation
	local side = R.RightVector
	local hits = 0
	for _, c in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		local off = R.UpVector * c[1] * e.Y * 0.42 + R.LookVector * c[2] * e.Z * 0.42
		local from = target.Position + off + side * (e.X + 1)
		if world:Raycast(from, -side * (e.X * 2 + 2), rp) then hits += 1 end
	end
	if tmp then tmp:Destroy() else target.CanQuery = was end
	return hits >= 3
end
function W.Find(m, root)
	local turret = m:FindFirstChild("Turret")
	local cf, size = m:GetBoundingBox()
	local centreY = root.CFrame:ToObjectSpace(cf).Position.Y
	local list = {}
	-- a tracked hull's running gear lives inside its tracks: an unnamed round part must sit in a Track box's band
	-- (across, along, and no higher than a return roller on the top run). Round bits on the hull sides - tow-cable
	-- reels, jacks, fuel caps, a TRV's winch drum - used to be taken for wheels and spun as the tank drove.
	local tracks = {}
	for _, t in m:GetChildren() do
		if t.Name == "Track" and t:IsA("BasePart") then
			table.insert(tracks, { C = root.CFrame:PointToObjectSpace(t.Position), S = t.Size })
		end
	end
	-- (a towed gun's template carries Track boxes too, but its wheels stand out beside the trail: no track rule)
	local okC, Cat = pcall(require, game.ReplicatedStorage.Squads.TankCatalog)
	local spec = okC and Cat.Tanks[m:GetAttribute("TankId") or ""]
	if spec and spec.Static then table.clear(tracks) end
	local tracked = #tracks > 0 or m:GetAttribute("Drive") == "Tracked"
	local function inTrack(rel, r)
		if #tracks == 0 then return true end
		for _, t in tracks do
			local top = t.C.Y + t.S.Y / 2
			if math.abs(rel.X - t.C.X) < t.S.X / 2 + 0.3 and math.abs(rel.Z - t.C.Z) < t.S.Z / 2 + 0.6 and rel.Y < top + 0.25 then
				-- wholly inside the track loop: a road wheel. Poking out of the top: only a small return roller - or,
				-- at either end of the run, the sprocket / idler (the LVT's ride high).
				if rel.Y + r <= top + 0.05 or r <= 0.22 then return true end
				return "end"   -- (kept only if it turns out to be the first or last wheel of its run: see below)
			end
		end
		return false
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p ~= root and p.Transparency < 1 and not (turret and p:IsDescendantOf(turret)) and not excluded(p) then
			local e = extents(root.CFrame, p)
			local rel = root.CFrame:PointToObjectSpace(p.Position)
			local round = math.abs(e.Y - e.Z) < 0.22 * math.max(e.Y, e.Z)
			local low = rel.Y < centreY + 0.05
			local ok = false
			if named(p) then
				-- (a return roller carries the top run, so on a low hull under a tall superstructure it can sit above
				-- the model's centre: a named roller inside a Track box's band counts too)
				ok = round and e.Y > 0.15 and (low or (#tracks > 0 and p.Name:lower():find("roller", 1, true) ~= nil
					and inTrack(rel, (e.Y + e.Z) / 4) ~= false))
			else
				ok = round and e.X < 1.0 * e.Y and e.Y > 0.25 and e.Y < size.Y * 0.6 and low and math.abs(rel.X) > size.X * 0.25
			end
			if ok and not named(p) and squareFace(root, p, e) then ok = false end
			local endOnly = false
			if ok and not named(p) then
				local it = inTrack(rel, (e.Y + e.Z) / 4)
				if not it then ok = false elseif it == "end" then endOnly = true end
			end
			-- a lorry's whole axle as one mesh (both wheels, one either side): round side-on, across the middle, the
			-- width of the vehicle - it turns about its own centre like one wheel. (Vehicles without a turret only; a
			-- tandem pair merged into one mesh is longer than it is tall and is left alone.)
			local axle = false
			if not ok and not turret and not tracked and round and not named(p) and e.X > 1.5 * e.Y and math.abs(rel.X) < 0.35 and e.Y > 0.4 and e.Y < size.Y * 0.6 and low
				and rel.Y - e.Y / 2 < centreY - size.Y * 0.3 then
				ok = true; axle = true
			end
			if ok then table.insert(list, { Part = p, R = math.max(0.1, (e.Y + e.Z) / 4), Axle = axle, Z = rel.Z, X = rel.X, EndOnly = endOnly }) end
		end
	end
	-- a big round part riding above the track box is a sprocket or idler only at the very front or back of its
	-- side's run of wheels; anywhere in between it's hull clutter (a cable reel, a jack) and must not spin
	local keep = {}
	for _, w in list do
		if w.EndOnly then
			local lo, hi = math.huge, -math.huge
			for _, v in list do
				if not v.EndOnly and math.sign(v.X) == math.sign(w.X) then lo = math.min(lo, v.Z); hi = math.max(hi, v.Z) end
			end
			if w.Z <= lo + 0.3 or w.Z >= hi - 0.3 then table.insert(keep, w) end
		else
			table.insert(keep, w)
		end
	end
	if probeWorld then probeWorld:Destroy(); probeWorld = nil end
	return keep
end
function W.Rig(m, root)
	local list = W.Find(m, root)
	local isWheel = {}
	for _, w in list do isWheel[w.Part] = true end
	-- drop whatever held the wheels rigidly; they hang on motors instead
	for _, j in m:GetDescendants() do
		if (j:IsA("WeldConstraint") or j:IsA("JointInstance")) and (isWheel[j.Part0] or isWheel[j.Part1]) then j:Destroy() end
	end
	-- the steered wheels: the front ones of a wheeled vehicle - a lorry (no more than six wheels / axles) or a
	-- half-track, whose front wheels are bigger than the bogie wheels behind them. Tracked vehicles' road
	-- wheels are all one size and never steer.
	-- (a template can say outright how it runs: Drive = "Truck" / "Halftrack" / "Tracked")
	local drive = m:GetAttribute("Drive")
	if #list > 0 and not m:FindFirstChild("Turret") and drive ~= "Tracked" then
		local front, rBig, rRest, nRest = math.huge, 0, 0, 0
		for _, w in list do front = math.min(front, w.Z) end
		local _, size = m:GetBoundingBox()
		for _, w in list do if w.Z < front + 0.6 then rBig = math.max(rBig, w.R) else rRest += w.R; nRest += 1 end end
		local halftrack = drive == "Halftrack" or (nRest > 0 and rBig > (rRest / nRest) * 1.4)
		if front < -size.Z * 0.15 and (#list <= 6 or halftrack or drive == "Truck") then
			for _, w in list do if w.Z < front + 0.6 then w.Steer = true end end
		end
	end
	for _, w in list do
		local p = w.Part
		local axis = CFrame.new(p.Position) * root.CFrame.Rotation
		local mo = Instance.new("Motor6D")
		mo.Name = "WheelMotor"
		mo.Part0 = root; mo.Part1 = p
		mo.C0 = root.CFrame:ToObjectSpace(axis)
		mo.C1 = p.CFrame:ToObjectSpace(axis)
		mo:SetAttribute("R", w.R)
		if w.Axle then mo:SetAttribute("Axle", true) end
		if w.Steer then mo:SetAttribute("Steer", true) end
		mo.Parent = p
		p.Massless = true
	end
	m:SetAttribute("Wheels", #list)
	W.RigAntennas(m, root)
	W.RigRecoil(m)
	W.RigHinges(m, root)
	return #list
end
-- whip antennas (an "Antennas" folder of models, each a chain of AntennaSeg parts, Index 1..N and the tip N+1):
-- each segment hangs on a Motor6D from the one below it (the first from the Root), pivoting at its own foot, so
-- the client (AntennaSway) can bend the whip by turning the joints
function W.RigAntennas(m, root)
	local f = m:FindFirstChild("Antennas")
	if not f then return 0 end
	local n = 0
	for _, a in f:GetChildren() do
		local segs = {}
		for _, p in a:GetChildren() do if p:IsA("BasePart") and p:GetAttribute("Index") then segs[p:GetAttribute("Index")] = p end end
		local isSeg = {}
		for _, p in segs do isSeg[p] = true end
		for _, j in m:GetDescendants() do
			if (j:IsA("WeldConstraint") or j:IsA("JointInstance")) and (isSeg[j.Part0] or isSeg[j.Part1]) then j:Destroy() end
		end
		local prev = root
		for k = 1, #segs do
			local p = segs[k]
			if not p then break end
			local foot
			if p.Shape == Enum.PartType.Ball then foot = CFrame.new()
			else foot = CFrame.new(-p.Size.X / 2, 0, 0) end         -- (cylinder: its length runs along X)
			local mo = Instance.new("Motor6D")
			mo.Name = "AntennaJoint"
			mo.Part0 = prev; mo.Part1 = p
			mo.C1 = foot
			mo.C0 = prev.CFrame:ToObjectSpace(p.CFrame * foot)
			mo:SetAttribute("Index", k)
			mo.Parent = p
			p.Anchored = false; p.Massless = true; p.CanCollide = false
			prev = p; n += 1
		end
	end
	return n
end
-- a gun barrel that recoils (Turret.Gun part with a "Recoil" attribute = how far it runs back, studs): hung on a
-- Motor6D "RecoilJoint" from the gun's Barrel (the part the gun elevates with), so the client (GunRecoil) can
-- slide it back along the bore after each shot and run it out again
function W.RigRecoil(m)
	local gun = m:FindFirstChild("Turret") and m.Turret:FindFirstChild("Gun")
	local barrel = gun and gun:FindFirstChild("Barrel")
	if not barrel then return end
	for _, p in gun:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("Recoil") and p ~= barrel then
			for _, j in m:GetDescendants() do
				if (j:IsA("WeldConstraint") or j:IsA("JointInstance")) and (j.Part0 == p or j.Part1 == p) then j:Destroy() end
			end
			local mo = Instance.new("Motor6D"); mo.Name = "RecoilJoint"
			mo.Part0 = barrel; mo.Part1 = p
			mo.C0 = barrel.CFrame:ToObjectSpace(p.CFrame); mo.C1 = CFrame.identity
			-- (the run-back direction in the joint's frame: back along the bore, i.e. the Barrel's +Z)
			mo:SetAttribute("Back", p.CFrame:VectorToObjectSpace(barrel.CFrame.LookVector * -1))
			mo:SetAttribute("Dist", p:GetAttribute("Recoil"))
			-- (the turret's second gun runs back only when IT fires)
			if p.Name:match("^GunTube2") then mo:SetAttribute("Second", true) end
			mo.Parent = p
			p.Anchored = false; p.Massless = true
		end
	end
end
-- hinged lids (a part with a "Hinge" attribute = the hinge point, root-local; the hinge runs along the root's X):
-- hung on a Motor6D "HingeJoint" from the Root so the client can swing it (GunRecoil: the Ho-Ri's roof plate lifts
-- as the breech rises when the gun is depressed)
function W.RigHinges(m, root)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and typeof(p:GetAttribute("Hinge")) == "Vector3" then
			for _, j in m:GetDescendants() do
				if (j:IsA("WeldConstraint") or j:IsA("JointInstance")) and (j.Part0 == p or j.Part1 == p) then j:Destroy() end
			end
			local hw = root.CFrame * CFrame.new(p:GetAttribute("Hinge"))
			local mo = Instance.new("Motor6D"); mo.Name = "HingeJoint"
			mo.Part0 = root; mo.Part1 = p
			mo.C0 = root.CFrame:ToObjectSpace(hw); mo.C1 = p.CFrame:ToObjectSpace(hw)
			mo.Parent = p
			p.Anchored = false; p.Massless = true
		end
	end
end
return W
