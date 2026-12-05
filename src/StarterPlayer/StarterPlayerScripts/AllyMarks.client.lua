--[[
	AllyMarks - telling other commanders' tanks apart. Every player has a colour (Player attribute SquadColor, set by
	ServerScriptService.SquadColors). Each tank belonging to another player gets, on this screen only:
	  * a name tag over it (their name, the tank) in their colour - fades out far away, never on your own tanks
	  * a whip aerial on the turret (hull roof on casemate guns) flying a signal pennant in their colour, the way
	    WW2 units marked tanks with pennants and flags. Models that already have an aerial fly it from that.
	Your own tanks keep the green outline; selected yellow; enemies red - none of those colours are handed out.
	Map dots in the same colours are drawn by SquadClient.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local squads = workspace:WaitForChild("Squads")
-- (tags are screen labels placed over each tank every frame, the same way the zone names are drawn)
local gui = Instance.new("ScreenGui"); gui.Name = "AllyTags"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = -1
gui.Parent = player:WaitForChild("PlayerGui")
local fx = Instance.new("Folder"); fx.Name = "AllyMarks"; fx.Parent = workspace

local TAG_FAR, TAG_FADE = 320, 60          -- tags fade out over the last TAG_FADE studs before TAG_FAR
local PENNANT_NEAR = 220                   -- pennants are built for tanks this close
local units = {}                           -- model -> state

local function colorOf(p) return p:GetAttribute("SquadColor") or Color3.fromRGB(255, 150, 40) end
local function alive(m) return not m:GetAttribute("Destroyed") and (m:GetAttribute("Health") or 1) > 0 end

-- ---------- the aerial: where it stands ----------
local function aerialMount(m, root)
	-- an aerial the model already has: fly the pennant from its tip
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			local n = p.Name:lower()
			if n:find("antenna") or n:find("aerial") or n:find("whip") then
				local s = p.Size
				local long = math.max(s.X, s.Y, s.Z)
				local axis = (long == s.Y and p.CFrame.UpVector) or (long == s.X and p.CFrame.RightVector) or p.CFrame.LookVector
				if axis.Y < 0 then axis = -axis end
				local tip = p.Position + axis * long / 2
				return p, p.CFrame:ToObjectSpace(CFrame.new(tip)), 0
			end
		end
	end
	-- otherwise a whip on the turret roof, back corner on the left; casemate guns: back of the hull roof
	-- on the back deck of the hull, left side (where most WW2 tanks carried their aerial)
	local turret = m:FindFirstChild("Turret")
	local ref = root
	local parts = {}
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= root and p.Transparency < 0.9 and p.Name ~= "Blocker" and not p.Name:lower():find("track") then table.insert(parts, p) end
	end
	if #parts == 0 then return nil end
	local rc = ref.CFrame
	local lo, hi = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, p in parts do
		local c = rc:ToObjectSpace(p.CFrame)
		local s = p.Size / 2
		for _, sx in { -1, 1 } do for _, sy in { -1, 1 } do for _, sz in { -1, 1 } do
			local v = c:PointToWorldSpace(Vector3.new(sx * s.X, sy * s.Y, sz * s.Z))
			lo = lo:Min(v); hi = hi:Max(v)
		end end end
	end
	-- which way the gun points, in ref's frame (the aerial goes at the other end)
	local fwd = -1
	local gun = turret and turret:FindFirstChild("Gun")
	if gun then
		local ok, gcf = pcall(function() return gun:GetBoundingBox() end)
		if ok then fwd = (rc:PointToObjectSpace(gcf.Position).Z > (lo.Z + hi.Z) / 2) and 1 or -1 end
	end
	local x = lo.X + (hi.X - lo.X) * 0.25
	local z = fwd > 0 and (lo.Z + (hi.Z - lo.Z) * 0.12) or (hi.Z - (hi.Z - lo.Z) * 0.12)
	-- stand it on the roof: ray down onto the actual surface under that point
	local top = rc:PointToWorldSpace(Vector3.new(x, hi.Y + 2, z))
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = parts
	local hit = workspace:Raycast(top, -rc.UpVector * (hi.Y - lo.Y + 3), rp)
	local y = hit and rc:PointToObjectSpace(hit.Position).Y or hi.Y
	return ref, CFrame.new(x, y, z), (hi.Y - lo.Y)
end

local function buildPennant(st)
	local m, root = st.Model, st.Root
	local ref, off, h = aerialMount(m, root)
	if not ref then st.NoPennant = true return end
	local hull = m:GetAttribute("HullSize")
	local scale = math.max(1, (typeof(hull) == "Vector3" and hull.X or 4) / 4)
	local col = colorOf(st.Owner)
	local rod
	local len = 2.6 * scale
	if h ~= 0 then
		rod = Instance.new("Part"); rod.Name = "Whip"
		rod.Size = Vector3.new(0.04, len, 0.04)
		rod.Color = Color3.fromRGB(78, 80, 70); rod.Material = Enum.Material.Metal
		rod.Anchored = true; rod.CanCollide = false; rod.CanQuery = false; rod.CanTouch = false; rod.CastShadow = false
		rod.Parent = fx
	else
		len = 0
	end
	-- a symmetrical signal pennant tapering to a point: two mirrored wedges, upper and lower half
	local PH, PL = 0.52 * scale, 1.1 * scale
	local function half(name)
		local w = Instance.new("WedgePart"); w.Name = name
		w.Size = Vector3.new(0.05, PH / 2, PL)
		w.Color = col; w.Material = Enum.Material.Fabric
		w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CanTouch = false; w.CastShadow = false
		w.Parent = fx
		return w
	end
	st.Pennant = { Ref = ref, Off = off, Rod = rod, Flag = half("PennantTop"), Flag2 = half("PennantBottom"), PH = PH, PL = PL,
		Len = len, Scale = scale, Phase = math.random() * 6.28 }
end
local function dropPennant(st)
	local pn = st.Pennant
	if pn then
		if pn.Rod then pn.Rod:Destroy() end
		pn.Flag:Destroy(); if pn.Flag2 then pn.Flag2:Destroy() end
		st.Pennant = nil
	end
end

-- ---------- the name tag ----------
local function buildTag(st)
	local bb = Instance.new("Frame"); bb.Name = "AllyTag"; bb.BackgroundTransparency = 1
	bb.Size = UDim2.fromOffset(170, 34); bb.AnchorPoint = Vector2.new(0.5, 1); bb.Visible = false
	local hull = st.Model:GetAttribute("HullSize")
	st.TagUp = (typeof(hull) == "Vector3" and hull.Y or 3.5) + 1.3
	local name = Instance.new("TextLabel"); name.Name = "Who"
	name.BackgroundTransparency = 1; name.Size = UDim2.new(1, 0, 0, 18)
	name.Font = Enum.Font.GothamBold; name.TextSize = 16; name.TextStrokeTransparency = 0.25
	name.Text = st.Owner.DisplayName; name.Parent = bb
	local sub = Instance.new("TextLabel"); sub.Name = "What"
	sub.BackgroundTransparency = 1; sub.Position = UDim2.fromOffset(0, 17); sub.Size = UDim2.new(1, 0, 0, 14)
	sub.Font = Enum.Font.GothamMedium; sub.TextSize = 12; sub.TextStrokeTransparency = 0.35
	sub.TextColor3 = Color3.fromRGB(225, 225, 215); sub.Parent = bb
	bb.Parent = gui
	st.Tag = bb
end

local function track(m, owner)
	if units[m] or not m:IsA("Model") then return end
	local root = m:FindFirstChild("Root") or m.PrimaryPart
	if not root then
		task.delay(1, function() if m.Parent and not units[m] then track(m, owner) end end)
		return
	end
	local st = { Model = m, Root = root, Owner = owner }
	units[m] = st
	buildTag(st)
	m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(workspace) then
			dropPennant(st); if st.Tag then st.Tag:Destroy() end
			units[m] = nil
		end
	end)
