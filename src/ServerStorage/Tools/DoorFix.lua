--[[
	DoorFix - makes sure the garrison can actually walk in and out of every enterable building.
	For each building with a Nav graph ("In" / "Out" nodes):
	  1. the doorway itself (In -> Out, plus a step outside) must be free of solid parts. The building's own
	     blockers are cleared: a plinth / sill course / solid arch across the door is carved open, furniture
	     standing in the way is removed.
	  2. the step outside must be open ground with a walkable route to the nearest road. If the door opens
	     straight into a neighbouring building (row houses built hard against each other) a new door is cut in
	     the best free facade instead, the In / Out nodes are moved there and re-linked to the nearest
	     ground-floor node of the graph.
	D.Run(areaName) -> report
]]
local PFS = game:GetService("PathfindingService")
local D = {}
local CLEAR_W, CLEAR_H = 1.7, 2.9

local function flat(v) return Vector3.new(v.X, 0, v.Z) end

local function solids(area, cf, size, onlyIn)
	local op = OverlapParams.new()
	if onlyIn then
		op.FilterType = Enum.RaycastFilterType.Include; op.FilterDescendantsInstances = onlyIn
	else
		op.FilterType = Enum.RaycastFilterType.Exclude
		op.FilterDescendantsInstances = { area:FindFirstChild("Zones"), area:FindFirstChild("Ground"), workspace.Terrain, area:FindFirstChild("TankNoGo"), area:FindFirstChild("Boundary"), area:FindFirstChild("Border") }
	end
	local out = {}
	for _, p in workspace:GetPartBoundsInBox(cf, size, op) do
		if p.CanCollide and p.Transparency < 1 and not p:FindFirstAncestor("Nav") and not p:FindFirstAncestor("Rails") then table.insert(out, p) end
	end
	return out
end

local function carve(p, c, u, w, y0, y1)
	if not (p:IsA("Part") and p.Shape == Enum.PartType.Block) then p:Destroy() return end
	local cf, s = p.CFrame, p.Size
	local ax = math.abs(cf.RightVector:Dot(u)) > math.abs(cf.LookVector:Dot(u)) and "X" or "Z"
	local lc = cf:PointToObjectSpace(c)
	local a = ax == "X" and lc.X or lc.Z
	local half = (ax == "X" and s.X or s.Z) / 2
	local a0, a1 = math.max(-half, a - w / 2), math.min(half, a + w / 2)
	local b0 = math.max(-s.Y / 2, (y0 - cf.Position.Y)); local b1 = math.min(s.Y / 2, (y1 - cf.Position.Y))
	if a0 >= a1 or b0 >= b1 then return end
	local function piece(pa0, pa1, pb0, pb1)
		if pa1 - pa0 < 0.05 or pb1 - pb0 < 0.05 then return end
		local q = p:Clone()
		for _, ch in q:GetChildren() do if not ch:IsA("Texture") then ch:Destroy() end end
		local mid = (pa0 + pa1) / 2
		if ax == "X" then
			q.Size = Vector3.new(pa1 - pa0, pb1 - pb0, s.Z); q.CFrame = cf * CFrame.new(mid, (pb0 + pb1) / 2, 0)
		else
			q.Size = Vector3.new(s.X, pb1 - pb0, pa1 - pa0); q.CFrame = cf * CFrame.new(0, (pb0 + pb1) / 2, mid)
		end
		q.Parent = p.Parent
	end
	piece(-half, a0, -s.Y / 2, s.Y / 2)
	piece(a1, half, -s.Y / 2, s.Y / 2)
	piece(a0, a1, -s.Y / 2, b0)
	piece(a0, a1, b1, s.Y / 2)
	p:Destroy()
end
D.Carve = carve

local function nodes(nav)
	local t = {}
	for _, p in nav:GetChildren() do if p.Name == "Nav" and p:GetAttribute("Id") then t[p:GetAttribute("Id")] = p end end
	return t
end
local function links(p) local l = {} for id in string.gmatch(p:GetAttribute("Links") or "", "[^,]+") do table.insert(l, id) end return l end
local function setLinks(p, l) p:SetAttribute("Links", table.concat(l, ",")) end

local function routeOut(area, from)
	local best, bd
	for _, r in area.Ground:GetChildren() do
		if r.Name == "Road" and r:IsA("BasePart") then
			local l = r.CFrame:PointToObjectSpace(from)
			local q = r.CFrame:PointToWorldSpace(Vector3.new(math.clamp(l.X, -r.Size.X / 2 + 1, r.Size.X / 2 - 1), 0, math.clamp(l.Z, -r.Size.Z / 2, r.Size.Z / 2)))
			local d = flat(q - from).Magnitude
			if not bd or d < bd then best, bd = Vector3.new(q.X, from.Y, q.Z), d end
		end
	end
	if not best or bd < 1 then return true end
	local path = PFS:CreatePath({ AgentRadius = 0.6, AgentHeight = 2.8, AgentCanJump = false, WaypointSpacing = 3 })
	local ok = pcall(function() path:ComputeAsync(from, best) end)
	return ok and path.Status == Enum.PathStatus.Success
end

