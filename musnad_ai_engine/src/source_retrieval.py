"""Source & provenance retrieval helper ensuring every answer links to real MUSNAD records."""

from __future__ import annotations

import re
from typing import Any

from .text_preprocessing import normalize_arabic_text, preprocess_arabic, preprocess_english

_SENT_SPLIT_RE = re.compile(r"(?<=[.!?؟])\s+")


def extract_snippet(doc: dict[str, Any], query: str, locale: str, max_chars: int = 260) -> str:
    """Return the most relevant real text window from the document (never invents text)."""
    loc = locale if locale in ("ar", "en") else "ar"
    if not doc.get("locale_published", {}).get(loc, True):
        loc = "ar"
    summary = (doc.get(f"summary_{loc}") or "").strip()
    body = (doc.get(f"text_{loc}") or "").strip()
    pool = body if len(body) >= 40 else summary
    if not pool:
        return summary

    sentences = [s.strip() for s in _SENT_SPLIT_RE.split(pool) if s.strip()]
    if not sentences:
        return pool[:max_chars].strip()

    if loc == "ar":
        q_tokens = set(preprocess_arabic(query).split())
    else:
        q_tokens = set(preprocess_english(query).split())

    best_sent = summary or sentences[0]
    best_overlap = -1
    if q_tokens:
        for sent in sentences[:30]:
            norm_sent = (
                normalize_arabic_text(sent) if loc == "ar" else sent.lower()
            )
            overlap = sum(1 for t in q_tokens if t and t in norm_sent)
            if overlap > best_overlap:
                best_overlap = overlap
                best_sent = sent

    if len(best_sent) <= max_chars:
        return best_sent
    return best_sent[: max_chars - 1].rsplit(" ", 1)[0] + "…"


def retrieve_sources(
    doc: dict[str, Any],
    documents_by_id: dict[str, dict[str, Any]],
    graph: dict[str, list[dict[str, str]]],
) -> dict[str, Any]:
    """Retrieve direct citations, inherited citations, or museum/bibliographic provenance."""
    direct = doc.get("citations") or []
    if direct:
        return {
            "evidence_level": "documented_direct",
            "citations": direct,
            "provenance": None,
        }

    # Check linked civilization/site citations transparently (clearly labeled inherited!)
    inherited: list[dict[str, Any]] = []
    seen_sources: set[int] = set()
    for edge in graph.get(doc["doc_id"], []):
        if edge["relation"] in ("belongs_to_civilization", "ruled_in", "found_or_linked_to_site", "covers_civilization"):
            target = documents_by_id.get(edge["target"])
            if not target:
                continue
            for cit in target.get("citations") or []:
                sid = cit["source_id"]
                if sid not in seen_sources:
                    seen_sources.add(sid)
                    inherited.append({
                        **cit,
                        "inherited_from": target["doc_id"],
                        "inherited_from_title_ar": target["title_ar"],
                        "inherited_from_title_en": target["title_en"],
                    })

    meta = doc.get("metadata") or {}
    provenance: dict[str, Any] = {}
    if doc["entity_type"] == "book":
        provenance = {
            "type": "bibliographic_record",
            "publisher_ar": meta.get("publisher_ar"),
            "publisher_en": meta.get("publisher_en"),
            "publication_year": meta.get("publication_year"),
            "isbn": meta.get("isbn"),
            "availability_type": meta.get("availability_type"),
            "external_links": meta.get("external_links") or [],
        }
    elif doc["entity_type"] == "inscription":
        provenance = {
            "type": "epigraphic_record",
            "code": meta.get("code"),
            "current_location_ar": meta.get("current_location_ar"),
            "current_location_en": meta.get("current_location_en"),
            "external_corpus_url": meta.get("external_corpus_url"),
            "reading_limits_ar": meta.get("reading_limits_ar"),
            "reading_limits_en": meta.get("reading_limits_en"),
        }
    elif doc["entity_type"] == "artifact":
        provenance = {
            "type": "media_provenance",
            "creator": meta.get("creator"),
            "source_institution": meta.get("source_institution"),
            "license_name": meta.get("license_name"),
            "source_url": meta.get("source_url"),
            "accessed_at": meta.get("accessed_at"),
        }

    return {
        "evidence_level": "documented_inherited" if inherited else "provenance_only",
        "citations": inherited[:5],
        "provenance": provenance or None,
    }


def format_search_hit(
    doc: dict[str, Any],
    *,
    query: str,
    locale: str,
    similarity_score: float,
    score_breakdown: dict[str, float],
    documents_by_id: dict[str, dict[str, Any]],
    graph: dict[str, list[dict[str, str]]],
) -> dict[str, Any]:
    """Produce a stable, source-backed JSON result matching Phase 2 contract."""
    src_info = retrieve_sources(doc, documents_by_id, graph)
    media = doc.get("media")
    display_loc = locale if doc.get("locale_published", {}).get(locale, True) else "ar"

    return {
        "doc_id": doc["doc_id"],
        "entity_type": doc["entity_type"],
        "entity_id": doc["entity_id"],
        "slug": doc.get("slug"),
        "title": doc.get(f"title_{display_loc}") or doc["title_ar"],
        "title_ar": doc["title_ar"],
        "title_en": doc["title_en"],
        "snippet": extract_snippet(doc, query, display_loc),
        "musnad_text": doc.get("musnad_text") or None,
        "media_id": media["id"] if media else None,
        "media_asset_path": media["asset_path"] if media else None,
        "media_thumb_path": media["thumb_asset_path"] if media else None,
        "similarity_score": round(float(similarity_score), 4),
        "score_breakdown": {k: round(float(v), 4) for k, v in score_breakdown.items()},
        "evidence_level": src_info["evidence_level"],
        "citations": src_info["citations"],
        "provenance": src_info["provenance"],
        "locale_published": doc.get("locale_published", {"ar": True, "en": True}),
    }
