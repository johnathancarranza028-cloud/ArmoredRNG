---
tags: [economy, store, design]
updated: 2026-12-05
---
# Store Ideas (owner, 5 Dec 2026)

The owner's ideas for the Robux store and other in-game things, worked through with the Designer on 5 Dec 2026. Each idea has the owner's words, the Designer's notes, a price, the rule checks and a status.

**Status key:** *idea* (talked about) · *proposed* (written up, waiting for the owner) · *approved* (the owner said yes; the Director logs it in [[Design Decisions]]).

## What the store sells today (live scripts, 5 Dec)
| Item | Kind | Price | What it gives |
|---|---|---|---|
| Luck Boost | Game pass | 99 R$ | Rare and rarer weigh double in every crate |
| Auto Skip Crates | Game pass | 149 R$ | Crates open straight to the result; the only way to skip an opening by hand |
| Starter Pack (Soviet, German, US) | Game pass ×3 | 29 R$ each | 1,500 Supplies + that nation's first-front tank (T-34 1940, Pz IV C, M4A2) |
| Starter Bundle | Game pass | 149 R$ | All three starter tanks + 6,500 Supplies |
| War Bonds packs | Developer products (**not created yet**, Id 0) | 99 / 449 / 899 R$ | 100 / 550 / 1,200 Bonds |
| Elite crate | Opened with Bonds | 100 Bonds | Epic or rarer, every time; region-blocked via `PolicyService` |

Free Bonds: 10 on login day 7, 5 per weekly mission, 10 per rebirth. A normal crate is 300 Supplies (10% off in a party); Rare or better is guaranteed within 10 crates. Sources: `Squads.PassConfig`, `MenuClient` STORE tab, `TankCatalog`.

---

