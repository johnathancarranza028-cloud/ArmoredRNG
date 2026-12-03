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
   - Subtitles only. No music in crates or films.
   - Historically accurate.
   - No overlapping parts.
   - Check turrets from directly above.

## Layout
| Folder | What's in it |
|---|---|
| `00 Meta` | House Rules, Open Work, Changelog, Design Decisions, Bug Log |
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
