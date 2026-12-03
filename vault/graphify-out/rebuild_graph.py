#!/usr/bin/env python3
"""Rebuild the ArmoredRNG knowledge graph. Run from the vault root:  python graphify-out/rebuild_graph.py

Pipeline (Graphify, same steps as its /graphify skill):
  1. structural (AST) extraction of every note: pages, headings, [[wikilinks]], tables
  2. semantic layer: graphify-out/semantic_layer.json - every game script and how the scripts use each other,
     written by Claude from the game's code (the host agent is Graphify's LLM; no API key)
  3. merge -> build -> cluster -> label communities -> report -> graph.json / graph.html / obsidian export
"""
import json, os, re, sys
from pathlib import Path
from collections import Counter

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "graphify-out"
os.chdir(ROOT)

from graphify.extract import extract
from graphify.build import build_from_json
from graphify.cluster import cluster, score_all
from graphify.analyze import god_nodes, surprising_connections, suggest_questions
from graphify.report import generate
from graphify.export import to_json, to_obsidian, to_canvas
from graphify.exporters.html import to_html

notes = sorted(p for p in ROOT.rglob("*.md") if "graphify-out" not in p.parts and ".obsidian" not in p.parts)
ast = extract([p.relative_to(ROOT) for p in notes])
for n in ast["nodes"]: n.setdefault("_origin", "ast")

# page node id by note title ("Tank Combat.md" -> id)
page = {}
for n in ast["nodes"]:
    lab = n.get("label") or ""
    if n.get("node_kind") == "page" or lab.endswith(".md"):
        page[lab[:-3] if lab.endswith(".md") else lab] = n["id"]

sem = json.loads((OUT / "semantic_layer.json").read_text(encoding="utf-8"))
nodes, edges = [], []
def sid(path): return "script_" + re.sub(r"[^a-z0-9]+", "_", path.lower()).strip("_")
for s in sem["scripts"]:
    nodes.append({"id": sid(s["path"]), "label": s["path"], "file_type": "code", "source_file": "10 Script Index/Script Index.md",
                  "source_location": None, "summary": s["what"], "size_kb": s["kb"], "_origin": "semantic"})
    for note in s["notes"]:
        if note in page:
            edges.append({"source": sid(s["path"]), "target": page[note], "relation": "documented_in", "confidence": "EXTRACTED",
                          "confidence_score": 1.0, "source_file": "10 Script Index/Script Index.md", "weight": 1.0, "_origin": "semantic"})
known = {sid(s["path"]) for s in sem["scripts"]}
for a, rel, b, conf in sem["relations"]:
    sa, sb = sid(a), sid(b)
    if sa in known and sb in known:
        edges.append({"source": sa, "target": sb, "relation": rel, "confidence": "EXTRACTED" if conf >= 1 else "INFERRED",
                      "confidence_score": conf, "source_file": "10 Script Index/Script Index.md", "weight": 1.0, "_origin": "semantic"})
    else:
        print("skip relation (unknown script):", a, b)

seen = {n["id"] for n in ast["nodes"]}
merged = {"nodes": ast["nodes"] + [n for n in nodes if n["id"] not in seen], "edges": ast["edges"] + edges,
          "hyperedges": [], "input_tokens": 0, "output_tokens": 0}
(OUT / ".graphify_extract.json").write_text(json.dumps(merged, indent=1, ensure_ascii=False), encoding="utf-8")

G = build_from_json(merged, root=str(ROOT), directed=False)
if G.number_of_nodes() == 0: sys.exit("empty graph")
communities = cluster(G)
cohesion = score_all(G, communities)

# community names: the best-connected note page in it (else its best-connected node), plain words
labels = {}
for cid, members in communities.items():
    pages = [m for m in members if G.nodes[m].get("node_kind") == "page" or str(G.nodes[m].get("label", "")).endswith(".md")]
    pool = pages or members
    best = max(pool, key=lambda m: G.degree(m))
    lab = str(G.nodes[best].get("label", best))
    lab = lab[:-3] if lab.endswith(".md") else lab
    labels[cid] = lab.split(".")[-1] if lab.startswith(("RS.", "SS.", "SPS.", "SSS.")) else lab
dup = Counter(labels.values())
for cid in labels:
    if dup[labels[cid]] > 1: labels[cid] = f"{labels[cid]} ({cid})"

gods = god_nodes(G)
surprises = surprising_connections(G, communities)
questions = suggest_questions(G, communities, labels)
detection = {"total_files": len(notes), "total_words": sum(len(p.read_text(encoding="utf-8").split()) for p in notes),
             "files": {"document": [str(p.relative_to(ROOT)) for p in notes]}, "warning": None}
tokens = {"input": 0, "output": 0}
to_json(G, communities, str(OUT / "graph.json"), community_labels=labels, force=True)
(OUT / "GRAPH_REPORT.md").write_text(generate(G, communities, cohesion, labels, gods, surprises, detection, tokens, str(ROOT), suggested_questions=questions), encoding="utf-8")
(OUT / ".graphify_labels.json").write_text(json.dumps({str(k): v for k, v in labels.items()}, ensure_ascii=False), encoding="utf-8")
to_html(G, communities, str(OUT / "graph.html"), community_labels=labels)
# Graphify's one-note-per-node Obsidian export is written OUTSIDE this vault on purpose: its notes share names with
# the real notes (Bug Log, Changelog, Area System...) and would make every [[wikilink]] ambiguous. Pass a folder:
#   python graphify-out/rebuild_graph.py --obsidian-dir "C:/Users/Bean Lord/Documents/ArmoredRNG-graph"
n = 0
if "--obsidian-dir" in sys.argv:
    od = Path(sys.argv[sys.argv.index("--obsidian-dir") + 1])
    n = to_obsidian(G, communities, str(od), community_labels=labels, cohesion=cohesion)
    to_canvas(G, communities, str(od / "graph.canvas"), community_labels=labels)
print(f"Graph: {G.number_of_nodes()} nodes, {G.number_of_edges()} edges, {len(communities)} communities; graph-vault export: {n} notes")
