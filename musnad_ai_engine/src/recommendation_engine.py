"""Content-Based Recommendation Engine separating TF-IDF similarity from documented historical edges."""

from __future__ import annotations

from typing import Any

import numpy as np
from sklearn.metrics.pairwise import cosine_similarity

from .source_retrieval import retrieve_sources
from .text_preprocessing import detect_language, preprocess_arabic, preprocess_english
from .tfidf_vectorizer import MusnadTfidfIndex

RELATION_LABELS_AR = {
    "has_site": "موقع أثري تابع للحضارة",
    "belongs_to_civilization": "ينتمي تاريخياً إلى هذه الحضارة",
    "has_figure": "شخصية تاريخية موثقة للحضارة",
    "ruled_in": "حكم أو نشط في هذه الحضارة",
    "has_inscription": "نقش مسندي مرتبط بهذا السجل",
    "found_or_linked_to_site": "نقش مرتبط بهذا الموقع",
    "has_book": "مرجع أو كتاب مرتبط بالحضارة",
    "covers_civilization": "يتناول هذه الحضارة",
    "has_article": "مقال بحثي مرتبط بهذا السجل",
    "discusses_civilization": "مقال يناقش هذه الحضارة",
    "discusses_site": "مقال يناقش هذا الموقع",
    "media:hero": "صورة رئيسية موثقة لهذا السجل",
    "media:gallery": "صورة ضمن معرض هذا الموقع",
    "media:plate": "لوحة توثيقية لهذا النقش",
    "media:cover_reference": "صورة مرجعية لهذا الكتاب",
    "media:portrait_or_artifact": "صورة أثرية مرتبطة بالشخصية",
    "depicts:hero": "يوثّق بصرياً هذا السجل كصورة رئيسية",
    "depicts:gallery": "صورة تابعة لمعرض هذا الموقع",
    "depicts:plate": "يوثّق هذا النقش المسندي",
    "depicts:cover_reference": "مستخدم كصورة مرجعية للكتاب",
    "depicts:portrait_or_artifact": "يرتبط بصرياً بهذه الشخصية التاريخية",
}

RELATION_LABELS_EN = {
    "has_site": "Documented site within this kingdom",
    "belongs_to_civilization": "Historically linked to this civilization",
    "has_figure": "Documented figure of this civilization",
    "ruled_in": "Active in this civilization",
    "has_inscription": "Linked Musnad inscription",
    "found_or_linked_to_site": "Inscription linked to this site",
    "has_book": "Reference book covering this kingdom",
    "covers_civilization": "Covers this civilization",
    "has_article": "Editorial essay linked to this record",
    "discusses_civilization": "Essay discussing this civilization",
    "discusses_site": "Essay discussing this site",
    "media:hero": "Primary documentary plate",
    "media:gallery": "Gallery photograph for this site",
    "media:plate": "Documentary inscription plate",
    "media:cover_reference": "Reference plate for this book",
    "media:portrait_or_artifact": "Artifact plate linked to this figure",
    "depicts:hero": "Primary plate depicting this record",
    "depicts:gallery": "Gallery plate for this site",
    "depicts:plate": "Plate depicting this inscription",
    "depicts:cover_reference": "Reference plate used on this book",
    "depicts:portrait_or_artifact": "Artifact linked to this figure",
}

# Structural relation weights (strictly distinct from TF-IDF text cosine similarity!)
DIRECT_EDGE_WEIGHTS = {
    "belongs_to_civilization": 1.0,
    "has_site": 1.0,
    "has_inscription": 0.95,
    "found_or_linked_to_site": 0.95,
    "discusses_site": 0.9,
    "has_article": 0.85,
    "discusses_civilization": 0.85,
    "has_book": 0.85,
    "covers_civilization": 0.85,
    "has_figure": 0.85,
    "ruled_in": 0.85,
    "media:plate": 0.75,
    "depicts:plate": 0.75,
    "media:hero": 0.65,
    "depicts:hero": 0.65,
    "media:gallery": 0.65,
    "depicts:gallery": 0.65,
    "media:cover_reference": 0.45,
    "depicts:cover_reference": 0.45,
    "media:portrait_or_artifact": 0.6,
    "depicts:portrait_or_artifact": 0.6,
}


