-- GateBuilder — the big exit gate every area ends with. Closed (and solid) until the area is cleared;
-- AreaServer swings it open. Beyond it is a short apron with the Trigger that moves you to the next area.
--   G.Build(areaFolder, cf, style)  cf: gate centre on the ground, LookVector pointing OUT of the area
local G = {}
local STYLES = {
	City   = { Pillar = Color3.fromRGB(120, 112, 100), PillarMat = Enum.Material.Concrete, Door = Color3.fromRGB(70, 74, 68), DoorMat = Enum.Material.CorrodedMetal },
	Wood   = { Pillar = Color3.fromRGB(96, 76, 56), PillarMat = Enum.Material.WoodPlanks, Door = Color3.fromRGB(110, 86, 60), DoorMat = Enum.Material.WoodPlanks },
	Sand   = { Pillar = Color3.fromRGB(196, 170, 120), PillarMat = Enum.Material.Sandstone, Door = Color3.fromRGB(98, 88, 70), DoorMat = Enum.Material.CorrodedMetal },
	Snow   = { Pillar = Color3.fromRGB(150, 150, 150), PillarMat = Enum.Material.Concrete, Door = Color3.fromRGB(80, 84, 80), DoorMat = Enum.Material.CorrodedMetal },
}
local function part(parent, name, size, cf, color, mat)
	local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.Size = size; p.CFrame = cf
	p.Color = color; p.Material = mat; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
function G.Build(area: Instance, cf: CFrame, style: string?, width: number?)
	local st = STYLES[style or "City"] or STYLES.City
	local W = width or 18
	local old = area:FindFirstChild("ExitGate"); if old then old:Destroy() end
	local m = Instance.new("Model"); m.Name = "ExitGate"; m.Parent = area
	local H = 15
	for _, sx in { -1, 1 } do
		part(m, "Pillar", Vector3.new(3.4, H + 3, 3.4), cf * CFrame.new(sx * (W / 2 + 1.7), (H + 3) / 2, 0), st.Pillar, st.PillarMat)
		part(m, "PillarCap", Vector3.new(4.2, 1, 4.2), cf * CFrame.new(sx * (W / 2 + 1.7), H + 3.5, 0), st.Pillar, st.PillarMat)
		-- wing walls so nobody walks round the gate
		part(m, "Wing", Vector3.new(14, 10, 2), cf * CFrame.new(sx * (W / 2 + 3.4 + 7), 5, 0), st.Pillar, st.PillarMat)
	end
	part(m, "Lintel", Vector3.new(W + 6.8, 2.4, 3.6), cf * CFrame.new(0, H + 1.2, 0), st.Pillar, st.PillarMat)
	local sign = part(m, "Sign", Vector3.new(W * 0.6, 1.6, 0.3), cf * CFrame.new(0, H - 0.6, 1.95), Color3.fromRGB(30, 28, 24), Enum.Material.Wood)
	local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Back; sg.CanvasSize = Vector2.new(600, 80); sg.Parent = sign
	local t = Instance.new("TextLabel"); t.Name = "Text"; t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1
	t.Font = Enum.Font.Fondamento; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(235, 225, 200); t.Text = "SECURE THE AREA"; t.Parent = sg
	-- two leaves, hinged at the pillars
	for _, sx in { -1, 1 } do
		local hinge = cf * CFrame.new(sx * W / 2, 0, 0)
		local leaf = part(m, sx < 0 and "LeafL" or "LeafR", Vector3.new(W / 2, H, 0.8), hinge * CFrame.new(-sx * W / 4, H / 2, 0), st.Door, st.DoorMat)
		leaf:SetAttribute("Hinge", hinge); leaf:SetAttribute("Side", sx)
		for k = 1, 3 do
			local brace = part(m, "Brace", Vector3.new(W / 2 - 0.4, 0.5, 0.3), leaf.CFrame * CFrame.new(0, (k - 2) * H / 3.2, -0.55), st.Pillar, Enum.Material.Metal)
			local w = Instance.new("WeldConstraint"); w.Part0 = leaf; w.Part1 = brace; w.Parent = brace
			brace.Anchored = false; brace.CanCollide = false
		end
	end
	-- apron and trigger beyond
	part(m, "Apron", Vector3.new(W + 6, 1, 16), cf * CFrame.new(0, 3.5, -9), st.Pillar, Enum.Material.Concrete)
	local trig = part(m, "Trigger", Vector3.new(W, 10, 6), cf * CFrame.new(0, 9, -11), Color3.new(1, 1, 1), Enum.Material.ForceField)
	trig.Transparency = 1; trig.CanCollide = false; trig.CanQuery = false; trig.CanTouch = false
	m:SetAttribute("Open", false)
	m.PrimaryPart = m:FindFirstChild("Lintel")
	return m
end
return G
