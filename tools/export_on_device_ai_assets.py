"""Export read-only MUSNAD AI Phase 2/3 artifacts into compact on-device Flutter assets.

Reads ONLY from `musnad_ai_engine/` without modifying it, producing:
- `assets/ai/tfidf_index.json.gz`       (compact gzipped dual-language TF-IDF index)
- `assets/ai/corpus_documents.json.gz`  (gzipped 67-document heritage corpus)
- `assets/ai/relationship_graph.json`   (66 nodes / 208 directed edges)
- `assets/ai/image_catalog.json`        (26 documentary plates metadata)
- `assets/ai/image_index.json`          (float32 L2-normalized vectors meta + binary path)
- `assets/ai/image_index.bin`           (raw contiguous little-endian float32 embeddings)
- `assets/ai/image_thresholds.json`     (exact Phase 3 calibrated thresholds & model info)
- `assets/ai/mobilenetv2-12-embed.onnx` (exact Phase 3 FP32 13.32 MB embedding model)
"""

from __future__ import annotations

import gzip
import json
import shutil
from pathlib import Path

import joblib
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
ENGINE_DIR = ROOT / "musnad_ai_engine"
ARTIFACTS_DIR = ENGINE_DIR / "artifacts"
DATA_DIR = ENGINE_DIR / "data"
OUT_DIR = ROOT / "assets" / "ai"


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Load persisted Python TF-IDF index (read-only)
    import sys
    sys.path.insert(0, str(ENGINE_DIR))
    idx = joblib.load(ARTIFACTS_DIR / "tfidf_index.joblib")

    def pack_sparse(vec, mat) -> dict:
        coo = mat.tocoo()
        docs = [[] for _ in range(mat.shape[0])]
        for r, c, v in zip(coo.row.tolist(), coo.col.tolist(), coo.data.tolist()):
            docs[r].append([int(c), round(float(v), 6)])
        return {
            "n_docs": int(mat.shape[0]),
            "n_features": int(mat.shape[1]),
            "ngram_range": [int(vec.ngram_range[0]), int(vec.ngram_range[1])],
            "analyzer": str(vec.analyzer),
            "vocab": {str(k): int(v) for k, v in vec.vocabulary_.items()},
            "idf": [round(float(x), 6) for x in vec.idf_.tolist()],
            "docs": docs,
        }

    # Pack exact dataframe metadata needed by Dart engines
    doc_rows = []
    for i in range(len(idx.df)):
        row = idx.df.iloc[i]
        doc_rows.append({
            "doc_id": str(row["doc_id"]),
            "entity_type": str(row["entity_type"]),
            "entity_id": int(row["entity_id"]),
            "slug": str(row["slug"]),
            "title_ar": str(row["title_ar"]),
            "title_en": str(row["title_en"]),
            "ar_published": bool(row["ar_published"]),
            "en_published": bool(row["en_published"]),
            "has_citations": bool(row["has_citations"]),
            "has_media": bool(row["has_media"]),
            "codes": sorted(idx.doc_codes.get(i, set())),
            "musnad_text": str(idx.doc_musnad.get(i, "")),
        })

    tfidf_payload = {
        "metadata": idx.metadata,
        "docs": doc_rows,
        "ar_word": pack_sparse(idx.ar_word_vectorizer, idx.ar_word_matrix),
        "ar_char_wb": pack_sparse(idx.ar_char_vectorizer, idx.ar_char_matrix),
        "en_word": pack_sparse(idx.en_word_vectorizer, idx.en_word_matrix),
        "en_char_wb": pack_sparse(idx.en_char_vectorizer, idx.en_char_matrix),
    }

    tfidf_raw = json.dumps(tfidf_payload, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    (OUT_DIR / "tfidf_index.json.gz").write_bytes(gzip.compress(tfidf_raw, compresslevel=9))

    # 2. Compress corpus_documents.json (read-only copy)
    corpus_bytes = (DATA_DIR / "corpus_documents.json").read_bytes()
    (OUT_DIR / "corpus_documents.json.gz").write_bytes(gzip.compress(corpus_bytes, compresslevel=9))

    # 3. Copy relationship_graph.json & image_catalog.json verbatim
    shutil.copy2(DATA_DIR / "relationship_graph.json", OUT_DIR / "relationship_graph.json")
    shutil.copy2(DATA_DIR / "image_catalog.json", OUT_DIR / "image_catalog.json")

    # 4. Pack exact Phase 3 float32 embeddings into a contiguous little-endian binary blob
    npz = np.load(ARTIFACTS_DIR / "image_index.npz")
    crop = np.ascontiguousarray(npz["mobilenetv2_crop"], dtype="<f4")
    pad = np.ascontiguousarray(npz["mobilenetv2_pad"], dtype="<f4")
    classical = np.ascontiguousarray(npz["classical"], dtype="<f4")
    media_ids = [int(x) for x in npz["media_ids"].tolist()]

    offsets = {}
    chunks = []
    cursor = 0
    for key, arr in [("mobilenetv2_crop", crop), ("mobilenetv2_pad", pad), ("classical", classical)]:
        raw = arr.tobytes()
        offsets[key] = {
            "rows": int(arr.shape[0]),
            "cols": int(arr.shape[1]),
            "byte_offset": cursor,
            "byte_length": len(raw),
        }
        chunks.append(raw)
        cursor += len(raw)

    (OUT_DIR / "image_index.bin").write_bytes(b"".join(chunks))

    img_meta = json.loads((ARTIFACTS_DIR / "image_index_meta.json").read_text(encoding="utf-8"))
    img_manifest = {
        "media_ids": media_ids,
        "dtype": "float32_le",
        "layout": offsets,
        "thresholds": img_meta["thresholds"],
        "models": img_meta["models"],
        "disclaimer": img_meta["disclaimer"],
    }
    (OUT_DIR / "image_thresholds.json").write_text(
        json.dumps(img_manifest, ensure_ascii=False, indent=2),
        encoding="utf-8",
    )

    # 5. Copy exact FP32 MobileNetV2-12 embedding ONNX model (no quantization!)
    src_onnx = ARTIFACTS_DIR / "models" / "mobilenetv2-12-embed.onnx"
    dst_onnx = OUT_DIR / "mobilenetv2-12-embed.onnx"
    shutil.copy2(src_onnx, dst_onnx)

    # Summary report
    print("=== EXPORTED ON-DEVICE AI ASSETS ===")
    total = 0
    for p in sorted(OUT_DIR.iterdir()):
        if p.is_file():
            sz = p.stat().st_size
            total += sz
            print(f"  {p.name:<32} {sz:>10,} B  ({sz/1024:>8.1f} KB)")
    print(f"  {'TOTAL':<32} {total:>10,} B  ({total/(1024*1024):>8.2f} MB)")


if __name__ == "__main__":
    main()
