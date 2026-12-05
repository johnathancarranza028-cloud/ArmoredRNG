---
tags: [combat, zones, flags, history]
updated: 2026-12-05
---
# Capture Flag Insignia

Historian's sheet for the 5 Dec design call (capture flags carry the holder's vehicle insignia, see [[Design Decisions]]). Every claim has a source. **DISPUTED** marks where the sources disagree.

**Game convention:** no WW2 army marked a captured point with a cloth flag carrying its vehicle insignia. National flags were raised only for set-piece captures (the Reichstag, Iwo Jima). The flag is a game device. The accuracy rule is that the **symbol and its form are right for that side and that year**.

**Roblox rule ([[House Rules]]):** no swastika, SS runes or 1935–45 German flag. German tanks really did carry that flag on the engine deck for air recognition, so never use it as a texture source. The Balkenkreuz is allowed.

## Sides in the game
Source: the vault's `src` mirror (`Support.lua`, `Events.lua`, `SupportServer.lua`, `Profiles.lua`) and [[Campaign Overview]], [[Japan Campaign]], [[UK Campaign]]. Studio was offline on 5 Dec, so the live `AreaDefs` was not read.

- **Fighting sides:** US, USSR, Germany (with front skins `GermanyWinter` and `GermanyDAK`), Japan, UK, France (Paris 1940).
- **Hungary:** an id in the support tables. Vienna's advance uses Hungarian Zrinyis and Turans "with German support" (`Events.lua` line 923).
- **Italy, Romania, Finland:** fallback keys in `S.FighterFaction` only. There are no fronts for them.
- **Poland, China, Free French:** not in the code.

