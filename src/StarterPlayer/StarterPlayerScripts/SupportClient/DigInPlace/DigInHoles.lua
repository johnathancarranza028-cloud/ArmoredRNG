--[[
	DigInHoles (client) - cuts the ground under the dug tank pits of this player's battle (Coder, 14 Dec 2026; the
	Dig-in Defences note). The server never cuts the ground (SessionKit.Ground.AddPit gives its drivers and rays the
	pit's profile); every client cuts its own, from the pit model's HoleCut box, once the model's Hole attribute is set:
	  * the map's flat ground slabs over the hole: three GroundCut squares, each as wide as the hole, along its length
	    (the pit faces square to its slab - DigInRules.SnapYaw - so the squares line up with it);
	  * the terrain in the hole's columns: every 4-stud voxel whose middle is over the hole and whose top is above
	    its floor goes to air (what was there is read first and written back). (FillBlock with air only thinned the
	    voxels the box half covered: a skin of grass was left over the front of the hole - Play 14 Dec.) The voxels
	    reach up to 0.4 past the walls, under the banks. Only those voxels are touched, cutting and putting back, and
	    every 2 s they are made air again if something else wrote terrain over them (CraterClient puts its old voxels
	    back when a crater near the pit is redone - grass came back in a hole after a battle change, Play 14 Dec);
	  * walk-through dressing (wheat, grass tufts) standing in the hole, hidden on this client.
	All of it is put back when the model goes (overrun, called off, abandoned, bombed, the area changes) or the
	player's battle changes (BattleId: joining or leaving a party). A player who joins later finds the models already
	there and cuts them the same way.
	H.Start()   once (DigInPlace.Init);  H.Live() -> n   pits cut on this client (tests)
	Small holes (the foxholes' HoleCuts folder, Slice 2 14 Dec 2026; sizes read from the parts, 1.5 x 2.6 since 15 Dec): a hole is smaller than a 4-stud
	voxel, so the pit's rule (voxels whose middle is over the hole) took none and the holes stayed full of terrain.
	On a slab: an oblong GC.HoleRect along the slab's axes, and every voxel column the hole touches under it (its
	middle within half the hole + 2 studs, half a voxel) cleared above the floor. On bare terrain nothing is cut:
	the engine put this client's voxel edits back within two frames there (Tunisia, Play 14 Dec), so each hole
	gets a mouth instead - a thin plate of the hole's own earth, shaded, on the ground over it.
Slice 2b (14 Dec 2026): the cause - with StreamingEnabled on, the engine undoes a client's own WriteVoxels within a
frame or two (the same writes held with streaming off). So the SERVER now cuts the terrain of every hole (the dug
pit's on any ground, a foxhole's under a slab: SessionKit.DigIn carveOn, ServerStorage.TerrainCarve) and sets the
model's Carved attribute; a carved model's terrain is left alone here (slabs and dressing are still this client's).
A cut open to the sky (CarveBare) also shows in other battles on the same front, whose works this client never
sees (SessionView puts them in ReplicatedStorage.OtherBattles): this client lays a lid of the ground's own
material over each of those (CarveCF / CarveSize). Dressing in a foxhole: any walk-through piece of a bush or
tuft model (or a loose part) up to 8 studs whose box reaches into a hole goes, the whole model with it.
Foxholes on bare terrain (Slice 2b): the server carves their voxel columns and lays a flat Skin (Ground.Skin in the
model) of the commonest nearby terrain material, 4.5 studs past the cut and 0.08 under the ground, so the terrain's
own smoothing hides its edges; this client cuts each hole out of the Skin with GC.HoleRect, like a slab. The old
mouth plates are only a fallback now (a hole with neither slab nor Skin over it).
]]
local Players = game:GetService("Players")
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local GC = require(SQ:WaitForChild("GroundCut"))
local player = Players.LocalPlayer
local T = workspace.Terrain

local H = {}
local live = {}       -- model -> { Holes = { {slab, id} }, Vox = { Region, Dim, Cells = { {i, j, k, mat, occ} } }, Hidden = { part } }
local function battle() return "DigIn_" .. tostring(player:GetAttribute("BattleId") or player.UserId) end

local OP = OverlapParams.new(); OP.FilterType = Enum.RaycastFilterType.Exclude
-- the map's flat slabs with their tops at the hole's ground level (CraterClient's rule)
local function slabsAt(m, at, half)
	OP.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("GroundCut") }
	local out = {}
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(at), Vector3.new(half * 2 - 0.2, 1.4, half * 2 - 0.2), OP) do
		if p.Anchored and GC.Flat(p) and p.Size.X >= 6 and p.Size.Z >= 6 and p.Size.Y <= 16 and p.Transparency < 1 and p:FindFirstAncestor("Ground") then
			local top = p.Position.Y + p.Size.Y / 2
			if top > at.Y - 0.6 and top < at.Y + 0.35 then table.insert(out, p) end
		end
	end
	return out
