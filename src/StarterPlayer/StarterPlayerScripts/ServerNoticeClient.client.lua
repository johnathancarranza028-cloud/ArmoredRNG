-- ServerNoticeClient - the banner + countdown when the server is being updated (ServerUpdate)
local Players = game:GetService("Players")
local player = Players.LocalPlayer
local notice = game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("ServerNotice", 60)
if not notice then return end
local gui = Instance.new("ScreenGui"); gui.Name = "ServerNotice"; gui.ResetOnSpawn = false; gui.DisplayOrder = 50; gui.IgnoreGuiInset = true
gui.Enabled = false; gui.Parent = player:WaitForChild("PlayerGui")
local f = Instance.new("Frame"); f.AnchorPoint = Vector2.new(0.5, 0); f.Position = UDim2.new(0.5, 0, 0, 70); f.Size = UDim2.fromOffset(560, 92)
f.BackgroundColor3 = Color3.fromRGB(24, 26, 22); f.BackgroundTransparency = 0.05; f.BorderSizePixel = 0; f.Parent = gui
local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = f
local s = Instance.new("UIStroke"); s.Color = Color3.fromRGB(236, 196, 90); s.Thickness = 2; s.Parent = f
local sc = Instance.new("UISizeConstraint"); sc.MaxSize = Vector2.new(560, 140); sc.Parent = f
local txt = Instance.new("TextLabel"); txt.BackgroundTransparency = 1; txt.Position = UDim2.fromOffset(16, 8); txt.Size = UDim2.new(1, -32, 1, -40)
txt.Font = Enum.Font.GothamBold; txt.TextSize = 15; txt.TextColor3 = Color3.fromRGB(236, 232, 214); txt.TextWrapped = true; txt.Parent = f
local cd = Instance.new("TextLabel"); cd.BackgroundTransparency = 1; cd.Position = UDim2.new(0, 16, 1, -32); cd.Size = UDim2.new(1, -32, 0, 26)
cd.Font = Enum.Font.GothamBlack; cd.TextSize = 22; cd.TextColor3 = Color3.fromRGB(236, 196, 90); cd.Parent = f
local token = 0
notice.OnClientEvent:Connect(function(mode, text, secs)
	token += 1; local my = token
	txt.Text = tostring(text or ""); gui.Enabled = true
	local t0 = os.clock()
	while my == token and os.clock() - t0 < (secs or 0) + 30 do
		local left = math.max(0, math.ceil((secs or 0) - (os.clock() - t0)))
		cd.Text = left > 0 and (left .. " s") or (mode == "Shutdown" and "Closing..." or "Moving you...")
		task.wait(0.2)
	end
	if my == token then gui.Enabled = false end
end)
