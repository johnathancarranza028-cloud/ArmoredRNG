--[[
	ConsolePerf - lighter graphics on PlayStation / Xbox only (PC and mobile keep the full look).
	Consoles are capped at 60 FPS and the big fronts (25,000+ parts, dozens of lights, weather) pulled a PS5
	down to ~49. On a console only:
	  • small parts (crates, rubble, rivets, fittings, under 1.5 studs) stop casting shadows - the buildings,
	    tanks and terrain still do
	  • lamps, fires and flares light things up without throwing their own shadows
	  • the full-screen depth-of-field blur and sun rays are off (the bloom, haze and colour grade stay)
	  • weather (snow, ash, dust, rain) falls at 40% of the PC rate
	Test in Studio: set workspace attribute ForceConsolePerf = true before pressing Play.
]]
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local console = false
pcall(function() console = GuiService:IsTenFootInterface() end)
if workspace:GetAttribute("ForceConsolePerf") then console = true end
if not console then return end
workspace:SetAttribute("ConsolePerfActive", true)

local SMALL = 1.5
local function trim(d)
	if d:IsA("BasePart") then
		if d.CastShadow then
			local s = d.Size
			if math.max(s.X, s.Y, s.Z) < SMALL then d.CastShadow = false end
		end
	elseif d:IsA("PointLight") or d:IsA("SpotLight") or d:IsA("SurfaceLight") then
		d.Shadows = false
	elseif d:IsA("ParticleEmitter") and d.Parent and d.Parent.Name == "WeatherBox" and not d:GetAttribute("ConsoleRate") then
		d:SetAttribute("ConsoleRate", true)
		d.Rate = d.Rate * 0.4
	end
end

-- what's already streamed in, a chunk at a time (no hitch on join), then everything that streams in later
local queue = {}
workspace.DescendantAdded:Connect(function(d) table.insert(queue, d) end)
task.spawn(function()
	local all = workspace:GetDescendants()
	for i = 1, #all, 3000 do
		for k = i, math.min(i + 2999, #all) do trim(all[k]) end
		task.wait()
	end
end)
RunService.Heartbeat:Connect(function()
	if #queue == 0 then return end
	local n = math.min(#queue, 2000)
	for i = 1, n do local d = queue[i]; if d.Parent then trim(d) end end
	if n == #queue then table.clear(queue) else queue = table.move(queue, n + 1, #queue, 1, {}) end
end)

-- full-screen post effects: the blur and sun rays stay off (fronts and scripts switch them back on)
local function post()
	for _, e in Lighting:GetChildren() do
		if (e:IsA("DepthOfFieldEffect") or e:IsA("SunRaysEffect")) and e.Enabled then e.Enabled = false end
	end
end
post()
Lighting.ChildAdded:Connect(function() task.defer(post) end)
task.spawn(function() while true do task.wait(2); post() end end)
