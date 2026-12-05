--[[
	NightVision - Settings > Night vision. When it's on and the battlefield is dark (DayNight), the picture goes to
	an image-intensifier look: brighter exposure, a green phosphor tint, a little extra contrast, a soft dark ring
	round the edge of the view and a faint flicker. It fades in with the dusk and out with the dawn, and is off in
	daylight, inside the factory and during crate openings / cutscenes. (Only on your screen.)
	The setting is the Garage gui's "NightVision" attribute (MenuClient keeps it with your profile).
]]
local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local DayNight = require(SQ:WaitForChild("DayNight"))
local Defs = require(SQ:WaitForChild("AreaDefs"))
local pg = player:WaitForChild("PlayerGui")

local cc = Instance.new("ColorCorrectionEffect"); cc.Name = "NightVisionCC"; cc.Enabled = false; cc.Parent = Lighting
local bloom = Instance.new("BloomEffect"); bloom.Name = "NightVisionBloom"; bloom.Enabled = false
bloom.Intensity = 0.35; bloom.Size = 14; bloom.Threshold = 2.2; bloom.Parent = Lighting

-- the dark ring round the edge of the tube
local gui = Instance.new("ScreenGui"); gui.Name = "NightVision"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false
gui.DisplayOrder = -5; gui.Enabled = false; gui.Parent = pg
local function edge(rot)
	local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = Color3.fromRGB(0, 8, 2)
	f.AnchorPoint = Vector2.new(0.5, 0.5); f.Position = UDim2.fromScale(0.5, 0.5); f.Size = UDim2.fromScale(1.5, 1.5)
	f.BackgroundTransparency = 0; f.Parent = gui
	local g = Instance.new("UIGradient"); g.Rotation = rot
	g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(0.2, 0.75), NumberSequenceKeypoint.new(0.36, 1), NumberSequenceKeypoint.new(1, 1) })
	g.Parent = f
	return f
end
local edges = { edge(0), edge(90), edge(180), edge(270) }

local function wanted()
	local g = pg:FindFirstChild("Garage")
	local on = g and g:GetAttribute("NightVision")
	if on == false then return false end
	if on == nil then return true end         -- (on by default until the settings load)
	return true
end
local function suppressed()
	local g = pg:FindFirstChild("Garage")
	if g and g:GetAttribute("InFactory") then return true end
	if pg:FindFirstChild("CrateCinematic") then return true end
	local cam = workspace.CurrentCamera
	if cam and cam.CameraType == Enum.CameraType.Scriptable and player:GetAttribute("InCutscene") then return true end
	return false
end
local function tutorial()
	local id = player:GetAttribute("Area")
	local def = id and Defs.Get(id)
	return def and def.Tutorial == true
end

-- the intensifier's gain (3 stops of exposure at full strength) is set by AreaLighting from NVBoost, which owns
-- the exposure outright. (It used to be added on here as a running offset: a crate opening or cutscene that
-- saved the exposure with the gain in it put it back after the gain had faded off, and the screen stayed
-- blown out white in daylight until a rejoin.)
local function setGain(_) end

local k = 0           -- how far in the effect is (0..1), eased
local t0 = os.clock()
RunService.RenderStepped:Connect(function(dt)
	local target = 0
	if wanted() and not suppressed() then target = DayNight.Dark(tutorial()) end
	-- (switching it on / off is quick; dusk and dawn carry it slowly anyway)
	k += (target - k) * math.min(1, dt * 4)
	if k < 0.01 then
		if cc.Enabled then
			cc.Enabled = false; bloom.Enabled = false; gui.Enabled = false
			Lighting:SetAttribute("NVBoost", nil)
		end
		setGain(0)
		return
	end
	cc.Enabled = true; bloom.Enabled = true; gui.Enabled = true
	local flick = 1 + math.sin((os.clock() - t0) * 47) * 0.012 + (math.random() - 0.5) * 0.02
	-- (the light the tube gathers: the exposure opened right up, so the ground, buildings and tanks out in the
	--  dark read clearly - not just the lamps and fires)
	cc.Brightness = 0.05 * k * flick
	cc.Contrast = 0.08 * k
	cc.Saturation = -0.85 * k
	cc.TintColor = Color3.new(1, 1, 1):Lerp(Color3.fromRGB(120, 255, 135), k)
	-- (AreaLighting, which owns the scene light, opens up the night ambient by this much)
	local q = math.floor(k * 50 + 0.5) / 50
	if Lighting:GetAttribute("NVBoost") ~= q then Lighting:SetAttribute("NVBoost", q) end
	for _, e in edges do e.BackgroundTransparency = 1 - 0.6 * k end
end)
