--[[
	MapWrecks (session) - SALVAGE: the burnt-out wrecks that dress this battle's map (laid there by the map, not
	knocked out in this fight) can be stripped by the recovery vehicle like a battle wreck (owner 11-12 Dec 2026;
	04 Economy and Progression/Map Wreck Scrapping).
	  pay: armour 10, aircraft 8, soft vehicles 5 (Kit.Pay: in a party each member gets 75%); no daily cap
	  a wreck tagged CoverWreck (level-design cover) is stripped to a burnt-out hulk - gun, tracks, hatches and
	  stowage gone, its collision boxes kept; any other wreck goes, with its driving boxes and the barricade box
	  under it
	  a wreck tagged NoSalvage is never listed: no hull can reach it (owner 13 Dec 2026: Kursk balka pocket T-34)
  they come back on the next arrival: they live in this battle's own copy of the map (Dressing_/Props_/
	  Buildings_<leaderId>, AreaStage), rebuilt every time the area is entered
	  MW.Find(inst) -> rec?   the wreck holding inst - ONLY one in this battle's own copy (the client can send any
	                          Instance)
	  MW.Strip(rec)           the ARV's work is done
	  rec = { Model, Pos (ground under it), Destroyed = true, MapWreck = true, Box?, Cover?, Name, Value }
	SALVAGE tags on the client: CollectionService tag "MapWreck" + attributes ScrapValue / ScrapName / Salvage.
]]
local CS = game:GetService("CollectionService")
local Kit = require(script.Parent.Kit)
local MW = {}
local PAY = { Armour = 10, Air = 8, Soft = 5 }
local SOFT = { "GAZ", "Opel", "Truck", "Lorry", "Car", "Tram", "Kubel", "Jeep", "Blitz", "Bus" }
local NAMES = { ZeroWreck = "A6M Zero", BettyWreck = "G4M Betty", Wreck_T3485 = "T-34-85", Wreck_T34_1943 = "T-34 (1943)" }
-- burnt-out steel: the paint gone to a matte rust-brown (tried in Play: CorrodedMetal read bright orange,
-- Metal shiny and new; Slate in this colour reads as a burnt hull)
local CHAR = Color3.fromRGB(70, 53, 43)
-- what comes off a hulk: the gun, the tracks, hatches and anything stowed on the deck
local STRIP = { "Barrel", "Breach", "Mantlet", "Gun", "Hatch", "Track", "Net", "Drum", "Conex", "Stowage", "Crate",
	"Jerry", "Tool", "Spare", "Antenna", "Light", "MG", "Cupola", "Shovel", "Log", "Tarp" }

local list = {}
local from = nil

local function mine(name)
	local f = Kit.Map(name)
	return f and f.Name == name .. "_" .. Kit.UserId and f or nil
end
local function classOf(m)
	if m.Name == "ZeroWreck" or m.Name == "BettyWreck" then return "Air" end
	local id = m.Name:sub(7)
	local vt = game.ServerStorage:FindFirstChild("VehicleTemplates")
	if vt and vt:FindFirstChild(id) then return "Soft" end
	for _, s in SOFT do if id:find(s) then return "Soft" end end
	return "Armour"
end
local function nameOf(m)
	if NAMES[m.Name] then return NAMES[m.Name] end
	local s = m:GetAttribute("Short")
	if s then return s end
	return (m.Name:sub(7):gsub("_Small$", ""):gsub("_", " "))
