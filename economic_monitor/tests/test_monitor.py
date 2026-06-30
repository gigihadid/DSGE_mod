"""Tests for the economic_monitor package.

Run with:  python -m unittest discover economic_monitor/tests
(No third-party dependencies required.)
"""

import os
import sys
import unittest

# allow running the file directly
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

from economic_monitor.parser import parse_text, strip_noise
from economic_monitor.classify import classify_symbol, Sector
from economic_monitor.graph import build_graph, sector_cross_matrix
from economic_monitor.parser import Symbol


MINI_MOD = r"""
/* a tiny NK-ish model for testing */
var pi      ${\pi}$  (long_name='inflation')
    y       ${y}$    (long_name='output')
    i       ${i}$    (long_name='nominal interest rate')
    c       ${c}$    (long_name='consumption')   // household
    a       ${a}$    (long_name='AR(1) technology shock process')
    ;
varexo eps_a ${\varepsilon_a}$ (long_name='technology shock');
parameters phi_pi ${\phi_\pi}$ (long_name='Taylor rule inflation feedback')
           beta   ${\beta}$    (long_name='discount factor')
           rho_a  ${\rho_a}$   (long_name='persistence');

phi_pi = 1.5;
beta = 0.99;

model;
[name='Taylor rule']
i = phi_pi*pi;
[name='Euler equation']
c = c(+1) - (i - pi(+1));
[name='Resource constraint']
y = c;
[name='Production']
y = a;
[name='Technology process']
a = rho_a*a(-1) + eps_a;
end;

shocks;
var eps_a; stderr 1;
end;
"""


class TestStripNoise(unittest.TestCase):
    def test_removes_comments_and_macros(self):
        text = "var x; // comment\n@#define foo=1\n% line comment\n/* block */ var y;"
        cleaned = strip_noise(text)
        self.assertNotIn("comment", cleaned)
        self.assertNotIn("@#define", cleaned)
        self.assertNotIn("block", cleaned)
        self.assertIn("var x;", cleaned)
        self.assertIn("var y;", cleaned)


class TestParser(unittest.TestCase):
    def setUp(self):
        self.model = parse_text(MINI_MOD, name="mini")

    def test_variable_extraction(self):
        names = {s.name for s in self.model.variables}
        self.assertEqual(names, {"pi", "y", "i", "c", "a"})

    def test_long_names(self):
        self.assertEqual(self.model.symbols["i"].long_name, "nominal interest rate")
        self.assertEqual(self.model.symbols["pi"].long_name, "inflation")

    def test_shocks_and_params(self):
        self.assertEqual({s.name for s in self.model.shocks}, {"eps_a"})
        self.assertEqual(
            {s.name for s in self.model.parameters}, {"phi_pi", "beta", "rho_a"}
        )

    def test_equations_named(self):
        names = [e.name for e in self.model.equations]
        self.assertIn("Taylor rule", names)
        self.assertIn("Euler equation", names)
        self.assertEqual(len(self.model.equations), 5)

    def test_equation_symbol_occurrence(self):
        taylor = next(e for e in self.model.equations if e.name == "Taylor rule")
        self.assertIn("i", taylor.symbols)
        self.assertIn("pi", taylor.symbols)
        self.assertIn("phi_pi", taylor.symbols)
        # 'a' must not be matched inside other identifiers
        self.assertNotIn("a", taylor.symbols)


class TestClassify(unittest.TestCase):
    def test_policy(self):
        self.assertEqual(
            classify_symbol(Symbol("i", "var", "nominal interest rate")).sector,
            Sector.POLICY,
        )
        self.assertEqual(
            classify_symbol(Symbol("pi", "var", "inflation")).sector, Sector.POLICY
        )

    def test_household(self):
        self.assertEqual(
            classify_symbol(Symbol("c", "var", "consumption")).sector,
            Sector.HOUSEHOLD,
        )

    def test_firm(self):
        self.assertEqual(
            classify_symbol(Symbol("y", "var", "output")).sector, Sector.FIRM
        )

    def test_shock_always_exogenous(self):
        self.assertEqual(
            classify_symbol(Symbol("eps_a", "varexo", "anything")).sector,
            Sector.EXOGENOUS,
        )


class TestGraph(unittest.TestCase):
    def setUp(self):
        self.model = parse_text(MINI_MOD, name="mini")
        self.graph = build_graph(self.model)

    def test_edges_exist(self):
        self.assertGreater(len(self.graph.adjacency), 0)

    def test_taylor_edge_weight(self):
        key = tuple(sorted(("i", "pi")))
        # i and pi co-occur in the Taylor rule and the Euler equation
        self.assertGreaterEqual(self.graph.adjacency.get(key, 0), 2)

    def test_degree_ranking_nonempty(self):
        ranked = self.graph.ranked()
        self.assertTrue(ranked)
        self.assertTrue(all(d >= 0 for _, d in ranked))

    def test_parameter_incidence(self):
        # the Taylor coefficient must be recorded as a coefficient on i
        self.assertIn("phi_pi", self.graph.param_incidence.get("i", []))

    def test_cross_matrix_symmetric_offdiagonal(self):
        mat = sector_cross_matrix(self.graph)
        self.assertEqual(
            mat[Sector.POLICY][Sector.HOUSEHOLD],
            mat[Sector.HOUSEHOLD][Sector.POLICY],
        )


if __name__ == "__main__":
    unittest.main()