end
-- the box's world bounds
local function bounds(cf, size)
	local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
	for _, a in { -1, 1 } do for _, b in { -1, 1 } do for _, c in { -1, 1 } do
		local v = cf * Vector3.new(a * size.X / 2, b * size.Y / 2, c * size.Z / 2); mn = mn:Min(v); mx = mx:Max(v)
	end end end
	return mn, mx
end

-- the hole's voxels: air (clear) or what was there (put back); the voxels round them are left as they are now
local AIR = Enum.Material.Air
local function setCells(V, back)
	local ok, mats, occ = pcall(function() return T:ReadVoxels(V.Region, 4) end)
	if not ok or mats.Size ~= V.Dim then return end
	local any = false
	for _, c in V.Cells do
		local i, j, k = c[1], c[2], c[3]
		local mt, oc = AIR, 0
		if back then mt, oc = c[4], c[5] end
		if mats[i][j][k] ~= mt or math.abs(occ[i][j][k] - oc) > 0.01 then mats[i][j][k] = mt; occ[i][j][k] = oc; any = true end
	end
	if any then pcall(function() T:WriteVoxels(V.Region, 4, mats, occ) end) end
end

local function remove(m)
	local L = live[m]
	if not L then return end
	live[m] = nil
	for _, h in L.Holes do pcall(GC.Fill, h[1], h[2]) end
	if L.Vox then setCells(L.Vox, true) end
	for _, q in L.Hidden do if q.Parent then q.LocalTransparencyModifier = 0 end end
	for _, q in L.Mats or {} do q:Destroy() end
end

-- ---------- small holes (foxholes) ----------
local matFolder
local function mats()
	if matFolder and matFolder.Parent then return matFolder end
	matFolder = Instance.new("Folder"); matFolder.Name = "DigInMats"; matFolder.Parent = workspace
	return matFolder
