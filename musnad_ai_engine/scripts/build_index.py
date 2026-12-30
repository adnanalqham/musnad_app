#!/usr/bin/env python3
"""Build and persist the Phase 2 dual-language TF-IDF index locally."""

import json
import sys
from pathlib import Path

ENGINE_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ENGINE_ROOT))

from src.tfidf_vectorizer import build_tfidf_index  # noqa: E402


def main() -> int:
    data_dir = ENGINE_ROOT / "data"
    artifacts_dir = ENGINE_ROOT / "artifacts"
    index = build_tfidf_index(data_dir)
    out_path = index.save(artifacts_dir)
    print(f"Saved TF-IDF index to: {out_path} ({out_path.stat().st_size:,} bytes)")
    print(json.dumps(index.metadata, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
