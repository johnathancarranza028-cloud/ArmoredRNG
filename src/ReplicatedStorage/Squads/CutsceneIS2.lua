--[[
	IS-2 - Belorussia, June 1944 (Operation Bagration). A Tiger E fires on the IS-2 from a wood's edge and misses;
	the IS-2's turret swings round, the camera pushes into the 122 mm D-25T's muzzle, and the BR-471 armour-piercing
	round crosses the meadow in slow motion to the Tiger. (CutsceneDuel builds and films it.)
	BR-471: 122 mm AP shot, 25 kg, ~800 m/s from the D-25T. (The old Berlin film is in ServerStorage.CutsceneBackups.)
]]
return function(S, X)
	return require(script.Parent.CutsceneDuel)(S, X, {
		Seed = 1944, Hero = "IS2", HeroCal = 122, Foe = "TigerE", FoeCal = 88,
		Place = { "BELORUSSIA", "June 1944" }, Look = "summer", Church = "spire",
		Shell = { Name = "BR-471", Type = "AP SHELL", Cal = "122 MM", Mass = "25 KG (55 LB)", Vel = "800 M/S",
			Body = Color3.fromRGB(32, 32, 34), Band = Color3.fromRGB(200, 160, 70), Band2 = Color3.fromRGB(226, 222, 210), BoreK = 0.55 },
	})
end
