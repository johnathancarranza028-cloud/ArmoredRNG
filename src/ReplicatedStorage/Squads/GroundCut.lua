--[[
	GroundCut — cuts square holes in the map's ground slabs, on this client only, so a crater's bowl can sit
	below ground level. The real slab stays (collision, raycasts) but is hidden locally; in its place this client
	draws copies of it split round every hole (each hole costs at most four more pieces). Works on block parts
	lying flat (any yaw); anything else is left alone.
	GC.Hole(slab, centre: Vector3, half: number) -> true if cut
	GC.HoleRect(slab, centre, hx, hz) -> id     an oblong hole, half sizes along the slab's own X and Z (the foxholes,
	                                           DigIn Slice 2 14 Dec 2026)
	(11 Dec 2026, road remodel step 2) A part with the local attribute RibbonHidden (a road or lane floor that
	Squads.RoadRibbon draws over) stays hidden: its cut pieces are invisible and filling its last hole leaves it hidden.
]]
local GC = {}
local vis = {}          -- slab -> { pieces }
local holder
local function folder()
	if holder and holder.Parent then return holder end
	holder = Instance.new("Folder"); holder.Name = "GroundCut"; holder.Parent = workspace
	return holder
end
local function flat(p)
	if not p:IsA("Part") or p.Shape ~= Enum.PartType.Block then return false end
	return math.abs(p.CFrame.UpVector.Y) > 0.999
end
GC.Flat = flat
local function makePiece(slab, x0, x1, z0, z1)
	if x1 - x0 < 0.02 or z1 - z0 < 0.02 then return nil end
	local q = slab:Clone()
	for _, c in q:GetChildren() do if not (c:IsA("Texture") or c:IsA("Decal") or c:IsA("SurfaceAppearance")) then c:Destroy() end end
	q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false
	q.LocalTransparencyModifier = slab:GetAttribute("RibbonHidden") and 1 or 0
	q.Size = Vector3.new(x1 - x0, slab.Size.Y, z1 - z0)
	q.CFrame = slab.CFrame * CFrame.new((x0 + x1) / 2, 0, (z0 + z1) / 2)
	q:SetAttribute("X0", x0); q:SetAttribute("X1", x1); q:SetAttribute("Z0", z0); q:SetAttribute("Z1", z1)
	q.Parent = folder()
	return q
end
local holes = {}          -- slab -> { [id] = { lx, lz, hx, hz } }
local function subtract(slab, list, hx0, hx1, hz0, hz1)
	local out = {}
	for _, q in list do
		local x0, x1, z0, z1 = q:GetAttribute("X0"), q:GetAttribute("X1"), q:GetAttribute("Z0"), q:GetAttribute("Z1")
		if hx1 <= x0 or hx0 >= x1 or hz1 <= z0 or hz0 >= z1 then
			table.insert(out, q)
		else
			local ix0, ix1, iz0, iz1 = math.max(x0, hx0), math.min(x1, hx1), math.max(z0, hz0), math.min(z1, hz1)
			for _, r in {
				{ x0, ix0, z0, z1 }, { ix1, x1, z0, z1 },          -- either side, full length
				{ ix0, ix1, z0, iz0 }, { ix0, ix1, iz1, z1 },      -- in front of / behind the hole
			} do
				local n = makePiece(slab, r[1], r[2], r[3], r[4])
				if n then table.insert(out, n) end
			end
			q:Destroy()
		end
	end
	return out
end
-- (re)draw a slab from scratch with all its holes; a slab with none goes back to being itself
local function redraw(slab)
	for _, q in vis[slab] or {} do q:Destroy() end
	vis[slab] = nil
	local hs = holes[slab]
	if not hs or next(hs) == nil or not slab.Parent then
		holes[slab] = nil
		if slab.Parent then slab.LocalTransparencyModifier = slab:GetAttribute("RibbonHidden") and 1 or 0 end
		return
	end
	local h = slab.Size / 2
	local list = { makePiece(slab, -h.X, h.X, -h.Z, h.Z) }
	for _, ho in hs do list = subtract(slab, list, ho[1] - ho[3], ho[1] + ho[3], ho[2] - ho[4], ho[2] + ho[4]) end
	vis[slab] = list
	slab.LocalTransparencyModifier = 1
end
local nextId = 0
-- cut a square hole (half-width `half`, centred on c) in the slab; returns an id to fill it back with, or nil
function GC.Hole(slab, c, half) return GC.HoleRect(slab, c, half, half) end
function GC.HoleRect(slab, c, hx, hz)
	if not (slab and slab.Parent and flat(slab)) then return nil end
	local lc = slab.CFrame:PointToObjectSpace(c)
	local h = slab.Size / 2
	if lc.X + hx <= -h.X or lc.X - hx >= h.X or lc.Z + hz <= -h.Z or lc.Z - hz >= h.Z then return nil end
	nextId += 1
	local first = holes[slab] == nil
	holes[slab] = holes[slab] or {}
	holes[slab][nextId] = { lc.X, lc.Z, hx, hz }
	if first then
		slab.AncestryChanged:Connect(function(_, parent)
			if parent then return end
			for _, q in vis[slab] or {} do q:Destroy() end
			vis[slab] = nil; holes[slab] = nil
		end)
		vis[slab] = { makePiece(slab, -h.X, h.X, -h.Z, h.Z) }
		slab.LocalTransparencyModifier = 1
	end
	vis[slab] = subtract(slab, vis[slab], lc.X - hx, lc.X + hx, lc.Z - hz, lc.Z + hz)
	return nextId
end
function GC.Fill(slab, id)
	if holes[slab] and holes[slab][id] then holes[slab][id] = nil; redraw(slab) end
end
function GC.Reset()
	holes = {}
	for slab, list in vis do
		for _, q in list do q:Destroy() end
		if slab.Parent then slab.LocalTransparencyModifier = slab:GetAttribute("RibbonHidden") and 1 or 0 end
	end
	vis = {}
end
return GC
