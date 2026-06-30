"""Build the connectivity graph and the agent control matrices.

The guiding idea behind this tool -- *everything is connected to everything* --
is made concrete here.  For a single model we build an undirected, weighted
co-occurrence graph over the endogenous variables:

    weight(i, j) = number of equations in which variable i and variable j
                   both appear.

From that graph we derive:

* **systemic ranking** -- the weighted degree (sum of edge weights) of each
  variable.  High-degree variables are the ones a controller must watch because
  perturbing them propagates widely.
* **agent control matrices** -- for each sector (policymaker / firm / household)
  the variables it owns, ranked by systemic importance, together with the
  channels (edges) through which it reaches the rest of the economy.
* **parameter incidence** -- which parameters (the literal coefficients) sit on
  the equations connecting each variable, i.e. the knobs available to move it.
"""

from __future__ import annotations

from collections import defaultdict
from dataclasses import dataclass, field
from typing import Dict, List, Tuple

from .parser import Model
from .classify import Sector, classify_symbol, Classification


@dataclass
class ConnectivityGraph:
    model_name: str
    variables: List[str]
    # adjacency[(a, b)] = weight, stored with a < b
    adjacency: Dict[Tuple[str, str], int] = field(default_factory=dict)
    degree: Dict[str, int] = field(default_factory=dict)
    classification: Dict[str, Classification] = field(default_factory=dict)
    param_incidence: Dict[str, List[str]] = field(default_factory=dict)
    density: float = 0.0

    # -- queries ---------------------------------------------------------- #
    def neighbors(self, var: str) -> List[Tuple[str, int]]:
        out = []
        for (a, b), w in self.adjacency.items():
            if a == var:
                out.append((b, w))
            elif b == var:
                out.append((a, w))
        return sorted(out, key=lambda t: (-t[1], t[0]))

    def ranked(self) -> List[Tuple[str, int]]:
        return sorted(self.degree.items(), key=lambda t: (-t[1], t[0]))

    def sector_members(self, sector: Sector) -> List[str]:
        members = [
            v for v in self.variables
            if self.classification.get(v) and self.classification[v].sector == sector
        ]
        members.sort(key=lambda v: (-self.degree.get(v, 0), v))
        return members


def build_graph(model: Model) -> ConnectivityGraph:
    var_names = {s.name for s in model.variables}
    param_names = {s.name for s in model.parameters}

    graph = ConnectivityGraph(
        model_name=model.name,
        variables=sorted(var_names),
    )
    graph.classification = {s.name: classify_symbol(s) for s in model.symbols.values()}

    param_inc: Dict[str, set] = defaultdict(set)

    for eq in model.equations:
        eq_vars = [s for s in eq.symbols if s in var_names]
        eq_params = [s for s in eq.symbols if s in param_names]
        # variable-variable edges
        for i in range(len(eq_vars)):
            for j in range(i + 1, len(eq_vars)):
                a, b = sorted((eq_vars[i], eq_vars[j]))
                if a == b:
                    continue
                key = (a, b)
                graph.adjacency[key] = graph.adjacency.get(key, 0) + 1
        # parameters touching each variable in this equation
        for v in eq_vars:
            for p in eq_params:
                param_inc[v].add(p)

    # degrees
    deg: Dict[str, int] = {v: 0 for v in graph.variables}
    for (a, b), w in graph.adjacency.items():
        deg[a] = deg.get(a, 0) + w
        deg[b] = deg.get(b, 0) + w
    graph.degree = deg
    graph.param_incidence = {v: sorted(ps) for v, ps in param_inc.items()}

    n = len(graph.variables)
    possible = n * (n - 1) / 2 if n > 1 else 0
    graph.density = (len(graph.adjacency) / possible) if possible else 0.0
    return graph


def sector_cross_matrix(graph: ConnectivityGraph) -> Dict[Sector, Dict[Sector, int]]:
    """Aggregate edge weights between sectors.

    The (s, t) cell is the total weight of edges whose endpoints fall in
    sectors s and t.  This is the high-level "who influences whom" matrix a
    policymaker reads first.
    """
    sectors = list(Sector)
    mat = {s: {t: 0 for t in sectors} for s in sectors}
    for (a, b), w in graph.adjacency.items():
        sa = graph.classification.get(a)
        sb = graph.classification.get(b)
        if not sa or not sb:
            continue
        mat[sa.sector][sb.sector] += w
        if sa.sector != sb.sector:
            mat[sb.sector][sa.sector] += w
    return mat


def agent_control_matrix(graph: ConnectivityGraph, sector: Sector, top: int = 8) -> List[dict]:
    """Return the ranked control rows for one agent.

    Each row describes a variable the agent owns: its systemic degree, the
    parameters (coefficients) that move it, and its strongest connections to
    the rest of the economy.
    """
    rows: List[dict] = []
    for v in graph.sector_members(sector):
        neigh = graph.neighbors(v)[:5]
        rows.append(
            {
                "variable": v,
                "degree": graph.degree.get(v, 0),
                "label": _label(graph, v),
                "coefficients": graph.param_incidence.get(v, []),
                "connections": [
                    {
                        "variable": nb,
                        "weight": w,
                        "sector": graph.classification[nb].sector.value
                        if graph.classification.get(nb)
                        else "unclassified",
                    }
                    for nb, w in neigh
                ],
            }
        )
        if len(rows) >= top:
            break
    return rows


def _label(graph: ConnectivityGraph, var: str) -> str:
    # the graph does not hold long_names; callers that need labels pass the
    # model.  Kept minimal here to avoid a back-reference.
    return var
