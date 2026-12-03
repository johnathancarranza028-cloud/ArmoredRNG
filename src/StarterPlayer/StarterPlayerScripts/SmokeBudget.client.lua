--[[
	SmokeBudget - keeps the frame rate up when the battlefield fills with smoke.
	Every smoking wreck, street fire and smoke column on a front (plus the wrecks a battle leaves behind) was
	drawing at once, wherever it was. On this screen only:
	  • lingering smoke and fire (the old Smoke / Fire effects, and particle emitters whose particles live
	    2.5 s or more - not muzzle flashes, impacts or weather) is only drawn within RANGE studs of the camera
	  • and only the nearest few: LEGACY_MAX Smoke/Fire effects and EMIT_MAX emitters (half on a console)
	Anything switched off here comes back by itself when the camera gets close again. Gameplay smoke screens
	still block sight on the server exactly as before; only what is drawn far away changes.
]]
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")

local console = false
pcall(function() console = GuiService:IsTenFootInterface() end)
if workspace:GetAttribute("ForceConsolePerf") then console = true end

local RANGE = console and 320 or 450
local LEGACY_MAX = console and 5 or 10
local EMIT_MAX = console and 16 or 30

local tracked = {}           -- instance -> true
local function lingering(d)
	if d:IsA("Smoke") or d:IsA("Fire") then return true end
	if d:IsA("ParticleEmitter") then
		local p = d.Parent
		if p and (p.Name == "WeatherBox" or p.Name == "SnowEmitter") then return false end
		if d.Name == "SnowEmitter" or d.Name == "Weather" then return false end
		return d.Lifetime.Max >= 2.5
	end
	return false
end
local function consider(d) if lingering(d) then tracked[d] = true end end
for _, d in workspace:GetDescendants() do consider(d) end
workspace.DescendantAdded:Connect(function(d) task.defer(function() if d.Parent then consider(d) end end) end)
workspace.DescendantRemoving:Connect(function(d) tracked[d] = nil end)

local function posOf(d)
	local p = d.Parent
	if not p then return nil end
	if p:IsA("Attachment") then return p.WorldPosition end
	if p:IsA("BasePart") then return p.Position end
	return nil
end
local function setOn(d, on)
	if on then
		if d:GetAttribute("SBOff") then d:SetAttribute("SBOff", nil); d.Enabled = true end
	elseif d.Enabled then
		d:SetAttribute("SBOff", true); d.Enabled = false
		if d:IsA("ParticleEmitter") then d:Clear() end
	end
end

local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.5 then return end
	acc = 0
	local cam = workspace.CurrentCamera
	if not cam then return end
	local eye = cam.CFrame.Position
	local legacy, emit = {}, {}
	for d in tracked do
		if d.Enabled or d:GetAttribute("SBOff") then
			local p = posOf(d)
			if p then
				local dist = (p - eye).Magnitude
				if dist > RANGE then setOn(d, false)
				else table.insert((d:IsA("ParticleEmitter") and emit or legacy), { d, dist }) end
			end
		end
	end
	for _, pair in { { legacy, LEGACY_MAX }, { emit, EMIT_MAX } } do
		local list, max = pair[1], pair[2]
		table.sort(list, function(a, b) return a[2] < b[2] end)
		for i, e in list do setOn(e[1], i <= max) end
	end
end)
