-- T-34-57 - "Moscow, 1941": a ~30 second battle film (CutsceneBattle). A real place, date and enemy.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 50, Card = { "THE MOZHAISK LINE, MOSCOW", "October 1941" }, End = { "The 'tank hunter': a long 57 mm gun.", "Only a handful were built in 1941 - for the defence of Moscow." }, Env = "forest", First = { Cal = 50, Id = "PzIIIJ1" }, Hero = "T3457", Lines = { first = "Panzer, in the trees. Fire!", go = "Driver, forward!", hit = "Hit on the glacis - it bounced!", second = "Assault gun, right!", smash = "Through the brush - get on its flank!" }, Look = "winter_forest", Second = { Cal = 75, Id = "StuG" }, Seed = 1941, Snow = true })
end
