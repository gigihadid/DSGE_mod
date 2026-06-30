"""Extension point for attaching real-time *empirical* data to model variables.

The models in this repository are theoretical: their variables (output gap,
inflation, the nominal interest rate, ...) have no live values inside the repo.
This module is the honest seam where a real-time feed would plug in, *without*
pretending the data already exists.

A data source maps a model variable to an observable series and returns its
latest value.  The reference implementation below is an offline stub; a real
deployment would subclass ``DataSource`` and, for example, call FRED:

    class FredSource(DataSource):
        def __init__(self, api_key):
            self.api_key = api_key
        def latest(self, series_id):
            # GET https://api.stlouisfed.org/fred/series/observations?...
            ...

and provide a mapping such as::

    MAPPING = {
        "pi":  "CPIAUCSL",   # inflation  -> CPI
        "i":   "FEDFUNDS",   # nominal rate -> federal funds rate
        "y":   "GDPC1",      # output     -> real GDP
        "n":   "PAYEMS",     # hours/employment
    }

Until such a source is configured, ``monitor.py`` deliberately monitors only
what genuinely changes in real time: the model source files themselves.
"""

from __future__ import annotations

from typing import Dict, Optional, Protocol


class DataSource(Protocol):
    """Anything that can return the latest observation for a series id."""

    def latest(self, series_id: str) -> Optional[float]:
        ...


# A canonical, model-agnostic mapping from common DSGE variable concepts to
# well-known FRED series.  Provided as documentation / a starting point; it is
# not wired into the monitor by default.
SUGGESTED_FRED_MAPPING: Dict[str, str] = {
    "inflation": "CPIAUCSL",
    "nominal interest rate": "FEDFUNDS",
    "output": "GDPC1",
    "consumption": "PCECC96",
    "investment": "GPDIC1",
    "hours": "HOANBS",
    "real wage": "LES1252881600Q",
    "government spending": "GCEC1",
    "unemployment": "UNRATE",
}


class OfflineStub:
    """A no-op data source used when no live feed is configured."""

    def latest(self, series_id: str) -> Optional[float]:  # noqa: D401
        return None
