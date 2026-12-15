#!/usr/bin/env python3
"""Write the paywall_concept_v1 copy into Commerce.xcstrings.

paywall-concept-copy.json holds every locale. This runs apply-trial-garden-copy.py's `main()`
over that one file, so the same checks apply and locked-copy.json and
honest-paywall-locales.json stay in sync. Rerunning gives the same files.

    python3 Pillie/scripts/copy-rewrite/apply-paywall-concept-copy.py
"""

from __future__ import annotations

import importlib.util
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent


def main() -> int:
    spec = importlib.util.spec_from_file_location("trial_garden_copy", HERE / "apply-trial-garden-copy.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    module.TABLES = {"Commerce": ("paywall-concept-copy.json", "honest-paywall")}
    return module.main()


if __name__ == "__main__":
    sys.exit(main())
