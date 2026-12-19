local Bomb = script.Parent
local Target = Bomb.Target
local PlaneSpd = Bomb.PlaneSpd
local BG = Bomb.BodyGyro
local BV = Bomb.BodyVelocity
while true do
	if Target.Value then
		if Target.Value.Parent then
			BG.cframe = CFrame.new(Bomb.Position,Target.Value.Torso.Position)
			local SpdX = (Bomb.CFrame.lookVector * PlaneSpd.Value).X
			local SpdY = (Bomb.CFrame.lookVector * PlaneSpd.Value).Y
			local SpdZ = (Bomb.CFrame.lookVector * PlaneSpd.Value).Z
			BV.velocity = Vector3.new(SpdX,SpdY,SpdZ)
		else
			break
		end
	else
		break
	end
	wait()
end