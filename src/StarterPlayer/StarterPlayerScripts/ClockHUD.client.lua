-- ClockHUD — top-centre pill: DAY / DUSK / NIGHT / DAWN and the time in military hours (e.g. 1430),
-- from the shared DayNight clock. The tutorial beach is always daytime, so it shows its fixed hour.
-- Under the pill (weather events, owner 10 Dec 2026): the weather word while it isn't clear (FOG, SANDSTORM...), and in
-- the last 60 s before a change the forecast, a met officer's "FOG 12:00" (FrontLight.Gameplay; same data as the card).
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local SQ = game.ReplicatedStorage:WaitForChild("Squads")
local DayNight = require(SQ:WaitForChild("DayNight"))
local Defs = require(SQ:WaitForChild("AreaDefs"))
local FL = require(SQ:WaitForChild("FrontLight"))

local gui = Instance.new("ScreenGui"); gui.Name = "ClockHUD"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 3
gui.Parent = player:WaitForChild("PlayerGui")
local pill = Instance.new("Frame"); pill.AnchorPoint = Vector2.new(0.5, 0); pill.Position = UDim2.new(0.5, 0, 0, 10)
pill.Size = UDim2.fromOffset(176, 30); pill.BackgroundColor3 = Color3.fromRGB(26, 28, 24); pill.BackgroundTransparency = 0.2; pill.BorderSizePixel = 0; pill.Parent = gui
local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 15); c.Parent = pill
local stroke = Instance.new("UIStroke"); stroke.Thickness = 1.2; stroke.Transparency = 0.3; stroke.Parent = pill
local icon = Instance.new("Frame"); icon.Size = UDim2.fromOffset(14, 14); icon.Position = UDim2.fromOffset(12, 8); icon.BorderSizePixel = 0; icon.Parent = pill
local ic = Instance.new("UICorner"); ic.CornerRadius = UDim.new(1, 0); ic.Parent = icon
-- the moon's "bite": a disc in the pill colour over the right of the icon at night
local bite = Instance.new("Frame"); bite.Size = UDim2.fromOffset(12, 12); bite.Position = UDim2.fromOffset(5, -3); bite.BorderSizePixel = 0
bite.BackgroundColor3 = pill.BackgroundColor3; bite.Parent = icon
local bc = Instance.new("UICorner"); bc.CornerRadius = UDim.new(1, 0); bc.Parent = bite
local phase = Instance.new("TextLabel"); phase.BackgroundTransparency = 1; phase.Position = UDim2.fromOffset(34, 0); phase.Size = UDim2.fromOffset(70, 30)
phase.Font = Enum.Font.GothamBlack; phase.TextSize = 14; phase.TextXAlignment = Enum.TextXAlignment.Left; phase.Parent = pill
local time = Instance.new("TextLabel"); time.BackgroundTransparency = 1; time.Position = UDim2.new(1, -74, 0, 0); time.Size = UDim2.fromOffset(62, 30)
time.Font = Enum.Font.Code; time.TextSize = 17; time.TextXAlignment = Enum.TextXAlignment.Right; time.TextColor3 = Color3.fromRGB(235, 232, 220); time.Parent = pill

local wxL = Instance.new("TextLabel"); wxL.Name = "Weather"; wxL.BackgroundTransparency = 1; wxL.AnchorPoint = Vector2.new(0.5, 0)
wxL.Position = UDim2.new(0.5, 0, 0, 42); wxL.Size = UDim2.fromOffset(176, 16); wxL.Font = Enum.Font.GothamBlack; wxL.TextSize = 13
wxL.TextStrokeTransparency = 0.35; wxL.TextStrokeColor3 = Color3.fromRGB(16, 18, 14); wxL.Visible = false; wxL.Parent = gui
local function classCol(c) local k = FL.Classes[c or "CLEAR"].Col; return Color3.fromRGB(k[1], k[2], k[3]) end
local SUN, MOON = Color3.fromRGB(250, 206, 92), Color3.fromRGB(196, 210, 255)
while true do
	local id = player:GetAttribute("Area")
	local def = id and Defs.Get(id)
	local tut = def and def.Tutorial == true
	local h = tut and 14.5 or DayNight.Clock()
	local dark = DayNight.Dark(tut)
	local name, col
	if dark <= 0.02 then name, col = "DAY", SUN
	elseif dark >= 0.98 then name, col = "NIGHT", MOON
	else
		-- the fades: evening light or first light
		if h >= 12 then name = "DUSK" else name = "DAWN" end
		col = Color3.fromRGB(255, 150, 90)
	end
	phase.Text = name; phase.TextColor3 = col
	icon.BackgroundColor3 = col; bite.Visible = name == "NIGHT"
	stroke.Color = col
	local hh = math.floor(h) % 24
	local mm = math.floor((h - math.floor(h)) * 60)
	time.Text = string.format("%02d%02d", hh, mm)
	-- the weather word / forecast
	local word, wcol
	if id and not tut then
		local fid, row = FL.FrontOf(id, player:GetAttribute("Campaign"))
		local w = fid and FL.Gameplay(fid, nil, row)
		if w and not w.Off then
			local left = w.NextAt and (w.NextAt - workspace:GetServerTimeNow())
			if left and left > 0 and left <= 60 and w.NextClass ~= w.FromClass then
				local tm = math.floor(DayNight.Clock(w.NextAt) * 60 + 0.5)
				word = string.format("%s %02d:%02d", w.NextWord or w.NextClass, (tm // 60) % 24, tm % 60)
				wcol = classCol(w.NextClass)
			elseif w.Word then
				word, wcol = w.Word, classCol(w.Class)
			end
		end
	end
	wxL.Visible = word ~= nil
	if word then wxL.Text = word; wxL.TextColor3 = wcol end
	-- hidden while the upgrades factory is open
	local g = player.PlayerGui:FindFirstChild("Garage")
	-- (and while a crate opening or a cutscene is playing)
	gui.Enabled = not (g and g:GetAttribute("InFactory")) and not player.PlayerGui:FindFirstChild("CrateCinematic")
	task.wait(0.25)
end
