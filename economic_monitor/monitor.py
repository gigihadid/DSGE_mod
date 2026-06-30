"""Command line interface: scan once, or monitor the corpus live.

Two modes:

``analyze`` (default)
    Parse every ``.mod`` file, build the graphs, and emit a Markdown report,
    a JSON dump, per-model edge CSVs and (optionally) Graphviz DOT files.

``watch``
    Keep running and re-scan whenever a ``.mod`` file changes on disk, printing
    a live diff of what appeared, disappeared, or changed in the connectivity
    structure.  This is the honest meaning of "live monitoring" for a corpus of
    theoretical models: the thing that actually changes in real time is the
    model source.  Attaching empirical real-time data (e.g. FRED series for the
    observed counterparts of these variables) is a documented extension point
    in ``datasource.py`` — it is intentionally not faked here.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
from typing import Dict, List, Tuple

from .parser import find_mod_files, parse_file, parse_corpus
from .graph import build_graph
from .report import (
    model_to_dict,
    render_markdown,
    write_edges_csv,
    write_dot,
)


def _repo_root() -> str:
    # economic_monitor/monitor.py -> repo root is two levels up
    return os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


# --------------------------------------------------------------------------- #
# analyze
# --------------------------------------------------------------------------- #
def cmd_analyze(args: argparse.Namespace) -> int:
    root = args.root or _repo_root()
    out_dir = args.out
    os.makedirs(out_dir, exist_ok=True)

    paths = find_mod_files(root)
    if args.only:
        needle = args.only.lower()
        paths = [p for p in paths if needle in os.path.basename(p).lower()]
        if not paths:
            print(f"No .mod files matched --only '{args.only}'", file=sys.stderr)
            return 2

    print(f"[economic_monitor] scanning {len(paths)} model(s) under {root}")
    models_data: List[dict] = []
    edges_dir = os.path.join(out_dir, "edges")
    dot_dir = os.path.join(out_dir, "graphs")
    os.makedirs(edges_dir, exist_ok=True)
    if args.dot:
        os.makedirs(dot_dir, exist_ok=True)

    for p in paths:
        model = parse_file(p)
        graph = build_graph(model)
        models_data.append(model_to_dict(model, graph))
        write_edges_csv(graph, os.path.join(edges_dir, f"{model.name}.csv"))
        if args.dot:
            write_dot(graph, os.path.join(dot_dir, f"{model.name}.dot"))

    # sort models by number of connections (richest first) for the report
    models_data.sort(key=lambda m: -m["counts"]["edges"])

    report_path = os.path.join(out_dir, "REPORT.md")
    with open(report_path, "w", encoding="utf-8") as fh:
        fh.write(render_markdown(models_data))

    json_path = os.path.join(out_dir, "analysis.json")
    with open(json_path, "w", encoding="utf-8") as fh:
        json.dump({"models": models_data}, fh, indent=2)

    print(f"[economic_monitor] wrote {report_path}")
    print(f"[economic_monitor] wrote {json_path}")
    print(f"[economic_monitor] wrote per-model edge lists to {edges_dir}/")
    if args.dot:
        print(f"[economic_monitor] wrote Graphviz DOT files to {dot_dir}/")
    return 0


# --------------------------------------------------------------------------- #
# watch (live monitor)
# --------------------------------------------------------------------------- #
def _snapshot(root: str) -> Dict[str, dict]:
    """Return a lightweight structural fingerprint per model."""
    snap: Dict[str, dict] = {}
    for model in parse_corpus(root):
        graph = build_graph(model)
        # key by path (unique) since model names can collide across folders
        snap[model.path] = {
            "name": model.name,
            "vars": {s.name for s in model.variables},
            "edges": len(graph.adjacency),
            "top": [v for v, _ in graph.ranked()[:5]],
            "mtime": os.path.getmtime(model.path) if os.path.exists(model.path) else 0,
        }
    return snap


def _mtimes(root: str) -> Dict[str, float]:
    return {p: os.path.getmtime(p) for p in find_mod_files(root)}


def _diff_snapshots(old: Dict[str, dict], new: Dict[str, dict]) -> List[str]:
    msgs: List[str] = []
    for path in sorted(set(new) - set(old)):
        msgs.append(f"  + NEW MODEL  {new[path]['name']} ({len(new[path]['vars'])} vars)")
    for path in sorted(set(old) - set(new)):
        msgs.append(f"  - REMOVED    {old[path]['name']}")
    for path in sorted(set(old) & set(new)):
        o, n = old[path], new[path]
        name = n["name"]
        added = n["vars"] - o["vars"]
        removed = o["vars"] - n["vars"]
        if added:
            msgs.append(f"  ~ {name}: +vars {sorted(added)}")
        if removed:
            msgs.append(f"  ~ {name}: -vars {sorted(removed)}")
        if n["edges"] != o["edges"]:
            msgs.append(
                f"  ~ {name}: connections {o['edges']} -> {n['edges']}"
            )
        if n["top"] != o["top"]:
            msgs.append(f"  ~ {name}: systemic ranking {o['top']} -> {n['top']}")
    return msgs


def cmd_watch(args: argparse.Namespace) -> int:
    root = args.root or _repo_root()
    interval = max(1.0, args.interval)
    print(f"[economic_monitor] live monitor active on {root}")
    print(f"[economic_monitor] polling every {interval:.0f}s — Ctrl-C to stop")

    snapshot = _snapshot(root)
    print(f"[economic_monitor] baseline: {len(snapshot)} models, "
          f"{sum(s['edges'] for s in snapshot.values())} connections")
    prev_mtimes = _mtimes(root)

    try:
        while True:
            time.sleep(interval)
            cur_mtimes = _mtimes(root)
            if cur_mtimes == prev_mtimes:
                continue
            prev_mtimes = cur_mtimes
            new_snapshot = _snapshot(root)
            diffs = _diff_snapshots(snapshot, new_snapshot)
            stamp = time.strftime("%Y-%m-%d %H:%M:%S")
            if diffs:
                print(f"\n[{stamp}] change detected:")
                for line in diffs:
                    print(line)
            else:
                print(f"[{stamp}] files touched, structure unchanged")
            snapshot = new_snapshot
    except KeyboardInterrupt:
        print("\n[economic_monitor] stopped")
        return 0


# --------------------------------------------------------------------------- #
# argparse
# --------------------------------------------------------------------------- #
def build_parser() -> argparse.ArgumentParser:
    p = argparse.ArgumentParser(
        prog="economic_monitor",
        description="Scan, classify and monitor the DSGE_mod variable universe.",
    )
    sub = p.add_subparsers(dest="command")

    a = sub.add_parser("analyze", help="scan the corpus and write reports")
    a.add_argument("--root", default=None, help="repo root to scan (default: auto)")
    a.add_argument("--out", default=os.path.join(_repo_root(), "economic_monitor", "output"),
                   help="output directory")
    a.add_argument("--only", default=None, help="only models whose filename contains this")
    a.add_argument("--dot", action="store_true", help="also emit Graphviz DOT graphs")
    a.set_defaults(func=cmd_analyze)

    w = sub.add_parser("watch", help="live-monitor the corpus for changes")
    w.add_argument("--root", default=None, help="repo root to watch (default: auto)")
    w.add_argument("--interval", type=float, default=5.0, help="poll interval seconds")
    w.set_defaults(func=cmd_watch)

    return p


def main(argv: List[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    if not getattr(args, "command", None):
        # default to analyze with defaults
        args = parser.parse_args(["analyze"] + (argv or []))
    return args.func(args)


if __name__ == "__main__":
    raise SystemExit(main())
