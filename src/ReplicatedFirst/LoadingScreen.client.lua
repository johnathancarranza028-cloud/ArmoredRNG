--[[
	LoadingScreen — a field dossier on the commander's desk while the battle is made ready:
	  1. game assets loaded          2. service record (profile) loaded
	  3. your front's map copy built  4. you're standing at the base camp
	Typed orders on a creased manila sheet, a red rubber stamp, a coffee ring, a paper clip, pencil notes in
	the margin, and the progress pencilled in as a route across a sketch map with a little tank creeping along
	it. Field-manual tips are scrawled on a note card. (Gives up waiting after 45 s so nobody is stuck.)
]]
local Players = game:GetService("Players")
local RF = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ContentProvider = game:GetService("ContentProvider")
local player = Players.LocalPlayer

local INK = Color3.fromRGB(38, 34, 30)
local PENCIL = Color3.fromRGB(78, 74, 70)
local PAPER = Color3.fromRGB(226, 212, 176)
local PAPER2 = Color3.fromRGB(214, 198, 158)
local RED = Color3.fromRGB(168, 36, 30)
local TYPE = Enum.Font.SpecialElite
local HAND = Enum.Font.IndieFlower
local MARKER = Enum.Font.PermanentMarker

local gui = Instance.new("ScreenGui")
gui.Name = "LoadingScreen"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 1000
local root = Instance.new("CanvasGroup")
root.Size = UDim2.fromScale(1, 1); root.BackgroundTransparency = 1; root.BorderSizePixel = 0; root.Parent = gui

local function frame(parent, size, pos, color, tr, rot)
	local f = Instance.new("Frame"); f.Size = size; f.Position = pos or UDim2.new(); f.BackgroundColor3 = color or PAPER
	f.BackgroundTransparency = tr or 0; f.BorderSizePixel = 0; f.Rotation = rot or 0; f.Parent = parent
	return f
end
local function text(parent, str, size, pos, ts, color, font, rot)
	local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = size; t.Position = pos or UDim2.new()
	t.Text = str; t.TextSize = ts; t.TextColor3 = color or INK; t.Font = font or TYPE; t.Rotation = rot or 0
	t.TextXAlignment = Enum.TextXAlignment.Left; t.Parent = parent
	return t
end
local function round(o, r) local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, r); c.Parent = o end
local rng = Random.new(1941)

-- the desk: dark planks
local desk = frame(root, UDim2.fromScale(1, 1), nil, Color3.fromRGB(58, 40, 28))
for i = 0, 11 do
	local plank = frame(desk, UDim2.new(1, 0, 1 / 12, -2), UDim2.fromScale(0, i / 12), Color3.fromRGB(64 + rng:NextInteger(-8, 8), 44 + rng:NextInteger(-6, 6), 30 + rng:NextInteger(-5, 5)))
	for k = 1, 3 do frame(plank, UDim2.new(rng:NextNumber(0.2, 0.6), 0, 0, 1), UDim2.fromScale(rng:NextNumber(0, 0.5), rng:NextNumber(0.2, 0.8)), Color3.fromRGB(40, 26, 18), 0.6) end
end
local vig = frame(root, UDim2.fromScale(1, 1), nil, Color3.new(0, 0, 0), 0)
local vg = Instance.new("UIGradient"); vg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.5, 1), NumberSequenceKeypoint.new(1, 0.35) }); vg.Parent = vig

-- everything on the desk scales together
local stage = frame(root, UDim2.fromOffset(900, 560), UDim2.fromScale(0.5, 0.5), PAPER, 1)
stage.AnchorPoint = Vector2.new(0.5, 0.5)
local sc = Instance.new("UIScale"); sc.Parent = stage
local function fit()
	local cam = workspace.CurrentCamera
	local v = cam and cam.ViewportSize or Vector2.new(1280, 720)
	sc.Scale = math.clamp(math.min((v.X - 32) / 900, (v.Y - 24) / 560), 0.35, 1.5)
end
fit()
if workspace.CurrentCamera then workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit) end

