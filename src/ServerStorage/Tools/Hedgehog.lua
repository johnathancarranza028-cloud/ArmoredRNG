-- The map tools' handle on the one shared hedgehog. The builder itself lives in ReplicatedStorage.Squads.Hedgehog
-- because the films, the crate dioramas and Outskirts build hedgehogs on the client too. H.Build(cf, variant),
-- H.Belt(parent, a, b, opts), H.Allowed(front). See "07 Maps and World/Hedgehogs and Hedges 2026-12-11".
return require(game.ReplicatedStorage.Squads.Hedgehog)
