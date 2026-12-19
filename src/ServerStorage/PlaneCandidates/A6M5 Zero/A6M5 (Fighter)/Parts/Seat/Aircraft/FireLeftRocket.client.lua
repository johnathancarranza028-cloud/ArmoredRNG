--print("FireHE Script Created with the ID of.." .. script.Name)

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
local Radius = Settings.TertiaryGunExplosionRadius ; --Kill Radius For HE Rounds (2*Radius Is Hurt Zone)
local DealingDamage = math.random(Settings.TertiaryGunMinDam,Settings.TertiaryGunMaxDam)
local Caliber = math.random(Settings.TertiaryGunMinPen,Settings.TertiaryGunMaxPen)
local MakeRays = false;

local SelectedMuzzle = Parts.Parent.PodA:findFirstChild("Muzzle"..script.Name) or
	Parts.Parent.PodA:findFirstChild("Muzzle4")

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
	p.Transparency				= 0
	p.Anchored					= true
	p.CanCollide				= false
	p.TopSurface				= Enum.SurfaceType.Smooth
	p.BottomSurface				= Enum.SurfaceType.Smooth
	p.formFactor				= Enum.FormFactor.Custom
	p.CFrame					= cframe
	p.Size						= size
	p.Parent					= m
	p.LeftSurface = 0.1
	p.TopSurface = 0.1
	p.RightSurface = 0.1
	p.FrontSurface = 0.1
	p.BottomSurface = 0.1
	p.BackSurface = 0.1
	IgnoreList[#IgnoreList+1]	= p
end
		for i,v in pairs(game.Players:GetChildren()) do				
			if v.Character:findFirstChild("Humanoid") then					
				if v:DistanceFromCharacter(SelectedMuzzle.Position) < 30 and v:DistanceFromCharacter(SelectedMuzzle.Position) > 0	 then
					if v:FindFirstChild("PlayerGui") then
						--[[local CamShake = game.Lighting.CameraEffects.LargeCamShake:Clone()
						CamShake.Parent = v.PlayerGui
						CamShake.Disabled = false]]
					end
				end			
			end
		end			
		
		local FlashBrick = SelectedMuzzle
		
		-- Play sound
		
		local DistantGunSound = SelectedMuzzle.DistantGunSound:clone()
		DistantGunSound.Parent = game.Workspace
		DistantGunSound:play()
		game.Debris:AddItem(DistantGunSound,2)
		
		local GunSound = SelectedMuzzle.Sound:clone()
		GunSound.Parent = FlashBrick
		GunSound:play()
		game.Debris:AddItem(GunSound,2)
		
		local LensFlare = FlashBrick.TracerImage:Clone()
		LensFlare.Parent = FlashBrick		
		
		local BarrelGUI,FlashSize,ImageVis =
			FlashBrick.GUI:Clone(),Settings.TertiaryFlashStandardSize,math.random(0,1)
		if Settings.TertiaryFlashRandomSize then
			FlashSize = math.random(Settings.TertiaryFlashMinSize,Settings.TertiaryFlashMaxSize)
		end
		if Settings.TertiaryFlashRotate then
			BarrelGUI.Flash.Rotation = math.random(0,360)
		else end				
		BarrelGUI.Flash.Image = "rbxassetid://"..Settings.TertiaryFlashImage
BarrelGUI.Size = UDim2.new(FlashSize * 0.1,0,FlashSize * 0,0)			
		BarrelGUI.Parent = FlashBrick
		BarrelGUI.Enabled = true
		
LensFlare.Size = UDim2.new((FlashSize * 0.1)+(FlashSize * 0.1),0,(FlashSize * 3)+(FlashSize/2),0)
		LensFlare.Enabled = true
		game.Debris:AddItem(BarrelGUI,0)
		game.Debris:AddItem(LensFlare,0)
		
		local FL				= FlashBrick.PointLight:clone()
		FL.Parent				= FlashBrick
		FL.Enabled = true
		local Flashy = FlashBrick.Flash:clone()
		Flashy.Parent = FlashBrick
		Flashy.Enabled = true
game.Debris:AddItem(FL, 0.1)
game.Debris:AddItem(Flashy, 0.1)
		
		local Smokey1 = FlashBrick.SmokeEffect1:clone()
		Smokey1.Parent = FlashBrick
		
		local Smokey2 = FlashBrick.SmokeEffect2:clone()
		Smokey2.Parent = FlashBrick
		
		local SmokeyScript = FlashBrick.SmokeEffect1.Scripty:clone()
		SmokeyScript.Parent = Smokey1
		SmokeyScript.Disabled = true
		
		Smokey1.Enabled = true					
		Smokey2.Enabled = true			
		
game.Debris:AddItem(Smokey1, 0.1)
game.Debris:AddItem(Smokey2, 0.1)
		
		
		delay(0.02, function()	
		Flashy.Enabled = false	
		end)
		
		for i = 1,25 do
			delay(0.02*i, function()	
		FL.Range = FL.Range - 0.1
			end)
		end
		
		delay(.05, function()	
		Smokey1.Enabled = false			
		end)
		delay(.1, function()	
		Smokey2.Enabled = false			
		end)	
		
		
Round					= Instance.new("Part")
Round.Name				= "RayPart"
Round.Transparency		= 0
Round.Anchored			= true
Round.CanCollide		= false
Round.TopSurface		= Enum.SurfaceType.Smooth
Round.BottomSurface		= Enum.SurfaceType.Smooth
Round.Material			= Enum.Material.Metal
Round.formFactor		= Enum.FormFactor.Custom
Round.BrickColor		= BrickColor.new("Medium stone grey")
Round.Orientation		= Vector3.new(0,0,0)
Round.LeftSurface = 0.1
Round.TopSurface = 0.1
Round.RightSurface = 0.1
Round.FrontSurface = 0.1
Round.BottomSurface = 0.1
Round.BackSurface = 0.1
IgnoreList[#IgnoreList+1] = Round
yOffset					= -0.2
			
Round.Transparency = 0
local TracerOffset = math.random(Settings.TertiaryMinTracerOffset,
		Settings.TertiaryMaxTracerOffset)
local Att1 = Instance.new("Attachment")	Att1.Name = "Att1"
Att1.Parent = Round
Att1.Position = Vector3.new(0,TracerOffset,0)

local Att2 = Instance.new("Attachment")
Att2.Name = "Att2"
Att2.Parent = Round
Att2.Position = Vector3.new(0,-TracerOffset,0)
			
local TracerBeam = Instance.new("Beam")
TracerBeam.LightEmission = 0
TracerBeam.LightInfluence = 0
TracerBeam.Transparency = NumberSequence.new(0)			
TracerBeam.Texture = "rbxassetid://"..Settings.TertiaryTracerBeam
TracerBeam.TextureLength = 0
TracerBeam.TextureMode = "Stretch"
TracerBeam.TextureSpeed = 0
TracerBeam.Name = "TracerBeam"
TracerBeam.Parent = Round
TracerBeam.Attachment0 = Att1
TracerBeam.Attachment1 = Att2
TracerBeam.FaceCamera = true
TracerBeam.Segments = 0
TracerBeam.Width0 = math.random(Settings.TertiaryMinTracerBeamWidth,
	Settings.TertiaryMaxTracerBeamWidth)*0.1
TracerBeam.Width1 = TracerBeam.Width0
--TracerBeam.Enabled = false	
local TracerSize = math.random(Settings.TertiaryMinTracerImageSize,
		Settings.TertiaryMaxTracerImageSize)
	
local TracerImage = Instance.new("BillboardGui")
TracerImage.LightInfluence = 0
TracerImage.Name = "TracerImage"
TracerImage.Parent = Round
TracerImage.Adornee = Round
TracerImage.Size = UDim2.new(TracerSize,0,TracerSize,0)

local TracerImageLabel = Instance.new("ImageLabel")
TracerImageLabel.BackgroundTransparency = 1
TracerImageLabel.BorderSizePixel = 0
TracerImageLabel.Parent = TracerImage
TracerImageLabel.Size = UDim2.new(0,0,0,0)
TracerImageLabel.Image = "rbxassetid://"..Settings.TertiaryTracerImage
--TracerImage.Enabled = false				
		
--[[delay(0, function()		
TracerBeam.Enabled = true		
TracerImage.Enabled = true				
end)]]

local PL				= Instance.new("PointLight")
PL.Parent				= Round
PL.Brightness			= 0
PL.Color				= BrickColor.new(FlashColor).Color
PL.Range				= 0
PL.Shadows				= true

local RoundMesh	= Instance.new("SpecialMesh")
RoundMesh.Parent = Round
RoundMesh.MeshType = "FileMesh"
RoundMesh.MeshId = "rbxassetid://"..Settings.TertiaryGunProjectileMeshId
RoundMesh.Scale	= Vector3.new(0.013, 0.013, 0.013)

local RocketSmoke = game.Lighting.GunSparks.RocketExplosion.RocketSmoke:Clone()
RocketSmoke.Parent = Round
RocketSmoke.Enabled = false

local RocketFlame = game.Lighting.GunSparks.RocketExplosion.RocketFire:Clone()
RocketFlame.Parent = Round
RocketFlame.Enabled = false

local RocketLoop = SelectedMuzzle:WaitForChild("RocketLoop"):Clone()
RocketLoop.Parent = Round
RocketLoop:Play()

--Offset For Each New Ray For The Bullet's Trajectory
local offset			= (SelectedMuzzle.CFrame*CFrame.new(math.random(-1,1)/5,100,math.random(-1,1)/5).p
							- SelectedMuzzle.Position).unit
							*Settings.TertiaryGunRoundVelocity
local point1			= SelectedMuzzle.Position
--Loop For Making Rays For The Bullet's Trajectory
for i = 1, math.random(10000,99999) do
	local thisOffset = offset + Vector3.new(0, yOffset*(i-0.01), 0)
	local travelRay = Ray.new(point1,thisOffset)
	local hit, position = workspace:FindPartOnRay(travelRay, Parts.Parent)

	local distance 		= (position - point1).magnitude
	Round.Size				= Vector3.new(.2, distance, .2)
	Round.CFrame			= CFrame.new(position, point1)
								* CFrame.new(0, 0, -distance/2)
								* CFrame.Angles(math.rad(90),0,0)
	Round.Parent			= workspace
	point1					= point1 + thisOffset
	
	if hit then	
		RocketLoop:Stop()	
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
		local MeshyScale = math.random(10,50)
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
		
		FireSpark.Enabled = false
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
		
		IgnoreList = {Parts.Parent,Round
		}
		hitPart = hit
		hitPos = position
		--print("HOTDOG")		
		if hitPart.Parent.Parent:FindFirstChild("Damage") then
			if hitPart:findFirstChild("MM") then
				if hitPart:findFirstChild("MM").Value <= math.random(Settings.TertiaryGunMinPen,Settings.TertiaryGunMaxPen) then			
					--print("Shell Penetrated")
					local HitCal = hitPart:findFirstChild("MM").Value
					local HitSound = hitPart.Parent:findFirstChild("Pen")
					local ClonedHitSound = HitSound:Clone()
					ClonedHitSound.Parent = hitPart
					--ClonedHitSound:play()
					game.Debris:AddItem(ClonedHitSound, 1)
					if Creator == game.Players.LocalPlayer then
						if hitPart.Parent.Parent:findFirstChild("Destroyed").Value == true then
						Event:FireServer({["Function"] = "Penetrate",["Creator"] = Creator,["Client"] = Creator,["Hit"] = hitPart,["HitPos"] = hitPos,["HitSound"] = HitSound,["Color"] = FlashColor,["DecayTime"] = HitSound.TimeLength,["HitCal"] = HitCal,["MinP"] = Settings.TertiaryGunMinPen,["MaxP"] = Settings.TertiaryGunMaxPen,["MinD"] = Settings.TertiaryGunMinDam,["MaxD"] = Settings.TertiaryGunMaxDam,["CurrentDamage"] = 0,["IsDestroyed"] = true,["CanNotif"] = true,["ToolName"] = Settings.TertiaryGunName})
						else
						Event:FireServer({["Function"] = "Penetrate",["Creator"] = Creator,["Client"] = Creator,["Hit"] = hitPart,["HitPos"] = hitPos,["HitSound"] = HitSound,["Color"] = FlashColor,["DecayTime"] = HitSound.TimeLength,["HitCal"] = HitCal,["MinP"] = Settings.TertiaryGunMinPen,["MaxP"] = Settings.TertiaryGunMaxPen,["MinD"] = Settings.TertiaryGunMinDam,["MaxD"] = Settings.TertiaryGunMaxDam,["CurrentDamage"] = 0,["IsDestroyed"] = false,["CanNotif"] = false,["ToolName"] = Settings.TertiaryGunName})
						end
					end
				elseif hitPart:findFirstChild("MM").Value > math.random(Settings.TertiaryGunMinPen,Settings.TertiaryGunMaxPen) then
					--print("Shell Bounced")					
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
					Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = hum,["CurrentDamage"] = DealingDamage,["HeadShot"] = false,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
					end					
				end
			end	
		elseif hit.Name == "Head" then
			local player = game.Players:playerFromCharacter(hit.Parent)
			if player and Creator == game.Players.LocalPlayer then
				if player.TeamColor ~= game.Players.LocalPlayer.TeamColor then 
				local hum = hit.Parent:findFirstChild("Humanoid");
					if hum.Health >0 then
						Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = hum,["CurrentDamage"] = DealingDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
					end					
				end
			end				
		elseif hit.Parent.Name == "Face" then
			local player = game.Players:playerFromCharacter(hit.Parent.Parent)
			if player and Creator == game.Players.LocalPlayer then
				if player.TeamColor ~= game.Players.LocalPlayer.TeamColor then 
				local hum = hit.Parent.Parent:findFirstChild("Humanoid");
					if hum.Health >0 then
					Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = hum,["CurrentDamage"] = DealingDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
					end					
				end
			end		
		elseif hit.Parent.ClassName == "Tool" then
			local player = game.Players:playerFromCharacter(hit.Parent.Parent)
			if player and Creator == game.Players.LocalPlayer then
				if player.TeamColor ~= game.Players.LocalPlayer.TeamColor then 
				local hum = hit.Parent.Parent:findFirstChild("Humanoid");
					if hum.Health >0 then
					Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = hum,["CurrentDamage"] = DealingDamage,["HeadShot"] = false,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
					end	
				end									
			end
		elseif hit.Name == "HDPart" and Creator == game.Players.LocalPlayer then
			--print("HDPart hit")
			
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
	if Creator == game.Players.LocalPlayer and Settings.TertiaryGunShrapnel == true then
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
					--print("Hit:"..hit.Name.."/Dist:"..distance)
					if hit.parent == character or (hit==head or hit==torso or hit==rightarm
				or hit==leftarm or hit==rightleg or hit==leftleg or hit==RootPart)  then
						human = hit.Parent:findFirstChild("Humanoid")
						human2 = hit.Parent.Parent:findFirstChild("Humanoid")
						if human then
--							--print("Distance from "..character.Name.." = "..distance)
							if distance <= 2*Radius then
								local player = game.Players:playerFromCharacter(human.Parent)
								if human.Health >0 then
									if player then
									local CurrentDamage = 100-(distance-Radius)*(100/Radius)
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
									--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
								--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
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
					--print("Hit:"..hit.Name.."/Dist:"..distance)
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
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
									--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
								--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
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
					--print("Hit:"..hit.Name.."/Dist:"..distance)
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
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
									--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
								--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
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
					--print("Hit:"..hit.Name.."/Dist:"..distance)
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
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
									--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
								--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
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
					--print("Hit:"..hit.Name.."/Dist:"..distance)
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
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
									--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
								--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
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
					--print("Hit:"..hit.Name.."/Dist:"..distance)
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
									Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
									--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
									end
								end										
							end
						elseif human2 then
							local player = game.Players:playerFromCharacter(human2.Parent)
							if human2.Health >0 then
								if player then
								local CurrentDamage = 100-(distance-Radius)*(100/Radius)
								Event:FireServer({["Function"] = "Hurt",["Creator"] = Creator,["Client"] = Creator,["Victim"] = human,["CurrentDamage"] = CurrentDamage,["HeadShot"] = true,["IsDead"] = false,["ToolName"] = Settings.TertiaryGunName})
								--print("Damage:"..(100-(distance-Radius)*(100/Radius)).."/Dist:"..distance)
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
		--Round:remove()
		--TracerImage.Enabled = false
		--TracerBeam.Enabled = false
		PL.Enabled = false
		game.Debris:AddItem(Round,0.1)
		game.Debris:AddItem(script,10)
		break
	end
game:GetService("RunService").RenderStepped:wait()
end
			
if Round then
	--TracerImage.Enabled = false
	--TracerBeam.Enabled = false
	PL.Enabled = false
	game.Debris:AddItem(Round,0.1)
	game.Debris:AddItem(script,10)
end
