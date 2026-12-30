#!/usr/bin/env python3
"""Comprehensive, honest evaluation for Phase 3 Experimental Image Matching.

Tests:
1. Exact self-retrieval sanity check (26/26 images).
2. Real Leave-One-Out Cross-Photo Same-Site Retrieval (10 authentic queries across
   4 multi-photo sites: Barran Temple [3 photos], Shibam [3 photos], Sana'a [2 photos],
   Socotra [2 photos]) -> computes real Precision@1, Precision@3, Recall@3, MRR!
3. Robustness to 8 perturbations across all 26 images:
   brightness +35%, brightness -35%, center crop 75%, JPEG Q=30,
   Gaussian blur r=2, horizontal flip, rotation +12 deg, grayscale.
4. Out-of-domain (OOD) / non-archive images (clearly labeled synthetic vs graphic logo):
   uniform blue sky, pure Gaussian noise, sharp black/white checkerboard,
   smooth RGB rainbow gradient, synthetic flat red circle icon, and the MUSNAD graphic logo.
5. Score distribution stats (same-image perturbed vs cross-photo same-site vs unrelated
   archive vs OOD) so thresholds are empirically transparent, NOT arbitrary.
"""

from __future__ import annotations

import json
import sys
from io import BytesIO
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ENGINE_ROOT = Path(__file__).resolve().parents[1]
APP_ROOT = ENGINE_ROOT.parent
sys.path.insert(0, str(ENGINE_ROOT))

from src.image_matching import ImageMatchingEngine  # noqa: E402

# Real multi-photo sites in MUSNAD (authentic leave-one-out ground truth!)
SAME_SITE_GROUPS: dict[str, list[int]] = {
    "site:1 (Barran Temple)": [1, 2, 3],
    "site:4 (Shibam Hadhramaut)": [4, 5, 6],
    "site:5 (Old City of Sana'a)": [7, 8],
    "site:9 (Socotra Plateau)": [9, 10],
}

METHODS = ["classical", "mobilenetv2_crop", "mobilenetv2_pad"]


def _to_bytes(img: Image.Image, fmt: str = "PNG", quality: int = 92) -> bytes:
    bio = BytesIO()
    if fmt == "JPEG":
        img.convert("RGB").save(bio, format="JPEG", quality=quality)
    else:
        img.convert("RGB").save(bio, format=fmt)
    return bio.getvalue()


def _make_perturbations(img: Image.Image) -> dict[str, bytes]:
    w, h = img.size
    crop_w, crop_h = int(w * 0.75), int(h * 0.75)
    left, top = (w - crop_w) // 2, (h - crop_h) // 2

    return {
        "bright_plus_35": _to_bytes(ImageEnhance.Brightness(img).enhance(1.35)),
        "bright_minus_35": _to_bytes(ImageEnhance.Brightness(img).enhance(0.65)),
        "center_crop_75": _to_bytes(img.crop((left, top, left + crop_w, top + crop_h))),
        "jpeg_q30": _to_bytes(img, fmt="JPEG", quality=30),
        "blur_r2": _to_bytes(img.filter(ImageFilter.GaussianBlur(radius=2.0))),
        "hflip": _to_bytes(img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)),
        "rotate_12": _to_bytes(img.rotate(12, resample=Image.Resampling.BILINEAR, expand=True, fillcolor=(233, 226, 212))),
        "grayscale": _to_bytes(img.convert("L").convert("RGB")),
    }


