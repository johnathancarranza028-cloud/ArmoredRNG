--[[
	MapCraters (session) - lays the map's own craters (ServerStorage.MapCraterData) when this session arrives on a front
	(road and crater remodel step 6, Coder, 11 Dec 2026; Kursk first). Each is an ordinary crater record
	(Destruction.D.Crater, Map = true) in this player's Junk folder, so every client builds it as the battle craters
	are built (CraterClient: the CraterShape mesh in the front's palette, the slab or terrain dug under the bowl) and
	the server's crater grid knows it (Ground: tanks dip and crawl; CraterUse: infantry cover, 250 kg hull-down).
	Left with the area (AreaStage drops this player's Junk folder) and laid again on the next arrival.
	A/B switch: workspace attribute FidOff_MapCraters = true takes them away (live); nil/false lays them again.
	Required by Destruction (deferred, after it has loaded).
]]
local Kit = require(script.Parent.Kit)
local ZoneMap = require(script.Parent.ZoneMap)
local D = require(script.Parent.Destruction)
local CS = require(game.ReplicatedStorage.Squads.CraterShape)
local M = {}

local function data(front)
	local mod = game.ServerStorage:FindFirstChild("MapCraterData")
	local ok, all = pcall(require, mod)
	if not (ok and all) then return nil end
	return all, all[front]
end

function M.Clear()
	for _, m in D.MapCraterList do if m.Parent then m:Destroy() end end
	table.clear(D.MapCraterList)
end

local laid = 0
function M.Lay()
	M.Clear()
	if workspace:GetAttribute("FidOff_MapCraters") then return 0 end
	-- (13 Dec 2026) a front fought on another front's map (UKAlamein on Tunisia) has its own list when MapCraterData
	-- has one, and its own palette and soil (Destruction.FrontKey); else the map's
	local front = ZoneMap.Area
	local all, list = data(front)
	local key = D.FrontKey and D.FrontKey() or front
	if all and key ~= front and all[key] then list = all[key] end
	if not list then return 0 end
	local area = Kit.AreaFolder()
	local ground = area and area:FindFirstChild("Ground")
	if not ground then return 0 end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { ground, workspace.Terrain }
	local n = 0
	for i, e in list do
		local code = all.ROUNDS[e[3]]
		if code then
			local h = workspace:Raycast(Vector3.new(e[1], 60, e[2]), Vector3.new(0, -120, 0), rp)
			if h and h.Normal.Y > 0.5 then
				local mat = h.Instance:IsA("Terrain") and h.Material or nil
				local s = CS.size(code.Round, CS.SoilFor(key, mat or h.Instance.Material))
				-- the shell's line, with a little scatter that is the same every time
				-- (MapCraterData.YAW_FRONT: a front where the player is the German side turns the lines round, 13 Dec 2026)
				local yaws = (all.YAW_FRONT and (all.YAW_FRONT[key] or all.YAW_FRONT[front])) or all.YAW
				local yaw = e[4] or (((yaws[code.Side] or all.YAW[code.Side]) or 0) + ((i * 37) % 41 - 20))
				local ok = pcall(D.Crater, h.Position, s.R, h.Instance, {
					D = s.D, Kg = code.Round.Kg, Material = mat, Yaw = math.rad(yaw), Map = true, V = (i * 5) % 6 + 1,
				})
				if ok then n += 1 end
			end
		end
	end
	laid = n
	return n
end
function M.Count() return laid end

ZoneMap.OnArrive(function()
	-- (after the arrival's own clean-up: Ground.Clear runs on ZoneMap.Changed, and the new Junk folder is made)
	task.wait(1)
	if Kit.Alive() then M.Lay() end
end)
Kit.Bind(workspace:GetAttributeChangedSignal("FidOff_MapCraters"), function()
	if Kit.Alive() then M.Lay() end
end)

return M