end

local function watchFolder(f)
	if not f:IsA("Folder") and not f:IsA("Model") then return end
	local owner = Players:FindFirstChild(f.Name)
	-- (Studio only: workspace attribute AllyMarksTest marks your own tanks too, to check the look in a solo test)
	if not owner or (owner == player and not (RunService:IsStudio() and workspace:GetAttribute("AllyMarksTest"))) then return end
	for _, m in f:GetChildren() do track(m, owner) end
	f.ChildAdded:Connect(function(m) track(m, owner) end)
end
for _, f in squads:GetChildren() do watchFolder(f) end
squads.ChildAdded:Connect(watchFolder)

-- ---------- every so often: tag text / fading, which tanks fly a pennant ----------
task.spawn(function()
	while true do
		local cam = workspace.CurrentCamera
		local cp = cam and cam.CFrame.Position or Vector3.zero
		for m, st in units do
			if not (m.Parent and st.Root.Parent) then continue end
			local live = alive(m)
			local d = (st.Root.Position - cp).Magnitude
			local col = colorOf(st.Owner)
			if st.Tag then
				st.Live = live
				local fade = math.clamp((d - (TAG_FAR - TAG_FADE)) / TAG_FADE, 0, 1)
				local who, what = st.Tag.Who, st.Tag.What
				who.TextColor3 = col
				who.TextTransparency = fade; who.TextStrokeTransparency = 0.25 + fade * 0.75
				what.Text = m:GetAttribute("Short") or m:GetAttribute("TankId") or ""
				what.TextTransparency = fade; what.TextStrokeTransparency = 0.35 + fade * 0.65
			end
			if live and d < PENNANT_NEAR and not st.Pennant and not st.NoPennant then buildPennant(st)
			elseif st.Pennant and (not live or d > PENNANT_NEAR + 30) then dropPennant(st) end
			if st.Pennant then st.Pennant.Flag.Color = col; st.Pennant.Flag2.Color = col end
		end
		task.wait(0.25)
	end
end)

