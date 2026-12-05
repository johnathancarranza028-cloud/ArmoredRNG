-- SU-100 - "Lake Balaton, 1945": a ~30 second battle film (CutsceneBattle). A real place, date and enemy.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 100, Card = { "LAKE BALATON, HUNGARY", "March 1945" }, End = { "Operation Spring Awakening -", "the last German offensive of the war was stopped here." }, Env = "field", First = { Cal = 75, Id = "PantherG" }, Hero = "SU100", Lake = true, Lines = { first = "Panther, twelve o'clock. Fire!", go = "Forward, out of the smoke!", hit = "Panther - it hit us! Still running!", second = "King Tiger - right, by the hedge!", smash = "Turn into it!" }, Look = "spring_mud", Second = { Cal = 88, Id = "TigerII" }, Seed = 1945 })
end
