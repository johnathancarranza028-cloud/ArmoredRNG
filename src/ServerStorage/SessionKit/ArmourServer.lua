-- ArmourServer (session): puts this player's enemy armour on the field whenever their campaign arrives
-- somewhere new, and hands out a front's free tank. The tutorial places its own targets (TutorialServer).
local Kit = require(script.Parent.Kit)
local ZoneMap = require(script.Parent.ZoneMap)
local EnemyArmor = require(script.Parent.EnemyArmor)
local Profiles = require(game.ServerStorage.Profiles)
local function activate()
	task.wait(1.5)
	if not Kit.Alive() then return end
	local def = ZoneMap.Def
	if def.Tutorial then
		EnemyArmor.Clear()
	else
		local n = EnemyArmor.DeployArea(def.Armour or {})
		print(string.format("[Armour] %s / %s: %d enemy vehicles deployed", Kit.Player.Name, ZoneMap.Area, n))
	end
	Profiles.Arrived(ZoneMap.Area, Kit.Player)
end
ZoneMap.Changed:Connect(function() task.spawn(activate) end)
task.spawn(activate)
return true
