"""Classify variables by the economic agent that watches or controls them.

DSGE models are built around a small number of decision makers.  We sort every
variable into one of these sectors so that each agent can be handed the subset
of the system it actually cares about:

* ``HOUSEHOLD``   -- the consumer/worker: consumption, labour, wages, bonds,
                     money holdings, the Euler equation, marginal utility.
* ``FIRM``        -- the producer: output, capital, investment, marginal cost,
                     markups, prices, Tobin's Q, dividends, profits.
* ``POLICY``      -- the policymaker (central bank + fiscal authority): the
                     nominal interest rate, inflation target, the Taylor rule,
                     government spending, taxes, debt, money growth.
* ``EXOGENOUS``   -- the shock processes and their innovations: technology,
                     preference, policy and disaster shocks.
* ``MARKET``      -- economy-wide objects: resource constraints, market
                     clearing, aggregate accounting identities.

The classification is keyword based and operates on the ``long_name`` (when
present) and the symbol name itself.  Keyword matching is necessarily a
heuristic; ``classify_symbol`` therefore also returns the matched keyword so a
reviewer can see *why* a variable landed where it did.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from enum import Enum
from typing import List, Optional, Tuple

from .parser import Symbol


class Sector(str, Enum):
    HOUSEHOLD = "household"
    FIRM = "firm"
    POLICY = "policy"
    EXOGENOUS = "exogenous"
    MARKET = "market"
    UNCLASSIFIED = "unclassified"


# Keyword -> sector.  Order within a sector does not matter; across sectors we
# resolve ties by the priority list in ``_SECTOR_PRIORITY`` below.  Keywords are
# matched as whole words (case-insensitive) against the long_name, and as
# substrings against the short symbol name.
SECTOR_KEYWORDS = {
    Sector.POLICY: [
        "interest rate", "nominal interest", "policy rate", "taylor",
        "monetary policy", "inflation", "inflation target", "price level",
        "government", "govt", "fiscal", "tax", "transfer", "public",
        "debt", "deficit", "money growth", "money supply", "nominal money",
        "central bank", "policy shock", "policy rule",
    ],
    Sector.FIRM: [
        "output", "production", "capital", "investment", "marginal cost",
        "markup", "price", "dividend", "profit", "tobin", "firm",
        "producer", "intermediate", "value of the firm", "entrant",
        "incumbent", "marginal product", "real wage", "rental rate",
        "capacity utilization", "utilization", "depreciation",
    ],
    Sector.HOUSEHOLD: [
        "consumption", "consumer", "household", "labor", "labour", "hours",
        "hours worked", "wage", "utility", "marginal utility", "euler",
        "bond", "saving", "deposit", "money holding", "real money",
        "leisure", "preference", "discount", "lagrange multiplier",
        "lambda", "stochastic discount",
    ],
    Sector.EXOGENOUS: [
        "shock", "innovation", "ar(1)", "ar1", "disturbance", "technology",
        "tfp", "productivity", "disaster", "uncertainty", "volatility",
        "stochastic process", "exogenous",
    ],
    Sector.MARKET: [
        "resource constraint", "market clearing", "aggregate", "gdp",
        "national", "trade balance", "current account", "net exports",
        "equilibrium", "economy", "gross domestic",
    ],
}

# When several sectors match, prefer the more specific decision maker.  Policy
# and the real-side agents win over the generic EXOGENOUS/MARKET buckets.
_SECTOR_PRIORITY = [
    Sector.POLICY,
    Sector.FIRM,
    Sector.HOUSEHOLD,
    Sector.EXOGENOUS,
    Sector.MARKET,
]


@dataclass
class Classification:
    sector: Sector
    matched: str  # the keyword that produced the match ('' if none)


def _word_match(keyword: str, haystack: str) -> bool:
    return re.search(r"(?<![a-z])" + re.escape(keyword) + r"(?![a-z])", haystack) is not None


def classify_symbol(symbol: Symbol) -> Classification:
    """Assign a sector to a single symbol.

    Shocks (``varexo``) are always exogenous regardless of their name.  For
    everything else we score each sector by keyword hits and break ties using
    ``_SECTOR_PRIORITY``.
    """
    if symbol.kind == "varexo":
        return Classification(Sector.EXOGENOUS, "varexo")

    long_name = (symbol.long_name or "").lower()
    short = symbol.name.lower()

    hits: List[Tuple[Sector, str]] = []
    for sector in _SECTOR_PRIORITY:
        for kw in SECTOR_KEYWORDS[sector]:
            if long_name and _word_match(kw, long_name):
                hits.append((sector, kw))
                break
            # short-name substring match only for multi-character keywords to
            # avoid spurious single-letter collisions
            if len(kw) >= 3 and kw.replace(" ", "_") in short:
                hits.append((sector, kw))
                break

    if not hits:
        # Parameters with no descriptive name are usually structural; leave
        # them unclassified rather than guessing.
        return Classification(Sector.UNCLASSIFIED, "")

    # honour priority order
    for sector in _SECTOR_PRIORITY:
        for s, kw in hits:
            if s == sector:
                return Classification(sector, kw)
    return hits[0]


def classify_model(symbols) -> dict:
    """Return ``{symbol_name: Classification}`` for an iterable of symbols."""
    return {s.name: classify_symbol(s) for s in symbols}
