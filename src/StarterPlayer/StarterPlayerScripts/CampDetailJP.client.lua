--[[
	CampDetailJP - extra kit in the Japanese campaign's base camps (client only, the camp you're standing in).
	No men - everyone is out at the front - but the camp looks lived in:
	  * the field kitchen: a stone-ringed fire (lighting the camp at night), an iron rice pot hung from a
	    tripod over it with steam coming off, straw rice bales (tawara), a water butt, a log bench with mess
	    tins and chopsticks left on it, a kettle and cups on a flat stone
	  * a map board on an easel by the command post (a lantern on it after dark); a field telephone on a crate
	    with its wire reel and the line run back to the command post
	  * in front of every tent: rolled blankets, a pack, a helmet and canteen set down, and the tent's pegs
	  * a game of shogi left half-played on an upturned crate, stacked rifles, bicycles in a rack (the bicycle
	    infantry of Malaya), a washing line strung between two poles
	Every spot is camp-relative (the camp layout is the same on every map) and checked against what's already
	there before anything goes down; nothing here can be touched, walked into or shot.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local Defs = require(SQ:WaitForChild("AreaDefs"))
local DayNight = require(SQ:WaitForChild("DayNight"))

local U = 1.83                       -- studs per metre (the scale the infantry are drawn at)
local M = Enum.Material
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local function A(x, y, z) return CFrame.Angles(math.rad(x or 0), math.rad(y or 0), math.rad(z or 0)) end
local WOOD, DARKWOOD, IRON, STRAW, ROPE = rgb(124, 86, 52), rgb(84, 58, 36), rgb(48, 48, 50), rgb(196, 172, 112), rgb(132, 104, 64)
local KHAKI, BLANKET = rgb(112, 104, 70), rgb(96, 84, 58)

local folder, built, campCF, groundY, groundParams, overlapParams
local lights = {}

local function P(parent, name, size, cf, col, mat, shape)
	local p = Instance.new("Part")
	p.Name = name; p.Size = size; p.CFrame = cf; p.Color = col; p.Material = mat or M.SmoothPlastic
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then p.Shape = shape end
	p.Parent = parent
	return p
end
local function upright(parent, name, dia, h, at, col, mat)
	return P(parent, name, Vector3.new(h, dia, dia), at * CFrame.new(0, h / 2, 0) * A(0, 0, 90), col, mat, Enum.PartType.Cylinder)
end
local function ground(x, z)
	local p = campCF:PointToWorldSpace(Vector3.new(x, 0, z))
	local h = workspace:Raycast(Vector3.new(p.X, groundY + 30, p.Z), Vector3.new(0, -60, 0), groundParams)
	return Vector3.new(p.X, h and h.Position.Y or groundY, p.Z)
end
local function at(x, z, yaw)
	return CFrame.new(ground(x, z)) * campCF.Rotation * A(0, yaw or 0, 0)
end
local function free(x, z, w, d)
	local c = ground(x, z)
	return #workspace:GetPartBoundsInBox(CFrame.new(c + Vector3.new(0, 1.6, 0)) * campCF.Rotation, Vector3.new(w, 3, d), overlapParams) == 0
end
local function spot(x, z, w, d)
	if free(x, z, w, d) then return x, z end
	for r = 2, 14, 2 do
		for k = 0, 11 do
			local a = k * math.pi / 6
			local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
			if math.abs(px) > 36 and math.abs(pz) < 40 and free(px, pz, w, d) then return px, pz end
		end
	end
	return nil
end
local function rifle(parent, cf)
	local L = 1.28 * U
	local m = Instance.new("Model"); m.Name = "Arisaka"; m.Parent = parent
	P(m, "Stock", Vector3.new(L * 0.78, 0.1, 0.07), cf * CFrame.new(-L * 0.11, 0, 0), WOOD, M.Wood)
	P(m, "Butt", Vector3.new(0.34, 0.2, 0.08), cf * CFrame.new(-L * 0.5 + 0.17, -0.06, 0), WOOD, M.Wood)
	P(m, "Barrel", Vector3.new(L * 0.36, 0.045, 0.045), cf * CFrame.new(L * 0.32, 0.03, 0), IRON, M.Metal, Enum.PartType.Cylinder)
	P(m, "Receiver", Vector3.new(0.3, 0.07, 0.06), cf * CFrame.new(-0.05, 0.07, 0), IRON, M.Metal)
	P(m, "Bayonet", Vector3.new(0.72, 0.035, 0.02), cf * CFrame.new(L * 0.5 + 0.32, 0.03, 0.02), rgb(170, 172, 176), M.Metal)
	return m
end
local function messTin(parent, cf)
	P(parent, "MessTin", Vector3.new(0.34, 0.15, 0.22), cf * CFrame.new(0, 0.075, 0), rgb(150, 150, 140), M.Metal)
	P(parent, "Lid", Vector3.new(0.3, 0.03, 0.2), cf * CFrame.new(0.06, 0.165, 0.02) * A(0, 14, 0), rgb(160, 160, 150), M.Metal)
	P(parent, "Chopsticks", Vector3.new(0.36, 0.02, 0.02), cf * CFrame.new(0, 0.19, -0.04) * A(0, 8, 0), rgb(220, 200, 150), M.Wood)
end

-- ---------- the field kitchen ----------
local function kitchen(x, z)
	local K = at(x, z, 90)
	local m = Instance.new("Model"); m.Name = "FieldKitchen"; m.Parent = folder
	for k = 0, 8 do
		local a = k / 9 * math.pi * 2
		local s = 0.3 + (k % 3) * 0.06
		P(m, "Stone", Vector3.new(s, s * 0.7, s * 0.9), K * CFrame.new(math.cos(a) * 0.85, s * 0.3, math.sin(a) * 0.85) * A(0, k * 37, k * 11), rgb(118, 114, 106), M.Slate)
	end
	for k = 0, 3 do
		P(m, "Log", Vector3.new(1.0, 0.16, 0.16), K * CFrame.new(0, 0.12, 0) * A(0, k * 45 + 10, 12 - k * 6), DARKWOOD, M.Wood, Enum.PartType.Cylinder)
	end
	local ember = P(m, "Embers", Vector3.new(0.08, 0.8, 0.8), K * CFrame.new(0, 0.05, 0) * A(0, 0, 90), rgb(255, 110, 40), M.Neon, Enum.PartType.Cylinder)
	local fa = Instance.new("Attachment"); fa.Parent = ember
	fa.WorldCFrame = K * CFrame.new(0, 0.12, 0)
	local fl = Instance.new("ParticleEmitter"); fl.Name = "Flames"
	fl.Texture = "rbxasset://textures/particles/fire_main.dds"; fl.LightEmission = 1; fl.LightInfluence = 0
	fl.Color = ColorSequence.new(rgb(255, 190, 90), rgb(255, 90, 30))
	fl.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 0.05) })
	fl.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	fl.Lifetime = NumberRange.new(0.35, 0.6); fl.Rate = 24; fl.Speed = NumberRange.new(1.2, 2.2); fl.SpreadAngle = Vector2.new(10, 10)
	fl.EmissionDirection = Enum.NormalId.Top; fl.Parent = fa
	local light = Instance.new("PointLight"); light.Color = rgb(255, 150, 70); light.Range = 14; light.Brightness = 0.8; light.Shadows = false; light.Parent = fa
	table.insert(lights, { L = light, Base = 0.6, Night = 2.2, Flicker = true })
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2 + 0.3
		local foot = Vector3.new(math.cos(a) * 1.1, 0, math.sin(a) * 1.1)
		local topP = Vector3.new(0, 2.3, 0)
		P(m, "TripodLeg", Vector3.new(0.09, 0.09, (topP - foot).Magnitude), K * CFrame.lookAt((foot + topP) / 2, topP), DARKWOOD, M.Wood)
	end
	P(m, "Chain", Vector3.new(0.03, 1.15, 0.03), K * CFrame.new(0, 1.7, 0), IRON, M.Metal)
	local pot = upright(m, "Pot", 0.9, 0.55, K * CFrame.new(0, 0.62, 0), rgb(36, 34, 34), M.Metal)
	upright(m, "PotRim", 0.98, 0.07, K * CFrame.new(0, 1.15, 0), rgb(30, 30, 30), M.Metal)
	upright(m, "Rice", 0.84, 0.02, K * CFrame.new(0, 1.12, 0), rgb(238, 234, 220), M.SmoothPlastic)
	local sa = Instance.new("Attachment"); sa.Parent = pot; sa.WorldCFrame = K * CFrame.new(0, 1.2, 0)
	local steam = Instance.new("ParticleEmitter"); steam.Name = "Steam"
	steam.Texture = "rbxasset://textures/particles/smoke_main.dds"; steam.Color = ColorSequence.new(rgb(240, 240, 236))
	steam.Size = NumberSequence.new(0.3, 1.1); steam.Transparency = NumberSequence.new(0.72, 1)
	steam.Lifetime = NumberRange.new(1.4, 2.2); steam.Rate = 5; steam.Speed = NumberRange.new(0.6, 1.1)
	steam.EmissionDirection = Enum.NormalId.Top; steam.SpreadAngle = Vector2.new(12, 12); steam.Parent = sa
	P(m, "Ladle", Vector3.new(0.05, 1.3, 0.05), K * CFrame.new(0.25, 1.4, 0.1) * A(22, 0, -18), DARKWOOD, M.Wood)
	for _, o in { { -0.4, 0.36 }, { 0.4, 0.36 }, { 0, 1.0 } } do
		local cf = K * CFrame.new(2.6 + o[1], o[2], -1.6) * A(0, 90, 0)
		P(m, "Tawara", Vector3.new(1.05, 0.72, 0.72), cf, STRAW, M.Fabric, Enum.PartType.Cylinder)
		for b = -1, 1 do P(m, "Rope", Vector3.new(0.05, 0.76, 0.76), cf * CFrame.new(b * 0.36, 0, 0), ROPE, M.Fabric, Enum.PartType.Cylinder) end
		P(m, "TawaraCap", Vector3.new(0.06, 0.6, 0.6), cf * CFrame.new(-0.54, 0, 0), rgb(176, 150, 92), M.Fabric, Enum.PartType.Cylinder)
	end
	upright(m, "Butt", 0.85, 1.0, K * CFrame.new(-2.4, 0, -1.6), WOOD, M.Wood)
	for _, y in { 0.2, 0.8 } do upright(m, "Hoop", 0.89, 0.05, K * CFrame.new(-2.4, y, -1.6), IRON, M.Metal) end
	upright(m, "Water", 0.8, 0.02, K * CFrame.new(-2.4, 0.97, -1.6), rgb(70, 90, 96), M.Glass)
	P(m, "BenchLog", Vector3.new(3.0, 0.6, 0.6), K * CFrame.new(0, 0.3, 3.0), rgb(108, 82, 56), M.Wood, Enum.PartType.Cylinder)
	messTin(m, K * CFrame.new(-0.7, 0.6, 3.0) * A(0, 20, 0))
	messTin(m, K * CFrame.new(0.8, 0.6, 2.95) * A(0, -35, 0))
	P(m, "FlatStone", Vector3.new(1.0, 0.25, 0.8), K * CFrame.new(-2.2, 0.12, 1.4) * A(0, 18, 0), rgb(124, 120, 112), M.Slate)
	upright(m, "Kettle", 0.36, 0.3, K * CFrame.new(-2.2, 0.25, 1.4), rgb(58, 56, 52), M.Metal)
	P(m, "Spout", Vector3.new(0.2, 0.05, 0.05), K * CFrame.new(-2.0, 0.42, 1.4) * A(0, 0, 30), rgb(58, 56, 52), M.Metal)
	P(m, "Handle", Vector3.new(0.04, 0.22, 0.3), K * CFrame.new(-2.2, 0.62, 1.4), rgb(40, 38, 36), M.Metal)
	for k = 0, 1 do upright(m, "Cup", 0.14, 0.12, K * CFrame.new(-2.5 + k * 0.2, 0.25, 1.7), rgb(220, 214, 200), M.SmoothPlastic) end
