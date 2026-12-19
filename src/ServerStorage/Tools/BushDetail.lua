--[[
	BushDetail — bushes that read as concealment instead of lone green balls in a field.
	  1. every single-ball Dressing "Bush" becomes a shrub: 4–6 squashed leaf masses in mixed shades, sunk into
	     the ground (snow-capped on winter fronts, dry olive scrub in Tunisia)
	  2. a bush standing alone in the open is moved to the flank of the nearest infantry firing point that has
	     none, so it screens the man there (bushes along cover, not scattered over open ground)
	  3. on the open-country fronts, barricade firing points get a shrub on one or both flanks
	Bushes are visual only (no collision, no ray hits): they never block a firing point's line of fire or the
	tank path-finder. B.Run(areaName) -> summary; idempotent ("Shrub" models carry the Detailed attribute).
]]
local B = {}
local OPEN = { Bastogne = true, Bulge = true, Moscow = true, Normandy = true, Kursk = true, Tunisia = true, Pacific = true, Okinawa = true, Vienna = true, NewGuinea = true, JSaipan = true }
OPEN.JKyushu = true
OPEN.JIwoJima = true
OPEN.JLeyte = true
OPEN.JPeleliu = true
local SNOW = { Bastogne = true, Bulge = true, Moscow = true, Leningrad = true }
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local PALETTE = {
	Tunisia = { rgb(118, 120, 70), rgb(140, 132, 82), rgb(98, 104, 60), rgb(160, 146, 96) },
	Pacific = { rgb(52, 110, 40), rgb(70, 130, 48), rgb(40, 92, 34), rgb(88, 140, 56) },
	Okinawa = { rgb(52, 110, 40), rgb(70, 130, 48), rgb(40, 92, 34), rgb(88, 140, 56) },
	JSaipan = { rgb(62, 112, 42), rgb(84, 132, 50), rgb(46, 94, 36), rgb(120, 140, 60) },
	NewGuinea = { rgb(40, 96, 34), rgb(58, 118, 42), rgb(30, 80, 30), rgb(110, 128, 60) },
	Kursk = { rgb(84, 118, 48), rgb(110, 134, 56), rgb(66, 98, 42), rgb(132, 140, 64) },
	Vienna = { rgb(84, 118, 48), rgb(110, 134, 56), rgb(66, 98, 42), rgb(132, 140, 64) },
}
PALETTE.JKyushu = { rgb(70, 98, 48), rgb(92, 112, 56), rgb(60, 84, 42), rgb(126, 120, 70) }
PALETTE.JIwoJima = { rgb(84, 86, 58), rgb(98, 96, 66), rgb(70, 74, 50), rgb(110, 104, 74) }
PALETTE.JLeyte = PALETTE.NewGuinea
PALETTE.JPeleliu = { rgb(96, 108, 62), rgb(118, 120, 72), rgb(80, 94, 52), rgb(132, 128, 82) }
local WINTER = { rgb(44, 64, 46), rgb(56, 76, 52), rgb(36, 54, 40), rgb(70, 86, 60) }   -- (unused since 11 Dec: winter bushes are leafless)
-- leafless fronts (Historian spec 11 Dec 2026): Moscow Dec 1941, the Ardennes Dec 1944, Lake Velence Mar 1945.
-- Only spruce and pine are green there; a bush is a tangle of bare stems.
local LEAFLESS = { Moscow = true, Bastogne = true, Bulge = true, Vienna = true }
local Bocage = require(game.ReplicatedStorage.Squads.Bocage)
local SUMMER = { "Shrub7", "Shrub1", "Shrub7", "Plant2" }
local DEFAULT = { rgb(56, 96, 44), rgb(74, 112, 50), rgb(46, 82, 40), rgb(90, 120, 56) }
local rng = Random.new(1945)

local function groundY(area, pos)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { area:FindFirstChild("Ground") }
	local r = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), rp)
	return r and r.Position.Y or pos.Y
