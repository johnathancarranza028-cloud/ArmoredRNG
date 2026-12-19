--[[
	TIGER - the Kursk salient, July 1943. A T-34 fires on the Tiger from a wood's edge and misses; the Tiger's turret
	swings round, the camera pushes into the 88 mm KwK 36's muzzle, and the Pzgr. 39 armour-piercing round crosses
	the meadow in slow motion to the T-34. (CutsceneDuel builds and films it; the old "Over the hill" film is still
	in LegendaryCutscenes as Scenes.Tiger, overridden by this module through CutsceneIndex.)
	Pzgr. 39: 88 mm APCBC-HE, 10.2 kg, 773 m/s from the KwK 36 L/56.
]]
return function(S, X)
	return require(script.Parent.CutsceneDuel)(S, X, {
		Seed = 1943, Hero = "Tiger", HeroCal = 88, Foe = "T34_1943", FoeCal = 76,
		Place = { "KURSK SALIENT", "July 1943" }, Look = "golden", Church = "onion",
		Shell = { Name = "PZGR. 39", Type = "APCBC-HE SHELL", Cal = "88 MM", Mass = "10.2 KG (22.5 LB)", Vel = "773 M/S",
			Body = Color3.fromRGB(30, 30, 30), Band = Color3.fromRGB(176, 40, 32), Band2 = Color3.fromRGB(220, 216, 204), BoreK = 0.5 },
	})
end
