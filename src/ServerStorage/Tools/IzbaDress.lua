--[[
	IzbaDress - turns the plank-box izbas of the Russian fronts into proper log houses:
	  * horizontal round-log courses on every outer wall (dark chinking showing between them), cut around the
	    windows and doors; the Facade windows are moved out to sit on the logs
	  * the roof made distinct from the walls: grey weathered boards or green-painted tin, white carved
	    bargeboards along the gable edges, a brick chimney on the ridge, and snow on the roof (winter fronts)
	  * a grey stone foundation instead of the black plinth
	Detail parts never collide and never overlap the walls (they sit on the faces). Footprints untouched.
	I.Run(areaId, winter) -> summary. Idempotent (attribute "Logs").
]]
local I = {}
local M = Enum.Material
local function C(r, g, b) return Color3.fromRGB(r, g, b) end
local LOG = { C(122, 92, 64), C(112, 84, 58), C(132, 100, 70) }
local CHINK = C(86, 64, 46)
local LOGH, GAP, THICK = 0.52, 0.06, 0.22

local function P(parent, name, size, cf, col, mat, class, shape)
	local p = Instance.new(class or "Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	if shape then p.Shape = shape end
	p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.Parent = parent
	return p
end

local function faces(m, center, eave)
	local out = {}
	local function addBox(part, thinOnly)
		local s, cf = part.Size, part.CFrame
		local axes = { { cf.RightVector, s.X }, { cf.UpVector, s.Y }, { cf.LookVector, s.Z } }
		for i, ax in axes do
			local n, thick = ax[1], ax[2]
			if math.abs(n.Y) < 0.2 then
				local o1, o2 = axes[(i % 3) + 1], axes[((i + 1) % 3) + 1]
				local hAx, lAx = o1, o2
				if math.abs(o2[1].Y) > math.abs(o1[1].Y) then hAx, lAx = o2, o1 end
				if math.abs(hAx[1].Y) > 0.9 and (not thinOnly or thick < lAx[2] * 0.5) then
					for _, sg in { -1, 1 } do
						local nrm = ((n * sg) * Vector3.new(1, 0, 1)).Unit
						local fc = part.Position + n * sg * thick / 2
						if (fc - center):Dot(nrm) > 0.3 then
							local bottom = part.Position.Y - hAx[2] / 2
							table.insert(out, { CF = CFrame.fromMatrix(fc, Vector3.yAxis:Cross(nrm).Unit, Vector3.yAxis, nrm), Len = lAx[2], Bottom = bottom,
								Top = math.min(part.Position.Y + hAx[2] / 2, eave), Nrm = nrm })
						end
					end
				end
			end
		end
	end
	local shell = m:FindFirstChild("Shell")
	if shell then for _, w in shell:GetChildren() do if w:IsA("BasePart") and w.Name == "Wall" then addBox(w, true) end end
	else local b = m:FindFirstChild("Body"); if b and b:IsA("BasePart") then addBox(b, false) end end
	return out
end

local function dress(m, r, winter)
	local cf0, size0 = m:GetBoundingBox()
	local center = cf0.Position
	local eave = math.huge
	for _, d in m:GetChildren() do if d:IsA("BasePart") and (d.Name:find("^Roof") or d.Name == "Eave") then eave = math.min(eave, d.Position.Y - d.Size.Y / 2) end end
	local fac = m:FindFirstChild("Facade")
	local logs = Instance.new("Model"); logs.Name = "Logs"
	local logCol = LOG[r:NextInteger(1, #LOG)]
	-- walls behind the logs become the dark chinking
	local shell = m:FindFirstChild("Shell")
	for _, w in (shell and shell:GetChildren() or { m:FindFirstChild("Body") }) do if w and w:IsA("BasePart") then w.Color = CHINK; w.Material = M.Wood end end
	local doors = {}
	for _, d in m:GetChildren() do if d:IsA("BasePart") and (d.Name == "Door" or d.Name == "BarnDoor") then table.insert(doors, d) end end
	for _, f in faces(m, center, eave) do
		local inv = f.CF
		-- holes: windows (pane + its frame and shutters) and doors on this face
		local holes = {}
		local onFace = {}
		if fac then
			for _, p in fac:GetChildren() do
				if p:IsA("BasePart") then
					local l = inv:PointToObjectSpace(p.Position)
					if l.Z > -0.05 and l.Z < 0.5 and math.abs(l.X) <= f.Len / 2 + 0.2 and p.Position.Y < f.Top + 0.6 and p.Position.Y > f.Bottom - 0.2 then
						table.insert(onFace, p)
						if p.Name == "Pane" then table.insert(holes, { l.X - 1.45, l.X + 1.45, l.Y - 1.25, l.Y + 1.4 }) end
					end
				end
			end
		end
		for _, d in doors do
			local l = inv:PointToObjectSpace(d.Position)
			if math.abs(l.Z) < 0.6 and math.abs(l.X) < f.Len / 2 then table.insert(holes, { l.X - d.Size.X / 2 - 0.15, l.X + d.Size.X / 2 + 0.15, l.Y - d.Size.Y / 2 - 0.1, l.Y + d.Size.Y / 2 + 0.2 }) end
		end
		-- the log courses
		local y0 = f.Bottom - f.CF.Position.Y
		local yTop = f.Top - f.CF.Position.Y
		local xL, xR = -f.Len / 2 + 0.3, f.Len / 2 - 0.3
		local y = y0 + LOGH / 2
		while y + LOGH / 2 <= yTop + 0.01 do
			-- this course, cut around every hole it crosses
			local segs = { { xL, xR } }
			for _, h in holes do
				if y + LOGH / 2 > h[3] and y - LOGH / 2 < h[4] then
					local ns = {}
					for _, s in segs do
						if h[2] <= s[1] or h[1] >= s[2] then table.insert(ns, s)
						else
							if h[1] > s[1] then table.insert(ns, { s[1], h[1] }) end
							if h[2] < s[2] then table.insert(ns, { h[2], s[2] }) end
						end
					end
					segs = ns
				end
			end
			for _, s in segs do
				local L = s[2] - s[1]
				if L > 0.35 then
					local col = logCol:Lerp(C(80, 64, 48), r:NextNumber(0, 0.25))
					P(logs, "Log", Vector3.new(L, LOGH - GAP, THICK), f.CF * CFrame.new((s[1] + s[2]) / 2, y, THICK / 2 + 0.005), col, M.Wood)
				end
			end
			y += LOGH
		end
		-- corner boards over the log ends (each face's own ends, so neighbours never overlap)
		for _, sx in { -1, 1 } do
			P(logs, "Corner", Vector3.new(0.3, yTop - y0, THICK + 0.06), f.CF * CFrame.new(sx * (f.Len / 2 - 0.15), (y0 + yTop) / 2, (THICK + 0.06) / 2 + 0.005), logCol:Lerp(C(60, 48, 36), 0.3), M.Wood)
		end
		-- the windows / door trim move out to sit on the logs
		for _, p in onFace do p.CFrame = p.CFrame + f.Nrm * (THICK + 0.01) end
	end
	-- roof: weathered grey boards or green-painted tin, white bargeboards, chimney, snow
	local tin = false
	local roofCol = tin and C(78, 104, 82) or C(150, 146, 134)
	local roofMat = tin and M.CorrodedMetal or M.WoodPlanks
	local wedges = {}
	for _, d in m:GetChildren() do
		if d:IsA("BasePart") and d.Name:find("^Roof") then
			d.Color = roofCol; d.Material = roofMat
			if d:IsA("WedgePart") then table.insert(wedges, d) end
		end
	end
	local ridgeTop, ridgeAt = -math.huge, nil
	for _, w in wedges do
		local s = w.Size
		local run, rise = s.Z, s.Y
		local th = math.atan2(rise, run)
		local hyp = math.sqrt(run * run + rise * rise)
		local slope = w.CFrame * CFrame.Angles(-th, 0, 0)          -- Y = the slope's outward normal
		-- white carved bargeboards along both gable edges
		for _, sx in { -1, 1 } do P(logs, "Bargeboard", Vector3.new(0.12, 0.34, hyp), slope * CFrame.new(sx * (s.X / 2 + 0.06), 0.02, 0), C(232, 228, 214), M.Wood) end
		if winter then P(logs, "Snow", Vector3.new(s.X - 0.2, 0.22, hyp - 0.15), slope * CFrame.new(0, 0.11 + 0.005, 0.05), C(236, 240, 244), M.Snow) end
		local top = w.Position.Y + s.Y / 2
		if top > ridgeTop then ridgeTop = top; ridgeAt = w end
	end
	if ridgeAt then
		-- chimney standing on the ridge, a third of the way along
		local back = (ridgeAt.CFrame * CFrame.new(0, ridgeAt.Size.Y / 2, ridgeAt.Size.Z / 2)).Position
		local along = ridgeAt.CFrame.RightVector
		local base = Vector3.new(back.X, ridgeTop, back.Z) + along * ridgeAt.Size.X * 0.22
		P(logs, "Chimney", Vector3.new(0.8, 1.5, 0.8), CFrame.new(base + Vector3.new(0, 0.75 + (winter and 0.25 or 0), 0)) * (ridgeAt.CFrame - ridgeAt.Position), C(150, 82, 62), M.Brick)
		P(logs, "ChimneyCap", Vector3.new(1.0, 0.18, 1.0), CFrame.new(base + Vector3.new(0, 1.59 + (winter and 0.25 or 0), 0)) * (ridgeAt.CFrame - ridgeAt.Position), C(110, 64, 50), M.Brick)
	end
	-- stone foundation
	for _, d in m:GetChildren() do if d:IsA("BasePart") and d.Name == "Plinth" then d.Color = C(118, 114, 106); d.Material = M.Cobblestone end end
	logs.Parent = m
	m:SetAttribute("Logs", true)
end

function I.Run(id, winter)
	local A = workspace.Areas:FindFirstChild(id)
	if not A then return id .. ": no area" end
	local r = Random.new(#id * 331 + 17)
	local n = 0
	for _, m in A.Buildings:GetChildren() do
		if m.Name:find("^Izba") and not m:GetAttribute("Logs") then
			local ok, e = pcall(dress, m, r, winter)
			if ok then n += 1 else warn("IzbaDress " .. m:GetFullName() .. ": " .. tostring(e)) end
		end
	end
	return id .. ": " .. n .. " izbas"
end
return I
