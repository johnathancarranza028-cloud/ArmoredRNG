--[[
	NetSway — the camouflage nets on assault guns / tank destroyers / artillery move like cloth.
	The server builds each net (SquadServer camoNet) as welded pieces, each with attribute W: how freely it
	hangs (0 = lying on the hull, 1 = drape, more for the hem). Here, for nets near the camera, we draw a local,
	anchored copy of every piece and hide the welded original, then each frame move the copies by:
	  • inertia: the net lags the hull - it swings back when the vehicle pulls away, forward when it brakes,
	    outward in turns - a damped spring per vehicle excited by the hull's acceleration
	  • the gun: each shot (CombatFX sets RecoilT) kicks the net up and back, and it ripples down from the front
	  • the wave: the swing reaches each piece a moment later the further back it is, so it ripples
	  • wind: a slow flutter on the loose hem
	  • settling: a net that appears drops onto the vehicle and bounces into place
]]
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local squads = workspace:WaitForChild("Squads")
local NEAR, FAR = 70, 160         -- full rate inside NEAR, half rate out to FAR, frozen beyond

local nets = {}                    -- [netModel] = state
local fx = Instance.new("Folder"); fx.Name = "NetFX"; fx.Parent = workspace

local function setup(net)
	if nets[net] then return end
	local m = net.Parent
	local root = m and m:FindFirstChild("Root")
	if not root then return end
	-- each piece rides its anchor (the part it's welded to: the hull, the TurretBase so it traverses, the
	-- barrel so it elevates); the swing is still driven by the hull's motion
	local st = { net = net, model = m, root = root, parts = {}, copies = {}, rel = {}, w = {}, lag = {}, anchor = {},
		S = Vector3.zero, V = Vector3.zero, lastPos = nil, lastVel = Vector3.zero, born = os.clock(), hist = {}, histT = {}, last = 0 }
	local R = root.CFrame
	-- the net's front-to-back extent (for the ripple delay)
	local zmin, zmax = math.huge, -math.huge
	for _, p in net:GetDescendants() do
		if p:IsA("BasePart") then local z = R:PointToObjectSpace(p.Position).Z; zmin = math.min(zmin, z); zmax = math.max(zmax, z) end
	end
	-- (each net's copies in their own folder, tagged with the vehicle: TankDriver hides them with the rest of the
	--  tank when you look through its gunsight - left out, the swinging strands hung across the sight)
	local holder = Instance.new("Folder"); holder.Name = "Net"
	local of = Instance.new("ObjectValue"); of.Name = "Of"; of.Value = m; of.Parent = holder
	holder.Parent = fx
	st.holder = holder
	for _, p in net:GetDescendants() do
		-- only the loose pieces swing (sides, hem, strands, tassels); the net lying on the deck stays as it is,
		-- welded - it barely moves anyway, and copying every piece cost a lot of frame time
		if p:IsA("BasePart") and (p:GetAttribute("W") or 0.4) >= 0.3 then
			local c = p:Clone()
			for _, k in c:GetChildren() do k:Destroy() end
			c.Anchored = true; c.CanCollide = false; c.CanQuery = false; c.CanTouch = false
			c.Parent = holder
			p.LocalTransparencyModifier = 1
			table.insert(st.parts, p)
			table.insert(st.copies, c)
			local wc = p:FindFirstChildOfClass("WeldConstraint")
			local anchor = (wc and wc.Part0 and wc.Part0 ~= p) and wc.Part0 or root
			table.insert(st.anchor, anchor)
			local rel = anchor.CFrame:ToObjectSpace(p.CFrame)
			table.insert(st.rel, rel)
			table.insert(st.w, p:GetAttribute("W") or 0.4)
			-- pieces further back feel the swing later (front of the net = -Z)
			local zr = R:PointToObjectSpace(p.Position).Z
			table.insert(st.lag, math.clamp((zr - zmin) / math.max(1, zmax - zmin), 0, 1) * 0.18)
		end
	end
	nets[net] = st
	local function drop()
		if not nets[net] then return end
		nets[net] = nil
		for _, c in st.copies do c:Destroy() end
		if st.holder then st.holder:Destroy() end
		for _, p in st.parts do if p.Parent then p.LocalTransparencyModifier = 0 end end
	end
	net.AncestryChanged:Connect(function() if not net:IsDescendantOf(workspace) then drop() end end)
	m:GetAttributeChangedSignal("Destroyed"):Connect(function() if m:GetAttribute("Destroyed") then drop() end end)
