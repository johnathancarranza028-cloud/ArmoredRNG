-- M6A1 - "What if: Normandy, 1944": a ~30 second battle film (CutsceneBattle). A clearly-labelled WHAT IF: this vehicle never fought.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 76, Card = { "NORMANDY", "July 1944" }, End = { "Forty M6 heavy tanks were built.", "The US Army never sent one to war." }, Env = "field", First = { Cal = 75, Id = "PantherA" }, Hero = "M6A1", Lines = { first = "Panther, twelve o'clock. Fire!", go = "Driver, move out!", hit = "Panther hit us - it bounced!", second = "Tiger - right, in the hedge corner!", smash = "Through the hedge!" }, Look = "summer", Second = { Cal = 88, Id = "Tiger" }, Seed = 1944, WhatIf = "the M6 heavy tank had gone to Normandy" })
end