end

-- ---------- by the command post ----------
local function mapBoard(x, z)
	local B = at(x, z, -90)
	local m = Instance.new("Model"); m.Name = "MapBoard"; m.Parent = folder
	for _, s in { -0.6, 0.6 } do P(m, "EaselLeg", Vector3.new(0.07, 2.2, 0.07), B * CFrame.new(s, 1.05, 0.1) * A(-8, 0, s * -6), DARKWOOD, M.Wood) end
	P(m, "EaselBack", Vector3.new(0.07, 2.2, 0.07), B * CFrame.new(0, 1.05, 0.55) * A(16, 0, 0), DARKWOOD, M.Wood)
	local board = P(m, "Board", Vector3.new(1.6, 1.15, 0.05), B * CFrame.new(0, 1.65, 0.02) * A(-8, 0, 0), rgb(226, 214, 180), M.SmoothPlastic)
	local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 80
	g.LightInfluence = 1; g.Parent = board
	local function box(px, py, w, h, col, rot)
		local f = Instance.new("Frame"); f.BorderSizePixel = 0; f.BackgroundColor3 = col; f.Position = UDim2.fromScale(px, py); f.Size = UDim2.fromScale(w, h)
		f.Rotation = rot or 0; f.Parent = g
	end
	box(0, 0, 1, 0.24, rgb(140, 170, 196))
	box(0.08, 0.3, 0.86, 0.01, rgb(90, 80, 60)); box(0.5, 0.24, 0.01, 0.7, rgb(90, 80, 60))
	for k = 0, 4 do box(0.12 + k * 0.17, 0.5 + (k % 2) * 0.12, 0.06, 0.06, rgb(200, 40, 40)) end
	box(0.2, 0.75, 0.5, 0.02, rgb(30, 60, 160), -18); box(0.62, 0.66, 0.08, 0.02, rgb(30, 60, 160), 30)
	local lamp = P(m, "Lantern", Vector3.new(0.22, 0.32, 0.22), B * CFrame.new(0.95, 2.05, 0.1), rgb(255, 226, 160), M.Neon)
	local ll = Instance.new("PointLight"); ll.Color = rgb(255, 208, 140); ll.Range = 9; ll.Brightness = 0; ll.Shadows = false; ll.Parent = lamp
	table.insert(lights, { L = ll, Base = 0, Night = 1.6, Part = lamp })
