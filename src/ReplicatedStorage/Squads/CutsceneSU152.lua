-- SU-152 - "Kursk, 1943": a ~30 second battle film (CutsceneBattle). A real place, date and enemy.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 152, Card = { "PROKHOROVKA, KURSK", "July 1943" }, End = { "'Zveroboy' - the beast-killer.", "No German tank could take a 152 mm shell." }, Env = "field", First = { Cal = 88, Id = "Tiger" }, Hero = "SU152", Lines = { first = "Tiger, twelve o'clock. Fire!", go = "Forward!", hit = "Tiger! It hit the mantlet - we're alright!", second = "Panther - right, in the corner of the hedge!", smash = "Get on its flank!" }, Look = "summer", Second = { Cal = 75, Id = "Panther" }, Seed = 1943, Wheat = true })
end
