-- MAUS - "What if: the Oder, 1945": a ~30 second battle film (CutsceneBattle). A clearly-labelled WHAT IF: this vehicle never fought.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 128, Card = { "THE ODER, EAST OF BERLIN", "April 1945" }, End = { "Two Maus were built. Neither ever fought.", "Both were wrecked in April 1945. The Soviets rebuilt one - it stands at Kubinka." }, Env = "bridge", First = { Cal = 122, Id = "IS2" }, Hero = "Maus", Lines = { first = "IS-2 on the far bank. Feuer!", go = "Marsch.", hit = "IS-2 - 122 mm - nothing! Nothing gets through!", second = "T-34 - right, by the houses!", smash = "Over it." }, Look = "overcast", Second = { Cal = 85, Id = "T3485" }, Seed = 1945, WhatIf = "the Maus had been sent to the front" })
end
