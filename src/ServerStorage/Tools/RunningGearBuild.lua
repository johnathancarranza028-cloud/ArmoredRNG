return function(m, spec)
	local piv = m:GetPivot()
	local old = m:FindFirstChild("RunningGear"); if old then old:Destroy() end
	local G = Instance.new("Model"); G.Name = "RunningGear"; G.Parent = m
	local function P(n, size, cf, col, mat, shape)
		local p = Instance.new("Part"); p.Name = n; p.Size = size; p.CFrame = piv * cf; p.Color = col; p.Material = mat or Enum.Material.Metal
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; if shape then p.Shape = shape end
		p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth; p.Parent = G; return p
	end
	local paint, rubber, dark = spec.Paint, Color3.fromRGB(34, 33, 31), Color3.fromRGB(44, 44, 40)
	for _, mp in spec.Hide do mp:SetAttribute("CutHide", true) end
	for _, s in { -1, 1 } do
		local x = s * spec.X
		local function deco(c, r, n, w, col, name, size, round)
			for k = 0, n - 1 do
				local a = k / n * math.pi * 2
				local p = P(name, size or Vector3.new(0.05, 0.08, 0.08), CFrame.new(x + s * w / 2, c.Y + math.sin(a) * r, c.Z + math.cos(a) * r) * CFrame.Angles(-a, 0, 0), col)
				if round then p.Shape = Enum.PartType.Cylinder end
				p:SetAttribute("WheelC", Vector3.new(x, c.Y, c.Z)); p:SetAttribute("WheelR", c.R)
			end
		end
		for _, w in spec.Road do
			local c = { Y = w[2], Z = w[1], R = w[3] }
			local W = spec.WheelW
			P("RoadWheel", Vector3.new(W, w[3] * 2, w[3] * 2), CFrame.new(x, w[2], w[1]), rubber, Enum.Material.Rubber, Enum.PartType.Cylinder)
			P("RoadWheelDisc", Vector3.new(W + 0.04, w[3] * 1.62, w[3] * 1.62), CFrame.new(x, w[2], w[1]), paint, Enum.Material.Metal, Enum.PartType.Cylinder)
			P("RoadWheelHub", Vector3.new(W + 0.1, w[3] * 0.5, w[3] * 0.5), CFrame.new(x, w[2], w[1]), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
			-- the gap between the twin wheels (a dark groove round the middle)
			if spec.Twin then P("RoadWheelGap", Vector3.new(0.08, w[3] * 2 + 0.01, w[3] * 2 + 0.01), CFrame.new(x, w[2], w[1]), Color3.fromRGB(20, 20, 20), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder) end
			deco(c, w[3] * 0.56, spec.Holes or 6, W + 0.05, Color3.fromRGB(24, 24, 22), "WheelHole", Vector3.new(0.04, w[3] * 0.22, w[3] * 0.22), true)
			deco(c, w[3] * 0.18, 6, W + 0.12, dark, "WheelBolt", Vector3.new(0.05, 0.05, 0.05))
		end
		for _, w in spec.Idler do
			local c = { Y = w[2], Z = w[1], R = w[3] }
			P("IdlerWheel", Vector3.new(spec.WheelW * 0.9, w[3] * 2, w[3] * 2), CFrame.new(x, w[2], w[1]), paint, Enum.Material.Metal, Enum.PartType.Cylinder)
			P("IdlerHub", Vector3.new(spec.WheelW + 0.08, w[3] * 0.45, w[3] * 0.45), CFrame.new(x, w[2], w[1]), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
			deco(c, w[3] * 0.6, 5, spec.WheelW * 0.9 + 0.03, Color3.fromRGB(24, 24, 22), "WheelHole", Vector3.new(0.04, w[3] * 0.3, w[3] * 0.3), true)
		end
		for _, w in spec.Sprocket do
			local c = { Y = w[2], Z = w[1], R = w[3] }
			P("SprocketWheel", Vector3.new(spec.WheelW * 0.8, w[3] * 1.8, w[3] * 1.8), CFrame.new(x, w[2], w[1]), paint, Enum.Material.Metal, Enum.PartType.Cylinder)
			P("SprocketHub", Vector3.new(spec.WheelW + 0.1, w[3] * 0.55, w[3] * 0.55), CFrame.new(x, w[2], w[1]), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
			-- teeth round the rim
			for k = 0, 13 do
				local a = k / 14 * math.pi * 2
				local p = P("SprocketTooth", Vector3.new(spec.WheelW * 0.7, 0.12, 0.14), CFrame.new(x, w[2] + math.sin(a) * w[3] * 0.95, w[1] + math.cos(a) * w[3] * 0.95) * CFrame.Angles(-a, 0, 0), dark)
				p:SetAttribute("WheelC", Vector3.new(x, w[2], w[1])); p:SetAttribute("WheelR", w[3])
			end
		end
		for _, w in spec.Return or {} do
			P("ReturnRoller", Vector3.new(spec.WheelW * 0.6, w[3] * 2, w[3] * 2), CFrame.new(x, w[2], w[1]), dark, Enum.Material.Metal, Enum.PartType.Cylinder)
		end
	end
	-- (only the films show the built gear; the crate turntable and garage keep the model's own meshes)
	for _, p in G:GetDescendants() do if p:IsA("BasePart") then p:SetAttribute("CutShow", true); p.Transparency = 1 end end
	return G
end
