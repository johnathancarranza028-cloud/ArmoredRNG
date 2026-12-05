-- IS-3 - "What if: Berlin, 1945": a ~30 second battle film (CutsceneBattle). A clearly-labelled WHAT IF: this vehicle never fought.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 122, Card = { "BERLIN", "April 1945" }, End = { "The IS-3 arrived after the fighting ended.", "Its first public appearance: the Berlin victory parade, 7 September 1945." }, Env = "town", First = { Cal = 88, Id = "TigerII" }, Hero = "IS3", Lines = { first = "King Tiger. Fire!", go = "Forward!", hit = "King Tiger - it bounced off the pike nose!", second = "Panther - right, in the ruins!", smash = "Through the barricade!" }, Look = "ruins_smoke", Second = { Cal = 75, Id = "PantherG" }, Seed = 1945, WhatIf = "the IS-3 had reached the front a few weeks sooner" })
end