end
-- a wreck the ground has swallowed whole (Vienna's SU-76M lies under the terrain): nothing to salvage
-- (one sunk to the fenders still shows: only terrain over its very top counts)
local function buried(m, cf, size)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { workspace.Terrain }
	local h = workspace:Raycast(cf.Position + Vector3.new(0, size.Y / 2 + 20, 0), Vector3.new(0, -20.3, 0), rp)
	return h ~= nil
end

function MW.Scan()
	for _, r in list do
		if r.Model.Parent then CS:RemoveTag(r.Model, "MapWreck") end
	end
	table.clear(list)
	local boxes = {}
	local bar = mine("Barricades")
	if bar then for _, b in bar:GetChildren() do if b:IsA("Model") and b.Name == "Wreck" then table.insert(boxes, b) end end end
	local function add(m)
		if m:GetAttribute("Scrapped") or m:GetAttribute("NoSalvage") then return end -- NoSalvage: a wreck no recovery vehicle can reach (owner 13 Dec)
		local cf, size = m:GetBoundingBox()
		if buried(m, cf, size) then return end
		local cls = classOf(m)
		local r = { Model = m, Pos = cf.Position - Vector3.new(0, size.Y / 2, 0), Destroyed = true, MapWreck = true,
			Cover = m:GetAttribute("CoverWreck") == true, Name = nameOf(m), Value = PAY[cls] }
		for _, b in boxes do
			local p = b:GetPivot().Position
			if Vector3.new(p.X - cf.X, 0, p.Z - cf.Z).Magnitude < 4 then r.Box = b break end
		end
		m:SetAttribute("ScrapValue", r.Value); m:SetAttribute("ScrapName", r.Name); m:SetAttribute("Salvage", true)
		CS:AddTag(m, "MapWreck")
		table.insert(list, r)
	end
	for _, n in { "Dressing", "Props" } do
		local f = mine(n)
		if f then for _, m in f:GetChildren() do if m:IsA("Model") and m.Name:sub(1, 6) == "Wreck_" then add(m) end end end
	end
	local bf = mine("Buildings")
	if bf then for _, m in bf:GetChildren() do if m:IsA("Model") and NAMES[m.Name] then add(m) end end end
	return #list
end

function MW.Find(inst)
	if typeof(inst) ~= "Instance" then return nil end
	for _, r in list do
		if not r.Scrapped and r.Model.Parent and (inst == r.Model or inst:IsDescendantOf(r.Model)) then return r end
	end
	return nil
end
MW.List = list

local function fadeOut(parts, after)
	task.spawn(function()
		for k = 1, 15 do
			task.wait(0.08)
			for _, q in parts do if q.Parent then q.Transparency = math.max(q.Transparency, k / 15) end end
		end
		for _, q in parts do if q.Parent then q:Destroy() end end
		if after then after() end
	end)
end
function MW.Strip(r)
	if r.Stripped then return end
	r.Stripped = true; r.Scrapped = true
	local m = r.Model
	m:SetAttribute("ScrapValue", nil); m:SetAttribute("Scrapped", true); m:SetAttribute("Recovering", nil)
	CS:RemoveTag(m, "MapWreck")
	if r.Cover then
		-- a hulk: the burnt-out shell stays where it is, with the same collision boxes (it's somebody's cover)
		local off = {}
		for _, q in m:GetDescendants() do
			if q:IsA("BasePart") then
				if q.Name == "GunBlocker" then table.insert(off, q)
				elseif q.Transparency < 0.99 then
					local strip = false
					for _, s in STRIP do if q.Name:find(s) or (q.Parent and q.Parent ~= m and q.Parent.Name:find(s)) then strip = true break end end
					if strip then q.CanCollide = false; q.CanQuery = false; table.insert(off, q)
					else
						q.Color = CHAR:Lerp(q.Color, 0.12); q.Material = Enum.Material.Slate; q.Reflectance = 0
					end
				end
			end
		end
		fadeOut(off)
		return
	end
	-- gone: the wreck, its driving boxes and the old barricade box under it
	local parts = {}
	for _, mm in { m, r.Box } do
		for _, q in mm:GetDescendants() do if q:IsA("BasePart") then q.CanCollide = false; q.CanQuery = false; table.insert(parts, q) end end
	end
	fadeOut(parts, function()
		if m.Parent then m:Destroy() end
		if r.Box and r.Box.Parent then r.Box:Destroy() end
	end)
end

-- a new arrival is a new copy of the map: list its wrecks once it's all in (AreaStage copies a folder a frame)
task.spawn(function()
	while Kit.Alive() do
		local d = mine("Dressing")
		if d ~= from then
			from = d
			task.wait(2)
			pcall(MW.Scan)
		end
		task.wait(2)
	end
end)

return MW