class RecommendationEngine:
    """Recommends related heritage items combining TF-IDF similarity and explicit DB relations."""

    def __init__(
        self,
        index: MusnadTfidfIndex,
        *,
        text_weight: float = 0.65,
        relation_weight: float = 0.35,
    ) -> None:
        self.index = index
        self.text_weight = text_weight
        self.relation_weight = relation_weight

    def _shared_terms(
        self,
        vec_a,
        vec_b,
        feature_names: np.ndarray,
        max_terms: int = 5,
    ) -> list[str]:
        """Return highest-contributing shared TF-IDF terms for explainability."""
        prod = vec_a.multiply(vec_b).tocoo()
        if prod.nnz == 0:
            return []
        order = np.argsort(-prod.data)
        terms: list[str] = []
        seen: set[str] = set()
        for pos in order:
            term = str(feature_names[prod.col[pos]])
            # Skip single-token duplicates or trivial whitespace
            if term in seen or len(term.strip()) < 2:
                continue
            seen.add(term)
            terms.append(term)
            if len(terms) >= max_terms:
                break
        return terms

    def _compute_text_sim_for_doc(self, source_idx: int, locale: str) -> tuple[np.ndarray, list[list[str]]]:
        if locale == "en":
            w_mat = self.index.en_word_matrix
            c_mat = self.index.en_char_matrix
            f_names = self.index.en_word_vectorizer.get_feature_names_out()
        else:
            w_mat = self.index.ar_word_matrix
            c_mat = self.index.ar_char_matrix
            f_names = self.index.ar_word_vectorizer.get_feature_names_out()

        q_w = w_mat[source_idx]
        q_c = c_mat[source_idx]
        w_sim = cosine_similarity(q_w, w_mat).ravel() if q_w.nnz > 0 else np.zeros(w_mat.shape[0])
        c_sim = cosine_similarity(q_c, c_mat).ravel() if q_c.nnz > 0 else np.zeros(c_mat.shape[0])
        text_sim = 0.65 * w_sim + 0.35 * c_sim

        shared_per_doc = [
            self._shared_terms(q_w, w_mat[j], f_names, max_terms=4) if j != source_idx and w_sim[j] > 0 else []
            for j in range(w_mat.shape[0])
        ]
        return text_sim, shared_per_doc

    def _compute_text_sim_for_topic(self, topic: str, locale: str) -> tuple[np.ndarray, list[list[str]]]:
        if locale == "en":
            w_vec = self.index.en_word_vectorizer
            w_mat = self.index.en_word_matrix
            c_vec = self.index.en_char_vectorizer
            c_mat = self.index.en_char_matrix
            proc = preprocess_english(topic)
        else:
            w_vec = self.index.ar_word_vectorizer
            w_mat = self.index.ar_word_matrix
            c_vec = self.index.ar_char_vectorizer
            c_mat = self.index.ar_char_matrix
            proc = preprocess_arabic(topic)

        if not proc:
            return np.zeros(w_mat.shape[0]), [[] for _ in range(w_mat.shape[0])]

        q_w = w_vec.transform([proc])
        q_c = c_vec.transform([proc])
        f_names = w_vec.get_feature_names_out()
        w_sim = cosine_similarity(q_w, w_mat).ravel() if q_w.nnz > 0 else np.zeros(w_mat.shape[0])
        c_sim = cosine_similarity(q_c, c_mat).ravel() if q_c.nnz > 0 else np.zeros(c_mat.shape[0])
        text_sim = 0.65 * w_sim + 0.35 * c_sim

        shared_per_doc = [
            self._shared_terms(q_w, w_mat[j], f_names, max_terms=4) if w_sim[j] > 0 else []
            for j in range(w_mat.shape[0])
        ]
        return text_sim, shared_per_doc

    def recommend(
        self,
        *,
        doc_id: str | None = None,
        topic: str | None = None,
        lang: str = "ar",
        top_k: int = 6,
        target_types: list[str] | None = None,
        include_artifacts: bool = True,
    ) -> dict[str, Any]:
        """Recommend related records keeping text similarity and DB relations explicitly separated."""
        if not doc_id and not (topic and topic.strip()):
            raise ValueError("Either doc_id or topic must be provided.")

        eff_lang = lang
        if lang in ("auto", "", None):
            eff_lang = detect_language(topic) if topic else "ar"
        if eff_lang not in ("ar", "en"):
            eff_lang = "ar"

        source_idx: int | None = None
        direct_relations: dict[str, list[str]] = {}

        if doc_id:
            if doc_id not in self.index.doc_id_to_idx:
                return {
                    "doc_id": doc_id,
                    "topic": topic,
                    "language": eff_lang,
                    "found": False,
                    "message_ar": f"لم يُعثر على المعرف {doc_id} في فهرس مُسند.",
                    "message_en": f"Document ID {doc_id} was not found in the MUSNAD index.",
                    "recommendations": [],
                }
            source_idx = self.index.doc_id_to_idx[doc_id]
            text_sim, shared_terms = self._compute_text_sim_for_doc(source_idx, eff_lang)
            for edge in self.index.graph.get(doc_id, []):
                direct_relations.setdefault(edge["target"], []).append(edge["relation"])
        else:
            text_sim, shared_terms = self._compute_text_sim_for_topic(topic or "", eff_lang)

        pub_mask = (
            self.index.en_published_mask
            if eff_lang == "en"
            else self.index.ar_published_mask
        )
        allowed_types = set(target_types) if target_types else None

        candidates: list[tuple[float, int, float, float, list[str]]] = []
        for j in range(len(self.index.df)):
            if source_idx is not None and j == source_idx:
                continue
            if not pub_mask[j]:
                continue
            row = self.index.df.iloc[j]
            cand_id = row["doc_id"]
            if not include_artifacts and row["entity_type"] == "artifact":
                continue
            if allowed_types and row["entity_type"] not in allowed_types:
                continue

            rels = direct_relations.get(cand_id, [])
            rel_score = max((DIRECT_EDGE_WEIGHTS.get(r, 0.5) for r in rels), default=0.0)
            t_score = float(text_sim[j])

            if source_idx is not None:
                combined = self.text_weight * t_score + self.relation_weight * rel_score
            else:
                combined = t_score

            if combined < 0.08 and not rels:
                continue
            candidates.append((combined, j, t_score, rel_score, rels))

        candidates.sort(key=lambda x: x[0], reverse=True)
        recs: list[dict[str, Any]] = []

        for combined, j, t_score, rel_score, rels in candidates[: max(1, min(top_k, 20))]:
            row = self.index.df.iloc[j]
            cand_doc = self.index.documents_by_id[row["doc_id"]]
            src_info = retrieve_sources(cand_doc, self.index.documents_by_id, self.index.graph)
            terms = shared_terms[j]
            is_linked = len(rels) > 0

            # Build transparent human-readable reason (AR + EN)
            parts_ar: list[str] = []
            parts_en: list[str] = []
            if is_linked:
                rel_ar = "، ".join(RELATION_LABELS_AR.get(r, r) for r in rels[:2])
                rel_en = ", ".join(RELATION_LABELS_EN.get(r, r) for r in rels[:2])
                parts_ar.append(f"علاقة تاريخية/أرشيفية موثقة ({rel_ar})")
                parts_en.append(f"Documented database relation ({rel_en})")
            if t_score >= 0.08:
                if terms:
                    parts_ar.append(
                        f"تشابه نصي TF-IDF ({t_score:.2f}) في المصطلحات: {'، '.join(terms[:3])}"
                    )
                    parts_en.append(
                        f"TF-IDF textual similarity ({t_score:.2f}) via shared terms: {', '.join(terms[:3])}"
                    )
                else:
                    parts_ar.append(f"تشابه لفظي/حرفي TF-IDF ({t_score:.2f})")
                    parts_en.append(f"TF-IDF lexical/char similarity ({t_score:.2f})")

            media = cand_doc.get("media")
            recs.append({
                "doc_id": cand_doc["doc_id"],
                "entity_type": cand_doc["entity_type"],
                "entity_id": cand_doc["entity_id"],
                "slug": cand_doc.get("slug"),
                "title": cand_doc.get(f"title_{eff_lang}") or cand_doc["title_ar"],
                "title_ar": cand_doc["title_ar"],
                "title_en": cand_doc["title_en"],
                "summary": cand_doc.get(f"summary_{eff_lang}") or cand_doc.get("summary_ar") or "",
                "media_id": media["id"] if media else None,
                "media_asset_path": media["asset_path"] if media else None,
                "combined_score": round(combined, 4),
                "text_similarity": round(t_score, 4),
                "graph_relation_score": round(rel_score, 4),
                "is_historically_linked": is_linked,
                "relation_types": rels,
                "shared_terms": terms,
                "reason_ar": " + ".join(parts_ar) if parts_ar else "تشابه نصي عام",
                "reason_en": " + ".join(parts_en) if parts_en else "General textual similarity",
                "evidence_level": src_info["evidence_level"],
                "citations": src_info["citations"][:3],
            })

        return {
            "doc_id": doc_id,
            "topic": topic,
            "language": eff_lang,
            "found": True,
            "scoring_policy": {
                "text_weight": self.text_weight,
                "relation_weight": self.relation_weight,
                "note_ar": "يُفصل بين درجة التشابه النصي (TF-IDF Cosine) والعلاقة التاريخية الموثقة في قاعدة البيانات دون خلط بينهما.",
                "note_en": "TF-IDF textual similarity and documented database relationships are scored and reported separately.",
            },
            "total_recommendations": len(recs),
            "recommendations": recs,
        }
