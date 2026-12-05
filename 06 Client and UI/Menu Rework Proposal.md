---
tags: [client, ui, proposal]
updated: 2026-12-05
status: BUILT (v1567)
---
# Menu Rework Proposal (APPROVED: Option A, labelled HQ)

> Owner, 5 Dec: *"rework the menu so you click a button for the menu that brings up the other options that we have on the left side. It must look good."*

**Status: PROPOSED.** Nothing here is built. Written by the Designer from read-only script reads of the real place (5 Dec). No Play, no captures. The mockup is at [[Menu Rework Mockup.svg]] (`06 Client and UI/Menu Rework Mockup.svg`).

**Recommendation in one line:** one **MENU** button on the left edge, where the dock is now (72 × 72 on PC, 56 × 56 on a phone, hotkey **C**, **RB** on a controller). It opens a **"field file" side panel**: a manila-headed dossier with the ten options in four labelled groups. It slides out in 160 ms and closes in 120 ms. All the old letter hotkeys still work as shortcuts.

---

## 1. What is on the left today (from the live scripts)

**The notes are out of date.** [[HQ Menu]] and MenuClient's own header comment (L4) list five buttons including "STORE [G]". The live dock has **ten** buttons. **G is CRATES**, and STORE is not on the left at all: it is a separate button under the Supplies counter, top right. The Director should correct [[HQ Menu]] whichever option is chosen.

### The HQ dock (`SPS.MenuClient`)
Built at **L229–345**:
- A `Frame` 56 px wide (36 px when no key hints are shown, i.e. on phone or pad), anchored at `(10 px, 50 % + 62 px)` on the left edge.
- Ten 28 px buttons with 3 px gaps, total height 330 px.
- Hovering with a mouse widens it to 128 px and fades the names in (`DOCK_TI` 0.16 s Quad Out, L305–321, checked every frame in a `RenderStepped`).
- Icons come from one sheet, `rbxassetid://114881326296212` (`DOCK_CELL`, L261–262). Campaigns and Party glyphs are drawn from frames (L281–298).
- A gold bar marks the tab that is open (L299–326). The head label says "HQ", or the pad hint (L256–258, L327–345).

| # | Button (id) | Key | Colour (`DOCK[4]`) | What it opens | Notes / line refs |
|---|---|---|---|---|---|
| 1 | CRATES (`Crates`) | G | 150,110,40 | HQ window, Crates tab | L239 |
| 2 | MISSIONS (`Missions`) | L | 150,70,44 | HQ window, Missions tab | Red count badge from `MissionsReady` (L2809–2849). `MissionsReady` **includes the unclaimed daily login reward** (`ServerStorage.Missions` L56–62) |
| 3 | INVENTORY (`Platoon`) | T | 70,90,60 | HQ window, Platoon tab | Tutorial step 6 points here (Tutorial L309–310) |
| 4 | MASTERY (`Mastery`) | J | 128,104,40 | HQ window, Mastery tab | |
| 5 | INDEX (`Index`) | N | 60,78,96 | HQ window, Index tab | |
| 6 | UPGRADES (`Upgrades`) | U | 120,70,46 | Closes the window and fires `OpenUpgrades` → `FactoryClient` | L2709–2712 |
| 7 | REBIRTH (`Rebirth`) | none | 104,44,98, or 150,50,140 when ready | HQ window, Rebirth tab | Pulsing purple stroke when `CanRebirth` (L2965–2983) |
| 8 | CAMPAIGNS (`Campaigns`) | O | 46,70,110 | HQ window, Campaigns tab | |
| 9 | SETTINGS (`Settings`) | P | 64,64,60 | Settings window (no tab bar) | While Settings is open nothing else can open (L2708, L2716) |
| 10 | PARTY (`Party`) | Y | 52,92,104 | `PartyClient` sheet, through `PartyUI`'s `Toggle` attribute | L252–255, L2728, L2769. PartyClient finds this button **by name** and puts a gold "n/3" badge on it (PartyClient L78–91, L185, L301) |

