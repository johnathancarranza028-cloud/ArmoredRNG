--[[
	LoadingScreen — replaces Roblox's default loader. Stays up until this player's battle is actually ready:
	  1. game assets loaded          2. service record (profile) loaded
	  3. your front's map copy built  4. you're standing at the base camp
	Then it fades out. A small tank rides along the progress "road"; field-manual tips rotate underneath.
	(Gives up waiting after 45 s so nobody is ever stuck behind it.)
]]
local Players = game:GetService("Players")
local RF = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local player = Players.LocalPlayer

local OLIVE = Color3.fromRGB(28, 30, 26)
local OLIVE2 = Color3.fromRGB(40, 43, 37)
local TEXT = Color3.fromRGB(235, 232, 220)
local DIM = Color3.fromRGB(150, 150, 140)
local GOLD = Color3.fromRGB(240, 200, 90)
local GREEN = Color3.fromRGB(120, 140, 70)

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 1000
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
local root = Instance.new("CanvasGroup")
root.Size = UDim2.fromScale(1, 1); root.BackgroundTransparency = 1; root.BorderSizePixel = 0; root.Parent = gui
-- the backdrop gets the gradient (on the CanvasGroup itself it would tint every child)
local bg = Instance.new("Frame")
bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.new(1, 1, 1); bg.BorderSizePixel = 0; bg.Parent = root
local grad = Instance.new("UIGradient")
grad.Rotation = 90
grad.Color = ColorSequence.new(Color3.fromRGB(46, 50, 40), Color3.fromRGB(18, 19, 16))
grad.Parent = bg

local function frame(parent, size, pos, color, tr)
	local f = Instance.new("Frame"); f.Size = size; f.Position = pos or UDim2.new(); f.BackgroundColor3 = color or OLIVE2
	f.BackgroundTransparency = tr or 0; f.BorderSizePixel = 0; f.Parent = parent
	return f
end
local function text(parent, str, size, pos, ts, color, font)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = size; t.Position = pos or UDim2.new()
	t.Text = str; t.TextSize = ts; t.TextColor3 = color or TEXT; t.Font = font or Enum.Font.GothamBlack; t.Parent = parent
	return t
end
local function round(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = o end

-- map-table grid behind everything
for i = 1, 24 do
	frame(root, UDim2.new(0, 1, 1, 0), UDim2.fromScale(i / 24, 0), Color3.fromRGB(255, 255, 255), 0.965)
	if i <= 14 then frame(root, UDim2.new(1, 0, 0, 1), UDim2.fromScale(0, i / 14), Color3.fromRGB(255, 255, 255), 0.965) end
end
-- corner stencil marks
local stamp = text(root, "REF. 1939–1945 · FIELD ISSUE", UDim2.fromOffset(320, 20), UDim2.new(0, 28, 0, 22), 12, DIM, Enum.Font.GothamBold)
stamp.TextXAlignment = Enum.TextXAlignment.Left

-- centre column (scaled for small screens)
local col = frame(root, UDim2.fromOffset(640, 330), UDim2.fromScale(0.5, 0.46), OLIVE, 1)
col.AnchorPoint = Vector2.new(0.5, 0.5)
local sc = Instance.new("UIScale"); sc.Parent = col
local function fit()
	local cam = workspace.CurrentCamera
	local w = cam and cam.ViewportSize.X or 1280
	sc.Scale = math.clamp((w - 32) / 640, 0.45, 1.4)
end
fit()
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end

local t1 = text(col, "ARMORED", UDim2.new(1, 0, 0, 86), UDim2.fromOffset(0, 0), 86, TEXT)
local t2 = text(col, "R N G", UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 84), 38, GOLD)
local rule = frame(col, UDim2.fromOffset(300, 2), UDim2.new(0.5, -150, 0, 136), GOLD, 0.3)
local sub = text(col, "WWII TANK COMMAND", UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 146), 15, DIM, Enum.Font.GothamBold)
for _, t in { t1, t2, sub } do t.TextXAlignment = Enum.TextXAlignment.Center end

-- the road (progress bar) and the tank that drives it
local road = frame(col, UDim2.fromOffset(520, 10), UDim2.new(0.5, -260, 0, 240), Color3.fromRGB(16, 17, 14)); round(road, 5)
local rs = Instance.new("UIStroke"); rs.Color = Color3.fromRGB(70, 74, 60); rs.Thickness = 1; rs.Parent = road
local fill = frame(road, UDim2.fromScale(0, 1), nil, GREEN); round(fill, 5)
local fg = Instance.new("UIGradient"); fg.Color = ColorSequence.new(Color3.fromRGB(96, 116, 56), GOLD); fg.Parent = fill
local tank = frame(col, UDim2.fromOffset(48, 26), UDim2.new(0.5, -260, 0, 212), OLIVE, 1)
tank.AnchorPoint = Vector2.new(0.5, 0)
do
	local body = Color3.fromRGB(92, 104, 70)
	local dark = Color3.fromRGB(34, 36, 30)
	local trk = frame(tank, UDim2.fromOffset(44, 9), UDim2.fromOffset(2, 17), dark); round(trk, 4)
	for i = 0, 4 do local w = frame(tank, UDim2.fromOffset(6, 6), UDim2.fromOffset(5 + i * 8, 18.5), Color3.fromRGB(70, 72, 62)); round(w, 3) end
	local hull = frame(tank, UDim2.fromOffset(40, 8), UDim2.fromOffset(4, 10), body); round(hull, 2)
	local tur = frame(tank, UDim2.fromOffset(18, 8), UDim2.fromOffset(13, 3), body); round(tur, 3)
	frame(tank, UDim2.fromOffset(20, 3), UDim2.fromOffset(30, 5), body)
	local star = text(tank, "★", UDim2.fromOffset(8, 8), UDim2.fromOffset(18, 3), 7, Color3.fromRGB(235, 232, 220), Enum.Font.GothamBold)
