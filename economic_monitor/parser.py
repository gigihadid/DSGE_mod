"""Parsing of Dynare ``.mod`` files into structured model objects.

The parser is deliberately lenient.  Dynare's preprocessor language is large
and we do not need to evaluate it -- we only need to recover, for every model:

* the declared endogenous variables (``var``), exogenous shocks (``varexo`` /
  ``varexo_det``) and parameters,
* their human readable ``long_name`` where present,
* the (named) model equations, and
* which declared symbols occur in each equation.

That last piece is what lets us treat the model as a graph: two variables are
"connected" when they appear together in at least one equation, and a parameter
is the literal coefficient on that connection.
"""

from __future__ import annotations

import os
import re
from dataclasses import dataclass, field
from typing import Dict, List, Optional, Iterable


# --------------------------------------------------------------------------- #
# Data model
# --------------------------------------------------------------------------- #
@dataclass
class Symbol:
    """A declared name in a model: a variable, a shock or a parameter."""

    name: str
    kind: str  # 'var' | 'varexo' | 'parameter'
    long_name: str = ""
    latex: str = ""

    @property
    def label(self) -> str:
        return self.long_name or self.name


@dataclass
class Equation:
    """One equation from the ``model; ... end;`` block."""

    index: int
    name: str            # the [name='...'] tag, or '' if untagged
    text: str            # the raw equation text (comments/macros stripped)
    symbols: List[str] = field(default_factory=list)  # declared names occurring


@dataclass
class Model:
    """A fully parsed ``.mod`` file."""

    name: str
    path: str
    symbols: Dict[str, Symbol] = field(default_factory=dict)
    equations: List[Equation] = field(default_factory=list)

    # convenience views ---------------------------------------------------- #
    def by_kind(self, kind: str) -> List[Symbol]:
        return [s for s in self.symbols.values() if s.kind == kind]

    @property
    def variables(self) -> List[Symbol]:
        return self.by_kind("var")

    @property
    def shocks(self) -> List[Symbol]:
        return self.by_kind("varexo")

    @property
    def parameters(self) -> List[Symbol]:
        return self.by_kind("parameter")


# --------------------------------------------------------------------------- #
# Comment / macro stripping
# --------------------------------------------------------------------------- #
_BLOCK_COMMENT = re.compile(r"/\*.*?\*/", re.DOTALL)
_LINE_COMMENT = re.compile(r"//.*$")


def strip_noise(text: str) -> str:
    """Remove block comments, line comments and preprocessor directives.

    ``%`` comments are only stripped when ``%`` is the first non-space
    character on a line, so a stray ``%`` inside a LaTeX ``long_name`` does not
    swallow the rest of the line.  ``@#`` preprocessor lines are dropped, which
    keeps the *union* of all conditional declarations -- exactly what we want
    when cataloguing every variable a model can use.
    """
    text = _BLOCK_COMMENT.sub(" ", text)
    out: List[str] = []
    for line in text.split("\n"):
        stripped = line.lstrip()
        if stripped.startswith("@#") or stripped.startswith("%"):
            continue
        line = _LINE_COMMENT.sub("", line)
        out.append(line)
    return "\n".join(out)


# --------------------------------------------------------------------------- #
# Declaration blocks
# --------------------------------------------------------------------------- #
# match a declaration keyword followed by everything up to the terminating ';'
_DECL_RE = re.compile(
    r"\b(?P<kw>varexo_det|varexo|parameters|var)\b(?![\w(])(?P<body>.*?);",
    re.DOTALL,
)
_LATEX_RE = re.compile(r"\$[^$]*\$")
# a name followed by an optional (long_name='...') clause
_NAME_RE = re.compile(
    r"(?P<name>[A-Za-z_]\w*)\s*(?:\(\s*long_name\s*=\s*'(?P<ln>[^']*)'[^)]*\))?"
)

_KW_TO_KIND = {
    "var": "var",
    "varexo": "varexo",
    "varexo_det": "varexo",
    "parameters": "parameter",
}


