wait()
local cam=workspace.CurrentCamera
local player=game.Players.LocalPlayer
local mouse=player:GetMouse()
local HUB = script.Parent.HUB
local camButton = HUB.Cam
local CamV = script.Parent.nxtcam.Value
local run=true

camButton.MouseButton1Click:connect(function()
		if CamV == ("first") then
			cam.CameraType = "Custom"
			cam.FieldOfView = 70
			CamV = ("third")
		elseif CamV == ("third") then
			CamV = ("first")
			cam.FieldOfView = 85
        end
end)


script.Parent.CarSeat.Value.ChildRemoved:connect(function(child)
	run=false
	cam.CameraType="Custom"
	cam.FieldOfView = 70
	script:Destroy()
end)

game:GetService("RunService").RenderStepped:connect(function()
	if run and CamV == "first" then
		local XLook=math.max(math.min(((mouse.X-(mouse.ViewSizeX/2))/200)^3,1),-1)
		local YLook=math.max(math.min(((mouse.Y-(mouse.ViewSizeY/2))/200)^3,1),-1)
		local LookOffset=player.Character.Head.CFrame:toWorldSpace(CFrame.new(0,0,-1)*CFrame.Angles(-YLook,-XLook,0))
		cam.CameraType="Scriptable"
		cam.CameraSubject=player.Character.Humanoid
		cam.CoordinateFrame=LookOffset
	end
end)

mouse.KeyDown:connect(function(key)
	if key == "h" and run and CamV == "first" then
	hold = true
	while hold do
		if cam.FieldOfView <= 85 then
			cam.FieldOfView = cam.FieldOfView + 1
		end
		wait()
	end
	end
end)
		
mouse.KeyDown:connect(function(key)
	if key == "j" and run and CamV == "first" then
	hold = true
	while hold do
		if cam.FieldOfView >= 10 then
			cam.FieldOfView = cam.FieldOfView - 1
		end
		wait()
	end
	end
end)


mouse.KeyUp:connect(function(key)
	hold = false
end)