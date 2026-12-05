--[[
	AudioMix - the sound mixer behind Settings: one master "Sound effects" slider and a slider per kind of
	sound, each 0-100 %. MenuClient keeps them as attributes on PlayerGui.Garage (Volume, Vol_<Cat>) and saves
	them with the profile.
	  AudioMix.Get(cat)        master x that category (what a sound of that kind should be multiplied by)
	  AudioMix.Tag(sound, cat) marks a sound's category; MenuClient scales every tagged / untagged sound in the
	                           world by it when it appears - unless the script runs its volume itself (Self = true:
	                           TankAudio, SupportClient), when that script multiplies by Get(cat) every time
]]
local Players = game:GetService("Players")
local M = {}
-- { attribute suffix, label in Settings }
M.CATS = {
	{ "Engines", "Tank engines & tracks" },
	{ "Aircraft", "Aircraft engines & flybys" },
	{ "Cannon", "Cannon fire" },
	{ "Bullets", "Machine guns & bullets" },
	{ "Explosions", "Explosions & bombs" },
	{ "Radio", "Camp radio" },
	{ "Voices", "Crew voices" },
}
local garage
local function gui()
	if garage and garage.Parent then return garage end
	local pg = Players.LocalPlayer and Players.LocalPlayer:FindFirstChild("PlayerGui")
	garage = pg and pg:FindFirstChild("Garage")
	return garage
end
function M.Get(cat)
	local g = gui()
	local master = g and g:GetAttribute("Volume")
	master = typeof(master) == "number" and master or 1
	if not cat then return master end
	local c = g and g:GetAttribute("Vol_" .. cat)
	return master * (typeof(c) == "number" and c or 1)
end
function M.Tag(s, cat, self)
	if cat then s:SetAttribute("SndCat", cat) end
	if self then s:SetAttribute("SndSelf", true) end
	return s
end
return M