end

-- a big net arrives in batches: wait until all its pieces are here (the server stamps how many) before taking it
local pending = {}
local function scan(o)
	if o:IsA("Model") and o.Name == "CamoNet" and not pending[o] then
		pending[o] = true
		task.spawn(function()
			local want = o:GetAttribute("Pieces") or 0
			local t0 = os.clock()
			while o.Parent and #o:GetChildren() < want and os.clock() - t0 < 6 do task.wait(0.1) end
			pending[o] = nil
			if o.Parent then setup(o) end
		end)
	end
end
for _, d in squads:GetDescendants() do scan(d) end
squads.DescendantAdded:Connect(scan)

-- the swing value S at time t-lag (a short history so the ripple runs down the net)
local function past(st, lag)
	if lag <= 0 or #st.hist == 0 then return st.S end
	local want = os.clock() - lag
	for k = #st.histT, 1, -1 do if st.histT[k] <= want then return st.hist[k] end end
	return st.hist[1]
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 1 / 20)
	local cam = workspace.CurrentCamera.CFrame.Position
	local now = os.clock()
	local parts, cfs = {}, {}
	for net, st in nets do
		local root = st.root
		if not root.Parent then continue end
		local R = root.CFrame
		local dist = (R.Position - cam).Magnitude
		if dist > FAR then continue end
		if dist > NEAR and now - st.last < 1 / 30 then continue end
		local sdt = now - st.last; st.last = now
		sdt = math.clamp(sdt, 1 / 240, 1 / 15)
		-- the hull's acceleration, in its own frame
		local pos = R.Position
		local vel = st.lastPos and (pos - st.lastPos) / sdt or Vector3.zero
		st.lastPos = pos
		local acc = (vel - st.lastVel) / sdt
		st.lastVel = st.lastVel:Lerp(vel, 0.5)
		local aL = R:VectorToObjectSpace(acc)
		aL = Vector3.new(math.clamp(aL.X, -40, 40), math.clamp(aL.Y, -40, 40), math.clamp(aL.Z, -40, 40))
		-- spring: S is how far the loose net is swung (hull-local studs); it's thrown opposite to the acceleration
		local K, D = 38, 5.5
		local F = -st.S * K - st.V * D - aL * 0.045
		-- gun recoil: an up-and-back kick
		local rt = st.model:GetAttribute("RecoilT")
		if rt and rt ~= st.lastRecoil and now - rt < 0.2 then
			st.lastRecoil = rt
			st.V += Vector3.new((math.random() - 0.5) * 2, 4.5, 5.5)
		end
		st.V += F * sdt
		st.S += st.V * sdt
		st.S = Vector3.new(math.clamp(st.S.X, -0.9, 0.9), math.clamp(st.S.Y, -0.5, 0.7), math.clamp(st.S.Z, -0.9, 0.9))
		table.insert(st.hist, st.S); table.insert(st.histT, now)
		while #st.histT > 2 and now - st.histT[1] > 0.3 do table.remove(st.hist, 1); table.remove(st.histT, 1) end
		-- settling: dropped on from above, bounces into place over ~0.8 s
		local age = now - st.born
		local fall = age < 0.9 and (math.exp(-6 * age) * math.cos(14 * age) * 1.4) or 0
		for k, c in st.copies do
			local w = st.w[k]
			local s = past(st, st.lag[k])
			-- wind flutter on the loose parts
			local flutter = w > 0.3 and math.sin(now * 3.1 + k * 0.7) * 0.03 * w or 0
			local off = s * w + Vector3.new(flutter, fall * (0.4 + w), flutter * 0.6)
			local rel = st.rel[k]
			-- loose strips also tilt with the swing (hanging pieces swing from their top)
			local tilt = CFrame.Angles(s.Z * w * 0.5, 0, -s.X * w * 0.5)
			table.insert(parts, c)
			local an = st.anchor[k]
			if an == root then
				table.insert(cfs, R * CFrame.new(off) * rel * tilt)
			else
				-- (offset in the hull's frame, then the piece where its anchor now is)
				table.insert(cfs, (CFrame.new(R:VectorToWorldSpace(off)) * an.CFrame) * rel * tilt)
			end
		end
	end
	if #parts > 0 then workspace:BulkMoveTo(parts, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
end)
