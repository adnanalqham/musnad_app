#!/usr/bin/env python3
"""Build & persist the Phase 3 visual feature index for all 26 MUSNAD archive images."""

from __future__ import annotations

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

import numpy as np

ENGINE_ROOT = Path(__file__).resolve().parents[1]
APP_ROOT = ENGINE_ROOT.parent
sys.path.insert(0, str(ENGINE_ROOT))

from src.image_features import (  # noqa: E402
    ClassicalImageDescriptor,
    OnnxMobileNetV2Embedder,
    ensure_embedding_onnx,
    open_validated_image,
)


def main() -> int:
    data_dir = ENGINE_ROOT / "data"
    artifacts_dir = ENGINE_ROOT / "artifacts"
    models_dir = artifacts_dir / "models"
    models_dir.mkdir(parents=True, exist_ok=True)

    full_onnx = models_dir / "mobilenetv2-12.onnx"
    embed_onnx = models_dir / "mobilenetv2-12-embed.onnx"
    ensure_embedding_onnx(full_onnx, embed_onnx)
    print(f"Prepared embedding model: {embed_onnx} ({embed_onnx.stat().st_size:,} bytes)")

    catalog = json.loads((data_dir / "image_catalog.json").read_text(encoding="utf-8"))
    classical = ClassicalImageDescriptor()
    pad_emb = OnnxMobileNetV2Embedder(embed_onnx, mode="aspect_pad")
    crop_emb = OnnxMobileNetV2Embedder(embed_onnx, mode="center_crop")

    classical_vecs = []
    pad_vecs = []
    crop_vecs = []

    for entry in catalog:
        abs_path = APP_ROOT / entry["asset_path"]
        img = open_validated_image(abs_path)
        classical_vecs.append(classical.extract(img))
        pad_vecs.append(pad_emb.extract(img))
        crop_vecs.append(crop_emb.extract(img))

    c_mat = np.vstack(classical_vecs).astype(np.float32)
    p_mat = np.vstack(pad_vecs).astype(np.float32)
    cr_mat = np.vstack(crop_vecs).astype(np.float32)

    npz_path = artifacts_dir / "image_index.npz"
    np.savez_compressed(
        npz_path,
        classical=c_mat,
        mobilenetv2_pad=p_mat,
        mobilenetv2_crop=cr_mat,
        media_ids=np.array([e["media_id"] for e in catalog], dtype=np.int32),
    )

    meta = {
        "built_at": datetime.now(timezone.utc).isoformat(),
        "phase": "Phase 3 — Experimental Archaeological Image Matching",
        "num_images": len(catalog),
        "models": {
            "mobilenetv2_pad": {
                "name": "MobileNetV2-12 (ImageNet-1K pretrained, ONNX penultimate layer '472')",
                "preprocessing": "aspect-preserving resize + neutral plinth pad (no cropping)",
                "embedding_dim": int(p_mat.shape[1]),
                "source": "https://github.com/onnx/models/raw/main/validated/vision/classification/mobilenet/model/mobilenetv2-12.onnx",
            },
            "mobilenetv2_crop": {
                "name": "MobileNetV2-12 (ImageNet-1K pretrained, ONNX penultimate layer '472')",
                "preprocessing": "standard ImageNet resize(256) + center_crop(224)",
                "embedding_dim": int(cr_mat.shape[1]),
                "source": "https://github.com/onnx/models/raw/main/validated/vision/classification/mobilenet/model/mobilenetv2-12.onnx",
            },
            "classical": {
                "name": "Classical HSV Color (256-D) + 4x4 Sobel Gradient Orientation Grid (128-D)",
                "preprocessing": "resize(224x224) + sqrt-normalized HSV + Sobel spatial grid",
                "embedding_dim": int(c_mat.shape[1]),
                "source": "Local NumPy/Pillow baseline (zero pretrained weights)",
            },
        },
        "thresholds": {
            "mobilenetv2_crop": {"min": 0.56, "strong": 0.70},
            "mobilenetv2_pad": {"min": 0.63, "strong": 0.75},
            "classical": {"min": 0.76, "strong": 0.86},
        },
        "disclaimer": (
            "Visual similarity is an experimental technical indicator only, "
            "NOT confirmed archaeological identification."
        ),
    }
    meta_path = artifacts_dir / "image_index_meta.json"
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")

    print(f"Saved visual index: {npz_path} ({npz_path.stat().st_size:,} bytes)")
    print(f"Shapes -> classical={c_mat.shape}, pad={p_mat.shape}, crop={cr_mat.shape}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
