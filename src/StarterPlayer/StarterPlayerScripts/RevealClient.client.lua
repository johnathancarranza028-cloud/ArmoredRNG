--[[
	RevealClient — the last few defenders get outlined. The session server sets Reveal = true on enemy models
	(men and tanks) when a point our tanks are fighting over is down to under 6 of them, or the whole area is;
	they get a red outline through walls and a marker overhead until they're dead or the flag clears.
]]
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local marks = {}   -- model -> { Highlight, Billboard }

local function alive(m)
	if not m.Parent then return false end
	if m:GetAttribute("Destroyed") or m:GetAttribute("State") == "Destroyed" then return false end
	local hum = m:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then return false end
	return true
end
local function hidden(m)
	-- another player's private enemies are hidden on this client (made invisible): don't outline those
	local p = m.PrimaryPart or m:FindFirstChild("HumanoidRootPart") or m:FindFirstChildWhichIsA("BasePart", true)
	return p == nil or (p.LocalTransparencyModifier >= 1 and p.Transparency >= 1)
end
local function add(m)
	local h = Instance.new("Highlight")
	h.FillColor = Color3.fromRGB(255, 60, 40); h.FillTransparency = 0.7
	h.OutlineColor = Color3.fromRGB(255, 90, 60); h.OutlineTransparency = 0
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; h.Adornee = m; h.Parent = m
	local head = m:FindFirstChild("Head") or m.PrimaryPart or m:FindFirstChildWhichIsA("BasePart", true)
	local bb = Instance.new("BillboardGui"); bb.Size = UDim2.fromOffset(22, 22); bb.AlwaysOnTop = true
	bb.StudsOffset = Vector3.new(0, m:FindFirstChildOfClass("Humanoid") and 2.2 or 4.5, 0); bb.Adornee = head
	local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.fromScale(1, 1); l.Text = "▼"
	l.TextColor3 = Color3.fromRGB(255, 80, 60); l.TextScaled = true; l.Font = Enum.Font.GothamBlack; l.TextStrokeTransparency = 0.2; l.Parent = bb
	bb.Parent = player:WaitForChild("PlayerGui")
	marks[m] = { h, bb }
end
local function drop(m)
	local k = marks[m]
	if k then for _, o in k do o:Destroy() end; marks[m] = nil end
end
local function scan(folder)
	if not folder then return end
	for _, m in folder:GetChildren() do
		if m:IsA("Model") then
			local want = m:GetAttribute("Reveal") == true and alive(m) and not hidden(m)
			if want and not marks[m] then add(m) elseif not want and marks[m] then drop(m) end
		end
	end
end
while true do
	-- (this player's own enemies: Enemies_<UserId>; other players' are hidden here anyway)
	scan(workspace:FindFirstChild("Enemies_" .. player.UserId) or workspace:FindFirstChild("Enemies"))
	local sq = workspace:FindFirstChild("Squads")
	if sq then for _, f in sq:GetChildren() do if f.Name == "_Axis_" .. player.UserId or f.Name:sub(1, 6) == "_Axis_" and not f.Name:match("^_Axis_%d+$") then scan(f) end end end
	for m in marks do if not m.Parent or not alive(m) then drop(m) end end
	task.wait(0.3)
end