end
local function shrub(parent, area, pos, size, pal, snow)
	local m = Instance.new("Model"); m.Name = "Shrub"; m:SetAttribute("Detailed", true)
	local gy = groundY(area, pos)
	-- (11 Dec 2026) real plant models, never balls: a real shrub in summer, bare stems on the leafless fronts.
	-- The ball-leaf version below is kept only as the fallback if the props library is missing.
	if game.ReplicatedStorage.Squads:FindFirstChild("CutsceneProps") then
		local p = Vector3.new(pos.X, gy - 0.1, pos.Z)
		if LEAFLESS[area.Name] or snow then
			if rng:NextNumber() < 0.6 then
				Bocage.Plant(m, "DeadTree", p, size * rng:NextNumber(1.1, 1.6), rng:NextNumber(0, 6.28), 8, rng)
			else
				Bocage.Twigs(m, p, size * rng:NextNumber(0.9, 1.3), rng)
			end
		else
			Bocage.Plant(m, SUMMER[rng:NextInteger(1, #SUMMER)], p, size * rng:NextNumber(0.9, 1.3), rng:NextNumber(0, 6.28), 8, rng)
		end
		m.Parent = parent
		return m
	end
	local n = rng:NextInteger(4, 6)
	for k = 1, n do
		local a = rng:NextNumber(0, 6.28)
		local r = (k == 1) and 0 or size * rng:NextNumber(0.25, 0.5)
		local s = size * (k == 1 and 1 or rng:NextNumber(0.55, 0.85))
		local p = Instance.new("Part"); p.Name = "Leaves"; p.Shape = Enum.PartType.Ball
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = true
		p.Size = Vector3.new(s, s, s)
		local c = pal[rng:NextInteger(1, #pal)]
		p.Color = c:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.18))
		p.Material = Enum.Material.Grass
		-- sunk a third into the ground so it grows out of it rather than sitting on it
		p.CFrame = CFrame.new(pos.X + math.cos(a) * r, gy + s * 0.22 + (k == 1 and size * 0.08 or 0), pos.Z + math.sin(a) * r)
		p.Parent = m
		if snow and rng:NextNumber() < 0.75 then
			local cap = Instance.new("Part"); cap.Name = "Snow"; cap.Shape = Enum.PartType.Ball
			cap.Anchored = true; cap.CanCollide = false; cap.CanQuery = false; cap.CanTouch = false
			cap.Size = Vector3.new(s * 0.8, s * 0.35, s * 0.8); cap.CFrame = p.CFrame * CFrame.new(0, s * 0.3, 0)
			cap.Color = rgb(232, 238, 244); cap.Material = Enum.Material.Snow; cap.Parent = m
		end
	end
	-- a couple of stalks / dead twigs poking out
	for k = 1, 2 do
		local a = rng:NextNumber(0, 6.28)
		local t = Instance.new("Part"); t.Name = "Twig"; t.Anchored = true; t.CanCollide = false; t.CanQuery = false; t.CanTouch = false
		t.Size = Vector3.new(0.12, size * 0.7, 0.12); t.Color = rgb(84, 66, 48); t.Material = Enum.Material.Wood
		t.CFrame = CFrame.new(pos.X + math.cos(a) * size * 0.45, gy + size * 0.42, pos.Z + math.sin(a) * size * 0.45) * CFrame.Angles(rng:NextNumber(-0.5, 0.5), 0, rng:NextNumber(-0.5, 0.5))
		t.Parent = m
	end
	m.Parent = parent
	return m
end

function B.Run(areaName)
	local area = workspace.Areas:FindFirstChild(areaName)
	if not area then return "no area" end
	local dressing = area:FindFirstChild("Dressing")
	local pal = PALETTE[areaName] or (SNOW[areaName] and WINTER) or DEFAULT
	local snow = SNOW[areaName]
	-- firing points in the open (not bunkers / houses)
	local fps = {}
	for _, fp in area.FirePoints:GetChildren() do
		if fp:IsA("BasePart") and (fp:GetAttribute("Kind") == "Barricade" or fp:GetAttribute("Kind") == nil) then
			table.insert(fps, { cf = fp.CFrame, n = 0 })
		end
	end
	local function nearFP(pos, maxD)
		local best, bd
		for _, f in fps do
			local d = (f.cf.Position - pos) * Vector3.new(1, 0, 1)
			if f.n < 2 and d.Magnitude < maxD and (not bd or d.Magnitude < bd) then best, bd = f, d.Magnitude end
		end
		return best, bd
	end
	local function flank(f)
		f.n += 1
		local side = (f.n == 1) and (rng:NextNumber() < 0.5 and -1 or 1) or -(f.side or 1)
		f.side = side
		-- beside the man and a little forward, so it screens him from the side without blocking his front
		return (f.cf * CFrame.new(side * rng:NextNumber(2.6, 3.4), 0, -rng:NextNumber(0.4, 1.2))).Position
	end
	local converted, moved, added = 0, 0, 0
	-- 1+2: the existing loose bushes
	if dressing then
		for _, b in dressing:GetChildren() do
			if b:IsA("BasePart") and b.Name == "Bush" then
				local pos = b.Position
				local size = math.clamp(math.max(b.Size.X, b.Size.Z), 1.8, 3.6)
				local f = nearFP(pos, 45)
				-- open ground = nothing solid within 9 studs
				local cover = workspace:GetPartBoundsInRadius(pos, 9)
				local open = true
				for _, p in cover do
					if p.CanCollide and p.Anchored and not p:IsDescendantOf(area.Ground) and p.Size.Y > 1.5 and p ~= b then open = false break end
				end
				if open and f then pos = flank(f); moved += 1 end
				shrub(dressing, area, pos, size, pal, snow)
				b:Destroy()
				converted += 1
			end
		end
	end
	-- 3: concealment at the barricade firing points on the open fronts
	if OPEN[areaName] and dressing then
		for _, f in fps do
			if f.n == 0 and rng:NextNumber() < 0.7 then
				shrub(dressing, area, flank(f), rng:NextNumber(2.2, 3.2), pal, snow); added += 1
				if rng:NextNumber() < 0.4 then shrub(dressing, area, flank(f), rng:NextNumber(1.8, 2.6), pal, snow); added += 1 end
			end
		end
	end
	return string.format("%s: %d bushes rebuilt (%d moved to cover), %d added at firing points", areaName, converted, moved, added)
end

return B
