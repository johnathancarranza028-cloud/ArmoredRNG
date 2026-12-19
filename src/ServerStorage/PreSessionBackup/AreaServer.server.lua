--[[
	AreaServer — runs the campaign.
	  • One area is active at a time (workspace.Areas attribute "Active"); every system re-binds to it.
	  • When every zone of the active area is ours, its ExitGate swings open.
	  • Walk through the open gate: the screen fades to a title card, you (and your platoon) arrive at the next
	    area's staging camp (Zones.Entry), and that area becomes active (fresh garrison, the right tanks).
	  • Respawning puts you back at the active area's camp.
	  Testing: _G.GotoArea("Paris") from the server command bar.
]]
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Defs = require(game.ReplicatedStorage.Squads.AreaDefs)
local ZoneMap = require(game.ReplicatedStorage.Squads.ZoneMap)
local Battle = require(game.ServerStorage.Combat.Battle)
local Transition = game.ReplicatedStorage.Squads.AreaTransition
local Areas = workspace.Areas
-- Only the active area stays in the world; the rest wait in ServerStorage.AreaStore. All areas share one
-- row along +X, so leaving them in would render (and stream) every other campaign map in the distance.
local Store = game.ServerStorage:FindFirstChild("AreaStore") or Instance.new("Folder")
Store.Name = "AreaStore"; Store.Parent = game.ServerStorage
local function areaModel(id) return id and (Areas:FindFirstChild(id) or Store:FindFirstChild(id)) end
local function bringIn(id) local a = Store:FindFirstChild(id); if a then a.Parent = Areas end end
local function stashExcept(keep)
	for _, a in Areas:GetChildren() do if not keep[a.Name] then a.Parent = Store end end
end

local function entryCF(id)
	local a = Areas:FindFirstChild(id)
	local e = a and a:FindFirstChild("Zones") and a.Zones:FindFirstChild("Entry")
	if e then return e.CFrame + Vector3.new(0, 3, 0) end
	local asm = a and a.Zones:FindFirstChild("CampAssembly")
	return asm and (asm.CFrame + Vector3.new(0, 4, 0)) or CFrame.new(0, 10, 0)
end
local function placeAtEntry(player, id)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then char:PivotTo(entryCF(id)) end
end

-- ---------- gates ----------
local function gateOf(id) local a = areaModel(id); return a and a:FindFirstChild("ExitGate") end
local function setGate(id, open: boolean, instant: boolean?)
	local g = gateOf(id)
	if not g then return end
	g:SetAttribute("Open", open)
	local def = Defs.Get(id)
	local nextDef = def and def.Next and Defs.Get(def.Next)
	local sign = g:FindFirstChild("Sign")
	if sign then
		local t = sign:FindFirstChildWhichIsA("SurfaceGui", true) and sign:FindFirstChildWhichIsA("SurfaceGui", true):FindFirstChild("Text")
		if t then t.Text = open and (nextDef and ("TO " .. nextDef.Name) or "CAMPAIGN COMPLETE") or "SECURE THE AREA" end
	end
	for _, leaf in g:GetChildren() do
		if leaf.Name == "LeafL" or leaf.Name == "LeafR" then
			local hinge: CFrame = leaf:GetAttribute("Hinge")
			local sx = leaf:GetAttribute("Side")
			local W = leaf.Size.X * 2
			local closed = hinge * CFrame.new(-sx * W / 4, leaf.Size.Y / 2, 0)
			-- swing outward, away from the area (gate LookVector points out)
			local opened = hinge * CFrame.Angles(0, sx * math.rad(100), 0) * CFrame.new(-sx * W / 4, leaf.Size.Y / 2, 0)
			local target = open and opened or closed
			leaf.CanCollide = not open
			if instant then leaf.CFrame = target else TweenService:Create(leaf, TweenInfo.new(3, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut), { CFrame = target }):Play() end
		end
	end
end

-- ---------- weather / light per theatre ----------
local Lighting = game:GetService("Lighting")
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end
local LIGHT = {
	-- clock, brightness, outdoor ambient, atmosphere {density, offset, color, decay, glare, haze}, colour {bright, contrast, sat, tint}
	Winter = { 13.5, 1.4, rgb(140, 145, 155), { 0.42, 0.15, rgb(190, 196, 206), rgb(100, 110, 125), 0, 2.2 }, { 0.02, 0.08, -0.4, rgb(228, 235, 248) } },
	Beach  = { 14.5, 2.6, rgb(150, 148, 136), { 0.26, 0.05, rgb(196, 214, 230), rgb(110, 150, 190), 0.4, 0.8 }, { 0.04, 0.06, 0.12, rgb(255, 249, 236) } },
	Desert = { 15, 2.8, rgb(160, 150, 130), { 0.34, 0.1, rgb(232, 214, 176), rgb(196, 160, 110), 0.5, 2.0 }, { 0.05, 0.08, -0.05, rgb(255, 240, 214) } },
	Summer = { 13, 2.3, rgb(145, 145, 140), { 0.28, 0.08, rgb(200, 214, 226), rgb(120, 140, 160), 0.2, 1.0 }, { 0.03, 0.06, 0.0, rgb(255, 250, 240) } },
	Overcast = { 12, 1.6, rgb(140, 142, 140), { 0.4, 0.12, rgb(176, 184, 186), rgb(110, 120, 120), 0, 2.0 }, { 0.0, 0.08, -0.2, rgb(238, 242, 236) } },
	Smoke  = { 16.5, 1.7, rgb(140, 128, 116), { 0.5, 0.2, rgb(170, 150, 130), rgb(120, 90, 70), 0.1, 2.6 }, { 0.0, 0.12, -0.35, rgb(255, 232, 210) } },
}
local THEME_LIGHT = { Beach = "Beach", City = "Summer", Snow = "Winter", Ruins = "Smoke", Desert = "Desert", Steppe = "Summer", Bocage = "Overcast", SnowTown = "Winter", Forest = "Winter" }
local function applyLight(id)
	local def = Defs.Get(id)
	local key = id == "Leningrad" and "Winter" or (def and THEME_LIGHT[def.Theme]) or "Summer"
	local p = LIGHT[key]
	Lighting.ClockTime = p[1]; Lighting.Brightness = p[2]; Lighting.OutdoorAmbient = p[3]
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then atm.Density, atm.Offset, atm.Color, atm.Decay, atm.Glare, atm.Haze = table.unpack(p[4]) end
	local cc = Lighting:FindFirstChild("Leningrad_Color") or Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if cc then cc.Brightness, cc.Contrast, cc.Saturation, cc.TintColor = table.unpack(p[5]) end