-- a second sheet peeking out underneath, then the orders sheet itself, a little askew
local under = frame(stage, UDim2.fromOffset(640, 470), UDim2.fromOffset(150, 50), PAPER2, 0, 3.5)
local sheet = frame(stage, UDim2.fromOffset(640, 480), UDim2.fromOffset(110, 30), PAPER, 0, -1.6)
local shade = Instance.new("UIGradient"); shade.Rotation = 35
shade.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(236, 224, 190)), ColorSequenceKeypoint.new(0.6, Color3.fromRGB(224, 208, 170)), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 182, 140)) })
shade.Parent = sheet
-- a fold crease and a few smudges
frame(sheet, UDim2.new(1, 0, 0, 1), UDim2.fromScale(0, 0.5), Color3.fromRGB(180, 162, 124), 0.3)
frame(sheet, UDim2.new(1, 0, 0, 1), UDim2.new(0, 0, 0.5, 1), Color3.fromRGB(250, 242, 220), 0.4)
for k = 1, 5 do local sm = frame(sheet, UDim2.fromOffset(rng:NextInteger(20, 60), rng:NextInteger(10, 30)), UDim2.fromOffset(rng:NextInteger(20, 580), rng:NextInteger(20, 430)), Color3.fromRGB(150, 128, 92), 0.88); round(sm, 20) end
-- paper clip on the top edge
local clip = frame(sheet, UDim2.fromOffset(16, 52), UDim2.fromOffset(520, -18), Color3.new(1, 1, 1), 1, 4)
local cs = Instance.new("UIStroke"); cs.Color = Color3.fromRGB(150, 156, 160); cs.Thickness = 2.5; cs.Parent = clip; round(clip, 8)
local clip2 = frame(clip, UDim2.fromOffset(8, 34), UDim2.fromOffset(4, 6), Color3.new(1, 1, 1), 1)
local cs2 = Instance.new("UIStroke"); cs2.Color = Color3.fromRGB(150, 156, 160); cs2.Thickness = 2; cs2.Parent = clip2; round(clip2, 4)

-- typed header
text(sheet, "HQ, 1st TANK PLATOON", UDim2.fromOffset(400, 18), UDim2.fromOffset(40, 30), 15, INK)
text(sheet, "FIELD ORDER No. " .. rng:NextInteger(12, 97) .. "          COPY 2 OF 3", UDim2.fromOffset(500, 18), UDim2.fromOffset(40, 50), 13, PENCIL)
local title = text(sheet, "ARMORED  RNG", UDim2.fromOffset(560, 64), UDim2.fromOffset(40, 84), 54, INK)
-- underline drawn by hand: a few short strokes, each a little off
local x = 42
for k = 1, 6 do
	local w = rng:NextInteger(58, 78)
	frame(sheet, UDim2.fromOffset(w, 3), UDim2.fromOffset(x, 148 + rng:NextNumber(-1.5, 1.5)), INK, 0.15, rng:NextNumber(-1.8, 1.8))
	x += w - 6
end
text(sheet, "Subject: armoured operations, 1939 - 1945.  Commander to report to base camp.", UDim2.fromOffset(560, 18), UDim2.fromOffset(40, 166), 13, INK)

-- the rubber stamp, a bit crooked and patchy
local stamp = frame(sheet, UDim2.fromOffset(200, 56), UDim2.fromOffset(410, 12), Color3.new(1, 1, 1), 1, -7)
local ss = Instance.new("UIStroke"); ss.Color = RED; ss.Thickness = 4; ss.Transparency = 0.18; ss.Parent = stamp; round(stamp, 6)
local st = text(stamp, "RESTRICTED", UDim2.fromScale(1, 1), nil, 31, RED, TYPE); st.TextXAlignment = Enum.TextXAlignment.Center; st.TextTransparency = 0.15
for k = 1, 7 do frame(stamp, UDim2.fromOffset(rng:NextInteger(6, 18), rng:NextInteger(3, 7)), UDim2.fromOffset(rng:NextInteger(6, 190), rng:NextInteger(6, 52)), PAPER, 0.25) end

-- coffee ring
local ring = frame(sheet, UDim2.fromOffset(120, 116), UDim2.fromOffset(470, 300), Color3.new(1, 1, 1), 1)
local rs = Instance.new("UIStroke"); rs.Color = Color3.fromRGB(120, 78, 40); rs.Thickness = 5; rs.Transparency = 0.72; rs.Parent = ring; round(ring, 60)
local ring2 = frame(sheet, UDim2.fromOffset(110, 108), UDim2.fromOffset(478, 305), Color3.new(1, 1, 1), 1)
local rs2 = Instance.new("UIStroke"); rs2.Color = Color3.fromRGB(120, 78, 40); rs2.Thickness = 2; rs2.Transparency = 0.82; rs2.Parent = ring2; round(ring2, 56)

