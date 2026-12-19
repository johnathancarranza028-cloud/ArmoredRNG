wait(5)
local Seat = script.Parent
local PlaneTool = Seat.Aircraft
local PlaneMain = Seat.Parent.Parent
local Vehicle = PlaneMain
local Crashed = PlaneMain.Crashed
local Origin = PlaneMain.Origin
local Player = nil

Seat.Aircraft.SeatFinder.Value = Seat

function UpdateOwner(target,owner,bool)
	local list = target:GetChildren()
	for i = 1, #list do		
		if (list[i].className == "Part" or list[i].className == "VehicleSeat" or list[i].className == "WedgePart" or list[i].className == "UnionOperation" or list[i].className == "MeshPart" or list[i].className == "CornerWedgePart") then --If its a brick
			if bool == true and list[i].Anchored == false then
				list[i]:SetNetworkOwner(owner)
			else
				list[i]:SetNetworkOwnershipAuto()
			end		
		elseif list[i].className == "Model" then --weld other models, except the gun
			UpdateOwner(list[i],owner,bool)
		end
	end
end

function GivePlaneTool(Child)
		if Child.Name == "SeatWeld" then
		Player = game.Players:GetPlayerFromCharacter(Child.Part1.Parent)
		if Player then
			UpdateOwner(Vehicle,Player,true)
			
			script.Parent.TankGUI:clone().Parent = Player.PlayerGui;

			
			local tur = Instance.new("ObjectValue")
			tur.Name = "Plane"
			tur.Value = Seat.Parent
			tur.Parent = Player
			
			--PlaneMain.Parent = Player.Character
			Plane = PlaneTool:clone()
			Plane.Parent = Player.Backpack
			--Plane.Main.Disabled = false
		end
	end
end

function RemovePlaneTool(Child)
	if Child.Name == "SeatWeld" then
		if Player and Player.PlayerGui:findFirstChild("NotInGroupGui") then
			Player.PlayerGui["NotInGroupGui"]:Destroy()
		end
		if Plane then
			UpdateOwner(Vehicle,nil,false)
			
			while Player.PlayerGui:findFirstChild("TankGUI") do
				local gui = Player.PlayerGui:findFirstChild("TankGUI")
				gui.Name = "OldTankGUI"
				gui.MainGUIAnimation.Disabled = true
				gui.MainGUIAnimation2.Disabled = false
				game.Debris:AddItem(gui,1)			
			end
			
			while Player.Backpack:findFirstChild("Aircraft") do
				local Thing = Player.Backpack:findFirstChild("Aircraft")
				Thing:Destroy()
			end
			
			if Player.Character then
				while Player.Character:findFirstChild("Aircraft") do
				local Thing = Player.Character:findFirstChild("Aircraft")
				Thing:Destroy()
				end
			end
			
			while Player:findFirstChild("Plane") do
				local Thing = Player:findFirstChild("Plane")
				Thing:Destroy()
			end
			
			wait(0.01)
			
			if Player.Character.Humanoid.Health <= 0 then
				--PlaneMain:BreakJoints()
				Crashed.Value = true
				--delay(5,function() PlaneMain:Destroy() end)
			elseif Player.Character.Humanoid.Health > 0 then
				--PlaneMain.Parent = Origin.Value
			end
		end
	end
end
Seat.ChildAdded:connect(GivePlaneTool)
Seat.ChildRemoved:connect(RemovePlaneTool)