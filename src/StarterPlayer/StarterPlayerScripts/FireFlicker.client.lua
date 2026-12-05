-- Flickers every light tagged "FireLight" (burning ruins / wrecks). Only lights within 160 studs of the
-- camera are touched, and only every other frame, so a city full of fires costs next to nothing.
local CS = game:GetService("CollectionService")
local RS = game:GetService("RunService")
local lights = {}
local function add(l) lights[l] = { B = l.Brightness, R = l.Range, S = math.random() * 100 } end
for _, l in CS:GetTagged("FireLight") do add(l) end
CS:GetInstanceAddedSignal("FireLight"):Connect(add)
CS:GetInstanceRemovedSignal("FireLight"):Connect(function(l) lights[l] = nil end)
local t, frame = 0, 0
RS.RenderStepped:Connect(function(dt)
	t += dt; frame += 1
	if frame % 2 == 1 then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local cp = cam.CFrame.Position
	for l, d in lights do
		local p = l.Parent
		if p and p:IsA("BasePart") and (p.Position - cp).Magnitude < 160 then
			local n = math.noise(t * 6, d.S) * 0.5 + math.noise(t * 17, d.S + 7) * 0.25
			l.Brightness = d.B * (1 + n * 0.8)
			l.Range = d.R * (1 + n * 0.15)
		end
	end
end)
