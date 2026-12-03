--[[
	CrewAnim - towed-gun crews (figures with a CrewRole attribute, posed by TankRig.PoseCrew) come alive here,
	on this client only (Motor6D.Transform on top of the server's pose):
	  Loader  after every shot (the gun model's ShotT), over the reload time (ReloadEnd): turns and reaches back
	          for a round, swings it up and round, rams it into the breech, settles ready again
	  Gunner  flinches back from the sight as the gun fires; small breathing sway otherwise
	Killed crewmen (Dead) are left as the server laid them. Only guns within 260 studs of the camera animate.
]]
local RunService = game:GetService("RunService")
local cam = workspace.CurrentCamera
local guns = {}

local function motors(fig)
	local t = {}
	for _, d in fig:GetDescendants() do if d:IsA("Motor6D") then t[d.Name] = d end end
	return t
end
local function track(fig)
	local m = fig.Parent
	if not (m and m:IsA("Model")) then return end
	local g = guns[m]
	if not g then
		g = { Model = m }
		guns[m] = g
		m:GetAttributeChangedSignal("ShotT"):Connect(function()
			g.Shot = os.clock()
			local re = m:GetAttribute("ReloadEnd")
			g.Dur = re and math.clamp(re - workspace:GetServerTimeNow(), 1.5, 20) or 4
		end)
		m.AncestryChanged:Connect(function() if not m:IsDescendantOf(workspace) then guns[m] = nil end end)
	end
	g[fig:GetAttribute("CrewRole")] = { Fig = fig, Phase = math.random() * 4 }
end
local function consider(d)
	if d:IsA("Model") and d:GetAttribute("CrewRole") then task.defer(track, d) end
end
for _, d in workspace:GetDescendants() do consider(d) end
workspace.DescendantAdded:Connect(consider)

local function ang(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end
local function smooth(t) t = math.clamp(t, 0, 1); return t * t * (3 - 2 * t) end
local function set(M, name, cf) local j = M[name]; if j then j.Transform = cf end end
-- the loader's drill is the keyframed Load clip (Squads.AnimClips, made in Blender), stretched over the reload;
-- only the upper body - the server has already set his legs where he kneels or stands
local CP = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("ClipPlayer"))
local UPPER = { "Waist", "Neck", "RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow", "RightWrist", "LeftWrist" }
local LOAD_LEN = CP.Len("Load")

-- the soldiers (TankRig.GunCrewman - real infantry figures): whole-body clips made in Blender (scene CrewAnim)
--   Gunner  GunLay: kneeling at the sight, working the traverse and elevation handwheels (loop);
--           GunFire after each shot: the yank on the firing lever and the flinch from the blast
--   Loader  GunReady: crouched behind the breech with the next round (loop);
--           GunLoad after each shot: up to the breech, ram it home, turn for the next round from the box,
--           back into the ready crouch (played over the gun's reload, never slower than the clip itself)
-- A killed man (Dead) drops his pose and is left as the server laid him.
local ALL = { "Root", "Waist", "Neck", "RightShoulder", "RightElbow", "RightWrist", "LeftShoulder", "LeftElbow", "LeftWrist",
	"RightHip", "RightKnee", "RightAnkle", "LeftHip", "LeftKnee", "LeftAnkle" }
local FIRE_LEN, GLOAD_LEN = CP.Len("GunFire"), CP.Len("GunLoad")
local function pose(M, p, s)
	for _, jn in ALL do
		local j = M[jn]
		if j then
			local cf = p[jn]
			if not cf then j.Transform = CFrame.identity
			elseif jn == "Root" then j.Transform = cf.Rotation + cf.Position * s
			else j.Transform = cf end
		end
	end
end
local function soldierStep(g, now)
	local L = g.Loader
	if L and L.Fig.Parent then
		L.M = L.M or motors(L.Fig)
		L.S = L.S or L.Fig:GetScale()
		if L.Fig:GetAttribute("Dead") then
			if not L.Down then L.Down = true; pose(L.M, {}, L.S) end
		else
			local sh = L.Fig:FindFirstChild("Shell")
			local since = g.Shot and now - g.Shot or math.huge
			local playDur = math.min(GLOAD_LEN, g.Dur or GLOAD_LEN)
			if since < playDur then
				local u = since / playDur
				pose(L.M, CP.Sample("GunLoad", u * GLOAD_LEN), L.S)
				-- (the round goes into the breech on the ram, the next comes out of the box as he turns back)
				if sh then sh.LocalTransparencyModifier = (u > 0.3 and u < 0.62) and 1 or 0 end
			else
				pose(L.M, CP.Sample("GunReady", now + (L.Phase or 0)), L.S)
				if sh then sh.LocalTransparencyModifier = 0 end
			end
		end
	end
	local G = g.Gunner
	if G and G.Fig.Parent then
		G.M = G.M or motors(G.Fig)
		G.S = G.S or G.Fig:GetScale()
		if G.Fig:GetAttribute("Dead") then
			if not G.Down then G.Down = true; pose(G.M, {}, G.S) end
		else
			local since = g.Shot and now - g.Shot or math.huge
			if since < FIRE_LEN then pose(G.M, CP.Sample("GunFire", since), G.S)
			else pose(G.M, CP.Sample("GunLay", now + (G.Phase or 0)), G.S) end
		end
	end
end

RunService.RenderStepped:Connect(function()
	local now = os.clock()
	local cp = cam.CFrame.Position
	for m, g in guns do
		local root = m.PrimaryPart or m:FindFirstChild("Root")
		if root and (root.Position - cp).Magnitude < 260 and (g.Loader or g.Gunner) and ((g.Loader or g.Gunner).Fig:GetAttribute("Soldier")) then
			if not m:GetAttribute("Destroyed") then soldierStep(g, now) end
		elseif root and (root.Position - cp).Magnitude < 260 and not m:GetAttribute("Destroyed") then
			local t = g.Shot and (now - g.Shot) / (g.Dur or 4) or 2
			local L = g.Loader
			if L and L.Fig.Parent and not L.Fig:GetAttribute("Dead") then
				L.M = L.M or motors(L.Fig)
				-- turn and reach back for a round, swing it up and round, ram it home, settle with the next one ready
				local tt = math.clamp(t, 0, 1)
				local pose = CP.Sample("Load", tt * LOAD_LEN)
				for _, jn in UPPER do set(L.M, jn, pose[jn]) end
				-- (waiting: breathing)
				if t >= 1 then set(L.M, "Waist", pose.Waist * ang(math.sin(now * 1.3) * 1.5, 0, 0)) end
				local shellOn = tt < 0.17 or (tt > 0.28 and tt < 0.74) or tt > 0.92
				local s = L.Fig:FindFirstChild("Shell")
				if s then s.LocalTransparencyModifier = shellOn and 0 or 1 end
			end
			local G = g.Gunner
			if G and G.Fig.Parent and not G.Fig:GetAttribute("Dead") then
				G.M = G.M or motors(G.Fig)
				local f = (g.Shot and now - g.Shot < 0.5) and math.sin((now - g.Shot) / 0.5 * math.pi) or 0
				set(G.M, "Waist", ang(9 * f + math.sin(now * 1.1) * 1.2))
				set(G.M, "LeftShoulder", ang(-12 * f)); set(G.M, "RightShoulder", ang(-12 * f))
			end
		end
	end
end)
