--[[
	WindowDetail — real windows instead of flat dark rectangles, for every building in an area.
	  Each glass pane on a facade becomes a two-light casement: a painted frame (casing) round it, the glass split
	  in two either side of a central mullion, the glass a little reflective so it catches the sky.
	  Frames are off-white on masonry, dark-stained on timber houses. Boarded / blown-out panes (not Glass) are
	  left alone. Two parts per window, none of them collide, cast shadows or block raycasts.
	W.Run(areaId) -> stats.  Safe to run again: what it added is tagged (_Win) and rebuilt.
]]
local W = {}
local MASONRY = { [Enum.Material.Brick] = true, [Enum.Material.Limestone] = true, [Enum.Material.Plaster] = true, [Enum.Material.Concrete] = true,
	[Enum.Material.Granite] = true, [Enum.Material.Sandstone] = true, [Enum.Material.Cobblestone] = true, [Enum.Material.Marble] = true, [Enum.Material.SmoothPlastic] = true }
local FRAME_LIGHT = Color3.fromRGB(226, 222, 210)
local FRAME_DARK = Color3.fromRGB(62, 48, 36)
local GLASS = Color3.fromRGB(34, 40, 46)

local function mainPart(b)
	local best, ba
	for _, p in b:GetDescendants() do
		if p:IsA("BasePart") and p.Name ~= "Plinth" and p.Material ~= Enum.Material.Glass then
			local a = p.Size.X * p.Size.Y + p.Size.Y * p.Size.Z
			if not ba or a > ba then best, ba = p, a end
		end
	end
	return best
end

local function soft(p)
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

function W.Run(areaId)
	local area = workspace.Areas:FindFirstChild(areaId)
	assert(area, "no area " .. tostring(areaId))
	local bf = area:FindFirstChild("Buildings")
	local st = { windows = 0, skipped = 0, added = 0 }
	if not bf then return st end
	-- undo an earlier pass: drop the added parts, merge split panes back
	for _, d in bf:GetDescendants() do
		if d:GetAttribute("_Win") then d:Destroy()
		elseif d:GetAttribute("_WinW") then
			local w = d:GetAttribute("_WinW")
			d.Size = Vector3.new(w, d.Size.Y, d.Size.Z); d.CFrame = d:GetAttribute("_WinCF"); d:SetAttribute("_WinW", nil); d:SetAttribute("_WinCF", nil)
		end
	end
	local n = 0
	for _, b in bf:GetChildren() do
		-- (enterable buildings' windows are real openings that Destruction and the garrison use: leave them)
		if b:FindFirstChild("Nav") or b:FindFirstChild("Interior") then continue end
		local main = mainPart(b)
		local frameCol = (main and not MASONRY[main.Material]) and FRAME_DARK or FRAME_LIGHT
		-- the reveal: the shadowed depth of the wall round the window
		local revealCol = (main and main.Color or Color3.fromRGB(150, 140, 130)):Lerp(Color3.fromRGB(20, 18, 16), 0.62)
		local centre = b:IsA("Model") and b:GetBoundingBox().Position or (main and main.Position) or Vector3.zero
		for _, p in b:GetDescendants() do
			if p:IsA("BasePart") and (p.Name == "Pane" or p.Name == "Window") and (p.Material == Enum.Material.Glass or (p.Material == Enum.Material.SmoothPlastic and not p:GetAttribute("Polished"))) and not p:GetAttribute("_Win") then
				-- a flat vertical pane: X wide, Y tall, Z thin (the Architect's panes; turn others into that frame)
				local s = p.Size
				local cf = p.CFrame
				local dims = { s.X, s.Y, s.Z }
				local thin = 1
				for i = 2, 3 do if dims[i] < dims[thin] then thin = i end end
				local axes = { cf.XVector, cf.YVector, cf.ZVector }
				local nrm = axes[thin]
				if math.abs(nrm.Y) > 0.3 then st.skipped += 1; continue end
				-- which of the other two is vertical
				local o1, o2 = (thin == 1) and 2 or 1, (thin == 3) and 2 or 3
				local vert, horiz = o1, o2
				if math.abs(axes[o2].Y) > math.abs(axes[o1].Y) then vert, horiz = o2, o1 end
				local w, h = dims[horiz], dims[vert]
				if w < 0.5 or h < 0.6 or w > 8 or h > 8 then st.skipped += 1; continue end
				-- outward: away from the building's middle
				local out = nrm
				if (p.Position - centre):Dot(out) < 0 then out = -out end
				local up = axes[vert]; if up.Y < 0 then up = -up end
				local right = up:Cross(out).Unit
				local face = CFrame.fromMatrix(p.Position, right, up, -out)   -- (looking out of the window: -Z = out)
				local border = math.clamp(math.min(w, h) * 0.1, 0.1, 0.22)
				-- the casing, just behind the glass
				local c = soft(Instance.new("Part"))
				c.Name = "Casing"; c.Material = Enum.Material.SmoothPlastic; c.Color = revealCol
				c.Size = Vector3.new(w + border * 2, h + border * 2, 0.07)
				c.CFrame = face * CFrame.new(0, 0, 0.0)
				c:SetAttribute("_Win", true)
				c.Parent = p.Parent
				-- the glass in two lights either side of the mullion, standing just proud of the casing
				local mull = math.clamp(w * 0.07, 0.07, 0.16)
				local half = (w - mull) / 2
				p:SetAttribute("_WinW", dims[horiz]); p:SetAttribute("_WinCF", cf)
				p.Size = Vector3.new(half, h, 0.06)
				p.CFrame = face * CFrame.new(-(half + mull) / 2, 0, -0.03)
				p.Color = GLASS; p.Reflectance = 0.12; p.Transparency = 0
				soft(p)
				local q = p:Clone()
				q:SetAttribute("_WinW", nil); q:SetAttribute("_WinCF", nil); q:SetAttribute("_Win", true)
				q.CFrame = face * CFrame.new((half + mull) / 2, 0, -0.03)
				q.Parent = p.Parent
				-- the painted frame: mullion down the middle, and a thin sash rail at the bottom
				local mb = soft(Instance.new("Part"))
				mb.Name = "Casing"; mb.Material = Enum.Material.SmoothPlastic; mb.Color = frameCol
				mb.Size = Vector3.new(mull, h + border * 0.5, 0.05); mb.CFrame = face * CFrame.new(0, 0, -0.065)
				mb:SetAttribute("_Win", true); mb.Parent = p.Parent
				st.added += 1
				-- a transom bar across the upper third of tall windows
				if h > 2.4 then
					local t = soft(Instance.new("Part"))
					t.Name = "Casing"; t.Material = Enum.Material.SmoothPlastic; t.Color = frameCol
					t.Size = Vector3.new(w, mull, 0.04); t.CFrame = face * CFrame.new(0, h * 0.2, -0.07)
					t:SetAttribute("_Win", true); t.Parent = p.Parent
					st.added += 1
				end
				st.windows += 1; st.added += 2
				n += 1
				if n % 400 == 0 then task.wait() end
			end
		end
	end
	return st
end
return W
