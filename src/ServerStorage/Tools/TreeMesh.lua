--[[
	TreeMesh — swaps the part-built trees (TreeDetail's, tagged TBase / TH) for real mesh trees from
	ServerStorage.TreeLibrary (Leaf: oaks · Pine: ponderosa / spruce · Palm · Bare: dead shell-blasted tree),
	standing on the same spot at about the same height. The old trunk stays as the invisible "Trunk" every map tree
	has: CanQuery (shells and sight lines hit it, TreeFell finds the tree by it) but NOT CanCollide - trees never
	block anyone; a tank that drives into one knocks it flat (SessionKit.TreeFell, a distance check, no physics).
	T.Run(areaId) -> summary. Idempotent: done trees carry "Meshed".
]]
local T = {}
local STYLE = {
	Bastogne = "Pine", Bulge = "Pine", Moscow = "Pine",
	Normandy = "Leaf", Kursk = "Leaf", Vienna = "Leaf", Paris = "Leaf", DDay = "Leaf", Stalingrad = "Leaf",
	Pacific = "Palm", Tunisia = "Palm", Okinawa = "Palm", NewGuinea = "Palm", JSaipan = "Palm",
	Leningrad = "Bare", Berlin = "Bare",
}
STYLE.JLuzon = "Palm"; STYLE.JKyushu = "Pine"; STYLE.JNagasaki = "Leaf"; STYLE.JHiroshima = "Leaf"; STYLE.JTokyo = "Bare"
STYLE.JIwoJima = "Bare"
STYLE.JLeyte = "Palm"
STYLE.JPeleliu = "Palm"
-- winter fronts: frost on the needles
local FROST = { Bastogne = 0.35, Bulge = 0.35, Moscow = 0.4, Leningrad = 0.3 }
function T.Run(id)
	local A = workspace.Areas:FindFirstChild(id)
	if not A then return id .. ": no area" end
	local style = STYLE[id] or "Leaf"
	local lib = game.ServerStorage.TreeLibrary:FindFirstChild(style)
	local pool = lib and lib:GetChildren() or {}
	if #pool == 0 then return id .. ": no library trees for " .. style end
	local rng = Random.new(#id * 977 + 3)
	local done, before, after = 0, 0, 0
	local list = {}
	for _, m in A:GetDescendants() do
		if m:IsA("Model") and m:GetAttribute("TBase") and m:GetAttribute("TH") and not m:GetAttribute("Meshed") then table.insert(list, m) end
	end
	for k, m in list do
		local base, th = m:GetAttribute("TBase"), m:GetAttribute("TH")
		-- a tree built as a bare, shell-shattered trunk stays bare whatever the front's usual tree is
		local bp = (m.Name == "BareTree" and style ~= "Bare") and game.ServerStorage.TreeLibrary:FindFirstChild("Bare")
			or (m.Name == "LeafTree" and style ~= "Leaf") and game.ServerStorage.TreeLibrary:FindFirstChild("Leaf")
		local usePool = bp and bp:GetChildren() or pool
		local src = usePool[rng:NextInteger(1, #usePool)]
		local t = src:Clone()
		local want = th * rng:NextNumber(1.05, 1.4)
		t:ScaleTo(want / (src:GetAttribute("H") or 20))
		t:PivotTo(CFrame.new(base) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.Angles(rng:NextNumber(-0.04, 0.04), 0, rng:NextNumber(-0.04, 0.04)))
		local frost = FROST[id]
		for _, q in t:GetDescendants() do
			if q:IsA("BasePart") then
				after += 1
				if frost and q:IsA("MeshPart") and not q:FindFirstChildOfClass("SurfaceAppearance") then q.Color = q.Color:Lerp(Color3.fromRGB(225, 232, 238), frost) end
				-- (big trees cast shadows; the rest don't, to keep the frame rate up)
				q.CastShadow = want > 9
			end
		end
		for _, q in m:GetChildren() do
			if q:IsA("BasePart") then
				before += 1
				if q.Name == "Trunk" or q.CanCollide then
					q.Transparency = 1; q.CastShadow = false; q.CanCollide = false; q.CanQuery = true; q.CanTouch = false
				else q:Destroy() end
			end
		end
		t.Name = "Mesh"
		t.Parent = m
		m:SetAttribute("Meshed", true)
		done += 1
		if k % 60 == 0 then task.wait() end
	end
	return string.format("%s: %d trees -> %s mesh trees (parts %d -> %d)", id, done, style, before, after)
end
return T
