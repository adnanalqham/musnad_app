"""Experimental Archaeological Image Matching Engine (Phase 3).

Strict scientific guardrails:
- Visual cosine similarity is a technical indicator only, NOT archaeological authentication.
- Never asserts a site/artifact identity as confirmed.
- Explicitly refuses weak matches below empirically calibrated thresholds.
- Resolves real linked entities and citations from Phase 1 JSON exports without inventing facts.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

import numpy as np

from .image_features import (
    ClassicalImageDescriptor,
    OnnxMobileNetV2Embedder,
    open_validated_image,
)
from .source_retrieval import retrieve_sources

# Empirically calibrated bands from scripts/evaluate_phase3.py (see PHASE3_IMAGE_MATCHING_REPORT.md)
# mobilenetv2_crop: ood_max=0.5257 vs pert_min=0.7305 (+0.2048 clean separation gap!)
DEFAULT_THRESHOLDS = {
    "mobilenetv2_crop": {"min": 0.56, "strong": 0.70},
    "mobilenetv2_pad": {"min": 0.63, "strong": 0.75},
    "classical": {"min": 0.76, "strong": 0.86},
}

DISCLAIMER_AR = (
    "تنبيه علمي: التشابه البصري (Cosine Similarity) مؤشر تقني تجريبي للمقارنة "
    "الأولية فقط، ولا يثبت أن الصورتين تمثلان الموقع أو القطعة الأثرية نفسها، "
    "ولا يُعدّ توثيقاً أو مصادقة أثرية مؤكدة."
)
DISCLAIMER_EN = (
    "Scientific notice: Visual Cosine Similarity is an experimental technical indicator "
    "for preliminary comparison only. It does NOT confirm that two images depict the same "
    "monument or artifact, and is NOT archaeological authentication."
)


class ImageMatchingEngine:
    """Matches uploaded images against the 26 verified MUSNAD documentary WebP plates."""

    def __init__(self, engine_root: Path | None = None) -> None:
        self.engine_root = (engine_root or Path(__file__).resolve().parents[1]).resolve()
        self.artifacts_dir = self.engine_root / "artifacts"
        self.data_dir = self.engine_root / "data"
        self.models_dir = self.artifacts_dir / "models"

        index_npz = self.artifacts_dir / "image_index.npz"
        index_meta = self.artifacts_dir / "image_index_meta.json"
        if not index_npz.exists() or not index_meta.exists():
            raise FileNotFoundError(
                "Image index not found. Run scripts/build_image_index.py first."
            )

        loaded = np.load(index_npz)
        self.embeddings: dict[str, np.ndarray] = {
            "mobilenetv2_pad": loaded["mobilenetv2_pad"].astype(np.float32),
            "mobilenetv2_crop": loaded["mobilenetv2_crop"].astype(np.float32),
            "classical": loaded["classical"].astype(np.float32),
        }
        self.meta: dict[str, Any] = json.loads(index_meta.read_text(encoding="utf-8"))
        self.catalog: list[dict[str, Any]] = json.loads(
            (self.data_dir / "image_catalog.json").read_text(encoding="utf-8")
        )
        docs = json.loads(
            (self.data_dir / "corpus_documents.json").read_text(encoding="utf-8")
        )
        self.documents_by_id: dict[str, dict[str, Any]] = {d["doc_id"]: d for d in docs}
        self.graph: dict[str, list[dict[str, str]]] = json.loads(
            (self.data_dir / "relationship_graph.json").read_text(encoding="utf-8")
        )

        # Load extractors once at startup
        embed_onnx = self.models_dir / "mobilenetv2-12-embed.onnx"
        self.classical_extractor = ClassicalImageDescriptor()
        self.pad_embedder = OnnxMobileNetV2Embedder(embed_onnx, mode="aspect_pad")
        self.crop_embedder = OnnxMobileNetV2Embedder(embed_onnx, mode="center_crop")

    def _extract_query_vector(self, img, method: str) -> np.ndarray:
        if method == "classical":
            return self.classical_extractor.extract(img)
        if method == "mobilenetv2_crop":
            return self.crop_embedder.extract(img)
        if method == "mobilenetv2_pad":
            return self.pad_embedder.extract(img)
        raise ValueError(
            f"Unknown method '{method}'. Choose from: mobilenetv2_pad, mobilenetv2_crop, classical."
        )

    def _resolve_linked_context(self, media_entry: dict[str, Any], locale: str) -> dict[str, Any]:
        """Resolve linked site, civilization, inscription, or article context + citations."""
        linked_entities = []
        collected_citations: list[dict[str, Any]] = []
        seen_src: set[int] = set()

        for link in media_entry.get("linked_entities") or []:
            key = f"{link['entity_type']}:{link['entity_id']}"
            doc = self.documents_by_id.get(key)
            if not doc:
                continue
            linked_entities.append({
                "doc_id": key,
                "entity_type": doc["entity_type"],
                "entity_id": doc["entity_id"],
                "slug": doc.get("slug"),
                "title_ar": doc["title_ar"],
                "title_en": doc["title_en"],
                "summary_ar": doc.get("summary_ar") or "",
                "summary_en": doc.get("summary_en") or "",
                "role": link.get("role"),
            })
            src_info = retrieve_sources(doc, self.documents_by_id, self.graph)
            for cit in src_info["citations"]:
                if cit["source_id"] not in seen_src:
                    seen_src.add(cit["source_id"])
                    collected_citations.append({
                        **cit,
                        "linked_via": key,
                    })

        return {
            "linked_entities": linked_entities,
            "citations": collected_citations[:6],
            "media_provenance": {
                "creator": media_entry.get("creator"),
                "source_institution": media_entry.get("source_institution"),
                "license_name": media_entry.get("license_name"),
                "source_url": media_entry.get("source_url"),
                "location_note": media_entry.get("location_note"),
            },
        }

    def match_image(
        self,
        image_source: Path | bytes,
        *,
        method: str = "mobilenetv2_crop",
        top_k: int = 5,
        lang: str = "ar",
        min_score: float | None = None,
        exclude_media_ids: set[int] | None = None,
    ) -> dict[str, Any]:
        """Extract visual embedding, rank archive images via cosine similarity, enforce uncertainty guard."""
        if method not in self.embeddings:
            raise ValueError(
                f"Unknown method '{method}'. Choose from: mobilenetv2_pad, mobilenetv2_crop, classical."
            )

        img = open_validated_image(image_source)
        q_vec = self._extract_query_vector(img, method)
        matrix = self.embeddings[method]

        # Both vectors are L2-normalized, so dot product == exact Cosine Similarity
        sims = matrix @ q_vec

        defaults = self.meta.get("thresholds", {}).get(method, DEFAULT_THRESHOLDS[method])
        threshold = float(min_score if min_score is not None else defaults["min"])
        strong_threshold = float(defaults["strong"])

        order = np.argsort(-sims)
        matches: list[dict[str, Any]] = []
        top_score = float("-inf")
        eff_lang = "en" if lang == "en" else "ar"

        for idx in order:
            entry = self.catalog[int(idx)]
            if exclude_media_ids and entry["media_id"] in exclude_media_ids:
                continue
            score = float(sims[int(idx)])
            if top_score == float("-inf"):
                top_score = score
            if score < threshold:
                break
            ctx = self._resolve_linked_context(entry, eff_lang)
            matches.append({
                "media_id": entry["media_id"],
                "doc_id": entry["doc_id"],
                "filename": entry["filename"],
                "asset_path": entry["asset_path"],
                "thumb_asset_path": entry["thumb_asset_path"],
                "title": entry[f"title_{eff_lang}"],
                "title_ar": entry["title_ar"],
                "title_en": entry["title_en"],
                "caption": entry.get(f"caption_{eff_lang}") or "",
                "similarity_score": round(score, 4),
                "is_confirmed_match": False,  # NEVER assert confirmed identity from visual similarity!
                "similarity_band": (
                    "high_similarity_candidate"
                    if score >= strong_threshold
                    else "low_similarity_candidate"
                ),
                "linked_entities": ctx["linked_entities"],
                "citations": ctx["citations"],
                "provenance": ctx["media_provenance"],
            })
            if len(matches) >= max(1, min(top_k, 10)):
                break

        if top_score == float("-inf"):
            top_score = 0.0

        if not matches:
            status = "insufficient_evidence"
            msg_ar = (
                "درجة التشابه البصري غير كافية لإرجاع أي تطابق محتمل من أرشيف مُسند. "
                "قد لا تكون الصورة ممثلةً لعنصر موجود في الأرشيف الحالي أو قد تختلف ظروف التصوير كثيراً."
            )
            msg_en = (
                "Visual similarity is insufficient to return a reliable candidate from the MUSNAD archive. "
                "The image may not correspond to any cataloged plate or may differ significantly in lighting or framing."
            )
        elif top_score >= strong_threshold:
            status = "high_similarity_candidate"
            msg_ar = (
                "تم العثور على صور ذات تشابه بصري مرتفع نسبياً في أرشيف مُسند (مرشحات محتملة فقط للمراجعة البشرية وليست تطابقاً مؤكداً)."
            )
            msg_en = (
                "Candidates with relatively high visual similarity were found in the MUSNAD archive "
                "(preliminary candidates for human review only, not confirmed identification)."
            )
        else:
            status = "low_similarity_candidate"
            msg_ar = (
                "تم العثور على مرشحات بتشابه بصري منخفض/متوسط فقط؛ لا تكفي هذه النتيجة للترجيح التاريخي وتحتاج تحققاً بشرياً مباشراً."
            )
            msg_en = (
                "Only low/moderate visual similarity candidates were found; this is insufficient for historical attribution "
                "and requires human verification."
            )

        return {
            "method": method,
            "model_info": self.meta.get("models", {}).get(method, {}),
            "query_image_size": {"width": img.size[0], "height": img.size[1]},
            "match_status": status,
            "has_sufficient_evidence": len(matches) > 0,
            "is_confirmed_identification": False,
            "top_similarity": round(top_score, 4),
            "threshold_used": round(threshold, 4),
            "strong_threshold": round(strong_threshold, 4),
            "disclaimer_ar": DISCLAIMER_AR,
            "disclaimer_en": DISCLAIMER_EN,
            "message_ar": msg_ar,
            "message_en": msg_en,
            "total_matches": len(matches),
            "matches": matches,
        }