end
local function fieldPhone(x, z)
	local S = at(x, z, -90)
	local m = Instance.new("Model"); m.Name = "FieldPhone"; m.Parent = folder
	P(m, "Seat", Vector3.new(0.8, 0.72, 0.6), S * CFrame.new(0, 0.36, 0), WOOD, M.Wood)
	P(m, "PhoneCrate", Vector3.new(0.9, 0.7, 0.7), S * CFrame.new(0, 0.35, -1.1), WOOD, M.Wood)
	P(m, "Phone", Vector3.new(0.55, 0.36, 0.4), S * CFrame.new(0, 0.88, -1.1), rgb(70, 62, 44), M.Leather)
	P(m, "Handset", Vector3.new(0.34, 0.09, 0.09), S * CFrame.new(-0.05, 1.1, -1.05) * A(0, 10, 0), rgb(30, 28, 26), M.Plastic)
	P(m, "Crank", Vector3.new(0.04, 0.04, 0.22), S * CFrame.new(0.3, 0.9, -1.05), IRON, M.Metal)
	upright(m, "WireReel", 0.5, 0.4, S * CFrame.new(-1.0, 0, -1.0), rgb(60, 56, 46), M.Metal)
	for k = 0, 5 do P(m, "Wire", Vector3.new(0.02, 0.02, 1.2), S * CFrame.new(-1.0 + math.sin(k * 0.9) * 0.15, 0.03, -1.8 - k * 1.15), rgb(24, 24, 22), M.Plastic) end
