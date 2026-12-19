if not game.Players.LocalPlayer:FindFirstChild("Turret") then
	repeat wait() until game.Players.LocalPlayer:FindFirstChild("Turret")
end
if not script.Parent:FindFirstChild("CurrentSpeed") then
	repeat wait() until script.Parent:FindFirstChild("CurrentSpeed")
end

local Event = game.ReplicatedStorage:WaitForChild("ClientConnection")
local Parts = game.Players.LocalPlayer:FindFirstChild("Turret").Value;
local Vehicle = Parts.Parent
local TankStats = Parts.Stats;

local CurrentSpeedValue = script.Parent.CurrentSpeed

repeat wait() until Vehicle:FindFirstChild("VehicleSettings")

local Settings = require(Vehicle:FindFirstChild("VehicleSettings"))

local MaxFSpeed = Settings.VehicleMaxFSpeed
local MaxBSpeed = Settings.VehicleMaxBSpeed
local RotSpeed = Settings.VehicleRotSpeed
local TurnAdder = Settings.VehicleTurnAdder
local SpeedAdder = Settings.VehicleSpeedAdder

local MaxVolume = Settings.EngMaxVolume
local MinVolume = Settings.EngMinVolume

bin = Parts
VS = Parts.VehicleSeat
Engine = Parts.Engine
position = Engine.Velocity
RTurn = false
LTurn = false
MoveR = false
MoveF = false
NotMoving = true 
bin.Engine.BG.cframe = bin.Engine.CFrame

local EngIdleMaxVolume = Settings.EngIdleMaxVolume
local EngIdleMinVolume = Settings.EngIdleMinVolume
local EngIdleMaxPitch = Settings.EngIdleMaxPitch
local EngIdleMinPitch = Settings.EngIdleMinPitch	
		
local EngMovingMaxVolume = Settings.EngMovingMaxVolume
local EngMovingMinVolume = Settings.EngMovingMinVolume	
local EngMoveMaxPitch =  Settings.EngMoveMaxPitch
local EngMoveMinPitch = Settings.EngMoveMinPitch

local EngMoveVolumeAdder = Settings.EngMoveVolumeAdder
local EngIdleVolumeAdder = Settings.EngIdleVolumeAdder
	
local EngMovePitchAdder = Settings.EngMovePitchAdder
local EngIdlePitchAdder = Settings.EngIdlePitchAdder

local TurnPitch = Settings.EngTurnPitch
local MovePitch = Settings.EngMovePitch

local Eng = Parts.Engine
local Seat = Parts.VehicleSeat
local BV = Eng.BV
local BAV = Eng.BodyAngularVelocity
local CurrSpeed = 0
local CurrTurn = 0
local OldSpeed = 0

Eng.Moving:Play()
Eng.Idle:Play()

--local RoadKill = Parts.Parent.CanRoadKill

function UpdateExhaustSmoke(target,bool)
	local list = target:GetChildren()
	for i = 1, #list do		
		if list[i].Name == "SmokeEmitter" then
			if list[i]:FindFirstChild("ExhaustSmoke") then
				list[i].ExhaustSmoke.Enabled = bool
				Event:FireServer({["Function"] = "EmitterBoolClient",
					["Client"] = game.Players.LocalPlayer,
					["TargetParticleEmitter"] = list[i].ExhaustSmoke,
					["Bool"] = bool
				})
			end			
		elseif list[i].className == "Model" then
			UpdateExhaustSmoke(list[i],bool)
		end
	end
end

function UpdateEmitter(target,bool)
	local list = target:GetChildren()
	for i = 1, #list do		
		if list[i].ClassName == "ParticleEmitter" then
				Event:FireServer({["Function"] = "ParticleEmitterBool",
					["Client"] = game.Players.LocalPlayer,
					["TargetParticleEmitter"] = list[i],
					["ZOffset"] = list[i].ZOffset,
					["LightEmission"] = list[i].LightEmission,
					["LightInfluence"] = list[i].LightInfluence,
					["Texture"] = list[i].Texture,
					["Acceleration"] = list[i].Acceleration,
					["Rate"] = list[i].Rate,
					["Bool"] = bool
				})	
		elseif list[i].className == "Model" then
			UpdateEmitter(list[i],bool)
		end
	end
