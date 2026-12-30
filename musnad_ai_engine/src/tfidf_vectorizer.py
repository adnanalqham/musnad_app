"""Dual-language TF-IDF Vectorization & Local Persistence (Scikit-learn + Pandas)."""

from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import datetime, timezone
from pathlib import Path
from typing import Any

import joblib
import numpy as np
import pandas as pd
from scipy.sparse import csr_matrix
from sklearn.feature_extraction.text import TfidfVectorizer

from .text_preprocessing import extract_codes, preprocess_arabic, preprocess_english


@dataclass
class MusnadTfidfIndex:
    """Self-contained dual-language TF-IDF index persisted locally via joblib."""

    df: pd.DataFrame
    doc_id_to_idx: dict[str, int]
    graph: dict[str, list[dict[str, str]]]
    documents_by_id: dict[str, dict[str, Any]]

    ar_word_vectorizer: TfidfVectorizer
    ar_word_matrix: csr_matrix
    ar_char_vectorizer: TfidfVectorizer
    ar_char_matrix: csr_matrix

    en_word_vectorizer: TfidfVectorizer
    en_word_matrix: csr_matrix
    en_char_vectorizer: TfidfVectorizer
    en_char_matrix: csr_matrix

    ar_published_mask: np.ndarray
    en_published_mask: np.ndarray
    doc_codes: dict[int, set[str]]
    doc_musnad: dict[int, str]
    metadata: dict[str, Any]

    def save(self, artifacts_dir: Path) -> Path:
        artifacts_dir.mkdir(parents=True, exist_ok=True)
        index_path = artifacts_dir / "tfidf_index.joblib"
        meta_path = artifacts_dir / "index_metadata.json"
        joblib.dump(self, index_path)
        meta_path.write_text(
            json.dumps(self.metadata, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        return index_path

    @classmethod
    def load(cls, artifacts_dir: Path) -> "MusnadTfidfIndex":
        index_path = artifacts_dir / "tfidf_index.joblib"
        if not index_path.exists():
            raise FileNotFoundError(
                f"TF-IDF index not found at {index_path}. Run scripts/build_index.py first."
            )
        obj = joblib.load(index_path)
        if not isinstance(obj, cls):
            raise TypeError("Loaded artifact is not a valid MusnadTfidfIndex instance.")
        return obj


def _compose_field_text(
    doc: dict[str, Any],
    *,
    locale: str,
    title_boost: int = 3,
    summary_boost: int = 2,
    tag_boost: int = 2,
) -> str:
    """Apply transparent field-weighting before TF-IDF vectorization."""
    published = bool(doc.get("locale_published", {}).get(locale, True))
    if not published:
        # Strictly exclude unpublished drafts (e.g., article:6 EN draft) from published index
        return ""
    title = doc.get(f"title_{locale}") or ""
    summary = doc.get(f"summary_{locale}") or ""
    body = doc.get(f"text_{locale}") or ""
    tags_list = doc.get("tags") or []
    tags_str = " ".join(str(t).replace("_", " ").replace("-", " ") for t in tags_list if t)

    meta = doc.get("metadata") or {}
    extra_meta = []
    if locale == "ar":
        for k in ("region_ar", "capital_ar", "governorate_ar", "material_ar", "authors_ar", "category_ar", "current_location_ar"):
            if meta.get(k):
                extra_meta.append(str(meta[k]))
        if meta.get("tags_ar"):
            extra_meta.extend(str(x) for x in meta["tags_ar"])
    else:
        for k in ("region_en", "capital_en", "governorate_en", "material_en", "authors_en", "category_en", "current_location_en", "original_title"):
            if meta.get(k):
                extra_meta.append(str(meta[k]))
        if meta.get("tags_en"):
            extra_meta.extend(str(x) for x in meta["tags_en"])

    if meta.get("code"):
        extra_meta.append(str(meta["code"]))

    parts: list[str] = []
    parts.extend([title] * title_boost)
    if summary:
        parts.extend([summary] * summary_boost)
    if body:
        parts.append(body)
    if extra_meta:
        parts.extend([" ".join(extra_meta)] * tag_boost)
    if tags_str and locale == "en":
        parts.append(tags_str)
    return " ".join(parts).strip()


def build_tfidf_index(
    data_dir: Path,
    *,
    remove_stopwords: bool = True,
    apply_light_ar_norm: bool = True,
    field_boost: bool = True,
) -> MusnadTfidfIndex:
    """Build dual-language word + char_wb TF-IDF matrices from Phase 1 JSON exports."""
    docs_path = data_dir / "corpus_documents.json"
    graph_path = data_dir / "relationship_graph.json"

    documents: list[dict[str, Any]] = json.loads(docs_path.read_text(encoding="utf-8"))
    graph: dict[str, list[dict[str, str]]] = json.loads(graph_path.read_text(encoding="utf-8"))

    t_boost = 3 if field_boost else 1
    s_boost = 2 if field_boost else 1
    g_boost = 2 if field_boost else 1

    rows: list[dict[str, Any]] = []
    doc_codes: dict[int, set[str]] = {}
    doc_musnad: dict[int, str] = {}

    for idx, doc in enumerate(documents):
        ar_raw = _compose_field_text(
            doc, locale="ar", title_boost=t_boost, summary_boost=s_boost, tag_boost=g_boost
        )
        en_raw = _compose_field_text(
            doc, locale="en", title_boost=t_boost, summary_boost=s_boost, tag_boost=g_boost
        )
        ar_proc = preprocess_arabic(
            ar_raw, remove_stopwords=remove_stopwords, apply_light_norm=apply_light_ar_norm
        )
        en_proc = preprocess_english(en_raw, remove_stopwords=remove_stopwords)

        code_pool = set(extract_codes(f"{doc.get('slug', '')} {doc.get('title_ar', '')} {doc.get('title_en', '')} {(doc.get('metadata') or {}).get('code', '')}"))
        doc_codes[idx] = code_pool
        doc_musnad[idx] = (doc.get("musnad_text") or "").strip()

        rows.append({
            "doc_id": doc["doc_id"],
            "entity_type": doc["entity_type"],
            "entity_id": doc["entity_id"],
            "slug": doc.get("slug", ""),
            "title_ar": doc["title_ar"],
            "title_en": doc["title_en"],
            "ar_raw_len": len(ar_raw),
            "en_raw_len": len(en_raw),
            "ar_processed": ar_proc,
            "en_processed": en_proc,
            "ar_published": bool(doc.get("locale_published", {}).get("ar", True)),
            "en_published": bool(doc.get("locale_published", {}).get("en", True)),
            "has_citations": bool(doc.get("citations")),
            "has_media": doc.get("media") is not None,
        })

    df = pd.DataFrame(rows)

    # Arabic word TF-IDF (unigrams + bigrams, sublinear TF, L2 norm)
    ar_word_vec = TfidfVectorizer(
        ngram_range=(1, 2),
        sublinear_tf=True,
        min_df=1,
        max_df=0.92,
        token_pattern=r"(?u)\b\w+\b",
    )
    ar_word_mat = ar_word_vec.fit_transform(df["ar_processed"].tolist())

    # Arabic char_wb n-grams (captures morphological prefixes/suffixes safely!)
    ar_char_vec = TfidfVectorizer(
        analyzer="char_wb",
        ngram_range=(3, 5),
        sublinear_tf=True,
        min_df=1,
        max_df=0.95,
    )
    ar_char_mat = ar_char_vec.fit_transform(df["ar_processed"].tolist())

    # English word TF-IDF
    en_word_vec = TfidfVectorizer(
        ngram_range=(1, 2),
        sublinear_tf=True,
        min_df=1,
        max_df=0.92,
        token_pattern=r"(?u)\b[a-z0-9][a-z0-9\-]*\b",
    )
    en_word_mat = en_word_vec.fit_transform(df["en_processed"].tolist())

    # English char_wb n-grams (handles transliteration variants like Hadramaut/Hadhramaut)
    en_char_vec = TfidfVectorizer(
        analyzer="char_wb",
        ngram_range=(3, 5),
        sublinear_tf=True,
        min_df=1,
        max_df=0.95,
    )
    en_char_mat = en_char_vec.fit_transform(df["en_processed"].tolist())

    metadata = {
        "built_at": datetime.now(timezone.utc).isoformat(),
        "phase": "Phase 2 — Dual-Language TF-IDF + Cosine Similarity",
        "total_documents": int(len(df)),
        "documents_by_type": df["entity_type"].value_counts().sort_index().to_dict(),
        "ar_published_docs": int(df["ar_published"].sum()),
        "en_published_docs": int(df["en_published"].sum()),
        "vocab_sizes": {
            "ar_word": int(len(ar_word_vec.vocabulary_)),
            "ar_char_wb": int(len(ar_char_vec.vocabulary_)),
            "en_word": int(len(en_word_vec.vocabulary_)),
            "en_char_wb": int(len(en_char_vec.vocabulary_)),
        },
        "config": {
            "remove_stopwords": remove_stopwords,
            "apply_light_ar_norm": apply_light_ar_norm,
            "field_boost": field_boost,
            "title_boost": t_boost,
            "summary_boost": s_boost,
            "word_ngram_range": [1, 2],
            "char_ngram_range": [3, 5],
            "sublinear_tf": True,
            "norm": "l2",
            "hybrid_weights": {"word_cosine": 0.65, "char_cosine": 0.35},
            "min_similarity_threshold_ar": 0.14,
            "min_similarity_threshold_en": 0.14,
            "min_word_coverage_multi_term": 0.6,
            "short_doc_artifact_dampening": 0.70,
        },
        "disclaimer": (
            "TF-IDF + Cosine Similarity is a classical statistical Information Retrieval "
            "and Content-Based Recommendation model — NOT a conversational LLM."
        ),
    }

    return MusnadTfidfIndex(
        df=df,
        doc_id_to_idx={row["doc_id"]: i for i, row in enumerate(rows)},
        graph=graph,
        documents_by_id={d["doc_id"]: d for d in documents},
        ar_word_vectorizer=ar_word_vec,
        ar_word_matrix=ar_word_mat,
        ar_char_vectorizer=ar_char_vec,
        ar_char_matrix=ar_char_mat,
        en_word_vectorizer=en_word_vec,
        en_word_matrix=en_word_mat,
        en_char_vectorizer=en_char_vec,
        en_char_matrix=en_char_mat,
        ar_published_mask=df["ar_published"].to_numpy(dtype=bool),
        en_published_mask=df["en_published"].to_numpy(dtype=bool),
        doc_codes=doc_codes,
        doc_musnad=doc_musnad,
        metadata=metadata,
    )
