--[[
	NightLights — after dark the towns light up a little: street lamps and lanterns glow and throw a warm pool
	of light, and a few windows in every house show lamplight (some of each building, picked the same way every
	night). Only the front you're on, and only the lights near the camera are switched on, so dozens of lamps
	don't cost anything when they're out of sight. Everything goes back to daylight state at dawn.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local DayNight = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("DayNight"))
local Areas = workspace:WaitForChild("Areas")
local SNOW = { Moscow = true, Bastogne = true, Bulge = true }   -- (Leningrad: September 1941 since 10 Dec 2026, no snow)
local LAMP_NAMES = { Lamp = true, Lantern = true }
local WARM = Color3.fromRGB(255, 196, 120)
local WINDOW = Color3.fromRGB(255, 186, 104)
local NEAR = 170

local lit = {}          -- part -> { Color, Material, Light }
local litArea, isNight
local function hash(v: Vector3) return (math.floor(v.X * 7.3) * 31 + math.floor(v.Z * 3.7) * 17 + math.floor(v.Y * 5.1)) % 100 end
local function light(p, range, bright)
	local l = Instance.new("PointLight"); l.Name = "NightLight"; l.Range = range; l.Brightness = bright; l.Color = WARM
	l.Shadows = false; l.Enabled = false; l.Parent = p
	return l
end
local function glow(p, col, range, bright)
	if lit[p] then return end
	lit[p] = { Color = p.Color, Material = p.Material, Transparency = p.Transparency }
	p.Color = col; p.Material = Enum.Material.Neon
	if p.Transparency > 0.4 then p.Transparency = 0.25 end
	if range then lit[p].Light = light(p, range, bright) end
end
local function clear()
	for p, s in lit do
		if p.Parent then p.Color = s.Color; p.Material = s.Material; p.Transparency = s.Transparency end
		if s.Light then s.Light:Destroy() end
	end
	table.clear(lit)
	litArea = nil
end
local function lightUp(area)
	clear()
	local a = Areas:FindFirstChild(area)
	if not a then return end
	litArea = area
	local snow = SNOW[area]
	-- street lamps and lanterns
	for _, d in a:GetDescendants() do
		if d:IsA("BasePart") and LAMP_NAMES[d.Name] and d.Size.Magnitude < 4 then
			glow(d, Color3.fromRGB(255, 226, 170), snow and 20 or 26, snow and 0.8 or 1.3)
		end
	end
	-- lamplight in some of the windows; one light inside every lit house
	local b = a:FindFirstChild("Buildings")
	if b then
		for _, house in b:GetChildren() do
			local first
			for _, p in house:GetDescendants() do
				if p:IsA("BasePart") and (p.Name == "Pane" or p.Name == "Glazing" or p.Name == "ShopWindow") and hash(p.Position) < 18 then
					glow(p, WINDOW)
					if not first then
						first = p
						lit[p].Light = light(p, snow and 12 or 15, snow and 0.5 or 0.8)
					end
				end
			end
		end
	end
end

-- switch on only the lights near the camera
task.spawn(function()
	while true do
		local cam = workspace.CurrentCamera
		local c = cam and cam.CFrame.Position or Vector3.zero
		for p, s in lit do
			if s.Light then s.Light.Enabled = p.Parent ~= nil and (p.Position - c).Magnitude < NEAR end
		end
		task.wait(0.75)
	end
end)

-- follow the clock and the front
task.spawn(function()
	while true do
		local area = player:GetAttribute("Area")
		local def = area and require(game.ReplicatedStorage.Squads.AreaDefs).Get(area)
		local night = area ~= nil and DayNight.Dark(def and def.Tutorial == true) > 0.5
		if night and (not isNight or litArea ~= area) then lightUp(area)
		elseif not night and isNight then clear() end
		isNight = night
		task.wait(2)
	end
end)
