-- DEV ONLY (delete before saving): drive the cutscenes for review
return function()
	local pl = game.Players.LocalPlayer
	local GAME = { Freecam = 1, AdminPanel = 1, SquadMap = 1, Tutorial = 1, TutorialPointers = 1, Banners = 1, ClockHUD = 1, SupportTargeting = 1, AreaTitle = 1, Garage = 1, FPSCounter = 1, Events = 1, GamepadHUD = 1, FactoryUI = 1, PlayerBoard = 1 }
	_G.__hideUI = function() for _, g in pl.PlayerGui:GetChildren() do if g:IsA("ScreenGui") and GAME[g.Name] then g.Enabled = false end end end
	_G.__hideUI()
	local gui = Instance.new("ScreenGui"); gui.Name = "HarnessFade"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 50; gui.Parent = pl.PlayerGui
	local f = Instance.new("Frame"); f.Size = UDim2.fromScale(1, 1); f.BackgroundTransparency = 1; f.BackgroundColor3 = Color3.new(0, 0, 0); f.Parent = gui
	local CS = require(game.ReplicatedStorage.Squads.LegendaryCutscenes)
	_G.__log = {}
	game:GetService("LogService").MessageOut:Connect(function(m, t) if t ~= Enum.MessageType.MessageOutput and not m:find("Rate") then table.insert(_G.__log, m:sub(1, 300)) end end)
	_G.__spd = 1
	_G.__freeze = function(on) local set = workspace:FindFirstChild("LegendarySet") if set then for _, e in set:GetDescendants() do if e:IsA("ParticleEmitter") then e.TimeScale = on and 0 or 1 end end end _G.__spd = on and 0.001 or 1 end
	_G.__st = 0
	_G.__stc = game:GetService("RunService").RenderStepped:Connect(function(dt) _G.__st = (_G.__st or 0) + dt * (_G.__spd or 1) end)
	_G.__run = function(id) _G.__done = nil _G.__st = 0 task.spawn(function() local ok, e = pcall(CS.Play, id, { Cam = workspace.CurrentCamera, Fade = f, Character = pl.Character, Speed = function() return _G.__spd end }) if not ok then table.insert(_G.__log, "PLAYERR " .. tostring(e)) end _G.__done = id end) end
	_G.__at = function(t) _G.__freeze(false) local t0 = os.clock() while _G.__st < t and not _G.__done and os.clock() - t0 < 25 do task.wait() end _G.__freeze(true) _G.__hideUI() return table.concat(_G.__log, "|") end
	_G.__skip = function() _G.__freeze(false) _G.__spd = 25 local t0 = os.clock() while not _G.__done and os.clock() - t0 < 20 do task.wait() end _G.__spd = 1 end
end
