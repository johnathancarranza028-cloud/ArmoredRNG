--[[
	DESIGN NOTES — what the owner has asked for, liked and disliked. Read this before changing the game.
	(Kept as comments only; nothing requires this module.)

	HOUSE RULES
	- Only ever SAVE the place; the owner publishes.
	- No AI / text-to-speech voice lines anywhere (subtitles only).
	- No music on crate openings. Default (non-legendary) crate openings stay quick.
	- No overlapping parts at all (models, track prints, props).
	- Everything historically accurate: real tanks, real guns, real shells, real places and dates.
	- Legendary+ cutscenes must be skippable (Settings > Cutscenes: Always / New tanks only / Skip).

	CUTSCENES — the style wanted
	- Reference: a documentary "one shot" clip (owner's Medal clip, 21 Nov 2026): enemy fires first and
	  misses; hero shots of our tank in tall grass; turret swings onto the camera; slow push into the
	  muzzle; slow-motion round with a stat card (name in red, TYPE / CALIBER / MASS / MUZZLE VELOCITY);
	  round streaks past a tree; top-down strike; wreck burning. Must look professional and movie-like.
	- IS-2 film = IS-2 vs TIGER E (Belorussia, June 1944). The Tiger keeps its OLD film ("Over the hill").

	DISLIKED (do not do again)
	- Long-lasting SHAKING / buzzing after a shot. KEEP a strong recoil knockback (hull snaps back on its springs,
	  rocks forward once) - it must just be over in about a second.
	- Burnt wrecks going flat rust-red / coppery (looked like a red cut-out). Wrecks are soot-black.
	- Flame jetting sideways out of a dead tank's gun barrel like a flamethrower; glowing white-hot MGs.
	- A smoke disc covering the target in the top-down shot (you must SEE the tank die).
	- Paint stripes on shells glowing like neon.
	- Sickly yellow grass; red flowering bush used as "grass".
	- Camera inside the muzzle brake / inside smoke so the frame is blank white.
	- Parts sticking out of models (IS-2's stray dark turret shell in the hull, track links past the hull).
	- Low frame rate in cutscenes: keep grass shadow-free, few shadowed lights.

	LIKED
	- The old Tiger "Over the hill" cutscene.
	- Track marks in the ground and grass flattened by tanks.
	- Tank Commander upgrade (360° view, spots tanks farther/faster).

	WANTED NEXT (owner's list, 21 Nov 2026)
	- Better soldier outfits (period uniforms, helmets, webbing) and animations.
	- More cinematic legendary scenes; more detail; better/historic tank and plane models.
	- Playtest the game and fix bugs found.
]]
return nil

-- Session notes (cutscene pass 2): all 19 legendary films reviewed frame by frame and run clean.
-- Fixed: dome-shaped far hills, white-marble flash cores, shiny blue-edged wrecks, avatar faces/clothes on film
-- soldiers (now dressed by Squads.Outfitter), wrong-country churches, camera moves bleeding into the next shot,
-- unpainted white texture bands on KV-1 / Panther / M3 models, SU-100Y location card (Kubinka, not Kirov Works).
-- Fi 156 Storch rebuilt to true proportions by ServerStorage.Tools.StorchBuilder (old model: ModelSources.Fi156_blocky).