end

-- ---------- in front of the tents ----------
local function tentKit(tent)
	local cf, size = tent:GetBoundingBox()
	local l = campCF:PointToObjectSpace(cf.Position)
	-- the open end: toward the middle of the camp (the road)
	local side = l.X > 0 and -1 or 1
	local x, z = l.X + side * (math.max(size.X, size.Z) * 0.5 + 0.9), l.Z
	if not free(x, z, 1.6, 2.4) then return end
	local T = at(x, z, side > 0 and -90 or 90)
	local m = Instance.new("Model"); m.Name = "TentKit"; m.Parent = folder
	for j = 0, 1 do
		local r = T * CFrame.new(-0.4 + j * 0.85, 0.2, 0.2 * j) * A(0, 6 - j * 12, 0)
		P(m, "Bedroll", Vector3.new(1.1, 0.4, 0.4), r, j == 0 and BLANKET or rgb(84, 76, 54), M.Fabric, Enum.PartType.Cylinder)
		for b = -1, 1, 2 do P(m, "Strap", Vector3.new(0.04, 0.43, 0.43), r * CFrame.new(b * 0.35, 0, 0), rgb(60, 48, 32), M.Leather, Enum.PartType.Cylinder) end
	end
	P(m, "Pack", Vector3.new(0.5, 0.42, 0.24), T * CFrame.new(0.6, 0.21, -0.6) * A(0, 20, 0), KHAKI, M.Fabric)
	P(m, "PackFlap", Vector3.new(0.5, 0.06, 0.26), T * CFrame.new(0.6, 0.44, -0.6) * A(0, 20, 0), rgb(98, 92, 62), M.Fabric)
	P(m, "Helmet", Vector3.new(0.42, 0.42, 0.42), T * CFrame.new(-0.5, 0.12, -0.7), rgb(96, 92, 58), M.SmoothPlastic, Enum.PartType.Ball)
	P(m, "HelmetRim", Vector3.new(0.04, 0.46, 0.46), T * CFrame.new(-0.5, 0.02, -0.7) * A(0, 0, 90), rgb(86, 82, 52), M.SmoothPlastic, Enum.PartType.Cylinder)
	P(m, "Canteen", Vector3.new(0.16, 0.28, 0.12), T * CFrame.new(-0.05, 0.14, -0.9) * A(0, 0, 80), rgb(196, 170, 96), M.SmoothPlastic)
	local tcf = cf * CFrame.new(0, -size.Y / 2, 0)
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local peg = tcf * CFrame.new(c[1] * (size.X / 2 + 0.5), 0.1, c[2] * (size.Z / 2 + 0.5))
		P(m, "Peg", Vector3.new(0.06, 0.22, 0.06), peg, rgb(150, 120, 80), M.Wood)
		local top = tcf * CFrame.new(c[1] * size.X * 0.42, size.Y * 0.55, c[2] * size.Z * 0.42)
		local a, b = peg.Position + Vector3.new(0, 0.1, 0), top.Position
		P(m, "GuyRope", Vector3.new(0.02, 0.02, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b), rgb(190, 176, 140), M.Fabric)
	end