end
local status = text(col, "Loading the front…", UDim2.fromOffset(400, 18), UDim2.new(0.5, -260, 0, 258), 13, TEXT, Enum.Font.GothamBold)
status.TextXAlignment = Enum.TextXAlignment.Left
local pct = text(col, "0%", UDim2.fromOffset(100, 18), UDim2.new(0.5, 160, 0, 258), 13, GOLD, Enum.Font.GothamBold)
pct.TextXAlignment = Enum.TextXAlignment.Right

-- field-manual tips along the bottom
local TIPS = {
	"Click a point on the map (M) or right-click the ground to send your platoon there.",
	"Every crate roll adds a tank — 2x of a tank can fill two platoon slots.",
	"A knocked-out light tank is back from repairs in 20 s. Mediums take 30, heavies 45.",
	"Enemy spotted behind sandbags? Your gunners will try to blow straight through the cover.",
	"Sandbags break in a shell or two. Log walls take more, concrete a lot more.",
	"Each point you capture pays Supplies — and every one after it pays more.",
	"A gun that fires gives itself away: the muzzle flash marks it for a few seconds.",
	"Recon light tanks radio everything they spot to the whole platoon.",
	"Press Tab to see who else is fighting on this server.",
	"Every commander fights their own war: your enemies and your rubble are yours alone.",
}
local tipBox = frame(root, UDim2.new(1, -64, 0, 44), UDim2.new(0, 32, 1, -72), OLIVE2, 0.35); round(tipBox, 8)
local tipHead = text(tipBox, "FIELD MANUAL", UDim2.fromOffset(120, 44), UDim2.fromOffset(14, 0), 12, GOLD, Enum.Font.GothamBlack)
tipHead.TextXAlignment = Enum.TextXAlignment.Left
local tip = text(tipBox, "", UDim2.new(1, -150, 1, 0), UDim2.fromOffset(136, 0), 14, TEXT, Enum.Font.Gotham)
tip.TextXAlignment = Enum.TextXAlignment.Left; tip.TextWrapped = true
local tipIdx = math.random(#TIPS)
tip.Text = TIPS[tipIdx]

gui.Parent = player:WaitForChild("PlayerGui")
RF:RemoveDefaultLoadingScreen()

-- ---------- what we're waiting for ----------
local STEPS = {
	{ "Loading the front…", function()
		return game:IsLoaded() and ContentProvider.RequestQueueSize < 8
	end },
	{ "Opening your service record…", function() return player:GetAttribute("ProfileLoaded") == true end },
	{ "Laying out the battlefield…", function()
		local id = player:GetAttribute("Area")
		local A = workspace:FindFirstChild("Areas")
		local a = id and A and A:FindFirstChild(id)
		return a ~= nil and a:FindFirstChild("Zones") ~= nil and a:FindFirstChild("Buildings") ~= nil
	end },
	{ "Reporting to base camp…", function()
		local c = player.Character
		return c ~= nil and c:FindFirstChild("HumanoidRootPart") ~= nil
	end },
}
local t0 = os.clock()
local shown, target = 0, 0
local done = false
local lastTip = os.clock()
local conn
conn = RunService.RenderStepped:Connect(function(dt)
	-- how far along: finished steps, plus asset-queue progress inside step 1
	local k = 0
	for i, s in STEPS do
		if s[2]() then k = i else
			status.Text = s[1]
			break
		end
	end
	target = k / #STEPS
	if k == 0 then
		local q = ContentProvider.RequestQueueSize
		target = 0.22 * (1 - math.clamp(q / 200, 0, 1))
	end
	if k == #STEPS then status.Text = "Ready. Mount up!" end
	-- creep forward a little while waiting so it never looks frozen
	local creep = math.min(0.2, (os.clock() - t0) * 0.004)
	local want = math.min(1, target + (k < #STEPS and creep / #STEPS or 0))
	shown += (want - shown) * math.min(1, dt * 4)
	fill.Size = UDim2.fromScale(shown, 1)
	tank.Position = UDim2.new(0.5, -260 + 520 * shown, 0, 212 + math.sin(os.clock() * 18) * 0.6)
	pct.Text = math.floor(shown * 100 + 0.5) .. "%"
	if os.clock() - lastTip > 4.5 then
		lastTip = os.clock()
		tipIdx = tipIdx % #TIPS + 1
		tip.Text = TIPS[tipIdx]
	end
	if k == #STEPS and shown > 0.985 and os.clock() - t0 > 2.5 then done = true end
	if os.clock() - t0 > 45 then done = true end
end)

repeat task.wait() until done
conn:Disconnect()
fill.Size = UDim2.fromScale(1, 1); pct.Text = "100%"
task.wait(0.25)
local fade = TweenService:Create(root, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 })
fade:Play(); fade.Completed:Wait()
gui:Destroy()
