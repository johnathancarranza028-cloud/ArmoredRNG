---
tags: [meta, design]
updated: 2026-12-05
---
# Design Decisions

Every design call, newest first. Add one entry per decision: the date, the call, the reason, and the notes it touches.

## 2026-12-05: Requisition follow-ups from the Historian's check ([[Requisition Tank Check]])
- **M26 Pershing** leaves the Bulge crate (it first fought on 25–26 Feb 1945, after the Bulge ended) and moves to a 1945 front. The Jumbo stays the Bulge's Legendary. The game may have no US 1945 European front; if so, the Designer proposes where it goes.
- **Mythics are never for sale**, even where they drop as Legendary in a crate: Requisition checks the base rarity too (Panther Sperber, Chi-To, Chi-Ri, O-I stay crate-only).
- **1946 what-if fronts** (Hiroshima, Coronet) are 699 R$: the late tier is "1944 and later".
- **Tiger (P):** stays in Spring Awakening (Hungary, Mar 1945) only, labelled **WHAT IF** (the only one that fought was lost in Jul 1944). Not added to Kursk, so it keeps one price (699 R$). Owner, 5 Dec.
- **Why:** owner, 5 Dec, on the Historian's audit.

## 2026-12-05: Requisition: buy a Legendary you have reached
- **Call:** a tank that is Legendary *in a front's crate* (`C.RarityIn`) can be bought outright once the player has reached that front. One purchase per tank, ever. Price by the front's year: up to 1943 **399 R$**, 1944–45 **699 R$**. Mythic, Unique and Exotic are never for sale. The tank comes plain (no rolled trait), and its film plays the first time.
- **Why:** owner: "skip the rng process so they pay to get the tank", but only once the tank is usable.
- **Amends 2026-12-05 "meant to be hard":** Robux may skip the *luck* for a tank the player has already reached, never a front or a feat. Testers don't flag Requisition; they still flag anything that lets money skip a front.
- **Notes:** [[Store Ideas (owner, 5 Dec 2026)]], [[Monetisation]], [[Rarity and Crates]].

## 2026-12-05: Service Record season pass
- **Call:** 6-week seasons, each themed on one real front and year. 30 grades of 800 SP. SP comes from dailies (100), weeklies (400) and about 10 hard Citations (1,000 each). Free track every 3rd grade. **Premium 399 R$ per season** (a developer product): Mastery XP boosts, Supplies boosters, factory vouchers, a 25% Requisition discount at grade 30, plates, 300 Bonds and a title. **Grade skips allowed: 49 R$ each, 349 R$ for 10.** Citations and their titles can't be bought. No trait rerolls, pity skips or battle buffs on the pass.
- **Why:** owner picked it from the Designer's list. Grade skips were the owner's call against the Designer's recommendation; camouflage on the pass was rejected and replaced with player-benefit rewards at the owner's request.
- **Notes:** [[Store Ideas (owner, 5 Dec 2026)]], [[Missions]].

## 2026-12-05: Officer's Commission (VIP)
- **Call:** a 349 R$ game pass: +10% Supplies, a gold officer's badge (real per-nation insignia, never SS), 2 extra platoon presets, and 1 free crate on the first login each month.
- **Notes:** [[Store Ideas (owner, 5 Dec 2026)]], [[Supplies and Economy]].

## 2026-12-05: private servers 50 R$ a month
- **Call:** Roblox private servers at 50 R$ a month. The owner enables them on the Creator Dashboard.

## 2026-12-05: gifting
- **Call:** VIP, Service Record premium, Requisition (only if the receiver has reached the front), Auto Skip, Luck Boost and Starter packs can be gifted to a player in the same server. **No Bonds, no grade skips.** Gift developer products, no free text, and not tradable.

## 2026-12-05: mutations become small historical traits
- **Call:** the owner's 1.2–3× damage and defence "mutations" were dropped. They are replaced by traits, both rolled at the crate and earned by play, capped at about +15% per tank. **Earned:** Battle-scarred (25 kills), Ace Crew (100 kills, 5 fronts), Named Tank (Ace Crew + Mastery 5, a TextService-filtered hull name). **Rolled:** Veteran Crew (1 in 8), Honoured Unit (1 in 25, real unit honours, never SS), Field-modified (1 in 10, real add-on armour, −5% speed), Camouflaged (1 in 10, **Medium and Heavy only**, = Camouflage upgrade level 1). Luck Boost doesn't touch trait odds, and the odds show in DROP RATE.
- **Why:** keeps the RNG thrill without breaking "hard but fair" or history. Camouflage limited to Medium and Heavy at the owner's call, so it doesn't overlap the Light Camouflage and SPG Camo Nets upgrades.