end

-- ---------- the rest area ----------
local function restArea(x, z)
	local R = at(x, z, 0)
	local m = Instance.new("Model"); m.Name = "RestArea"; m.Parent = folder
	P(m, "Table", Vector3.new(0.9, 0.62, 0.9), R * CFrame.new(0, 0.31, 0), WOOD, M.Wood)
	local board = P(m, "Shogiban", Vector3.new(0.72, 0.06, 0.78), R * CFrame.new(0, 0.65, 0), rgb(222, 190, 120), M.Wood)
	local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Top; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 200; g.LightInfluence = 1; g.Parent = board
	for k = 1, 8 do
		local h = Instance.new("Frame"); h.BorderSizePixel = 0; h.BackgroundColor3 = rgb(60, 40, 20); h.Size = UDim2.new(1, 0, 0, 1); h.Position = UDim2.fromScale(0, k / 9); h.Parent = g
		local v = Instance.new("Frame"); v.BorderSizePixel = 0; v.BackgroundColor3 = rgb(60, 40, 20); v.Size = UDim2.new(0, 1, 1, 0); v.Position = UDim2.fromScale(k / 9, 0); v.Parent = g
	end
	local rng = Random.new(7)
	for k = 1, 16 do
		local px, pz = rng:NextInteger(0, 8), (k <= 8) and rng:NextInteger(0, 3) or rng:NextInteger(5, 8)
		P(m, "Koma", Vector3.new(0.06, 0.03, 0.07), board.CFrame * CFrame.new(-0.36 + (px + 0.5) * 0.08, 0.045, -0.39 + (pz + 0.5) * 0.0867) * A(0, k <= 8 and 0 or 180, 0), rgb(236, 210, 150), M.Wood)
	end
	for _, s in { -1, 1 } do P(m, "Seat", Vector3.new(0.7, 0.72, 0.6), R * CFrame.new(0, 0.36, s * 1.1), WOOD, M.Wood) end
	messTin(m, R * CFrame.new(0.32, 0.62, -0.3))
	local base = R * CFrame.new(2.4, 0, -0.6)
	local apex = base.Position + Vector3.new(0, 2.0, 0)
	for k = 0, 2 do
		local a = k / 3 * math.pi * 2
		local butt = (base * CFrame.new(math.cos(a) * 0.55, 0.05, math.sin(a) * 0.55)).Position
		local dir = (apex - butt).Unit
		local L = 1.28 * U
		local mid = butt + dir * (L * 0.5 - 0.15)
		rifle(m, CFrame.lookAt(mid, mid + dir) * A(0, 90, 0))
	end
	P(m, "RackRail", Vector3.new(3.4, 0.08, 0.08), R * CFrame.new(-0.5, 0.75, 3.4), DARKWOOD, M.Wood)
	for _, s in { -1, 1 } do P(m, "RackPost", Vector3.new(0.1, 0.78, 0.1), R * CFrame.new(-0.5 + s * 1.65, 0.39, 3.4), DARKWOOD, M.Wood) end
	for k = 0, 2 do
		local b = R * CFrame.new(-1.6 + k * 1.1, 0, 3.0) * A(0, 90, 6)
		local wr = 0.36
		for _, wz in { -0.55, 0.55 } do
			local w = b * CFrame.new(0, wr, wz)
			P(m, "Wheel", Vector3.new(0.05, wr * 2, wr * 2), w, rgb(24, 24, 24), M.Rubber, Enum.PartType.Cylinder)
			P(m, "Hub", Vector3.new(0.08, 0.1, 0.1), w, rgb(120, 120, 120), M.Metal, Enum.PartType.Cylinder)
		end
		local fr = rgb(30, 32, 30)
		P(m, "TopTube", Vector3.new(0.04, 0.04, 0.62), b * CFrame.new(0, 0.74, 0.02), fr, M.Metal)
		P(m, "DownTube", Vector3.new(0.04, 0.04, 0.72), b * CFrame.new(0, 0.55, 0.12) * A(32, 0, 0), fr, M.Metal)
		P(m, "SeatTube", Vector3.new(0.04, 0.5, 0.04), b * CFrame.new(0, 0.55, -0.18) * A(-14, 0, 0), fr, M.Metal)
		P(m, "Fork", Vector3.new(0.04, 0.48, 0.04), b * CFrame.new(0, 0.6, 0.45) * A(-12, 0, 0), fr, M.Metal)
		P(m, "Saddle", Vector3.new(0.12, 0.05, 0.22), b * CFrame.new(0, 0.84, -0.22), rgb(60, 40, 26), M.Leather)
		P(m, "Bars", Vector3.new(0.42, 0.04, 0.04), b * CFrame.new(0, 0.86, 0.38), fr, M.Metal)
	end
	local p1, p2 = R * CFrame.new(-3.2, 0, -2.8), R * CFrame.new(1.0, 0, -2.8)
	for _, p in { p1, p2 } do P(m, "LinePole", Vector3.new(0.09, 2.0, 0.09), p * CFrame.new(0, 1.0, 0), DARKWOOD, M.Wood) end
	P(m, "Line", Vector3.new(4.2, 0.02, 0.02), R * CFrame.new(-1.1, 1.92, -2.8), rgb(200, 190, 160), M.Fabric)
	for k, c in { { -2.5, rgb(236, 232, 220), 0.5 }, { -1.6, KHAKI, 0.7 }, { -0.6, rgb(230, 226, 214), 0.45 }, { 0.3, rgb(100, 94, 64), 0.6 } } do
		P(m, "Washing", Vector3.new(c[3], 0.6, 0.02), R * CFrame.new(c[1], 1.6, -2.8) * A(0, 0, (k % 2) * 3 - 1.5), c[2], M.Fabric)
	end
