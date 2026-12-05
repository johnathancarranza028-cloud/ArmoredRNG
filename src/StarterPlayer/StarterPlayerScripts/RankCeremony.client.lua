--[[
	RankCeremony - the promotion ceremony when you rebirth: a drum roll, the old rank's insignia comes off, a
	flash, the new insignia is pinned on with a fanfare, then the new rank and what the rebirth gives you.
	Plays when the Rebirths attribute goes up (not on joining). Click / tap / any key skips it. ~7 s.
	The insignia are the WW2 US Army's: chevrons and rockers for the NCOs (the first sergeant's diamond),
	the warrant officer's bar, the lieutenants' gold / silver bars, the captain's pair, the majors' and
	lieutenant colonels' oak leaves, the colonel's eagle, the generals' stars.
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local Ranks = require(SQ:WaitForChild("Ranks"))

local DRUM = "rbxassetid://1846268276"      -- "Side Drum": a military snare roll building to one hard hit (at 3.69 s)
local DRUM_HIT = 3.69
local SCREECH = "rbxassetid://133423182233493"  -- the red-tailed hawk's cry everyone hears as "the bald eagle"
local FANFARE = "rbxassetid://1836077174"   -- "Triumphant And Ceremonial": full brass and timpani from the first beat

local function tw(o, t, props, style, dir)
	local x = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	x:Play(); return x
end
-- the insignia themselves are images (Squads.Ranks.Image: rendered from vector drawings of the real ones)
local function insignia(idx, parent)
	local img, off, size = Ranks.Image(idx)
	local holder = Instance.new("ImageLabel")
	holder.AnchorPoint = Vector2.new(0.5, 0.5); holder.Position = UDim2.fromScale(0.5, 0.5); holder.Size = UDim2.fromOffset(280, 280)
	holder.BackgroundTransparency = 1; holder.Image = img; holder.ImageRectOffset = off; holder.ImageRectSize = size
	holder.ScaleType = Enum.ScaleType.Fit; holder.Parent = parent
	local sc = Instance.new("UIScale"); sc.Parent = holder
	return holder, sc
end

task.spawn(function()
	-- (the sheets as images, the sounds as Sounds: a bare sound id given to PreloadAsync is fetched as an image)
	local pre = {}
	for _, id in { DRUM, FANFARE, SCREECH } do local s = Instance.new("Sound"); s.SoundId = id; table.insert(pre, s) end
	for _, id in Ranks.Sheets do local i = Instance.new("ImageLabel"); i.Image = id; table.insert(pre, i) end
	pcall(function() game:GetService("ContentProvider"):PreloadAsync(pre) end)
end)
local playing = false
local function ceremony(old, new)
	if playing then return end
	playing = true
	local oldR, newR = Ranks.Of(old), Ranks.Of(new)
	local gui = Instance.new("ScreenGui")
	gui.Name = "RankCeremony"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 10000
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local bg = Instance.new("Frame"); bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(8, 9, 8); bg.BackgroundTransparency = 1; bg.BorderSizePixel = 0; bg.Parent = gui
	-- a soft round spotlight on the centre (rings of faint light, brightest in the middle) and an even vignette
	-- darkening all four edges, so the whole screen is framed the same way
	local spot = Instance.new("Frame"); spot.Size = UDim2.fromScale(1, 1); spot.BackgroundTransparency = 1; spot.Parent = gui
	for i = 1, 12 do
		local r = Instance.new("Frame"); r.AnchorPoint = Vector2.new(0.5, 0.5); r.Position = UDim2.fromScale(0.5, 0.42)
		r.SizeConstraint = Enum.SizeConstraint.RelativeYY; r.Size = UDim2.fromScale(0.2 + i * 0.12, 0.2 + i * 0.12)
		r.BackgroundColor3 = Color3.fromRGB(255, 208, 110); r.BackgroundTransparency = 1; r.BorderSizePixel = 0; r.Parent = spot
		local cr = Instance.new("UICorner"); cr.CornerRadius = UDim.new(0.5, 0); cr.Parent = r
		r:SetAttribute("Target", 0.962)
	end
	for _, e in { { UDim2.fromScale(1, 0.32), UDim2.fromScale(0, 0), 90 }, { UDim2.fromScale(1, 0.32), UDim2.fromScale(0, 0.68), -90 },
		{ UDim2.fromScale(0.26, 1), UDim2.fromScale(0, 0), 0 }, { UDim2.fromScale(0.26, 1), UDim2.fromScale(0.74, 0), 180 } } do
		local v = Instance.new("Frame"); v.Size = e[1]; v.Position = e[2]; v.BackgroundColor3 = Color3.new(0, 0, 0)
		v.BackgroundTransparency = 1; v.BorderSizePixel = 0; v.Parent = spot
		local g = Instance.new("UIGradient"); g.Rotation = e[3]
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) }); g.Parent = v
		v:SetAttribute("Target", 0.35)
	end

	-- the rays behind the new insignia
	local rays = Instance.new("Frame"); rays.AnchorPoint = Vector2.new(0.5, 0.5); rays.Position = UDim2.fromScale(0.5, 0.42); rays.Size = UDim2.fromOffset(10, 10)
	rays.BackgroundTransparency = 1; rays.Parent = gui
	for k = 0, 11 do
		local r = Instance.new("Frame"); r.AnchorPoint = Vector2.new(0.5, 0.5); r.Position = UDim2.fromScale(0.5, 0.5)
		r.Size = UDim2.fromOffset(46, 1400); r.Rotation = k * 15; r.BorderSizePixel = 0
		r.BackgroundColor3 = Color3.fromRGB(255, 220, 120); r.BackgroundTransparency = 1; r.Parent = rays
		local g = Instance.new("UIGradient"); g.Rotation = 90
		g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }); g.Parent = r
	end
	local stage = Instance.new("Frame"); stage.AnchorPoint = Vector2.new(0.5, 0.5); stage.Position = UDim2.fromScale(0.5, 0.42)
	stage.Size = UDim2.fromOffset(300, 300); stage.BackgroundTransparency = 1; stage.Parent = gui
	local clip = Instance.new("Frame"); clip.AnchorPoint = Vector2.new(0.5, 0.5); clip.Position = UDim2.fromScale(0.5, 0.42)
	clip.Size = UDim2.fromOffset(280, 280); clip.BackgroundTransparency = 1; clip.ClipsDescendants = true; clip.ZIndex = 12; clip.Parent = gui
	local function text(t, y, h, size, col, font)
		local l = Instance.new("TextLabel"); l.AnchorPoint = Vector2.new(0.5, 0.5); l.Position = UDim2.new(0.5, 0, y, 0)
		l.Size = UDim2.new(0.9, 0, 0, h); l.BackgroundTransparency = 1; l.Text = t; l.TextSize = size; l.Font = font or Enum.Font.GothamBlack
		l.TextColor3 = col or Color3.new(1, 1, 1); l.TextTransparency = 1; l.TextStrokeTransparency = 1; l.TextStrokeColor3 = Color3.new(0, 0, 0); l.Parent = gui
		return l
	end
	local top = text("REBIRTH " .. new, 0.1, 30, 22, Color3.fromRGB(230, 140, 220))
	local oldName = text(oldR.Name:upper(), 0.7, 34, 24, Color3.fromRGB(190, 186, 170), Enum.Font.GothamBold)
	local title = text("PROMOTED", 0.69, 60, 56, Color3.fromRGB(255, 220, 110))
	local rankName = text("", 0.775, 44, 34, Color3.new(1, 1, 1))
	local perk = text("+" .. math.floor(new * Ranks.SUPPLY_BONUS * 100 + 0.5) .. "% Supplies from everything, for good", 0.84, 26, 18, Color3.fromRGB(150, 236, 130), Enum.Font.GothamBold)
	local extra = new == 1 and "Platoon slot 5 can now be bought" or new == 3 and "Platoon slot 6 can now be bought" or new == 5 and "The Korean War opens after Okinawa" or new == 10 and "The Vietnam War opens after Korea" or ""
	-- (and the rank's own reward)
	for _, pk in Ranks.PERKS do if pk.Index == newR.Index then extra = extra ~= "" and (extra .. "  ·  " .. pk.Text) or pk.Text end end
	local perk2 = text(extra, 0.88, 22, 16, Color3.fromRGB(220, 210, 180), Enum.Font.Gotham)
	local skip = text("click to continue", 0.95, 18, 13, Color3.fromRGB(150, 150, 140), Enum.Font.Gotham)

	local snds = {}
	local function snd(id, vol)
		local s = Instance.new("Sound"); s.SoundId = id; s.Volume = vol; s.Parent = gui; s:Play(); table.insert(snds, s); return s
	end
	local done = false
	local function finish()
		if done then return end
		done = true
		for _, d in gui:GetDescendants() do
			if d:IsA("TextLabel") then tw(d, 0.45, { TextTransparency = 1, TextStrokeTransparency = 1 }) end
			if d:IsA("Frame") then tw(d, 0.45, { BackgroundTransparency = 1 }) end
			if d:IsA("ImageLabel") then tw(d, 0.45, { ImageTransparency = 1 }) end
			if d:IsA("UIStroke") then tw(d, 0.45, { Transparency = 1 }) end
		end
		for _, s in snds do tw(s, 0.6, { Volume = 0 }) end
		task.delay(0.7, function() gui:Destroy(); playing = false end)
	end
	local skipConn = UIS.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
			or i.UserInputType == Enum.UserInputType.Keyboard or i.KeyCode == Enum.KeyCode.ButtonA then
			finish()
		end
	end)
	gui.Destroying:Connect(function() skipConn:Disconnect() end)

	-- 1. the drum roll; the old insignia
	tw(bg, 0.4, { BackgroundTransparency = 0.06 })
	for _, r in spot:GetChildren() do tw(r, 0.8, { BackgroundTransparency = r:GetAttribute("Target") }) end
	local drum = snd(DRUM, 1)
	drum.TimePosition = 0.45            -- (straight into the roll)
	task.wait(0.3)
	tw(top, 0.4, { TextTransparency = 0, TextStrokeTransparency = 0.5 })
	local oh, os_ = insignia(oldR.Index, stage)
	os_.Scale = 0.6
	oh.ImageTransparency = 1; tw(oh, 0.4, { ImageTransparency = 0 })
	tw(os_, 0.5, { Scale = 0.85 }, Enum.EasingStyle.Back)
	tw(oldName, 0.4, { TextTransparency = 0, TextStrokeTransparency = 0.6 })
	-- the roll builds while the old insignia is shown; it comes off just before the drum's hit, so the hit
	-- lands with the flash (if the sound is slow to load, a fixed wait)
	local t0 = os.clock()
	task.wait(1)
	while os.clock() - t0 < 3.2 and not (drum.IsLoaded and drum.TimePosition >= DRUM_HIT - 0.42) do task.wait() end
	if done then return end
	-- 2. it comes off
	tw(os_, 0.35, { Scale = 0 }, Enum.EasingStyle.Back, Enum.EasingDirection.In)
	tw(oh, 0.35, { Rotation = -40 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	tw(oldName, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
	task.wait(0.4)
	if done then return end
	oh:Destroy()
	-- 3. the flash and the new insignia pinned on, the fanfare
	local flash = Instance.new("Frame"); flash.Size = UDim2.fromScale(1, 1); flash.BackgroundColor3 = Color3.fromRGB(255, 248, 220); flash.BackgroundTransparency = 0.1
	flash.BorderSizePixel = 0; flash.ZIndex = 20; flash.Parent = gui
	tw(flash, 0.6, { BackgroundTransparency = 1 })
	snd(FANFARE, 0.7)
	-- the colonel's eagle: its cry, faint and far off, rising over the brass a moment after the flash
	if newR.Index == 15 then
		task.delay(0.45, function()
			if done then return end
			local s = Instance.new("Sound"); s.SoundId = SCREECH; s.Volume = 0.16; s.Parent = gui
			local eq = Instance.new("EqualizerSoundEffect"); eq.LowGain = -10; eq.MidGain = -2; eq.HighGain = -4; eq.Parent = s
			local rv = Instance.new("ReverbSoundEffect"); rv.DecayTime = 2.2; rv.WetLevel = -6; rv.DryLevel = -3; rv.Parent = s
			s:Play(); table.insert(snds, s)
		end)
	end
	local nh, ns = insignia(newR.Index, stage)
	ns.Scale = 2.6
	tw(ns, 0.5, { Scale = 1 }, Enum.EasingStyle.Back)
	for _, r in rays:GetChildren() do tw(r, 0.6, { BackgroundTransparency = 0.55 }) end
	-- sparks flying out from it
	for k = 1, 28 do
		local p = Instance.new("Frame"); p.AnchorPoint = Vector2.new(0.5, 0.5); p.Position = UDim2.fromScale(0.5, 0.42)
		local s = math.random(4, 9); p.Size = UDim2.fromOffset(s, s); p.Rotation = 45; p.BorderSizePixel = 0
		p.BackgroundColor3 = (k % 3 == 0) and Color3.new(1, 1, 1) or Color3.fromRGB(255, 214, 100); p.ZIndex = 15; p.Parent = gui
		local a = math.random() * math.pi * 2
		local d = math.random(160, 420)
		tw(p, 0.9 + math.random() * 0.5, { Position = UDim2.new(0.5, math.cos(a) * d, 0.42, math.sin(a) * d), BackgroundTransparency = 1, Rotation = math.random(90, 400) })
	end
	tw(title, 0.35, { TextTransparency = 0, TextStrokeTransparency = 0.4 }, Enum.EasingStyle.Back)
	title.Position = UDim2.new(0.5, 0, 0.66, 0)
	tw(title, 0.45, { Position = UDim2.new(0.5, 0, 0.69, 0) }, Enum.EasingStyle.Back)
	-- the rays turn slowly
	local spin = RunService.RenderStepped:Connect(function(dt) rays.Rotation += dt * 8 end)
	gui.Destroying:Connect(function() spin:Disconnect() end)
	task.wait(0.5)
	if done then return end
	-- a shine across the new insignia
	local shine = Instance.new("Frame"); shine.AnchorPoint = Vector2.new(0.5, 0.5); shine.Size = UDim2.fromOffset(40, 420); shine.Rotation = 25
	shine.Position = UDim2.new(0.5, -260, 0.5, 0); shine.BackgroundColor3 = Color3.new(1, 1, 1); shine.BackgroundTransparency = 0.55; shine.BorderSizePixel = 0
	shine.ZIndex = 12; shine.Parent = clip
	local shg = Instance.new("UIGradient"); shg.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1) }); shg.Parent = shine
	tw(shine, 0.7, { Position = UDim2.new(0.5, 260, 0.5, 0) })
	-- the new rank, letter by letter
	rankName.TextTransparency = 0; rankName.TextStrokeTransparency = 0.4
	local full = newR.Name:upper() .. "  ·  " .. newR.Short
	for i = 1, #full do
		if done then return end
		rankName.Text = full:sub(1, i)
		task.wait(0.03)
	end
	tw(perk, 0.4, { TextTransparency = 0, TextStrokeTransparency = 0.6 })
	if extra ~= "" then tw(perk2, 0.4, { TextTransparency = 0, TextStrokeTransparency = 0.6 }) end
	tw(skip, 0.6, { TextTransparency = 0.3 })
	-- a gentle breathing of the insignia until it's dismissed
	tw(ns, 1.2, { Scale = 1.06 }, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
	task.wait(3.6)
	finish()
end

-- the Rebirths attribute going up = a rebirth just happened (the first value, on joining, is just the record)
local last = player:GetAttribute("Rebirths")
player:GetAttributeChangedSignal("Rebirths"):Connect(function()
	local n = player:GetAttribute("Rebirths")
	if typeof(n) ~= "number" then return end
	if typeof(last) == "number" and n > last then task.spawn(ceremony, last, n) end
	last = n
end)
