-- BRUMMBÄR - "Anzio, 1944": a ~30 second battle film (CutsceneBattle). A real place, date and enemy.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 152, Card = { "ANZIO, ITALY", "February 1944" }, End = { "Sturmpanzer-Abteilung 216.", "Its first battle was at Anzio." }, Env = "village", First = { Cal = 75, Id = "M4A1" }, HE = true, Hero = "Brummbar", Lines = { first = "Sherman, twelve o'clock. Feuer!", go = "Marsch!", hit = "Sherman - abgeprallt!", second = "Anti-tank team in the farmhouse!", smash = "Bring it down - the whole house!" }, Look = "italy", Second = { Id = "Building" }, Seed = 1943 })
end
