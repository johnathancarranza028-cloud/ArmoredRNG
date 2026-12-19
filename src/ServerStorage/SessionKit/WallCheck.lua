--[[
	WallCheck — the drivers' "wall ahead?" box sweep, shared by our platoon (SquadServer) and the enemy
	armour (EnemyArmor), so both sides stop at the same things.

	WallCheck.Cast(cf, size, vec, params, hullTop) -> RaycastResult?
	  the same as workspace:Blockcast(cf, size, vec, params), except that it looks THROUGH things a hull
	  doesn't stop at:
	  - plants: bushes, hedges, trees and their crowns, twigs, crops (any part that doesn't collide, inside a
	    model or part named as a plant). Trees never block a tank (TreeFell topples them), and a bush's
	    query box is its whole canopy, which hangs over lanes.
	  - overhangs: any part that doesn't collide whose lowest point is above hullTop (wires, signs, a crown
	    not named as one).
	  Still a wall: anything that collides, everything in a TankNoGo folder (building boxes, the bocage
	  B_Hedgerow screen, sea, swamp), and solid-looking dressing that doesn't collide (dressing wrecks,
	  abandoned cars, Belgian gates, rocks, rubble) - a hull passing through those would look broken.
	  (TankWall parts take no queries, so no sweep ever met them; they stop tanks by physics.)

	How: a sweep that meets a soft part is restarted from just past the point where it touched it. A shape
	cast ignores parts it starts inside, so the soft part drops out and anything behind it is still found.
	At most 5 sweeps; the extra sweeps only happen when something soft is in the way.
]]
local W = {}
local GroundSys = require(script.Parent.Ground)

local PLANT = {}
for _, w in { "tree", "trees", "pine", "birch", "oak", "palm", "shrub", "shrubs", "bush", "bushes", "plant", "plants",
	"hedge", "hedgerow", "pollard", "bamboo", "fern", "reed", "reeds", "grass", "leaf", "leaves", "crown", "canopy",
	"trunk", "twig", "twigs", "vine", "vines", "cane", "wheat", "hay", "foliage", "spruce", "willow", "poplar",
	"cypress", "orchard", "boll", "shoot", "shoots", "branch", "branches", "sapling", "thicket", "jungle",
	"bramble", "ivy", "flower", "flowers", "crop", "crops", "maize", "corn", "sunflower", "stump", "fir", "conifer" } do
	PLANT[w] = true
end
-- the folders a map keeps its objects in: the walk up a part's ancestors stops there
local STOP = { Dressing = true, Props = true, Nature = true, Buildings = true, BaseCamp = true, Barricades = true, Areas = true }

-- "BareShrub_12" -> bare, shrub; "Tree04.002" -> tree; "StreetLamp" -> street, lamp (whole words only)
local function planty(name: string): boolean
	local s = name:gsub("(%l)(%u)", "%1 %2"):gsub("[^%a]+", " "):lower()
	for w in s:gmatch("%a+") do if PLANT[w] then return true end end
	return false
end

local kind = setmetatable({}, { __mode = "k" })   -- part -> "plant" | "nogo" | "solid"
local function kindOf(p: BasePart): string
	local k = kind[p]
	if k then return k end
	k = "solid"
	local a: Instance? = p
	local depth = 0
	while a and depth < 12 do
		local n = a.Name
		if n == "TankNoGo" then k = "nogo"; break end
		-- (in a battle the cover folders are per-player copies: "Dressing_<userId>")
		if STOP[n:match("^(%a+)_%d+$") or n] and a:IsA("Folder") then break end
		if k == "solid" and planty(n) then k = "plant" end
		a = a.Parent; depth += 1
	end
	if k == "solid" and (p.Material == Enum.Material.Grass or p.Material == Enum.Material.LeafyGrass) then k = "plant" end
	kind[p] = k
	return k
end

-- the lowest point of a part's box
local function bottomOf(p: BasePart): number
	local cf, s = p.CFrame, p.Size
	return cf.Y - (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z) / 2
end

-- does a hull stop at this part?
function W.Soft(p: Instance, hullTop: number?): boolean
	if not p:IsA("BasePart") or p.CanCollide then return false end
	local k = kindOf(p)
	if k == "nogo" then return false end
	if k == "plant" then return true end
	return hullTop ~= nil and bottomOf(p) > hullTop
end

W.Stats = { Casts = 0, Skips = 0 }
function W.Cast(cf: CFrame, size: Vector3, vec: Vector3, params: RaycastParams, hullTop: number?): RaycastResult?
	local dist = vec.Magnitude
	if dist < 1e-4 then return nil end
	local dir = vec / dist
	local start = 0
	for _ = 1, 5 do
		W.Stats.Casts += 1
		local r = workspace:Blockcast(cf + dir * start, size, dir * (dist - start), params)
		if not r then return nil end
		-- (the old ground at a crater's face is dug away on every client: not a wall - Ground, 11 Dec 2026)
		if not W.Soft(r.Instance, hullTop) and not GroundSys.CraterGroundHit(r) then return r end
		W.Stats.Skips += 1
		start += r.Distance + 0.02
		if start >= dist then return nil end
	end
	return nil
end

return W