local function clearDoor(area, b, inP, outP, report)
	local n = flat(outP - inP).Unit
	local u = Vector3.yAxis:Cross(n)
	local floorY = math.min(inP.Y, outP.Y) - 0.2
	local len = flat(outP - inP).Magnitude + 1.2
	local mid = (flat(inP) + flat(outP)) / 2 + n * 0.6 + Vector3.new(0, floorY + CLEAR_H / 2 + 0.05, 0)
	local cf = CFrame.fromMatrix(mid, u, Vector3.yAxis)
	local blockers = solids(area, cf, Vector3.new(CLEAR_W, CLEAR_H, len), { b })
	for _, p in blockers do
		if p.Parent then
			if p.Name == "Plinth" or p.Name == "Floorboards" or p.Name == "Floor" then
				if p.Position.Y + p.Size.Y / 2 < floorY + 0.5 then p.CanCollide = false; report.plinth += 1 end
			elseif p:FindFirstAncestor("Interior") then
				report.furniture += 1; p:Destroy()
			else
				carve(p, mid, u, CLEAR_W + 0.1, floorY, floorY + CLEAR_H + 0.05)
				report.carved += 1
			end
		end
	end
end

local function doorOK(area, b, inP, outP)
	local n = flat(outP - inP).Unit
	local u = Vector3.yAxis:Cross(n)
	local floorY = math.min(inP.Y, outP.Y) - 0.2
	local step = flat(outP) + n * 0.8 + Vector3.new(0, floorY + CLEAR_H / 2 + 0.25, 0)
	local hits = solids(area, CFrame.fromMatrix(step, u, Vector3.yAxis), Vector3.new(CLEAR_W, CLEAR_H - 0.4, 2.2))
	for _, h in hits do if not h:IsDescendantOf(b) then return false, "outside blocked by " .. h:GetFullName():gsub("^Workspace%.Areas%.%w+%.", "") end end
	if not routeOut(area, Vector3.new(outP.X, floorY + 0.4, outP.Z) + n * 1.2) then return false, "no route to a road" end
	return true
end

local function relocate(area, b, nav, N, report)
	local cf, size
	local shell = b:FindFirstChild("Shell")
	if shell then cf, size = shell:GetBoundingBox() else cf, size = b:GetBoundingBox() end
	cf = CFrame.new(cf.Position) * (cf - cf.Position)
	local oldIn, oldOut = N.In, N.Out
	local floorY = oldOut.Position.Y - 0.2
	local ground = {}
	for id, p in N do if id ~= "In" and id ~= "Out" and math.abs(p.Position.Y - oldIn.Position.Y) < 0.6 then table.insert(ground, { id, p }) end end
	if #ground == 0 then return false end
	local best
	for _, side in { { cf.RightVector, size.X / 2, cf.LookVector, size.Z }, { -cf.RightVector, size.X / 2, cf.LookVector, size.Z },
		{ cf.LookVector, size.Z / 2, cf.RightVector, size.X }, { -cf.LookVector, size.Z / 2, cf.RightVector, size.X } } do
		local nrm, half, along, len = side[1], side[2], side[3], side[4]
		for _, g in ground do
			local gp = g[2].Position
			local rel = flat(gp - cf.Position)
			local a = math.clamp(rel:Dot(along), -math.max(0, len / 2 - 1.3), math.max(0, len / 2 - 1.3))
			local face = flat(cf.Position) + along * a + nrm * half
			local inP = Vector3.new(face.X, gp.Y, face.Z) - nrm * 1.0
			local outP = Vector3.new(face.X, gp.Y, face.Z) + nrm * 1.6
			local d = flat(gp - inP).Magnitude
			if doorOK(area, b, inP, outP) then
				local mid = (gp + inP) / 2 + Vector3.new(0, 1.3, 0)
				local inner = 0
				if d > 0.3 then
					for _, h in solids(area, CFrame.lookAt(mid, mid + flat(inP - gp).Unit), Vector3.new(0.9, 2.0, math.max(0.1, d - 0.2)), { b }) do
						if not h:FindFirstAncestor("Interior") or h.Name == "Partition" then inner += 1 end
					end
				end
				if inner == 0 and (not best or d < best.d) then best = { d = d, id = g[1], inP = inP, outP = outP, nrm = nrm } end
			end
		end
	end
	if not best then return false end
	for _, id in links(oldIn) do
		local p = N[id]
		if p and id ~= "Out" then
			local l = {}
			for _, x in links(p) do if x ~= "In" then table.insert(l, x) end end
			setLinks(p, l)
		end
	end
	oldIn.CFrame = CFrame.new(best.inP); oldOut.CFrame = CFrame.new(best.outP)
	setLinks(oldIn, { "Out", best.id })
	local l = links(N[best.id]); table.insert(l, "In"); setLinks(N[best.id], l)
	for _, w in b:GetDescendants() do
		if w:IsA("BasePart") and (w.Name == "Window" or w.Name == "BlownWindow" or w.Name == "Frame" or w.Name == "Sill" or w.Name == "Tape" or w.Name == "Shutter")
			and flat(w.Position - (best.inP + best.outP) / 2).Magnitude < 1.6 and w.Position.Y < floorY + CLEAR_H + 0.5 then w:Destroy() end
	end
	clearDoor(area, b, best.inP, best.outP, report)
	report.moved += 1
	return true
end

function D.Run(areaName)
	local area = workspace.Areas[areaName]
	local report = { checked = 0, carved = 0, plinth = 0, furniture = 0, moved = 0, stuck = {} }
	for _, b in area.Buildings:GetChildren() do
		local nav = b:FindFirstChild("Nav")
		if nav then
			local N = nodes(nav)
			if N.In and N.Out then
				report.checked += 1
				clearDoor(area, b, N.In.Position, N.Out.Position, report)
				local ok, why = doorOK(area, b, N.In.Position, N.Out.Position)
				if not ok then
					if not relocate(area, b, nav, N, report) then table.insert(report.stuck, b.Name .. " (" .. tostring(why) .. ")") end
				end
			end
		end
	end
	return report
end

return D