end

-- ---------- build / tear down ----------
local function clear()
	if folder then folder:Destroy() end
	folder = nil; table.clear(lights); built = nil
end
local function build(map)
	clear()
	local area = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(map)
	local camp = area and area:FindFirstChild("Zones") and area.Zones:FindFirstChild("BaseCampArea")
	local cd = area and area:FindFirstChild("BaseCamp") and area.BaseCamp:FindFirstChild("CampDetail")
	if not (camp and cd) then return end
	campCF = camp.CFrame
	groundY = camp.Position.Y - 16
	groundParams = RaycastParams.new(); groundParams.FilterType = Enum.RaycastFilterType.Include
	local gl = { workspace.Terrain }; if area:FindFirstChild("Ground") then table.insert(gl, area.Ground) end
	groundParams.FilterDescendantsInstances = gl
	local solid = { area.BaseCamp }
	for _, n in { "Props", "Buildings", "Dressing", "Barricades" } do local f = area:FindFirstChild(n); if f then table.insert(solid, f) end end
	overlapParams = OverlapParams.new(); overlapParams.FilterType = Enum.RaycastFilterType.Include
	overlapParams.FilterDescendantsInstances = solid
	folder = Instance.new("Folder"); folder.Name = "CampDetailJP"; folder.Parent = workspace
	built = map
	local function try(fn, x, z, w, d)
		local px, pz = spot(x, z, w, d)
		if px then local ok, err = pcall(fn, px, pz); if not ok then warn("[CampDetailJP] " .. tostring(err)) end end
	end
	try(kitchen, 62, 12, 7, 8)
	try(mapBoard, 40, 14, 2.5, 2.5)
	try(fieldPhone, 40, 4, 2.5, 3)
	try(restArea, -58, 30, 8, 8)
	local props = area:FindFirstChild("Props")
	if props then
		for _, t in props:GetChildren() do
			if t:IsA("Model") and t.Name == "Tent" then
				local l = campCF:PointToObjectSpace(t:GetPivot().Position)
				if math.abs(l.X) < 90 and math.abs(l.Z) < 45 then pcall(tentKit, t) end
			end
		end
	end
