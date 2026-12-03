--[[
	DDBuilder - the M4A1 Sherman DD ("Duplex Drive") of the Omaha landing, 6 June 1944, built on M4A1_Small.
	On land the canvas flotation screen is folded down: a steel boat-deck rim welded round the hull at the
	top of the sponsons (square at the stern, a pointed bow), the canvas collapsed onto it in a thick folded
	band, the screen struts folded down along it, and the two propellers swung up at the stern on their
	drive arms. B.Build(model) works on a clone of M4A1_Small (root-relative, front = -Z).
]]
local B = {}
function B.Build(m)
	local R = m.Root.CFrame
	local old = m:FindFirstChild("DDScreen"); if old then old:Destroy() end
	local f = Instance.new("Model"); f.Name = "DDScreen"; f.Parent = m
	local STEEL = Color3.fromRGB(86, 90, 70)
	local CANVAS = Color3.fromRGB(116, 110, 86)
	local CANDK = Color3.fromRGB(86, 82, 64)
	local RUB = Color3.fromRGB(38, 38, 36)
	local BRONZE = Color3.fromRGB(150, 118, 70)
	local rng = Random.new(6644)
	local function P(name, size, cf, col, mat, shape)
		local p = Instance.new("Part"); p.Name = name; p.Size = size; p.CFrame = R * cf; p.Color = col
		p.Material = mat or Enum.Material.SmoothPlastic; if not mat then p.MaterialVariant = "ArmourPaint" end
		p.Anchored = true; p.CanCollide = false; p.TopSurface = Enum.SurfaceType.Smooth; p.BottomSurface = Enum.SurfaceType.Smooth
		if shape then p.Shape = shape end
		p.Parent = f; return p
	end
	local function seg(a, b, w, h, col, mat, name, yoff)
		local mid = (a + b) / 2; local len = (b - a).Magnitude
		return P(name or "Seg", Vector3.new(w, h, len), CFrame.lookAt(mid, b) * CFrame.new(0, yoff or 0, 0), col, mat)
	end
	-- the screen's outline: sides just outside the sponsons, square stern, a boat's bow over the glacis
	local Y = 2.0
	local X, ZB, ZS, ZP = 1.8, -2.45, 3.45, -3.35
	local pts = {
		Vector3.new(0, Y, ZP), Vector3.new(X * 0.55, Y, ZP + 0.35), Vector3.new(X, Y, ZB),
		Vector3.new(X, Y, ZS), Vector3.new(-X, Y, ZS), Vector3.new(-X, Y, ZB), Vector3.new(-X * 0.55, Y, ZP + 0.35),
	}
	-- the bow glacis dips: lift the bow points onto the hull's slope (the deck rim follows the hull there)
	pts[1] = Vector3.new(0, 1.62, ZP); pts[2] = Vector3.new(X * 0.55, 1.68, ZP + 0.35); pts[7] = Vector3.new(-X * 0.55, 1.68, ZP + 0.35)
	pts[3] = Vector3.new(X, 1.92, ZB); pts[6] = Vector3.new(-X, 1.92, ZB)
	for i = 1, #pts do
		local a, b = pts[i], pts[i % #pts + 1]
		local d = (b - a); local out = Vector3.new(-d.Z, 0, d.X).Unit   -- (outward for this winding)
		if out:Dot(Vector3.new(a.X + b.X, 0, a.Z + b.Z)) < 0 then out = -out end
		-- the steel deck rim: a flat ledge and a lip
		seg(a + out * 0.05, b + out * 0.05, 0.2, 0.06, STEEL, nil, "DeckRim", -0.05)
		seg(a + out * 0.15, b + out * 0.15, 0.05, 0.12, STEEL, nil, "RimLip", 0)
		-- the folded canvas: a thick band in irregular folds, each fold a soft roll
		local len = d.Magnitude
		local n = math.max(1, math.floor(len / 0.34))
		for k = 0, n - 1 do
			local t0, t1 = k / n, (k + 1) / n
			local pa, pb = a:Lerp(b, t0), a:Lerp(b, t1)
			local h = 0.3 + rng:NextNumber(-0.03, 0.05)
			local c = CANVAS:Lerp(CANDK, rng:NextNumber(0, 0.5))
			local fold = seg(pa + out * 0.04, pb + out * 0.04, 0.26, h, c, Enum.Material.Fabric, "Canvas", h / 2)
			-- (the canvas sags out over the rim in rolls)
			local mid = (pa + pb) / 2 + out * 0.15 + Vector3.new(0, h * 0.55, 0)
			local roll = P("CanvasRoll", Vector3.new((pb - pa).Magnitude + 0.04, 0.16, 0.16), CFrame.lookAt(mid, mid + (pb - pa).Unit) * CFrame.Angles(0, math.rad(90), 0), c:Lerp(CANDK, 0.2), Enum.Material.Fabric, Enum.PartType.Cylinder)
			if rng:NextNumber() < 0.4 then
				P("FoldLine", Vector3.new(0.02, h * 0.9, 0.27), CFrame.lookAt(pa + out * 0.04 + Vector3.new(0, h / 2, 0), pb + out * 0.04 + Vector3.new(0, h / 2, 0)) * CFrame.new(0, 0, -0.01), CANDK, Enum.Material.Fabric)
			end
		end
		-- the rubber air-pillar tube along the top of the folded canvas
		seg(a + out * 0.02 + Vector3.new(0, 0.36, 0), b + out * 0.02 + Vector3.new(0, 0.36, 0), 0.1, 0.1, CANDK, Enum.Material.Fabric, "AirPillar")
	end
	-- the screen struts, folded down flat along the sides (hinged at the rim, four a side)
	for _, sx in { -1, 1 } do
		for k = 0, 3 do
			local z = ZB + 0.6 + k * 1.45
			local a = Vector3.new(sx * (X + 0.17), 2.1, z)
			local b = Vector3.new(sx * (X + 0.17), 2.32, z + 1.05)
			seg(a, b, 0.05, 0.05, STEEL, nil, "Strut")
			P("StrutHinge", Vector3.new(0.12, 0.08, 0.08), CFrame.new(a), STEEL)
		end
	end
	-- the propellers at the stern, swung up for land on their drive arms
	for _, sx in { -1, 1 } do
		local hub = Vector3.new(sx * 0.72, 1.25, ZS + 0.55)
		seg(Vector3.new(sx * 0.72, 1.1, ZS - 0.05), hub, 0.12, 0.14, STEEL, nil, "DriveArm")
		P("PropHub", Vector3.new(0.18, 0.16, 0.16), CFrame.new(hub) * CFrame.Angles(0, math.rad(90), 0), BRONZE, Enum.Material.Metal, Enum.PartType.Cylinder)
		for b = 0, 2 do
			local ang = math.rad(b * 120 + (sx > 0 and 15 or 45))
			local dir = Vector3.new(math.cos(ang), math.sin(ang), 0)
			P("PropBlade", Vector3.new(0.14, 0.03, 0.32), CFrame.lookAt(hub + dir * 0.2, hub + dir) * CFrame.Angles(0, 0, math.rad(25)), BRONZE, Enum.Material.Metal)
		end
		P("PropGuard", Vector3.new(0.06, 0.06, 0.7), CFrame.new(sx * 0.72, 0.82, ZS + 0.3), STEEL)
	end
	-- the bilge pump outlet and the screen's raising-gear on the rear deck
	P("BilgeOutlet", Vector3.new(0.12, 0.12, 0.2), CFrame.new(-1.1, 1.95, ZS + 0.05), STEEL, Enum.Material.Metal)
	P("RaiseGear", Vector3.new(0.6, 0.12, 0.3), CFrame.new(0, 2.15, ZS - 0.25), STEEL)
	return m
end
return B
