-- PANTHER II - "What if: the Ardennes": a ~30 second battle film (CutsceneBattle). A clearly-labelled WHAT IF: this vehicle never fought.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 88, Card = { "THE ARDENNES", "December 1944" }, End = { "Only one Panther II hull was finished.", "It survives - with a Panther G turret - in the United States." }, Env = "forest", First = { Cal = 76, Id = "M4A3_76W" }, Hero = "PantherII", Lines = { first = "Sherman, twelve o'clock. Feuer!", go = "Marsch!", hit = "Sherman - abgeprallt!", second = "Jumbo - right, in the trees!", smash = "Through the brush!" }, Look = "winter_forest", Second = { Cal = 75, Id = "Jumbo" }, Seed = 1944, Snow = true, WhatIf = "the Panther II had been built" })
end
