# Economic Variable Monitor

A dependency-free Python tool that treats the whole `DSGE_mod` collection as one
interconnected system. It **scans** every Dynare `.mod` model in the repository,
**studies** how their variables are wired together through the model equations,
and **monitors** the corpus live for changes — answering the question:

> *Which set of variables (and the coefficients connecting them) does each
> agent — the policymaker, firms, and households — need to study and control?*

The premise is that in a general-equilibrium economy **everything is connected
to everything**. This tool makes that connectivity explicit and ranks it, so a
controller knows which variables move the system and through which channels.

## What it does

For every model it recovers:

| Step | Output |
| --- | --- |
| **Scrape** | Parses `var` / `varexo` / `parameters` declarations and the named `model;…end;` equations (handles `//`, `%`, `/* */` comments and `@#` macro directives). |
| **Study** | Builds an undirected, weighted **connectivity graph**: two variables share an edge when they appear in the same equation; the weight is how many equations they share. Parameters on those equations are recorded as the **coefficients** on each connection. |
| **Classify** | Sorts every variable into the agent that controls/watches it: **policy** (central bank + fiscal), **firm**, **household**, **exogenous** (shocks), or **market** (aggregate identities). |
| **Rank** | Scores each variable by weighted degree — its *systemic importance*. High-degree variables propagate widely and must be watched first. |
| **Report** | Per-agent **control matrices**, an **inter-agent influence matrix**, Markdown, JSON, per-model CSV edge lists, and optional Graphviz DOT graphs. |
| **Monitor** | A `watch` mode that re-scans on file changes and prints a live structural diff. |

## Usage

No installation, no third-party packages. From the repository root:

```bash
# Full corpus scan -> economic_monitor/output/{REPORT.md, analysis.json, edges/}
python -m economic_monitor analyze

# One model, with a Graphviz graph you can render:
python -m economic_monitor analyze --only Smets_Wouters_2007.mod --dot
dot -Tsvg economic_monitor/output/graphs/Smets_Wouters_2007.dot -o sw.svg

# Live monitoring: re-analyses whenever a .mod file changes
python -m economic_monitor watch --interval 5
```

Run the tests:

```bash
python -m unittest discover economic_monitor/tests
```

## Reading the output

* **Most systemic variables** — the variables with the highest connectivity.
  These are the levers: perturb them and the effect spreads furthest.
* **Inter-agent influence matrix** — total connection weight between sectors.
  The policymaker reads this first to see how policy variables reach firms and
  households.
* **Agent control matrices** — for each agent, the variables it owns ranked by
  systemic importance, the **coefficients** (parameters) that move each one, and
  the strongest **channels** (edges) to the rest of the economy.

A pre-generated scan of the whole repository is committed at
[`SAMPLE_REPORT.md`](SAMPLE_REPORT.md).

## On "live" data

These are *theoretical* models — their variables (the output gap, inflation, the
nominal rate) have no real-time values stored in the repo. So the honest meaning
of "live monitoring" here is watching the thing that actually changes in real
time: the model source. The seam for attaching **empirical** real-time data
(e.g. mapping `pi`→CPI, `i`→FEDFUNDS via FRED) is documented and left as an
explicit, un-faked extension point in [`datasource.py`](datasource.py).

## Layout

```
economic_monitor/
├── parser.py       # .mod -> structured Model objects
├── classify.py     # variable -> controlling agent (sector)
├── graph.py        # connectivity graph + control matrices
├── report.py       # Markdown / JSON / CSV / DOT renderers
├── monitor.py      # CLI: analyze + watch
├── datasource.py   # extension point for real-time empirical data
└── tests/          # unittest suite (no dependencies)
```
