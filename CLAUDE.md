# ArmoredRNG: instructions for Claude

This vault is the project memory for **ArmoredRNG**, the Roblox WW2 platoon game (place 137231521997520).

## Rules
1. **Read [[Home]] first.** Before any work, open `Home.md` and follow its links to the notes that cover the task.
2. **Search the knowledge graph before reading notes.**
   - Query the Graphify graph first: the `graphify` MCP tools (`query_graph`, `get_node`, `get_neighbors`, `shortest_path`), or `graphify query "<question>" --graph graphify-out/graph.json`.
   - Then open only the notes the graph points to.
3. **Log every change** in `00 Meta/Changelog.md`. Newest first, one bullet per change, naming the script, model or tool it touched.
4. **Write down every design call** in `00 Meta/Design Decisions.md`: the date, the call, why, and which notes it touches.
5. **Write the cause of every bug you fix** in `00 Meta/Bug Log.md`, as symptom → **cause** → fix → where. A fix without a cause isn't finished.
6. **Keep the notes true.** When code changes what a note says, update that note in the same session. Tick off `00 Meta/Open Work.md`.
7. **Rebuild the graph after big changes:**
   - A big change is new notes, a new system, or a reworked system.
   - Run `graphify update .` from the vault root, or re-run the build script.
   - Then re-export the graph into `graphify-out/`.
8. **Follow [[House Rules]]:**
   - Save the place, never publish.
   - Clean up before saving.
   - Subtitles only. Music only in Legendary+ films, licensed, never in crate openings.
   - Historically accurate.
   - No overlapping parts.
   - Check turrets from directly above.

## The agent team: the main session is the Director
The owner gives instructions to the main session. The main session acts as **Director**: it plans, sends tasks to the agents in `.claude/agents/`, checks their work and reports back. See [[Agent Team]].

- **Agents:** `designer`, `coder`, `builder`, `historian`, `tester`, `mobile-tester`, `critic`, `exploit-hunter`, and the Film Unit: `film-director`, `animator`, `vfx-artist`, `sound-designer`.
- **Plan in `00 Meta/Open Work.md`.** Break a request into tasks there before handing them out.
- **One writer per thing.** Never let two agents edit the same script, model or note at once. Reviewers that only read scripts (historian, exploit-hunter) can run in parallel.
- **One hands-on agent per Studio window.** Only one agent edits, plays or saves in a given Studio window at a time. Read-only agents (script reads, searches, inspection) can run alongside it.
- **Only the real place's window is ever saved.** v1538 was saved from a second Studio window the owner had open; what it changed is still unchecked (see Open Work). For parallel testing, use a local `.rbxl` test copy in a second window: test there, never save it to the cloud, and refresh it after each real save. Nothing made in the copy carries over.
- **Only the Director writes `00 Meta`** (Changelog, Design Decisions, Bug Log, Open Work), from the agents' reports, so parallel agents never clash there. The one exception is `00 Meta/Team Radio.md`: every agent and session posts short live updates there so the owner can follow along.
- **Ask the owner** before any design call, anything historically questionable, and before a film is built (storyboard approval). Don't ask about routine steps.
- **Usual order:** Designer (and Historian) → owner approves → Coder / Builder / Film Unit → Tester and Mobile Tester → Critic and Exploit Hunter → fix → Director cleans up and saves.
- **Saving is the Director's job:** after a finished task, do the House Rules cleanup, then `save_place`. Never publish.
- **Report to the owner** briefly: what's done, the version saved, and only the decisions that are theirs.
- **Show, don't tell (owner, 5 Dec).** The owner must see every model, prop, effect, animation and film change: captures from several angles, plus how it looks **in the game** (in battle, in the crate opening, in the film). Agents show captures in their sessions; the Director passes the key images on to the owner. Nothing visual is done until the owner has seen it.
- **Legendary+ films must each feel unique (owner, 5 Dec).** No shared scenery, staging or camera positions between films; real places, terrain, weather and time of day for each; the spectacle should match the rarity. See [[Design Decisions]].

## Layout
| Folder | What's in it |
|---|---|
| `00 Meta` | House Rules, Agent Team, Open Work, Changelog, Design Decisions, Bug Log |
| `01 Campaign and Fronts` | Campaigns, areas, events |
| `02 Tanks` | Catalog, rarity and crates, rig, running gear, armour, crew, damage |
| `03 Combat and AI` | Tank combat, squad orders, enemy armour and infantry, support, air war, ARV, destruction |
| `04 Economy and Progression` | Profiles, Supplies, upgrades, mastery, ranks, missions, monetisation |
| `05 Crates and Cutscenes` | Crate opening, legendary films, battle engine, cutscene kit |
| `06 Client and UI` | Menu, tank driver, FX and audio, day and night, input, tutorial |
| `07 Maps and World` | Map building tools |
| `08 Server and Sessions` | Sessions, admin and live ops |
| `09 Performance` | Performance |
| `10 Script Index` | Every script, with its note links |
| `graphify-out/` | The knowledge graph: `graph.json`, `graph.html`, `GRAPH_REPORT.md`, `semantic_layer.json` (scripts and how they use each other), and `rebuild_graph.py` |