def _parse_declarations(text: str, model: Model) -> None:
    for m in _DECL_RE.finditer(text):
        kw = m.group("kw")
        kind = _KW_TO_KIND[kw]
        body = m.group("body")
        # capture latex pieces before we delete them, keyed by following name
        # (best-effort; the latex is decorative so we do not depend on it)
        body_no_latex = _LATEX_RE.sub(" ", body)
        for nm in _NAME_RE.finditer(body_no_latex):
            name = nm.group("name")
            if name in ("long_name",):
                continue
            long_name = nm.group("ln") or ""
            existing = model.symbols.get(name)
            if existing is None:
                model.symbols[name] = Symbol(name=name, kind=kind, long_name=long_name)
            elif long_name and not existing.long_name:
                existing.long_name = long_name


# --------------------------------------------------------------------------- #
# Model block
# --------------------------------------------------------------------------- #
_MODEL_BLOCK = re.compile(
    r"\bmodel\b\s*(?:\([^)]*\))?\s*;(?P<body>.*?)\bend\s*;", re.DOTALL
)
_TAG_NAME = re.compile(r"name\s*=\s*'([^']*)'")
_TAG_BLOCK = re.compile(r"\[[^\]]*\]")


def _parse_model_block(text: str, model: Model) -> None:
    m = _MODEL_BLOCK.search(text)
    if not m:
        return
    body = m.group("body")

    # Build one matcher for all declared symbols (longest names first so e.g.
    # 'log_y' is preferred over 'y').
    names = sorted(model.symbols.keys(), key=len, reverse=True)
    sym_re = None
    if names:
        sym_re = re.compile(
            r"(?<![A-Za-z0-9_])(" + "|".join(re.escape(n) for n in names) + r")(?![A-Za-z0-9_])"
        )

    idx = 0
    for raw in body.split(";"):
        chunk = raw.strip()
        if not chunk:
            continue
        # a chunk may carry one or more [..] tags; pull the name then drop tags
        name_match = None
        for tag in _TAG_BLOCK.findall(chunk):
            nm = _TAG_NAME.search(tag)
            if nm:
                name_match = nm.group(1)
                break
        eq_text = _TAG_BLOCK.sub("", chunk).strip()
        if not eq_text:
            continue  # tag-only fragment; the equation is the next chunk
        occurring: List[str] = []
        if sym_re is not None:
            seen = set()
            for sm in sym_re.finditer(eq_text):
                s = sm.group(1)
                if s not in seen:
                    seen.add(s)
                    occurring.append(s)
        model.equations.append(
            Equation(index=idx, name=name_match or "", text=eq_text, symbols=occurring)
        )
        idx += 1


# --------------------------------------------------------------------------- #
# Public API
# --------------------------------------------------------------------------- #
def parse_text(text: str, name: str, path: str = "") -> Model:
    clean = strip_noise(text)
    model = Model(name=name, path=path)
    _parse_declarations(clean, model)
    _parse_model_block(clean, model)
    return model


def parse_file(path: str) -> Model:
    with open(path, "r", encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    name = os.path.splitext(os.path.basename(path))[0]
    return parse_text(text, name=name, path=path)


def find_mod_files(root: str) -> List[str]:
    out: List[str] = []
    for dirpath, _dirnames, filenames in os.walk(root):
        if os.sep + ".git" in dirpath:
            continue
        for fn in filenames:
            if fn.endswith(".mod"):
                out.append(os.path.join(dirpath, fn))
    return sorted(out)


def parse_corpus(root: str, paths: Optional[Iterable[str]] = None) -> List[Model]:
    if paths is None:
        paths = find_mod_files(root)
    models: List[Model] = []
    for p in paths:
        try:
            models.append(parse_file(p))
        except Exception as exc:  # pragma: no cover - defensive
            # A single malformed file must not take the whole scan down.
            print(f"[economic_monitor] WARNING: failed to parse {p}: {exc}")
    return models
