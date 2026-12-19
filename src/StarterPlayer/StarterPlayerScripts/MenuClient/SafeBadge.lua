--[=[
	SafeBadge - when the HUD's "SAFE ZONE · BASE CAMP" badge shows (bug batch 2, 10 Dec 2026). MenuClient is at
	Roblox's size limit, so the rule lives here.
	  SafeBadge.Show(charAtBase) -> boolean   charAtBase = MenuClient's atBase(): the character is in the camp
	* It used to follow only the player's character, which stays in the camp while the platoon fights: the badge
	  said SAFE ZONE while the tank you were driving was under fire out in the field.
	* Now it follows the tank, the way the rest of the HUD decides where you are (ThreatHUD's driven tank,
	  TankDriver): driving -> that tank's own Safe attribute (the server's InSafe: guns silent, can't be hit).
	  On foot in the camp -> shown only while every tank still in the fight is in the camp too; once any of them
	  is out you are commanding a platoon in the field, so the badge hides. Knocked-out tanks don't count.
	* The AtBase attribute (platoon changes, the tutorial) still follows the character, as the server's
	  Profiles.AtBase does.
]=]
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local M = {}

local function myFolder()
	local sq = workspace:FindFirstChild("Squads")
	return sq and sq:FindFirstChild(player.Name)
end

function M.Show(charAtBase: boolean): boolean
	local f = myFolder()
	local i = player:GetAttribute("Driving")
	if i then
		local t = f and f:FindFirstChild("Tank_" .. tostring(i))
		return t ~= nil and t:GetAttribute("Safe") == true
	end
	if not charAtBase then return false end
	if f then
		for _, t in f:GetChildren() do
			if t.Name:match("^Tank_%d+$") and t:GetAttribute("State") ~= "Destroyed" and t:GetAttribute("Safe") == false then return false end
		end
	end
	return true
end

return M
