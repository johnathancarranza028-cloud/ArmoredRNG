-- Dev tool: plays a legendary cutscene in a playtest and freezes it at given times so frames can be inspected.
-- (Client) local St = require(game.ReplicatedStorage.CutsceneStepper); St.Run("BM13", {4, 10}); St.Next(1)
-- Copied to ReplicatedStorage only while testing; not used by the game.
local M = {}
function M.Run(id, points)
	local player = game.Players.LocalPlayer
	_G.CSPEED = 1; _G.CSLOG = {}; _G.CSPOINTS = points; _G.CSFROZEN = nil; _G.CSDONE = false
	task.spawn(function()
		local CS = require(game.ReplicatedStorage.Squads.LegendaryCutscenes)
		local cam = workspace.CurrentCamera
		local sgui = Instance.new("ScreenGui"); sgui.Name = "CutscenePreview"; sgui.IgnoreGuiInset = true; sgui.DisplayOrder = 50; sgui.Parent = player.PlayerGui
		local fade = Instance.new("Frame"); fade.Size = UDim2.fromScale(1, 1); fade.BackgroundColor3 = Color3.new(0, 0, 0); fade.BorderSizePixel = 0; fade.ZIndex = 50; fade.Parent = sgui
		local hidden = {}
		for _, g in player.PlayerGui:GetChildren() do if g:IsA("ScreenGui") and g ~= sgui and g.Enabled then g.Enabled = false; table.insert(hidden, g) end end
		local t, pi = 0, 1
		local conn = game:GetService("RunService").RenderStepped:Connect(function(dt)
			cam.CameraType = Enum.CameraType.Scriptable
			t += dt * (_G.CSPEED or 1)
			local p = _G.CSPOINTS[pi]
			if p and t >= p and _G.CSPEED ~= 0 then _G.CSPEED = 0; _G.CSFROZEN = pi; pi += 1 end
			_G.CST = t
		end)
		local ok, err = pcall(CS.Play, id, { Cam = cam, Fade = fade, Volume = 0.2, Speed = function() return _G.CSPEED or 1 end, Character = player.Character })
		conn:Disconnect(); table.insert(_G.CSLOG, tostring(ok) .. " " .. tostring(err)); sgui:Destroy()
		for _, g in hidden do if g.Parent then g.Enabled = true end end
		cam.CameraType = Enum.CameraType.Custom
		_G.CSDONE = true
	end)
end
function M.Next(i)
	_G.CSPEED = 1
	local w = 0
	while _G.CSFROZEN ~= i and w < 90 and not _G.CSDONE do task.wait(0.2); w += 0.2 end
	return tostring(_G.CSFROZEN) .. " t=" .. string.format("%.1f", _G.CST or -1) .. (_G.CSDONE and " DONE" or "")
end
function M.Finish()
	_G.CSPOINTS = {}; _G.CSPEED = 1
	local w = 0
	while not _G.CSDONE and w < 120 do task.wait(0.25); w += 0.25 end
	return table.concat(_G.CSLOG or {}, ";")
end
return M