-- ---------- every frame: the aerial follows the turret, the pennant streams back and flutters ----------
RunService.RenderStepped:Connect(function()
	local t = os.clock()
	local ps, cfs = {}, {}
	for m, st in units do
		local pn = st.Pennant
		if not (pn and pn.Ref.Parent and pn.Flag.Parent) then continue end
		local base = pn.Ref.CFrame * pn.Off
		local up = st.Root.CFrame.UpVector
		local foot = base.Position
		-- the whip leans back a little and whips with speed
		local v = st.Root.AssemblyLinearVelocity
		local speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local back = -st.Root.CFrame.LookVector
		local sway = math.sin(t * 3 + pn.Phase) * 0.04 + math.min(speed, 15) * 0.01
		local axis = (up + back * sway).Unit
		local tip = foot + axis * pn.Len
		if pn.Rod then
			table.insert(ps, pn.Rod)
			table.insert(cfs, CFrame.lookAt(foot + axis * pn.Len / 2, foot + axis * pn.Len / 2 + back, axis))
		end
		-- pennant: hangs from the tip, streams away from the direction of travel (or downwind when still)
		local wind = speed > 1 and -Vector3.new(v.X, 0, v.Z).Unit or Vector3.new(0.9, 0, 0.45).Unit
		local flap = math.sin(t * (6 + speed * 0.4) + pn.Phase) * (0.12 + math.min(speed, 12) * 0.02)
		local droop = math.rad(55) * math.clamp(1 - speed / 8, 0, 1) + math.rad(6)
		local stream = CFrame.lookAt(Vector3.zero, wind) * CFrame.Angles(0, flap, 0) * CFrame.Angles(-droop, 0, 0)
		local L, Hh = pn.PL, pn.PH
		-- the pennant's centre: its pole edge hangs from the tip, the body streams out along -Z of `stream`.
		-- A wedge's tall edge is its +Z end and its slope runs down to the -Z end, so the upper half is a wedge
		-- as it comes (flat underside on the centre line) and the lower half the same turned over
		local mid = CFrame.new(tip - axis * Hh / 2) * stream.Rotation * CFrame.new(0, 0, -L / 2)
		table.insert(ps, pn.Flag); table.insert(cfs, mid * CFrame.new(0, Hh / 4, 0))
		table.insert(ps, pn.Flag2); table.insert(cfs, mid * CFrame.new(0, -Hh / 4, 0) * CFrame.Angles(0, 0, math.pi))
	end
	if #ps > 0 then workspace:BulkMoveTo(ps, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
	local cam = workspace.CurrentCamera
	for m, st in units do
		local tag = st.Tag
		if not tag then continue end
		local show = false
		if st.Live and st.Root.Parent then
			local wp = st.Root.Position + Vector3.new(0, st.TagUp or 6, 0)
			local sp, onScreen = cam:WorldToViewportPoint(wp)
			if onScreen and sp.Z > 0 and sp.Z < TAG_FAR then
				show = true
				tag.Position = UDim2.fromOffset(sp.X, sp.Y)
			end
		end
		tag.Visible = show
	end
end)