## 1. Requisition: buy a crate tank outright, once you can use it
- **Owner's words:** "add like a P2W tank to purchase for like 399 that they can use any time during the campaign IF they buy it … a one time purchase … IS-1 or Tiger E, or the Jumbo 76mm. Then a later one for 699 or 799 that will give the IS-2, Tiger 2, or Pershing." Then: "once the tank is usable they get to decide to see in the store if they want to buy a tank so they skip the rng process so they pay to get the tank."
- **The shape (owner's refinement):** a tank appears for sale only once the player has reached the front whose crate holds it. Buying it skips the crate roll for that one tank. One purchase per tank, ever.
- **Designer's notes:**
  - Working name **"Requisition"** (the wartime word for drawing equipment from stores). The button sits on the tank's card in that front's crate screen: `REQUISITION · 399 R$`.
  - **Price by era:** mid-war Legendary 399 R$; late-war Legendary 699 R$. 799 R$ only if Mythic tanks are ever sold.
  - **Tanks in the game today:** IS-1 (IS-85), M4A3E2 Jumbo (76 mm), IS-2 (1944), Tiger II (Henschel), M26 Pershing, all Legendary. The playable Tiger is **Tiger I (H1)**; the Tiger E exists only as an enemy.
  - **Gives one copy** (one platoon slot) and its Mastery XP like a crate copy. Its Legendary film plays the first time, as a crate pull would.
  - **Build:** one developer product per tank with a profile flag "bought" (a receipt alone can't say which tank, and dev products can be repriced). It goes through the one `ProcessReceipt` in `BondsServer`, and it's idempotent like Bonds.
- **Rule checks:**
  - *Roblox:* a fixed, named item for a fixed price is not a paid random item: no odds, no `PolicyService` block needed. The price must be shown in Robux before the prompt.
  - *Meant to be hard:* **conflicts with the 5 Dec call** ("winnable with better play, not only with better tanks or Robux"). Gating it to fronts the player has reached makes it "skip the luck", not "skip the front": the player still has to get there and still has to fight. This needs the owner to amend the 5 Dec call explicitly.
  - *Economy:* lowers the thrill of pulling the same tank from a crate. Keep it to Legendary, so Mythic, Unique and Exotic stay luck-only trophies.
  - *History:* tied to the front's crate, so the tank only appears where and when it fought. The Historian to source in-service dates.
- **Owner's call (5 Dec): Legendary only.** A tank can be requisitioned from a crate only if it is Legendary *in that crate* (`C.RarityIn`). Mythic, Unique and Exotic are never for sale.
- **Price rule (owner approved, 5 Dec):** by the front's year. Fronts up to 1943: **399 R$**. Fronts in 1944–45: **699 R$**. So the same price rule covers every Legendary in the game, including ones added later.
- **Change to the 5 Dec "meant to be hard" call (owner approved):** Robux may buy a Legendary tank the player has *already reached* (skipping the luck), never access to a front or a way past one (skipping the challenge). Testers don't flag Requisition as pay-to-win; they still flag anything that lets money skip a front.
- **Build plan (Designer, 5 Dec):**
  - **Two developer products, not one per tank.** "Requisition: early war" at 399 R$ (fronts up to 1943) and "Requisition: late war" at 699 R$ (1944 and later, Korea included unless the owner says otherwise). The season pass's −25% adds two more later (299 and 524 R$). The owner creates them on the Creator Dashboard (Monetization > Developer Products) and gives the IDs to the Director.
  - **A credit, then the tank.** A receipt only says which product was bought, not which tank. So:
    1. When the player presses REQUISITION, the server checks the tank: the front is unlocked, the tank is Legendary in that front's crate (`C.RarityIn`), and the player hasn't requisitioned it before.
    2. The server saves the tank as `ReqPending` on the profile, then opens the purchase prompt.
    3. On the receipt, `ProcessReceipt` adds one credit for that tier and spends it at once on `ReqPending` (checked again). It gives one plain copy, marks `Requisitioned[tank] = true`, saves, and only then returns PurchaseGranted. It pays once per PurchaseId.
    4. If anything goes wrong (the pending tank was lost or is no longer valid), the credit stays on the profile, and the player picks any eligible tank of that tier from a "Requisition credit" card. Robux is never lost.
  - **Scripts:**
    - `Squads.PassConfig`: a `Requisition` table with tiers, years, product IDs and prices.
    - `TankCatalog`: `C.RequisitionTier(crateId, tankId)`, using the front's year from `AreaDefs`.
    - `Profiles`: `Requisitioned`, `ReqCredit`, `ReqPending`.
    - A new remote `Squads.Requisition`.
    - `BondsServer`: the one `ProcessReceipt` gains a Requisition branch.
    - `MenuClient`: a REQUISITION button on the tank's card in the crate's Vehicles tab, showing the price, greyed out when owned or not reached. Its confirmation reads "One copy, no trait, one per tank."
    - The tank's film plays on the first grant.
  - **Order:** the Historian checks the dates → the Coder builds → the Tester runs test purchases in Studio (free there) → the exploit-hunter reviews the remote and receipt → the Director saves → the owner publishes.
- **Still to do before building:** the Historian sources the in-service dates against each front that sells a Legendary; the Coder confirms that every Legendary-in-crate fits its front's year.
- **Status:** ***approved by the owner*** (5 Dec 2026).

---

## Designer's suggestions (5 Dec, for the owner to pick from)
All *idea* until the owner picks one. Historical schemes are examples for the Historian to source, not yet sourced.

| # | Idea | Price | What it gives | Hard rule | Roblox |
|---|---|---|---|---|---|
| 2 | **Service Record** (season pass, ~6 weeks) | Free track + 399 R$ premium | Tasks earned by playing (win a front, kill a Tiger with a Sherman, no losses). Premium track adds camouflage, Bonds and Supplies | Fine: you have to play to earn it | Fixed rewards, not random. Bonds in it are fine, they only open region-checked Elite crates |
| 3 | ~~Historical camouflage~~ **rejected by the owner (5 Dec)** | 79 R$ per tank scheme, 249 R$ per nation kit | Real period schemes only, e.g. German grey (to 1943) → Dunkelgelb (1943+), DAK tan, Soviet winter whitewash, US Ardennes white, British Caunter (desert 1940–41), Japanese three-colour | Cosmetic | Sold as fixed items. **Never in random skin crates** (that would be paid random) |
| 4 | **Kill rings and citations** (free, earned): **approved by the owner** | Free | White rings painted on the gun barrel per kill, as real crews did; a unit citation ribbon for clearing a hard front with no tank lost | Rewards skill: fits the rule perfectly | — |
| 5 | **Officer's Commission** (VIP pass; being developed, see below) | 349 R$ | +10% Supplies (stacks with Quartermaster), gold rank badge, 2 extra platoon loadout presets | Speeds progress, skips nothing. Owner to judge whether +10% is too much | Fine |
| 6 | **Private servers** | 50 R$ / month | Co-op party without strangers | Fine | Roblox built-in |
| 7 | **Newsreel theatre** (free): **approved by the owner** | Free | Re-watch the film of any Legendary+ you own | Fine | — |
| 8 | **Gift a Requisition or pass** | Same price | Buy a pass or Requisition for a friend in your server | Fine | Allowed with developer products. The friend has to be in the server, and gifts aren't tradable |

**Owner's order (5 Dec):** Service Record first, then the Officer's Commission (VIP), then private servers, then gifting.

Not suggested: selling platoon slots, Manpower, revives or battle buffs (they skip the challenge), and random skin crates (paid random).

---

## 2. Service Record (season pass)
- **Owner's words:** picked "Service Record pass" as the first suggestion to develop.
- **Shape:**
  - A **6-week season** with **30 grades**, filled with **Service Points (SP)**. Every grade costs 800 SP (24,000 for all 30).
  - SP comes from what players already do. The existing missions (`Squads.MissionDefs`) also pay SP: **100 per daily, 400 per weekly**. Each season adds about **10 Citations**, hard one-off feats worth **1,000 SP** each.
  - Example Citations: win the season's front with no tank lost; knock out a Tiger with a 75 mm Sherman; capture every zone of a front without calling support; finish a front on AUTO off.
- **Pace (maths):**
  - A fully engaged player gets 3 dailies × 42 days × 100 = 12,600 SP, plus 3 weeklies × 6 × 400 = 7,200 SP, plus 10 Citations = 10,000 SP. That's **29,800 SP, all 30 grades with room to spare**.
  - A casual player (half the dailies and weeklies, 3 Citations) gets **about 12,900 SP, grade 16**.
  - So the top of the pass needs regular play *and* some hard Citations.
- **Free track** (every 3rd grade, 10 rewards): about 10,000 Supplies, 5 free crates and 30 Bonds in total. That's under one week of weekly-mission Supplies, so it doesn't flood the economy.
- **Premium track, 399 R$ per season** (every grade, 30 rewards):
  - ~~the season's camouflage schemes~~ and ~~about 15,000 Supplies~~ are replaced by **player-benefit rewards (owner approved, 5 Dec)**:
    - **8 Mastery XP boosts:** double Mastery XP for 3 battles, in a tank of the player's choice.
    - **6 Supplies boosters:** +25% Supplies for 3 battles. In restricted regions they become Mastery XP boosts.
    - **4 Factory vouchers:** −25% on the next factory or Mastery upgrade.
    - **Grade 30: Requisition discount:** −25% on one Requisition (399 → 299 R$, 699 → 524 R$), used through a separate discounted developer product per tier.
    - Together they're worth about the 15,000 Supplies they replace; they need battles played to pay out.
    - Kept off the pass: trait rerolls (paid random), pity skips (money changing odds), battle buffs (skip the challenge).
  - a tactical-number or unit-sign plate set
  - **300 Bonds** (3 Elite crates, roughly what 399 R$ buys in Bond packs, so the pass "pays for itself" when you play it out)
  - a season title on the player's card
  - Buying late pays out every premium reward for grades already reached.
- **Season theme (owner approved, 5 Dec):** each season is one real front and year (e.g. Season 1 "Kursk, summer 1943"). Its Citations and plates come from that front.
- **Grade skips: allowed (owner's call, 5 Dec).** The Designer had recommended none; the owner chose to allow them. Proposed: **49 R$ per grade, 349 R$ for 10 grades** (developer products). A skip gives the grade's rewards only; **Citations can't be bought**, and the season title and Citation ribbons are earned by play alone. This keeps the line from the Requisition call: money skips grinding, never a front or a feat.
- **Rule checks:**
  - *Roblox:* every reward is fixed, so it's not paid random. Premium is a **developer product per season** (a game pass is permanent), stored on the profile and paid once per receipt through the one `ProcessReceipt`. In regions that restrict paid random items, the premium track gives **no Supplies, Bonds or crates** (see "Paid random: the store-wide fix" below). Those players get the fixed rewards only, and the store says so before purchase. Show the full premium reward list before the purchase prompt.
  - *Hard rule:* grades can be bought (owner's call); Citations and their titles can't.
  - *Economy:* the boosters and vouchers are worth about 15,000 Supplies over 6 weeks (about 50 crates' worth at 300). That's roughly one and a half weeks of a regular player's weekly-mission income: noticeable, not flooding. To be checked against `SessionKit.BalanceLog` battle earnings.
  - *History:* each season's plates and titles must be real for that front and year. The Historian sources them before the season is built.
- **Status:** ***approved by the owner*** (season theme, grade skips, player-benefit premium rewards).

---

## 5. Officer's Commission (VIP pass)
- **Owner's call (5 Dec):** yes to **+10% Supplies**.
- **Price:** **349 R$**, a one-time game pass.
- **Gives:**
  - **+10% Supplies** from battles and missions. It stacks with Quartermaster (+10% per level), applied once on the total.
  - A **gold officer's badge** beside name and rank (scoreboard, HQ).
  - **2 extra platoon presets.**
  - A **monthly officer's ration**: 1 free crate on the first login each calendar month (UTC).
- **Rule checks:**
  - *Roblox:* a fixed pass, so it's fine. The free crate shows its odds like every crate.
  - *Hard rule:* it speeds up progress and skips no front (owner accepted the +10%).
  - *Economy:* about one extra crate per ten. To be watched in `SessionKit.BalanceLog` after launch.
  - *History:* the badge is an officer's insignia per nation (US bars, Soviet shoulder-board stars, British pips; German army, never SS). The Historian to source.
- **Build:** a new pass ID in `Squads.PassConfig`; `PassServer` sets `HasCommission`. The Supplies payout multiplies where Quartermaster is applied. The badge is in the scoreboard and HQ header.
- **Status:** ***approved by the owner*** (the badge, presets and monthly crate were in the package presented; the owner approved it with the +10%).

---

## 6. Private servers
- **Owner's call (5 Dec):** **50 R$ a month.**
- **What it is:** Roblox's built-in private servers, switched on in the Creator Dashboard (experience > Monetization > Private Servers), with the price set there. Friends play fronts together with no strangers, and progress saves as in any server.
- **Build:** nothing new. The Coder checks that the party and co-op crate discount (`C.PartyPrice`) and saving work in a private server, and that no test or admin tools switch on just because the server is private.
- **Rule checks:** Roblox built-in, so fine. *Hard rule:* fronts are unchanged. *Economy:* none. *History:* n/a.
- **Status:** ***approved by the owner***. Enabling it on the dashboard is the owner's job (agents don't touch the dashboard).

---

## 8. Gifting
- **Owner's call (5 Dec):** the Designer's list, **no Bonds**.
- **Giftable:** Officer's Commission (VIP), Service Record premium, Requisition tanks (only if the friend has reached that front), Auto Skip, Luck Boost, Starter packs. Each costs the normal price.
- **Not giftable:** War Bonds (paid random through a currency, and begging and scam risk) and grade skips (a friend's grades stay their own).
- **How it works:**
  - In the store, pick an item, then **"Gift"**, then choose a player **in the same server**.
  - Roblox game passes can't be bought for someone else, so each giftable item gets a gift **developer product**. The receiver's profile records it (`Gifted[item]`), and `PassServer` treats a gifted pass as owned.
  - The receiver sees a card with no free text: "You've been sent a gift by [name]".
  - The button is greyed out if the receiver already owns the item.
- **Rule checks:**
  - *Roblox:* a one-way purchase, not trading. Gifts can't be passed on.
  - The gift receipt is paid once through the one `ProcessReceipt`, and the target is stored *before* the prompt (server-side, checked again on receipt). If the target has left, the receipt is credited when they next join, or kept as not processed until it can be.
  - The exploit-hunter reviews it (gift target spoofing, double crediting).
- **Status:** ***approved by the owner***.

---

## 9. Mutations
- **Owner's words (list):**
  - Battle-scarred: 1.2× damage, 1.2× defence
  - Silver: 1.3× / 1.3×
  - Golden: 1.75× / 1.5×
  - Experienced: 2× / 1.75×
  - Legend (custom name): 3× / 3×
  - Battle-ready: 1.5× / 1.5×, plus add-on armour that takes the first 10 hits at about 75% of the damage
  - Camouflage: 2× stealth, bonus damage if the enemy tank is caught off guard
- **Designer's notes (as written):**
  - **Hard rule:** 1.5–3× damage and defence would decide fights by the roll, not by armour, angle and range. A 3× Sherman out-hits a Tiger. That breaks "a loss should be readable".
  - **Paid random:** mutations would roll on crates, and crates are boosted by Luck Boost and Elite crates (Robux), so this becomes **pay-to-win by luck**. Every mutation's odds would have to be shown in DROP RATE.
  - **History:** silver and golden tanks never existed. "Defence ×3" turns 80 mm of armour into 240.
  - **Overlap:** Camouflage, Camo Nets, Extra Plating (appliqué and track links) and Spare Tracks are already Supplies upgrades (`Squads.Upgrades`, shown by `UpgradeKit`), and [[Mastery]] already gives per-tank upgrades.
- **Designer's counter-proposal, approved by the owner (5 Dec): "Service history" traits, rolled *and* earned.**

| Owner's | Trait | How you get it | Effect (max) | How you see it |
|---|---|---|---|---|
| Battle-scarred | **Battle-scarred** | Earned: 25 kills in that tank | +5% reload | Weld scars, patched plates |
| Silver | **Veteran Crew** | Rolled at crate, 1 in 8 | +8% aim speed | Crew ribbon on the card |
| Golden | **Honoured Unit** | Rolled at crate, 1 in 25 | +10% reload, +10% spotting | Real unit honour badge (e.g. Soviet Guards, US unit citation) |
| Experienced | **Ace Crew** | Earned: 100 kills and 5 fronts survived | +10% aim and long-range accuracy | An ace crew badge on the card (kill rings are now free for every tank, idea 4) |
| Legend (custom name) | **Named Tank** | Earned: Ace Crew + Mastery 5 | Cosmetic | Player's own name painted on the hull (filtered with `TextService`), as real crews did (e.g. "Cobra King") |
| Battle-ready | **Field-modified** | Rolled at crate, 1 in 10 | Real extra armour on some plates, −5% speed | Sandbags or concrete (US), track links (Soviet), Schürzen (German, 1943+) |
| Camouflage | **Camouflaged** (Medium and Heavy only) | Rolled at crate, 1 in 10, **only on Medium and Heavy tanks** | +20% time to be spotted while parked (the same as Camouflage upgrade level 1; lights reach +60%, SPGs +54%). The first shot from cover lays 10% faster | Foliage strapped to hull and turret, coloured for the front (reuses `SquadServer` camoBushes, level 1) |

- **Owner's call (5 Dec), camouflage trait:** the first draft (Ambush-trained, any tank) clashed with the stealth upgrades (Light/Recon **Camouflage**, Assault Guns **Camo Nets**). The owner chose to keep camouflage as a trait but **only Medium and Heavy tanks can roll it**, since they have no camouflage upgrade, so a roll gives them a chance at stealth. Lights and SPGs never roll it, and the trait is set to upgrade level 1 so the specialists stay far stealthier. (Radio-equipped was offered and not taken.) History: dug-in, foliage-covered mediums and heavies waiting in ambush were common, e.g. Soviet T-34s and KVs in the Kursk defence lines; the Historian to source.
- **Guard rails:**
  - All traits on one tank together are capped at about +15%.
  - **Luck Boost does not raise trait odds.**
  - Trait odds show in DROP RATE before opening (Roblox paid-random rule).
  - Requisitioned tanks arrive plain, with no rolled trait.
  - The roll is per copy, so duplicates gain value.
  - Honours: no SS units (Roblox Terms rule); the Historian sources every badge.
- **Build notes:** a trait is stored per owned copy (today `Owned[id]` is a count; it needs a per-copy list). `TankCombat` applies the small modifiers. `UpgradeKit` shows Field-modified armour and Battle-scarred welds. The name goes through `TextService:FilterStringAsync` before it is shown to anyone.
- **Status:** ***approved by the owner*** (the reworked version, both rolled and earned). The owner's original 1.2–3× list was dropped.

---

## 10. War Bond packs go live
- **Owner's call (5 Dec):** yes.
- **Packs** (already in `Squads.PassConfig`): 100 Bonds for 99 R$, 550 for 449 R$ (+10%), 1,200 for 899 R$ (+20%).
- **To go live:**
  1. The **owner** creates the three developer products on the Creator Dashboard (agents don't touch the dashboard).
  2. The Coder puts the IDs in `PassConfig.Bonds.Packs` (Id 0 shows "soon" today).
  3. The exploit-hunter reviews `BondsServer`.
- **Rule checks:** Bonds open Elite crates (paid random). The odds are shown in DROP RATE, and packs and Elite crates are already blocked where `ArePaidRandomItemsRestricted` is true (`Profiles`, `BondsServer`, `MenuClient`).
- **Status:** ***approved by the owner***.

---

## 11. Unique interactions (in-battle "historic moments")
- **Owner's words:**
  - "In the Tiger 1 boss, if a team with 4 M4A2(76)W a special cutscene would appear from the movie Fury of the beginning fight with the tiger, ending off with 'ON THE WAYYYY' (the first hit will be a guaranteed ricochet against the tiger) 2x damage buff tho."
  - "If you have a Kv-1 fighting in the Leningrad area against a convoy and it survives without dying once, a special cutscene would appear of the crew inspecting its damage (will mutate into battle-scarred)."
- **A. Four Shermans vs the Tiger: Designer's notes.**
  - *Copyright:* a scene "from the movie Fury" can't be used. Copying its staging, shots, tank name or lines is someone else's IP (Roblox Terms; House Rules allow no sound-alikes or copies of a specific piece). "ON THE WAY!" is fine: it's the real US gunner's fire call, not the film's. Make an **original** scene of the same kind of fight, shown as a subtitle (no voice lines).
  - *History:* the M4A2(76)W went mostly to the Soviets under lend-lease; the game has it as a **Soviet** tank. US crews fought Tigers in the **M4A3(76)W** or **M4A1(76)W** (in the catalog), or the M4A3E8. Use the US 76 mm Shermans.
  - *Hard rule:* a 2× damage buff for four tanks would make a boss trivial. The scripted ricochet is good and realistic (75 and 76 mm rounds bouncing off the Tiger's front was common). Better reward: after the ricochet, the Tiger traverses onto the lead Sherman, which opens its side to the other three, so the flank is the reward. Plus a Citation ribbon and Mastery XP.
  - *Rules:* skippable (Settings > Cutscenes), ≤10 s, and it must not freeze a co-op teammate's controls mid-fight.
- **B. KV-1 survives the Leningrad convoy: Designer's notes.**
  - *History:* this is real. On 20 Aug 1941, near Krasnogvardeysk on the Leningrad front, Lt. Zinovy Kolobanov's KV-1 ambushed a German tank column from a dug-in position. Afterwards the crew counted well over a hundred hits on the tank. The Historian sources the numbers and the exact KV-1 model.
  - *Fit:* a second way to earn the approved **Battle-scarred** trait (the first is 25 kills). The trigger is that the KV-1 is never knocked out during that front's convoy battle.
  - *Rules:* short and skippable. Crew figures in a cutscene are Film Unit work. **Owner confirmed (5 Dec):** the House Rule "no animated soldiers" covers only the in-game **base camp** (the safe zone that stops spawn-camping), so soldiers there are never mistaken for forces before the player spends Manpower to spawn them. It doesn't apply to films or cutscenes.
- **Status:** ***approved by the owner*** (5 Dec): A as reworked (an original scene, not Fury; US M4A3(76)W / M4A1(76)W; a scripted ricochet; the flank, a Citation and Mastery XP as the reward; no 2× buff), and B as above. Both go to the Film Unit with a storyboard for the owner's approval first; the Historian sources the Kolobanov facts.

---

## Setup checklist: the owner's dashboard part (Designer, 5 Dec)
Suggested build order, easiest first: private servers → VIP → gifting → Service Record (the biggest build; Season 1 content still to design).

| Item | Create on the Creator Dashboard | Kind | Price |
|---|---|---|---|
| Private servers | Turn on private servers (Monetization, or Manage audience) | Setting | 50 R$ / month |
| Officer's Commission | "Officer's Commission" | Game pass | 349 |
| Gifting | "Gift: Officer's Commission" | Developer product | 349 |
| | "Gift: Auto Skip" | Developer product | 149 |
| | "Gift: Luck Boost" | Developer product | 99 |
| | "Gift: Starter Pack" | Developer product | 29 |
| | "Gift: Starter Bundle" | Developer product | 149 |
| Service Record | "Service Record: Premium" (one product, reused every season) | Developer product | 399 |
| | "Service Record: 1 grade" | Developer product | 49 |
| | "Service Record: 10 grades" | Developer product | 349 |
| | "Requisition: early war (season discount)" | Developer product | 299 |
| | "Requisition: late war (season discount)" | Developer product | 524 |

- Gifts of a Requisition or the season premium reuse those products: the server stores who the gift is for before the prompt.
- The owner pastes every ID to the Director. Creating products early is harmless; nothing sells until the game prompts it.

---

## Paid random: the store-wide fix (owner: "yea", 5 Dec)
**The rule** ([Roblox paid random items policy](https://create.roblox.com/docs/production/monetization/paid-random-items)):
- A random item is "paid" if it is bought with Robux **or with an in-game currency that can be bought with Robux**.
- Odds must be shown before purchase.
- Where `PolicyService:GetPolicyInfoForPlayerAsync(...).ArePaidRandomItemsRestricted` is true, the player must not be able to use it. Roblox allows three ways to handle such a player: block the purchase with a message, sell the outcome directly, or keep them out of the random part.

**The problem:**
- **Supplies** become a Robux-buyable currency through the Starter Packs (1,500), the Starter Bundle (6,500) and, once built, the Service Record premium track and grade skips.
- That makes **Supply crates** paid random items. Today only Elite crates and Bond packs are region-checked.
- The VIP monthly free crate is a random item that comes with a paid pass, so it counts too.

**The Designer's fix, approved by the owner (5 Dec):** in restricted regions, **Robux never gives Supplies, Bonds or crates**. Those players' Supplies are then all earned, so Supply crates stay open for them.
- **Starter Packs and Bundle:** in restricted regions they give the tank(s) only. The store card says "tank only in your region" before the prompt. (A game pass can't be priced per region, so the alternative is to hide them there.)
- **Service Record premium:** fixed rewards only there (plates, titles); no Supplies, Bonds or crates.
- **Grade skips:** not sold there.
- **VIP:** the +10% Supplies stays (it boosts earned income and sells no currency). The monthly free crate becomes a fixed reward there: Mastery XP for the tank of their choice.
- **Gifting:** a gift that includes Supplies or crates isn't offered to a restricted receiver.
- **Everywhere:** odds for every crate (Supply, area, Elite, VIP ration) stay in DROP RATE before opening.
- The Coder reuses the `PaidRandomRestricted` attribute that `Profiles` already sets.

[[Monetisation]] · [[Supplies and Economy]] · [[Rarity and Crates]] · [[Home]]