end

-- ---------- moving on ----------
local moving = false
local function goTo(id: string, announce: boolean?)
	local def = Defs.Get(id)
	if not def or not areaModel(id) or not areaModel(id):FindFirstChild("Zones") then warn("[Area] no such area built: " .. tostring(id)) return end
	moving = true
	local from = Areas:GetAttribute("Active")
	if announce then
		Transition:FireAllClients("Out", { Top = "THE CAMPAIGN MOVES ON", Name = def.Name, Sub = def.Sub .. "  ·  " .. def.Year })
		task.wait(2.6)
	end
	bringIn(id)
	for _, p in Players:GetPlayers() do placeAtEntry(p, id) end
	-- every zone except the staging camp starts in enemy hands
	for _, z in Areas[id].Zones:GetChildren() do
		if z:GetAttribute("Id") then
			if z:GetAttribute("Home") then z:SetAttribute("Owner", "Allied") else z:SetAttribute("Owner", "Axis"); z:SetAttribute("Capture", 0) end
		end
	end
	setGate(id, false, true)
	applyLight(id)
	Areas:SetAttribute("Active", id)
	task.wait(1.5)
	-- everything has re-bound to the new area: put the old one away
	if from ~= id then stashExcept({ [id] = true }) end
	if announce then Transition:FireAllClients("In") end
	moving = false
end
_G.GotoArea = function(id) task.spawn(goTo, id, true) end
-- debug / admin hook: ServerStorage.AreaDebug:Fire("Paris")
local dbg = game.ServerStorage:FindFirstChild("AreaDebug") or Instance.new("BindableEvent")
dbg.Name = "AreaDebug"; dbg.Parent = game.ServerStorage
dbg.Event:Connect(function(id) task.spawn(goTo, id, true) end)

-- respawn at the active area's camp
local function onPlayer(p)
	p.CharacterAdded:Connect(function(char)
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.1)
		placeAtEntry(p, ZoneMap.Area)
	end)
	if p.Character then placeAtEntry(p, ZoneMap.Area) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end

-- start of the campaign
local first = Areas:GetAttribute("Start") or Defs.Order[1]
if not (areaModel(first) and areaModel(first):FindFirstChild("Zones")) then first = "Leningrad" end
for _, id in Defs.Order do setGate(id, false, true) end
-- keep the area other systems bound to at startup until the switch is done; store everything else now
stashExcept({ [first] = true, [ZoneMap.Area] = true })
if ZoneMap.Area ~= first then goTo(first, false) else applyLight(first) end

-- ---------- watch the active area ----------
local clearedAnnounced = {}
while true do
	task.wait(0.5)
	local id = ZoneMap.Area
	if not moving and id then
		local g = gateOf(id)
		if ZoneMap.Cleared() and g and not g:GetAttribute("Open") then
			setGate(id, true)
			local nextDef = ZoneMap.Def.Next and Defs.Get(ZoneMap.Def.Next)
			if not clearedAnnounced[id] then
				clearedAnnounced[id] = true
				local where = g.PrimaryPart and g.PrimaryPart.Position or Vector3.zero
				for _, p in Players:GetPlayers() do
					local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
					if hrp then Battle.Text(hrp.Position + Vector3.new(0, 4, 0), nextDef and ("AREA CLEARED — the gate to " .. nextDef.Name .. " is open") or "AREA CLEARED — CAMPAIGN COMPLETE", Color3.fromRGB(150, 240, 130)) end
				end
				areaModel(id):SetAttribute("Cleared", true)
				require(game.ServerStorage.Profiles).AwardAll(250, "Area cleared")
			end
		end
		-- someone walked through the open gate
		if g and g:GetAttribute("Open") and ZoneMap.Def.Next and areaModel(ZoneMap.Def.Next) then
			local trig = g:FindFirstChild("Trigger")
			for _, p in Players:GetPlayers() do
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if trig and hrp then
					local l = trig.CFrame:PointToObjectSpace(hrp.Position)
					if math.abs(l.X) < trig.Size.X / 2 and math.abs(l.Y) < trig.Size.Y / 2 + 4 and math.abs(l.Z) < trig.Size.Z / 2 then
						goTo(ZoneMap.Def.Next, true)
						break
					end
				end
			end
		end
	end
end
