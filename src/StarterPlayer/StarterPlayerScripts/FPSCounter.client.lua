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

local frames, elapsed = 0, 0
RunService.RenderStepped:Connect(function(dt)
	frames += 1
	elapsed += dt
	if elapsed >= 0.5 then
		local fps = math.floor(frames / elapsed + 0.5)
		label.Text = "FPS " .. fps
		label.TextColor3 = fps >= 50 and Color3.fromRGB(120, 230, 120)
			or fps >= 30 and Color3.fromRGB(240, 200, 90)
			or Color3.fromRGB(240, 100, 90)
		frames, elapsed = 0, 0
	end
end)
