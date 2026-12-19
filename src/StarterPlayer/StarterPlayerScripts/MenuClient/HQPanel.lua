--[=[
	HQPanel — the HQ button and its field-file panel (Option A, label "HQ", owner 5 Dec 2026; [[Menu Rework Proposal]]).
	Built by MenuClient, which keeps the window, the keys and the badge layer. MenuClient is at Roblox's script size
	limit, so the panel lives here.
	  One button on the left edge (72 x 72 PC / console, 56 x 56 phone; C, RB on a pad) opens a dossier: a manila
	  header (typed, stamped, clipped: the loading screen's family) over the HQ-dark body, the ten options in four
	  groups. Slides out in 160 ms, back in 120 ms. Phones get a 2 x 5 grid of 153 x 48 tiles and a dark scrim.
	  local P = HQPanel.new(gui, opts)
		opts.Items   { {id, NAME, key, colour, group, sub}, ... } in panel order
		opts.Icons   the icon sheet; opts.Cells { id = cell }
		opts.Input   InputMode; opts.OnPick(id); opts.Blocked() -> true while the button must hide
	  P.Button, P.Rows[id] (TextButtons named by id: the Tutorial and PartyClient find them by name), P.Marks[id]
	  P:Open(on), P:Toggle(), P:IsOpen(), P:Move(dx, dy), P:Focused() -> id
	  P.CoverWin = the HQ window: while it is open and the button would sit on it (a phone, a small PC window) the
	  button fades away; the window's tabs, X, B / Esc and C do its job then (play-test v1570 Must #3)
	While the panel is out the ScreenGui carries MenuOpen = true (GamepadControls, InputContext, Tutorial) and a
	ContextActionService bind at High + 50 sinks the pad (and the arrow keys), so nothing underneath sees a press.
]=]
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")
local CAS = game:GetService("ContextActionService")
local UIS = game:GetService("UserInputService")
local Players = game:GetService("Players")
local player = Players.LocalPlayer

-- the loading screen's paper and ink, the HQ window's dark and gold
local INK, PENCIL = Color3.fromRGB(38, 34, 30), Color3.fromRGB(104, 96, 84)
local PAPER1, PAPER2 = Color3.fromRGB(226, 212, 176), Color3.fromRGB(214, 198, 158)
local RED = Color3.fromRGB(168, 36, 30)
local PARCH = Color3.fromRGB(235, 232, 220)
local GOLD = Color3.fromRGB(240, 200, 90)
local BODY1, BODY2 = Color3.fromRGB(28, 30, 26), Color3.fromRGB(23, 26, 20)
local ROW, ROW_HOT = Color3.fromRGB(40, 43, 37), Color3.fromRGB(52, 56, 41)
local DIM = Color3.fromRGB(165, 162, 148)
local BRASS = Color3.fromRGB(118, 90, 36)

local OPEN_TI = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local CLOSE_TI = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
local ROW_TI = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local FAST = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in props do o[k] = v end
	o.Parent = parent
	return o
end
local function corner(o, r) return make("UICorner", { CornerRadius = UDim.new(0, r) }, o) end
local function stroke(o, col, th, tr)
	return make("UIStroke", { Color = col, Thickness = th, Transparency = tr or 0, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
end
local function box(parent, size, pos, col, tr, z)
	return make("Frame", { Size = size, Position = pos or UDim2.new(), BackgroundColor3 = col or BODY1, BackgroundTransparency = tr or 0, BorderSizePixel = 0, ZIndex = z or 1 }, parent)
end
local function text(parent, t, size, pos, ts, col, font, z)
	return make("TextLabel", { BackgroundTransparency = 1, Size = size, Position = pos or UDim2.new(), Text = t, TextSize = ts, TextColor3 = col,
		Font = font, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = false, ZIndex = z or 1 }, parent)
end
local function tw(o, ti, goal) local t = TweenService:Create(o, ti, goal); t:Play(); return t end

local HQPanel = {}
HQPanel.__index = HQPanel

function HQPanel.new(gui, opts)
	local self = setmetatable({}, HQPanel)
	self.gui, self.opts = gui, opts
	self.Rows, self.Marks, self.order = {}, {}, {}
	self.open, self.everOpened, self.last = false, false, nil
	local Input = opts.Input

	-- ---------- the catcher: a click or tap outside closes the panel and goes no further (no stray ground order) ----------
	self.catcher = make("TextButton", { Name = "HQCatcher", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false, Visible = false, ZIndex = 40, Selectable = false }, gui)
	self.catcher.Activated:Connect(function() self:Open(false) end)
	self.catcher.MouseButton2Click:Connect(function() self:Open(false) end) -- a right-click outside closes it too (and is swallowed: no ground order)

	-- ---------- the button ----------
	local b = make("TextButton", { Name = "HQButton", Size = UDim2.fromOffset(72, 72), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 16, 0.5, 0),
		BackgroundColor3 = BODY1, Text = "", AutoButtonColor = false, BorderSizePixel = 0, ZIndex = 44, Selectable = false }, gui)
	corner(b, 12)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)), ColorSequenceKeypoint.new(0.55, Color3.fromRGB(225, 225, 225)), ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 170, 170)) }) }, b)
	self.btnStroke = stroke(b, GOLD, 2, 0.4)
	self.btnScale = make("UIScale", { Name = "HQScale" }, b)
	-- three bars that cross into an X when open
	self.bars = {}
	for k = 1, 3 do
		local bar = box(b, UDim2.fromOffset(30, 4), UDim2.new(0.5, 0, 0, 16 + (k - 1) * 8), PARCH, 0, 45)
		bar.AnchorPoint = Vector2.new(0.5, 0.5); corner(bar, 2)
		self.bars[k] = bar
	end
	self.btnLabel = text(b, "HQ", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 44), 17, PARCH, Enum.Font.GothamBlack, 45)
	self.btnLabel.TextXAlignment = Enum.TextXAlignment.Center
	-- the key chip just outside the right edge: C on a keyboard, RB / R1 on a pad, nothing on a phone
	self.chip = text(b, "C", UDim2.fromOffset(20, 20), UDim2.new(1, 6, 0.5, 0), 12, GOLD, Enum.Font.GothamBlack, 45)
	self.chip.AnchorPoint = Vector2.new(0, 0.5); self.chip.TextXAlignment = Enum.TextXAlignment.Center
	self.chip.BackgroundTransparency = 0; self.chip.BackgroundColor3 = Color3.fromRGB(16, 16, 14); self.chip.AutomaticSize = Enum.AutomaticSize.X
	corner(self.chip, 4); stroke(self.chip, GOLD, 1, 0.35)
	make("UIPadding", { PaddingLeft = UDim.new(0, 5), PaddingRight = UDim.new(0, 5) }, self.chip)
	-- "something to look at": free crates, or a rebirth ready (the red number for rewards is MenuClient's badge)
	self.dot = box(b, UDim2.fromOffset(13, 13), UDim2.new(1, -9, 0, -4), GOLD, 0, 46); corner(self.dot, 7); stroke(self.dot, Color3.fromRGB(40, 30, 10), 1.5)
	self.dot.Visible = false
	b.Activated:Connect(function() if opts.OnButton then opts.OnButton() else self:Toggle() end end)
	b.MouseEnter:Connect(function() if not self.open then tw(self.btnStroke, FAST, { Transparency = 0 }) end end)
	b.MouseLeave:Connect(function() if not self.open then tw(self.btnStroke, FAST, { Transparency = 0.4 }) end end)
	self.Button = b

	-- ---------- the panel: a clipping holder, the dossier slides out from behind the button ----------
	self.holder = box(gui, UDim2.fromOffset(316, 600), UDim2.new(0, 100, 0.5, 0), BODY1, 1, 42)
	self.holder.Name = "HQPanelHolder"; self.holder.ClipsDescendants = true; self.holder.Visible = false; self.holder.AnchorPoint = Vector2.new(0, 0.5)
	self.scale = make("UIScale", { Name = "HQScale" }, self.holder)
	local p = box(self.holder, UDim2.fromScale(1, 1), UDim2.fromOffset(-340, 0), BODY1, 1, 42)
	p.Name = "HQPanel"
	self.panel = p
	-- the folder tab sticking up at the top-left
	self.ftab = box(p, UDim2.fromOffset(100, 24), UDim2.fromOffset(14, 0), PAPER2, 0, 43); corner(self.ftab, 6)
	local ft = text(self.ftab, "HQ · FILE 1", UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 1), 12, INK, Enum.Font.SpecialElite, 44)
	ft.TextXAlignment = Enum.TextXAlignment.Center
	-- the body (HQ dark) and the manila header over it
	self.body = box(p, UDim2.new(1, 0, 1, -18), UDim2.fromOffset(0, 18), BODY1, 0.02, 43); corner(self.body, 10)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(205, 210, 196)) }, self.body)
	self.bodyStroke = stroke(self.body, Color3.fromRGB(86, 84, 64), 1.5, 0.2)
	local head = box(p, UDim2.new(1, 0, 0, 58), UDim2.fromOffset(0, 18), PAPER1, 0, 44); corner(head, 10)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(PAPER1, PAPER2) }, head)
	self.head = head
	-- (square off the header's bottom corners and draw the gold hairline under it)
	self.headSq = box(head, UDim2.new(1, 0, 0, 10), UDim2.new(0, 0, 1, -10), PAPER2, 0, 44)
	self.hair = box(head, UDim2.new(1, 0, 0, 2), UDim2.new(0, 0, 1, 0), GOLD, 0.25, 45)
	-- faint paper grain
	for k = 0, 4 do box(head, UDim2.new(1, -24, 0, 1), UDim2.fromOffset(12, 12 + k * 9), INK, 0.95, 45) end
	self.title = text(head, "HEADQUARTERS", UDim2.new(1, -110, 0, 26), UDim2.fromOffset(14, 7), 22, INK, Enum.Font.SpecialElite, 46)
	self.subtitle = text(head, "1st TANK PLATOON · ORDERS & RECORDS", UDim2.new(1, -24, 0, 14), UDim2.fromOffset(15, 35), 11, PENCIL, Enum.Font.SpecialElite, 46)
	-- the RESTRICTED rubber stamp, crooked
	local stamp = text(head, "RESTRICTED", UDim2.fromOffset(84, 20), UDim2.new(1, -94, 0, 10), 12, RED, Enum.Font.SpecialElite, 47)
	stamp.TextXAlignment = Enum.TextXAlignment.Center; stamp.Rotation = -8; stamp.TextTransparency = 0.1
	corner(stamp, 3); stroke(stamp, RED, 2, 0.15)
	self.stamp = stamp
	-- a paper clip over the top edge
	local clip = box(p, UDim2.fromOffset(10, 28), UDim2.new(1, -118, 0, 6), Color3.new(0, 0, 0), 1, 48); corner(clip, 5); stroke(clip, Color3.fromRGB(150, 156, 162), 2)
	local clip2 = box(clip, UDim2.fromOffset(5, 18), UDim2.fromOffset(1, 3), Color3.new(0, 0, 0), 1, 48); corner(clip2, 3); stroke(clip2, Color3.fromRGB(190, 196, 202), 1.5)
	self.clip = clip
	-- the notch tying the panel to the button
	self.notch = box(gui, UDim2.fromOffset(12, 12), UDim2.new(0, 94, 0.5, 0), BODY1, 0, 41)
	self.notch.AnchorPoint = Vector2.new(0.5, 0.5); self.notch.Rotation = 45; self.notch.Visible = false; stroke(self.notch, GOLD, 1.5, 0.3)
	-- footer
	self.footer = text(p, "", UDim2.new(1, -24, 0, 16), UDim2.fromOffset(14, 0), 11, DIM, Enum.Font.Gotham, 44)
	self.footer.TextXAlignment = Enum.TextXAlignment.Center

	-- ---------- groups and rows ----------
	self.groups = {}
	local lastGroup
	for _, it in opts.Items do
		local id, name, key, col, group, sub = it[1], it[2], it[3], it[4], it[5], it[6]
		if group ~= lastGroup then
			local g = text(p, group, UDim2.fromOffset(120, 18), UDim2.new(), 11, GOLD, Enum.Font.GothamBlack, 44)
			local rule = box(g, UDim2.fromOffset(170, 1), UDim2.new(1, 2, 0.5, 0), GOLD, 0.7, 44)
			g.AutomaticSize = Enum.AutomaticSize.X
			table.insert(self.groups, { L = g, Rule = rule, First = id })
			lastGroup = group
		end
		local r = make("TextButton", { Name = id, Size = UDim2.fromOffset(300, 44), BackgroundColor3 = ROW, Text = "", AutoButtonColor = false,
			BorderSizePixel = 0, ZIndex = 44, Selectable = true }, p)
		corner(r, 6)
		local e = { Id = id, R = r, Col = col, Key = key }
		e.Stroke = stroke(r, GOLD, 1.5, 1)
		e.Accent = box(r, UDim2.new(0, 4, 1, -8), UDim2.fromOffset(0, 4), col, 0, 45); corner(e.Accent, 2)
		e.Well = box(r, UDim2.fromOffset(28, 28), UDim2.fromOffset(12, 8), col, 0, 45); corner(e.Well, 6)
		stroke(e.Well, Color3.new(0, 0, 0), 1, 0.6)
		local glyph = box(e.Well, UDim2.fromOffset(20, 20), UDim2.fromScale(0.5, 0.5), Color3.new(0, 0, 0), 1, 46); glyph.AnchorPoint = Vector2.new(0.5, 0.5)
		e.GlyphScale = make("UIScale", { Scale = 1.1 }, glyph)
		local cell = opts.Cells[id]
		if cell then
			make("ImageLabel", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = opts.Icons, ImageRectSize = Vector2.new(256, 256),
				ImageRectOffset = Vector2.new((cell % 4) * 256, math.floor(cell / 4) * 256), ZIndex = 47 }, glyph)
		elseif id == "Campaigns" then
			-- a flag on a pole
			local W = Color3.fromRGB(236, 236, 230)
			box(glyph, UDim2.fromOffset(2, 14), UDim2.fromOffset(5, 3), W, 0, 47)
			box(glyph, UDim2.fromOffset(9, 6), UDim2.fromOffset(7, 3), Color3.fromRGB(220, 70, 60), 0, 47)
			box(glyph, UDim2.fromOffset(12, 2), UDim2.fromOffset(3, 16), W, 0.3, 47)
		elseif id == "Party" then
			-- three commanders shoulder to shoulder, the middle one in front
			local W = Color3.fromRGB(236, 236, 230)
			for _, s in { { -5, 0.35 }, { 5, 0.35 }, { 0, 0 } } do
				local x, t = s[1], s[2]
				local hd = box(glyph, UDim2.fromOffset(6, 6), UDim2.fromOffset(7 + x, x == 0 and 3 or 4), W, t, x == 0 and 48 or 47); corner(hd, 3)
				local bd = box(glyph, UDim2.fromOffset(10, 6), UDim2.fromOffset(5 + x, x == 0 and 10 or 11), W, t, x == 0 and 48 or 47); corner(bd, 3)
			end
		end
		e.Name = text(r, name, UDim2.fromOffset(170, 18), UDim2.fromOffset(50, 5), 15, PARCH, Enum.Font.GothamBold, 45)
		e.Sub = text(r, sub or "", UDim2.fromOffset(170, 13), UDim2.fromOffset(50, 24), 11, DIM, Enum.Font.Gotham, 45)
		-- the key chip (it teaches the shortcut)
		e.Chip = text(r, key or "", UDim2.fromOffset(24, 20), UDim2.new(1, -32, 0.5, 0), 11, GOLD, Enum.Font.GothamBlack, 45)
		e.Chip.AnchorPoint = Vector2.new(0, 0.5); e.Chip.TextXAlignment = Enum.TextXAlignment.Center
		e.Chip.BackgroundTransparency = 0; e.Chip.BackgroundColor3 = Color3.fromRGB(16, 16, 14); corner(e.Chip, 4); stroke(e.Chip, GOLD, 1, 0.5)
		e.Chip.Visible = key ~= nil
		-- the live marker (FREE crates, missions to claim, rebirth READY, party n/3)
		e.Pill = text(r, "", UDim2.fromOffset(0, 18), UDim2.new(1, -40, 0.5, 0), 10, PARCH, Enum.Font.GothamBlack, 46)
		e.Pill.AnchorPoint = Vector2.new(1, 0.5); e.Pill.AutomaticSize = Enum.AutomaticSize.X; e.Pill.TextXAlignment = Enum.TextXAlignment.Center
		e.Pill.BackgroundTransparency = 0; e.Pill.Visible = false; corner(e.Pill, 9)
		e.PillStroke = stroke(e.Pill, PARCH, 1.5, 0)
		make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, e.Pill)
		e.Arrow = text(r, "›", UDim2.fromOffset(12, 30), UDim2.new(1, -50, 0.5, 0), 22, GOLD, Enum.Font.GothamBlack, 45)
		e.Arrow.AnchorPoint = Vector2.new(0, 0.5); e.Arrow.TextTransparency = 1
		-- the gold mark while this option's window is the one open (MenuClient's dockMarks)
		local mark = box(r, UDim2.new(0, 4, 1, -8), UDim2.fromOffset(0, 4), GOLD, 0, 46); corner(mark, 2); mark.Visible = false
		self.Marks[id] = mark
		-- hover (mouse) and focus (pad / arrow keys) light the row
		local function hot(on)
			e.Hot = on
			self:paintRow(e)
		end
		r.MouseEnter:Connect(function() hot(true) end)
		r.MouseLeave:Connect(function() hot(false) end)
		r.SelectionGained:Connect(function() hot(true); self.last = id end)
		r.SelectionLost:Connect(function() hot(false) end)
		r.Activated:Connect(function() self.last = id end)
		-- (PartyClient puts its gold n/3 badge on the PARTY button: it becomes the row's marker)
		if id == "Party" then
			r.ChildAdded:Connect(function(c)
				if c:IsA("TextLabel") and c ~= e.Name and c ~= e.Sub and c ~= e.Chip and c ~= e.Pill and c ~= e.Arrow then
					e.PartyBadge = c
					task.defer(function() self:placeParty(e) end)
					c:GetPropertyChangedSignal("Position"):Connect(function() task.defer(function() self:placeParty(e) end) end)
				end
			end)
		end
		self.Rows[id] = r
		table.insert(self.order, e)
	end

	-- ---------- live markers and the button's dot ----------
	local function refreshMarks()
		local free = player:GetAttribute("FreeCrates") or 0
		local ready = player:GetAttribute("MissionsReady") or 0
		local reb = player:GetAttribute("CanRebirth") == true
		for _, e in self.order do
			if e.Id == "Crates" then self:pill(e, free > 0 and (free .. " FREE") or nil, Color3.fromRGB(28, 62, 98), Color3.fromRGB(120, 190, 255), Color3.fromRGB(170, 220, 255))
			elseif e.Id == "Missions" then self:pill(e, ready > 0 and tostring(ready) or nil, Color3.fromRGB(200, 46, 36), Color3.fromRGB(40, 16, 12), Color3.new(1, 1, 1))
			elseif e.Id == "Rebirth" then self:pill(e, reb and "READY" or nil, Color3.fromRGB(96, 34, 92), Color3.fromRGB(230, 140, 220), Color3.fromRGB(250, 205, 246)); e.Ready = reb; self:paintRow(e)
			end
		end
		self.dot.Visible = (free > 0 or reb) and ready == 0 and not self.open
	end
	self.refreshMarks = refreshMarks
	for _, a in { "FreeCrates", "MissionsReady", "CanRebirth" } do player:GetAttributeChangedSignal(a):Connect(refreshMarks) end

	-- ---------- device and screen ----------
	local function relabel()
		local mode = Input.Mode()
		local pad = mode == "Gamepad"
		-- (hidden while the panel is out: it would poke out under the panel's edge, and the footer says how to close)
		self.chip.Visible = mode ~= "Touch" and not self.phone and not self.open and not self.gone
		self.chip.Text = pad and Input.Pad("RB") or "C"
		for _, e in self.order do
			e.Chip.Visible = e.Key ~= nil and not pad and mode ~= "Touch" and not self.phone
		end
		local P = Input.Pad
		self.footer.Text = pad and (P("A") .. " open  ·  " .. P("B") .. " or " .. P("RB") .. " close")
			or (mode == "Touch" and "Tap to open · tap outside to close" or "Click to open  ·  Esc or C to close")
	end
	self.relabel = relabel
	Input.Changed:Connect(function() relabel(); self:layout() end)
	player:GetAttributeChangedSignal("SmallScreen"):Connect(function() self:layout() end)
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function() self:layout() end)
	-- the device safe area (a notch on the left of a phone in landscape): measured from a probe ScreenGui
	self.probeGui = make("ScreenGui", { Name = "HQSafeProbe", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets, Enabled = true }, gui.Parent)
	self.probe = box(self.probeGui, UDim2.fromOffset(1, 1), UDim2.new(), BODY1, 1, 1)

	-- ---------- hide rules (driving, factory, map, crate scene, films), stepping aside for the window, and the first-session pulse ----------
	-- (hidden: blocked, the panel can't open. gone: hidden, or tucked away from the open window - the panel can still
	--  open from C / RB, which shut the window first)
	self.hidden, self.gone = false, false
	task.spawn(function()
		while gui.Parent do
			local block = opts.Blocked and opts.Blocked() or false
			if block ~= self.hidden then
				self.hidden = block
				if block then self:Open(false) end
			end
			local gone = block or (not self.open and self:covers())
			if gone ~= self.gone then
				self.gone = gone
				b.Visible = true
				local goal = gone and 1 or 0
				tw(b, FAST, { BackgroundTransparency = goal })
				tw(self.btnStroke, FAST, { Transparency = gone and 1 or (self.open and 0 or 0.4) })
				tw(self.btnLabel, FAST, { TextTransparency = goal })
				for k, bar in self.bars do tw(bar, FAST, { BackgroundTransparency = (gone or (k == 2 and self.open)) and 1 or 0 }) end
				task.delay(0.12, function() if self.gone then b.Visible = false end end)
				relabel()
			end
			-- (a slow gold pulse on the edge until the panel has been opened once, as the STORE button does)
			if not self.everOpened and not self.open and not self.gone then
				self.btnStroke.Transparency = 0.1 + 0.6 * (0.5 + 0.5 * math.sin(os.clock() * 3))
			end
			for _, e in self.order do
				if e.Ready and self.open then e.Stroke.Transparency = 0.35 + 0.35 * math.sin(os.clock() * 4) end
			end
			task.wait(0.05)
		end
	end)

	relabel(); refreshMarks(); self:layout()
	return self
end

function HQPanel:pill(e, t, bg, st, fg)
	e.Pill.Visible = t ~= nil
	if t then
		e.Pill.Text = t; e.Pill.BackgroundColor3 = bg; e.PillStroke.Color = st; e.Pill.TextColor3 = fg
		-- (the mission count is a round red badge, the others are pills)
		local round = e.Id == "Missions"
		e.Pill:FindFirstChildOfClass("UIPadding").PaddingLeft = UDim.new(0, round and 6 or 8)
		e.Pill:FindFirstChildOfClass("UIPadding").PaddingRight = UDim.new(0, round and 6 or 8)
	end
	self:placePill(e)
end

function HQPanel:placePill(e)
	if self.phone then
		-- (a tile: top-right corner, inside)
		e.Pill.AnchorPoint = Vector2.new(1, 0); e.Pill.Position = UDim2.new(1, -5, 0, 4); e.Pill.Size = UDim2.fromOffset(0, 15); e.Pill.TextSize = 9
	else
		local x = (e.Chip.Visible and -40 or -10)
		e.Pill.AnchorPoint = Vector2.new(1, 0.5); e.Pill.Position = UDim2.new(1, x, 0.5, 0); e.Pill.Size = UDim2.fromOffset(0, 18); e.Pill.TextSize = 10
	end
end

function HQPanel:placeParty(e)
	local c = e.PartyBadge
	if not (c and c.Parent == e.R) then return end
	local want
	if self.phone then want = UDim2.new(1, -26, 0, 4) else want = UDim2.new(1, e.Chip.Visible and -66 or -36, 0.5, -8) end
	if c.Position ~= want then c.Position = want end
	if c.Size ~= UDim2.fromOffset(26, 16) then c.Size = UDim2.fromOffset(26, 16); c.TextSize = 10 end
	c.ZIndex = 47
end

function HQPanel:paintRow(e)
	local hot = e.Hot
	local base = e.Ready and Color3.fromRGB(62, 34, 60) or ROW
	tw(e.R, FAST, { BackgroundColor3 = hot and (e.Ready and Color3.fromRGB(80, 44, 78) or ROW_HOT) or base })
	e.Accent.BackgroundColor3 = hot and GOLD or e.Col
	if e.Ready then
		e.Stroke.Color = Color3.fromRGB(230, 140, 220)
		if not self.open then e.Stroke.Transparency = 0.3 end
	else
		e.Stroke.Color = GOLD
		tw(e.Stroke, FAST, { Transparency = hot and 0 or 1 })
	end
	tw(e.Arrow, FAST, { TextTransparency = (hot and not self.phone and not e.Pill.Visible) and 0 or 1 })
end

-- lay the button and the panel out for this screen: PC (full or compact rows) or a phone (a 2 x 5 grid)
function HQPanel:layout()
	local cam = workspace.CurrentCamera
	local vp = cam.ViewportSize
	local inset = GuiService:GetGuiInset().Y
	local H = vp.Y - inset
	local phone = player:GetAttribute("SmallScreen") == true
	self.phone = phone
	local compact = not phone and H < 700
	local b = self.Button
	local safeL = 0
	pcall(function() safeL = math.max(0, self.probe.AbsolutePosition.X - self.catcher.AbsolutePosition.X) end)
	local head, ftab = self.head, self.ftab
	local W, PH
	if phone then
		-- the button: 56 pt, inside the safe area, at 45% of the usable height (below the tutorial box, above the stick)
		self.btnScale.Scale = 56 / 72
		local bx = safeL + 8
		local by = inset + H * 0.45
		b.Position = UDim2.fromOffset(bx, by)
		-- the grid
		local TW, TH, GAP, PAD, HEAD = 153, 48, 6, 8, 30
		W = PAD * 2 + TW * 2 + GAP
		PH = HEAD + PAD + 5 * TH + 4 * GAP + PAD
		ftab.Visible = false; self.subtitle.Visible = false; self.clip.Visible = false; self.footer.Visible = false
		self.body.Position = UDim2.new(); self.body.Size = UDim2.fromScale(1, 1)
		head.Position = UDim2.new(); head.Size = UDim2.new(1, 0, 0, HEAD)
		self.title.Position = UDim2.fromOffset(12, 3); self.title.TextSize = 17
		self.stamp.Position = UDim2.new(1, -92, 0, 5); self.stamp.TextSize = 11
		for _, g in self.groups do g.L.Visible = false end
		for k, e in self.order do
			local col, rowi = (k - 1) % 2, math.floor((k - 1) / 2)
			e.R.Size = UDim2.fromOffset(TW, TH)
			e.R.Position = UDim2.fromOffset(PAD + col * (TW + GAP), HEAD + PAD + rowi * (TH + GAP))
			e.Accent.Visible = false
			e.Well.Size = UDim2.fromOffset(32, 32); e.Well.Position = UDim2.fromOffset(8, 8); e.GlyphScale.Scale = 1.25
			e.Name.Position = UDim2.fromOffset(48, 0); e.Name.Size = UDim2.fromOffset(TW - 52, TH); e.Name.TextSize = 13
			e.Sub.Visible = false; e.Chip.Visible = false
			e.BaseX = 48
		end
		self.holder.Size = UDim2.fromOffset(W, PH)
		self.scale.Scale = 1
		local top = math.max(inset + 4, math.min(inset + H / 2 - PH / 2, vp.Y - PH - 6))
		local hx = bx + 56 + 10
		self.holder.Position = UDim2.fromOffset(hx, top + PH / 2)
		self.notch.Visible = false
		self.catcher.BackgroundTransparency = self.open and 0.65 or 1
	else
		self.btnScale.Scale = 1
		b.Position = UDim2.new(0, 16, 0.5, 0)
		local rowH, gap = compact and 34 or 44, 4
		local TAB, HEAD = 18, 58
		W = 316
		ftab.Visible = true; self.subtitle.Visible = true; self.clip.Visible = true; self.footer.Visible = true
		self.body.Position = UDim2.fromOffset(0, TAB); self.body.Size = UDim2.new(1, 0, 1, -TAB)
		head.Position = UDim2.fromOffset(0, TAB); head.Size = UDim2.new(1, 0, 0, HEAD)
		self.title.Position = UDim2.fromOffset(14, 7); self.title.TextSize = 22
		self.stamp.Position = UDim2.new(1, -94, 0, 10); self.stamp.TextSize = 12
		local y = TAB + HEAD + 8
		local gi = 1
		for _, e in self.order do
			local g = self.groups[gi]
			if g and g.First == e.Id then
				g.L.Visible = true; g.L.Position = UDim2.fromOffset(14, y); y += 22; gi += 1
			end
			e.R.Size = UDim2.fromOffset(300, rowH)
			e.R.Position = UDim2.fromOffset(8, y)
			y += rowH + gap
			e.Accent.Visible = true
			local ws = compact and 24 or 28
			e.Well.Size = UDim2.fromOffset(ws, ws); e.Well.Position = UDim2.fromOffset(12, (rowH - ws) / 2); e.GlyphScale.Scale = compact and 0.95 or 1.1
			e.Name.TextSize = compact and 14 or 15
			if compact then
				e.Name.Position = UDim2.fromOffset(46, 0); e.Name.Size = UDim2.fromOffset(170, rowH)
			else
				e.Name.Position = UDim2.fromOffset(50, 5); e.Name.Size = UDim2.fromOffset(170, 18)
			end
			e.BaseX = e.Name.Position.X.Offset
			e.Sub.Visible = not compact; e.Sub.Position = UDim2.fromOffset(50, 24)
		end
		y += 4
		self.footer.Position = UDim2.fromOffset(12, y); y += 24
		PH = y
		self.holder.Size = UDim2.fromOffset(W, PH)
		-- (scaled to the room below Roblox's top bar, never under 0.8: below that the rows go compact instead)
		local s = compact and math.clamp((H - 30) / PH, 0.6, 1) or math.clamp((H - 40) / PH, 0.8, 1)
		self.scale.Scale = s
		local ph = PH * s
		local top = vp.Y / 2 - ph / 2
		-- (during the tutorial the panel sits under the step box, never behind it)
		local minTop = inset + 8
		if self.opts.TutorialBottom then minTop = math.max(minTop, (self.opts.TutorialBottom() or 0) + 10) end
		top = math.max(minTop, math.min(top, vp.Y - ph - 8))
		self.holder.Position = UDim2.fromOffset(16 + 72 + 12, top + ph / 2)
		self.notch.Position = UDim2.new(0, 16 + 72 + 6, 0.5, 0)
		self.catcher.BackgroundTransparency = 1
	end
	self.panelW = W
	self.panelH = PH
	if not self.open then self.panel.Position = UDim2.fromOffset(-W - 24, 0) end
	self.relabel()
	for _, e in self.order do self:placePill(e); if e.Id == "Party" then self:placeParty(e) end end
	self:wire()
end

-- pad / stick navigation: up / down walks the rows (wrapping), left / right the phone grid's columns
function HQPanel:wire()
	local n = #self.order
	for k, e in self.order do
		local step = self.phone and 2 or 1
		e.R.NextSelectionDown = self.order[(k - 1 + step) % n + 1].R
		e.R.NextSelectionUp = self.order[(k - 1 - step) % n + 1].R
		if self.phone then
			e.R.NextSelectionRight = self.order[(k % 2 == 1) and k + 1 or k].R
			e.R.NextSelectionLeft = self.order[(k % 2 == 0) and k - 1 or k].R
		else
			e.R.NextSelectionRight = e.R; e.R.NextSelectionLeft = e.R
		end
	end
end

-- would the button (and its key chip) sit on the open HQ window?
function HQPanel:covers()
	local w = self.CoverWin
	if not (w and w.Visible) then return false end
	local b = self.Button
	local p, s = b.AbsolutePosition, b.AbsoluteSize
	local q, z = w.AbsolutePosition, w.AbsoluteSize
	-- (a fixed allowance for the key chip: it hides once the button tucks, and the test mustn't change with it)
	local right = p.X + s.X + (self.phone and 0 or 40) + 8
	return p.X - 8 < q.X + z.X and q.X < right and p.Y - 8 < q.Y + z.Y and q.Y < p.Y + s.Y + 8
end

function HQPanel:IsOpen() return self.open end
function HQPanel:Toggle() self:Open(not self.open) end

function HQPanel:Focused()
	local s = GuiService.SelectedObject
	if s and self.Rows[s.Name] == s then return s.Name end
	return nil
end

function HQPanel:focus(id)
	local r = id and self.Rows[id]
	if r then pcall(function() GuiService.SelectedObject = r end) end
end

function HQPanel:Move(dx, dy)
	if not self.open then return end
	local before = GuiService.SelectedObject
	-- (Roblox's own pad navigation may already have moved it this frame: only step if it hasn't)
	task.defer(function()
		if GuiService.SelectedObject ~= before then return end
		local cur = self:Focused()
		if not cur then self:focus(self.last or self.order[1].Id) return end
		local r = self.Rows[cur]
		local nxt = dy > 0 and r.NextSelectionDown or dy < 0 and r.NextSelectionUp or dx > 0 and r.NextSelectionRight or r.NextSelectionLeft
		if nxt then pcall(function() GuiService.SelectedObject = nxt end) end
	end)
end

local SINK = { Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonB, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonY, Enum.KeyCode.ButtonL1, Enum.KeyCode.ButtonR1,
	Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL3, Enum.KeyCode.ButtonR3, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown,
	Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadRight, Enum.KeyCode.Up, Enum.KeyCode.Down }

function HQPanel:Open(on)
	on = on == true
	if on and self.hidden then return end
	if on == self.open then return end
	self.open = on
	if self.relabel then self.relabel() end
	local gui = self.gui
	gui:SetAttribute("MenuOpen", on or nil)
	if on then
		self.everOpened = true
		self:layout()
		self.holder.Visible = true
		self.catcher.Visible = true
		self.catcher.BackgroundTransparency = 1
		if self.phone then tw(self.catcher, OPEN_TI, { BackgroundTransparency = 0.65 }) end
		self.notch.Visible = not self.phone
		self.panelTween = tw(self.panel, OPEN_TI, { Position = UDim2.fromOffset(0, 0) })
		-- the rows' words fade in and slide 8 px, each 10 ms after the one above
		for k, e in self.order do
			local x0 = e.BaseX or 50
			e.Name.TextTransparency = 1; e.Sub.TextTransparency = 1
			e.Name.Position = UDim2.fromOffset(x0 + 8, e.Name.Position.Y.Offset)
			e.Sub.Position = UDim2.fromOffset(58, e.Sub.Position.Y.Offset)
			task.delay((k - 1) * 0.01, function()
				if not self.open then e.Name.TextTransparency = 0; e.Sub.TextTransparency = 0; return end
				tw(e.Name, ROW_TI, { TextTransparency = 0, Position = UDim2.fromOffset(x0, e.Name.Position.Y.Offset) })
				tw(e.Sub, ROW_TI, { TextTransparency = 0, Position = UDim2.fromOffset(50, e.Sub.Position.Y.Offset) })
			end)
		end
		-- the button: bars into an X, the tile to brass, the label to CLOSE
		tw(self.Button, OPEN_TI, { BackgroundColor3 = BRASS })
		tw(self.btnStroke, OPEN_TI, { Transparency = 0 })
		tw(self.bars[1], OPEN_TI, { Rotation = 45, Position = UDim2.new(0.5, 0, 0, 24), Size = UDim2.fromOffset(32, 5) })
		tw(self.bars[2], OPEN_TI, { BackgroundTransparency = 1 })
		tw(self.bars[3], OPEN_TI, { Rotation = -45, Position = UDim2.new(0.5, 0, 0, 24), Size = UDim2.fromOffset(32, 5) })
		self.btnLabel.Text = "CLOSE"; self.btnLabel.TextSize = 13
		self.dot.Visible = false
		-- the controller (and the arrow keys) belong to the panel now
		CAS:BindActionAtPriority("HQPanelSink", function() return Enum.ContextActionResult.Sink end, false, Enum.ContextActionPriority.High.Value + 50, table.unpack(SINK))
		-- (focus on the last option used this session - first time, CRATES - for a pad or the arrow keys)
		if self.opts.Input.Gamepad() then self:focus(self.last or self.order[1].Id) end
	else
		CAS:UnbindAction("HQPanelSink")
		local s = GuiService.SelectedObject
		if s and s:IsDescendantOf(self.panel) then pcall(function() GuiService.SelectedObject = nil end) end
		self.catcher.Visible = false
		self.notch.Visible = false
		local t = tw(self.panel, CLOSE_TI, { Position = UDim2.fromOffset(-(self.panelW or 316) - 24, 0) })
		self.panelTween = t
		t.Completed:Once(function() if not self.open and self.panelTween == t then self.holder.Visible = false end end)
		tw(self.Button, CLOSE_TI, { BackgroundColor3 = BODY1 })
		tw(self.btnStroke, CLOSE_TI, { Transparency = self.gone and 1 or 0.4 })
		tw(self.bars[1], CLOSE_TI, { Rotation = 0, Position = UDim2.new(0.5, 0, 0, 16), Size = UDim2.fromOffset(30, 4) })
		tw(self.bars[2], CLOSE_TI, { BackgroundTransparency = self.gone and 1 or 0 })
		tw(self.bars[3], CLOSE_TI, { Rotation = 0, Position = UDim2.new(0.5, 0, 0, 32), Size = UDim2.fromOffset(30, 4) })
		self.btnLabel.Text = "HQ"; self.btnLabel.TextSize = 17
		for _, e in self.order do if e.Hot then e.Hot = false; self:paintRow(e) end end
		self.refreshMarks()
	end
end

return HQPanel
