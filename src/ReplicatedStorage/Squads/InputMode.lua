--[[
	InputMode — which device the player is on and where they are "pointing".
	  M.Platform()  -> "Console" (PlayStation / Xbox: 10-foot UI), "Mobile", or "PC"
	  M.Gamepad()   -> true while the last input came from a controller (always on console)
	  M.Ray(len)    -> world ray from the mouse, or from the screen-centre crosshair on a controller
	  M.Changed     -> fires (gamepad:boolean) when the player switches device
	  M.Device()    -> "PlayStation", "Xbox", "PC" or "Mobile" (what they're playing on; logged by the server)
	  M.Pad("A")    -> the button's name on this controller: Xbox A/B/X/Y/LB/RB/View, PlayStation Cross/Circle/...
	  M.Hint(kb, pad) -> "[G]" on PC, "[R1]" / "[RB]" on a controller, "" on a phone
	The local player carries attributes Platform, Device and InputMode ("Gamepad" / "Touch" / "KeyboardMouse").
	UI tagged "KeyHint" (attributes HintBase, HintKB, HintPad, HintSep) is relabelled by GamepadControls.
]]
local UIS = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local M = {}
M.CROSS_Y = 0.4   -- crosshair height (fraction of the screen)
local changed = Instance.new("BindableEvent")
M.Changed = changed.Event

function M.Platform()
	if GuiService:IsTenFootInterface() then return "Console" end
	if UIS.TouchEnabled and not UIS.KeyboardEnabled and not UIS.MouseEnabled then return "Mobile" end
	return "PC"
end

local PAD = {}
for i = 1, 8 do PAD[Enum.UserInputType["Gamepad" .. i]] = true end
local function modeOf(t)
	if PAD[t] then return "Gamepad" end
	if t == Enum.UserInputType.Touch then return "Touch" end
	if t == Enum.UserInputType.Keyboard or t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2
		or t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.MouseWheel then return "KeyboardMouse" end
	return nil
end

local mode = M.Platform() == "Console" and "Gamepad" or (modeOf(UIS:GetLastInputType()) or (M.Platform() == "Mobile" and "Touch" or "KeyboardMouse"))
function M.Mode() return mode end
function M.Gamepad() return mode == "Gamepad" end

-- which console: Roblox names the bottom face button "ButtonCross" on a PlayStation pad, "ButtonA" on Xbox
local padBrand
local function brand()
	if padBrand then return padBrand end
	local ok, s = pcall(function() return UIS:GetStringForKeyCode(Enum.KeyCode.ButtonA) end)
	if ok and type(s) == "string" and s ~= "" then
		if s:find("Cross") then padBrand = "PlayStation" elseif s:find("ButtonA") or s == "A" then padBrand = "Xbox" end
	end
	return padBrand
end
function M.Device()
	local p = M.Platform()
	if p == "Console" then return brand() or "Xbox" end
	return p
end
-- the controller in hand (a PlayStation pad on a PC shows PlayStation buttons too)
function M.PadBrand() return brand() or (M.Device() == "PlayStation" and "PlayStation" or "Xbox") end
local PS = { A = "Cross", B = "Circle", X = "Square", Y = "Triangle", LB = "L1", RB = "R1", LT = "L2", RT = "R2", View = "Create", Menu = "Options" }
function M.Pad(name) return M.PadBrand() == "PlayStation" and (PS[name] or name) or name end
function M.Hint(kb, pad)
	if mode == "Gamepad" then return pad and ("[" .. M.Pad(pad) .. "]") or "" end
	if mode == "Touch" then return "" end
	return kb and ("[" .. kb .. "]") or ""
end

local function publish()
	local p = Players.LocalPlayer
	if p then p:SetAttribute("InputMode", mode); p:SetAttribute("Platform", M.Platform()); p:SetAttribute("Device", M.Device()) end
end
publish()
local function switchTo(m)
	if not m or m == mode then return end
	-- a console never "switches" to keyboard just because a USB keyboard was bumped mid-game
	if M.Platform() == "Console" and m == "KeyboardMouse" then return end
	mode = m
	publish()
	changed:Fire(mode == "Gamepad")
end
UIS.GamepadConnected:Connect(function() padBrand = nil; brand(); publish(); changed:Fire(mode == "Gamepad") end)
UIS.InputBegan:Connect(function(input)
	if M.IsPad(input) then if not padBrand then brand() end switchTo("Gamepad")
	elseif input.UserInputType == Enum.UserInputType.Keyboard then switchTo("KeyboardMouse") end
end)
-- moving a stick counts too (a player who only steers never presses a face button)
UIS.InputChanged:Connect(function(input)
	if PAD[input.UserInputType] and (input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2) and input.Position.Magnitude > 0.35 then
		if not padBrand then brand() end
		switchTo("Gamepad")
	end
end)
-- a controller already plugged in at launch with nothing else used yet
task.defer(function()
	local ok, pads = pcall(function() return UIS:GetConnectedGamepads() end)
	if ok and #pads > 0 and (not UIS.MouseEnabled or modeOf(UIS:GetLastInputType()) == "Gamepad") then switchTo("Gamepad") end
end)
UIS.LastInputTypeChanged:Connect(function(t)
	if t == Enum.UserInputType.Keyboard then return end   -- (decided per key above: some keys are controller buttons)
	switchTo(modeOf(t))
end)


-- the screen point being aimed at, in viewport pixels (the crosshair is the viewport centre)
function M.ViewportPoint()
	local cam = workspace.CurrentCamera
	-- (a bit above centre so your own character's head doesn't sit on it)
	if mode == "Gamepad" then return Vector2.new(cam.ViewportSize.X * 0.5, cam.ViewportSize.Y * M.CROSS_Y) end
	return UIS:GetMouseLocation()
end
function M.Ray()
	local p = M.ViewportPoint()
	return workspace.CurrentCamera:ViewportPointToRay(p.X, p.Y)
end

-- true for the face buttons etc. of any controller
local PAD_KEYS = {}
for _, k in Enum.KeyCode:GetEnumItems() do if k.Name:match("^Button[A-Z]") or k.Name:match("^DPad") or k.Name:match("^Thumbstick") then PAD_KEYS[k] = true end end
function M.IsPad(input) return PAD[input.UserInputType] == true or PAD_KEYS[input.KeyCode] == true end

return M
