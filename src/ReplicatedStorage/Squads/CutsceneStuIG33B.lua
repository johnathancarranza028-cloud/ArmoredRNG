-- STURMINFANTERIEGESCHÜTZ 33B - "Stalingrad, 1942": a ~30 second battle film (CutsceneBattle). A real place, date and enemy.
return function(S, X)
	require(script.Parent.CutsceneBattle)(S, X, { Cal = 152, Card = { "STALINGRAD", "November 1942" }, End = { "Twenty-four were built.", "Most were lost in the ruins of Stalingrad." }, Env = "town", First = { Cal = 76, Id = "T34_1942" }, HE = true, Hero = "StuIG33B", Lines = { first = "T-34 at the end of the street. Feuer!", go = "Weiter!", hit = "T-34 - abgeprallt!", second = "Anti-tank rifles - the building, right!", smash = "Bring the building down on them!" }, Look = "ruins_smoke", Second = { Id = "Building" }, Seed = 1942 })
end
