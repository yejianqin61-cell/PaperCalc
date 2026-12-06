#!/usr/bin/env python3
"""Regression cases for numeric reference expression semantics."""

from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numeric_ref


class PercentagePrecedenceTests(unittest.TestCase):
    def test_postfix_precedence_against_known_values(self):
        cases = {
            "80/50%": 160,
            "(50+10)%*20": 12,
            "200*(1+15%)": 230,
            "50%%": numeric_ref.sp.Rational(1, 200),
            "sqrt(4)%": numeric_ref.sp.Rational(1, 50),
        }
        for expression, expected in cases.items():
            with self.subTest(expression=expression):
                self.assertEqual(numeric_ref.sym_expr(expression), expected)
                self.assertAlmostEqual(float(numeric_ref.mp_value(expression)), float(expected), places=12)


if __name__ == "__main__":
    unittest.main()
