-- ArmourServer — puts the active area's enemy armour on the field (AreaDefs.Armour) whenever the campaign
-- arrives somewhere new, and hands out a front's free tank (Leningrad: a T-26). The tutorial area places
-- its truck and tank itself (TutorialServer).
local ZoneMap = require(game.ReplicatedStorage.Squads.ZoneMap)
local EnemyArmor = require(game.ServerStorage.Combat.EnemyArmor)
local Profiles = require(game.ServerStorage.Profiles)
local function activate()
	task.wait(1.5)   -- AreaServer has moved everyone; EnemyServer garrisons in parallel
	local def = ZoneMap.Def
	if def.Tutorial then
		EnemyArmor.Clear()
	else
		local n = EnemyArmor.DeployArea(def.Armour or {})
		print(string.format("[Armour] %s: %d enemy vehicles deployed", ZoneMap.Area, n))
	end
	Profiles.Arrived(ZoneMap.Area)
end
ZoneMap.Changed:Connect(function() task.spawn(activate) end)
-- players joining later still get the front's free tank
game.Players.PlayerAdded:Connect(function(p)
	p:GetAttributeChangedSignal("ProfileLoaded"):Wait()
	Profiles.Arrived(ZoneMap.Area)
end)
task.spawn(activate)
