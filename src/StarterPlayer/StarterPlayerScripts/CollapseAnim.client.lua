-- plays building collapses locally (smooth at the client's frame rate); the server sets the final pose
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local P = require(RS:WaitForChild("CollapsePose"))
RS:WaitForChild("CollapseAnim").OnClientEvent:Connect(function(list, cf0, per, spec)
	local n = spec.N
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local t = os.clock() - t0
		local f = P.ease(spec, t)
		local ps, cfs = {}, {}
		for i = 1, n do
			local p = list[i]
			if p and p.Parent and cf0[i] then
				table.insert(ps, p); table.insert(cfs, P.pose(spec, per[i] or 0, cf0[i], f))
			end
		end
		if #ps > 0 then workspace:BulkMoveTo(ps, cfs, Enum.BulkMoveMode.FireCFrameChanged) end
		if t >= spec.T then conn:Disconnect() end
	end)
end)
