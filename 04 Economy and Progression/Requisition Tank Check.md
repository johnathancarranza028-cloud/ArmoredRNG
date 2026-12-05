---
tags: [economy, monetisation, history, audit]
updated: 2026-12-05
---
# Requisition Tank Check

Historian audit (5 Dec 2026) for [[Store Ideas (owner, 5 Dec 2026)]] §1 Requisition: every tank that is **Legendary in a front's crate** (`C.RarityIn`, `ReplicatedStorage.Squads.TankCatalog`), the front's year (`Squads.AreaDefs`), the price tier (up to 1943 = 399 R$, 1944 and later = 699 R$), and whether the tank existed by that front's date.

Worked out by reading every rarity layer in TankCatalog: base Rarity, CRATE_RARITY (l.847), AreaCrates (l.854-884), Japanese crates (l.1500-1512), the `add` block (l.1525), RarityRebalance (l.1563), REBALANCE (l.1591), new-vehicle inserts (l.1853, 1865-1876), UK crates (l.2063-2070). Not yet confirmed with a live `C.RarityIn` dump: `for _,k in C.CrateOrder do for _,id in C.AreaCrates[k].Pool do if C.RarityIn(k,id)=="Legendary" then print(k,id) end end end`.

Verdicts: OK = existed and fought there. OK* = existed, but did not fight at this front. ERROR = not yet at the front by its date. WHAT IF = prototype that never fought. DISPUTED = sources disagree.

| # | Front (crate) | Year | Tank (id) | Tier | Verdict | Note |
|---|---|---|---|---|---|---|
| 1 | Leningrad | 1941 | KV-2 (KV2) | 399 | OK | Built 1940-41 at the Kirov works, Leningrad. No source found for KV-2 combat at Leningrad itself. |
| 2 | Moscow | 1941 | KV-1 ZiS-5 (KV1Z) | 399 | OK (DISPUTED date) | ZiS-5 on the KV-1 from Aug 1941; parts for 25 by 27 Sep 1941. |
| 3 | Moscow | 1941 | KV-2 (KV2) | 399 | OK | Some used in the defence of Moscow. |
| 4 | Moscow | 1941 | T-34-57 (T3457) | 399 | OK | About 10 built in 1941; 21st Tank Brigade at Kalinin, Oct 1941. |
| 5 | Stalingrad | 1942 | Tiger I H1 (Tiger) | 399 | OK* | s.Pz.Abt. 503 fought on the Don/Rostov 1-17 Jan 1943, after Winter Storm; not at Stalingrad. |
| 6 | Kursk | 1943 | SU-152 (SU152) | 399 | OK | First regiment (12 guns) at Kursk, July 1943. |
| 7 | Kursk | 1943 | KV-2 (KV2) | 399 | DISPUTED | Production ended autumn 1941; one 1943 trace near Orel. |
| 8 | Bastogne | 1944 | Jumbo (76) (Jumbo) | 699 | DISPUTED | Built May-Jul 1944 with the 75 mm; 76 mm re-gunning from early 1945. Cobra King had its 75 on 26 Dec. |
| 9 | Ardennes (Bulge) | 1944 | Jumbo (76) (Jumbo) | 699 | DISPUTED | As above. |
| 10 | Ardennes (Bulge) | 1944 | M26 Pershing (M26) | 699 | **ERROR** | Arrived Jan 1945; first combat 25-26 Feb 1945 at the Roer. The Bulge ended 25 Jan 1945. |
| 11 | Spring Awakening (Vienna) | 1945 | Tiger I E (TigerE) | 699 | OK | Tiger I in the battle's order of battle. |
| 12 | Spring Awakening | 1945 | Jagdpanther | 699 | OK | s.H.Pz.Jg.Abt. 560. |
| 13 | Spring Awakening | 1945 | Panther Sperber | 699 | DISPUTED | IR Panthers existed; Hungary 1945 most cited; Jentz: no record of combat. Base rarity Mythic. |
| 14 | Spring Awakening | 1945 | Tiger (P) (TigerP) | 699 | **Wrong front** | 10 built; one command tank fought with s.Pz.Jg.Abt. 653 from Apr 1944, lost Jul 1944. None in service by Mar 1945. |
| 15 | Spring Awakening | 1945 | Brummbär | 699 | OK (DISPUTED) | Sturm.Pz.Abt. 219 in the order of battle; another source places it at Budapest. |
| 16 | Berlin | 1945 | ISU-152 | 699 | OK | Heavy SP regiments led the drive on Berlin. |
| 17 | Berlin | 1945 | SU-100 | 699 | OK | At Balaton and Berlin, 1945. |
| 18 | Luzon (JLuzon) | 1945 | Chi-To | 699 | WHAT IF | 2 completed (first 1944); never fought. Base Mythic. |
| 19 | Iwo Jima (JIwoJima) | 1945 | Chi-To | 699 | WHAT IF | As above. |
| 20 | Shuri (JShuri) | 1945 | Chi-Ri | 699 | WHAT IF | One unarmed prototype, finished about May 1945; never fought. Base Mythic. |
| 21 | Olympic (JKyushu) | 1945 (what if) | Chi-Ri | 699 | WHAT IF | As above. |
| 22 | Olympic (JKyushu) | 1945 (what if) | O-I | 699 | WHAT IF / DISPUTED | Whether a prototype was finished is disputed. Base Mythic. |
| 23 | Nagasaki (JNagasaki) | 1945 (what if) | O-I | 699 | WHAT IF | As above. |
| 24 | Hiroshima (JHiroshima) | 1946 (what if) | O-I | 699 | WHAT IF | Year 1946. |
| 25 | Coronet (JTokyo) | 1946 (what if) | O-I | 699 | WHAT IF | Year 1946. |
| 26 | Gold Beach (UKGold) | 1944 | Churchill Crocodile | 699 | OK | C Sqn, 141 RAC on Gold at H+35, 6 June 1944. |
| 27 | Veritable (UKReichswald) | 1945 | Comet I | 699 | OK* | 11th Armd Div had Comets from Dec 1944 but stayed in reserve until 28 Mar 1945. |

