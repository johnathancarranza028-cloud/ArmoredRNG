--[[
	CampFlagSwap - the base camp flies YOUR side's flag on a map two campaigns share.
	Pacific (Henderson Field), New Guinea (Buna-Gona) and Okinawa (Shuri) were built for the US campaign, with the
	Stars and Stripes over the camp. Fighting them in the Japanese campaign, this screen takes the stripes and
	canton down and runs up the Hinomaru (white field, red disc - as on the Japanese campaign's own maps) on the
	same pole. Only on this client, only while your campaign is Japanese; it goes back for the US campaign.
]]
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local Defs = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("AreaDefs"))

-- the cloth of any camp flag (the pole, finial, sign and its posts stay)
local KEEP = { Pole = true, Finial = true, SafeSign = true, SignPost = true }
local swapped = {}     -- [flag model] = { nation, parts = { [part] = transparency }, made = { parts } }

local function campaignFaction()
	local d = Defs.Get(player:GetAttribute("Campaign") or "")
	return d and d.Player
end
-- the flag the map was built with: its own nation's (the US cloth on the American maps, the German on Paris /
-- Stalingrad); a sub-campaign fighting there runs up its own
local function builtFor(flag)
	if flag:FindFirstChild("Canton") or flag:FindFirstChild("Stripe") then return "US" end
	if flag:FindFirstChild("CrossB1") then return "Germany" end
	return nil
end
local function flagOf(area)
	local a = area and workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(area)
	local bc = a and a:FindFirstChild("BaseCamp")
	local cd = bc and bc:FindFirstChild("CampDetail")
	return cd and cd:FindFirstChild("Flag")
end
local function part(parent, name, size, cf, col)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = Enum.Material.Fabric
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
local function restore(flag)
	local s = swapped[flag]
	if not s then return end
	for p, t in s.parts do if p.Parent then p.LocalTransparencyModifier = 0; p.Transparency = t end end
	for _, p in s.made do p:Destroy() end
	swapped[flag] = nil
end
-- the new cloth, the same place and size as the campaigns' own camp flags
local BUILD = {
	-- the Hinomaru: white field, red disc
	Japan = function(flag, at, made)
		table.insert(made, part(flag, "JP_Banner", Vector3.new(4.6, 3, 0.06), at, Color3.fromRGB(242, 242, 238)))
		for _, z in { 0.035, -0.035 } do
			local d = part(flag, "JP_Disc", Vector3.new(0.01, 1.8, 1.8), at * CFrame.new(0, 0, z) * CFrame.Angles(0, math.rad(90), 0), Color3.fromRGB(188, 0, 45))
			d.Shape = Enum.PartType.Cylinder
			table.insert(made, d)
		end
	end,
	-- the Union Flag: blue field, the white saltire with the red one on it, the white-edged red cross
	UK = function(flag, at, made)
		local W, H = 4.6, 3
		local BLUE, WHITE, RED = Color3.fromRGB(1, 33, 105), Color3.fromRGB(242, 242, 238), Color3.fromRGB(200, 16, 46)
		table.insert(made, part(flag, "UK_Field", Vector3.new(W, H, 0.06), at, BLUE))
		local ang = math.atan2(H, W)
		local len = math.sqrt(W * W + H * H) * 0.86
		for _, s in { 1, -1 } do
			table.insert(made, part(flag, "UK_Saltire", Vector3.new(len, 0.6, 0.07), at * CFrame.Angles(0, 0, s * ang), WHITE))
			table.insert(made, part(flag, "UK_SaltireRed", Vector3.new(len, 0.2, 0.08), at * CFrame.Angles(0, 0, s * ang) * CFrame.new(0, s * 0.1, 0), RED))
		end
		table.insert(made, part(flag, "UK_Cross", Vector3.new(W, 1.0, 0.09), at, WHITE))
		table.insert(made, part(flag, "UK_Cross", Vector3.new(1.0, H, 0.09), at, WHITE))
		table.insert(made, part(flag, "UK_CrossRed", Vector3.new(W, 0.6, 0.1), at, RED))
		table.insert(made, part(flag, "UK_CrossRed", Vector3.new(0.6, H, 0.1), at, RED))
	end,
}
local function raise(flag, nation)
	local pole = flag:FindFirstChild("Pole")
	if not pole or not BUILD[nation] then return end
	local s = swapped[flag]
	if s and s.Nation ~= nation then restore(flag); s = nil end
	if not s then
		s = { Nation = nation, parts = {}, made = {} }
		swapped[flag] = s
		BUILD[nation](flag, pole.CFrame * CFrame.new(2.4, 5.4, 0), s.made)
	end
	-- the old cloth (and any that streams in later)
	local mine = {}
	for _, p in s.made do mine[p] = true end
	for _, c in flag:GetChildren() do
		if c:IsA("BasePart") and not KEEP[c.Name] and not mine[c] and s.parts[c] == nil then s.parts[c] = c.Transparency; c.Transparency = 1 end
	end
end

local function refresh()
	local flag = flagOf(player:GetAttribute("Area"))
	local nation = campaignFaction()
	local want = flag and nation and BUILD[nation] and builtFor(flag) ~= nation and nation or nil
	for f, st in swapped do if f ~= flag or not want or st.Nation ~= want or not f.Parent then restore(f) end end
	if flag and want then raise(flag, want) end
end
player:GetAttributeChangedSignal("Area"):Connect(refresh)
player:GetAttributeChangedSignal("Campaign"):Connect(refresh)
task.spawn(function()
	while true do pcall(refresh); task.wait(2) end
end)
