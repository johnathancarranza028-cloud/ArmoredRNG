--[=[
	WindowFit - fits the HQ window (MenuClient's `win`) to the screen. Play-test v1570 Must #2, 5 Dec 2026.
	MenuClient is at Roblox's script size limit, so this lives here.
	  WindowFit.Fit(win, sizer, ref)         size and place the window (MenuClient's fit(): on every viewport change)
	                                         ref = a full-screen frame in the same ScreenGui (HQ.catcher), to measure against
	  WindowFit.Parts(win, closeBtn, tabBar)  the close button and the tab bar it makes room for
	  WindowFit.Body(win, body, solo)        Settings (no tab bar): its list starts below the close button
	The window sits in the safe area: below Roblox's top bar and clear of a phone's notch (ScreenInsets.CoreUISafeInsets,
	measured with two 1 px probes so nothing covers the screen). It used to be centred on the whole screen, so on a
	phone its top - and its close X - sat inside the top-bar band.
	On touch (and on the phone layout) the close button is at least 48 x 44 pt on screen, whatever the window's UIScale;
	the money in the header and the tab bar move left to make room. With a mouse it stays the old 36 x 32.
]=]
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local Input = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("InputMode"))

local WindowFit = {}
local st = {}

local tl, br
local function probes()
	if tl then return end
	local sg = Instance.new("ScreenGui"); sg.Name = "WinSafeProbe"; sg.ResetOnSpawn = false
	sg.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets; sg.DisplayOrder = -10
	tl = Instance.new("Frame"); tl.Size = UDim2.fromOffset(1, 1); tl.BackgroundTransparency = 1; tl.Parent = sg
	br = Instance.new("Frame"); br.Size = UDim2.fromOffset(1, 1); br.AnchorPoint = Vector2.new(1, 1); br.Position = UDim2.fromScale(1, 1)
	br.BackgroundTransparency = 1; br.Parent = sg
	sg.Parent = player:WaitForChild("PlayerGui")
	-- (the safe area changes when the phone turns or the window resizes: refit)
	local function again() for w in st do task.defer(WindowFit.Fit, w) end end
	tl:GetPropertyChangedSignal("AbsolutePosition"):Connect(again)
	br:GetPropertyChangedSignal("AbsolutePosition"):Connect(again)
end

-- left, top, right, bottom of the safe area in the ScreenGui's own pixels (IgnoreGuiInset: y = 0 is the screen's top)
local function safeRect(ref)
	local vp = workspace.CurrentCamera.ViewportSize
	local l, t, r, b = 0, GuiService:GetGuiInset().Y, vp.X, vp.Y
	probes()
	if ref and ref.AbsoluteSize.X > 0 then
		local o1 = tl.AbsolutePosition - ref.AbsolutePosition
		local o2 = br.AbsolutePosition + br.AbsoluteSize - ref.AbsolutePosition
		l = math.max(l, o1.X); t = math.max(t, o1.Y)
		if o2.X > l + 200 then r = math.min(r, o2.X) end
		if o2.Y > t + 200 then b = math.min(b, o2.Y) end
	end
	return l, t, r, b
end

function WindowFit.Fit(win, sizer, ref)
	local s = st[win]
	if not s then s = {}; st[win] = s end
	if sizer then s.sizer = sizer end
	if ref then s.ref = ref end
	if not s.sizer then return end
	local l, t, r, b = safeRect(s.ref)
	local W, H = r - l, b - t
	local sc
	if H < 500 then
		-- a phone: the window takes the whole (wide, short) safe area at a readable size, laid out wider and shorter
		sc = math.clamp((H - 10) / 520, 0.58, 0.75)
		win.Size = UDim2.fromOffset(math.floor((W - 12) / sc), math.floor((H - 10) / sc))
		win:SetAttribute("Phone", true)
	else
		win.Size = UDim2.fromOffset(820, 556)
		sc = math.min(1, (W - 16) / 820, (H - 12) / 556)
		win:SetAttribute("Phone", false)
	end
	s.sizer.Scale = sc
	win.Position = UDim2.fromOffset(math.floor(l + W / 2), math.floor(t + H / 2))
	-- the close button: a thumb-sized target on touch
	local cb, tb = s.close, s.tabBar
	if cb then
		local touch = Input.Mode() == "Touch" or win:GetAttribute("Phone") == true
		local w, h, top = 36, 32, 10
		if touch then
			w = math.max(36, math.ceil(48 / sc)); h = math.max(32, math.ceil(44 / sc)); top = math.max(4, math.floor(4 / sc))
		end
		cb.Size = UDim2.fromOffset(w, h); cb.Position = UDim2.new(1, -(w + 10), 0, top)
		cb.TextSize = touch and math.floor(20 / sc) or 14
		-- (the money in the header moves left by however much wider the X got)
		local dx = w - 36
		for _, c in win:GetChildren() do
			if c ~= cb and c:IsA("GuiObject") and c.Position.X.Scale == 1 and c.Position.Y.Scale == 0 and c.Position.Y.Offset < 46 then
				local x0 = c:GetAttribute("FitX0")
				if not x0 then x0 = c.Position.X.Offset; c:SetAttribute("FitX0", x0) end
				c.Position = UDim2.new(1, x0 - dx, 0, c.Position.Y.Offset)
			end
		end
		s.closeBottom = top + h
		-- (the tab bar stops short of it when it reaches down into the tab row)
		if tb then
			local room = (top + h > tb.Position.Y.Offset) and (w + 10) or 0
			tb.Size = UDim2.new(1, -24 - room, 0, tb.Size.Y.Offset)
		end
	end
end

function WindowFit.Parts(win, closeBtn, tabBar)
	local s = st[win]
	if not s then s = {}; st[win] = s end
	s.close, s.tabBar = closeBtn, tabBar
	closeBtn.Name = "WinClose"
	closeBtn.ZIndex = 6        -- (above the HUD labels that share the ScreenGui's global ZIndex)
	WindowFit.Fit(win)
end

function WindowFit.Body(win, body, solo)
	local s = st[win]
	local cbot = s and s.closeBottom or 42
	if solo and cbot + 4 > 50 then
		body.Position = UDim2.fromOffset(12, cbot + 4); body.Size = UDim2.new(1, -24, 1, -(cbot + 12))
	end
end

Input.Changed:Connect(function() for w in st do WindowFit.Fit(w) end end)

return WindowFit