-- the sketch map: camp on the left, the front on the right, the route pencilled in as we go
local map = frame(sheet, UDim2.fromOffset(560, 150), UDim2.fromOffset(40, 200), PAPER, 1)
text(map, "OBJECTIVE", UDim2.fromOffset(120, 22), UDim2.fromOffset(470, 6), 18, RED, HAND, 4)
local cross = text(map, "X", UDim2.fromOffset(40, 40), UDim2.fromOffset(500, 50), 40, RED, MARKER, 8)
text(map, "camp", UDim2.fromOffset(60, 20), UDim2.fromOffset(0, 104), 18, PENCIL, HAND, -3)
local campBox = frame(map, UDim2.fromOffset(26, 20), UDim2.fromOffset(6, 74), Color3.new(1, 1, 1), 1, -4)
local cb = Instance.new("UIStroke"); cb.Color = PENCIL; cb.Thickness = 2; cb.Parent = campBox
-- the route: dashes along a gentle wave, revealed one by one as loading goes on
local DASHES = 34
local function routeAt(f) return Vector2.new(30 + f * 470, 84 - math.sin(f * math.pi * 1.6) * 26 - f * 6) end
local dashes = {}
for i = 1, DASHES do
	local a, b = routeAt((i - 1) / DASHES), routeAt((i - 0.45) / DASHES)
	local d = b - a
	local dash = frame(map, UDim2.fromOffset(d.Magnitude, 2.5), UDim2.fromOffset((a.X + b.X) / 2, (a.Y + b.Y) / 2), PENCIL, 1, math.deg(math.atan2(d.Y, d.X)) + rng:NextNumber(-4, 4))
	dash.AnchorPoint = Vector2.new(0.5, 0.5)
	dashes[i] = dash
