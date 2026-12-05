-- T95 - "What if: the Siegfried Line": a ~30 second battle film (CutsceneBattle). A clearly-labelled WHAT IF: this vehicle never fought.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 105, Card = { "THE SIEGFRIED LINE", "Autumn 1944" }, End = { "Two T95s were built - after the war had ended.", "Its 105 mm gun was meant for bunkers like this one." }, Env = "field", First = { Cal = 75, Id = "PzIVH" }, Hero = "T95", Lines = { first = "Panzer, twelve o'clock. Fire!", go = "Driver, forward!", hit = "Panzer IV - it didn't even scratch the paint!", second = "Bunker - right! It's firing!", smash = "Right up to it!" }, Look = "overcast", Second = { Cal = 75, Id = "Bunker" }, Seed = 1945, Teeth = true, WhatIf = "the T95 had reached the Siegfried Line" })
end