## 2026-12-05: free earned extras
- **Call:** kill rings on the barrel per kill and citation ribbons for hard fronts (free, earned); a Newsreel theatre to re-watch owned Legendary+ films (free). Historical camouflage for sale: **rejected**.

## 2026-12-05: War Bond packs go live
- **Call:** yes. The owner creates 3 developer products (99, 449, 899 R$); the Coder puts the IDs in `PassConfig.Bonds.Packs`.

## 2026-12-05: paid random, store-wide fix
- **Call:** Supplies can be bought with Robux (Starter packs, and the season pass), so Supply crates count as paid random under Roblox policy. In regions where `ArePaidRandomItemsRestricted` is true, **Robux never gives Supplies, Bonds or crates**:
  - Starter packs give the tank only (said on the card).
  - Season premium gives its fixed rewards only.
  - No grade skips there.
  - The VIP monthly crate becomes Mastery XP.
  - Supplies boosters become Mastery XP boosts.
  - No gifts that contain them.
  - Odds stay shown on every crate everywhere.
- **Why:** Roblox paid random items policy (https://create.roblox.com/docs/production/monetization/paid-random-items).

## 2026-12-05: scope and launch (owner, said in the designer session)
- **Call:** the campaign goes past WW2 to the **Korean War** and on to the **Vietnam War**. The game is **published as soon as the Korean War areas are done**; Vietnam follows after launch.
- **Why:** owner: "Dont forget were going up to the vietnam war. I do want to post the game as soon as the KOrean war areas are done."
- **Note:** the vault has no Korea or Vietnam notes yet (only one mention in Capture Flag Insignia). The Director may want a campaign note and an Open Work entry for the Korean areas as the launch blocker. The game description draft (Creator Dashboard) is written for WW2 + Korea, with Vietnam as "in development" in the promotional text only.

## 2026-12-05: Roblox genre is Strategy
- **Call:** on the Creator Dashboard the game is listed as **Strategy** (it was Simulation). The subgenre is the closest the dropdown offers, or None.
- **Why:** owner's pick on the Designer's recommendation. It's a platoon-command game won by tactics and meant to be hard, so it fits Strategy players better than idle or tycoon Simulation players. Roblox allows a genre change only every 3 months.
- **Also:** the promotional text and description drafts (WW2 + Korea; Vietnam "in development" in the promotional text only) are in the designer session, for the owner to paste.

## 2026-12-05: "no animated soldiers" means the base camp only (owner clarified)
- **Call:** the House Rule "Camp life: no animated soldiers" applies only to the in-game **base camp** (the safe zone that stops enemies spawn-camping the tanks). Animated soldiers there would read as extra forces before the player spends Manpower to spawn infantry. The rule does **not** cover films or cutscenes, so crews may be animated there.
- **Why:** owner, 5 Dec: "thats for the ingame base camp we have as a safe zone so the tanks arent being spawncamped… so the animated soldiers in the base camp arent additional forces until you use manpower to spawn soldiers."
- **Director:** suggest rewording the House Rules line to say this, e.g. "Base camp (the safe zone): no animated soldiers, so nothing there looks like a force before Manpower spawns infantry. Films and cutscenes may animate crews."

## 2026-12-05: unique interactions (idea, in the Store Ideas note, #11)
- The KV-1 Leningrad convoy moment (Kolobanov, 20 Aug 1941) earns Battle-scarred. Four US 76 mm Shermans vs the Tiger boss: an original scene (not Fury), "ON THE WAY!" as a subtitle, a scripted ricochet, the flank as the reward, no 2× buff. **Owner approved both (5 Dec)**, the Sherman one as reworked. Next: storyboards to the owner (Film Unit); the Historian sources the Kolobanov facts; the Coder adds the triggers (4× US 76 mm Shermans in the Tiger boss fight; the KV-1 never knocked out in the Leningrad convoy battle).


## 2026-12-05: ArmoredRNG is meant to be hard
- **Call:** the game is deliberately hard. Balance reviews, playtests and fixes must not "fix" difficulty by making fronts easy. The aim is hard but fair: a loss should be readable (the player can see why: armour, angle, range, the wrong order) and winnable with better play, not only with better tanks or Robux.
- **Why:** owner (5 Dec): "this game is meant to be hard."
- **How to apply:** the Critic and testers judge balance against this. They flag only what is unfair or unreadable (no way to see the threat, one-shot spawns, dead ends, pay-to-win walls), not what is merely difficult. Example: Vienna, 3 of 21 points in 11 min on AUTO (4 Dec) may be fine; the 251/22 dying before it reaches Seregelyes is the kind of thing to check for fairness.
- **Notes:** [[Open Work]], [[Enemy Armour]], [[Reinforcements]], [[Monetisation]].

## 2026-12-05: the HQ dock becomes one HQ button with a field-file panel (Option A)
- **Call (owner approved Option A, 5 Dec):** the ten always-visible HQ dock buttons on the left (Crates, Missions, Inventory, Mastery, Index, Upgrades, Rebirth, Campaigns, Settings, Party) are replaced by one button labelled **HQ** on the left edge (72 × 72 PC, 56 × 56 phone; key C; RB on a controller). It opens a side panel styled as a field file (manila header, typed, stamped, as the loading screen) with the options in four groups (Supply, Platoon, The War, Command); 160 ms open, 120 ms close; on phones a 2 × 5 grid of 154 × 48 pt tiles. Every old letter hotkey stays as a shortcut. One badge on the button (red = rewards to claim, gold dot = something to look at); each row keeps its own marker. The button hides while driving, in the factory, with the map open and during films. On a controller the open panel is the "open menu" context of the one-button-one-action rule: it takes A, B, the D-pad and the shoulders and sinks the rest. STORE stays under the Supplies counter; ADMIN stays where it is.
- **Label:** "HQ", not "MENU" (owner: it's a military game).
- **Defaults taken unless the owner changes them:** C as the PC key; Crates on a pad becomes RB then A; no "NEW" markers for unseen tanks yet (that needs a server profile change).
- **Why:** owner (5 Dec): one button for the menu that brings up the options, and it must look good. Also: the dock's buttons are about 20 × 20 pt on a phone, under half the 44 pt minimum; Settings, Upgrades and Party can't be reached with the shoulder buttons on a pad; and the dock could be clicked while driving.
- **Notes:** [[Menu Rework Proposal]], [[HQ Menu]], [[Input and Platforms]], [[Tutorial]].

## 2026-12-05: capture point flags show the holder's national insignia
- **Call:** capture flags stop being plain red/green. Each flag is a cloth flag carrying the holding side's vehicle insignia: German Balkenkreuz, Soviet red star, US white star, British roundel, Japanese Hinomaru (other nations as the fronts need them, Historian-checked). While a point is being taken, the holder's flag slides down the pole as the capture runs, then the new side's flag slides up. A neutral point shows an empty pole.
- **Why:** owner (5 Dec): players should see who controls a point at a glance, not just friend/foe colours. Insignia rather than national flags because Germany's 1935–45 flag can't be shown on Roblox, and the insignia match what's painted on the tanks.
- **Per-nation insignia (owner, 5 Dec, from the Historian's sheet):** Germany: the Balkenkreuz by year (outlined on grey 1940–42, black-centred on dark yellow 1943–45, sand for the DAK); USSR: a plain red star; US: the star changes by front (plain in the Pacific and Tunisia, circled in Europe 1944–45); UK: the roundel on every British front (correct for Alamein and Cassino, a game convention for Arras 1940 and 1944–45, where the real marking was the Allied star); France: the cocarde; Japan: the Hinomaru, never the Rising Sun flag. See [[Capture Flag Insignia]].
- **Notes:** [[Area System]], [[Input and Platforms]] (readable on phones), [[House Rules]], [[Capture Flag Insignia]].

## 2026-12-05: console: one button, one action (the main action for what you're doing wins)
- **Call:** on a controller, each button does exactly one thing at a time, chosen by context in this order: **driving a tank > aiming support / targeting > an open menu or map > commanding the platoon**. The highest context that is active takes the button; nothing below it sees the press. So:
  - Driving: **RT only fires** (never toggles AUTO); **R3 only toggles artillery aim** (never the scoreboard); A, B, X, Y, the D-pad and the bumpers belong to the tank.
  - Commanding (not driving): **A only selects / targets**, it never changes AUTO; RT toggles AUTO; the scoreboard moves off R3 to a button nothing else uses while commanding (the View/Back button is already the cursor toggle, so the Coder proposes one).
  - AUTO changes only from its own button (RT while commanding) or the on-screen AUTO button, never as a side effect of selecting, ordering or firing.
- **Why:** owner (5 Dec): one press was doing two things on console: firing also took the platoon off AUTO, and selecting a tank also took tanks off AUTO.
- **Notes:** [[Input and Platforms]], [[Squad Commands]], [[Tank Driver]].

## 2026-12-05: Legendary+ films may have licensed music (replaces "no music in films")
- **Call:** Legendary+ films may use music; crate openings and normal openings stay without it. Licensed tracks only (Roblox audio library cleared for experiences, or the owner's own or commissioned tracks); no copyrighted scores or sound-alikes of a specific piece. Sound effects come first; each storyboard says music or silence and why. Every track's asset ID and source goes in the Changelog. Players get a music volume slider in Settings. Speech stays subtitles only.
- **Why:** owner (5 Dec): music should make the films sound good and feel Legendary+, but it must be original or properly inspired, not copied.
- **Notes:** [[House Rules]], [[Legendary Cutscenes]], [[Tank FX and Audio]], `.claude/agents/sound-designer.md`, `.claude/agents/film-director.md`.

## 2026-12-05: prototypes that never fought get WHAT IF battle films, not trial films
- **Call:** a Legendary+ tank that never saw combat gets a **WHAT IF battle**: a real front and year where it could plausibly have fought, real enemies for that place and time, and a clear "WHAT IF..." card. The true history (trials, breakdowns, never fitted, scrapped) goes on the end card, not in the film. This covers Chi-Ri, Chi-To, O-I, Ho-Ri, Heavy Tank No. 6 (Tiger, Japan), SU-100Y, TOG II and Black Prince, and any prototype added later.
- **Why:** owner (5 Dec): trial and reveal films don't feel like a Legendary+ pull; battles do.
- **Rules that still apply:** no workshop reveals, 30 s at most, every film in a different setting, historically plausible (setting checked by the Historian with a source).
- **Notes:** [[Legendary Cutscenes]], [[Storyboards/README|Storyboards]], [[Films As They Play (5 Dec 2026)]].

## 2026-12-05: every Legendary+ film is its own film; the shared battle template isn't good enough
- **Call:** the owner finds the films repetitive: the same scenery and the same positions. Every Legendary+ film must be distinct: its own real place, terrain, weather, time of day, staging and camera work, with realism and spectacle that match the rarity. The 12 films built from the one `CutsceneBattle` template (IS-3, Maus, T95, Panther II, M6A1, NbFz, Tiger (P), T-34-57, Brummbär, SU-100, SU-152, StuIG 33B) are the main offenders and get individual storyboards. The earlier hand-made films (from the owner's original prompts) are the quality bar.
- **Call:** the owner must see every visual result (captures, in-game views, film recordings) before it counts as done.
- **Why:** owner (5 Dec): "I need some variety and some realism... they need to feel like their rarities."
- **Notes:** [[Legendary Cutscenes]], [[Cutscene Battle Engine]], [[Film Audit 2026-12-05]], `CLAUDE.md`.

## 2026-12-05: Meshy is for props and references, never vehicles
- **Call:** the Meshy plugin (AI 3D generation) may be used for props, scenery, set dressing and rough reference meshes. Tanks and aircraft stay hand-built in Blender from scale drawings. Every Meshy model is reduced (about 2,000 triangles small, 5,000 large), checked for overlaps and period accuracy, and logged with its prompt. Each batch of generations needs the owner's OK because credits cost money; only the owner enters the API key.
- **Why:** owner (5 Dec) installed Meshy; AI meshes are fast for set dressing but can't meet the vehicle accuracy and part-structure rules.
- **Notes:** [[House Rules]], `.claude/agents/builder.md`.

## 2026-12-05: a team of Claude agents works on the game, with the owner on top
- **Call:** work is split across 13 Claude Code agents in `.claude/agents/`: Director, Designer, Coder, Builder, Historian, Tester, Mobile Tester, Critic, Exploit Hunter, and a Film Unit (Film Director, Animator, VFX Artist, Sound Designer). The owner gives instructions to the main session, which acts as Director; agents share this vault as their memory.
- **Why:** owner (5 Dec), to have specialists critique, test and build, including a mobile tester so phone players get attention.
- **Notes:** [[Agent Team]], [[House Rules]].

## 2026-12-05: films are 30 s at most, smooth and light
- **Call:** every Legendary+ film runs **30 seconds or less** (a hard cap, tightening "about 30 s").
- **Call:** animation must look smooth, never choppy: eased camera and motion, no frame-rate drops during a film.
- **Call:** films must stay optimized so they play smoothly on console and mobile too, within the targets in [[Performance]].
- **Why:** owner (5 Dec); short, smooth films keep crate openings exciting without dragging.
- **Notes:** [[Legendary Cutscenes]], [[Cutscene Battle Engine]], [[Cutscene Kit]], [[Performance]].

## 2026-12-05: the heaviest strikes and the experimental tank are earned through challenges
- **Call:** Project Z, Air Raid, heavy carpet, Karl-Geraet and Tallboy unlock through in-game challenges (progress saved in the profile, shown in the Support menu); existing players keep what they could already call. Medium and heavy tank support added; an experimental tank unlocks after 100 tank reinforcements and costs a full Manpower bar plus half-speed Manpower for the rest of the front.
- **Why:** owner (5 Dec), to make the strongest options a goal. In-game unlocks, not Roblox badges (owner's pick).
- **Notes:** [[Support and Manpower]].

## 2026-12-05: fighters use their real low-level performance; unlimited ammunition
- **Call:** speed and climb are each type's figures near sea level (where the game's fights are), turn/dive/roll unchanged; ammunition is unlimited.
- **Why:** owner (5 Dec): "their performance as realistic too, except ammo keep that infinite". Best-height top speeds made the P-47 faster than the Fw 190 and Tempest on the deck, the reverse of what happened.
- **Notes:** [[Air War and Fighters]].

## 2026-12-05: air matchups follow who actually flew on each front, not just the year
- **Call:** fighters, interceptors, heavy fighters and jet pairs are picked per front where the year table is wrong for it (`S.InterceptorByFront`, `S.HeavyByFront`, `S.NoJets`); plane stats stay real; no balance tuning beyond that.
- **Why:** owner (5 Dec): "Just make realistic matchups". The year tables had Me 163s over Normandy and the Ardennes, Typhoons at Alamein, Tempests at Cassino, P-38s over the Marianas and Raidens over the Philippines.
- **Notes:** [[Air War and Fighters]]. The Me 163 model is kept but unused until a front over central Germany exists.

## 2026-12-04: heavy fighters come as one squadron of a big escort, and fly boom and zoom
- **Call:** an escort of three or more squadrons (the air raids, both sides) has one squadron of the nation's heavy fighter for that year, if it had one. Heavy fighters never try to turn with single-seaters: one fast pass, then away; jumped, they dive.
- **Why:** owner (4 Dec) said yes to wiring them in; until then the heavy-fighter table was never used. Historically the Zerstoerer and heavy fighters flew with or against the big raids and were lost when they tried to dogfight (the Bf 110 in 1940).
- **Notes:** [[Air War and Fighters]].

## 2026-12-04: camouflage is laid out per aircraft, traced from a profile where one exists
- **Call:** each aircraft's camouflage is a set of polygons in plan and side view, not a generic formula. Where a period colour profile of a unit aircraft is available it is traced (Beaufighter: 252 Squadron, T4767); otherwise the pattern is laid out in the style of the period photos (MiG-3, Pe-3, Potez 631), since factory patterns varied aircraft to aircraft.
- **Why:** owner (4 Dec) agreed the procedural camouflage was the second-biggest giveaway after the clean skins.
- **Notes:** [[Air War and Fighters]].

## 2026-12-04: aircraft are modelled in Blender from scale drawings, with War Thunder as a visual check
- **Call:** the five new aircraft are low-poly meshes built in Blender by script (`tools/blender`), not parts. Every outline is traced in metres from a scale three-view, then compared with War Thunder's and other Sketchfab models in the browser until they match. Those models are only references: nothing is downloaded or reused. Budget: under 8,000 polygons and about 20 MeshParts per plane, one texture each for the body, wings and tail.
- **Why:** owner (4 Dec): "replicate the models down to the tee... look around the models to see any faults we made, correct it, and repeat", "we are using them to make our own realistic accurate models that doesnt make games lag". The part-built versions couldn't hold a lofted fuselage or camouflage edges without hundreds of parts.
- **Landing gear:** not modelled; the owner will decide on retractable, animated gear later (see [[Open Work]]).
- **Notes:** [[Air War and Fighters]].

## 2026-12-04: base rarity follows the real vehicle; crate rarity follows the fight
- **Call:** a tank's catalog rarity (inventory, index, any crate without its own override) reflects how rare the real vehicle was: how many were built and how many fought. Rough bands: thousands = Common/Uncommon, hundreds = Rare/Epic, tens = Legendary/Mythic, one-offs = Unique/Exotic. Two limits: every tank with a film stays Legendary or above, and the starter tanks stay Common. The per-crate tables still rank tanks inside a crate by how they fight on that front (a stronger tank is never an easier pull).
- **Why:** owner (4 Dec): "fix the catalog rarities so whichever tank deserves its rarity", after the T-35 (61 built) had been dropped to Epic. Examples of the old mismatch: T-34 1943 (35,000 built) was Epic; Ka-Chi (19 built) was Rare.
- **Notes:** [[Rarity and Crates]], [[Tank Catalog]].

## 2026-12-04: the T-35 stays in the Moscow crate as a Unique, with its film
- **Call:** keep it in the Moscow crate and remove the Epic override.
- **Why:** owner's call. History: the few T-35s still running fought before Moscow in winter 1941-42, some dug in as strongpoints (tank-afv.com, historyofwar.org). It was never in the Leningrad crate.
- **Notes:** [[Legendary Cutscenes]], [[Rarity and Crates]].

## 2026-12-04: the missing aircraft fill real gaps; no Whirlwind
- **Call:** five new types, each placed where it really flew:
  - MiG-3: PVO interceptor, Moscow and Leningrad 1941.
  - Pe-3: heavy fighter, 1941-42.
  - Beaufighter: RAF heavy fighter, desert 1941-42.
  - Potez 631: France 1940.
  - Ki-44: interceptor over Tokyo.

  The Westland Whirlwind was left out: it flew only Channel operations from England (1940-43), over none of the game's fronts. The planes are built from parts (`FighterKit`), and their skins are unioned per colour and region to keep the part count down.
- **Why:** owner's list of missing aircraft; historically accurate rule; no mesh uploads or downloads without the owner.
- **Notes:** [[Air War and Fighters]].

## 2026-12-04: a repaired tank doesn't go back alone into an enemy-held point
- **Call:** after repair it returns to its last order only if that point is ours, another live tank of the platoon is ordered there, it is the platoon's only tank, or this is the tutorial. Otherwise it waits at camp with a message ("... repaired - waiting at camp: X is still enemy-held and the platoon has moved on"). AUTO is unchanged (the platoon logic gathers it).
- **Why:** Vienna playtest: the Panther A was knocked out 6 times in 10 minutes on Seregelyes, feeding in one tank at a time. Conservative version of the owner's open design call: it never overrides an order that still has company.
- **Notes:** [[Squad Commands]], [[Open Work]].

## 2026-12-04: airframes are built of something
- **Call:** fabric, wood and steel change what each class of round does to a component (`MAT` in `AirWar`); everything else is duralumin. Fabric: HE ×0.7-0.8 (fuzes don't trigger on linen). Wood: rifle calibre ×0.85, HE ×1.1, wing-tank fires ×1.15. Steel (IL-2 armoured box): rifle calibre ×0.2, .50 ×0.45, 20 mm ×0.8. Aileron, elevator and rudder can jam separately (wing hits jam ailerons, tail hits the elevator or rudder, cut controls one of the three).
- **Why:** owner asked for War Thunder style component damage including materials. Types picked from their real construction: Hurricane rear fuselage, Storch, I-16, Mosquito, La-5, Yak-3/9, Me 163 wing, R-10, IL-2.
- **Notes:** [[Air War and Fighters]].

## 2026-12-04: no kamikaze before Leyte
- **Call:** the kamikaze ground-pound plays only from the Leyte front (October 1944, when the Special Attack units first flew) or any front dated 1945. Earlier Japanese fronts get a glide-bombing run instead.
- **Why:** historically accurate rule; the owner's open question.
- **Notes:** [[Support and Manpower]], [[Japan Campaign]].

## 2026-12-04: lighter heavy tanks without new meshes
- **Call:** the four heaviest War Thunder meshes keep their geometry but cast shadows only to ~55-60% of the normal distance, and the T95's separate running gear casts none (it sits inside the hull's shadow). No decimated re-uploads.
- **Why:** shadows are the measured frame destroyer and every shadow caster is drawn again per cascade; uploading new meshes needs the owner (assets, permissions). The mesh triangle counts can't be read from Studio here (EditableMesh: no permission).
- **Notes:** [[Performance]].

## 2026-12-04: the crate reveal's rarity is the crate's rarity
- **Call:** kept as is. The reveal shows the rarity the tank has in that crate (`C.RarityIn`), and the inventory shows its base rarity, so an LVT(A)-1 can be COMMON from one crate and Rare in the list.
- **Why:** per-crate rarity is by design; the tester read it as a bug.
- **Notes:** [[Rarity and Crates]].

## 2026-12-04: fight first, shop later in the tutorial
- **Call:** the tutorial's first minute is all combat (truck, ambush, repair, payback); the shop comes after as one step, and the crate's tank fills slot #2 by itself. AUTO stays locked until the ambush is over.
- **Why:** the bored-quitter tester would have quit at the shop steps; the speedrunner and kid showed AUTO skipping the whole tutorial. Getting to the battlefield faster was the owner's ask.
- **Notes:** [[Tutorial]].

## 2026-12-04: the recovery vehicle never drives into covered wrecks
- **Call:** it waits in camp rather than going for a wreck that enemy armour covers (60 studs, or 110 with line of sight), and turns back if one appears on the way. 110, not the full 140-stud view range: at 140 it never left camp during a stalemate on open ground.
- **Why:** unarmed and slow, it was lost every time (the replacement costs 45 s); waiting with a clear reason tells the player what to clear first.
- **Notes:** [[Recovery ARV]].

## 2026-12-04: tanks die from what happens inside them, not from an HP bar
- **Call:** a penetration traces spall, the core and any APHE burst through a box model of the interior. Tanks are lost to an ammo rack, the crew bailing out (more than half down), fire, or a big burst. HP stays only as structure, at 0.4 damage per penetration, so a tank shot to pieces still dies.
- **Why:** owner asked for War Thunder style component damage (2 Dec). A box layout per drive arrangement covers all 112+ vehicles without hand-placing interiors.
- **Notes:** [[Damage Modules]], [[Crew]].

## 2026-12-04: ammo families decide behaviour from the round's real designation
- **Call:** family is read from the catalog designation (APCBC, APHEBC, HVAP…). Caps stop shatter; ballistic caps cut velocity loss; sub-calibre cores normalise badly and break on steep slopes; spall cones narrow from AP to APDS.
- **Why:** historically accurate and matches War Thunder; no per-round hand tuning needed.
- **Notes:** [[Armour and Penetration]].

## 2026-12-04: only liquid-cooled aircraft have a radiator to hit
- **Call:** radiator hits only on liquid-cooled types; on radials those rounds go into the engine. Gunner hits only on types with defensive stations.
- **Why:** historically accurate (a radial is air-cooled and notably tougher); the glycol trail is the classic sign of a damaged Bf 109 or Spitfire.
- **Notes:** [[Air War and Fighters]].

## 2026-12-03: fighters fire snap shots, not only firing solutions
- **Call:** pilots open fire as the target crosses the nose, not only on a perfect solution. Snap shots rarely hit (at most 30% of an aimed burst's chance, and half-length), so kills stay rare but the guns go in every engagement. Aces hold fire for nearer a solution.
- **Why:** owner wanted guns firing in every engagement. Real pilots, novices above all, fired a lot of deflection and snap shots that missed.
- **Notes:** [[Air War and Fighters]].

## 2026-12-03: far shadows go first
- **Call:** shadows are dropped by distance before any detail is: vehicles at 160 studs, soldiers at 55; only 6 lamps throw shadows. Soldier kit goes at 75 studs, but the helmet stays so the silhouette reads.
- **Why:** measured, shadows were the biggest single cost (every caster is drawn again per cascade). A shadow 160 studs away is a few pixels.
- **Notes:** [[Performance]].


## 2026-12-03: a turret's ring centre is the hull's ring opening, not the turret mesh's footprint
- **Call:** where the two disagree by more than about 0.3 studs, the ring opening in the hull roof wins.
- **Why:** the hull's opening is where the real turret ring is; the turret mesh's underside is often offset by bustles and mantlets, and turning about it swings the turret off the ring and shows the hull inside.
- **Notes:** [[Turret and Gun Rig]].

## 2026-12-02: each nation's ARV gets one perk from its real history
- **Call:** M32 smoke mortar (screen each wreck); Bergepanther spade and winch (40% faster stripping); T-34-T field conversion (20 s replacement); Se-Ri turret MG (shoots infantry near it).
- **Why:** owner asked for it ("that could be an interesting perk"); each is what the real vehicle was known for, so nations play differently. Sources: Tanks Encyclopedia (M32), Wikipedia (Bergepanther), Nevington War Museum (T-34-T), Chi-Ha variants list (Se-Ri: MG turret, collapsible crane, winch on the rear deck, three built).
- **Accuracy calls:** the T-34-T has no crane (they towed); the Se-Ri's box cab became its real MG turret; the Bergepanther's 2 cm gun is shown (sources disagree on KwK 30 vs 38).
- **Notes:** [[Recovery ARV]].

## 2026-12-02: parts added to a textured hull borrow the hull's own texture
- **Call:** flat parts get `Texture`s of the hull's atlas, scaled and offset to a plain painted patch (atlas UV regions measured off the image: plate u .62-.72 / v .16-.36, strip u .19-.37 / v .735-.78), never stretched more one way than the other. Round parts take the patch's lit colour.
- **Why:** owner asked the M32 to match the tank. A flat colour can't match a weathered texture; the atlas can't be read as pixels (no permission to load it into an EditableImage) or re-uploaded cropped without downloading it, so the patch is picked by offset instead. Stretching it read as wood grain.
- **Notes:** [[Recovery ARV]].

## 2026-12-02: the M32 TRV's A-frame is tubes, laid back over the turret, and swings 125° over the front to work
- **Call:** model the boom as two steel tubes (the real 18 ft A-frame), hinged on brackets on the front deck just behind the glacis, resting on a saddle on the engine deck for travel. Working, it swings up and over the bow; the hook block keeps hanging and the line pays out through a bow fairlead.
- **Why:** historically accurate (the lattice was wrong); brackets on the glacis slope itself had to be two studs tall; a hook welded to a swinging boom ended up pointing at the sky.
- **Reference:** the "M32 TRV Model Reference" Design canvas (drawn first, then built to).
- **Notes:** [[Recovery ARV]].

## 2026-12-02: gear on built vehicles sits on the ray-cast hull surface
- **Call:** ARVBuilder places stowage, brackets and fittings on the hull's real surface (`surf`, `backAt`), not on bounding-box tops (`deckAt`).
- **Why:** bounding boxes sit above sloped glacis plates and dished engine decks, so parts floated (owner spotted it on the M32's spare track).
- **Notes:** [[Recovery ARV]].

## 2026-12-02: the GitHub repo is a read-only mirror; Studio stays the source of truth
- **Call:** `johnathancarranza028-cloud/ArmoredRNG` holds `src/` (every live script; Script = `.server.lua`, LocalScript = `.client.lua`, ModuleScript = `.lua`) plus `vault/`. Edits happen in Studio.
- **Refreshing it:** after big changes, re-export the scripts (the owner saves the selected `_ScriptExport` folder as `.rbxmx`), push, and Graphify Cloud re-indexes.
- **Leaving out:** backups, `_old`, `_pre` and plane-candidate kits.
- **Why:** Graphify Cloud only indexes GitHub code, and Studio can't push to Git itself.

## 2026-12-02: knowledge graph lives in `graphify-out/`, with no per-node notes in the vault
- **Call:** the graph is exported back into the vault as:
  - `GRAPH_REPORT.md`, an Obsidian note.
  - `graph.html`, the interactive graph.
  - `graph.json`, the queryable graph.
- **Not exported into the vault:** Graphify's one-note-per-node export (436 notes) is only written when asked (`--obsidian-dir`), to a folder **outside** the vault.
- **Why:** those notes reuse the real notes' names (Bug Log, Changelog, Area System…), so every `[[link]]` in this vault would become ambiguous.
- **Touches:** [[Home]], `CLAUDE.md`.

## 2026-12-02: casemate traverse is the real arc and never widens
- **Call:** the Assault Guns upgrade *Gun Crew Drill* no longer adds +3° of traverse per level. It now lays the gun **15% faster** per level (`u.LayMul`), alongside the existing −7% reload per level.
- **Why:** the owner reported hull-mounted guns swinging far past what the mount allows, until the gun came off and went through the hull. A casemate's arc is physical (War Thunder and the real vehicles), so drill can't widen it.
- **Touches:** [[Upgrades]], [[Turret and Gun Rig]], [[Tank Combat]].

## 2026-12-02: casemate guns pivot at their mount
- **Call:** a casemate gun (`Casemate` ≤ 30° in [[Tank Catalog]]) turns about the point on its bore level with the trunnion (the `Gun.Mantlet` marker), not about a ring centre behind it.
- **Why:** pivoting from the ring centre swung the mantlet sideways out of its opening.
- **Touches:** [[Turret and Gun Rig]].

## Nov 2026: per-crate rarity rebalance
- **Call:** these tanks dropped below Legendary:
  - BM-13 and Sd.Kfz. 251/22 → Rare.
  - IS-1, M7 and PW-42 → Epic.
  - Firefly also dropped.
  - Legendary+ films exist only for Legendary and above.
- **Open question:** the T-35 has a film but is now Epic in the Moscow crate. Retire the film or not?
- **Touches:** [[Rarity and Crates]], [[Legendary Cutscenes]].

## Nov 2026: legendary films are about 30 s action scenes
- **Call:** films run about 30 s, with dramatic action, or something funny. No "rolling out of the workshop" reveals.
- **Call:** prototypes that never fought get clearly labelled **WHAT IF** battle scenes.
- **Touches:** [[Legendary Cutscenes]], [[Cutscene Battle Engine]].

## Cutscene style (from DesignNotes)
- **Reference:** a documentary "one shot" clip. The sequence:
  1. The enemy fires first and misses.
  2. Hero shots of the tank in tall grass.
  3. The turret swings onto the camera, then a slow push into the muzzle.
  4. A slow-motion round with a stat card.
  5. Top-down strike, then the wreck burning.
- **Disliked:**
  - Long shaking after a shot. The recoil knockback should be over in about a second.
  - Rust-red wrecks: wrecks are soot-black.
  - Flamethrower-like barrel fire.
  - Neon shell stripes.
  - Yellow grass.
  - A blank white frame from the camera sitting inside smoke or a muzzle brake.
  - Parts sticking out of models.
  - Low cutscene frame rate.
- **Liked:**
  - The old Tiger "Over the hill" film.
  - Track marks and flattened grass.
  - The Tank Commander upgrade.

[[Home]]
