--[[
	Facade - dresses the bare outsides of buildings: windows (glass, frame, sill, shutters or carved surrounds),
	regional wall finishes and roof coverings, ridge caps. Only adds non-colliding detail parts just proud of a
	wall face (no overlaps with the wall, nothing for tanks or the path-finder to hit) and recolours / re-materials
	walls and roofs; footprints, collisions, interiors and garrisons are untouched.
	F.Run(areaId) -> summary. Idempotent: dressed buildings get the attribute "Facade" and are skipped.
]]
local F = {}
local M = Enum.Material
local function C(r, g, b) return Color3.fromRGB(r, g, b) end

-- per front: what a dressed building looks like
--  Wall/Roof: { colour(s), material } applied to wall / roof parts (nil = keep)
--  Win: window kind  "Shutter" (glass + 2 shutters), "Surround" (glass + carved white frame), "Lattice" (wooden
--       sliding screens), "Open" (dark opening + a propped flap, for huts)
local STYLE = {
	-- Lake Balaton / Hungary, 1945: whitewashed peasant houses with clay-tile roofs and green shutters
	Vienna = { Wall = { { C(236, 230, 214), C(228, 222, 204), C(240, 236, 224) }, M.Plaster }, Roof = { { C(166, 84, 56), C(150, 78, 54), C(178, 96, 64) }, M.RoofShingles },
		Win = "Shutter", Shutter = { C(58, 92, 62), C(70, 96, 70), C(96, 70, 46) }, Frame = C(110, 84, 60), Ridge = C(140, 70, 48) },
	-- Okinawa: coral-limestone walls under red Okinawan tile roofs pointed with white mortar
	Okinawa = { Wall = { { C(196, 182, 152), C(186, 172, 142), C(204, 190, 160) }, M.Limestone }, Roof = { { C(178, 74, 52), C(166, 66, 48), C(186, 86, 60) }, M.RoofShingles },
		Win = "Lattice", Frame = C(96, 70, 48), Ridge = C(232, 228, 216), Shisa = true },
	-- Saipan 1944: the Japanese sugar planters' houses - weathered board walls, grey-green or rust-red
	-- corrugated tin and dark tile roofs, sliding lattice windows
	JSaipan = { Wall = { { C(150, 126, 96), C(138, 116, 88), C(170, 150, 118), C(204, 196, 176) }, M.WoodPlanks }, Roof = { { C(98, 104, 96), C(150, 82, 58), C(70, 72, 74) }, M.CorrodedMetal },
		Win = "Lattice", Frame = C(84, 62, 44), Ridge = C(60, 60, 58) },
	-- Russian villages: log izbas with carved, painted window surrounds (nalichniki)
	Kursk = { Win = "Surround", Surround = { C(232, 228, 214), C(120, 160, 190), C(232, 228, 214) }, Shutter = { C(70, 110, 150), C(120, 150, 90) } },
	Moscow = { Win = "Surround", Surround = { C(232, 228, 214), C(120, 160, 190), C(232, 228, 214) }, Shutter = { C(70, 110, 150), C(120, 150, 90) } },
	-- Belgian / Norman stone and brick: white-framed windows with grey-blue or green shutters
	Bastogne = { Win = "Shutter", Shutter = { C(80, 96, 110), C(60, 80, 70), C(110, 60, 50) }, Frame = C(226, 222, 210) },
	Bulge = { Win = "Shutter", Shutter = { C(80, 96, 110), C(60, 80, 70) }, Frame = C(226, 222, 210) },
	Normandy = { Win = "Shutter", Shutter = { C(90, 110, 130), C(70, 96, 80), C(130, 120, 100) }, Frame = C(226, 222, 210) },
	DDay = { Win = "Shutter", Shutter = { C(90, 110, 130), C(70, 96, 80) }, Frame = C(226, 222, 210) },
	-- Pacific / New Guinea huts: unglazed openings with propped woven flaps
	Pacific = { Win = "Open" }, NewGuinea = { Win = "Open" },
	Stalingrad = { Win = "Shutter", Shutter = { C(80, 70, 60) }, Frame = C(200, 194, 180) },
	Berlin = { Win = "Shutter", Shutter = { C(70, 66, 60) }, Frame = C(200, 194, 180) },
	Tunisia = { Win = "Shutter", Shutter = { C(40, 90, 150), C(30, 110, 140) }, Frame = C(240, 236, 226) },
}
-- Iwo Jima: grey concrete, rusted tin
STYLE.JIwoJima = { Wall = { { C(130, 126, 118), C(118, 114, 106) }, M.Concrete }, Roof = { { C(96, 74, 58), C(80, 76, 72) }, M.CorrodedMetal }, Win = "Open", Frame = C(70, 64, 58), Ridge = C(60, 58, 56) }
-- Leyte: Filipino nipa huts - woven bamboo / palm-leaf walls under thick nipa-palm thatch, open windows
-- with propped flaps (the stone church keeps its own masonry and tile)
STYLE.JLeyte = { Wall = { { C(176, 150, 102), C(160, 136, 92), C(188, 164, 114) }, M.Fabric }, Roof = { { C(142, 120, 76), C(128, 108, 68), C(156, 132, 84) }, M.Grass },
	Win = "Open", Frame = C(96, 74, 50), Ridge = C(112, 92, 58) }
