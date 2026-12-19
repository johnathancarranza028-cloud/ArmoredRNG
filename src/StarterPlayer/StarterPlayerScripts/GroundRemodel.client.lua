--[[
	GroundRemodel (client) - starts Squads.RoadRibbon for the front this player is on (road and crater remodel
	step 2, Coder, 11 Dec 2026; only fronts with RoadRibbonData are drawn: Normandy for now).
	A/B switch: workspace attribute FidOff_GroundRemodel = true turns the ribbons off (the old road look comes
	back) and false/nil turns them on again, live. House Rules: the attribute must not be left on the place.
	(step 6, 11 Dec 2026) Earth roads (Kursk) get wet: once a second the front's gameplay weather (Squads.FrontLight,
	the same the HUD shows; WeatherOverride pins it) is read; in RAIN or STORM the roads soak over about 40 s
	(RR.SetWet: darker earth, water rising in the ruts), in anything else they dry over about 150 s.
]]
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RR = require(game.ReplicatedStorage:WaitForChild("Squads"):WaitForChild("RoadRibbon"))
local player = Players.LocalPlayer
local current
local gen = 0

local function refresh()
	local want = player:GetAttribute("Area")
	if workspace:GetAttribute("FidOff_GroundRemodel") then want = nil end
	if want == current then return end
	if current then RR.Stop() end
	current = want
	gen += 1
	if not want then return end
	local my = gen
	task.spawn(function()
		local areas = workspace:WaitForChild("Areas", 30)
		local area = areas and areas:WaitForChild(want, 30)
		if not area or gen ~= my then return end
		area:WaitForChild("Ground", 30)
		if gen ~= my then return end
		local ok, msg = RR.Start(want)
		if RunService:IsStudio() and ok then
			print("[GroundRemodel] " .. want .. ": " .. tostring(msg))
			print("[GroundRemodel] order (road:s+view): " .. tostring(RR.Stats.OrderText) .. " | views: " .. tostring(RR.Stats.Views))
			-- (13 Dec 2026: the crater shapes made meanwhile, for the bake-order check; CM.Stats2 can be read at any time)
			local okC, CM = pcall(require, game.ReplicatedStorage.Squads.CraterMesh)
			local s = okC and CM.Stats2
			if s then
				print(string.format("[GroundRemodel] crater shapes: %d made, %d reused, %d failed, %d budget refusals, %d skipped, queue wait %.0f ms (max %.0f)",
					s.Made, s.Reused, s.Failed, s.Budget or 0, s.Skipped or 0, s.WaitMs or 0, s.WaitMaxMs or 0))
			end
		end
	end)
end

-- the earth roads' wetness
local FL = require(game.ReplicatedStorage.Squads:WaitForChild("FrontLight"))
local WET_IN, WET_OUT = 1 / 40, 1 / 150
task.spawn(function()
	local wet, shown, front = nil, -1, nil
	while true do
		task.wait(1)
		if RR.Active and RR.Style == "Earth" then
			if RR.Front ~= front then front = RR.Front; wet = nil; shown = -1 end
			local ok, w = pcall(function()
				local fid, row = FL.FrontOf(player:GetAttribute("Area"), player:GetAttribute("Campaign"))
				return fid and FL.Gameplay(fid, nil, row)
			end)
			local target = (ok and w and (w.Class == "RAIN" or w.Class == "STORM")) and 1 or 0
			if wet == nil then wet = target         -- (arriving: the roads are as the weather has left them)
			elseif target > wet then wet = math.min(target, wet + WET_IN)
			else wet = math.max(target, wet - WET_OUT) end
			if math.abs(wet - shown) >= 0.02 or ((wet == 0 or wet == 1) and wet ~= shown) then
				shown = wet
				RR.SetWet(wet)
			end
		else
			front = nil
		end
	end
end)

player:GetAttributeChangedSignal("Area"):Connect(refresh)
workspace:GetAttributeChangedSignal("FidOff_GroundRemodel"):Connect(refresh)
refresh()