end
-- a little tank sketched in pencil, a different one every time: real side profiles traced from the game's
-- own tank models (ReplicatedFirst.TankSketches), drawn line by line in pencil, gun pointing the way it drives
local SKETCHES = require(script.Parent:WaitForChild("TankSketches"))
local sk = SKETCHES[math.random(#SKETCHES)]
local tank = frame(map, UDim2.fromOffset(sk.W, sk.H), UDim2.fromOffset(30, 70), Color3.new(1, 1, 1), 1)
tank.AnchorPoint = Vector2.new(0.5, 1)
local tsc = Instance.new("UIScale"); tsc.Scale = 0.8; tsc.Parent = tank
for row in sk.data:gmatch("[^;]+") do
	local y, runs = row:match("(%d+):(.+)")
	for x, len in runs:gmatch("(%d+)%-(%d+)") do
		-- pencil pressure varies a little along every stroke
		frame(tank, UDim2.fromOffset(tonumber(len), 1.25), UDim2.fromOffset(tonumber(x), tonumber(y)), INK, rng:NextNumber(0.05, 0.3))
	end
end
local skName = text(map, sk.name, UDim2.fromOffset(120, 18), UDim2.fromOffset(0, 0), 15, PENCIL, HAND, -2)
skName.TextXAlignment = Enum.TextXAlignment.Center; skName.AnchorPoint = Vector2.new(0.5, 0)

-- typed status line and a pencilled percentage
local status = text(sheet, "Loading the front...", UDim2.fromOffset(400, 18), UDim2.fromOffset(40, 372), 15, INK)
local pct = text(sheet, "0 %", UDim2.fromOffset(90, 30), UDim2.fromOffset(330, 364), 26, PENCIL, HAND, -5)
text(sheet, "signed,", UDim2.fromOffset(100, 20), UDim2.fromOffset(40, 412), 13, PENCIL)
text(sheet, "Lt. Col. Ivanov", UDim2.fromOffset(240, 30), UDim2.fromOffset(40, 426), 24, Color3.fromRGB(30, 40, 90), HAND, -3)

-- field-manual tips scrawled on an index card pinned at the corner
local TIPS = {
	"Click a point on the map (M) or right-click the ground to send your platoon there.",
	"Every crate roll adds a tank - 2x of a tank can fill two platoon slots.",
	"A knocked-out light tank is back from repairs in 20 s. Mediums take 30, heavies 45.",
	"Enemy behind sandbags? Your gunners will try to blow straight through the cover.",
	"Sandbags break in a shell or two. Log walls take more, concrete a lot more.",
	"Each point you capture pays Supplies - and every one after it pays more.",
	"A gun that fires gives itself away: the muzzle flash marks it for a few seconds.",
	"Recon light tanks radio everything they spot to the whole platoon.",
	"Angle your hull: a sloped plate is worth more than a thick flat one.",
	"Every commander fights their own war: your enemies and your rubble are yours alone.",
}
local card = frame(stage, UDim2.fromOffset(250, 150), UDim2.fromOffset(640, 380), Color3.fromRGB(240, 236, 222), 0, 5)
for k = 1, 5 do frame(card, UDim2.new(1, -16, 0, 1), UDim2.fromOffset(8, 40 + k * 20), Color3.fromRGB(150, 170, 200), 0.3) end
frame(card, UDim2.new(1, 0, 0, 2), UDim2.fromOffset(0, 36), Color3.fromRGB(200, 90, 90), 0.3)
local pin = frame(card, UDim2.fromOffset(14, 14), UDim2.new(0.5, -7, 0, 6), RED); round(pin, 7)
text(card, "field notes", UDim2.fromOffset(200, 24), UDim2.fromOffset(12, 10), 20, PENCIL, HAND)
local tip = text(card, "", UDim2.new(1, -24, 0, 104), UDim2.fromOffset(12, 40), 17, Color3.fromRGB(30, 40, 90), HAND)
tip.TextWrapped = true; tip.TextYAlignment = Enum.TextYAlignment.Top; tip.LineHeight = 1.05
local tipIdx = math.random(#TIPS)
tip.Text = TIPS[tipIdx]

gui.Parent = player:WaitForChild("PlayerGui")
RF:RemoveDefaultLoadingScreen()

-- ---------- what we're waiting for ----------
local STEPS = {
	{ "Loading the front...", function()
		return game:IsLoaded() and ContentProvider.RequestQueueSize < 8
	end },
	{ "Opening your service record...", function() return player:GetAttribute("ProfileLoaded") == true end },
	{ "Laying out the battlefield...", function()
		local id = player:GetAttribute("Area")
		local A = workspace:FindFirstChild("Areas")
		local a = id and A and A:FindFirstChild(id)
		return a ~= nil and a:FindFirstChild("Zones") ~= nil and a:FindFirstChild("Buildings") ~= nil
	end },
	{ "Reporting to base camp...", function()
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
	local k = 0
	for i, s in STEPS do
		if s[2]() then k = i else
			-- (ProfileWait: the server says why the service record is taking a while - Profiles' session lock)
			status.Text = (i == 2 and player:GetAttribute("ProfileWait")) or s[1]
			break
		end
	end
	target = k / #STEPS
	if k == 0 then
		local q = ContentProvider.RequestQueueSize
		target = 0.22 * (1 - math.clamp(q / 200, 0, 1))
	end
	if k == #STEPS then status.Text = "All present. Mount up!" end
	local creep = math.min(0.2, (os.clock() - t0) * 0.004)
	local want = math.min(1, target + (k < #STEPS and creep / #STEPS or 0))
	shown += (want - shown) * math.min(1, dt * 4)
	-- pencil the route in up to where we've got, and move the tank along it
	local n = math.floor(shown * DASHES + 0.5)
	for i, d in dashes do d.BackgroundTransparency = i <= n and 0.15 or 1 end
	local p = routeAt(shown)
	local p2 = routeAt(math.min(1, shown + 0.02))
	tank.Position = UDim2.fromOffset(p.X, p.Y + 4 + math.sin(os.clock() * 16) * 0.5)
	skName.Position = UDim2.fromOffset(p.X, p.Y + 10)
	tank.Rotation = math.deg(math.atan2(p2.Y - p.Y, p2.X - p.X))
	pct.Text = math.floor(shown * 100 + 0.5) .. " %"
	if os.clock() - lastTip > 5 then
		lastTip = os.clock()
		tipIdx = tipIdx % #TIPS + 1
		tip.Text = TIPS[tipIdx]
	end
	if k == #STEPS and shown > 0.985 and os.clock() - t0 > 2.5 then done = true end
	if os.clock() - t0 > 45 then done = true end
end)

-- (whatever happens, the loading screen is gone within a minute: it must never sit over the game's UI)
task.delay(60, function() if gui.Parent then gui:Destroy() end end)
repeat task.wait() until done
conn:Disconnect()
for _, d in dashes do d.BackgroundTransparency = 0.15 end
pct.Text = "100 %"
task.wait(0.35)
-- (fade it out - and on a console, or if the fade doesn't run for any reason, just take it away)
local tenFoot = false
pcall(function() tenFoot = game:GetService("GuiService"):IsTenFootInterface() end)
if not tenFoot then
	local ok = pcall(function()
		local fade = TweenService:Create(root, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { GroupTransparency = 1 })
		fade:Play()
		local t = os.clock()
		while fade.PlaybackState == Enum.PlaybackState.Playing and os.clock() - t < 1.5 do task.wait() end
	end)
end
gui:Destroy()