-- Peleliu: the Japanese garrison's buildings - concrete and coral block, tin roofs
STYLE.JPeleliu = STYLE.JSaipan
-- building kinds that get windows (ruins, bunkers, hedgerows, towers, mills stay as they are)
local DRESS = { Izba = true, Brick = true, Farm = true, StoneBarn = true, Hut = true, StiltHut = true, Barn = false, Ardennes = true, Cabin2 = true, Cabin4 = true, Cabin9 = true,
	Hut1 = true, Hut2 = true, Hut3 = true, Hut4 = true, Hut5 = true, RadioHut = true, ControlHut = true, FuelHut = false }
-- these get the regional wall / roof finish too
local REFINISH = { Izba = true, Farm = true, StoneBarn = true, Barn = true, Ardennes = true, Hut = true }
local function kindOf(m) return (m.Name:gsub("_R2", ""):gsub("_[-%d]+$", "")) end

local function P(parent, name, size, cf, col, mat, class)
	local p = Instance.new(class or "Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.CastShadow = false; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or M.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.Parent = parent
	return p
end

-- the outward faces a window can go on: { cf (centre of the face, -Z = outward, X along the face), len, h, bottomY }
local function facesOf(m, center)
	local out = {}
	-- the eave line: windows must stay below the lowest roof edge (roof wedges come down over gable walls)
	local eave = math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") and (d.Name:find("^Roof") or d.Name == "Eave" or d.Name == "Mansard") and not d:IsDescendantOf(m:FindFirstChild("Interior") or m) == false then end
		if d:IsA("BasePart") and (d.Name:find("^Roof") or d.Name == "Eave") then eave = math.min(eave, d.Position.Y - d.Size.Y / 2) end
	end
	local function addBox(part, thinOnly)
		local s = part.Size
		local cf = part.CFrame
		local axes = { { cf.RightVector, s.X }, { cf.UpVector, s.Y }, { cf.LookVector, s.Z } }
		for i, ax in axes do
			local n, thick = ax[1], ax[2]
			if math.abs(n.Y) < 0.2 then
				-- the other two axes: the most vertical one is the height, the other the length
				local o1, o2 = axes[(i % 3) + 1], axes[((i + 1) % 3) + 1]
				local hAx, lAx = o1, o2
				if math.abs(o2[1].Y) > math.abs(o1[1].Y) then hAx, lAx = o2, o1 end
				if math.abs(hAx[1].Y) > 0.9 then
					local H, len = hAx[2], lAx[2]
					if not thinOnly or thick < len * 0.5 then
						for _, sg in { -1, 1 } do
							local nrm = (n * sg) * Vector3.new(1, 0, 1)
							nrm = nrm.Unit
							local fc = part.Position + n * sg * thick / 2
							if (fc - center):Dot(nrm) > 0.3 then
								local fcf = CFrame.fromMatrix(fc, Vector3.yAxis:Cross(nrm).Unit, Vector3.yAxis, nrm)
								local bottom = part.Position.Y - H / 2
								local topY = math.min(part.Position.Y + H / 2, eave)
								table.insert(out, { CF = fcf, Len = len, H = topY - bottom, Bottom = bottom, Part = part })
							end
						end
					end
				end
			end
		end
	end
	local shell = m:FindFirstChild("Shell")
	if shell then
		for _, w in shell:GetChildren() do if w:IsA("BasePart") and w.Name == "Wall" then addBox(w, true) end end
	else
		local body = m:FindFirstChild("Body") or m:FindFirstChild("Walls") or m:FindFirstChild("Wall")
		if body and body:IsA("BasePart") then addBox(body, false) end
	end
	return out
end

local function window(parent, face, x, y, st, r, kind)
	if kind == "None" then return end
	-- face.CF: origin on the wall surface, +Z column = outward normal
	local function at(dx, dy, dz) return face.CF * CFrame.new(dx, dy, dz) end
	local w, h = 1.2, 1.5
	if kind == "Open" then
		P(parent, "Opening", Vector3.new(1.3, 1.0, 0.06), at(x, y, 0.04), C(30, 26, 20), M.SmoothPlastic)
		local flap = P(parent, "Flap", Vector3.new(1.5, 0.9, 0.08), at(x, y + 0.75, 0.3) * CFrame.Angles(math.rad(-35), 0, 0), C(150, 130, 84), M.Fabric)
		for _, sx in { -0.6, 0.6 } do P(parent, "Prop", Vector3.new(0.07, 0.9, 0.07), at(x + sx, y + 0.05, 0.3) * CFrame.Angles(math.rad(25), 0, 0), C(110, 84, 56), M.Wood) end
		return
	end
	if kind == "Lattice" then
		P(parent, "Pane", Vector3.new(1.6, 1.2, 0.06), at(x, y, 0.04), C(46, 38, 30), M.SmoothPlastic)
		for k = -2, 2 do P(parent, "Slat", Vector3.new(0.06, 1.2, 0.06), at(x + k * 0.32, y, 0.1), st.Frame, M.Wood) end
		for k = -1, 1 do P(parent, "Slat", Vector3.new(1.6, 0.06, 0.06), at(x, y + k * 0.35, 0.1), st.Frame, M.Wood) end
		P(parent, "Lintel", Vector3.new(1.9, 0.14, 0.18), at(x, y + 0.7, 0.09), st.Frame, M.Wood)
		return
	end
	-- glazed window with a frame, a cross bar and a sill
	P(parent, "Pane", Vector3.new(w, h, 0.06), at(x, y, 0.04), C(40, 48, 56), M.Glass)
	local frame = (kind == "Surround") and st.SurroundCol or (st.Frame or C(226, 222, 210))
	P(parent, "Frame", Vector3.new(w + 0.24, 0.12, 0.1), at(x, y + h / 2 + 0.06, 0.06), frame, M.Wood)
	P(parent, "Frame", Vector3.new(0.12, h, 0.1), at(x - w / 2 - 0.06, y, 0.06), frame, M.Wood)
	P(parent, "Frame", Vector3.new(0.12, h, 0.1), at(x + w / 2 + 0.06, y, 0.06), frame, M.Wood)
	P(parent, "Mullion", Vector3.new(0.07, h, 0.08), at(x, y, 0.06), frame, M.Wood)
	P(parent, "Transom", Vector3.new(w, 0.07, 0.08), at(x, y + h * 0.18, 0.06), frame, M.Wood)
	P(parent, "Sill", Vector3.new(w + 0.5, 0.12, 0.3), at(x, y - h / 2 - 0.06, 0.15), frame:Lerp(C(120, 116, 106), 0.3), M.Concrete)
	if kind == "Surround" then
		-- carved nalichnik: a pointed pediment over the window and a skirt under it
		P(parent, "Pediment", Vector3.new(w + 0.7, 0.32, 0.12), at(x, y + h / 2 + 0.32, 0.07), frame, M.Wood)
		P(parent, "PedimentTop", Vector3.new(w * 0.5, 0.22, 0.12), at(x, y + h / 2 + 0.58, 0.07), frame, M.Wood)
		P(parent, "Skirt", Vector3.new(w + 0.4, 0.26, 0.1), at(x, y - h / 2 - 0.3, 0.06), frame, M.Wood)
	end
	if st.Shutter then
		local sc = st.ShutterCol
		for _, sx in { -1, 1 } do
			P(parent, "Shutter", Vector3.new(0.6, h + 0.1, 0.07), at(x + sx * (w / 2 + 0.45), y, 0.08), sc, M.WoodPlanks)
		end
	end
end

local function dress(m, st, r, kind)
	local cf, size = m:GetBoundingBox()
	local center = cf.Position
	local deco = Instance.new("Model"); deco.Name = "Facade"
	st.ShutterCol = st.Shutter and st.Shutter[r:NextInteger(1, #st.Shutter)] or nil
	st.SurroundCol = st.Surround and st.Surround[r:NextInteger(1, #st.Surround)] or nil
	-- doors: keep windows clear of them
	local doors = {}
	for _, d in m:GetChildren() do if d:IsA("BasePart") and (d.Name == "Door" or d.Name == "BarnDoor") then table.insert(doors, d) end end
	local placed = 0
	for _, face in facesOf(m, center) do
		if face.H >= (st.Win == "Open" and 2.2 or 2.6) and face.Len >= 2.2 then
			local winKind = st.Win
			local pitch = 3.0
			local n = math.max(1, math.floor((face.Len - 0.8) / pitch))
			local storeys = face.H >= 6.5 and 2 or 1
			for sto = 1, storeys do
				local yLocal = (face.Bottom - face.CF.Position.Y) + (sto == 1 and math.min(face.H * 0.55, 2.4, face.H - 1.1) or face.H * 0.72)
				if yLocal + (face.Bottom - face.CF.Position.Y) * 0 + 1.0 > (face.Bottom - face.CF.Position.Y) + face.H - 0.2 then yLocal = -1e9 end
				for k = 0, n - 1 do
					local x = -face.Len / 2 + (k + 0.5) * face.Len / n
					local world = (face.CF * CFrame.new(x, yLocal, 0)).Position
					local clear = true
					for _, d in doors do if (Vector3.new(world.X, 0, world.Z) - Vector3.new(d.Position.X, 0, d.Position.Z)).Magnitude < 1.9 then clear = false end end
					-- (a window has to fit on the wall with room for its shutters)
					if clear and yLocal > -1e8 and winKind ~= "None" and math.abs(x) + 1.3 <= face.Len / 2 then window(deco, face, x, yLocal, st, r, winKind); placed += 1 end
				end
			end
		end
	end
	-- regional finish on walls and roof
	if REFINISH[kind] then
		for _, d in m:GetDescendants() do
			if d:IsA("BasePart") and not d:IsDescendantOf(m:FindFirstChild("Interior") or deco) and d.Parent ~= m:FindFirstChild("Nav") then
				if st.Wall and (d.Name == "Wall" or d.Name == "Body") then d.Color = st.Wall[1][r:NextInteger(1, #st.Wall[1])]; d.Material = st.Wall[2] end
				if st.Roof and d.Name:find("^Roof") then d.Color = st.Roof[1][r:NextInteger(1, #st.Roof[1])]; d.Material = st.Roof[2] end
			end
		end
		-- ridge cap along the top of a gable roof
		local roofs = {}
		for _, d in m:GetChildren() do if d:IsA("WedgePart") and d.Name == "Roof" then table.insert(roofs, d) end end
		if #roofs == 2 and st.Ridge then
			local a, b = roofs[1], roofs[2]
			local top = math.max(a.Position.Y + a.Size.Y / 2, b.Position.Y + b.Size.Y / 2)
			local mid = (a.Position + b.Position) / 2
			local len = a.Size.X
			local ridge = P(deco, "Ridge", Vector3.new(len, 0.28, 0.5), CFrame.new(mid.X, top + 0.1, mid.Z) * (a.CFrame - a.Position), st.Ridge, st.Roof and st.Roof[2] or M.Slate)
			if st.Shisa then
				-- the guardian lion-dog on the ridge
				local s = P(deco, "Shisa", Vector3.new(0.45, 0.6, 0.6), ridge.CFrame * CFrame.new(len * 0.3, 0.42, 0), C(170, 120, 80), M.Slate)
				P(deco, "ShisaHead", Vector3.new(0.4, 0.38, 0.4), s.CFrame * CFrame.new(0, 0.4, -0.15), C(170, 120, 80), M.Slate)
			end
		end
	end
	deco.Parent = m
	m:SetAttribute("Facade", true)
	return placed
end

function F.Run(id)
	local A = workspace.Areas:FindFirstChild(id)
	local st = STYLE[id]
	if not A or not st then return id .. ": no area / style" end
	local r = Random.new(#id * 977 + 3)
	local n, wins = 0, 0
	for _, m in A.Buildings:GetChildren() do
		local k = kindOf(m)
		if not m:GetAttribute("Facade") and (DRESS[k] or REFINISH[k]) then
			-- leave buildings that already have their own windows alone (but still refinish them)
			local has = false
			local interior = m:FindFirstChild("Interior")
			for _, d in m:GetDescendants() do if d:IsA("BasePart") and d.Material == M.Glass and not (interior and d:IsDescendantOf(interior)) then has = true break end end
			local local_st = setmetatable({}, { __index = st })
			if has or not DRESS[k] then local_st.Win = "None" end
			local ok, placed = pcall(dress, m, local_st, r, k)
			if ok then n += 1; wins += placed else warn("Facade " .. m:GetFullName() .. ": " .. tostring(placed)) end
		end
	end
	return string.format("%s: %d buildings dressed, %d windows", id, n, wins)
end
F.Style = STYLE
return F
