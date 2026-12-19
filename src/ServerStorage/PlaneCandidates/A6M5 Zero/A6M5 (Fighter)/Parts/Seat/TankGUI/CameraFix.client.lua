lol = 0
Player = game.Players.LocalPlayer
PlayerMouse = Player:GetMouse()	
PlayerMouse.Icon = ""
Player.CameraMode = Enum.CameraMode.Classic
Player.CameraMaxZoomDistance = 200
Player.CameraMinZoomDistance = .5
game.Workspace.CurrentCamera.FieldOfView = 70
game:GetService('UserInputService').MouseDeltaSensitivity = 1
if game.Players.LocalPlayer.Character then
	if game.Players.LocalPlayer.Character.Humanoid then
	game.Players.LocalPlayer.Character.Humanoid.JumpPower = 50
	game.Workspace.CurrentCamera.CameraSubject = 
		game.Players.LocalPlayer.Character.Humanoid
	end
end
local Event = game.ReplicatedStorage:WaitForChild("ClientConnection")

--[[Event:FireServer({
["Function"] = "UpdateJumpHeight",
["Client"] = Player,
["NewJumpHeight"] = 50,
})]]

script.Name = "UsedCamFix"
game.Debris:AddItem(script,50)