"""Economic Variable Monitor for the DSGE_mod corpus.

A dependency-free toolkit that scans the Dynare ``.mod`` models in this
repository, extracts every declared variable, shock and parameter, maps how
they are wired together through the model equations (the "coefficient
connections"), classifies each variable by the agent that watches or controls
it (policymaker / firm / household), and reports the matrices that matter for
each agent.

The package is intentionally written against the Python standard library only
so it runs unchanged on any machine that already has Python 3.8+, including the
CI runners and the machines of researchers who otherwise only use
MATLAB/Octave + Dynare.
"""

from .parser import Model, Symbol, Equation, parse_file, parse_corpus
from .classify import Sector, classify_symbol, SECTOR_KEYWORDS
from .graph import ConnectivityGraph, build_graph

__all__ = [
    "Model",
    "Symbol",
    "Equation",
    "parse_file",
    "parse_corpus",
    "Sector",
    "classify_symbol",
    "SECTOR_KEYWORDS",
    "ConnectivityGraph",
    "build_graph",
]

__version__ = "0.1.0"
