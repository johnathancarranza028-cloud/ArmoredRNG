-- FPSCounter: small frame-rate readout in the top-right corner (updates twice a second)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "FPSCounter"
gui.ResetOnSpawn = false
gui.DisplayOrder = 50
gui.Parent = player:WaitForChild("PlayerGui")

local label = Instance.new("TextLabel")
label.Name = "FPS"
label.AnchorPoint = Vector2.new(1, 0)
label.Position = UDim2.new(1, -10, 0, 60)   -- just under the GARAGE bar
label.Size = UDim2.fromOffset(78, 24)
label.BackgroundColor3 = Color3.fromRGB(18, 18, 16)
label.BackgroundTransparency = 0.35
label.Font = Enum.Font.GothamBold
label.TextSize = 14
label.TextColor3 = Color3.fromRGB(120, 230, 120)
label.Text = "FPS --"
label.Parent = gui
local corner = Instance.new("UICorner"); corner.CornerRadius = UDim.new(0, 6); corner.Parent = label
local stroke = Instance.new("UIStroke"); stroke.Color = Color3.fromRGB(0, 0, 0); stroke.Transparency = 0.6; stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border; stroke.Parent = label

-- (it steps aside while it would sit on the HQ window's close button: on a short PC window the window's corner
--  comes down to this height. MobileLayout's own phone hiding (MobileHid) is left alone. 5 Dec 2026)
local closeX
local function onCloseX()
	local g = player.PlayerGui:FindFirstChild("Garage")
	if not (g and g:GetAttribute("Open")) then return false end
	if not (closeX and closeX.Parent) then closeX = g:FindFirstChild("WinClose", true) end
	if not closeX then return false end
	local p, s = closeX.AbsolutePosition, closeX.AbsoluteSize
	local q, z = label.AbsolutePosition, label.AbsoluteSize
	return p.X < q.X + z.X + 6 and q.X < p.X + s.X + 6 and p.Y < q.Y + z.Y + 6 and q.Y < p.Y + s.Y + 6
end
local frames, elapsed = 0, 0
RunService.RenderStepped:Connect(function(dt)
	frames += 1
	elapsed += dt
	if elapsed >= 0.5 then
		if label:GetAttribute("MobileHid") == nil then label.Visible = not onCloseX() end
		local fps = math.floor(frames / elapsed + 0.5)
		label.Text = "FPS " .. fps
		label.TextColor3 = fps >= 50 and Color3.fromRGB(120, 230, 120)
			or fps >= 30 and Color3.fromRGB(240, 200, 90)
			or Color3.fromRGB(240, 100, 90)
		frames, elapsed = 0, 0
	end
end)
