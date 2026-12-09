#!/usr/bin/env python3
"""Write the ENG-293 garden copy from garden-can-copy.json into Localizable.xcstrings.

Thin wrapper around apply-garden-missed-copy.py's generalized `apply()`: same checks (every
locale gives every key, plural categories match garden.hint.plants_to_go), applied to the can
copy file instead. `garden.can.cans_for` is a substitution value (plural on the can count,
plain on the seed count); see that module's docstring for the shape.
"""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
JSON_NAME = "garden-can-copy.json"


def _load_missed_copy_module():
    spec = importlib.util.spec_from_file_location("apply_garden_missed_copy", HERE / "apply-garden-missed-copy.py")
    module = importlib.util.module_from_spec(spec)
    assert spec.loader is not None
    spec.loader.exec_module(module)
    return module


def main() -> int:
    module = _load_missed_copy_module()
    return module.apply(JSON_NAME)


if __name__ == "__main__":
    sys.exit(main())
