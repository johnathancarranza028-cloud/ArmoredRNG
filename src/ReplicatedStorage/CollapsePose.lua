--[=[
	CollapsePose - how the pieces of a collapsing building move. Shared by the server (which only ever sets the
	final pose) and every client (which plays the motion locally at full frame rate, so it is smooth no matter
	the network). spec.k picks the motion:
	  sag   floors pancake down and lean over (Cave, the falling half of a Split)
	  drop  straight down (Topple's crushed lower floors)
	  tip   drop, then tip over about a hinge (Topple's upper half)
	  rise  rubble heap growing up out of the ground as the walls come down
	per = one number per part (its height above the base, or for rise how deep it starts)
]=]
local P = {}

function P.ease(spec, t)
	local x = math.clamp(t / spec.T, 0, 1)
	if spec.k == "rise" then
		local g = math.clamp((x - (spec.d0 or 0)) / (1 - (spec.d0 or 0)), 0, 1)
		return 1 - (1 - g) ^ 2
	end
	return x * x -- falling things speed up
end

function P.pose(spec, b, c0, f)
	local k = spec.k
	if k == "sag" then
		local dd = math.min(spec.D * f, math.max(0, b - 0.3))
		local r = b / spec.H
		local tilt = CFrame.fromAxisAngle(spec.ax, spec.A * f * r)
		local sway = spec.L * r * spec.H * spec.S * f
		return CFrame.new(c0.Position - Vector3.new(0, dd, 0) + sway) * tilt * c0.Rotation
	elseif k == "drop" then
		return c0 - Vector3.new(0, math.min(spec.D * f, math.max(0, b - 0.3)), 0)
	elseif k == "tip" then
		local fDrop = math.min(1, f * 1.6)
		local fTilt = math.clamp((f - 0.35) / 0.65, 0, 1)
		local down = Vector3.new(0, -spec.D * fDrop, 0)
		local pivot = spec.P + down
		return CFrame.new(pivot) * CFrame.fromAxisAngle(spec.ax, spec.A * fTilt) * CFrame.new(-pivot) * (c0 + down)
	elseif k == "rise" then
		return c0 - Vector3.new(0, b * (1 - f), 0)
	end
	return c0
end

return P
