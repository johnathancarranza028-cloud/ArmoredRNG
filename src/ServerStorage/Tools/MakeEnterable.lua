--[[
	MakeEnterable — turns a few of an area's solid (Architect) buildings into Leningrad-style enterable, destructible
	ones with InteriorBuilder: hollow walls with real openings, floors, furniture, a nav graph and window firing
	positions that EnemyServer garrisons, and windows that Destruction can shatter.
	  ME.Run(areaId, opts) -> list of converted buildings
	    opts.PerZone (1)   buildings per defended zone, nearest its flag first
	    opts.Max (6)       cap for the whole area
	    opts.MinD / MaxD   distance band from the flag (default 6..40 studs)
	    opts.Names         convert exactly these buildings instead
	  Needs: a Body block, a Door and window panes; BuildingPolish's Plinth gives the builder its footprint.
	  The originals' solid parts go to ServerStorage.BuildingBackups (InteriorBuilder).
]]
local ME = {}
local function fresh(x) local c = x:Clone(); return require(c) end

local function addDoor(b)
	local body = b:FindFirstChild("Body")
	if not (body and body:IsA("Part")) or b:FindFirstChild("Door") then return end
	-- a barn / byre door or an open doorway already there: that's the way in
	for _, n in { "BarnDoor", "ByreDoor", "Doorway", "DoorArch" } do
		local q = b:FindFirstChild(n)
		if q and q:IsA("BasePart") then
			local lp = body.CFrame:PointToObjectSpace(q.Position)
			if math.abs(lp.X) < body.Size.X / 2 + 1 and math.abs(lp.Z) < body.Size.Z / 2 + 1 then
				local d = q:Clone(); d.Name = "Door"
				d.Size = Vector3.new(math.min(q.Size.X, 2.4), math.min(q.Size.Y, body.Size.Y - 0.3), q.Size.Z)
				if q.Size.Z > q.Size.X then d.Size = Vector3.new(math.min(q.Size.Z, 2.4), math.min(q.Size.Y, body.Size.Y - 0.3), q.Size.X); d.CFrame = q.CFrame * CFrame.Angles(0, math.rad(90), 0) end
				d.CFrame = d.CFrame - Vector3.new(0, (q.Size.Y - d.Size.Y) / 2, 0)
				d.Parent = b
				q.Transparency = 1; q.CanCollide = false; q.CanQuery = false
				-- (its cross-brace goes with it)
				for _, t in b:GetChildren() do
					if t:IsA("BasePart") and t.Name == "Trim" and (t.Position - q.Position).Magnitude < 2.5 then t.Transparency = 1; t.CanCollide = false; t.CanQuery = false end
				end
				return
			end
		end
	end
	local h = math.min(2.8, body.Size.Y - 0.3)
	local d = Instance.new("Part"); d.Name = "Door"; d.Anchored = true
	d.Size = Vector3.new(math.min(1.8, body.Size.X * 0.3), h, 0.14)
	d.CFrame = body.CFrame * CFrame.new(0, -body.Size.Y / 2 + h / 2 + 0.05, -body.Size.Z / 2 - 0.08)
	d.Color = Color3.fromRGB(70, 52, 36); d.Material = Enum.Material.Wood
	d.TopSurface = Enum.SurfaceType.Smooth; d.BottomSurface = Enum.SurfaceType.Smooth
	d.Parent = b
	-- (a shop window or awning across the doorway goes)
	for _, q in b:GetChildren() do
		if q:IsA("BasePart") and (q.Name == "ShopWindow" or q.Name == "Glazing") then
			local lp = d.CFrame:PointToObjectSpace(q.Position)
			if math.abs(lp.Z) < 0.6 and math.abs(lp.X) < q.Size.X / 2 + 1 then q.Size = Vector3.new(math.max(0.2, q.Size.X / 2 - d.Size.X), q.Size.Y, q.Size.Z); q.CFrame = q.CFrame * CFrame.new(q.Size.X / 2 + d.Size.X, 0, 0) end
		end
	end