**Input wiring:**
- Click handler: L2726–2731.
- Keyboard map `KEYS`: L2736–2737. Besides the dock letters it also has **B** = Defensive and **V** = Offensive (the right-hand support pair).
- Input handler: L2741–2773.
- **Controller:** RB opens the window on Crates and steps forward through `PAD_TABS`. LB steps back, or opens Support when the window is shut. B closes (L2738–2765). `PAD_TABS` (L2740) is Crates, Missions, Platoon, Mastery, Index, Rebirth, Campaigns, Store, so **Settings, Upgrades and Party can't be reached with the shoulder buttons**. On a pad you have to switch on the virtual cursor (View) to reach them.
- **Driving:** every hotkey and shoulder button is ignored; Esc still closes (L2745–2748).
- The dock hides only in the factory (L2782).

**Finding: clicking the dock still works while driving.** The click handler at L2726–2731 has no `Driving` check, so a mouse or touch user can open the HQ window from inside a tank, even though the hotkeys are off. This is a gap, not yet logged as a bug. The redesign closes it because the MENU button hides while driving.

### Everything else on the left side
| Thing | Script / line | Where | When |
|---|---|---|---|
| Tutorial step box (430 × 172) | `Tutorial` L30; drops to y 108 with the map open (L255–258) | Top-left `(12, 62)` | Tutorial front only. On a phone it is scaled 0.55–0.7 at top-left (MobileLayout L118–130) |
| TUTORIAL [H] peek tab (150 × 26) | `Tutorial` L90–92, L574 | Top-left `(12, 62)` | When the tutorial box is hidden with H |
| Tutorial pointers (rings, arrows, spotlight) | `TutorialPointers`, DisplayOrder 60 (above Garage's 5) | Anywhere | Buttons with X < 200 get a ◀ arrow from the right (Tutorial L373–374) |
| ADMIN button (96 × 30) | `AdminClient` L58 | Bottom-left `(12, −42)`; top-left on a phone (MobileLayout L146–156) | Admins only (F6) |
| Controller button guide | `GamepadControls` L35 | Bottom-left `(16, −90)` | Controller only; hidden while menus are open |
| Tank driver panel (300 × 128) | `TankDriver` L110, L530 | Bottom-left `(16, −186)` or top-left `(16, 64)` | Only while driving |
| Factory upgrade-tree list | `FactoryClient` L603 | Left, centred | In the factory (the dock hides) |
| Server notice countdown | `ServerNoticeClient` L15 | Bottom strip from x 16 | Before a server shutdown |

**Not on the left, but part of the same system:**
- The **STORE** button under the Supplies counter (MenuClient L2784–2807). It pulses gold until the player has looked at the Store once this session, and hides while a window or the map is open.
- The **SUPPORT** pair on the right (L347–388).
- The HQ window's own **tab bar**: 8 tabs, one click between any two (L466–494).

### Why the current dock fails on a phone (the maths)
MobileLayout finds the dock by its shape, any Garage `Frame` at least 150 px tall and at most 90 px wide (L105–116), and scales it to fit `H − 108`.
- On a landscape phone about 390 pt tall, roughly 350 pt is usable after Roblox's top bar.
- `s = (350 − 108) / 330 ≈ 0.73`.
- Each button becomes about **20 × 20 pt**: `(36 − 8) × 0.73` wide and `28 × 0.73` tall.
- That is less than half the 44 pt minimum touch target. Ten of them sit stacked 2 pt apart.

This is the strongest reason for the rework besides looks.

---

## 2. The new design (Option A, recommended): the field-file side panel

### 2.1 The MENU button
- **Where:** left edge, vertically centred. That is the spot the dock holds now, so returning players look in the same place. PC: `(16 px, 50 %)`, anchor `(0, 0.5)`. It clears the tutorial box (ends at y 234) and the admin button (bottom).
- **Size:** 72 × 72 on PC and console. 56 × 56 on a phone (see §3.3).
- **Look:** a dark HQ-panel tile (COL.Panel 28,30,26 with the house top-lit gradient), 12 px corners, a 2 px gold edge (240,200,90) at 40 % transparency. In the middle, a three-bar glyph in parchment white (235,232,220) over the word **MENU** in Gotham Black 13, tracked.
- **Key chip:** a small gold-on-black **C** chip just outside the tile's right edge. It is the same gold key hint the dock uses, via the `KeyHint` tag so GamepadControls relabels it. On a pad it shows **RB**; on a phone, nothing.
- **Open state:** the tile turns warm brass (dark gold gradient, solid gold edge). The bars turn into an ✕ and the label reads **CLOSE**.
- **First session:** a slow gold pulse on the edge until the player has opened it once, the same treatment as the STORE button (L2793–2801).

### 2.2 The panel
- 316 × 662 at 1080p (scaled by `UIScale` on smaller screens, never below 0.8; compact rows below that, see §2.4). Attached to the right of the button by a small notch, so the two read as one object.
- **Header (the dossier):**
  - A manila strip 58 px tall: Paper 226,212,176 → 214,198,158, with a faint paper grain.
  - A folder tab sticking up at top-left reading **HQ · FILE 1**.
  - **HEADQUARTERS** typed in Special Elite 21 (ink 38,34,30), with *1st TANK PLATOON · ORDERS & RECORDS* under it in pencil grey.
  - A crooked red **RESTRICTED** rubber stamp (168,36,30) and a paper clip.
  - All of it is lifted straight from `ReplicatedFirst.LoadingScreen` (INK, PENCIL, PAPER, RED, `Enum.Font.SpecialElite`, the clip, the stamp), so the menu and the loading screen are one family.
- **Body:** HQ dark (28,30,26 → 23,26,20) with a gold hairline under the header, matching the HQ window (`win`, L391–443) so the panel and the window it opens look like one set.
- **Groups:** four labelled sections. Labels are small gold Gotham Black, tracked, with a faint rule.

| Group | Rows (key) | Sub-line (PC only) | Live marker on the row |
|---|---|---|---|
| SUPPLY | CRATES (G) | Open supply crates | Blue **"n FREE"** pill while `FreeCrates > 0` (attribute already published, `Missions` L66) |
| | MISSIONS (L) | Daily and weekly orders | Red count = `MissionsReady` (daily login included) |
| PLATOON | INVENTORY (T) | Your tanks and platoon slots | |
| | UPGRADES (U) | The factory | |
| | MASTERY (J) | Master each tank | |
| THE WAR | CAMPAIGNS (O) | Choose your front | |
| | INDEX (N) | Every vehicle of the war | |
| | REBIRTH (no key) | Begin the war again | Purple glow and a **READY** pill when `CanRebirth` |
| COMMAND | PARTY (Y) | Co-op with friends | Gold **n/3** pill while in a party (PartyClient's existing badge) |
| | SETTINGS (P) | Sound, graphics, hints | |

- **Rows:** 300 × 44, each laid out left to right as follows:
  - a 4 px accent bar in the item's existing dock colour;
  - a 28 × 28 icon well filled with that colour, holding the existing sheet icon;
  - the name in Gotham Bold 15 with the sub-line under it in Gotham 11, dim;
  - the live marker, then the key chip on the right.
- **Row states:**
  - **Hover** (mouse): the row lightens (40,43,37 → 52,56,41), the accent bar turns gold, a 1.5 px gold edge and a gold **›** appear.
  - **Pad focus:** the existing `PadSelection` 3 px gold frame (GamepadControls L147–150).
  - **Open tab:** the gold bar stays lit, as `dockMarks` does today.
- **Order** groups related things. It changes the old top-to-bottom order a little: Upgrades moves up beside Inventory, Campaigns moves down beside Index. `PAD_TABS` (the window's LB/RB order) is reordered to match, so the panel and the window agree.
- **Footer:** one dim line, *Click to open · Esc or C to close*, which swaps to the pad glyphs on a controller.

### 2.3 Opening and closing (smooth but quick)
| Event | What moves | Time | Easing |
|---|---|---|---|
| Open | Panel reveals from behind the button. Its holder frame has `ClipsDescendants`; the panel slides from x −316 to 0. | **160 ms** | Quint Out |
| Open | Rows: text fades in and slides 8 px, each row 10 ms after the one above | 120 ms each, all settled by **≈ 210 ms** | Quad Out |
| Open | Button: bars → ✕, tile → brass | 160 ms | Quint Out |
| Close | Panel slides back, no stagger | **120 ms** | Quad In |
| Pick an option | Panel closes (120 ms) **while** the HQ window opens. No waiting on the animation. | | |

- Clicking is never blocked by an animation: a second press during the tween reverses it from where it is.
- **No `CanvasGroup`.** A clip reveal plus per-label transparency is cheap on phones; a CanvasGroup renders to a texture and costs memory.
- **Closes on:** MENU again, C, Esc, picking an option, clicking or tapping outside, B on a pad, and starting to drive.
- **Clicking outside:** a transparent full-screen catcher behind the panel takes the click **and swallows it**, so closing the menu never also sends the platoon somewhere.

### 2.4 Screen sizes (PC)
| Height (usable) | Panel | Rows |
|---|---|---|
| ≥ 900 | 316 × 662, scale 1 | 44 px, sub-lines shown |
| 700–900 | UIScale `min(1, (H − 40) / 662)` ≥ 0.8 | 44 px |
| < 700 (720p window, small laptop) | Compact: rows 34 px, sub-lines hidden, panel ≈ 316 × 470 | 34 px |

- **During the tutorial** the panel's top is clamped to y ≥ 244, so it sits under the tutorial step box and never behind it. The box is drawn above Garage (DisplayOrder 61 > 5).
- **The HQ window** (820 wide, centred) starts at x ≥ 230 even at 1280 × 720, so the MENU button (x 16–88) is never under it. The button stays visible while a window is open: clicking it closes the window and opens the panel, which is the quickest route to a different option.

### 2.5 Shortcuts that stay
**All of them:** G, L, T, J, N, U, O, P (window tabs), Y (party), B and V (support), H (tutorial), M (map), F (drive), Tab (scoreboard). The panel is the way in for people who don't know the keys; the keys stay for those who do. Each row shows its key chip, so the panel also teaches them. **C** is new and toggles the panel.

C is free outside a tank. Inside a tank it is TankDriver's free-look (L716), but the menu is hidden and hotkeys are off while driving, so there is no clash.

### 2.6 Badges
- **On the MENU button**, one badge only, so the closed state stays calm:
  - **Red number** = `MissionsReady`, the only "you have something to claim" count. It already includes the daily login reward, so a Daily Reward the player closed without claiming would still show here (it can't be lost: closing the pop-up claims it, L2902–2906).
  - Otherwise a **small gold dot** if something wants a look: free crates waiting (`FreeCrates > 0`), Rebirth ready (`CanRebirth`), or the menu not yet opened this profile.
- **On the rows:** each row carries its own marker (table in §2.2). The badge layer (L2809–2844) already positions badges against their button each frame and hides them when the button is hidden, so the row badges vanish with the panel and the MENU badge takes over. No new system is needed.
- **"New item" markers** (a NEW tag on INVENTORY or INDEX for an unseen tank) **don't exist today.** `state.Seen` exists (L515) but there's no unseen-tank flag. They are left out of this proposal and listed as an owner question.

### 2.7 Tutorial
- **Step 6** ("Buy slot #2, then open a crate", Tutorial L304–313) points at `findGui("Garage", "Platoon")`, then `"Crates"`. `findGui` skips hidden objects (L240–252), so **with the panel shut the pointer would vanish and the new player would have no arrow.** Fix: a small helper that returns the row if it is shown and otherwise **the MENU button**. The pointer then walks MENU → INVENTORY → Unlock → MENU → CRATES → Open. The key hints (T, G) stay, because those keys still work.
- This costs the step about two extra clicks (≈ 2–3 s on the measured ~30 s slot-and-crate part).
- The rows keep their ids as instance names (`Crates`, `Platoon`, …), so nothing else in the Tutorial changes.
- **On a phone**, the tutorial box would cover the open panel (it draws above it). While the panel is open on a small screen, the box tucks into its peek tab; the pointers stay, since they are what the player needs right then.

### 2.8 Party and Admin
- **Party** stays a row (COMMAND group) named `Party`, so PartyClient's by-name lookup (L86) still finds it and its n/3 badge lands on the row.
- **ADMIN** stays where it is (bottom-left on PC, top-left on a phone). It is admin-only, it isn't a player option, and it shouldn't be one tap from a player's main menu. The panel on PC ends at y ≈ 871 at 1080p, clear of ADMIN at y 1038.

### 2.9 States (what the MENU button does)
| State | MENU button | Panel |
|---|---|---|
| On foot or commanding | Shown | Opens and closes normally |
| **Driving a tank** (`Driving`) | **Hidden** (fades out in 120 ms) | Closes if open. Hotkeys stay off (L2745). Driving outranks menus (Design Decisions, 5 Dec). |
| In the factory (`InFactory`) | Hidden (as the dock today) | Closed |
| Theatre map open | Hidden (as the STORE button, L2803–2806) | Closed |
| Crate cinematic or film playing | Hidden | Closed |
| HQ window open | Shown (click: close window, open panel) | Closed |
| Settings window open | Shown, but opening the panel first closes Settings (Settings keeps its "nothing else opens" rule) | |
| Placing an emplacement (`Targeting`) | Shown, but C and RB are ignored (the shoulder buttons turn the emplacement, L2750) | |

---

## 3. Platforms

### 3.1 PC
Mouse: click MENU, then click a row. Keyboard: C toggles the panel, ↑/↓ move a highlight, Enter opens, Esc closes. All letter shortcuts still work with the panel shut. Hover feedback is on every row.

### 3.2 Console
**Which button: RB.** It is already labelled "Menu" in the on-screen button guide (GamepadControls L46) and on the old dock, so there's nothing new to learn. Start/Menu is Roblox's own and can't be used; View is the cursor toggle.

**Focus order:**
- The panel opens with the gold selection on the **last option used this session** (first time: CRATES).
- D-pad or left stick up/down walks the rows in panel order and wraps (SETTINGS ↓ → CRATES). Section labels are skipped.
- A opens, B closes, RB closes.

**How it fits "one button, one action" (2026-12-05).** The open panel is the "open menu or map" context. It ranks above commanding and below driving and aiming support:

| Button | Commanding, nothing open | **Panel open** | HQ window open | Driving |
|---|---|---|---|---|
| RB | Open the panel *(was: open window on Crates)* | Close the panel | Next tab (unchanged) | Smoke (unchanged; menu hidden) |
| LB | Support (unchanged) | **Nothing** (sunk) | Previous tab (unchanged) | Coax MG (unchanged) |
| A | Select / target | **Open the focused option** | Press the focused button | Tank |
| B | Deselect | **Close the panel** | Close the window | Tank |
| D-pad | Pick tank / all / return | **Move the focus** | Move the focus | Tank |
| X, Y, RT, LT, L3, R3 | Platoon actions | **Nothing** (sunk) | (as today) | Tank |

Each button does exactly one thing in each context. To make sure nothing underneath sees a press, the panel binds A, B, D-pad, RB, LB, X and Y through `ContextActionService:BindActionAtPriority` at High + 50 and **sinks** them while it is open, the same way the Daily Reward card already does (L2909–2914). Otherwise SquadClient's D-pad (tank pick, L822–825) and B (deselect, L829) could also fire.

**Trade-off:** reaching Crates goes from one press (RB) to two (RB, A). In return Settings, Upgrades and Party become reachable on a pad without the virtual cursor, which they aren't today.

### 3.3 Phone
- **The button:** 56 × 56 pt, left edge, inside the device safe area (x ≥ safe inset + 8; about 47 pt on a notched iPhone in landscape). It sits vertically at about 45 % of the usable height:
  - below the tutorial box (which ends about 150 pt down on a phone);
  - above the thumbstick's resting area (MobileLayout keeps the bottom-left 150 pt clear, `SIDE`, L23).
  - From the bottom-left corner that is about 220 pt of thumb travel, a comfortable reach for the left thumb.
- **The panel becomes a grid:** 2 columns × 5 rows of 153 × 48 pt tiles with 6 pt gaps, plus a 30 pt manila header strip, ≈ 330 × 312 pt. It fits the ≈ 350 pt usable height with the bottom safe area (home indicator, ≈ 21 pt) clear.
  - Tiles show icon and name only: no sub-lines, no key chips.
  - Every target is ≥ 44 pt: tiles 153 × 48, the button 56 × 56.
- **Scrim:** a 35 % dark scrim covers the rest of the screen. Tapping it closes the panel, and the tap is swallowed.
- **Who lays it out:** MenuClient lays the phone grid out itself from the `SmallScreen` attribute MobileLayout already sets (L206). MobileLayout must **leave the button and panel alone** (see §6).
- **Comparison:** today's dock is 10 targets of about 20 × 20 pt; the new design is 1 target of 56 × 56, then 10 of 153 × 48.

---

## 4. Mockup
`06 Client and UI/Menu Rework Mockup.svg`:
1. **Closed**, 1920 × 1080: base camp, full HUD, the MENU button with its badge and key chip.
2. **Open**, 1920 × 1080: the field-file panel, mouse hovering INVENTORY, live markers on CRATES, MISSIONS, REBIRTH and PARTY.
3. **Phone, closed and open**, 844 × 390 pt with the notch, safe-area lines, thumbstick and jump button: the 2 × 5 grid.
4. Strip: motion timeline, palette and type; row states with the controller hints; thumbnails of Options A, B and C.

It is a static drawing: it shows layout, colour and type, not the motion. Once built, the Coder or Tester should video-capture the open and close in Play on PC and on a phone emulator for the owner (House Rules: show, don't tell).

---

## 5. The options (a real choice for the owner)

| | **A. Field-file side panel** (recommended) | B. Radial (ring) menu | C. Full-height drawer |
|---|---|---|---|
| What | Button on the left; a 316 px panel slides out beside it with 10 rows in 4 groups | Hold or press MENU: 10 wedges in a ring around the button (or the screen centre); flick the stick or mouse to pick | Button on the left; a 420 px drawer covers the full height of the left third with large cards and live info (mission progress, rebirth progress, front) |
| Speed | 2 clicks; on pad RB + up to 5 moves + A | Fastest on a pad (RB + flick + release) | 2 clicks, a longer slide (≈ 250 ms) |
| Readability | Names, sub-lines, keys, live markers | 10 wedges is too many: labels get cramped, and more than about 8 options gets slow to aim | Best: room for progress bars and art |
| Phone | Grid, all targets ≥ 44 pt | Poor: the thumb covers the ring, edge wedges are hard to reach | Good: big cards |
| Covers the battlefield | Small: left 420 px | Medium, centre-screen if centred | **Large:** the left third, plus a scrim |
| Fits the WW2 dossier style | Strong (manila header, typed, stamped) | Weak (reads as a modern shooter) | Strong (could be a full open dossier) |
| Work | Medium (≈ 300 lines in MenuClient plus small edits elsewhere) | Medium–high (custom ring hit-testing, a separate phone layout) | High (new content per row, more data pulled) |
| Risk | Low: reuses dock data, badges and handlers | Medium | Medium: heavier on phones, overlaps the tutorial box and ADMIN |

**Recommendation: A.**
- It is the smallest change that solves the real problems: clutter on PC, unreachable options on a pad, 20 pt targets on a phone.
- It keeps every shortcut and looks most like the game's own loading-screen dossier.
- C is a good *later* step if the owner wants the menu to show progress. A's rows can grow into C's cards without changing the structure.

---

## 6. What the Coder would change (rough)

**`SPS.MenuClient`** (main work):
1. **Replace the dock** (L229–345) with `MenuButton` (TextButton) and `MenuPanel` (Frame inside a clipping holder), both inside the `Garage` ScreenGui.
   - Keep the `DOCK` table as the data source and add `Group` and `Sub` fields.
   - Build rows named by id, and keep `dockBtns[id] = row` so the click handler (L2726–2731), the Missions badge (L2825), the Rebirth glow (L2965–2983) and `dockMarks` keep working unchanged.
   - Remove the hover-widen `RenderStepped` (L315–321).
2. **Open and close:** `setMenu(open)`, with the tweens in §2.3, a `MenuOpen` attribute on `gui`, the swallowing outside-click catcher, and the hide rules in §2.9 (watch `Driving`, `InFactory`, the map's `MapPanel`, `CrateCinematic`).
3. **Input** (L2736–2773):
   - Add C to toggle.
   - RB opens or closes the panel when no window is open; inside the window LB and RB are unchanged.
   - While the panel is open, a `ContextActionService` bind at High + 50 sinks A, B, X, Y, the D-pad, LB and RB, and handles them.
   - Set `GuiService.SelectedObject` to the last-used row and wire `NextSelectionUp` / `NextSelectionDown` with wrap-around.
   - Add a `Driving` check to the click path as well.
4. **Badges** (L2809–2849): a `badge(menuBtn, 18)` for `MissionsReady`, a gold dot for `FreeCrates` / `CanRebirth` / never-opened, a FREE pill on the Crates row, and a READY pill on Rebirth.
5. **`PAD_TABS`** (L2740) and the tab bar `TABS` (L467–468): reorder to match the panel groups.
6. **Phone layout:** when `player:GetAttribute("SmallScreen")`, build the 2-column grid and the 56 pt button, and offset by the device safe area.
   - The Garage GUI ignores the inset, so the left notch must be allowed for. Two ways:
     - (a) measure the safe area from a small probe ScreenGui with `ScreenInsets = DeviceSafeInsets`;
     - (b) move the button and panel into their own ScreenGui with that setting, and update the three lookups that expect them in Garage (Tutorial `findGui`, PartyClient L86, BadgeLayer).
   - **Not verified:** test on a notched-phone emulator.
7. Update the header comment (L1–15).

**Other scripts (small):**
- **`SPS.Tutorial`:** a `menuTarget(name)` helper for step 6 (L309–312), which falls back to `MenuButton` when the row is hidden. On small screens, collapse the box to its peek tab while `Garage.MenuOpen` is true.
- **`SPS.GamepadControls`:**
  - `menuOpen()` (L109–112) counts `MenuOpen`;
  - `menuRoot()` (L246–257) returns `MenuPanel` while it is open;
  - the guide row "Menu (next tab)" (L46) becomes "Menu".
- **`SPS.MobileLayout`:** the dock detection by shape (L105–116) no longer finds a dock. Make it skip `MenuButton` and `MenuPanel` by name, so it doesn't scale what MenuClient already lays out. The SUPPORT pair still matches its rule.
- **`SPS.PartyClient`:** none, if the row keeps the name `Party`. Optionally expose the party count as an attribute so the MENU gold dot can count it.

**Assets:** none needed. The menu glyph is drawn from frames; the row icons reuse `DOCK_ICONS` and the existing hand-drawn Campaigns and Party glyphs. Special Elite is a built-in `Enum.Font`.

**Builder / Film Unit:** nothing.

**Size:** about 300 lines touched in MenuClient and about 20 in each of the other three. One Coder session, then Tester (PC and pad) and Mobile Tester.

**Tester checklist:**
1. Open and close by click, C, Esc, RB, B, tapping outside, and starting to drive. An outside click must **not** issue a ground order.
2. Every row opens the right thing, including UPGRADES (factory), PARTY (sheet) and SETTINGS (lockout still works).
3. The badges: Missions count with a fresh daily login, FreeCrates via admin `FreeCrate`, CanRebirth, Party n/3.
4. Tutorial step 6 on a fresh profile (`TestFresh`): the pointer walks MENU → INVENTORY → Unlock → MENU → CRATES.
5. Pad: focus order and wrap; LB sunk while open; D-pad doesn't change the selected tank while the panel is open.
6. Phone at 844 × 390 with `ForceMobile`: targets ≥ 44 pt, nothing under the notch or home bar, the tutorial box tucks away.
7. 1280 × 720 PC window: compact rows, no overlap with the tutorial box.
8. Video capture of the open and close for the owner.

---

## 7. Open questions for the owner
1. **Option A, B or C?** Recommendation A.
2. **Label:** "MENU" (your word) or "HQ" (what the dock and window call it today)? Recommendation **MENU**: it is what a new player looks for.
3. **PC hotkey: C?** Free outside a tank. Alternatives: Tab, which would move the scoreboard off Tab (the Roblox norm for scoreboards), not recommended; or no hotkey at all.
4. **Console: RB opens the panel**, so Crates becomes RB + A instead of just RB. OK?
5. **Should the top-right STORE button also go into the panel**, or stay where it is? Recommendation: **leave it**. It is not on the left, and the earlier call put it next to Supplies "so the packs are easy to find" (L2784); the panel's CRATES row is right beside it in the window's tab bar anyway.
6. **NEW markers** for unseen tanks on INVENTORY or INDEX: wanted? They need a small "seen" flag in the profile (server work). Not in this proposal.

## 8. What was not checked
- Nothing was played, captured or built. The real window was owned by another session; read-only reads only.
- Whether pad A and B presses arrive as game-processed while `GuiService.SelectedObject` is set. That is why §3.2 says to sink them with ContextActionService rather than rely on it.
- The exact usable height and safe insets on real phones (Roblox top-bar height, notch inset). The phone figures use 844 × 390 pt with a ≈ 47 pt notch inset and a ≈ 21 pt home bar.
- The tween timings are design targets, not measured.

---

## 9. Design Decisions entry (ready to paste, PROPOSED)

```
## 2026-12-05: the HQ dock becomes one MENU button with a field-file panel (PROPOSED)
- **Call (PROPOSED, awaiting owner):** the ten always-visible HQ dock buttons on the left (Crates, Missions, Inventory, Mastery, Index, Upgrades, Rebirth, Campaigns, Settings, Party) are replaced by one MENU button on the left edge (72 × 72 PC, 56 × 56 phone; key C; RB on a controller). It opens a side panel styled as a field file (manila header, typed, stamped, as the loading screen) with the options in four groups (Supply, Platoon, The War, Command); 160 ms open, 120 ms close. Every old letter hotkey stays as a shortcut. One badge on the button (red = rewards to claim, gold dot = something to look at); each row keeps its own marker. The button hides while driving, in the factory, with the map open and during films. On a controller the open panel is the "open menu" context of the one-button-one-action rule: it takes A, B, the D-pad and the shoulders and sinks the rest. STORE stays under the Supplies counter; ADMIN stays where it is.
- **Why:** owner (5 Dec): one button for the menu that brings up the options, and it must look good. Also: the dock's buttons are about 20 × 20 pt on a phone (MobileLayout scales the 330 px dock to fit), under half the 44 pt minimum; Settings, Upgrades and Party can't be reached with the shoulder buttons on a pad; and the dock could be clicked while driving.
- **Notes:** [[Menu Rework Proposal]], [[HQ Menu]], [[Input and Platforms]], [[Tutorial]].
```
