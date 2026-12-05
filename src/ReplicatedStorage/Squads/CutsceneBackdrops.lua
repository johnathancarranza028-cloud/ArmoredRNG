--[[
	CutsceneBackdrops — the far scenery behind the legendary cutscenes (kept out of LegendaryCutscenes, which is at
	Roblox's script size limit). B.<SceneId>(S, rng, A3) builds it on the scene's set.
]]
local B = {}

-- BM-13: the steppe doesn't just stop at the fog - low rolling ridges all round, a village with its onion-domed
-- church on the rise beyond the German base, a windmill, copses of trees on the flanks, a kolkhoz behind the battery,
-- and the front burning along the horizon
function B.BM13(S, rng, A3)
	local O = S.O
	local function gy(x, z) return S.groundAt(O.X + x, O.Z + z) end
	-- the far ring of ridges (terrain, mostly buried so only the gentle crests show)
	for q = 0, 27 do
		local a = q / 28 * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local R = rng:NextNumber(480, 600)
		local r = rng:NextNumber(110, 170)
		S.tBall(O + Vector3.new(math.cos(a) * R, -r + rng:NextNumber(16, 38), math.sin(a) * R), r, Enum.Material.Ground)
	end
	-- the nearer rise the village stands on, beyond the German base
	for q = -4, 4 do
		local r = rng:NextNumber(70, 90)
		S.tBall(O + Vector3.new(q * 62 + rng:NextNumber(-12, 12), -r + rng:NextNumber(14, 22), -480 - rng:NextNumber(0, 30)), r, Enum.Material.Ground)
	end
	-- the village: church, cottages with smoking chimneys, a windmill on the crest
	local vc = Vector2.new(-60, -470)
	S.onionChurch(CFrame.new(O.X + vc.X, gy(vc.X, vc.Y) - 0.3, O.Z + vc.Y) * A3(0, 24, 0), Color3.fromRGB(214, 206, 192), false)
	for q = 1, 14 do
		local x, z = vc.X + rng:NextNumber(-80, 80), vc.Y + rng:NextNumber(-30, 26)
		if (Vector2.new(x, z) - vc).Magnitude > 18 then
			S.house(CFrame.new(O.X + x, gy(x, z) - 0.2, O.Z + z) * A3(0, rng:NextNumber(-25, 25), 0), rng:NextNumber(8, 11), 6.5, 4.2, rng,
				{ Wall = Color3.fromRGB(196, 184, 160):Lerp(Color3.fromRGB(150, 120, 90), rng:NextNumber(0, 0.5)), Roof = Color3.fromRGB(110, 96, 74), RoofMat = Enum.Material.Grass, Smoke = q % 4 == 0 })
		end
	end
	do
		local x, z = 70, -488
		local base = CFrame.new(O.X + x, gy(x, z) - 0.3, O.Z + z) * A3(0, 200, 0)
		S.P("MillBody", Vector3.new(6, 9, 6), base * CFrame.new(0, 4.5, 0), Color3.fromRGB(120, 96, 70), Enum.Material.WoodPlanks)
		S.W("MillRoof", Vector3.new(6.6, 3, 3.3), base * CFrame.new(0, 10.5, -1.65), Color3.fromRGB(90, 76, 58), Enum.Material.WoodPlanks)
		S.W("MillRoof", Vector3.new(6.6, 3, 3.3), base * CFrame.new(0, 10.5, 1.65) * A3(0, 180, 0), Color3.fromRGB(90, 76, 58), Enum.Material.WoodPlanks)
		local hub = base * CFrame.new(0, 8.5, -3.4)
		for q = 0, 3 do
			S.P("Sail", Vector3.new(1.6, 9, 0.15), hub * A3(0, 0, 20 + q * 90) * CFrame.new(0, 4.6, 0), Color3.fromRGB(150, 136, 110), Enum.Material.WoodPlanks)
		end
	end
	-- orchards and trees round the village
	for _ = 1, 26 do
		local x, z = vc.X + rng:NextNumber(-110, 120), vc.Y + rng:NextNumber(-50, 40)
		if (Vector2.new(x, z) - vc).Magnitude > 20 then S.leafTree(Vector3.new(O.X + x, gy(x, z), O.Z + z), rng:NextNumber(10, 16), rng, Color3.fromRGB(84, 96, 46):Lerp(Color3.fromRGB(116, 112, 56), rng:NextNumber())) end
	end
	-- copses of trees on both flanks and a tree line behind the battery
	for _ = 1, 9 do
		local side = rng:NextNumber() < 0.5 and -1 or 1
		local cx, cz = side * rng:NextNumber(150, 300), rng:NextNumber(-260, 120)
		for _ = 1, rng:NextInteger(5, 9) do
			local x, z = cx + rng:NextNumber(-18, 18), cz + rng:NextNumber(-18, 18)
			S.leafTree(Vector3.new(O.X + x, gy(x, z), O.Z + z), rng:NextNumber(12, 18), rng, Color3.fromRGB(92, 104, 52):Lerp(Color3.fromRGB(120, 118, 60), rng:NextNumber()))
		end
	end
	for q = 0, 16 do
		local x, z = -200 + q * 25 + rng:NextNumber(-8, 8), 190 + rng:NextNumber(-14, 14)
		S.leafTree(Vector3.new(O.X + x, gy(x, z), O.Z + z), rng:NextNumber(13, 19), rng, Color3.fromRGB(86, 98, 48):Lerp(Color3.fromRGB(116, 114, 58), rng:NextNumber()))
	end
	-- the kolkhoz the battery drove out of: cottages, a long barn, haystacks
	for q = 0, 3 do
		local x, z = -120 + q * 20 + rng:NextNumber(-4, 4), 150 + rng:NextNumber(-6, 6)
		S.house(CFrame.new(O.X + x, gy(x, z) - 0.2, O.Z + z) * A3(0, 180 + rng:NextNumber(-10, 10), 0), rng:NextNumber(8, 10), 6.5, 4.2, rng,
			{ Wall = Color3.fromRGB(190, 176, 150), Roof = Color3.fromRGB(104, 92, 70), RoofMat = Enum.Material.Grass, Smoke = q == 1 })
	end
	S.house(CFrame.new(O.X + 60, gy(60, 160) - 0.2, O.Z + 160) * A3(0, 180, 0), 26, 9, 5, rng, { Wall = Color3.fromRGB(120, 98, 72), Roof = Color3.fromRGB(96, 84, 66), RoofMat = Enum.Material.Grass })
	for _ = 1, 5 do S.haystack(O + Vector3.new(rng:NextNumber(20, 110), 0, rng:NextNumber(110, 140)), rng, false) end
	-- the war on the horizon: fires and smoke columns beyond the village, the odd flash of a distant gun
	S.distantWar(O + Vector3.new(0, 0, -260), 360, 6, rng, 205, 335)
end

return B