end
ME.AddDoor = addDoor
-- log houses (izbas): the solid core is "Infill" inside a ring of logs. The core becomes the Body the builder
-- hollows out, and the logs are cut where the door and windows are, so the openings go right through
local function prepLogHouse(b)
	if b:FindFirstChild("Body") or not b:FindFirstChild("Infill") then return end
	local core = b.Infill
	core.Name = "Body"
	local openings = {}
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") and (p.Name == "Door" or p.Name == "Pane") then table.insert(openings, p) end
	end
	for _, o in openings do
		local ocf, os = o.CFrame, o.Size
		for _, lg in b:GetChildren() do
			if lg:IsA("BasePart") and lg.Name == "Log" and lg.Parent then
				-- the log runs along its X; does it pass through the opening (in the opening's plane, within its height)?
				local lp = ocf:PointToObjectSpace(lg.Position)
				local along = math.abs(lg.CFrame.XVector:Dot(ocf.XVector)) > 0.9
				if along and math.abs(lp.Z) < 0.9 and math.abs(lp.Y) < os.Y / 2 + lg.Size.Y * 0.3 then
					local cut = ocf.Position
					local u = lg.CFrame:PointToObjectSpace(cut).X
					local half = os.X / 2 + 0.05
					local L = lg.Size.X
					local a0, a1 = -L / 2, L / 2
					if u + half > a0 and u - half < a1 then
						local function piece(x0, x1)
							if x1 - x0 < 0.15 then return end
							local q = lg:Clone(); q.Size = Vector3.new(x1 - x0, lg.Size.Y, lg.Size.Z); q.CFrame = lg.CFrame * CFrame.new((x0 + x1) / 2, 0, 0); q.Parent = b
						end
						piece(a0, u - half); piece(u + half, a1)
						lg:Destroy()
					end
				end
			end
		end
	end
end
ME.PrepLogHouse = prepLogHouse
local function eligible(b)
	local body, plinth = b:FindFirstChild("Body") or b:FindFirstChild("Infill"), b:FindFirstChild("Plinth") or b:FindFirstChild("Sill")
	local door = b:FindFirstChild("Door") or (body and body:IsA("Part") and body.Size.Y >= 3 and "can")
	if not (body and door and plinth) or b:FindFirstChild("Nav") then return false end
	if not (body:IsA("Part") and body.Shape == Enum.PartType.Block) then return false end
	if body.Size.Y < 3 or body.Size.X < 5 or body.Size.Z < 5 then return false end
	local panes = 0
	for _, p in b:GetChildren() do if p.Name == "Pane" or p.Name == "Window" then panes += 1 end end
	return panes >= 4 or body.Size.Y < 5.5
end
ME.Eligible = eligible

-- storey height from the window rows; floor at the foot of the Body
local function storeys(b)
	local body = b.Body
	local ys = {}
	for _, p in b:GetChildren() do if p.Name == "Pane" or p.Name == "Window" then ys[math.floor(p.Position.Y * 10 + 0.5) / 10] = true end end
	local list = {} for y in ys do table.insert(list, y) end
	table.sort(list)
	local gap = 3.4
	if #list >= 2 then gap = list[2] - list[1] end
	gap = math.clamp(gap, 3.2, 5.5)
	return { FloorH = gap, FloorY = body.Position.Y - body.Size.Y / 2, AllSides = true }
end

function ME.Convert(b, seed)
	prepLogHouse(b)
	if not b:FindFirstChild("Plinth") and b:FindFirstChild("Sill") then b.Sill.Name = "Plinth" end
	addDoor(b)
	local IB = fresh(game.ServerStorage.Tools.InteriorBuilder)
	-- panes become the builder's (and EnemyServer's / Destruction's) "Window"; blown-out ones open up
	for _, p in b:GetChildren() do
		if p:IsA("BasePart") and p.Name == "Pane" then
			p.Name = (p:GetAttribute("Polished") == "Broken") and "BlownWindow" or "Window"
			p.CanQuery = true
		end
	end
	local ok, a, c, f = pcall(IB.Build, b, seed or 1, storeys(b))
	if not ok then warn("[MakeEnterable] " .. b.Name .. ": " .. tostring(a)); return false end
	b:SetAttribute("MadeEnterable", true)
	return true, a, c, f
end

function ME.Run(areaId, opts)
	opts = opts or {}
	local area = workspace.Areas[areaId]
	local bf = area.Buildings
	local picks = {}
	if opts.Names then
		for _, n in opts.Names do local b = bf:FindFirstChild(n); if b and eligible(b) then table.insert(picks, b) end end
	else
		local flags = {}
		for _, z in area.Zones:GetChildren() do
			if z.Name:match("^Zone_%d+$") then
				local p = z:IsA("BasePart") and z or z:FindFirstChildWhichIsA("BasePart", true)
				if p then table.insert(flags, { name = z.Name, pos = p.Position }) end
			end
		end
		local byZone = {}
		for _, b in bf:GetChildren() do
			if eligible(b) then
				local bp = (b:FindFirstChild("Body") or b:FindFirstChild("Infill")).Position
				local best, bz
				for _, f in flags do
					local d = (Vector3.new(f.pos.X, 0, f.pos.Z) - Vector3.new(bp.X, 0, bp.Z)).Magnitude
					if not best or d < best then best, bz = d, f.name end
				end
				if best and best >= (opts.MinD or 6) and best <= (opts.MaxD or 40) then
					byZone[bz] = byZone[bz] or {}
					table.insert(byZone[bz], { b = b, d = best })
				end
			end
		end
		local all = {}
		for _, list in byZone do
			table.sort(list, function(x, y) return x.d < y.d end)
			for i = 1, math.min(opts.PerZone or 1, #list) do table.insert(all, list[i]) end
		end
		table.sort(all, function(x, y) return x.d < y.d end)
		for i = 1, math.min(opts.Max or 6, #all) do table.insert(picks, all[i].b) end
	end
	local done = {}
	for i, b in picks do
		local ok, walls, inside, fire = ME.Convert(b, i * 131 + #b.Name)
		if ok then table.insert(done, string.format("%s (walls %d, interior %d, firing %d)", b.Name, walls, inside, fire)) end
		task.wait()
	end
	return done
end
-- undo a conversion: drop the shell/interior/nav, bring the solid parts back, close the door
function ME.Restore(b)
	for _, n in { "Shell", "Interior", "Garrison", "Nav", "Rails" } do local x = b:FindFirstChild(n); if x then x:Destroy() end end
	local bk = game.ServerStorage:FindFirstChild("BuildingBackups") and game.ServerStorage.BuildingBackups:FindFirstChild(b.Name)
	if bk then for _, c in bk:GetChildren() do c.Parent = b end; bk:Destroy() end
	local body, door = b:FindFirstChild("Body"), b:FindFirstChild("Door")
	if body and door then
		-- the builder swung it 75 degrees about its hinge; swing it back whichever way leaves it square to the walls
		local sx = door.Size.X
		local hinge = (door.CFrame * CFrame.new(-sx / 2, 0, 0)).Position
		local best, bs
		for _, sgn in { 1, -1 } do
			local rot = door.CFrame.Rotation * CFrame.Angles(0, math.rad(75) * sgn, 0)
			local sq = math.max(math.abs(rot.LookVector:Dot(body.CFrame.LookVector)), math.abs(rot.LookVector:Dot(body.CFrame.RightVector)))
			if not bs or sq > bs then best, bs = rot, sq end
		end
		door.CFrame = CFrame.new(hinge) * best * CFrame.new(sx / 2, 0, 0)
		door.CanCollide = true
	end
	b:SetAttribute("MadeEnterable", nil); b:SetAttribute("Enterable", nil); b:SetAttribute("Garrisoned", nil)
end
return ME
