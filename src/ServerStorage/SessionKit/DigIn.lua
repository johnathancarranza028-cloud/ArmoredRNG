--[[
	DigIn (session) - dig-in defences, slice 1 (owner approved 14 Dec 2026; the Dig-in Defences note). Coder, 14 Dec 2026.
	The player places a field work in ground he holds (SupportCmd "Use", "DigIn", pos, dir, type - routed here by
	SupportServer): a tank pit (built up, or dug in) or a camouflage net. A 4-man
	sapper team walks out from the camp and builds it in three stages; every man lost slows the work. A team wiped
	out leaves the site frozen, with one free re-send (SupportCmd "DigInSite", "Resend", siteId) 20 s later; a site
	with no team for 90 s is abandoned. No Manpower comes back. Builds stand until the enemy retakes the zone
	(overrun: 1 Hz check), a 250 kg+ bomb lands within 6 studs, the owner leaves, or the front ends.
	  Limits: 8 standing per commander (Support DigIn.Max), 16 for a party (Ranks.PARTY_MAX.DigIn); 2 sapper teams
	  per commander; 6 s cooldown per type (CD_DigIn_<type>, rank perks apply).
	  Pits: a finished pit joins SquadServer's pits (Kit.DigInPits): a tank ordered onto it drives in from behind
	  and parks facing out, and no tank climbs in over its banks.
	  Nets (owner, 14 Dec): a tank parked under a finished net for 10 s that hasn't fired for 10 s is u.UnderNet:
	  enemy air picks it 1/15 as often as an uncovered parked tank and its spotters see it 1/15 of the time
	  (Events), and ground spotting takes x1.4 as long (TankCombat.Sense; the camouflage upgrades' own CamoMul if
	  that's higher - never both). Firing breaks the cover for 10 s.
	Sappers are builders only (owner, 14 Dec): they never fire (Events skips NoFire men), but they can be shot.
	Stuck (v2339 review, 14 Dec): a team that makes no progress for STALL_SNAP s (men who can't reach their work
	spots) has its men put on their spots; still nothing STALL_FREEZE s later and the site freezes (NoTeam, the
	usual re-send). Stalled = true after STALL_SHOW s, and the owner can call any unfinished site off
	(SupportCmd "DigInSite", "Cancel", id: no refund).
	Dug pit (owner, 14 Dec: the alternative to the built-up one, same 10 MP): from its 2nd stage the hole is in
	the ground - Ground.AddPit (half deep at Stage 2, 1.5 at Stage 3: probes, rays, the wall check and parking all
	feel it), a Sunken_DigIn<uid>_<id> volume in the area's RouteCost folder (so the floor isn't taken for the void),
	a TankBlocked_<uid> box over the hole (routes go round it; a tank only goes in down the ramp, SquadServer pits()),
	and the model's HoleCut part and Hole attribute, from which every client in the battle cuts its own ground
	(SupportClient.DigInPlace.DigInHoles: three GroundCut squares and the terrain, put back when the site goes).
	It faces along its ground's square (DigInRules.SnapYaw), and only goes on terrain or flat block slabs.
	A net put on a finished pit goes over it (DigInRules.Snap); over a dug pit it is the low net (CamoNet_Summer_Low).
Slice 2 (14 Dec 2026):
	Infantry cover (Foxholes, 8 MP): 5 rifle pits. From Stage 2 each hole is a Narrow Ground.AddPit ("F<id>_<k>";
	only rays feel it, so shots from above reach a man in it and tanks drive over the arc) and the clients cut it
	(DigInHoles, the HoleCuts folder). Finished, its CoverSpots go to CraterUse.AddCover: our infantry groups fill
	them first (Events ringPoints: DEFEND within 25 studs, FOLLOW 20). Parapets take no collisions (tanks cross)
	but take rays (shots stop).
	Wall (10 MP): three Stage-3 sections that stop shots and sight while they stand. A section is crushed (its
	Crushed spare swapped in) when a tank's hull touches it - the player's own tank or any enemy; our AI tanks
	route round it (a TankBlocked_<uid> box per section) - or when HE of 75 mm and up (or a bomb) bursts within
	2 studs of it (Battle.BlastFns). All three down: the owner is told and the remains go 30 s later.
	Skins: DigInRules.Season(area, the ground's material) / Skin on the model at placement (DigInSkins.ByArea).
Attributes: player N_DigIn (his own), N_DigInParty, DigInTeams (his busy teams), CD_DigIn_<type>; site model
	Owner, SiteId, Type, Stage, Progress, State (Walking / Building / NoTeam / Done), Men, ResendAt, Stalled, Stuck,
	Hole (the stage the hole is dug to).
	Models live in workspace.DigIn_<UserId> (not Support_: SquadServer lets routes pass through what's in there),
	in the session's unit collision group, so other players' battles never meet them.
]]
local Kit = require(script.Parent.Kit)
local Battle = require(script.Parent.Battle)
local ZoneMap = require(script.Parent.ZoneMap)
local Ground = require(script.Parent.Ground)
local RS = game:GetService("ReplicatedStorage")
local S = require(RS.Squads.Support)
local Ranks = require(RS.Squads.Ranks)
local Rules = require(RS.Squads.DigInRules)
local CraterUse = require(script.Parent.CraterUse)
local Carve = require(game:GetService("ServerStorage"):WaitForChild("TerrainCarve"))
local Feed = RS.Squads.SupplyFeed
local TPL = game:GetService("ServerStorage"):WaitForChild("DigInTemplates")
local IS_STUDIO = game:GetService("RunService"):IsStudio()

local D = {}
local DEF = S.ById.DigIn
local TEAMS = 2
local RESEND_WAIT, ABANDON_AFTER = 20, 90
local NET_SETTLE, NET_FIRE_BREAK = 10, 10
local STALL_SHOW, STALL_SNAP, STALL_FREEZE = 20, 60, 30
local WINTER_WORK = 1.5      -- Winter areas (DigInRules.Season): frozen ground, +50% work
local sites, nextId = {}, 0
local teamsOf = setmetatable({}, { __mode = "k" })   -- player -> busy sapper teams (weak: no Player kept after he leaves)
Kit.DigInPits = Kit.DigInPits or { Ver = 0, List = {} }
local Ev               -- (Events, required on first use: it requires half the kit itself)
local function events() Ev = Ev or require(script.Parent.Events); return Ev end

local function now() return workspace:GetServerTimeNow() end
local function flat(v) return Vector3.new(v.X, 0, v.Z) end
local function yawOf(v) return math.atan2(-v.X, -v.Z) end
local folder
local function getFolder()
	if folder and folder.Parent then return folder end
	folder = Instance.new("Folder"); folder.Name = "DigIn_" .. Kit.UserId; folder.Parent = workspace
	return folder
end
-- the look-alikes the placing client draws its ghost from (finished stage only; made once per server)
do
	local sq = RS.Squads
	if not sq:FindFirstChild("DigInModels") then
		local f = Instance.new("Folder"); f.Name = "DigInModels"
		for _, m in TPL:GetChildren() do
			local c = m:Clone()
			for _, k in c:GetChildren() do
				if (k.Name:match("^Stage%d") and k.Name ~= "Stage3") or k.Name == "HoleCut" or k.Name == "Sunken" or k.Name == "Crushed" then k:Destroy() end
			end
			c.Parent = f
		end
		f.Parent = sq
	end
end

local function worldParams(extra)
	local rp = Kit.RP(); rp.FilterType = Enum.RaycastFilterType.Exclude
	local A = Kit.AreaFolder()
	local ex = { workspace:FindFirstChild("Squads"), getFolder(), A and A:FindFirstChild("Zones") }
	for _, n in { "Enemies_" .. Kit.UserId, "Support_" .. Kit.UserId, "ClientFX" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
	for _, p in game:GetService("Players"):GetPlayers() do if p.Character then table.insert(ex, p.Character) end end
	if extra then table.insert(ex, extra) end
	rp.FilterDescendantsInstances = ex
	-- (every ground ray here - work spots, ramp head, fitted poles, camp spawns - finds the solid ground, not a
	--  walk-through crop slab or other non-colliding dressing over it, 15 Dec)
	rp.RespectCanCollide = true
	return rp
end
local function overlapOf(rp)
	local op = Kit.OP(); op.FilterType = Enum.RaycastFilterType.Exclude; op.FilterDescendantsInstances = rp.FilterDescendantsInstances
	return op
end
-- toward the nearest flag the enemy holds (what an emplacement faces when the player hasn't turned it)
local function threatYaw(p)
	local best, bd
	for i = 1, ZoneMap.Count do
		if not ZoneMap.Data.Zones[i].home and ZoneMap.Owner(i) ~= "Allied" then
			local d = flat(ZoneMap.FlagPos(i) - p).Magnitude
			if d > 4 and (not bd or d < bd) then best, bd = i, d end
		end
	end
	if not best then return 0 end
	return yawOf(flat(ZoneMap.FlagPos(best) - p))
end
local function setAttr(i, k, v) if i:GetAttribute(k) ~= v then i:SetAttribute(k, v) end end
local function tell(pl, t) if pl and pl.Parent then Feed:FireClient(pl, 0, t) end end

-- ---------- counts ----------
local function publish()
	local party, own = 0, {}
	for _, s in sites do party += 1; own[s.Owner] = (own[s.Owner] or 0) + 1 end
	for _, q in Kit.Each() do
		setAttr(q, "N_DigIn", own[q] or 0)
		setAttr(q, "N_DigInParty", party)
		setAttr(q, "DigInTeams", teamsOf[q] or 0)
	end
end
local function counts(pl)
	local own, party = 0, 0
	for _, s in sites do party += 1; if s.Owner == pl then own += 1 end end
	return own, party
end
local function discs()
	local out = {}
	for _, s in sites do
		table.insert(out, { Pos = s.P, R = s.R, Pit = s.Type.Kind == "Pit", Done = s.State == "Done", Yaw = s.Yaw, Id = s.Id, Dug = Rules.NeedsHole(s.Type) })
	end
	return out
end

-- ---------- pits for the drivers (SquadServer pits()) ----------
local function pitsChanged()
	local L = {}
	for _, s in sites do if s.Pit and s.State == "Done" then table.insert(L, s.Pit) end end
	Kit.DigInPits.List = L
	Kit.DigInPits.Ver += 1
end
local function pitOf(s)
	local m = TPL:FindFirstChild(s.Type.Template)
	local so = m and m:GetAttribute("SpotOffset") or Vector3.zero
	local F = flat(s.CF.LookVector).Unit
	local P = s.CF * Vector3.new(so.X, 0, so.Z) + Vector3.new(0, so.Y, 0)
	local r = Rules.PIT_RAMP
	local a0 = P - F * r
	local h = workspace:Raycast(a0 + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), worldParams())
	return { P = P, F = F, A = h and h.Position or a0, R = r, Yaw = yawOf(F), DigIn = s.Id }
end

-- ---------- the model ----------
-- ---------- the holes' terrain (Slice 2b, 14 Dec 2026) ----------
-- The server cuts the terrain in a hole (TerrainCarve): with StreamingEnabled on, the engine undid a client's
-- own voxel writes within a frame or two (Tunisia, Play 14 Dec), so the clients' cut (DigInHoles) left the holes
-- full of sand. The voxels are the ones the clients used to clear: every column whose middle is inside the hole
-- box + pad, from a stud under its floor up to 3 over the ground. A dug pit is cut on any ground; a foxhole
-- under a slab, or on bare terrain under the site's own Skin slab (skinOn below: a 4-stud voxel is far bigger than
-- a 1.15-stud hole, so the skin gives the mouth its shape). Model attributes: Carved (the clients
-- leave the terrain alone), CarveBare / CarveCF / CarveSize (the cut is open to the sky: other battles on this
-- front lay a lid over it).
local function slabOver(at, half, rp)
	local op = overlapOf(rp)
	for _, p in workspace:GetPartBoundsInBox(CFrame.new(at), Vector3.new(half * 2 - 0.2, 1.4, half * 2 - 0.2), op) do
		if p.Anchored and p:IsA("Part") and p.Shape == Enum.PartType.Block and math.abs(p.CFrame.UpVector.Y) > 0.999
			and p.Size.X >= 6 and p.Size.Z >= 6 and p.Size.Y <= 16 and p.Transparency < 1 and p:FindFirstAncestor("Ground") then
			local top = p.Position.Y + p.Size.Y / 2
			if top > at.Y - 0.6 and top < at.Y + 0.35 then return true end
		end
	end
	return false
end
local function boxCells(cf, size, pad, out)
	local top = (cf * CFrame.new(0, size.Y / 2, 0)).Position.Y
	local floorY = top - size.Y
	local r = math.max(size.X, size.Z) / 2 + pad + 4
	local c = cf.Position
	for i = math.floor((c.X - r) / 4), math.floor((c.X + r) / 4) do
		for k = math.floor((c.Z - r) / 4), math.floor((c.Z + r) / 4) do
			local l = cf:PointToObjectSpace(Vector3.new(i * 4 + 2, c.Y, k * 4 + 2))
			if math.abs(l.X) < size.X / 2 + pad and math.abs(l.Z) < size.Z / 2 + pad then
				for j = math.floor((floorY - 1) / 4), math.floor((top + 3) / 4) do
					if j * 4 + 4 > floorY - 1 then table.insert(out, Vector3.new(i, j, k)) end
				end
			end
		end
	end
end
-- a foxhole on bare terrain (owner, 14 Dec 2026: the mouth plates were "just black boxes on the ground"): the
-- server cuts its voxels as under a slab and lays the site's own flat slab over the cut - the Skin, a block of the
-- ground's own material and colour, aligned with the site, 2 thick, SKIN_MARGIN past the cut voxels. Its top sits
-- SKIN_SINK under the ground: the untouched terrain round it covers its edges, so what shows is only where the
-- terrain falls into the cut, and its outline is the terrain's own rounded contour, not a rectangle (with its top
-- 0.05 over the ground and a 1-stud margin it read as a pale platform with a ledge along the front, where smooth
-- terrain slopes into a cut voxel from the next voxel's middle - Play 14 Dec). It's in a
-- folder named Ground (a slab to every rule that asks), it collides and rays meet it, so tanks, men and shots on
-- the server find level ground there as on a map slab; each client cuts the holes' exact mouths in it
-- (DigInHoles, GC.HoleRect). The voxels go 4 studs at a time, so the skin is what gives the hole its shape.
-- (smooth terrain starts falling into a cut voxel 3.5-4 studs before it: 4.00 at 4 out, 3.5 at 3, Tunisia Play)
local SKIN_MARGIN, SKIN_SINK = 4.5, 0.08
local function skinOn(s, cols, gy)
	local mnX, mxX, mnZ, mxZ = math.huge, -math.huge, math.huge, -math.huge
	for key in cols do
		local i, k = key.X, key.Y
		for _, c in { { 0, 0 }, { 4, 0 }, { 0, 4 }, { 4, 4 } } do
			local l = s.CF:PointToObjectSpace(Vector3.new(i * 4 + c[1], s.P.Y, k * 4 + c[2]))
			mnX, mxX, mnZ, mxZ = math.min(mnX, l.X), math.max(mxX, l.X), math.min(mnZ, l.Z), math.max(mxZ, l.Z)
		end
	end
	if mnX > mxX then return end
	mnX, mxX, mnZ, mxZ = mnX - SKIN_MARGIN, mxX + SKIN_MARGIN, mnZ - SKIN_MARGIN, mxZ + SKIN_MARGIN
	-- (the ground's own material: the commonest in the skin's outer 2.5-stud band, every 2 studs - the ground the
	--  skin's visible edge meets. With the middle's, or the whole footprint's, a site on Tunisia's Limestone with
	--  Sand under its holes got a pale Sand skin that stood out of the cracked Limestone round it; with
	--  Limestone's it all but vanished, Play 14 Dec)
	local rpT = RaycastParams.new(); rpT.FilterType = Enum.RaycastFilterType.Include; rpT.FilterDescendantsInstances = { workspace.Terrain }
	local tally, mat, best = {}, Enum.Material.Ground, 0
	for x = mnX, mxX, 2 do
		for z = mnZ, mxZ, 2 do
			if x > mnX + 2.5 and x < mxX - 2.5 and z > mnZ + 2.5 and z < mxZ - 2.5 then continue end
			local p = s.CF * Vector3.new(x, 0, z)
			local h = workspace:Raycast(Vector3.new(p.X, gy + 3, p.Z), Vector3.new(0, -7, 0), rpT)
			if h and h.Material ~= Enum.Material.Air and h.Material ~= Enum.Material.Water then
				local n = (tally[h.Material] or 0) + 1
				tally[h.Material] = n
				if n > best then mat, best = h.Material, n end
			end
		end
	end
	local f = Instance.new("Folder"); f.Name = "Ground"
	local q = Instance.new("Part")
	q.Name = "Skin"; q.Anchored = true; q.CanCollide = true; q.CanQuery = true; q.CanTouch = false; q.CastShadow = false
	if not pcall(function() q.Material = mat end) then q.Material = Enum.Material.Ground end
	local okC, col = pcall(function() return workspace.Terrain:GetMaterialColor(mat) end)
	q.Color = okC and col or Color3.fromRGB(120, 100, 75)
	q.TopSurface = Enum.SurfaceType.Smooth; q.BottomSurface = Enum.SurfaceType.Smooth
	q.Size = Vector3.new(mxX - mnX, 2, mxZ - mnZ)
	local c = s.CF * Vector3.new((mnX + mxX) / 2, 0, (mnZ + mxZ) / 2)
	q.CFrame = CFrame.new(c.X, gy - SKIN_SINK - 1, c.Z) * s.CF.Rotation
	q.Parent = f
	f.Parent = s.Model
	s.Skin = q
	return q
end
local function carveOn(s)
	if s.Carved or not s.Model then return end
	local cells, bare = {}, false
	local rp = worldParams()
	local hc = s.Model:FindFirstChild("HoleCut")
	local small = s.Model:FindFirstChild("HoleCuts")
	local bareCols, gy = nil, nil
	if small then
		for _, q in small:GetChildren() do
			if q:IsA("BasePart") then
				local top = (q.CFrame * CFrame.new(0, q.Size.Y / 2, 0)).Position
				if slabOver(top, math.max(q.Size.X, q.Size.Z) / 2, rp) then
					boxCells(q.CFrame, q.Size, 2, cells)
				else
					local mine = {}
					boxCells(q.CFrame, q.Size, 2, mine)
					bareCols = bareCols or {}
					for _, v in mine do table.insert(cells, v); bareCols[Vector2.new(v.X, v.Z)] = true end
					gy = gy and math.max(gy, top.Y) or top.Y
				end
			end
		end
		-- (the skin goes on before the cut, while the ground's material can still be read under it)
		if bareCols then
			local k = skinOn(s, bareCols, gy)
			if k then
				local sz = k.Size
				setAttr(s.Model, "CarveCF", CFrame.new(k.Position.X, gy, k.Position.Z) * k.CFrame.Rotation)
				setAttr(s.Model, "CarveSize", Vector3.new(sz.X, 0, sz.Z))
				local A = Kit.AreaFolder()
				setAttr(s.Model, "CarveArea", A and A.Name or nil)
				setAttr(s.Model, "CarveBare", true)
			end
		end
	elseif hc and hc:IsA("BasePart") then
		local top = (hc.CFrame * CFrame.new(0, hc.Size.Y / 2, 0)).Position
		bare = not slabOver(top, hc.Size.X / 2, rp)
		boxCells(hc.CFrame, hc.Size, 0.5, cells)
	end
	s.Carved = true
	local owner = "DigIn" .. tostring(Kit.UserId) .. "_" .. s.Id
	s.CarveKey = owner
	local solid = Carve.Carve(owner, cells)
	setAttr(s.Model, "Carved", true)
	if bare and #solid > 0 then
		-- (the open cut's box at ground level, for other battles' lids)
		local mn, mx = solid[1], solid[1]
		for _, v in solid do mn = mn:Min(v); mx = mx:Max(v) end
		local lo, hi = mn * 4, (mx + Vector3.one) * 4
		local gy = (hc.CFrame * CFrame.new(0, hc.Size.Y / 2, 0)).Position.Y
		setAttr(s.Model, "CarveCF", CFrame.new((lo.X + hi.X) / 2, gy, (lo.Z + hi.Z) / 2))
		setAttr(s.Model, "CarveSize", Vector3.new(hi.X - lo.X, 0, hi.Z - lo.Z))
		local A = Kit.AreaFolder()
		setAttr(s.Model, "CarveArea", A and A.Name or nil)
		setAttr(s.Model, "CarveBare", true)
	end
end
local function carveOff(s)
	if s.CarveKey then Carve.Release(s.CarveKey); s.CarveKey = nil end
	if s.Skin then if s.Skin.Parent then s.Skin.Parent:Destroy() end; s.Skin = nil end
	s.Carved = nil
end
-- ---------- the dug pit's hole ----------
-- (the foxholes' small holes: one Narrow pit each - Ground only lets rays feel it)
local function smallHolesOn(s, k, tpl)
	local list = Rules.Holes(s.Type)
	if #list == 0 or k < (tpl:GetAttribute("HoleFromStage") or 2) then return end
	local d = k >= 3 and (tpl:GetAttribute("Stage3Depth") or 1.65) or (tpl:GetAttribute("Stage2Depth") or 0.85)
	s.HoleIds = s.HoleIds or {}
	for i, ho in list do
		local id = "F" .. s.Id .. "_" .. i
		Ground.AddPit(id, s.CF * CFrame.new(ho.C), { HX = ho.HX - 0.05, HW = ho.HX, ZF = -ho.HZ, Z0 = -ho.HZ + 0.05, RZ = ho.HZ - 0.06, Z1 = ho.HZ - 0.05, D = d, Narrow = true })
		s.HoleIds[id] = true
	end
	carveOn(s)
	setAttr(s.Model, "Hole", k)
end
local function holeOn(s, k)
	local tpl = TPL:FindFirstChild(s.Type.Template)
	if tpl and tpl:FindFirstChild("HoleCuts") then smallHolesOn(s, k, tpl) return end
	if not (tpl and tpl:GetAttribute("NeedsHole")) or k < (tpl:GetAttribute("HoleFromStage") or 2) then return end
	local hc, hs = Rules.Hole(s.Type)
	local floor = -(tpl:GetAttribute("FloorY") or -1.5)
	local r0, r1 = tpl:GetAttribute("RampZ0") or 5.5, tpl:GetAttribute("RampZ1") or (hc.Z + hs.Z / 2)
	local wall = 0.3
	-- (half dug at Stage 2: the floor half way down and the ramp half as long - the Stage2 model's)
	local full = k >= 3
	Ground.AddPit(s.Id, s.CF, { HX = hs.X / 2 - wall, HW = hs.X / 2, ZF = hc.Z - hs.Z / 2, Z0 = hc.Z - hs.Z / 2 + wall,
		RZ = r0, Z1 = full and r1 or (r0 + r1) / 2, D = full and floor or floor / 2 })
	if not s.Sunken then
		local A = Kit.AreaFolder()
		local rc = A and A:FindFirstChild("RouteCost")
		if A and not rc then rc = Instance.new("Folder"); rc.Name = "RouteCost"; rc.Parent = A end
		if rc then
			local q = Instance.new("Part")
			q.Name = "Sunken_DigIn" .. tostring(Kit.UserId) .. "_" .. s.Id
			q.Anchored = true; q.CanCollide = false; q.CanQuery = false; q.CanTouch = false; q.CastShadow = false
			q.Transparency = 1; q.CollisionGroup = "NoGoVolume"
			q.Size = Vector3.new(hs.X, 8, hs.Z); q.CFrame = s.CF * CFrame.new(0, 0, hc.Z)
			q.Parent = rc
			s.Sunken = q
		end
		-- routes round the hole (the ramp included: a tank only goes in from its head, SquadServer pits())
		local b = Instance.new("Part")
		b.Name = "NoGo_Hole"
		b.Anchored = true; b.CanCollide = false; b.CanQuery = true; b.CanTouch = false; b.CastShadow = false
		b.Transparency = 1; b.CollisionGroup = "NoGoVolume"
		b.Size = Vector3.new(hs.X + 0.6, 6.5, hs.Z + 0.6); b.CFrame = s.CF * CFrame.new(0, 0.75, hc.Z)
		local pm = Instance.new("PathfindingModifier"); pm.Label = "TankBlocked_" .. tostring(Kit.UserId); pm.Parent = b
		b.Parent = s.Model
	end
	carveOn(s)
	setAttr(s.Model, "Hole", k)
end
local function holeOff(s)
	carveOff(s)
	Ground.RemovePit(s.Id)
	for id in s.HoleIds or {} do Ground.RemovePit(id) end
	s.HoleIds = nil
	if s.Sunken then s.Sunken:Destroy(); s.Sunken = nil end
end

local function setStage(s, k)
	if s.Stage == k or not s.Stages[k] then return end
	local old = s.Stages[s.Stage]
	if old then old:Destroy(); s.Stages[s.Stage] = nil end
	s.Stage = k
	s.Stages[k].Parent = s.Model
	setAttr(s.Model, "Stage", k)
	holeOn(s, k)
end
-- poles marked FitToGround reach down to the ground wherever it is under them
local function fitPoles(m, rp)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p:GetAttribute("FitToGround") then
			local ax = p.CFrame.RightVector * p.Size.X / 2
			local a, b = p.Position + ax, p.Position - ax
			local top, down = a, (b - a).Unit
			if b.Y > a.Y then top, down = b, (a - b).Unit end
			local h = workspace:Raycast(top, down * (p.Size.X + 6), rp)
			if h then
				local L = (h.Position - top).Magnitude + 0.3
				local c = top + down * (L / 2)
				local rot = p.CFrame.Rotation
				p.Size = Vector3.new(L, p.Size.Y, p.Size.Z)
				p.CFrame = rot + c
			end
		end
	end
end
-- A pit's banks are low wedges the path-finder reads as a slope it can drive up: routes went over them and a
-- T-34 wandered on the banks (Play 14 Dec). Each side and the front get an invisible box labelled with this
-- session's stall label (cost 400 in SquadServer routeOpts), like TankNav.MarkStall's marks; the bay and the
-- way in from behind stay open. CanQuery on (the path-finder skips CanQuery-off parts), NoGoVolume group (out
-- of Default rays and overlaps).
local function bankBoxes(m, tpl)
	local st3 = tpl:FindFirstChild("Stage3")
	if not st3 or not tpl.PrimaryPart then return end
	local root = tpl.PrimaryPart.CFrame
	local bw = (tpl:GetAttribute("BaySize") or Vector3.new(6.6, 0, 11)).X / 2
	local box = {}
	for _, p in st3:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			local cf, h = root:ToObjectSpace(p.CFrame), p.Size / 2
			local mn, mx = Vector3.one * 1e9, -Vector3.one * 1e9
			for _, a in { -1, 1 } do for _, b in { -1, 1 } do for _, c in { -1, 1 } do
				local v = cf * Vector3.new(a * h.X, b * h.Y, c * h.Z); mn = mn:Min(v); mx = mx:Max(v)
			end end end
			-- (a dug pit's floor, ramp and walls are below the ground: the hole has its own box, holeOn)
			if mx.Y <= 0.05 then continue end
			local side = mn.X >= bw - 0.05 and "R" or (mx.X <= -bw + 0.05 and "L" or "F")
			local b = box[side]
			if b then b[1] = b[1]:Min(mn); b[2] = b[2]:Max(mx) else box[side] = { mn, mx } end
		end
	end
	local label = "TankBlocked_" .. tostring(Kit.UserId)
	for side, b in box do
		local mn, mx = b[1], b[2] + Vector3.new(0, 4, 0)
		-- (grown 0.5 outward, never into the bay)
		if side == "R" then mn = Vector3.new(bw + 0.3, mn.Y, mn.Z - 0.5); mx = mx + Vector3.new(0.5, 0, 0)
		elseif side == "L" then mx = Vector3.new(-bw - 0.3, mx.Y, mx.Z); mn = mn - Vector3.new(0.5, 0, 0.5)
		else mn = mn - Vector3.new(0, 0, 0.5) end
		local q = Instance.new("Part")
		q.Name = "NoGo_" .. side
		q.Anchored = true; q.CanCollide = false; q.CanQuery = true; q.CanTouch = false; q.CastShadow = false
		q.Transparency = 1; q.CollisionGroup = "NoGoVolume"
		q.Size = mx - mn
		q.CFrame = m:GetPivot() * CFrame.new((mn + mx) / 2)
		local pm = Instance.new("PathfindingModifier"); pm.Label = label; pm.Parent = q
		q.Parent = m
	end
end
local function newModel(s)
	local tpl = TPL:FindFirstChild(s.Template or s.Type.Template)
	if not tpl then return nil end
	local m = tpl:Clone()
	m.Name = "DigIn_" .. s.Type.Id .. "_" .. s.Id
	-- (HoleCut stays: the clients cut their ground from it once the Hole attribute is set; it takes no rays)
	for _, k in { "Sunken" } do local x = m:FindFirstChild(k); if x then x:Destroy() end end
	local hc = m:FindFirstChild("HoleCut")
	if hc then hc.CanQuery = false; hc.CanCollide = false; hc.CanTouch = false; hc.Transparency = 1 end
	-- (the foxholes' HoleCuts and CoverSpots: markers only)
	for _, n in { "HoleCuts", "CoverSpots" } do
		local f = m:FindFirstChild(n)
		if f then for _, q in f:GetDescendants() do if q:IsA("BasePart") then q.CanQuery = false; q.CanCollide = false; q.CanTouch = false; q.Transparency = 1 end end end
	end
	-- the front's season (DigInSkins), on every stage and the wall's crushed spares
	if s.Season then Rules.Skin(m, s.Season); m:SetAttribute("Season", s.Season) end
	m:PivotTo(s.CF)
	fitPoles(m, worldParams(m))
	for _, p in m:GetDescendants() do if p:IsA("BasePart") then p.Anchored = true; p.CollisionGroup = Kit.U end end
	if s.Type.Kind == "Pit" then bankBoxes(m, tpl) end
	s.Stages = {}
	for k = 1, 3 do local st = m:FindFirstChild("Stage" .. k); if st then s.Stages[k] = st; st.Parent = nil end end
	local cr = m:FindFirstChild("Crushed")
	if cr then s.Crushed = cr; cr.Parent = nil end
	m:SetAttribute("Owner", s.Owner.UserId); m:SetAttribute("SiteId", s.Id); m:SetAttribute("Type", s.Type.Id)
	m:SetAttribute("TypeName", s.Type.Name); m:SetAttribute("Progress", 0); m:SetAttribute("Men", 0)
	s.Model = m
	s.Stage = 0
	setStage(s, 1)
	m.Parent = getFolder()
	return m
end

-- ---------- the sappers ----------
-- where each man works, in the site's own frame (x, z): outside the banks throwing the spoil up onto them / at the
-- net's poles
local WORK = {
	Pit = { { -9.4, -4 }, { 9.4, -4 }, { -9.4, 3.5 }, { 9.4, 3.5 } },
	Net = { { -7.8, -8.6 }, { 7.8, -8.6 }, { -7.8, 4.6 }, { 7.8, 4.6 } },
	-- (behind the arc, each at a hole, digging and throwing the spoil forward onto the parapet)
	-- (2.8 / 2.2: clear of the holes' back edges since the Builder made them 2.6 long, 15 Dec - the end holes reach z 2.2)
	Foxholes = { { -6.6, 2.8 }, { -3.3, 2.2 }, { 3.3, 2.2 }, { 6.6, 2.8 } },
	-- (behind the wall, along it)
	Wall = { { -4.2, 2.2 }, { -1.4, 2.4 }, { 1.4, 2.4 }, { 4.2, 2.2 } },
}
local function spotOf(s, k)
	if not s.Spots then
		s.Spots = {}
		local rp = worldParams()
		for i, o in WORK[s.Type.Kind] or WORK.Net do
			local q = s.CF * Vector3.new(o[1], 0, o[2])
			local h = workspace:Raycast(q + Vector3.new(0, 6, 0), Vector3.new(0, -14, 0), rp)
			s.Spots[i] = h and h.Position or q
		end
	end
	return s.Spots[k] or s.P
end
local function sendHome(f)
	if f.Dead or not f.Model.Parent then return end
	f.Sapper = nil
	local E = events()
	local m = f.Model
	task.spawn(function()
		pcall(E.MoveMan, f, E.Camp(), false)
		if m.Parent then m:Destroy() end
	end)
	task.delay(75, function() if m.Parent then m:Destroy() end end)
end
local function endTeam(s, home)
	local team = s.Team
	if not team then return end
	s.Team = nil
	teamsOf[s.Owner] = math.max(0, (teamsOf[s.Owner] or 1) - 1)
	-- (the board's men count goes with the team: a finished net read "men 2" - the count frozen at the moment the
	--  work was done, two of the four having been hit on the way - v2339 review)
	if s.Model then setAttr(s.Model, "Men", 0); setAttr(s.Model, "Stalled", nil) end
	if home then for _, f in team.Men do sendHome(f) end end
	publish()
end
local function startTeam(s)
	local E = events()
	teamsOf[s.Owner] = (teamsOf[s.Owner] or 0) + 1
	local team = { Men = {} }
	s.Team = team
	local cp = E.Camp()
	local rp = worldParams()
	for k = 1, 4 do
		local off = Vector3.new((k - 2.5) * 2.4, 0, 0)
		local h = workspace:Raycast(cp + off + Vector3.new(0, 20, 0), Vector3.new(0, -40, 0), rp)
		local at = h and h.Position or cp + off
		local f = E.SpawnHelper("Rifleman", CFrame.lookAt(at, Vector3.new(s.P.X, at.Y, s.P.Z)))
		f.Sapper = true; f.NoFire = true
		f.Model.Name = "Sapper"; f.Model:SetAttribute("Sapper", s.Id)
		team.Men[k] = f
		task.spawn(function() pcall(E.MoveMan, f, spotOf(s, k), true) end)
	end
	s.State = "Walking"; s.NoTeamT = nil; s.ProgT = os.clock(); s.Snapped = nil
	setAttr(s.Model, "State", "Walking"); setAttr(s.Model, "ResendAt", nil); setAttr(s.Model, "Stuck", nil)
	publish()
end
-- a man at work: kneeling at the bank (Cover / Peek) or standing and throwing the spoil up (ThrowT), facing the site
local function work(s, f, k, t)
	local p = f.Root.Position
	local c = s.P
	if not f.Moving and flat(c - p).Magnitude > 0.5 then f.Root.CFrame = CFrame.lookAt(p, Vector3.new(c.X, p.Y, c.Z)) end
	if t < (f.NextDig or 0) then return end
	local E = events()
	if k % 2 == 1 then
		f.Dig = not f.Dig
		E.SetPose(f, f.Dig and "Cover" or "Peek")
		f.NextDig = t + 0.9 + math.random() * 0.5
	else
		E.SetPose(f, "Idle")
		f.Model:SetAttribute("ThrowT", now())
		f.NextDig = t + 1.9 + math.random() * 0.8
	end
end

-- ---------- infantry cover: the finished arc's holes for our infantry (CraterUse) ----------
local FOX_WALK = 1.2
local function coverOn(s)
	local f = s.Model and s.Model:FindFirstChild("CoverSpots")
	if not f then return end
	local list = {}
	local kids = f:GetChildren()
	table.sort(kids, function(a, b) return a.Name < b.Name end)
	for _, q in kids do
		if q:IsA("BasePart") then
			local p = q.Position
			local face = s.CF:VectorToWorldSpace(q:GetAttribute("Face") or Vector3.new(0, 0, -1))
			-- (15 Dec, Animator's plan: he walks to the rear lip, FOX_WALK behind the hole's middle, and climbs in from
			--  there; Floor = the spot's bottom, the hole's floor - CraterUse puts his soles on it)
			local back = Vector3.new(-face.X, 0, -face.Z)
			back = back.Magnitude > 0.01 and back.Unit or Vector3.new(0, 0, 1)
			local w = p + back * FOX_WALK
			table.insert(list, { Pos = p, Walk = Vector3.new(w.X, s.P.Y, w.Z), Face = face, CoverH = q:GetAttribute("CoverH") or 2.15,
				Floor = p.Y - q.Size.Y / 2 })
		end
	end
	CraterUse.AddCover("DigIn" .. s.Id, s.Model, list)
	s.Cover = true
end

-- ---------- walls: sections that tanks crush and HE knocks down ----------
local walls = {}          -- site -> true (finished walls with a section standing)
local function wallBoxes(s)
	s.Sections = {}
	local st = s.Model:FindFirstChild("Stage3")
	if not st then return end
	local label = "TankBlocked_" .. tostring(Kit.UserId)
	for _, sec in st:GetChildren() do
		local k = sec:IsA("Model") and tonumber(sec.Name:match("^Section(%d+)$"))
		if k then
			local cf, size = sec:GetBoundingBox()
			-- (our own tanks route round it: the platoon doesn't crush its own wall - the note's KeepOut rule)
			local b = Instance.new("Part")
			b.Name = "NoGo_Section" .. k
			b.Anchored = true; b.CanCollide = false; b.CanQuery = true; b.CanTouch = false; b.CastShadow = false
			b.Transparency = 1; b.CollisionGroup = "NoGoVolume"
			b.Size = Vector3.new(size.X + 1, 6, size.Z + 1); b.CFrame = cf
			local pm = Instance.new("PathfindingModifier"); pm.Label = label; pm.Parent = b
			b.Parent = s.Model
			s.Sections[k] = { Model = sec, CF = cf, Size = size, Box = b }
			-- (a tank's kinetic round goes through the logs and earth: Battle.KineticParams, Slice 2b)
			Battle.APPass[sec] = true
		end
	end
	if next(s.Sections) then walls[s] = true end
end
local removeSite
local function crush(s, k, why, dir)
	local sec = s.Sections and s.Sections[k]
	if not sec or sec.Down then return end
	sec.Down = true
	local pos = sec.CF.Position
	if sec.Model then Battle.APPass[sec.Model] = nil; sec.Model:Destroy() end
	if sec.Box then sec.Box:Destroy() end
	local spare = s.Crushed and s.Crushed:FindFirstChild("Section" .. k)
	if spare and s.Model then spare.Parent = s.Model end
	pcall(Battle.Fx, "Collapse", pos)
	local left = 0
	for _, x in s.Sections do if not x.Down then left += 1 end end
	setAttr(s.Model, "Sections", left)
	if left == 0 then
		walls[s] = nil
		setAttr(s.Model, "State", "Crushed")
		tell(s.Owner, "WALL DOWN - " .. (why == "tank" and "a tank drove through your wall" or "shellfire knocked your wall down"))
		task.delay(30, function() if sites[s.Id] == s then removeSite(s, "cleared") end end)
	end
end
-- two boxes on the ground (centre, right axis, half sizes) overlap? (separating axes)
local function overlap2(c1, r1, h1, c2, r2, h2)
	local f1, f2 = Vector3.new(-r1.Z, 0, r1.X), Vector3.new(-r2.Z, 0, r2.X)
	local d = flat(c2 - c1)
	for _, ax in { r1, f1, r2, f2 } do
		local p1 = h1.X * math.abs(r1:Dot(ax)) + h1.Y * math.abs(f1:Dot(ax))
		local p2 = h2.X * math.abs(r2:Dot(ax)) + h2.Y * math.abs(f2:Dot(ax))
		if math.abs(d:Dot(ax)) > p1 + p2 then return false end
	end
	return true
end
-- a hull touching a standing section crushes it: the player's own tank and every enemy one (our AI tanks route
-- round it and stop at it - WallCheck)
local function wallStep()
	if not next(walls) then return end
	for u in Battle.Tanks do
		if not u.Destroyed and u.Pos and u.Yaw and (u.Side ~= "Allied" or u.Possessed) and not (u.Spec and u.Spec.Static) then
			local hs = typeof(u.HullSize) == "Vector3" and u.HullSize or Vector3.new(4.6, 2.6, 9.4)
			local rt = Vector3.new(math.cos(u.Yaw), 0, -math.sin(u.Yaw))
			local hh = Vector2.new(hs.X / 2, math.max(hs.Z / 2, 4.6) + 0.5)
			for s in walls do
				if flat(s.P - u.Pos).Magnitude < 16 and math.abs(s.P.Y - u.Pos.Y) < 5 then
					for k, sec in s.Sections do
						if not sec.Down then
							local r2 = flat(sec.CF.RightVector); r2 = r2.Magnitude > 0.01 and r2.Unit or Vector3.xAxis
							if overlap2(u.Pos, rt, hh, sec.CF.Position, r2, Vector2.new(sec.Size.X / 2, sec.Size.Z / 2)) then
								crush(s, k, "tank", flat(sec.CF.Position - u.Pos))
							end
						end
					end
				end
			end
		end
	end
end
-- HE of 75 mm and up (or any bomb or mortar bomb) within 2 studs of a standing section knocks it down: one shell
-- the nearest section only, an aircraft bomb (50 kg and up) every section in reach (a 76 mm shell at the middle of
-- section 1 also took section 2, 1.5 studs off its end: two of three sections for one shell, Play 14 Dec)
local WALL_HE_CAL, WALL_HE_R, WALL_BOMB_KG = 75, 2, 50
table.insert(Battle.BlastFns, function(pos, radius, round)
	if not next(walls) or typeof(round) ~= "table" then return end
	local he = (round.Kg and round.Kg > 0) or (not round.AP and (round.Cal or 0) >= WALL_HE_CAL)
	if not he then return end
	local bomb = (round.Kg or 0) >= WALL_BOMB_KG
	local bs, bk, bd
	for s in walls do
		if flat(s.P - pos).Magnitude < 12 then
			for k, sec in s.Sections do
				if not sec.Down then
					local l = sec.CF:PointToObjectSpace(pos)
					local h = sec.Size / 2
					local q = Vector3.new(math.clamp(l.X, -h.X, h.X), math.clamp(l.Y, -h.Y, h.Y), math.clamp(l.Z, -h.Z, h.Z))
					local d = (l - q).Magnitude
					if d <= WALL_HE_R then
						if bomb then crush(s, k, "he")
						elseif not bd or d < bd then bs, bk, bd = s, k, d end
					end
				end
			end
		end
	end
	if bs then crush(bs, bk, "he") end
end)

-- ---------- sites ----------
local function finish(s)
	setStage(s, 3)
	s.Progress = 1; s.State = "Done"
	setAttr(s.Model, "Progress", 1); setAttr(s.Model, "State", "Done")
	endTeam(s, true)
	if s.Type.Kind == "Pit" then s.Pit = pitOf(s); pitsChanged() end
	if s.Type.Kind == "Foxholes" then coverOn(s) end
	if s.Type.Kind == "Wall" then wallBoxes(s); setAttr(s.Model, "Sections", 3) end
	Battle.Text(s.P + Vector3.new(0, 4, 0), s.Type.Name .. " ready", Color3.fromRGB(150, 235, 140))
	local how = ({
		Pit = "order a tank onto it: it drives in from behind and fights from it",
		Foxholes = "your infantry groups near it take the holes first",
		Wall = "it stops bullets and splinters - a tank driving into it or a big HE shell knocks it down",
	})[s.Type.Kind] or "park a tank under it: after 10 s it's hidden from the air"
	tell(s.Owner, (s.Type.Name):upper() .. " READY - " .. how)
end
local function stepSite(s, dt, t)
	local team = s.Team
	if team then
		local alive, at = 0, 0
		local E = events()
		for k, f in team.Men do
			if not f.Dead and f.Model.Parent and f.Hum.Health > 0 then
				alive += 1
				local sp = spotOf(s, k)
				if flat(f.Root.Position - sp).Magnitude < 3.4 then
					at += 1
					work(s, f, k, t)
				elseif not f.Moving and t > (f.NextGo or 0) then
					-- (stopped short - blocked, or pushed off: go again)
					f.NextGo = t + 5
					task.spawn(function() pcall(E.MoveMan, f, sp, true) end)
				end
			end
		end
		setAttr(s.Model, "Men", alive)
		if at > 0 then s.ProgT = t end
		local idle = t - (s.ProgT or t)
		setAttr(s.Model, "Stalled", idle >= STALL_SHOW or nil)
		local stuck = false
		if alive > 0 and at == 0 and idle >= STALL_SNAP and not s.Snapped then
			-- (stuck: the men can't get to their spots - put them there, once)
			s.Snapped = t
			for k, f in team.Men do
				if not f.Dead and f.Model.Parent and f.Hum.Health > 0 then
					local sp = spotOf(s, k)
					f.Root.CFrame = CFrame.lookAt(sp + Vector3.new(0, 3, 0), Vector3.new(s.P.X, sp.Y + 3, s.P.Z))
				end
			end
		elseif alive > 0 and at == 0 and s.Snapped and idle >= STALL_SNAP + STALL_FREEZE then
			-- (put there and still not working: the team goes home and the site freezes, with the usual re-send)
			alive, stuck = 0, true
			endTeam(s, true)
			setAttr(s.Model, "Stuck", true)
		end
		if alive == 0 then
			if s.Team then endTeam(s, false) end
			s.State = "NoTeam"; s.NoTeamT = t
			local ra = s.Resent and 0 or now() + RESEND_WAIT
			setAttr(s.Model, "State", "NoTeam"); setAttr(s.Model, "ResendAt", ra)
			tell(s.Owner, (stuck and "SAPPERS STUCK" or "SAPPERS LOST") .. " at your " .. s.Type.Name:lower() .. " - work has stopped at " .. math.floor(s.Progress * 100) .. "%" .. (s.Resent and ". No more teams for this one: it'll be abandoned." or ". You can send one more team in " .. RESEND_WAIT .. " s."))
		elseif at > 0 then
			if s.State ~= "Building" then s.State = "Building"; setAttr(s.Model, "State", "Building") end
			-- (frozen ground in Winter areas: half as long again - approved design, Slice 2b)
			s.Progress = math.min(1, s.Progress + dt * (at / 4) / (s.Type.Work * (s.Season == "Winter" and WINTER_WORK or 1)))
			if s.Progress >= 1 then finish(s)
			else
				if s.Progress >= 0.5 then setStage(s, 2) end
				if math.abs((s.Model:GetAttribute("Progress") or 0) - s.Progress) >= 0.02 then s.Model:SetAttribute("Progress", math.floor(s.Progress * 100) / 100) end
			end
		end
	elseif s.State == "NoTeam" and t - (s.NoTeamT or t) > ABANDON_AFTER then
		removeSite(s, "abandoned")
	end
end
function removeSite(s, why)
	if not sites[s.Id] then return end
	sites[s.Id] = nil
	endTeam(s, true)
	if s.Model then
		if why and why ~= "cleared" then pcall(Battle.Fx, "Collapse", s.P + Vector3.new(0, 0.5, 0)) end
		s.Model:Destroy()
	end
	for _, st in s.Stages or {} do st:Destroy() end
	if s.Crushed then s.Crushed:Destroy() end
	if s.Cover then CraterUse.RemoveCover("DigIn" .. s.Id); s.Cover = nil end
	for _, sec in s.Sections or {} do if sec.Model then Battle.APPass[sec.Model] = nil end end
	walls[s] = nil
	holeOff(s)
	if s.Pit then pitsChanged() end
	publish()
	if why == "overrun" then tell(s.Owner, "OVERRUN - the enemy took the ground: your " .. s.Type.Name:lower() .. " there is lost")
	elseif why == "abandoned" then tell(s.Owner, "Your unfinished " .. s.Type.Name:lower() .. " was abandoned (no sappers)")
	elseif why == "bombed" then tell(s.Owner, "A bomb wrecked your " .. s.Type.Name:lower())
	elseif why == "cancelled" then tell(s.Owner, "Work on your " .. s.Type.Name:lower() .. " called off - the sappers are coming back") end
end

-- ---------- orders ----------
function D.Use(pl, p, dir, kind)
	local function say(t) tell(pl, t) end
	local t = typeof(kind) == "string" and Rules.ById[kind] or nil
	if not t or t.Off then say("Pick what to dig in (E changes it)") return end
	if typeof(p) ~= "Vector3" or p ~= p or p.Magnitude > 1e5 then return end
	if dir ~= nil and (typeof(dir) ~= "Vector3" or dir ~= dir) then dir = nil end
	local own, party = counts(pl)
	if own >= DEF.Max then say("You already have " .. DEF.Max .. " field works standing") return end
	local cap = Ranks.MaxFor(DEF, pl:GetAttribute("Rebirths") or 0, #Kit.Each())
	if party >= cap then say("Your party already has " .. cap .. " field works standing") return end
	if (teamsOf[pl] or 0) >= TEAMS then say("Both sapper teams are busy") return end
	local cdKey = "CD_DigIn_" .. t.Id
	local cd = (pl:GetAttribute(cdKey) or 0) - now()
	if cd > 0 then say(t.Name:upper() .. " - ready in " .. math.ceil(cd) .. " s") return end
	local rp = worldParams()
	-- (only solid things, as the placing client sees it: standing wheat and other walk-through dressing aren't
	--  the ground - its corner rays hit the wheat and refused "only on open ground" where the ghost was green)
	rp.RespectCanCollide = true
	local h = workspace:Raycast(p + Vector3.new(0, 3, 0), Vector3.new(0, -11, 0), rp)
	if not h or math.abs(h.Position.Y - p.Y) > 2.5 then say("Put it on the ground") return end
	p = h.Position
	local yaw = (dir and flat(dir).Magnitude > 0.1) and yawOf(flat(dir)) or threatYaw(p)
	-- (a dug pit square to its ground; a net on a finished pit goes over it)
	yaw = Rules.SnapYaw(t, h, yaw)
	local ds = discs()
	local over
	p, yaw, over = Rules.Snap(t, p, yaw, ds)
	local craters = {}
	for rec in Ground.Each() do
		if flat(Vector3.new(rec.X, 0, rec.Z) - p).Magnitude < 40 then table.insert(craters, { X = rec.X, Z = rec.Z, R = rec.R }) end
	end
	local ok, why = Rules.Check(t, p, h, yaw, { ZoneMap = ZoneMap, Ray = rp, Overlap = overlapOf(rp), Area = Kit.AreaFolder(), Sites = ds, Over = over, Craters = craters })
	if not ok then say("Can't dig in there: " .. tostring(why)) return end
	if Ground.InCrater(p.X, p.Z) then say("Can't dig in there: it's in a shell hole") return end
	if not Kit.SpendManpower(pl, t.Cost) then say("Not enough Manpower (" .. t.Cost .. ")") return end
	nextId += 1
	local _, _, r = Rules.Footprint(t)
	local s = { Id = nextId, Owner = pl, Type = t, P = p, Yaw = yaw, CF = CFrame.new(p) * CFrame.Angles(0, yaw, 0), R = r,
		Progress = 0, State = "Walking", Zone = ZoneMap.ZoneAt(p), Resent = false,
		-- (the front's season by area - and the ground's material for the desert's rock sangar)
		Season = Rules.Season(ZoneMap.Area, h.Material),
		-- (over a dug pit the low net: its top 1.5 lower, as the tank under it is)
		Template = (over and over.Dug and TPL:FindFirstChild("CamoNet_Summer_Low")) and "CamoNet_Summer_Low" or nil, Over = over and over.Id }
	local okM, m = pcall(newModel, s)
	if not okM or not m then
		Kit.AddManpower(pl, t.Cost)
		warn("[DigIn] " .. tostring(m)); say("Couldn't start digging there")
		return
	end
	sites[s.Id] = s
	pl:SetAttribute(cdKey, now() + DEF.Cooldown * Ranks.CooldownMul(pl:GetAttribute("Rebirths") or 0))
	local okT, err = pcall(startTeam, s)
	if not okT then
		-- (no team: nothing will ever build it - take it down and give the Manpower and the cooldown back)
		warn("[DigIn] team: " .. tostring(err))
		removeSite(s, "cleared")
		Kit.AddManpower(pl, t.Cost); pl:SetAttribute(cdKey, nil)
		say("Couldn't send the sappers out - try again")
		return
	end
	publish()
	Battle.Text(p + Vector3.new(0, 3, 0), t.Name .. " marked out · sappers on the way", Color3.fromRGB(150, 235, 140))
end
-- a site's own buttons (only its owner's): "Resend" - one more team for a frozen site; "Cancel" - call off an
-- unfinished one (no refund; its team walks home)
function D.Site(pl, action, id)
	if (action ~= "Resend" and action ~= "Cancel") or typeof(id) ~= "number" then return end
	local s = sites[id]
	if not s or s.Owner ~= pl then return end
	if action == "Cancel" then
		if s.State ~= "Done" then removeSite(s, "cancelled") end
		return
	end
	if s.State ~= "NoTeam" then return end
	if s.Resent then tell(pl, "No more sapper teams for that one") return end
	local ra = s.Model:GetAttribute("ResendAt") or 0
	if now() < ra then tell(pl, "The next team can go in " .. math.ceil(ra - now()) .. " s") return end
	if (teamsOf[pl] or 0) >= TEAMS then tell(pl, "Both sapper teams are busy") return end
	s.Resent = true
	startTeam(s)
	tell(pl, "SAPPERS - a fresh team is going out to finish the " .. s.Type.Name:lower())
end

-- ---------- nets: cover for what's parked under them ----------
local function netStep()
	local nets = {}
	for _, s in sites do if s.Type.Kind == "Net" and s.State == "Done" then table.insert(nets, s) end end
	local tn, tc = now(), os.clock()
	for u in Battle.Tanks do
		if u.Side == "Allied" and not u.Destroyed and u.Pos then
			local under = false
			if #nets > 0 and math.abs(u.Speed or 0) < 0.5 then
				for _, s in nets do
					local l = s.CF:PointToObjectSpace(u.Pos)
					if math.abs(l.X) < 7 and math.abs(l.Z) < 7 and math.abs(l.Y) < 5 then under = true break end
				end
			end
			if under then
				u.NetSince = u.NetSince or tc
				local shot = u.Model and u.Model:GetAttribute("ShotT")
				local settled = tc - u.NetSince >= NET_SETTLE and not (shot and tn - shot < NET_FIRE_BREAK)
				if (u.UnderNet == true) ~= settled then
					u.UnderNet = settled or nil
					if u.Model then u.Model:SetAttribute("UnderNet", settled or nil) end
				end
			elseif u.NetSince or u.UnderNet then
				u.NetSince = nil; u.UnderNet = nil
				if u.Model then u.Model:SetAttribute("UnderNet", nil) end
			end
		end
	end
end
-- the enemy took the zone back / the owner left the battle
local function overrunStep()
	for _, s in sites do
		if not (s.Owner.Parent and Kit.IsMember(s.Owner)) then removeSite(s, "cleared")
		elseif ZoneMap.Owner(s.Zone) ~= "Allied" then removeSite(s, "overrun") end
	end
end
-- a big bomb close by brings a field work down
Ground.OnCrater(function(rec, gone)
	if gone or (rec.Kg or 0) < 250 then return end
	for _, s in sites do
		if flat(Vector3.new(rec.X, 0, rec.Z) - s.P).Magnitude < 6 + (s.R - Rules.LANE) * 0.5 then removeSite(s, "bombed") end
	end
end)
local function clearAll()
	for _, s in sites do removeSite(s, "cleared") end
	table.clear(sites); table.clear(teamsOf)
	Kit.DigInPits.List = {}; Kit.DigInPits.Ver += 1
	if folder then folder:ClearAllChildren() end
	publish()
end
Kit.Bind(ZoneMap.Changed, clearAll)

-- ---------- Studio tests (player attribute DigInTest; never in a live game) ----------
--   "cas N"     N enemy-air target picks over the tanks out, tallied per tank (and whether it was UnderNet)
--   "event X"   start enemy event X (CAS ...)
--   "wipe ID"   kill site ID's sappers;  "lose ID"  hand site ID's zone to the enemy
local function test(pl, cmd)
	if typeof(cmd) ~= "string" or cmd == "" then return end
	pl:SetAttribute("DigInTest", nil)
	local a, b = cmd:match("^(%a+)%s*(.*)$")
	local E = events()
	if a == "cas" then
		local n = tonumber(b) or 3000
		local tally, under = {}, {}
		for _ = 1, n do
			local u = E.CasPick()
			local k = u and (u.Model and u.Model.Name or "?") or "none"
			tally[k] = (tally[k] or 0) + 1; under[k] = u and u.UnderNet or false
		end
		local out = {}
		for k, v in tally do table.insert(out, string.format("%s%s=%d", k, under[k] and "(net)" or "", v)) end
		print("[DigInTest] CAS picks over " .. n .. ": " .. table.concat(out, "  "))
	elseif a == "event" then
		print("[DigInTest] event " .. b .. ": " .. tostring(E.Start(b)))
	elseif a == "wipe" then
		local s = sites[tonumber(b) or -1]
		if s and s.Team then for _, f in s.Team.Men do if f.Hum then f.Hum.Health = 0 end end end
	elseif a == "stuck" or a == "jam" then
		-- stuck: its men frozen where they stand and the stall clock wound on to just before the snap (the snap
		-- frees them); jam: the same, and they're pinned back every 0.2 s, so the snap can't help
		local s = sites[tonumber(b) or -1]
		if s and s.Team then
			s.ProgT = os.clock() - STALL_SNAP + 3
			for _, f in s.Team.Men do
				if f.Root then
					local hold = f.Root.CFrame; f.Root.Anchored = true
					if a == "jam" then task.spawn(function() while f.Root.Parent and sites[s.Id] and s.Team do f.Root.CFrame = hold; task.wait(0.2) end end) end
				end
			end
		end
	elseif a == "lose" then
		local s = sites[tonumber(b) or -1]
		if s then ZoneMap.SetOwner(s.Zone, "Axis") end
	elseif a == "remove" then
		-- remove ID: take site ID away as when it's cleared (its terrain cut, if any, put back)
		local s = sites[tonumber(b) or -1]
		if s then removeSite(s, "cleared"); print("[DigInTest] removed site " .. b) end
	elseif a == "he" or a == "crush" then
		-- he ID K [CAL]: an HE burst 0.5 in front of wall ID's section K; crush ID K: that section, as by a tank
		local id, k, cal = b:match("^(%d+)%s+(%d+)%s*(%d*)$")
		local s = sites[tonumber(id) or -1]
		local sec = s and s.Sections and s.Sections[tonumber(k) or -1]
		if sec and a == "crush" then crush(s, tonumber(k), "tank")
		elseif sec then
			local at = sec.CF.Position + s.CF.LookVector * (sec.Size.Z / 2 + 0.5)
			Battle.Explode(at, Vector3.yAxis, 2.6, nil, -s.CF.LookVector, 1, { Cal = tonumber(cal) or 76 })
			print("[DigInTest] HE " .. (tonumber(cal) or 76) .. " mm at section " .. k .. ": sections left " .. tostring(s.Model:GetAttribute("Sections")))
		end
	elseif a == "ray" then
		-- ray ID: a shot and a sight line straight through the site's middle, 1 stud up, from 12 studs in front
		local s = sites[tonumber(b) or -1]
		if s then
			local from = s.P + Vector3.new(0, 1, 0) + s.CF.LookVector * 12
			local TC = require(script.Parent.TankCombat)
			for n, rp in { Shot = Battle.ShotParams({}), Sight = TC.SightParams(), AP = Battle.KineticParams(Battle.ShotParams({}), { Cal = 76 }, "APHE"), HE = Battle.KineticParams(Battle.ShotParams({}), { Cal = 76, HEShell = true }, "HE") } do
				local h = Ground.Cast(from, -s.CF.LookVector * 24, rp)
				print(string.format("[DigInTest] %s ray through site %d: %s at %.1f", n, s.Id, h and h.Instance:GetFullName() or "nothing", h and h.Distance or -1))
			end
		end
	elseif a == "fox" or a == "foxhe" then
		-- fox ID: 45 of small-arms damage to every man in foxhole site ID (as an MG round does);
		-- foxhe ID D [CAL]: an HE burst D studs behind the arc's middle (the open side), each man's hp before / after;
		-- D written as mN ("foxhe 1 m2"): N studs behind the first man in the holes instead
		local id, mk, d, cal = b:match("^(%d+)%s*(m?)([%d%.]*)%s*(%d*)$")
		local s = sites[tonumber(id) or -1]
		if s and s.Model then
			local men = {}
			for m in Battle.Allies do if m.Sunk and m.Sunk.Foxhole and m.Sunk.Rec and m.Sunk.Rec.M == s.Model and not m.Dead then table.insert(men, m) end end
			local hp0 = {}
			for i, m in men do hp0[i] = m.Hum.Health end
			if a == "fox" then
				for _, m in men do Battle.DamageSoldier(m, 45, "small") end
			else
				local c = tonumber(cal) or 76
				local at = s.P - s.CF.LookVector * (tonumber(d) or 5) + Vector3.new(0, 0.2, 0)
				if mk == "m" and men[1] then at = Vector3.new(men[1].Root.Position.X, s.P.Y + 0.2, men[1].Root.Position.Z) - s.CF.LookVector * (tonumber(d) or 2) end
				Battle.Explode(at, Vector3.yAxis, math.max(2.6, c / 75 * 5.5), nil, Vector3.new(0, -1, 0), 1, { Cal = c })
			end
			local out = {}
			local at0 = (mk == "m" and men[1]) and Vector3.new(men[1].Root.Position.X, s.P.Y, men[1].Root.Position.Z) - s.CF.LookVector * (tonumber(d) or 2) or s.P - s.CF.LookVector * (tonumber(d) or 5)
			for i, m in men do table.insert(out, string.format("%.0f->%.0f (%.1f)", hp0[i], m.Hum.Health, a == "foxhe" and (m.Root.Position - at0).Magnitude or 0)) end
			print("[DigInTest] " .. a .. " site " .. id .. ": " .. #men .. " men in the holes, hp " .. table.concat(out, "  "))
		end
	elseif a == "foxduck" or a == "foxstate" or a == "foxsup" or a == "foxreload" then
		-- foxduck ID T: every man in site ID ducks for T s (FoxholeAI, reason "Fire"); foxstate ID: each man's state;
		-- foxsup ID: one infantry step under heavy fire for each man (FoxholeAI.Step, threat 3, chance 1 - the watcher
		-- rule applies); foxreload ID: every man has fired his 5 rounds, one step each
		local id, t = b:match("^(%d+)%s*([%d%.]*)$")
		local s = sites[tonumber(id) or -1]
		if s and s.Model then
			local FoxAI = require(script.Parent.FoxholeAI)
			local out = {}
			for m in Battle.Allies do
				if m.Sunk and m.Sunk.Foxhole and m.Sunk.Rec and m.Sunk.Rec.M == s.Model and not m.Dead then
					if a == "foxduck" then FoxAI.Duck(m, "Fire", tonumber(t) or 3) end
					if a == "foxsup" then FoxAI.Step(m, os.clock(), 3, 1) end
					if a == "foxreload" then m.FoxShots = FoxAI.RELOAD_SHOTS; if m.Mag then m.Mag = 0 end; FoxAI.Step(m, os.clock(), 0, 0) end
					table.insert(out, string.format("%s %s%s hp %.0f root %.2f floor %.2f", m.Model.Name, tostring(m.Pose), m.FoxDown and (" DOWN:" .. tostring(m.DuckWhy)) or "", m.Hum.Health, m.Root.Position.Y, m.Model:GetAttribute("FoxFloor") or -1))
				end
			end
			print("[DigInTest] " .. a .. " site " .. id .. ": " .. table.concat(out, " | "))
		end
	elseif a == "list" then
		for _, s in sites do print(string.format("[DigInTest] site %d %s %s %.0f%% men %s", s.Id, s.Type.Id, s.State, s.Progress * 100, tostring(s.Model:GetAttribute("Men")))) end
	end
end
if IS_STUDIO then
	local function watch(q) Kit.Bind(q:GetAttributeChangedSignal("DigInTest"), function()
		local ok, err = pcall(test, q, q:GetAttribute("DigInTest"))
		if not ok then warn("[DigInTest] " .. tostring(err)) end
	end) end
	for _, q in Kit.Each() do watch(q) end
	Kit.Bind(Kit.MembersChanged.Event, function(q, joined) if joined then watch(q) end end)
end
-- (a commander who leaves: his works go at the next overrun check; his team count goes now)
Kit.Bind(Kit.MembersChanged.Event, function(q, joined) if not joined then teamsOf[q] = nil end end)

-- ---------- the loop ----------
-- (the walls' hull contact: ten times a second, only while a wall stands)
task.spawn(function()
	while Kit.Alive() do
		if next(walls) then
			local ok, err = pcall(wallStep)
			if not ok then warn("[DigIn] walls: " .. tostring(err)) end
			task.wait(0.1)
		else
			task.wait(0.5)
		end
	end
end)
task.spawn(function()
	local last, tick = os.clock(), 0
	while Kit.Alive() do
		task.wait(0.5)
		local t = os.clock()
		local dt = t - last; last = t
		tick += 1
		for _, s in sites do
			local ok, err = pcall(stepSite, s, dt, t)
			if not ok and not s.Warned then s.Warned = true; warn("[DigIn] site: " .. tostring(err)) end
		end
		if tick % 2 == 0 then
			local ok, err = pcall(overrunStep); if not ok then warn("[DigIn] overrun: " .. tostring(err)) end
			local ok2, err2 = pcall(netStep); if not ok2 then warn("[DigIn] nets: " .. tostring(err2)) end
		end
	end
	pcall(clearAll)
	if folder then folder:Destroy() end
end)
publish()
return D
