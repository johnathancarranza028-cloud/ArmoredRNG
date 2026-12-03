--[[
	SupplyIcon — the Supplies logo: a stencilled wooden ammo crate with rope handles, drawn from frames so it
	scales cleanly anywhere (HUD, store, factory, price tags). Icon.Make(parent, px, position?) -> Frame.
]]
local I = {}
local WOOD = Color3.fromRGB(150, 108, 54)
local WOOD_DK = Color3.fromRGB(96, 66, 32)
local EDGE = Color3.fromRGB(58, 40, 20)
local STENCIL = Color3.fromRGB(240, 206, 96)
local function f(parent, x, y, w, h, col, z, rot)
	local q = Instance.new("Frame")
	q.BorderSizePixel = 0; q.BackgroundColor3 = col
	q.Position = UDim2.fromScale(x, y); q.Size = UDim2.fromScale(w, h)
	q.AnchorPoint = Vector2.new(0.5, 0.5); q.ZIndex = z or 1; q.Rotation = rot or 0
	q.Parent = parent
	return q
end
function I.Make(parent, px, pos)
	local root = Instance.new("Frame")
	root.Name = "SupplyIcon"; root.BackgroundTransparency = 1; root.Size = UDim2.fromOffset(px, px)
	root.Position = pos or UDim2.new(); root.Parent = parent
	local z = (parent:IsA("GuiObject") and parent.ZIndex or 1) + 1
	-- shadow, lid and box
	local sh = f(root, 0.54, 0.6, 0.92, 0.72, Color3.new(0, 0, 0), z); sh.BackgroundTransparency = 0.6
	local lid = f(root, 0.5, 0.26, 0.96, 0.2, WOOD_DK, z + 1)
	local box = f(root, 0.5, 0.6, 0.9, 0.62, WOOD, z + 1)
	for _, q in { lid, box } do
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0.12, 0); c.Parent = q
		local s = Instance.new("UIStroke"); s.Color = EDGE; s.Thickness = math.max(1, px / 18); s.Parent = q
	end
	-- planks and corner battens
	f(root, 0.5, 0.5, 0.9, 0.035, WOOD_DK, z + 2)
	f(root, 0.5, 0.72, 0.9, 0.035, WOOD_DK, z + 2)
	for _, x in { 0.12, 0.88 } do f(root, x, 0.6, 0.1, 0.62, WOOD_DK, z + 2) end
	-- stencilled star
	local star = Instance.new("TextLabel")
	star.BackgroundTransparency = 1; star.Text = "★"; star.TextColor3 = STENCIL; star.Font = Enum.Font.GothamBlack
	star.TextScaled = true; star.Size = UDim2.fromScale(0.42, 0.42); star.AnchorPoint = Vector2.new(0.5, 0.5)
	star.Position = UDim2.fromScale(0.5, 0.61); star.ZIndex = z + 3; star.Parent = root
	-- rope handles
	for _, x in { 0.02, 0.98 } do
		local h = f(root, x, 0.5, 0.1, 0.18, Color3.fromRGB(200, 180, 130), z + 3)
		local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(1, 0); c.Parent = h
	end
	return root
end
return I
