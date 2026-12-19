print("FireHE Script Created with the ID of.." .. script.Name)

if not script:FindFirstChild("Creator") then
	repeat game:GetService("RunService").RenderStepped:wait() until script:FindFirstChild("Creator")
end
if not script:FindFirstChild("VehicleFinder") then
	repeat game:GetService("RunService").RenderStepped:wait() until script:FindFirstChild("VehicleFinder")
end

local Creator = script:FindFirstChild("Creator").Value

local Event = game.ReplicatedStorage:WaitForChild("ClientConnection")

local FlashColor = "Daisy orange"
local Vehicle = script:FindFirstChild("VehicleFinder").Value
local Parts = Vehicle:FindFirstChild("Parts"); --Parts Model For The Tank
local TankStats = Parts:FindFirstChild("Stats")
local Settings = require(Vehicle.VehicleSettings)
local IgnoreList = {Parts.Parent}; --Table Which The Rays Will Ignore
local Radius = Settings.MainGunExplosionRadius ; --Kill Radius For HE Rounds (2*Radius Is Hurt Zone)
local DealingDamage = math.random(Settings.MainGunMinDam,Settings.MainGunMaxDam)
local Caliber = math.random(Settings.MainGunMinPen,Settings.MainGunMaxPen)
local MakeRays = false;

local ExplosionIDs = {
383597236,
383597378,
873196719,
873196678,
873196633,
873196591,
873196559
}

Event.OnClientEvent:connect(function(data)
	if data["Function"] == "MakeRayExplosion" then
		
		
	end
end)


--Remove Old Rays
if workspace:findFirstChild("Rays") then
	workspace:findFirstChild("Rays"):remove();
end
--Make New Model For Rays If Enabled
if MakeRays then
	m = Instance.new("Model");
	m.Name = "Rays";
	m.Parent = workspace;
end

