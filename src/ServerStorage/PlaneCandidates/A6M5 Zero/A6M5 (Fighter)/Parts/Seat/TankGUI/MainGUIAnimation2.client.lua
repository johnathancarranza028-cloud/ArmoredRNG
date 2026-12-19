print("GUI Cloned")

lol = 0
Player = game.Players.LocalPlayer
PlayerMouse = Player:GetMouse()	
PlayerMouse.Icon = ""
Player.CameraMode = Enum.CameraMode.Classic
Player.CameraMaxZoomDistance = 400
Player.CameraMinZoomDistance = .5
game:GetService('UserInputService').MouseDeltaSensitivity = 1
if game.Players.LocalPlayer.Character then
	if game.Players.LocalPlayer.Character.Humanoid then
	game.Players.LocalPlayer.Character.Humanoid.JumpPower = 50
	game.Workspace.CurrentCamera.CameraSubject = 
		game.Players.LocalPlayer.Character.Humanoid
	end
end
script.Parent.InteriorFrame.Visible = false
script.Parent.ReloadWindow1.Visible = false
script.Parent.ReloadWindow2.Visible = false
script.Parent.ReloadWindow3.Visible = false
script.Parent.Scope.Visible = false
script.Parent.Shadings.Visible = false
script.Parent.Sights.Visible = false
script.Parent.Stats.Visible = false
script.Parent.AimingReticle.Enabled = false

script.Parent.Enabled = false