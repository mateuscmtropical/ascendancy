"""Offline guardrails for the visual revision's no-gameplay-regression contract."""

from copy import deepcopy
import unittest

from check_world_contract import CELLS, FIELDS, differences, verify


def sample():
    cells = {name: {key: "" for key in FIELDS} for name in CELLS}
    cells["-13,-2"]["water_vertex_count"] = 16
    cells["-13,-2"]["obstacle_count"] = 2
    return {"seed": 20261128, "cells": cells}


class ContractTest(unittest.TestCase):
    def test_identical(self):
        report = verify(sample())
        self.assertEqual([], differences(report, deepcopy(report)))

    def test_obstacle_moved(self):
        first = sample()
        other = deepcopy(first)
        other["cells"]["-13,-2"]["obstacles_x_radius_z"] = "changed"
        self.assertEqual(["-13,-2: obstacles_x_radius_z"], differences(first, other))

    def test_incomplete(self):
        for modify in (
            lambda r: r["cells"].pop("1,-7"),
            lambda r: r["cells"]["1,-7"].pop("collision"),
            lambda r: r["cells"]["-13,-2"].update(water_vertex_count=0),
        ):
            with self.subTest(modify=modify):
                report = sample()
                modify(report)
                with self.assertRaises(ValueError):
                    verify(report)


if __name__ == "__main__":
    unittest.main()
