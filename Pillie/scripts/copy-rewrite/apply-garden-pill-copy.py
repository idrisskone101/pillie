#!/usr/bin/env python3
"""Write the garden row copy of the pill-taken screen from garden-pill-copy.json into Localizable.xcstrings.

Thin wrapper around apply-garden-missed-copy.py's generalized `apply()`: same checks (every
locale gives every key, locales match garden.hint.plants_to_go), applied to the pill copy file.
All values are plain strings: `garden.pill.seeds.four` is always 4, and `garden.pill.plant` is
worded so it reads right for any seed count.
"""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
JSON_NAME = "garden-pill-copy.json"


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