end
local function wanted()
	local d = Defs.Get(player:GetAttribute("Campaign") or "")
	if not (d and d.Player == "Japan") then return nil end
	return player:GetAttribute("Area")
end
local function refresh()
	local map = wanted()
	if map == built then return end
	if map then task.defer(build, map) else clear() end
end
player:GetAttributeChangedSignal("Area"):Connect(refresh)
player:GetAttributeChangedSignal("Campaign"):Connect(refresh)
task.spawn(function()
	while true do
		local w = wanted()
		if w and not built then
			local a = workspace:FindFirstChild("Areas") and workspace.Areas:FindFirstChild(w)
			if a and a:FindFirstChild("Props") then pcall(build, w) end
		end
		task.wait(3)
	end
end)

-- ---------- the fire and the lantern ----------
local t0 = os.clock()
RunService.Heartbeat:Connect(function()
	if not built or #lights == 0 then return end
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - campCF.Position).Magnitude > 600 then return end
	local t = os.clock() - t0
	local dark = DayNight.Dark()
	for _, l in lights do
		local b = l.Base + (l.Night - l.Base) * dark
		if l.Flicker then b *= 0.85 + 0.25 * math.noise(t * 3.1, 0.5) + 0.1 * math.sin(t * 17) end
		l.L.Brightness = math.max(0, b)
		if l.Part then l.Part.Material = dark > 0.4 and M.Neon or M.SmoothPlastic end
	end
end)
