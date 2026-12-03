-- TIGER (P) - "The Porsche Tiger": a ~30 second battle film (CutsceneBattle). A real place, date and enemy.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 88, Card = { "TARNOPOL, UKRAINE", "April 1944" }, End = { "Almost every Porsche Tiger was rebuilt as a Ferdinand.", "One fought on as a tank - the command tank of s.Pz.Jg.Abt. 653." }, Env = "village", First = { Cal = 85, Id = "T3485" }, Hero = "TigerP", Lines = { first = "T-34, twelve o'clock. Feuer!", go = "Fahrer, marsch! Keep going!", hit = "Treffer - abgeprallt! It bounced!", second = "Another T-34 - right, by the barn!", smash = "Through the fence - ram it!" }, Look = "spring_mud", Second = { Cal = 76, Id = "T34_1943" }, Seed = 1944 })
end
