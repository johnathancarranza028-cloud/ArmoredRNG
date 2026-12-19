--[[
	InputContext — "one button, one action" on a controller (Design Decisions, 5 Dec 2026).
	Each button belongs to the highest context that is active; nothing below it acts on the press:
		Driving  >  Aiming (support targeting / placing)  >  Menu (HQ panel or window, map, factory, pop-ups)  >  Commanding
	  M.Get()            -> "Driving" | "Aiming" | "Menu" | "Commanding"
	  M.Driving()        -> true while in a tank, while a Drive request is on its way, and for a short grace after
	                        leaving one (knocked out or climbed out): a press meant for the tank never falls through
	                        to the platoon. (RT pressed to fire just as the tank was lost used to toggle AUTO.)
	  M.DriveRequested() -> call when the client asks to climb into a tank
	TankDriver, SquadClient, MenuClient, PlayerBoard and GamepadControls read it. Keyboard, mouse and touch are
	unchanged: only controller presses are routed by context.
]]
local Players = game:GetService("Players")
local player = Players.LocalPlayer

local M = {}
M.GRACE = 1.5          -- seconds after leaving a tank that its buttons still belong to it
local graceUntil, pendingUntil = 0, 0

if player then
	player:GetAttributeChangedSignal("Driving"):Connect(function()
		if player:GetAttribute("Driving") == nil then graceUntil = os.clock() + M.GRACE end
		pendingUntil = 0
	end)
end

function M.DriveRequested() pendingUntil = os.clock() + 1.5 end

function M.Driving()
	if player:GetAttribute("Driving") ~= nil then return true end
	local now = os.clock()
	return now < graceUntil or now < pendingUntil
end

function M.Aiming() return player:GetAttribute("Targeting") == true end

function M.MenuOpen()
	local pg = player:FindFirstChild("PlayerGui")
	if not pg then return false end
	local g = pg:FindFirstChild("Garage")
	if g and (g:GetAttribute("Open") or g:GetAttribute("MenuOpen") or g:GetAttribute("InFactory")) then return true end
	local m = pg:FindFirstChild("SquadMap")
	if m and m:GetAttribute("MapOpen") then return true end
	local f = pg:FindFirstChild("FactoryUI")
	if f and f.Enabled then return true end
	if pg:FindFirstChild("CrateCinematic") then return true end
	for _, s in pg:GetChildren() do
		if s:IsA("ScreenGui") and s.Enabled and s:GetAttribute("PadCursor") and #s:GetChildren() > 0 then return true end
	end
	return false
end

function M.Get()
	if M.Driving() then return "Driving" end
	if M.Aiming() then return "Aiming" end
	if M.MenuOpen() then return "Menu" end
	return "Commanding"
end

return M