end

function UpdateSound()
		
end
function Stop()
	--RoadKill.Value = false
	local Speed = Seat.Velocity.magnitude
	if Speed < 2 then					--If We're Barely Moving
		--print("Stop")
		CurrSpeed = 0 --Kill Velocity
	else								--If not
		CurrSpeed = (Speed - SpeedAdder*5) * CurrSpeed/math.abs(CurrSpeed)		
	end
end

function Begin()
while true do
	
	Parts.Parent.SpeedDampenerRef.Value = CurrSpeed
	Parts.Parent.TurnDampenerRef.Value = CurrTurn
	
---------------------------------Throttle
	if bin:findFirstChild("S1") == nil then
	bin.Engine.Hover.position = bin.Engine.Hover.position+Vector3.new(0,-0.1,0)
	end
	if bin:findFirstChild("S2") == nil then
	bin.Engine.Hover.position = bin.Engine.Hover.position+Vector3.new(0,-0.1,0)
	end
	
	if VS ~= nil then
	
		--[[Floaty = Floaty + 1
		if Parts.Parent.Destroyed.Value ~= true then
		if Floaty == 5 then
			bin.Engine.Hover.Position = Vector3.new(0,math.random(HoverMin,HoverMax),0)	
		elseif Floaty >= 10 then
			Floaty = 0
			bin.Engine.Hover.Position = Vector3.new(0,math.random(-HoverMax,-HoverMin),0)	
		end
		end]]
		
		
		
		
		
		if VS.Throttle == 1 then
			--[[Parts.SplasherR.WaterParticle.Enabled = true
			Parts.SplasherL.WaterParticle.Enabled = true
			UpdateEmitter(Parts.SplasherR.WaterParticle, true)
			UpdateEmitter(Parts.SplasherL.WaterParticle, true)]]
			Engine.Moving.PlaybackSpeed = Engine.Moving.PlaybackSpeed + .01		
			Engine.Moving.Volume = Engine.Moving.Volume + .01		
			Engine.Idle.Volume = Engine.Idle.Volume -  .01
				
			if CurrSpeed < MaxFSpeed then
				CurrSpeed = CurrSpeed + (SpeedAdder*1)
				if CurrSpeed > MaxFSpeed then					--If Going Too Fast
					CurrSpeed = MaxFSpeed
				end
			end
	
			if CurrSpeed > 0 then
				--SplashF()
			elseif CurrSpeed < 0 then
				--SplashB()
			end
	
		elseif VS.Throttle == -1 then
			--[[Parts.SplasherR.WaterParticle.Enabled = false
			Parts.SplasherL.WaterParticle.Enabled = false
			UpdateEmitter(Parts.SplasherR.WaterParticle, false)
			UpdateEmitter(Parts.SplasherL.WaterParticle, false)]]
			Engine.Moving.PlaybackSpeed = Engine.Moving.PlaybackSpeed + .01
			Engine.Moving.Volume = Engine.Moving.Volume + .01
			Engine.Idle.Volume = Engine.Idle.Volume - .01	
			
			if CurrSpeed > -MaxBSpeed then
				CurrSpeed = CurrSpeed - (SpeedAdder*1)
				if CurrSpeed < -MaxBSpeed then					--If Going Too Fast
					CurrSpeed = -MaxBSpeed
				end
			end
	
			if CurrSpeed > 0 then
				--SplashF()
			elseif CurrSpeed < 0 then
				--SplashB()
			end
	
		elseif VS.Throttle == 0 then
			if CurrSpeed >= 1 then
				--[[Parts.SplasherR.WaterParticle.Enabled = false
				Parts.SplasherL.WaterParticle.Enabled = false
				UpdateEmitter(Parts.SplasherR.WaterParticle, false)
				UpdateEmitter(Parts.SplasherL.WaterParticle, false)]]
				CurrSpeed = CurrSpeed - SpeedAdder * 0.1
				Engine.Moving.PlaybackSpeed = Engine.Moving.PlaybackSpeed - .01			
				Engine.Moving.Volume = Engine.Moving.Volume - .01
				Engine.Idle.Volume = Engine.Idle.Volume + .01
				--SplashF()
			elseif CurrSpeed <= -1 then
				--[[Parts.SplasherR.WaterParticle.Enabled = false
				Parts.SplasherL.WaterParticle.Enabled = false
				UpdateEmitter(Parts.SplasherR.WaterParticle, false)
				UpdateEmitter(Parts.SplasherL.WaterParticle, false)]]
				CurrSpeed = CurrSpeed + SpeedAdder * 0.1
				Engine.Moving.PlaybackSpeed = Engine.Moving.PlaybackSpeed - .01			
				Engine.Moving.Volume = Engine.Moving.Volume - .01
				Engine.Idle.Volume = Engine.Idle.Volume + .01
				--SplashB()
			end
		end
		
		if VS.Throttle == 0 and CurrSpeed == 0 then			
			--[[Parts.SplasherR.WaterParticle.Enabled = false
			Parts.SplasherL.WaterParticle.Enabled = false
			UpdateEmitter(Parts.SplasherR.WaterParticle, false)
			UpdateEmitter(Parts.SplasherL.WaterParticle, false)]]
			Engine.Moving.PlaybackSpeed = Engine.Moving.PlaybackSpeed - .01
			Engine.Moving.Volume = Engine.Moving.Volume - .01
			Engine.Idle.Volume = Engine.Idle.Volume + .01	
		end
	---------------------------------Steering
		
		if Seat.Steer == 1 then								--Turning
			CurrTurn = CurrTurn - TurnAdder
			Eng.Idle.Volume = Eng.Idle.Volume - EngIdleVolumeAdder/2
			Eng.Idle.PlaybackSpeed = Eng.Idle.PlaybackSpeed - EngIdlePitchAdder/2
			Eng.Moving.Volume = Eng.Moving.Volume + EngMoveVolumeAdder/2
			Eng.Moving.PlaybackSpeed = Eng.Moving.PlaybackSpeed + EngMovePitchAdder/2	
		elseif Seat.Steer == -1 then			
			CurrTurn = CurrTurn + TurnAdder
			Eng.Idle.Volume = Eng.Idle.Volume - EngIdleVolumeAdder/2
			Eng.Idle.PlaybackSpeed = Eng.Idle.PlaybackSpeed - EngIdlePitchAdder/2
			Eng.Moving.Volume = Eng.Moving.Volume + EngMoveVolumeAdder/2
			Eng.Moving.PlaybackSpeed = Eng.Moving.PlaybackSpeed + EngMovePitchAdder/2	
		elseif Seat.Steer == 0 then
			if CurrTurn > 0 then
				CurrTurn = CurrTurn - TurnAdder
				Eng.Idle.Volume = Eng.Idle.Volume + EngIdleVolumeAdder/2
				Eng.Idle.PlaybackSpeed = Eng.Idle.PlaybackSpeed + EngIdlePitchAdder/2
				Eng.Moving.Volume = Eng.Moving.Volume - EngMoveVolumeAdder/2
				Eng.Moving.PlaybackSpeed = Eng.Moving.PlaybackSpeed - EngMovePitchAdder/2	
				if CurrTurn < 0 then
					CurrTurn = 0
				end
			elseif CurrTurn < 0 then
				CurrTurn = CurrTurn + TurnAdder
				Eng.Idle.Volume = Eng.Idle.Volume + EngIdleVolumeAdder/2
				Eng.Idle.PlaybackSpeed = Eng.Idle.PlaybackSpeed + EngIdlePitchAdder/2
				Eng.Moving.Volume = Eng.Moving.Volume - EngMoveVolumeAdder/2
				Eng.Moving.PlaybackSpeed = Eng.Moving.PlaybackSpeed - EngMovePitchAdder/2	
				if CurrTurn > 0 then
					CurrTurn = 0
				end
			elseif CurrTurn == 0 then
				CurrTurn = 0
			end
		end
		
		if CurrTurn > RotSpeed then
			CurrTurn = RotSpeed
		elseif CurrTurn < -RotSpeed then
			CurrTurn = -RotSpeed
		end
	
	end
	---------------------------------Application
	if bin.Engine.Hover.position.y > -50 then
		bin.Engine.BG.cframe = bin.Engine.CFrame * CFrame.fromEulerAnglesXYZ(0, CurrTurn, 0)
	end
	
	if CurrSpeed > MaxFSpeed then
		CurrSpeed = MaxFSpeed
	elseif CurrSpeed < -MaxBSpeed then
		CurrSpeed = -MaxBSpeed
	end
	
	if Eng.Moving.PlaybackSpeed > EngMoveMaxPitch  then
		Eng.Moving.PlaybackSpeed = EngMoveMaxPitch
	end
	if Eng.Moving.PlaybackSpeed < EngMoveMinPitch  then
		Eng.Moving.PlaybackSpeed = EngMoveMinPitch
	end
	if Eng.Moving.Volume > EngMovingMaxVolume  then
		Eng.Moving.Volume = EngMovingMaxVolume
	end
	if Eng.Moving.Volume < EngMovingMinVolume  then
		Eng.Moving.Volume = EngMovingMinVolume
	end
	
	if Eng.Idle.PlaybackSpeed > EngIdleMaxPitch  then
		Eng.Idle.PlaybackSpeed = EngIdleMaxPitch
	end
	if Eng.Idle.PlaybackSpeed < EngIdleMinPitch  then
		Eng.Idle.PlaybackSpeed = EngIdleMinPitch
	end
	if Eng.Idle.Volume > EngIdleMaxVolume  then
		Eng.Idle.Volume = EngIdleMaxVolume
	end
	if Eng.Idle.Volume < EngIdleMinVolume  then
		Eng.Idle.Volume = EngIdleMinVolume
	end
			
	local EngCurrentMovingVolume = Eng.Moving.Volume
	local EngCurrentMovingPitch = Eng.Moving.PlaybackSpeed			
	local EngCurrentIdleVolume = Eng.Idle.Volume
	local EngCurrentIdlePitch = Eng.Idle.PlaybackSpeed	
		
	local LatestVolume1 = Eng.Idle.Volume
	local LatestPitch1 = Eng.Idle.PlaybackSpeed
	local LatestEmitterSize1 = Eng.Idle.EmitterSize
	local LatestDistance1 = Eng.Idle.MaxDistance
	
	Event:FireServer({["Function"] = "UpdateSound",
		["Client"] = game.Players.LocalPlayer,
		["TargetSound"] = Eng.Idle,
		["LatestVolume"] = LatestVolume1,
		["LatestPitch"] = LatestPitch1,
		["LatestEmitterSize"] = LatestEmitterSize1,
		["LatestDistance"] = LatestDistance1
	})
	
	local LatestVolume2 = Eng.Moving.Volume
	local LatestPitch2 = Eng.Moving.PlaybackSpeed
	local LatestEmitterSize2 = Eng.Moving.EmitterSize
	local LatestDistance2 = Eng.Moving.MaxDistance
	
	Event:FireServer({["Function"] = "UpdateSound",
		["Client"] = game.Players.LocalPlayer,
		["TargetSound"] = Eng.Moving,
		["LatestVolume"] = LatestVolume2,
		["LatestPitch"] = LatestPitch2,
		["LatestEmitterSize"] = LatestEmitterSize2,
		["LatestDistance"] = LatestDistance2
	})
	
	Eng.Moving.Volume = EngCurrentMovingVolume
	Eng.Moving.PlaybackSpeed = EngCurrentMovingPitch	
	Eng.Idle.Volume = EngCurrentIdleVolume
	Eng.Idle.PlaybackSpeed = EngCurrentIdlePitch
	
	CurrentSpeedValue.Value = CurrSpeed
			
	Dir = Eng.CFrame.lookVector
	BV.velocity = Dir*Vector3.new(CurrSpeed,CurrSpeed,CurrSpeed)
	BAV.angularvelocity = Vector3.new(0,CurrTurn,0)
	
	game:GetService("RunService").RenderStepped:wait()
		
	--[[Parts.SplasherR.WaterParticle.Rate = CurrSpeed*2
	Parts.SplasherL.WaterParticle.Rate = CurrSpeed*2]]
	bin.Engine.BV.velocity = bin.Engine.CFrame.lookVector * Vector3.new(CurrSpeed,CurrSpeed,CurrSpeed)
	game:GetService("RunService").RenderStepped:wait()
	end
end
Begin()