Fronts with no Legendary: Guadalcanal, Paris, Tunisia, Omaha, Bocage, New Guinea, Okinawa, JGuadalcanal, JBuna, JSaipan, JPeleliu, JLeyte, UKArras, UKAlamein, UKCassino, UKCaen, UKArnhem. Totals: 27 pairs on 17 fronts; 7 at 399 R$, 20 at 699 R$. No tank is at two price points.

## Problems
- **ERROR:** the M26 is sold on the Ardennes front before it arrived (TankCatalog l.874).
- **Wrong front:** Tiger (P) in Spring Awakening (TankCatalog l.1868).
- **Disputed:** Jumbo (76) at Bastogne and the Bulge; KV-2 at Kursk; Panther Sperber in Hungary.
- **Catalog comment wrong:** TankCatalog l.1522 says the Tiger fought with the Stalingrad relief; s.Pz.Abt. 503 fought on the Don/Rostov in Jan 1943.
- AreaDefs `Year` is a string; the price code must `tonumber` it.

## Sources
M26: en.wikipedia.org/wiki/M26_Pershing; worldoftanks.com Chieftain's Hatch "Zebra". Jumbo: en.wikipedia.org/wiki/Cobra_King_(tank); army.mil/article/17392; historyofwar.org Jumbo. T-34-57: tanks-encyclopedia.com; stalin-line.by. KV-1 ZiS-5: tankarchives.com/2013/09/zis-5.html. KV-2: historyofwar.org; tankarchives.com/2015/09/long-living-kv-2.html. Tiger/503: warhistory.org (503 with Army Group Don); en.wikipedia.org Operation Winter Storm, 502nd. SU-152: en.wikipedia.org; tanks-encyclopedia.com. Spring Awakening: en.wikipedia.org/wiki/Operation_Spring_Awakening; tracesofwar.com (Becker). Tiger (P): en.wikipedia.org/wiki/Tiger_(P); tiger1.info 653 command tank. Panther IR: panther1944.de; en.wikipedia.org/wiki/FG_1250. ISU-152, SU-100, Chi-To, Chi-Ri, O-I, Comet, 11th Armoured: en.wikipedia.org. Crocodile: normandywarguide.com 141 RAC; mikesresearch.com.

[[Monetisation]] · [[Rarity and Crates]] · [[Home]]
