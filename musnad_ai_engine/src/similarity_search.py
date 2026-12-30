"""Information Retrieval engine using dual-language TF-IDF + Cosine Similarity."""

from __future__ import annotations

from typing import Any

import numpy as np
from sklearn.metrics.pairwise import cosine_similarity

from .source_retrieval import format_search_hit
from .text_preprocessing import (
    detect_language,
    extract_codes,
    extract_musnad_segments,
    preprocess_arabic,
    preprocess_english,
)
from .tfidf_vectorizer import MusnadTfidfIndex

DEFAULT_WORD_WEIGHT = 0.65
DEFAULT_CHAR_WEIGHT = 0.35
DEFAULT_THRESHOLD_AR = 0.14
DEFAULT_THRESHOLD_EN = 0.14
# Dampens L2-norm short-caption dominance of photo plates relative to rich articles/sites
DEFAULT_ARTIFACT_DAMPENING = 0.70


class SimilaritySearchEngine:
    """Classical TF-IDF + Cosine Similarity retrieval engine (NOT an LLM)."""

    def __init__(
        self,
        index: MusnadTfidfIndex,
        *,
        word_weight: float = DEFAULT_WORD_WEIGHT,
        char_weight: float = DEFAULT_CHAR_WEIGHT,
        threshold_ar: float = DEFAULT_THRESHOLD_AR,
        threshold_en: float = DEFAULT_THRESHOLD_EN,
        enforce_oov_guard: bool = True,
        apply_title_prior: bool = True,
    ) -> None:
        self.index = index
        self.word_weight = word_weight
        self.char_weight = char_weight
        self.threshold_ar = threshold_ar
        self.threshold_en = threshold_en
        self.enforce_oov_guard = enforce_oov_guard
        self.apply_title_prior = apply_title_prior

    def _compute_scores(
        self,
        query: str,
        lang: str,
    ) -> tuple[np.ndarray, np.ndarray, np.ndarray, np.ndarray, str, float]:
        """Compute word cosine, char cosine, exact code/musnad boost, combined score, and OOV vocab coverage."""
        n_docs = len(self.index.df)
        word_scores = np.zeros(n_docs, dtype=np.float64)
        char_scores = np.zeros(n_docs, dtype=np.float64)
        exact_scores = np.zeros(n_docs, dtype=np.float64)
        vocab_coverage = 1.0

        detected = detect_language(query) if lang in ("auto", "", None) else lang
        codes = set(extract_codes(query))
        musnad_chars = extract_musnad_segments(query)

        effective_lang = detected
        if detected == "mixed":
            ar_part = preprocess_arabic(query)
            en_part = preprocess_english(query)
            ar_w = self._cosine_1d(self.index.ar_word_vectorizer, self.index.ar_word_matrix, ar_part)
            ar_c = self._cosine_1d(self.index.ar_char_vectorizer, self.index.ar_char_matrix, ar_part)
            en_w = self._cosine_1d(self.index.en_word_vectorizer, self.index.en_word_matrix, en_part)
            en_c = self._cosine_1d(self.index.en_char_vectorizer, self.index.en_char_matrix, en_part)
            word_scores = np.maximum(ar_w, en_w)
            char_scores = np.maximum(ar_c, en_c)
            cov_ar = self._vocab_coverage(self.index.ar_word_vectorizer, ar_part)
            cov_en = self._vocab_coverage(self.index.en_word_vectorizer, en_part)
            vocab_coverage = max(cov_ar, cov_en)
            effective_lang = "ar" if len(ar_part) >= len(en_part) else "en"
        elif detected == "ar":
            proc = preprocess_arabic(query)
            if proc:
                word_scores = self._cosine_1d(self.index.ar_word_vectorizer, self.index.ar_word_matrix, proc)
                char_scores = self._cosine_1d(self.index.ar_char_vectorizer, self.index.ar_char_matrix, proc)
                vocab_coverage = self._vocab_coverage(self.index.ar_word_vectorizer, proc)
        elif detected == "en":
            proc = preprocess_english(query)
            if proc:
                word_scores = self._cosine_1d(self.index.en_word_vectorizer, self.index.en_word_matrix, proc)
                char_scores = self._cosine_1d(self.index.en_char_vectorizer, self.index.en_char_matrix, proc)
                vocab_coverage = self._vocab_coverage(self.index.en_word_vectorizer, proc)

        # Exact epigraphic/museum code matches (e.g. FITZ-SAB-01, MET-327483)
        exact_hit = False
        if codes:
            for idx, doc_code_set in self.index.doc_codes.items():
                if codes & doc_code_set:
                    exact_scores[idx] = 1.0
                    exact_hit = True

        # Exact Old South Arabian Unicode Musnad substring match (U+10A60-U+10A7F)
        if musnad_chars:
            raw_clean = "".join(c for c in query if "\U00010A60" <= c <= "\U00010A7F" or c == " ")
            needle_parts = [p for p in raw_clean.split() if p]
            for idx, mtxt in self.index.doc_musnad.items():
                if not mtxt:
                    continue
                if any(part in mtxt for part in needle_parts):
                    exact_scores[idx] = max(exact_scores[idx], 1.0)
                    exact_hit = True

        if exact_hit:
            vocab_coverage = 1.0

        combined = self.word_weight * word_scores + self.char_weight * char_scores

        if self.apply_title_prior:
            # Gentle exact-title-term alignment + dampens short caption L2 length bias
            q_proc = (
                preprocess_arabic(query) if effective_lang == "ar" else preprocess_english(query)
            )
            q_set = {t for t in q_proc.split() if len(t) >= 2}
            if q_set:
                title_col = "title_ar" if effective_lang == "ar" else "title_en"
                for idx in range(n_docs):
                    if combined[idx] <= 0:
                        continue
                    row = self.index.df.iloc[idx]
                    t_proc = (
                        preprocess_arabic(str(row[title_col]))
                        if effective_lang == "ar"
                        else preprocess_english(str(row[title_col]))
                    )
                    t_set = set(t_proc.split())
                    overlap = len(q_set & t_set)
                    if overlap > 0:
                        # Title F1-style alignment: rewards both query coverage AND title precision
                        # so "مملكة سبأ" ranks above long book titles containing "مملكة سبأ",
                        # and "معبد برّان (عرش بلقيس)" ranks above verbose photo captions.
                        q_cov = overlap / len(q_set)
                        t_prec = overlap / max(1, len(t_set))
                        title_f1 = (2.0 * q_cov * t_prec) / (q_cov + t_prec)
                        combined[idx] += 0.14 * title_f1 + 0.06 * q_cov
                    if row["entity_type"] == "artifact":
                        combined[idx] *= DEFAULT_ARTIFACT_DAMPENING

        combined = np.maximum(combined, exact_scores * 0.98)
        return word_scores, char_scores, exact_scores, combined, effective_lang, vocab_coverage

    @staticmethod
    def _vocab_coverage(vectorizer, processed_text: str) -> float:
        """Fraction of unique preprocessed query tokens present in corpus word vocabulary."""
        tokens = {t for t in processed_text.split() if len(t) >= 2}
        if not tokens:
            return 0.0
        vocab = vectorizer.vocabulary_
        known = sum(1 for t in tokens if t in vocab)
        return known / len(tokens)

    @staticmethod
    def _cosine_1d(vectorizer, matrix, text: str) -> np.ndarray:
        if not text.strip():
            return np.zeros(matrix.shape[0], dtype=np.float64)
        q_vec = vectorizer.transform([text])
        if q_vec.nnz == 0:
            return np.zeros(matrix.shape[0], dtype=np.float64)
        return cosine_similarity(q_vec, matrix).ravel()

    def search(
        self,
        query: str,
        *,
        lang: str = "auto",
        top_k: int = 5,
        entity_types: list[str] | None = None,
        min_score: float | None = None,
    ) -> dict[str, Any]:
        """Run TF-IDF Cosine Similarity retrieval and enforce honesty + OOV thresholds."""
        cleaned = (query or "").strip()
        if not cleaned:
            return {
                "query": query,
                "detected_language": "ar",
                "has_sufficient_evidence": False,
                "message_ar": "يرجى إدخال سؤال أو كلمة بحث صالحة.",
                "message_en": "Please enter a valid question or search term.",
                "threshold_used": self.threshold_ar,
                "vocab_coverage": 0.0,
                "total_matches": 0,
                "results": [],
            }

        word_s, char_s, exact_s, combined, eff_lang, vocab_cov = self._compute_scores(cleaned, lang)
        threshold = min_score if min_score is not None else (
            self.threshold_en if eff_lang == "en" else self.threshold_ar
        )

        # Strict OOV honesty guard: if a multi-word question contains mostly unknown
        # entities (e.g. "عاصمة فرنسا" -> فرنسا OOV, "FIFA World Cup" -> FIFA/Cup OOV),
        # refuse to masquerade a stray generic word hit as documented evidence.
        q_proc_check = (
            preprocess_arabic(cleaned) if eff_lang == "ar" else preprocess_english(cleaned)
        )
        n_unique_q = len({t for t in q_proc_check.split() if len(t) >= 2})
        oov_rejected = (
            self.enforce_oov_guard
            and min_score is None
            and eff_lang != "musnad"
            and (
                (n_unique_q == 1 and vocab_cov < 1.0)
                or (n_unique_q >= 2 and vocab_cov < 0.65)
            )
            and float(np.max(exact_s)) < 1.0
        )

        # Enforce locale published mask strictly (e.g. hide article:6 EN draft)
        pub_mask = (
            self.index.en_published_mask
            if eff_lang == "en"
            else self.index.ar_published_mask
        )

        allowed_types = set(entity_types) if entity_types else None
        ranked_indices = np.argsort(-combined)

        hits: list[dict[str, Any]] = []
        top_score = float(combined[ranked_indices[0]]) if len(ranked_indices) else 0.0
        if not oov_rejected:
            for idx in ranked_indices:
                score = float(combined[idx])
                if score < threshold:
                    break
                if not pub_mask[idx]:
                    continue
                row = self.index.df.iloc[idx]
                if allowed_types and row["entity_type"] not in allowed_types:
                    continue
                doc = self.index.documents_by_id[row["doc_id"]]
                hits.append(
                    format_search_hit(
                        doc,
                        query=cleaned,
                        locale=eff_lang,
                        similarity_score=min(score, 1.0),
                        score_breakdown={
                            "word_cosine": float(word_s[idx]),
                            "char_cosine": float(char_s[idx]),
                            "exact_code_or_musnad": float(exact_s[idx]),
                        },
                        documents_by_id=self.index.documents_by_id,
                        graph=self.index.graph,
                    )
                )
                if len(hits) >= max(1, min(top_k, 25)):
                    break

        has_evidence = len(hits) > 0
        is_short = n_unique_q <= 1
        note_ar = None
        note_en = None
        if not has_evidence:
            note_ar = (
                "لم أجد معلومات موثقة كافية في قاعدة بيانات مُسند للإجابة عن هذا السؤال. "
                "جرّب استخدام اسم حضارة أو موقع أثري أو رمز نقش مثل سبأ، معبد برّان، أو FITZ-SAB-01."
            )
            note_en = (
                "Insufficient documented evidence was found in the MUSNAD database to answer this query. "
                "Try naming a kingdom, site, or inscription code such as Saba, Barran Temple, or FITZ-SAB-01."
            )
        elif is_short and eff_lang != "musnad":
            note_ar = "السؤال قصير أو عام؛ عُرضت أقرب السجلات الموثقة، ويمكنك التخصيص للحصول على نتيجة أدق."
            note_en = "Short or broad query; closest documented records are shown. Add context for tighter results."

        return {
            "query": cleaned,
            "detected_language": eff_lang,
            "preprocessed_query": q_proc_check,
            "vocab_coverage": round(float(vocab_cov), 4),
            "oov_rejected": oov_rejected,
            "has_sufficient_evidence": has_evidence,
            "top_score": round(min(top_score, 1.0), 4),
            "threshold_used": round(float(threshold), 4),
            "message_ar": note_ar,
            "message_en": note_en,
            "total_matches": len(hits),
            "results": hits,
        }