def _build_ood_images() -> list[dict[str, Any]]:
    rng = np.random.default_rng(42)
    items: list[dict[str, Any]] = []

    # 1. Flat sky blue image
    items.append({
        "id": "OOD-SKY",
        "kind": "synthetic",
        "label": "Solid sky blue synthetic image",
        "bytes": _to_bytes(Image.new("RGB", (320, 240), (70, 145, 220))),
    })
    # 2. Pure random Gaussian noise
    noise = np.clip(rng.normal(128, 55, (240, 320, 3)), 0, 255).astype(np.uint8)
    items.append({
        "id": "OOD-NOISE",
        "kind": "synthetic",
        "label": "Pure random Gaussian noise",
        "bytes": _to_bytes(Image.fromarray(noise, "RGB")),
    })
    # 3. High-contrast black/white checkerboard
    board = np.zeros((240, 320, 3), dtype=np.uint8)
    for y in range(0, 240, 24):
        for x in range(0, 320, 24):
            if ((x // 24) + (y // 24)) % 2 == 0:
                board[y:y + 24, x:x + 24] = 255
    items.append({
        "id": "OOD-CHECKER",
        "kind": "synthetic",
        "label": "Black/white geometric checkerboard",
        "bytes": _to_bytes(Image.fromarray(board, "RGB")),
    })
    # 4. Neon RGB gradient
    grad = np.zeros((240, 320, 3), dtype=np.uint8)
    grad[:, :, 0] = np.linspace(0, 255, 320, dtype=np.uint8)[None, :]
    grad[:, :, 1] = np.linspace(255, 0, 240, dtype=np.uint8)[:, None]
    grad[:, :, 2] = 210
    items.append({
        "id": "OOD-GRADIENT",
        "kind": "synthetic",
        "label": "Neon cyan-magenta smooth gradient",
        "bytes": _to_bytes(Image.fromarray(grad, "RGB")),
    })
    # 5. Simple flat UI geometric graphic (green circle on white)
    ui = Image.new("RGB", (300, 300), (255, 255, 255))
    draw = ImageDraw.Draw(ui)
    draw.ellipse((60, 60, 240, 240), fill=(25, 165, 95))
    draw.rectangle((120, 120, 180, 180), fill=(255, 255, 255))
    items.append({
        "id": "OOD-GRAPHIC",
        "kind": "synthetic",
        "label": "Flat geometric UI icon (green circle)",
        "bytes": _to_bytes(ui),
    })
    # 6. Brand graphic logo (real non-photograph file inside repo)
    logo_path = APP_ROOT / "assets" / "images" / "brand" / "logo.png"
    if logo_path.exists():
        items.append({
            "id": "OOD-LOGO",
            "kind": "graphic_logo",
            "label": "MUSNAD vector-style brand logo (not a photograph)",
            "bytes": logo_path.read_bytes(),
        })
    return items


def _eval_method(matcher: ImageMatchingEngine, method: str, ood_images: list[dict[str, Any]]) -> dict[str, Any]:
    mat = matcher.embeddings[method]
    catalog = matcher.catalog
    n = len(catalog)
    thresholds = matcher.meta["thresholds"][method]
    min_t = thresholds["min"]

    # 1. Exact self-retrieval sanity check
    self_top1 = 0
    for i, entry in enumerate(catalog):
        p = APP_ROOT / entry["asset_path"]
        out = matcher.match_image(p, method=method, top_k=1, min_score=0.0)
        if out["matches"] and out["matches"][0]["media_id"] == entry["media_id"]:
            self_top1 += 1

    # 2. Pairwise archive cosine stats (excluding diagonal)
    sim_matrix = mat @ mat.T
    same_site_scores: list[float] = []
    unrelated_scores: list[float] = []
    site_of_media: dict[int, str] = {}
    for gname, mids in SAME_SITE_GROUPS.items():
        for mid in mids:
            site_of_media[mid] = gname
    for i in range(n):
        for j in range(i + 1, n):
            mi, mj = catalog[i]["media_id"], catalog[j]["media_id"]
            val = float(sim_matrix[i, j])
            if mi in site_of_media and site_of_media.get(mi) == site_of_media.get(mj):
                same_site_scores.append(val)
            else:
                unrelated_scores.append(val)

    # 3. Real leave-one-out cross-photo same-site retrieval (10 queries)
    loo_rows = []
    p1_list, p3_list, r3_list, rr_list = [], [], [], []
    for gname, mids in SAME_SITE_GROUPS.items():
        for q_mid in mids:
            q_entry = next(e for e in catalog if e["media_id"] == q_mid)
            rel_ids = {m for m in mids if m != q_mid}
            out = matcher.match_image(
                APP_ROOT / q_entry["asset_path"],
                method=method,
                top_k=3,
                min_score=0.0,
                exclude_media_ids={q_mid},
            )
            preds = [m["media_id"] for m in out["matches"]]
            p1 = 1.0 if preds and preds[0] in rel_ids else 0.0
            p3 = sum(1 for x in preds[:3] if x in rel_ids) / 3.0
            r3 = sum(1 for x in preds[:3] if x in rel_ids) / len(rel_ids)
            rr = 0.0
            for rank, pid in enumerate(preds, start=1):
                if pid in rel_ids:
                    rr = 1.0 / rank
                    break
            p1_list.append(p1)
            p3_list.append(p3)
            r3_list.append(r3)
            rr_list.append(rr)
            loo_rows.append({
                "query_media_id": q_mid,
                "query_file": q_entry["filename"],
                "site_group": gname,
                "relevant_other_ids": sorted(rel_ids),
                "top_3_ids": preds,
                "top_1_score": out["matches"][0]["similarity_score"] if out["matches"] else 0.0,
                "p@1": round(p1, 4),
                "rr": round(rr, 4),
            })

    # 4. Perturbation robustness across all 26 images
    pert_summary: dict[str, dict[str, float]] = {}
    all_pert_scores: list[float] = []
    for pname in ["bright_plus_35", "bright_minus_35", "center_crop_75", "jpeg_q30", "blur_r2", "hflip", "rotate_12", "grayscale"]:
        top1_hits = 0
        top3_hits = 0
        scores = []
        for entry in catalog:
            img = Image.open(APP_ROOT / entry["asset_path"]).convert("RGB")
            blob = _make_perturbations(img)[pname]
            out = matcher.match_image(blob, method=method, top_k=3, min_score=0.0)
            preds = [m["media_id"] for m in out["matches"]]
            if preds and preds[0] == entry["media_id"]:
                top1_hits += 1
            if entry["media_id"] in preds[:3]:
                top3_hits += 1
            # True self cosine score
            target_score = next((m["similarity_score"] for m in out["matches"] if m["media_id"] == entry["media_id"]), None)
            if target_score is None:
                target_score = 0.0
            scores.append(target_score)
            all_pert_scores.append(target_score)
        pert_summary[pname] = {
            "top1_acc": round(top1_hits / n, 4),
            "top3_acc": round(top3_hits / n, 4),
            "mean_self_cosine": round(float(np.mean(scores)), 4),
            "min_self_cosine": round(float(np.min(scores)), 4),
        }

    # 5. Out-of-domain rejection check
    ood_rows = []
    rejected = 0
    ood_scores = []
    for item in ood_images:
        out = matcher.match_image(item["bytes"], method=method, top_k=3)
        ok = out["match_status"] == "insufficient_evidence"
        if ok:
            rejected += 1
        ood_scores.append(out["top_similarity"])
        ood_rows.append({
            "id": item["id"],
            "kind": item["kind"],
            "label": item["label"],
            "top_similarity": out["top_similarity"],
            "threshold": min_t,
            "rejected_honestly": ok,
            "leaked_top_media": out["matches"][0]["media_id"] if out["matches"] else None,
        })

    return {
        "method": method,
        "thresholds": thresholds,
        "exact_self_retrieval_top1": round(self_top1 / n, 4),
        "cross_photo_same_site_loo": {
            "num_queries": len(loo_rows),
            "precision_at_1": round(float(np.mean(p1_list)), 4),
            "precision_at_3": round(float(np.mean(p3_list)), 4),
            "recall_at_3": round(float(np.mean(r3_list)), 4),
            "mrr": round(float(np.mean(rr_list)), 4),
            "details": loo_rows,
        },
        "perturbation_robustness": pert_summary,
        "out_of_domain": {
            "total": len(ood_rows),
            "rejected_honestly": rejected,
            "rejection_rate": round(rejected / max(1, len(ood_rows)), 4),
            "details": ood_rows,
        },
        "cosine_distributions": {
            "same_image_perturbed_mean": round(float(np.mean(all_pert_scores)), 4),
            "same_image_perturbed_min": round(float(np.min(all_pert_scores)), 4),
            "same_site_cross_photo_mean": round(float(np.mean(same_site_scores)), 4),
            "same_site_cross_photo_range": [round(float(np.min(same_site_scores)), 4), round(float(np.max(same_site_scores)), 4)],
            "unrelated_archive_mean": round(float(np.mean(unrelated_scores)), 4),
            "unrelated_archive_max": round(float(np.max(unrelated_scores)), 4),
            "ood_max": round(float(np.max(ood_scores)), 4),
            "ood_mean": round(float(np.mean(ood_scores)), 4),
        },
    }


def main() -> int:
    matcher = ImageMatchingEngine(ENGINE_ROOT)
    ood = _build_ood_images()
    results = {
        "methods": {m: _eval_method(matcher, m, ood) for m in METHODS},
    }

    out_path = ENGINE_ROOT / "data" / "phase3_evaluation_results.json"
    out_path.write_text(json.dumps(results, ensure_ascii=False, indent=2), encoding="utf-8")

    print("=== PHASE 3 METHOD COMPARISON ===")
    for m, r in results["methods"].items():
        loo = r["cross_photo_same_site_loo"]
        d = r["cosine_distributions"]
        ood_r = r["out_of_domain"]
        mean_pert_t1 = np.mean([v["top1_acc"] for v in r["perturbation_robustness"].values()])
        print(
            f"{m:18s} | self={r['exact_self_retrieval_top1']:.2f} "
            f"| LOO P@1={loo['precision_at_1']:.3f} R@3={loo['recall_at_3']:.3f} MRR={loo['mrr']:.3f} "
            f"| pert_T1={mean_pert_t1:.3f} | OOD_rej={ood_r['rejected_honestly']}/{ood_r['total']} "
            f"| dist: pert_min={d['same_image_perturbed_min']:.3f} same_site={d['same_site_cross_photo_mean']:.3f} "
            f"unrel_mean={d['unrelated_archive_mean']:.3f} ood_max={d['ood_max']:.3f}"
        )
    print(f"\nSaved Phase 3 evaluation to {out_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
