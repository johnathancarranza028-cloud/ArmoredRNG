-- ArmourServer (session): puts this player's enemy armour on the field whenever their campaign arrives
-- somewhere new, and hands out a front's free tank. The tutorial places its own targets (TutorialServer).
local Kit = require(script.Parent.Kit)
local ZoneMap = require(script.Parent.ZoneMap)
local EnemyArmor = require(script.Parent.EnemyArmor)
local Profiles = require(game.ServerStorage.Profiles)
-- (the Vienna recon report is gone - owner, 5 Dec 2026: spotting shows the enemy instead, through cover)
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
-- (once per arrival: it used to run at load and again on AreaServer's start-up Changed - two deploys)
ZoneMap.OnArrive(activate)
return true
