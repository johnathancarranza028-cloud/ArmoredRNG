--[[
	Restyle — swaps the generic repeated boxes in an area (Brick_N, Paris_N, Izba_N, Farm_N, Mud_N, Hut_N, Ruin_N …)
	for Architect designs that belong on that front, on exactly the same footprint (so the path-finder no-go
	volumes, the tank footprints and the baked map stay valid). Enterable / garrisoned buildings are left alone.
	Stalingrad's replacements come out shelled: upper floors gone, rubble heaped against the walls.
	R.Run(areaId) -> summary. Idempotent: restyled buildings carry the "Architect" attribute and are skipped.
]]
local R = {}
local Arch = require(script.Parent.Architect)
local GY = 4
local GENERIC = { Brick = true, Paris = true, Izba = true, Farm = true, Mud = true, Hut = true, Ruin = true, Factory = true, Block = true }
-- share of each generic type to swap (Stalingrad keeps most of its original ruins; they fit)
local SHARE = { Stalingrad = 0.45, Berlin = 0.5 }
-- one-off landmarks: at most this many per area
local LANDMARK = { Chapel = 2, WoodChurch = 2, Windmill = 3, WaterTower = 3, GrainElevator = 1, Koubba = 4, RomanRuin = 3, RadioShack = 3 }

local function shell(m, base, rng)
	-- knock the top off: everything above a ragged cut goes, the body is cut down to it
	local body = m:FindFirstChild("Body")
	if not body then return end
	local top = body.Position.Y + body.Size.Y / 2
	local bottom = body.Position.Y - body.Size.Y / 2
	local cut = bottom + (top - bottom) * rng:NextNumber(0.45, 0.75)
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") and p ~= body and p.Position.Y > cut then p:Destroy() end
	end
	local h = cut - bottom
	local s = body.Size
	body.Size = Vector3.new(s.X, h, s.Z)
	body.CFrame = body.CFrame - Vector3.new(0, (top - cut) / 2, 0)
	-- jagged remains of the next floor on two corners
	for _, sx in { -1, 1 } do
		if rng:NextNumber() < 0.7 then
			local ph = rng:NextNumber(1.5, 4)
			local w = Instance.new("Part"); w.Name = "Wall"; w.Anchored = true
			w.Size = Vector3.new(math.min(3, s.X * 0.25), ph, 0.8); w.Color = body.Color; w.Material = body.Material
			w.CFrame = body.CFrame * CFrame.new(sx * (s.X / 2 - w.Size.X / 2), h / 2 + ph / 2, -s.Z / 2 + 0.4)
			w.Parent = m
		end
	end
	-- rubble heaped against the front
	local rub = Instance.new("WedgePart"); rub.Name = "Rubble"; rub.Anchored = true
	rub.Size = Vector3.new(s.X * 0.7, 1.8, 3); rub.Color = body.Color:Lerp(Color3.fromRGB(90, 84, 78), 0.5); rub.Material = Enum.Material.Slate
	rub.CFrame = body.CFrame * CFrame.new(rng:NextNumber(-1, 1) * s.X * 0.1, -h / 2 + 0.9, -s.Z / 2 - 1.5)
	rub.Parent = m
	-- scorched roofless interior
	local ash = Instance.new("Part"); ash.Name = "Scorch"; ash.Anchored = true; ash.CanCollide = false; ash.CanQuery = false
	ash.Size = Vector3.new(s.X - 0.6, 0.1, s.Z - 0.6); ash.Color = Color3.fromRGB(34, 30, 28); ash.Material = Enum.Material.Slate
	ash.CFrame = body.CFrame * CFrame.new(0, h / 2 + 0.06, 0)
	ash.Parent = m
end

function R.Run(id)
	local A = workspace.Areas:FindFirstChild(id)
	if not A then return id .. ": no area" end
	local kinds = Arch.KindsFor(id)
	local rng = Random.new(#id * 1543 + 9)
	local share = SHARE[id] or 1
	local swapped, partsBefore, partsAfter = 0, 0, 0
	local byKind = {}
	for _, b in A.Buildings:GetChildren() do
		local pre = b.Name:match("^(%a+)_%d+$")
		if b:IsA("Model") and pre and GENERIC[pre] and not b:GetAttribute("Architect") and not b:GetAttribute("Enterable")
			and not b:GetAttribute("Garrisoned") and not b:FindFirstChild("Garrison") and rng:NextNumber() < share then
			local cf, size = b:GetBoundingBox()
			-- footprint: the body (the bounding box also holds roof overhangs, porches, chimneys)
			local body = b:FindFirstChild("Body")
			local sx, sz, rot = size.X, size.Z, cf.Rotation
			if body then sx, sz, rot = body.Size.X, body.Size.Z, body.CFrame.Rotation end
			local _, ry = rot:ToOrientation()
			local base = CFrame.new(cf.Position.X, GY, cf.Position.Z) * CFrame.Angles(0, ry, 0)
			local kind = Arch.Pick(kinds, sx, sz, rng)
			for _ = 1, 12 do
				if not (LANDMARK[kind] and (byKind[kind] or 0) >= LANDMARK[kind]) then break end
				kind = Arch.Pick(kinds, sx, sz, rng)
			end
			if LANDMARK[kind] and (byKind[kind] or 0) >= LANDMARK[kind] then kind = kinds[1] end
			local m = Arch.Build(kind, base, sx, sz, rng)
			if (id == "Stalingrad" or id == "Berlin") and rng:NextNumber() < 0.85 then shell(m, base, rng) end
			for _, a in { "Passable" } do if b:GetAttribute(a) ~= nil then m:SetAttribute(a, b:GetAttribute(a)) end end
			for _, q in b:GetDescendants() do if q:IsA("BasePart") then partsBefore += 1 end end
			for _, q in m:GetDescendants() do if q:IsA("BasePart") then partsAfter += 1 end end
			m.Name = b.Name
			b:Destroy()
			m.Parent = A.Buildings
			swapped += 1
			byKind[kind] = (byKind[kind] or 0) + 1
		end
	end
	local t = {}
	for k, n in byKind do table.insert(t, k .. "=" .. n) end
	table.sort(t)
	return string.format("%s: %d swapped (parts %d -> %d) %s", id, swapped, partsBefore, partsAfter, table.concat(t, " "))
end
return R
