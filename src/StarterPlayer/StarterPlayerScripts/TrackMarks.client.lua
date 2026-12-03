-- TrackMarks — tanks leave track prints in the ground behind them and flatten the grass they drive over.
--   PRINTS  two strips of tread (one per track) are laid behind every moving tracked vehicle near the camera,
--           pressed onto whatever is under them (terrain, roads, floors), darker than the ground; each strip
--           starts where the last one ended (no overlaps). They fade out after a while; the oldest are recycled.
--   GRASS   terrain Grass under a track is turned to Mud (this player's view only), so the blades are gone
--           along the tank's path for the rest of the battle.
-- Client-only: nothing here touches the server or the battle.
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local squads = workspace:WaitForChild("Squads")
local Terrain = workspace.Terrain

local TREAD_TEX = "rbxassetid://9338531259"
local STEP = 2.6            -- lay a new strip every this many studs driven
local NEAR = 200            -- only tanks within this of the camera leave prints
local MAX_PRINTS = 700      -- pool size (two per step per tank)
local LIFE, FADE = 50, 25   -- seconds a print stays, then fades over
local BASE_T = 0.4

local folder = Instance.new("Folder"); folder.Name = "TrackMarks"; folder.Parent = workspace
local prints = {}           -- ring buffer of { Part, Tex, Born }
local head = 0
local state = {}            -- model -> { Last = {[-1]=pos,[1]=pos}, Half, W }
local flattened = {}        -- "x,z" voxel columns already turned to mud

local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude; rp.IgnoreWater = true
local function refreshFilter()
	local ex = { squads, folder }
	for _, n in { "TrackFX", "DamageFX", "LegendarySet", "Junk", "FOV", "Enemies" } do local f = workspace:FindFirstChild(n); if f then table.insert(ex, f) end end
	local ch = Players.LocalPlayer.Character
	if ch then table.insert(ex, ch) end
	rp.FilterDescendantsInstances = ex
end
refreshFilter()
task.spawn(function() while true do task.wait(3); refreshFilter() end end)

local function newPrint()
	head = head % MAX_PRINTS + 1
	local pr = prints[head]
	if not pr then
		local p = Instance.new("Part")
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
		p.Material = Enum.Material.Mud; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		local t = Instance.new("Texture"); t.Texture = TREAD_TEX; t.Face = Enum.NormalId.Top
		t.Color3 = Color3.fromRGB(60, 52, 44); t.Parent = p
		pr = { Part = p, Tex = t }
		prints[head] = pr
	end
	pr.Born = os.clock()
	return pr
end

-- grass under a track: the voxel column turns to mud (no blades) - once per 4-stud cell
local function flatten(pos: Vector3)
	local cx, cz = math.floor(pos.X / 4), math.floor(pos.Z / 4)
	local key = cx .. "," .. cz
	if flattened[key] then return end
	flattened[key] = true
	local cy = math.floor(pos.Y / 4)
	local region = Region3.new(Vector3.new(cx * 4, (cy - 2) * 4, cz * 4), Vector3.new(cx * 4 + 4, (cy + 2) * 4, cz * 4 + 4))
	pcall(function()
		Terrain:ReplaceMaterial(region, 4, Enum.Material.Grass, Enum.Material.Mud)
		Terrain:ReplaceMaterial(region, 4, Enum.Material.LeafyGrass, Enum.Material.Mud)
	end)
end

local function groundColor(hit)
	if hit.Instance == Terrain then
		local mat = hit.Material
		if mat == Enum.Material.Grass or mat == Enum.Material.LeafyGrass then mat = Enum.Material.Mud end
		local ok, c = pcall(Terrain.GetMaterialColor, Terrain, mat)
		return ok and c or Color3.fromRGB(110, 100, 86), true
	end
	return hit.Instance.Color, false
end

-- one strip of tread from a to b (both on the ground), w studs wide
local function lay(a: Vector3, b: Vector3, w, hit)
	local len = (b - a).Magnitude
	if len < 0.2 then return end
	local pr = newPrint()
	local p = pr.Part
	local up = hit.Normal
	local fwd = (b - a).Unit
	local right = fwd:Cross(up)
	if right.Magnitude < 1e-3 then return end
	right = right.Unit
	fwd = up:Cross(right).Unit
	local mid = (a + b) / 2 + up * 0.04
	p.Size = Vector3.new(w, 0.04, len)
	p.CFrame = CFrame.fromMatrix(mid, right, up, -fwd)
	local col, onTerrain = groundColor(hit)
	p.Color = col:Lerp(Color3.new(0, 0, 0), onTerrain and 0.3 or 0.22)
	p.Transparency = BASE_T
	pr.Tex.StudsPerTileU = w; pr.Tex.StudsPerTileV = w * 0.9
	pr.Tex.Transparency = 0.35
	p.Parent = folder
end

local function trackOffsets(m)
	local st = state[m]
	if st then return st end
	local root = m:FindFirstChild("Root")
	if not root then return nil end
	local cf, size = m:GetBoundingBox()
	local w = math.clamp(size.X * 0.17, 0.45, 1.3)
	-- the tracks' outer edges sit about at the hull's width
	local half = math.max(size.X * 0.5 - w * 0.6, 0.6)
	st = { Root = root, Half = half, W = w, Last = {}, Tracked = not m:GetAttribute("Static"), Low = size.Y * 0.35 }
	-- wheeled vehicles and towed guns don't leave tread
	local kind = m:GetAttribute("Type") or m:GetAttribute("Class")
	if kind == "AT" or kind == "Gun" or m:GetAttribute("Wheeled") then st.Tracked = false end
	state[m] = st
	return st
end

local lastTick = 0
RunService.Heartbeat:Connect(function()
	local now = os.clock()
	-- fading
	for _, pr in prints do
		local age = now - (pr.Born or now)
		if pr.Part.Parent then
			if age > LIFE + FADE then pr.Part.Parent = nil
			elseif age > LIFE then
				local f = (age - LIFE) / FADE
				pr.Part.Transparency = BASE_T + (1 - BASE_T) * f
				pr.Tex.Transparency = 0.35 + 0.65 * f
			end
		end
	end
	if now - lastTick < 0.08 then return end
	lastTick = now
	local cam = workspace.CurrentCamera.CFrame.Position
	for _, f in squads:GetChildren() do
		for _, m in f:GetChildren() do
			if not m:IsA("Model") or m:GetAttribute("Destroyed") then continue end
			local st = trackOffsets(m)
			if not st or not st.Tracked or not st.Root.Parent then continue end
			local rc = st.Root.CFrame
			if (rc.Position - cam).Magnitude > NEAR then st.Last = {}; continue end
			for _, side in { -1, 1 } do
				local top = rc:PointToWorldSpace(Vector3.new(side * st.Half, 1, 0))
				local hit = workspace:Raycast(top, Vector3.new(0, -8, 0), rp)
				-- only the ground itself takes a print (not a sandbag, crate or wreck the track rides over)
				if hit and (hit.Normal.Y < 0.7 or (hit.Instance ~= Terrain and hit.Position.Y > rc.Position.Y - st.Low)) then hit = nil end
				if not hit then st.Last[side] = nil; continue end
				local p = hit.Position
				local last = st.Last[side]
				if not last then st.Last[side] = p
				else
					local d = (p - last).Magnitude
					if d > 12 then st.Last[side] = p                     -- (a teleport or respawn, not a drive)
					elseif d >= STEP then
						lay(last, p, st.W, hit)
						st.Last[side] = p
						if hit.Instance == Terrain then
							-- the whole width of the tank rolls the grass flat, not only the two tracks
							flatten(p)
							if side == 1 then flatten(rc:PointToWorldSpace(Vector3.new(0, 0, 0))) ; flatten(rc:PointToWorldSpace(Vector3.new(0, 0, 2.5))) end
							flatten(p + rc.LookVector * 2)
						end
					end
				end
			end
		end
	end
	for m in state do if not m.Parent then state[m] = nil end end
end)
