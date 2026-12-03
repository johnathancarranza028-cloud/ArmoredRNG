return function(S, X)
	local K = require(script.Parent.CutsceneKit)(S, X, 7)
	local O = S.O
	S.light({ ClockTime = 13, Brightness = 2.4, Ambient = Color3.fromRGB(130,130,130), OutdoorAmbient = Color3.fromRGB(170,170,170), FogStart = 400, FogEnd = 3000 })
	K.ground(Color3.fromRGB(120, 124, 100))
	S.groundAt = function() return O.Y end
	local Ts = {}
	for i, id in _G.__bench or {} do
		local p = O + Vector3.new((i - 1) * 16, 0, 0)
		local T = S.tank(id, _G.__side and CFrame.lookAt(p, p + Vector3.new(-1, 0, 0)) or CFrame.lookAt(p, p + Vector3.new(0, 0, -1)))
		if T then Ts[i] = T end
	end
	_G.__fx = { K = K, S = S, Ts = Ts, O = O }
	S.camCF = CFrame.new(O + Vector3.new(0, 6, 20))
	S.unblack(0.1)
	S.every(function() if _G.__cam then S.camCF = _G.__cam end end)
	while not _G.__fxEnd do S.wait(0.1) end
	_G.__fxEnd = nil
end