--Function For Making New Ray Bricks
function MakeRay(cframe, size)
	local p						= Instance.new("Part")
	p.Name						= "RayPart"
	p.BrickColor				= BrickColor.new("Bright red")
	p.Transparency				= 0.5
	p.Anchored					= true
	p.CanCollide				= false
	p.TopSurface				= Enum.SurfaceType.Smooth
	p.BottomSurface				= Enum.SurfaceType.Smooth
	p.formFactor				= Enum.FormFactor.Custom
	p.CFrame					= cframe
	p.Size						= size
	p.Parent					= m
	p.LeftSurface = 9
	p.TopSurface = 9
	p.RightSurface = 9
	p.FrontSurface = 9
	p.BottomSurface = 9
	p.BackSurface = 9
	IgnoreList[#IgnoreList+1]	= p
end

		local FlashBrick = Parts.Parent.Gun1.Muzzle1
		
		-- Play sound
		
		local DistantGunSound = FlashBrick.DistantGunSound:clone()
		DistantGunSound.Parent = game.Workspace
		DistantGunSound:play()
		game.Debris:AddItem(DistantGunSound,2)
		
		local GunSound = FlashBrick.Sound:clone()
		GunSound.Parent = FlashBrick
		GunSound:play()
		game.Debris:AddItem(GunSound,2)
		
		local LensFlare = FlashBrick.TracerImage:Clone()
		LensFlare.Parent = FlashBrick		
		
		local BarrelGUI,FlashSize,ImageVis =
			FlashBrick.GUI:Clone(),Settings.MainFlashStandardSize,math.random(0,1)
		if Settings.MainFlashRandomSize then
			FlashSize = math.random(Settings.MainFlashMinSize,Settings.MainFlashMaxSize)
		end
		if Settings.MainFlashRotate then
			BarrelGUI.Flash.Rotation = math.random(0,360)
		else end				
		BarrelGUI.Flash.Image = "rbxassetid://"..Settings.MainFlashImage
		BarrelGUI.Size = UDim2.new(FlashSize * 1,0,FlashSize * 1,0)			
		BarrelGUI.Parent = FlashBrick
		BarrelGUI.Enabled = true
		
		LensFlare.Size = UDim2.new((FlashSize * 3)+(FlashSize/2),0,(FlashSize * 3)+(FlashSize/2),0)
		LensFlare.Enabled = true
		game.Debris:AddItem(BarrelGUI,0.03)
		game.Debris:AddItem(LensFlare,0.03)
		
		local FL				= FlashBrick.PointLight:clone()
		FL.Parent				= FlashBrick
		FL.Enabled = true
		local Flashy = FlashBrick.Flash:clone()
		Flashy.Parent = FlashBrick
		Flashy.Enabled = true
		game.Debris:AddItem(FL, 1)
		game.Debris:AddItem(Flashy, 1)
		
		local Smokey1 = FlashBrick.SmokeEffect1:clone()
		Smokey1.Parent = FlashBrick
		
		local Smokey2 = FlashBrick.SmokeEffect2:clone()
		Smokey2.Parent = FlashBrick
		
		local SmokeyScript = FlashBrick.SmokeEffect1.Scripty:clone()
		SmokeyScript.Parent = Smokey1
		SmokeyScript.Disabled = true
		
		Smokey1.Enabled = true					
		Smokey2.Enabled = true			
		
		game.Debris:AddItem(Smokey1, 5)
		game.Debris:AddItem(Smokey2, 5)
		
		
		delay(0.02, function()	
		Flashy.Enabled = false	
		end)
		
		for i = 1,25 do
			delay(0.02*i, function()	
			FL.Range = FL.Range - 1
			end)
		end
		
		delay(.05, function()	
		Smokey1.Enabled = false			
		end)
		delay(.1, function()	
		Smokey2.Enabled = false			
		end)	
		
		for i,v in pairs(game.Players:GetChildren()) do				
			if v.Character:findFirstChild("Humanoid") then					
				if v:DistanceFromCharacter(FlashBrick.Position) < 30 and v:DistanceFromCharacter(FlashBrick.Position) > 0	 then
					if v:FindFirstChild("PlayerGui") then
						local CamShake = game.Lighting.CameraEffects.LargeCamShake:Clone()
						CamShake.Parent = v.PlayerGui
						CamShake.Disabled = false
					end
				end			
			end
		end
		
round					= Instance.new("Part")
round.Name				= "RayPart"
round.Transparency		= 0
round.Anchored			= true
round.CanCollide		= false
round.TopSurface		= Enum.SurfaceType.Smooth
round.BottomSurface		= Enum.SurfaceType.Smooth
round.Material			= Enum.Material.Neon
round.formFactor		= Enum.FormFactor.Custom
round.BrickColor		= BrickColor.new(FlashColor)
round.LeftSurface = 9
round.TopSurface = 9
round.RightSurface = 9
round.FrontSurface = 9
round.BottomSurface = 9
round.BackSurface = 9
IgnoreList[#IgnoreList+1] = round
yOffset					= -0.2
			
round.Transparency = 1
local TracerOffset = math.random(Settings.MainMinTracerOffset,
		Settings.MainMaxTracerOffset)
local Att1 = Instance.new("Attachment")	Att1.Name = "Att1"
Att1.Parent = round
Att1.Position = Vector3.new(0,TracerOffset,0)

local Att2 = Instance.new("Attachment")
Att2.Name = "Att2"
Att2.Parent = round
Att2.Position = Vector3.new(0,-TracerOffset,0)
			
local TracerBeam = Instance.new("Beam")
TracerBeam.LightEmission = 1
TracerBeam.LightInfluence = 0
TracerBeam.Transparency = NumberSequence.new(0)			
TracerBeam.Texture = "rbxassetid://"..Settings.MainTracerBeam
TracerBeam.TextureLength = 1
TracerBeam.TextureMode = "Stretch"
TracerBeam.TextureSpeed = 0
TracerBeam.Name = "TracerBeam"
TracerBeam.Parent = round
TracerBeam.Attachment0 = Att1
TracerBeam.Attachment1 = Att2
TracerBeam.FaceCamera = true
TracerBeam.Segments = 1
TracerBeam.Width0 = math.random(Settings.MainMinTracerBeamWidth,
	Settings.MainMaxTracerBeamWidth)*0.1
TracerBeam.Width1 = TracerBeam.Width0
--TracerBeam.Enabled = false	
local TracerSize = math.random(Settings.MainMinTracerImageSize,
		Settings.MainMaxTracerImageSize)
	
local TracerImage = Instance.new("BillboardGui")
TracerImage.LightInfluence = 0
TracerImage.Name = "TracerImage"
TracerImage.Parent = round
TracerImage.Adornee = round
TracerImage.Size = UDim2.new(TracerSize,0,TracerSize,0)

local TracerImageLabel = Instance.new("ImageLabel")
TracerImageLabel.BackgroundTransparency = 1
TracerImageLabel.BorderSizePixel = 0
TracerImageLabel.Parent = TracerImage
TracerImageLabel.Size = UDim2.new(1,0,1,0)
TracerImageLabel.Image = "rbxassetid://"..Settings.MainTracerImage
--TracerImage.Enabled = false				
		
--[[delay(0, function()		
TracerBeam.Enabled = true		
TracerImage.Enabled = true				
end)]]

local PL				= Instance.new("PointLight")
PL.Parent				= round
PL.Brightness			= 1
PL.Color				= BrickColor.new(FlashColor).Color
PL.Range				= 10
PL.Shadows				= true

local RoundMesh				= Instance.new("SpecialMesh")
RoundMesh.Parent				= round
RoundMesh.MeshType 				= "Sphere"
RoundMesh.Scale					= Vector3.new(5,1,5)

--Offset For Each New Ray For The Bullet's Trajectory
local offset			= (FlashBrick.CFrame*CFrame.new(0,100,0).p
							- FlashBrick.Position).unit
							*Settings.MainGunRoundVelocity
local point1			= FlashBrick.Position
--Loop For Making Rays For The Bullet's Trajectory
for i = 1, math.random(10000,99999) do
	local thisOffset = offset + Vector3.new(0, yOffset*(i-1), 0)
	local travelRay = Ray.new(point1,thisOffset)
	local hit, position = workspace:FindPartOnRay(travelRay, Parts.Parent)

	local distance 		= (position - point1).magnitude
	round.Size				= Vector3.new(.2, distance, .2)
	round.CFrame			= CFrame.new(position, point1)
								* CFrame.new(0, 0, -distance/2)
								* CFrame.Angles(math.rad(90),0,0)
	round.Parent			= workspace
	point1					= point1 + thisOffset
	
	if hit then		
		local Explosion = Instance.new("Explosion")
		Explosion.Parent = game.Workspace
		Explosion.BlastPressure = 0
		Explosion.BlastRadius = 0
		Explosion.DestroyJointRadiusPercent = 0
		Explosion.Position = position
		Explosion.Visible = true
		
		local FlingyTransparency = 1
		local FlingyMaterial = Enum.Material.Neon
			
		local SparkyBrick = Instance.new("Part")
		SparkyBrick.Parent = game.Workspace
		SparkyBrick.Material = Enum.Material.Neon
		SparkyBrick.Size = Vector3.new(.2,.2,.2)
		SparkyBrick.Name = "SparkyBrick"
		SparkyBrick.Anchored = true
		SparkyBrick.CanCollide = false
		SparkyBrick.BrickColor = BrickColor.new("Pastel yellow")
		SparkyBrick.Position = position
		IgnoreList[#IgnoreList+1] = round
		
		SparkyBrick.Transparency = 0			

		local ExplosionSound = Instance.new("Sound")
		ExplosionSound.Parent = SparkyBrick
		ExplosionSound.EmitterSize = 10
		ExplosionSound.MaxDistance = 99999
		ExplosionSound.Name = "ExplosionSound"
		ExplosionSound.PlaybackSpeed = 1
		ExplosionSound.Volume = 2
		ExplosionSound.SoundId = "http://www.roblox.com/asset/?id="..ExplosionIDs[math.random(1,#ExplosionIDs)]
		ExplosionSound:Play()
		local DistantExplosionSound = Instance.new("Sound")
		DistantExplosionSound.Parent = game.Workspace
		DistantExplosionSound.EmitterSize = 10
		DistantExplosionSound.MaxDistance = 99999
		DistantExplosionSound.Name = "DistantExplosionSound"
		DistantExplosionSound.PlaybackSpeed = 1
		DistantExplosionSound.Volume = .5
		DistantExplosionSound.SoundId = "http://www.roblox.com/asset?id=540926687"
		DistantExplosionSound:Play()
		game.Debris:AddItem(DistantExplosionSound,2)			
							
		local SparkyMesh = Instance.new("SpecialMesh")
		SparkyMesh.Parent = SparkyBrick
		local MeshyScale = math.random(10,200)
		SparkyMesh.Scale = Vector3.new(MeshyScale,MeshyScale,MeshyScale)
		SparkyMesh.MeshType = "Sphere"
							
		local SparksFolder = game.Lighting.GunSparks.GenericTankExplosion
				
		local FireSpark = SparksFolder.Fire:Clone()			
		local MainSpark3rd = SparksFolder:findFirstChild("3rdSpark"):Clone()
		local SparkSmoke = SparksFolder.Smoke:Clone()
		local SparkSmoke2 = SparksFolder.Smoke2:Clone()
		local SparkScript = SparksFolder.SparkScript:Clone()
		local SparkyLight = SparksFolder.GunSparkLightCommon:Clone()
		local DeflectSpark = SparksFolder.DeflectSpark:Clone()
		
		FireSpark.Parent = SparkyBrick
		MainSpark3rd.Parent = SparkyBrick
		SparkSmoke.Parent = SparkyBrick
		SparkSmoke2.Parent = SparkyBrick
		SparkScript.Parent = SparkyBrick
		SparkyLight.Parent = SparkyBrick
		DeflectSpark.Parent = SparkyBrick
				
		game.Debris:AddItem(SparkyBrick,15)
		game.Debris:AddItem(Explosion,15)
		
		FireSpark.Enabled = true
		SparkSmoke.Enabled = true
		SparkSmoke2.Enabled = true
		--SparkScript.Disabled = false
		SparkyLight.Enabled = true
		
		SparkyLight.Color = SparkyBrick.Color		
		SparkyLight.Range = math.random(10,30)						
							
		SparkyBrick.Position = position
		
		game.Debris:AddItem(script,100)
		
		delay(math.random(5,7)*0.01, function()		
		FireSpark.Enabled = false
		SparkyBrick.Transparency = 1
		SparkyLight.Enabled = false	
		DeflectSpark.Enabled = false
		TracerBeam.Enabled = false
		TracerImage.Enabled = false			
		end)	
		
		delay(0.5, function()		
		SparkSmoke.Enabled = false
		SparkSmoke2.Enabled = false			
		end)
		
		IgnoreList = {Parts.Parent,round
		}
		hitPart = hit
		hitPos = position
		--print("HOTDOG")		
		if hitPart.Parent.Parent:FindFirstChild("Damage") then
			if hitPart:findFirstChild("MM") then
				if hitPart:findFirstChild("MM").Value <= math.random(Settings.MainGunMinPen,Settings.MainGunMaxPen) then			
					--print("Shell Penetrated")
					local HitCal = hitPart:findFirstChild("MM").Value
					local HitSound = hitPart.Parent:findFirstChild("Pen")
					local ClonedHitSound = HitSound:Clone()
					ClonedHitSound.Parent = hitPart
					--ClonedHitSound:play()
					game.Debris:AddItem(ClonedHitSound, 1)
					if Creator == game.Players.LocalPlayer then
						if hitPart.Parent.Parent:findFirstChild("Destroyed").Value == true then
						Event:FireServer({["Function"] = "Penetrate",["Creator"] = Creator,["Client"] = Creator,["Hit"] = hitPart,["HitPos"] = hitPos,["HitSound"] = HitSound,["Color"] = FlashColor,["DecayTime"] = HitSound.TimeLength,["HitCal"] = HitCal,["MinP"] = Settings.MainGunMinPen,["MaxP"] = Settings.MainGunMaxPen,["MinD"] = Settings.MainGunMinDam,["MaxD"] = Settings.MainGunMaxDam,["CurrentDamage"] = 0,["IsDestroyed"] = true,["CanNotif"] = true,["ToolName"] = Settings.MainGunName})
						else
						Event:FireServer({["Function"] = "Penetrate",["Creator"] = Creator,["Client"] = Creator,["Hit"] = hitPart,["HitPos"] = hitPos,["HitSound"] = HitSound,["Color"] = FlashColor,["DecayTime"] = HitSound.TimeLength,["HitCal"] = HitCal,["MinP"] = Settings.MainGunMinPen,["MaxP"] = Settings.MainGunMaxPen,["MinD"] = Settings.MainGunMinDam,["MaxD"] = Settings.MainGunMaxDam,["CurrentDamage"] = 0,["IsDestroyed"] = false,["CanNotif"] = false,["ToolName"] = Settings.MainGunName})
						end
					end
				elseif hitPart:findFirstChild("MM").Value > math.random(Settings.MainGunMinPen,Settings.MainGunMaxPen) then
					--print("Shell Bounced")					
					FireSpark.Enabled = true
					--SparkSmoke.Enabled = false
					SparkSmoke2.Enabled = false
					DeflectSpark.Enabled = true
					Att1.Parent = SparkyBrick
					Att2.Parent = SparkyBrick
					local TracerOffset2 = math.random(1,2)
					Att1.Position = Vector3.new(0,TracerOffset2,0)
					Att2.Position = Vector3.new(0,-TracerOffset2,0)
					local DeflectSize = math.random(5,10)
					TracerImage.Size = UDim2.new(DeflectSize,0,DeflectSize,0)
					TracerImage.StudsOffset = Vector3.new(0, 0, -.5)
					TracerBeam.Parent = SparkyBrick
					TracerImage.Parent = SparkyBrick
					SparkyBrick.Transparency = 0
					SparkyLight.Range = math.random(20,30)
					Explosion:Destroy()
					ExplosionSound:Stop()					
					local MeshyScale2 = math.random(10,20)
					SparkyMesh.Scale = Vector3.new(MeshyScale2,MeshyScale2,MeshyScale2)
					local HitSound = hitPart.Parent:findFirstChild("Ric")
					local ClonedHitSound = HitSound:Clone()
					ClonedHitSound.Parent = hitPart					
					--ClonedHitSound:play()
					game.Debris:AddItem(ClonedHitSound, 1)
					if Creator == game.Players.LocalPlayer then
					Event:FireServer({["Function"] = "Bounce",["Client"] = Creator,["Hit"] = hitPart,["HitPos"] = hitPos,["HitSound"] = HitSound,["Color"] = FlashColor,["DecayTime"] = HitSound.TimeLength})
					end
				end
			end
			if hitPart.Parent.Parent:findFirstChild("Damage").Value<0 and hitPart.Parent.Parent:findFirstChild("Destroyed").Value ~= true then
						
			end	
					
		elseif hit.Name == "Left Arm" or hit.Name == "Left Leg" or hit.Name == "Right Arm" or hit.Name == "Right Leg" or hit.Name == "Torso" or hit.Name == "HumanoidRootPart" then
			local player = game.Players:playerFromCharacter(hit.Parent)
			if player and Creator == game.Players.LocalPlayer then
				if player.TeamColor ~= game.Players.LocalPlayer.TeamColor then 
				local hum = hit.Parent:findFirstChild("Humanoid");
					if hum.Health >0 then
					Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = hum,["CurrentDamage"] = dealingdamage,["HeadShot"] = false,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
					end					
				end
			end	
		elseif hit.Name == "Head" then
			local player = game.Players:playerFromCharacter(hit.Parent)
			if player and Creator == game.Players.LocalPlayer then
				if player.TeamColor ~= game.Players.LocalPlayer.TeamColor then 
				local hum = hit.Parent:findFirstChild("Humanoid");
					if hum.Health >0 then
					Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = hum,["CurrentDamage"] = dealingdamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
					end					
				end
			end				
		elseif hit.Parent.Name == "Face" then
			local player = game.Players:playerFromCharacter(hit.Parent.Parent)
			if player and Creator == game.Players.LocalPlayer then
				if player.TeamColor ~= game.Players.LocalPlayer.TeamColor then 
				local hum = hit.Parent.Parent:findFirstChild("Humanoid");
					if hum.Health >0 then
					Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = hum,["CurrentDamage"] = dealingdamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
					end					
				end
			end		
		elseif hit.Parent.ClassName == "Tool" then
			local player = game.Players:playerFromCharacter(hit.Parent.Parent)
			if player and Creator == game.Players.LocalPlayer then
				if player.TeamColor ~= game.Players.LocalPlayer.TeamColor then 
				local hum = hit.Parent.Parent:findFirstChild("Humanoid");
					if hum.Health >0 then
					Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = hum,["CurrentDamage"] = dealingdamage,["HeadShot"] = false,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
					end	
				end									
			end
		elseif hit.Name == "HDPart" and Creator == game.Players.LocalPlayer then
			print("HDPart hit")
			
			--[[if (hit.Parent:findFirstChild("Collapse").Value ==  false) then
			
			local Hittening = hit
			game.Debris:AddItem(Hittening, .06)
			local Hittening = hit
			local ShotsTaken = hit.Parent.ShotsTaken
			local MaxShots = hit.Parent.MaxShots
		
			hit.Parent.ShotsTaken.Value = hit.Parent.ShotsTaken.Value + 1

			if ShotsTaken.Value >= MaxShots.Value then
			local DestroyScript = hit.Parent:findFirstChild("DestroyScript"):clone()
			DestroyScript.Parent = hit.Parent
			DestroyScript.Disabled = false		
			end			

		-- Start of the Fully Destructible Buildings w/o Deletion on hit
			elseif (hit.Parent:findFirstChild("Collapse").Value ==  true) then
				
			local Hittening = hit
			local ShotsTaken = hit.Parent.ShotsTaken
			local MaxShots = hit.Parent.MaxShots
		
			hit.Parent.ShotsTaken.Value = hit.Parent.ShotsTaken.Value + 1

			if ShotsTaken.Value >= MaxShots.Value then
			local DestroyScript = hit.Parent:findFirstChild("DestroyScript"):clone()
			DestroyScript.Parent = hit.Parent
			DestroyScript.Disabled = false		
			end
			end]]
		-- End of the Codes for the Destructible Objects
		elseif hit.Name == "Blocky" then
			--print("Hit sum OP Sword xd")
			
		end
		for i,v in pairs(game.Players:GetChildren()) do				
			if v.Character:findFirstChild("Humanoid") then					
				if v:DistanceFromCharacter(hitPos) < 30 and v:DistanceFromCharacter(hitPos) > 0	 then
					if v:FindFirstChild("PlayerGui") and Creator == game.Players.LocalPlayer then
					local CamShake = game.Lighting.CameraEffects.ExplosionCamShake:Clone()
					CamShake.Parent = v.PlayerGui
					CamShake.Disabled = false
					local Blur = game.Lighting.Magic.Blur:Clone()
					Blur.Parent = v.PlayerGui
					Blur.Disabled = false
					end
				end			
			end
		end				
		
	local players = game.Players:getChildren()
	local LocalPlayer = game.Players.LocalPlayer	
	if Creator == game.Players.LocalPlayer and Settings.MainGunShrapnel == true then
		for i = 1, #players do				
			if players[i].TeamColor ~= LocalPlayer.TeamColor then --if he's not an ally
			character = players[i].Character
			head = character:findFirstChild'Head'
			torso = character:findFirstChild'Torso'
			RootPart = character:findFirstChild'HumanoidRootPart'
			rightarm = character:findFirstChild'Right Arm'
			leftarm = character:findFirstChild'Left Arm'
			rightleg = character:findFirstChild'Right Leg'
			leftleg = character:findFirstChild'Left Leg'
			if character and torso then						
				TargetPos = torso.Position
				origPos = hitPos + Vector3.new(0,0,0)
				local ray = Ray.new(origPos, TargetPos-origPos)
				local hit, position = game.Workspace:FindPartOnRayWithIgnoreList(ray,IgnoreList)
				if hit then
					distance = (position-origPos).magnitude
					print("Hit:"..hit.Name.."/Dist:"..distance)
					if hit.parent == character or (hit==head or hit==torso or hit==rightarm
				or hit==leftarm or hit==rightleg or hit==leftleg or hit==RootPart)  then
						human = hit.Parent:findFirstChild("Humanoid")
						human2 = hit.Parent.Parent:findFirstChild("Humanoid")
						if human then
--							print("Distance from "..character.Name.." = "..distance)
							if distance <= 2*Radius then
								local player = game.Players:playerFromCharacter(human.Parent)
								if human.Health >0 then
									if player then
									local CurrentDamage = 100-(distance-Radius)*(100/Radius)
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
									print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
								print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
								end
							end	
						end
					end
						if MakeRays then
							MakeRay(CFrame.new(origPos, position)
							* CFrame.new(0, 0, -distance/2), Vector3.new(0.2, 0.2, distance))
						end
				end				
			end
			
			if character and head then						
				TargetPos = head.Position
				origPos = hitPos + Vector3.new(0,0,0)
				local ray = Ray.new(origPos, TargetPos-origPos)
				local hit, position = game.Workspace:FindPartOnRayWithIgnoreList(ray,IgnoreList)
				if hit then
					distance = (position-origPos).magnitude
					print("Hit:"..hit.Name.."/Dist:"..distance)
					if hit.parent == character or (hit==head or hit==torso or hit==rightarm
				or hit==leftarm or hit==rightleg or hit==leftleg or hit==RootPart)  then
						human = hit.Parent:findFirstChild("Humanoid")
						human2 = hit.Parent.Parent:findFirstChild("Humanoid")
						if human then
							if distance <= 2*Radius then
								local player = game.Players:playerFromCharacter(human.Parent)
								if human.Health >0 then
									if player then
									local CurrentDamage = 100-(distance-Radius)*(100/Radius)
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
									print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
								print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
								end
							end		
						end
					end
					if MakeRays then
						MakeRay(CFrame.new(origPos, position)
						* CFrame.new(0, 0, -distance/2), Vector3.new(0.2, 0.2, distance))
					end
				end				
			end
			
			if character and rightarm then						
				TargetPos = rightarm.Position
				origPos = hitPos + Vector3.new(0,0,0)
				local ray = Ray.new(origPos, TargetPos-origPos)
				local hit, position = game.Workspace:FindPartOnRayWithIgnoreList(ray,IgnoreList)
				if hit then
					distance = (position-origPos).magnitude
					print("Hit:"..hit.Name.."/Dist:"..distance)
					if hit.parent == character or (hit==head or hit==torso or hit==rightarm
				or hit==leftarm or hit==rightleg or hit==leftleg or hit==RootPart)  then
						human = hit.Parent:findFirstChild("Humanoid")
						human2 = hit.Parent.Parent:findFirstChild("Humanoid")
						if human then
							if distance <= 2*Radius then
								local player = game.Players:playerFromCharacter(human.Parent)
								if human.Health >0 then
									if player then
									local CurrentDamage = 100-(distance-Radius)*(100/Radius)
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
									print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
								print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
								end
							end		
						end
					end
					if MakeRays then
						MakeRay(CFrame.new(origPos, position)
						* CFrame.new(0, 0, -distance/2), Vector3.new(0.2, 0.2, distance))
					end
				end				
			end
			
			if character and leftarm then						
				TargetPos = leftarm.Position
				origPos = hitPos + Vector3.new(0,0,0)
				local ray = Ray.new(origPos, TargetPos-origPos)
				local hit, position = game.Workspace:FindPartOnRayWithIgnoreList(ray,IgnoreList)
				if hit then
					distance = (position-origPos).magnitude
					print("Hit:"..hit.Name.."/Dist:"..distance)
					if hit.parent == character or (hit==head or hit==torso or hit==rightarm
				or hit==leftarm or hit==rightleg or hit==leftleg or hit==RootPart)  then
						human = hit.Parent:findFirstChild("Humanoid")
						human2 = hit.Parent.Parent:findFirstChild("Humanoid")
						if human then
							if distance <= 2*Radius then
								local player = game.Players:playerFromCharacter(human.Parent)
								if human.Health >0 then
									if player then
									local CurrentDamage = 100-(distance-Radius)*(100/Radius)
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
									print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
								print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
								end
							end		
						end
					end
					if MakeRays then
						MakeRay(CFrame.new(origPos, position)
						* CFrame.new(0, 0, -distance/2), Vector3.new(0.2, 0.2, distance))
					end
				end				
			end
			if character and rightleg then						
				TargetPos = rightleg.Position
				origPos = hitPos + Vector3.new(0,0,0)
				local ray = Ray.new(origPos, TargetPos-origPos)
				local hit, position = game.Workspace:FindPartOnRayWithIgnoreList(ray,IgnoreList)
				if hit then
					distance = (position-origPos).magnitude
					print("Hit:"..hit.Name.."/Dist:"..distance)
					if hit.parent == character or (hit==head or hit==torso or hit==rightarm
				or hit==leftarm or hit==rightleg or hit==leftleg or hit==RootPart)  then
						human = hit.Parent:findFirstChild("Humanoid")
						human2 = hit.Parent.Parent:findFirstChild("Humanoid")
						if human then
							if distance <= 2*Radius then
								local player = game.Players:playerFromCharacter(human.Parent)
								if human.Health >0 then
									if player then
									local CurrentDamage = 100-(distance-Radius)*(100/Radius)
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
									print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
								print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
								end
							end		
						end
					end
					if MakeRays then
						MakeRay(CFrame.new(origPos, position)
						* CFrame.new(0, 0, -distance/2), Vector3.new(0.2, 0.2, distance))
					end
				end				
			end
			if character and leftleg then						
				TargetPos = leftleg.Position
				origPos = hitPos + Vector3.new(0,0,0)
				local ray = Ray.new(origPos, TargetPos-origPos)
				local hit, position = game.Workspace:FindPartOnRayWithIgnoreList(ray,IgnoreList)
				if hit then
					distance = (position-origPos).magnitude
					print("Hit:"..hit.Name.."/Dist:"..distance)
					if hit.parent == character or (hit==head or hit==torso or hit==rightarm
				or hit==leftarm or hit==rightleg or hit==leftleg or hit==RootPart)  then
						human = hit.Parent:findFirstChild("Humanoid")
						human2 = hit.Parent.Parent:findFirstChild("Humanoid")
						if human then							
							if distance <= 2*Radius then
								local player = game.Players:playerFromCharacter(human.Parent)
								if human.Health >0 then
									if player then
									local CurrentDamage = 100-(distance-Radius)*(100/Radius)
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
									print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.MainGunName})
								print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
								end
							end		
						end
					end
					if MakeRays then
						MakeRay(CFrame.new(origPos, position)
						* CFrame.new(0, 0, -distance/2), Vector3.new(0.2, 0.2, distance))
					end
				end				
			end
			end
			end
		end	
		--round:remove()
		--TracerImage.Enabled = false
		--TracerBeam.Enabled = false
		PL.Enabled = false
		game.Debris:AddItem(round,0.1)
		game.Debris:AddItem(script,10)
		break
	end
game:GetService("RunService").RenderStepped:wait()
end
			
if round then
	--TracerImage.Enabled = false
	--TracerBeam.Enabled = false
	PL.Enabled = false
	game.Debris:AddItem(round,0.1)
	game.Debris:AddItem(script,10)
end
