#!/usr/bin/env python3
"""Phase 1 entrypoint: inspect SQLite corpus and export structured AI datasets."""

import json
import sys
from pathlib import Path

ENGINE_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ENGINE_ROOT))

from src.data_loader import MusnadDataLoader  # noqa: E402


def main() -> int:
    loader = MusnadDataLoader()
    report = loader.export_phase1()
    print(json.dumps(report, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
