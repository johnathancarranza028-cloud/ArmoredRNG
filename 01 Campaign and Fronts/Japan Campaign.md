---
tags: [campaign, japan]
updated: 2026-12-02
---
# Japan Campaign

The Japanese sub-campaign (`AreaDefs.Sub.Japan`). The player fights **for Japan vs the US**:
1. JGuadalcanal (Henderson Field, 1942)
2. JBuna (Buna-Gona, 1942)
3. JSaipan (the night attack on Saipan, 1944)
4. JPeleliu (1944)
5. JLeyte (1944)
6. JLuzon (San Manuel and Manila, 1945)
7. JIwoJima (1945)
8. JShuri (the Shuri counteroffensive, 1945)
9. JKyushu (Operation Olympic, 1945)
10. JNagasaki (1945)
11. JHiroshima (hypothetical 1946)
12. JTokyo (Operation Coronet, hypothetical 1946)

Some fronts reuse a US-campaign map (Pacific, New Guinea, Okinawa), and `CampFlagSwap` flies the Japanese flag over the camp there. `CampDetailJP` dresses the Japanese camps.

Maps are in `ReplicatedStorage.Squads.Maps.J*`, built by the [[Map Building Tools]] pipeline (`FrontPipeline`).

Kamikaze: only from Leyte (October 1944) or any 1945 front (`S.KamikazeOK`). Earlier fronts get glide-bombing A6M2s instead (decided 4 Dec, see [[Design Decisions]]).

See [[Campaign Overview]].

[[Home]]