end
local function cutSmall(m, f)
	local L = { Holes = {}, Hidden = {}, Mats = {} }
	local piv = m:GetPivot()
	local wr, wl = piv.RightVector, piv.LookVector
	local info = {}
	for _, hc in f:GetChildren() do
		if hc:IsA("BasePart") then
			local s = hc.Size / 2
			local cf = hc.CFrame
			local function ext(ax) return math.abs(cf.RightVector:Dot(ax)) * s.X + math.abs(cf.UpVector:Dot(ax)) * s.Y + math.abs(cf.LookVector:Dot(ax)) * s.Z end
			local hy = ext(Vector3.yAxis)
			local top = Vector3.new(cf.X, cf.Y + hy, cf.Z)
			table.insert(info, { C = top, HX = ext(wr), HZ = ext(wl), Floor = cf.Y - hy, Part = hc })
		end
	end
	-- (none here yet: streaming hasn't brought the hole boxes; hook() cuts again when they come - 16 Dec 2026)
	if #info == 0 then return end
	live[m] = L
	-- slabs: an oblong hole along each slab's own axes
	local bare = {}
	for _, h in info do
		local any = false
		for _, slab in slabsAt(m, h.C, math.max(h.HX, h.HZ)) do
			local sr, sl = slab.CFrame.RightVector, slab.CFrame.LookVector
			local hx = math.abs(sr:Dot(wr)) * h.HX + math.abs(sr:Dot(wl)) * h.HZ
			local hz = math.abs(sl:Dot(wr)) * h.HX + math.abs(sl:Dot(wl)) * h.HZ
			local id = GC.HoleRect(slab, h.C, hx, hz)
			if id then table.insert(L.Holes, { slab, id }); any = true end
		end
		if not any then table.insert(bare, h) end
	end
	-- terrain under a slab hole: every column the hole touches, cleared above its floor (bare holes: see below);
	-- (the server cuts it now - Carved - and a client's own cut doesn't hold with streaming on)
	local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
	for _, h in info do
		local r = math.max(h.HX, h.HZ)
		mn = mn:Min(Vector3.new(h.C.X - r, h.Floor, h.C.Z - r)); mx = mx:Max(Vector3.new(h.C.X + r, h.C.Y + 3, h.C.Z + r))
	end
	local region = Region3.new(mn - Vector3.new(4, 4, 4), mx + Vector3.new(4, 4, 4)):ExpandToGrid(4)
	local ok, vm, vo = false, nil, nil
	if not m:GetAttribute("Carved") then ok, vm, vo = pcall(function() return T:ReadVoxels(region, 4) end) end
	if ok then
		local c0 = region.CFrame.Position - region.Size / 2
		local cells, any = {}, false
		for i = 1, vm.Size.X do
			for k = 1, vm.Size.Z do
				local cx, cz = c0.X + (i - 0.5) * 4, c0.Z + (k - 0.5) * 4
				local hit, floor = false, math.huge
				for _, h in info do
					local d = Vector3.new(cx - h.C.X, 0, cz - h.C.Z)
					if not table.find(bare, h) and math.abs(d:Dot(wr)) < h.HX + 2 and math.abs(d:Dot(wl)) < h.HZ + 2 then
						hit = true; floor = math.min(floor, h.Floor)
					end
				end
				if hit then
					for j = 1, vm.Size.Y do
						if c0.Y + j * 4 > floor - 1 then
							table.insert(cells, { i, j, k, vm[i][j][k], vo[i][j][k] })
							if vm[i][j][k] ~= AIR then any = true end
						end
					end
				end
			end
		end
		if any then
			L.Vox = { Region = region, Dim = vm.Size, Cells = cells }
			setCells(L.Vox, false)
		end
	end
	-- bare terrain: no cut at all. The engine put this client's voxel edits back within two frames on Tunisia's
	-- sand (Play 14 Dec 2026: air for 0.04 s after each write, then sand again, every 2 s), so a hole there stayed
	-- full and the turf mat laid over it read as a flat sand box. Instead each hole gets a mouth: a thin plate of
	-- the hole's own earth, shaded, on the ground over it, square to the site and tilted to the ground; the men's
	-- lower halves are hidden in the ground under it as they would be in the hole
	-- (Slice 2b, owner 14 Dec 2026: on bare terrain the server cuts the voxels and lays the site's own slab over
	--  them - Ground.Skin, see SessionKit.DigIn skinOn - so the holes there are cut in it exactly as in a map slab)
	local gf = m:FindFirstChild("Ground")
	local skin = gf and gf:FindFirstChild("Skin")
	if #bare > 0 and skin and GC.Flat(skin) then
		local sr, sl = skin.CFrame.RightVector, skin.CFrame.LookVector
		local left = {}
		for _, h in bare do
			local hx = math.abs(sr:Dot(wr)) * h.HX + math.abs(sr:Dot(wl)) * h.HZ
			local hz = math.abs(sl:Dot(wr)) * h.HX + math.abs(sl:Dot(wl)) * h.HZ
			local id = GC.HoleRect(skin, Vector3.new(h.C.X, skin.Position.Y + skin.Size.Y / 2, h.C.Z), hx, hz)
			if id then table.insert(L.Holes, { skin, id }) else table.insert(left, h) end
		end
		bare = left
	end
	-- (the old mouth plates: only if a hole somehow has neither a slab nor a skin)
	if #bare > 0 then
		local liner
		for _, q in m:GetDescendants() do
			if q:IsA("BasePart") and q:GetAttribute("Role") == "Wall" and q.Transparency < 1 then liner = q break end
		end
		-- (two tones: a rim of the liner's earth in shade round a near-black core, so the mouth reads as depth)
		local base = liner and liner.Color or Color3.fromRGB(98, 84, 66)
		local rim, core = base:Lerp(Color3.new(0, 0, 0), 0.62), base:Lerp(Color3.new(0, 0, 0), 0.86)
		local rpT = RaycastParams.new(); rpT.FilterType = Enum.RaycastFilterType.Include; rpT.FilterDescendantsInstances = { T }
		for _, h in bare do
			local hit = workspace:Raycast(h.C + Vector3.new(0, 3, 0), Vector3.new(0, -7, 0), rpT)
			local at = Vector3.new(h.C.X, (hit and hit.Position.Y or h.C.Y) + 0.04, h.C.Z)
			local n = hit and hit.Normal or Vector3.yAxis
			local look = wl - n * wl:Dot(n)
			local q = Instance.new("Part")
			q.Name = "DigInMouth"; q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.CastShadow = false
			q.Material = Enum.Material.Ground
			q.Color = rim
			q.Size = Vector3.new(h.HX * 2, 0.05, h.HZ * 2)
			q.CFrame = CFrame.lookAt(at, at + (look.Magnitude > 0.1 and look.Unit or wl), n)
			q.Parent = mats()
			table.insert(L.Mats, q)
			if h.HX > 0.4 and h.HZ > 0.35 then
				local c = q:Clone()
				c.Name = "DigInMouthCore"; c.Material = Enum.Material.Fabric; c.Color = core   -- (matte: SmoothPlastic shone like glass into the sun)
				c.Size = Vector3.new(h.HX * 2 - 0.5, 0.05, h.HZ * 2 - 0.4)
				c.CFrame = q.CFrame * CFrame.new(0, 0.012, 0)
				c.Parent = mats()
				table.insert(L.Mats, c)
			end
		end
	end
	-- walk-through dressing standing in the holes: the whole bush or tuft (its model, up to 8 studs across), not
	-- just the pieces inside the hole's box (a desert bush stood in a rock foxhole on Tunisia, Play 14 Dec)
	OP.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("GroundCut"), mats() }
	local function hidePart(q)
		if q.LocalTransparencyModifier < 1 then q.LocalTransparencyModifier = 1; table.insert(L.Hidden, q) end
	end
	for _, h in info do
		for _, q in workspace:GetPartBoundsInBox(CFrame.new(h.C) * piv.Rotation * CFrame.new(0, 0.5, 0), Vector3.new(h.HX * 2 + 0.6, 2.5, h.HZ * 2 + 0.6), OP) do
			if not q.CanCollide and q.Transparency < 1 and q.LocalTransparencyModifier < 1
				and (q:FindFirstAncestor("Dressing") or q:FindFirstAncestor("Nature")) then
				local md = q.Parent
				if md and md:IsA("Model") and md.Name ~= "Dressing" and md.Name ~= "Nature" then
					local _, sz = md:GetBoundingBox()
					if math.max(sz.X, sz.Z) <= 8 then
						local solid = false
						for _, x in md:GetDescendants() do if x:IsA("BasePart") and x.CanCollide then solid = true break end end
						if not solid then for _, x in md:GetDescendants() do if x:IsA("BasePart") then hidePart(x) end end end
					end
				elseif math.max(q.Size.X, q.Size.Y, q.Size.Z) <= 8 then
					hidePart(q)
				end
			end
		end
	end
	if not m.Parent then remove(m) end
end

local function cut(m)
	if live[m] or not m:GetAttribute("Hole") then return end
	-- (a pit has HoleCut, a foxhole site HoleCuts: with streaming on, either can reach this client after the model
	--  and its Hole attribute, so wait for whichever comes; if neither does, hook() cuts when it arrives)
	local small, hc
	for _ = 1, 40 do
		small, hc = m:FindFirstChild("HoleCuts"), m:FindFirstChild("HoleCut")
		if small or hc or not m.Parent then break end
		task.wait(0.25)
	end
	if live[m] or not m.Parent then return end
	if small then cutSmall(m, small) return end
	if not hc then return end
	local L = { Holes = {}, Hidden = {} }
	live[m] = L
	local cf, size = hc.CFrame, hc.Size
	local top = cf * CFrame.new(0, size.Y / 2, 0)          -- ground level, along the hole's middle
	local half = size.X / 2
	-- slabs: three squares as wide as the hole, from its front to its back
	local z0, z1 = -size.Z / 2 + half, size.Z / 2 - half
	for k = 0, 2 do
		local at = (top * CFrame.new(0, 0, z0 + (z1 - z0) * k / 2)).Position
		for _, slab in slabsAt(m, at, half) do
			local id = GC.Hole(slab, at, half)
			if id then table.insert(L.Holes, { slab, id }) end
		end
	end
	-- terrain: the hole's box and a little above (a bump of the field over it), read first, then air
	local tcf = top * CFrame.new(0, (3 - size.Y) / 2, 0)
	local tsize = Vector3.new(size.X, size.Y + 3, size.Z)
	local mn, mx = bounds(tcf, tsize)
	local region = Region3.new(mn - Vector3.new(4, 4, 4), mx + Vector3.new(4, 4, 4)):ExpandToGrid(4)
	-- (the server cuts the terrain now - Carved; a client's own cut doesn't hold with streaming on)
	local ok, mats, occ = false, nil, nil
	if not m:GetAttribute("Carved") then ok, mats, occ = pcall(function() return T:ReadVoxels(region, 4) end) end
	if ok then
		local floorY = top.Y - size.Y
		local c0 = region.CFrame.Position - region.Size / 2
		local cells, any = {}, false
		for i = 1, mats.Size.X do
			for k = 1, mats.Size.Z do
				local l = cf:PointToObjectSpace(Vector3.new(c0.X + (i - 0.5) * 4, cf.Y, c0.Z + (k - 0.5) * 4))
				if math.abs(l.X) < size.X / 2 + 0.5 and math.abs(l.Z) < size.Z / 2 + 0.5 then
					for j = 1, mats.Size.Y do
						if c0.Y + j * 4 > floorY - 1 then
							table.insert(cells, { i, j, k, mats[i][j][k], occ[i][j][k] })
							if mats[i][j][k] ~= AIR then any = true end
						end
					end
				end
			end
		end
		-- (no terrain here: nothing to keep clear)
		if any then
			L.Vox = { Region = region, Dim = mats.Size, Cells = cells }
			setCells(L.Vox, false)
		end
	end
	-- walk-through dressing standing in the hole (small pieces only: a whole field's wheat stays)
	OP.FilterDescendantsInstances = { m, player.Character, workspace:FindFirstChild("GroundCut") }
	for _, q in workspace:GetPartBoundsInBox(tcf * CFrame.new(0, 1, 0), tsize - Vector3.new(0.4, 0, 0.4), OP) do
		if not q.CanCollide and q.Transparency < 1 and q.LocalTransparencyModifier < 1 and math.max(q.Size.X, q.Size.Y, q.Size.Z) <= 6
			and (q:FindFirstAncestor("Dressing") or q:FindFirstAncestor("Nature")) then
			q.LocalTransparencyModifier = 1
			table.insert(L.Hidden, q)
		end
	end
	if not m.Parent then remove(m) end
end

local watching, conns = nil, {}
local function unwatch()
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	for m in live do remove(m) end
	watching = nil
end
local function hook(m)
	if not m:IsA("Model") then return end
	table.insert(conns, m:GetAttributeChangedSignal("Hole"):Connect(function() task.spawn(cut, m) end))
	table.insert(conns, m.AncestryChanged:Connect(function(_, parent) if not parent or parent ~= watching then remove(m) end end))
	-- streaming (Animator's catch, 16 Dec 2026): the hole boxes (HoleCut, HoleCuts and their parts) and the site's
	-- Ground.Skin can arrive after the model. cut() used to look once and give up, so a late joiner or a player
	-- streaming back in saw the holes filled. Now any of them arriving cuts the model again (put back, then cut,
	-- once things have settled for half a second).
	local pending = false
	table.insert(conns, m.DescendantAdded:Connect(function(d)
		local p = d.Parent
		if not (d.Name == "HoleCut" or d.Name == "HoleCuts" or d.Name == "Skin" or (p and p.Name == "HoleCuts")) then return end
		if pending or not m:GetAttribute("Hole") then return end
		pending = true
		task.delay(0.5, function()
			pending = false
			if m.Parent ~= watching then return end
			remove(m)
			cut(m)
		end)
	end))
	task.spawn(cut, m)
end
local function watch()
	local f = workspace:FindFirstChild(battle())
	if f == watching then return end
	unwatch()
	if not f then return end
	watching = f
	for _, m in f:GetChildren() do hook(m) end
	table.insert(conns, f.ChildAdded:Connect(hook))
	table.insert(conns, f.AncestryChanged:Connect(function(_, parent) if not parent then unwatch() end end))
end

-- ---------- lids over other battles' open cuts (the terrain is shared by every battle on a front) ----------
local lids = {}       -- model -> part
local lidFolder
local rpLid = RaycastParams.new(); rpLid.FilterType = Enum.RaycastFilterType.Include
local function lidOff(m)
	local q = lids[m]
	if q then lids[m] = nil; q:Destroy() end
end
local function lidOn(m)
	if lids[m] then return end
	local cf, sz = m:GetAttribute("CarveCF"), m:GetAttribute("CarveSize")
	if typeof(cf) ~= "CFrame" or typeof(sz) ~= "Vector3" then return end
	-- (only a cut on the front this screen shows: OutskirtsClient takes the other fronts out of workspace.Areas)
	local area = m:GetAttribute("CarveArea")
	local areas = workspace:FindFirstChild("Areas")
	if not (area and areas and areas:FindFirstChild(area)) then return end
	rpLid.FilterDescendantsInstances = { T }
	-- (only where this screen has that front's terrain; the ground's material just outside the cut)
	local at = cf.Position
	if not workspace:Raycast(at + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rpLid) then return end
	local edge = workspace:Raycast(at + cf.RightVector * (sz.X / 2 + 2) + Vector3.new(0, 8, 0), Vector3.new(0, -16, 0), rpLid)
	local mt = edge and edge.Material or Enum.Material.Ground
	local q = Instance.new("Part")
	q.Name = "DigInLid"; q.Anchored = true; q.CanCollide = true; q.CanQuery = false; q.CanTouch = false; q.CastShadow = false
	local okM = pcall(function() q.Material = mt end)
	if not okM then q.Material = Enum.Material.Ground end
	local okC, col = pcall(function() return T:GetMaterialColor(mt) end)
	q.Color = okC and col or Color3.fromRGB(150, 130, 100)
	q.Size = Vector3.new(sz.X, 1, sz.Z)
	-- (a foxhole site's cut is square to the site, not the world: CarveCF carries its yaw)
	q.CFrame = CFrame.new(at.X, (edge and edge.Position.Y or at.Y) - 0.48, at.Z) * cf.Rotation
	if not (lidFolder and lidFolder.Parent) then lidFolder = Instance.new("Folder"); lidFolder.Name = "DigInLids"; lidFolder.Parent = workspace end
	q.Parent = lidFolder
	lids[m] = q
end
local function lidStep()
	local ob = game.ReplicatedStorage:FindFirstChild("OtherBattles")
	local seen = {}
	if ob then
		for _, f in ob:GetChildren() do
			if f.Name:match("^DigIn_") and f.Name ~= battle() then
				for _, m in f:GetChildren() do
					if m:IsA("Model") and m:GetAttribute("CarveBare") then seen[m] = true; lidOn(m) end
				end
			end
		end
	end
	for m in lids do if not seen[m] then lidOff(m) end end
end

function H.Live() local n = 0; for _ in live do n += 1 end return n end
local started = false
function H.Start()
	if started then return end
	started = true
	watch()
	workspace.ChildAdded:Connect(function(c) if c.Name == battle() then watch() end end)
	player:GetAttributeChangedSignal("BattleId"):Connect(watch)
	-- keep the holes' terrain clear (a few hundred voxels a pit, every 2 s, only while a pit is cut)
	task.spawn(function()
		while true do
			task.wait(2)
			for _, L in live do if L.Vox then setCells(L.Vox, false) end end
			pcall(lidStep)
		end
	end)
end
return H
