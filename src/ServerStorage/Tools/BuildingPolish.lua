--[[
	BuildingPolish — one pass over an area (workspace.Areas[id]) that makes it cheaper to run AND better to look at.
	  OPTIMISE (no visual change)
	    · CanTouch off everywhere (nothing in the game uses Touched; touch pairs cost physics every frame)
	    · small or flush detail (window panes and frames, shutters, railings, quoins, road detail, anything under
	      ~1.6 studs) stops casting shadows and colliding; panes/frames/shutters also drop out of raycasts (the wall
	      behind them already blocks sight and shells)
	  DETAIL (cheap, big pieces only: 2 parts per building)
	    · a darker base course (plinth) round the foot of each building and an eave band under the roof, so the
	      blocks read as built walls instead of boxes
	    · small per-building colour variation of walls and roofs, so a street isn't twenty identical houses
	    · war damage on the fronts after 1940: some windows blown out (dark), some boarded up
	Polish.Run(areaId, opts) -> stats.  Safe to run again: detail it added is tagged (_Polish) and replaced.
]]
local P = {}
local DETAIL_NAMES = { Pane = true, Frame = true, Shutter = true, Railing = true, Quoins = true, Sill = true, ShopWindow = true,
	Woodpile = true, Awning = true, Balcony = true }
local STRUCTURAL = { Wall = true, Floor = true, Stairs = true, Band = true, SnowCap = true, Door = true, Window = true, Rubble = true, Sandbag = true, Sandbags = true, Barricade = true, Rail = true }
local FLUSH = { Pane = true, Frame = true, Shutter = true, ShopWindow = true, Sill = true }
local function maxDim(p) return math.max(p.Size.X, p.Size.Y, p.Size.Z) end

local function rng(seed) return Random.new(seed) end
local function tint(c, r, amt)
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.clamp(s * (1 + (r:NextNumber() - 0.5) * amt), 0, 1), math.clamp(v * (1 + (r:NextNumber() - 0.5) * amt), 0, 1))
end
local function band(name, body, h, yRel, grow, color, mat, parent)
	local s = body.Size
	local p = Instance.new("Part")
	p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanTouch = false; p.CanQuery = false; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = Vector3.new(s.X + grow, h, s.Z + grow)
	p.CFrame = body.CFrame * CFrame.new(0, yRel, 0)
	p.Color = color; p.Material = mat
	p:SetAttribute("_Polish", true)
	p.Parent = parent
	return p
end

function P.Run(areaId, opts)
	opts = opts or {}
	local area = workspace.Areas:FindFirstChild(areaId)
	assert(area, "no area " .. tostring(areaId))
	local st = { touch = 0, shadow = 0, collide = 0, query = 0, buildings = 0, added = 0, broken = 0, boarded = 0 }
	-- remove an earlier pass's additions
	for _, d in area:GetDescendants() do if d:GetAttribute("_Polish") then d:Destroy() end end
	-- 1. optimise
	local n = 0
	for _, d in area:GetDescendants() do
		if d:IsA("BasePart") then
			if d.CanTouch then d.CanTouch = false; st.touch += 1 end
			local small = maxDim(d) < 1.6
			if DETAIL_NAMES[d.Name] or small then
				if d.CastShadow then d.CastShadow = false; st.shadow += 1 end
				-- (keep collision on anything big enough to matter to a tank, and on terrain-ish pieces)
				if d.CanCollide and not STRUCTURAL[d.Name] and (FLUSH[d.Name] or (small and d.Name ~= "Body")) then d.CanCollide = false; st.collide += 1 end
				if FLUSH[d.Name] and d.CanQuery then d.CanQuery = false; st.query += 1 end
			end
			n += 1
			if n % 3000 == 0 then task.wait() end
		end
	end
	-- 2. detail
	local war = opts.War
	if war == nil then war = true end
	local b = area:FindFirstChild("Buildings")
	if b then
		for i, m in b:GetChildren() do
			local body = m:FindFirstChild("Body")
			if body and body:IsA("Part") and body.Shape == Enum.PartType.Block and body.Size.Y >= 3 and body.Size.X > 4 and body.Size.Z > 4 then
				st.buildings += 1
				local r = rng(i * 7919 + #areaId)
				-- colour variation (walls + roof)
				local wall = body.Color
				if not body:GetAttribute("Polished") then wall = tint(body.Color, r, 0.14); body.Color = wall; body:SetAttribute("Polished", true) end
				local rr = rng(i * 104729)
				local roofTint
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and (p.Name == "Roof" or p.Name == "Mansard") and not p:GetAttribute("Polished") then
						p:SetAttribute("Polished", true)
						roofTint = roofTint or tint(p.Color, rr, 0.12)
						p.Color = roofTint
					end
				end
				-- base course: darker, a hand's breadth proud of the wall
				local ph = math.clamp(body.Size.Y * 0.09, 0.7, 1.5)
				band("Plinth", body, ph, -body.Size.Y / 2 + ph / 2, 0.22, wall:Lerp(Color3.new(0, 0, 0), 0.32),
					(body.Material == Enum.Material.Brick or body.Material == Enum.Material.Cobblestone) and Enum.Material.Cobblestone or Enum.Material.Slate, m)
				-- eave band under the roofline
				band("Eave", body, 0.45, body.Size.Y / 2 - 0.22, 0.34, wall:Lerp(Color3.fromRGB(40, 34, 28), 0.45), Enum.Material.Wood, m)
				st.added += 2
				-- war damage on the panes
				if not war then
					for _, p in m:GetChildren() do
						if p:IsA("BasePart") and p.Name == "Pane" and p.Material == Enum.Material.Glass and not p:GetAttribute("Polished") then
							p.Color = Color3.fromRGB(46, 56, 66); p.Reflectance = 0.35; p:SetAttribute("Polished", "Glass")
						end
					end
				end
				if war then
					for _, p in m:GetChildren() do
						if p:IsA("BasePart") and p.Name == "Pane" and not p:GetAttribute("Polished") then
							local x = r:NextNumber()
							if x < 0.18 then
								p.Color = Color3.fromRGB(14, 13, 12); p.Material = Enum.Material.SmoothPlastic; p.Reflectance = 0
								p:SetAttribute("Polished", "Broken"); st.broken += 1
							elseif x < 0.26 then
								p.Color = Color3.fromRGB(110, 86, 60); p.Material = Enum.Material.WoodPlanks; p.Reflectance = 0
								p:SetAttribute("Polished", "Boarded"); st.boarded += 1
							elseif p.Material == Enum.Material.Glass then
								-- intact glass: a grey-blue sheen that catches the sky, so the dark broken ones stand out
								p.Color = Color3.fromRGB(46, 56, 66); p.Reflectance = 0.35
								p:SetAttribute("Polished", "Glass")
							end
						end
					end
				end
				if i % 40 == 0 then task.wait() end
			end
		end
	end
	return st
end
return P