## 1. Germany: Balkenkreuz
- **13 Jul 1939:** a solid white cross is ordered on all armoured vehicles. It was used in Poland. Crews found it "too conspicuous" and muddied or painted out the centres. ([Panzerworld, from the orders](https://panzerworld.com/german-armor-balkenkreuz); [HGD](https://handgrenadedivision.com/vehicles/markings.htm))
- **26 Oct 1939** (published 7 Nov 1939): the front crosses are removed and the side and rear crosses change to "open bar crosses, similar to the markings on German aircraft". The bars are about 2.5 cm wide. ([Panzerworld](https://panzerworld.com/german-armor-balkenkreuz))
- **1940–43, DISPUTED:**
  - HGD: "an open white cross, with no black authorized for either a border or the centre". On the grey paint of the time the centre therefore reads dark.
  - Wikipedia: the black-centred cross with white flanks was standard from before April 1940 ([Wikipedia](https://en.wikipedia.org/wiki/Balkenkreuz)).
  - **Best figure:** both look the same on a grey vehicle (a dark cross outlined in white).
- **1943–45:** vehicles are painted dark yellow, so the centre of the cross is painted black ([HGD](https://handgrenadedivision.com/vehicles/markings.htm)).
- **18 Aug 1944:** an order for a red outline instead of white, for tanks, armoured cars and assault guns ([Panzerworld](https://panzerworld.com/german-armor-balkenkreuz)). Rarely seen; **don't use it**.
- **Shape:** arms of equal length. In the Luftwaffe version, the bar width is 25% of the cross's span ([Wikipedia](https://en.wikipedia.org/wiki/Balkenkreuz)). Army sizes varied by vehicle (270–550 mm across in the 1939 order).
- **Colours:** the order says only "white, sturdy oil-based colors", plus black. Screen values (art call, not a period spec): white #F0F0EC, black #151515.
- **Flag:** a white-outlined cross with a black centre. Field: dark grey (about #3A3F42) for 1940–42, dark yellow (about #C2A46E) for 1943–45, sand for DAK. All field colours are approximate.

## 2. USSR: red star
- **Rare on wartime tanks.** When used, it went on the turret front, above or below the tactical number ([losthistory, Soviet armour markings](https://losthistory.net/~toriert/sacm.htm)). Tank Archives calls the "plastered with red stars" look a stereotype ([Tank Archives](https://www.tankarchives.com/2016/04/markings.html)).
- **Still the right flag:** the red star was the national emblem. A white-outlined variant is reported by one hobby source only: **UNCONFIRMED**. The state flag's star has a gold border ([Wikipedia, Soviet flag](https://en.wikipedia.org/wiki/Flag_of_the_Soviet_Union)).
- **Berlin, April 1945:** Stavka directive 11073 (20 Apr) ordered a white turret-side stripe and a white roof cross, each 25 cm wide. Directive 11075 (23 Apr) changed them to white triangles ([Tank Archives, "Friend or Foe"](https://www.tankarchives.com/2015/11/friend-or-foe.html)).
- **Flag:** a plain red star (about #CC0000, screen value) on a 4BO green field (about #4B5A34; real samples vary from FS 34052 to FS 34102). Berlin may add a white stripe for flavour.
- **Roblox:** no hammer and sickle; the star alone is enough.

## 3. US: white star
- **Pre-war:** a white star on a blue disc with a red centre. The red centre was dropped in 1942 so it would not be confused with the Japanese red disc ([National WWII Museum](https://www.nationalww2museum.org/node/54014)).
- **AR 850-5, Aug 1942:** a "plain white five pointed star" is the national symbol ([Wikipedia, citing Wise 1981 and the AR 850-5 text](https://en.wikipedia.org/wiki/United_States_military_vehicle_markings_of_World_War_II)).
- **Torch, Nov 1942:** US flags were also painted on vehicles (same source).
- **Circles:**
  - Sicily and Italy (from July 1943): a yellow circle around the star.
  - Normandy: the circle was changed to white, and stencils often left it broken ("lazy circles") ([National WWII Museum](https://www.nationalww2museum.org/node/54014)).
  - By July 1943 the circled star was common on top surfaces, "except in the Pacific" ([Wikipedia](https://en.wikipedia.org/wiki/United_States_military_vehicle_markings_of_World_War_II)).
- **Flag:**
  - Pacific, New Guinea, Okinawa, all Japan-campaign fronts and Tunisia (all battle there ended in May 1943): a plain white star, no circle.
  - D-Day, Normandy, Bastogne, Bulge: a white star inside a white circle, broken at the points.
  - Field: olive drab (about #4F5130, screen value).

## 4. UK
- **1940 BEF:** a white rectangle, 12 x 15 in ([Wikipedia, citing Forty](https://en.wikipedia.org/wiki/British_military_vehicle_markings_of_World_War_II)).
- **White-red-white flash:** desert AFVs from late 1941, an 18 in square. From spring 1942 it is an 18 x 10 in patch on most UK AFVs (same page, citing Wise). One source says it was introduced for Operation Crusader in Nov 1941 and is rare after spring 1942 ([tank-markings](https://tank-markings.blogspot.com/p/british-tank-markings-overview.html)).
- **RAF-type roundel:** 31 in across, on AFV turrets or engine decks, used in the UK, the Middle East and Italy.
  - Introduced Jan 1942 per Wise ([Wikipedia](https://en.wikipedia.org/wiki/British_military_vehicle_markings_of_World_War_II)).
  - **DISPUTED:** one blog gives Aug 1942.
- **Allied white star:**
  - From early 1944 it "officially at least, supplanted all other recognition markings" ([tank-markings](https://tank-markings.blogspot.com/p/british-tank-markings-overview.html)).
  - Wikipedia gives both 1943 (Wise) and 1944.
  - Plain star on the sides, circled star on top surfaces.
- **Roundel form:** Type A, rings in the ratio 1:3:5 (red : white : blue), in dull identification red and blue ([Wikipedia, RAF roundel](https://en.wikipedia.org/wiki/RAF_roundel)). Screen values (approximate): red #8E2A2A, white #F0F0EC, blue #2B3A67.
- **Per front:**
  - Alamein 1942 and Cassino 1944: the roundel is correct.
  - Arras 1940: the period marking was the white rectangle; the roundel is a convention.
  - Gold, Caen, Arnhem, Reichswald 1944–45: the period marking was the Allied star, which would look like the US flag. The roundel is a convention; **owner call**.
- **Desert option:** the white-red-white flash for Alamein, though it is late for October 1942.
- **Safe alternative:** the Union Flag.

## 5. Japan: Hinomaru
- **Japanese tank markings were not standardised.** Usual markings were unit kana/kanji and numerals (Harvey Low, *Japanese Armour Colours 1937–45*, cited from search results; the PDF itself was blocked).
- **Tank crews carried the national flag:** the AWM holds a "Japanese tank flag", a Hinomaru with good-luck writing, taken at Milne Bay in 1942 ([AWM C158227](https://www.awm.gov.au/collection/C158227)).
- **Period form** (1870 Proclamation 57, in force through the war): flag ratio 7:10; disc 3/5 of the flag height, set 1/100 of the width toward the hoist ([Wikipedia, Flag of Japan](https://en.wikipedia.org/wiki/Flag_of_Japan)).
- **Red:** #BC002D is the widely quoted value; the 1973 Defence Agency spec is Munsell 5R 4/12 ([flagcolorcodes](https://www.flagcolorcodes.com/japan)). White: #FFFFFF.
- **Never use the Rising Sun flag (Kyokujitsu-ki).** It carries connotations "similar to the Nazi flag" in China and Korea (same Wikipedia page).
- **Leave off the good-luck writing:** it is text on screen.

## 6. France (Paris 1940)
- **Tanks carried the tricolour flag or the tricolour roundel:**
  - on the hull or turret sides;
  - roundels also on the cupola, for recognition from the air ([Little Wars, France 1940](https://littlewars.se/french1940/vehiclecamo.html)).
- **Cocarde colour order:** blue centre, then white, then red, the colours of the flag ([Wikipedia, Roundel](https://en.wikipedia.org/wiki/Roundel)). Ring proportions are not sourced (art call).
- **Screen values:** blue #002395, red #ED2939 (modern flag values, approximate for 1940).
- **Flag:** the cocarde on a dark field, or the plain tricolour.

## 7. Hungary (Vienna, only if needed)
- **Order of 16 Nov 1942:** armour emblems are unified on the air force's white cross on a black square. The army used at least 9 variants from 1938 to 1945.
  - Source: a Hungarian modelling blog (ritastatusreport), seen in search results only; the page itself would not open. **Secondary source; confirm before use.**
- **Air force version:** approved by 12 Mar 1942 ([FOTW](https://www.fotw.info/flags/hu-air.html)).

## Not needed now: Finland, Italy, Romania
Finland and Italy have no fronts. If a front is ever added, the same problem applies to their 1939–45 markings:
- **Finland:** the wartime blue swastika is banned on Roblox; use the Finnish flag.
- **Italy:** the air force fasces roundel is a fascist symbol; don't use it.
- **Romania:** needs its own research.

## Per-front flag
| Front | Germany | Opponent |
|---|---|---|
| Paris 1940 | Open/outlined cross, grey | France: cocarde |
| Leningrad, Moscow 1941; Stalingrad 1942 | Outlined cross, grey (white field in winter) | USSR: red star |
| Kursk 1943 | Black-centred cross, dark yellow | USSR: red star |
| Vienna, Berlin 1945 | Black-centred cross, dark yellow | USSR: red star (Berlin may add a white stripe) |
| Tunisia 1943 | Cross, sand field | US: plain star |
| D-Day, Normandy, Bastogne, Bulge | Black-centred cross | US: star in a circle |
| Pacific, New Guinea, Okinawa, Japan campaign (12 fronts) | n/a | US: plain star vs Japan: Hinomaru |
| UKArras 1940 | Outlined cross, grey | UK: roundel (convention) |
| UKAlamein 1942 | Cross, sand | UK: roundel |
| UKCassino 1944 | Black-centred cross | UK: roundel |
| UKGold, UKCaen, UKArnhem, UKReichswald | Black-centred cross | UK: roundel (convention; the record is the Allied star) |

**Owner's calls (5 Dec):** UK: the roundel on every British front (a game convention for Arras 1940 and 1944–45). US: the star changes by front (plain in the Pacific and Tunisia, circled in Europe 1944–45). France: the cocarde roundel. Germany: the cross form and field by year, as above. Japan: the Hinomaru, never the Rising Sun flag.

**Not checked yet:** the live `AreaDefs` (each front's sides, whether any area is Hungarian-held), the flag scripts, the Harvey Low PDF and the Hungarian blog (blocked; search summaries only).

Related: [[Area System]], [[Design Decisions]], [[House Rules]].

[[Home]]
