-- NEUBAUFAHRZEUG - "Norway, April 1940": a ~30 second battle film (CutsceneBattle). A real place, date and enemy.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 75, Card = { "GUDBRANDSDAL, NORWAY", "April 1940" }, End = { "Five Neubaufahrzeug were built.", "Three went to Norway - their only campaign." }, Env = "village", First = { Cal = 40, Id = "Gun" }, Hero = "NbFz", Lines = { first = "Gun at the end of the street. Feuer!", go = "Forward - all three turrets, fire!", hit = "Anti-tank gun! It glanced off!", second = "Machine gun in the house, right!", smash = "Through the fence!" }, Look = "winter_forest", Second = { Id = "Building" }, Seed = 1940, Snow = true })
end
