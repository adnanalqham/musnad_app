#!/usr/bin/env python3
"""Evaluate Phase 2 IR & Recommendation engine with real metrics and ablation study.

Calculates:
- Precision@1, Precision@3, Precision@5
- Recall@3, Recall@5
- MRR (Mean Reciprocal Rank)
- Out-of-domain rejection rate
- Ablation: word-only vs char-only vs hybrid, and raw Arabic vs normalized Arabic
- Worked numerical TF-IDF & Cosine Similarity trace for academic defense
"""

from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

import numpy as np
from sklearn.metrics.pairwise import cosine_similarity

ENGINE_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ENGINE_ROOT))

from src.recommendation_engine import RecommendationEngine  # noqa: E402
from src.similarity_search import SimilaritySearchEngine  # noqa: E402
from src.text_preprocessing import preprocess_arabic  # noqa: E402
from src.tfidf_vectorizer import build_tfidf_index  # noqa: E402


def _eval_retrieval(engine: SimilaritySearchEngine, queries: list[dict[str, Any]], label: str) -> dict[str, Any]:
    p1_list, p3_list, p5_list = [], [], []
    r3_list, r5_list, rr_list = [], [], []
    per_query = []

    for q in queries:
        res = engine.search(q["query"], lang=q["lang"], top_k=5, min_score=0.01)
        retrieved = [h["doc_id"] for h in res["results"]]
        rel = set(q["relevant_doc_ids"])

        def p_at(k: int) -> float:
            sub = retrieved[:k]
            return sum(1 for d in sub if d in rel) / max(1, k)

        def r_at(k: int) -> float:
            sub = retrieved[:k]
            return sum(1 for d in sub if d in rel) / max(1, len(rel))

        rr = 0.0
        for rank, d in enumerate(retrieved, start=1):
            if d in rel:
                rr = 1.0 / rank
                break

        p1, p3, p5 = p_at(1), p_at(3), p_at(5)
        r3, r5 = r_at(3), r_at(5)
        p1_list.append(p1)
        p3_list.append(p3)
        p5_list.append(p5)
        r3_list.append(r3)
        r5_list.append(r5)
        rr_list.append(rr)

        per_query.append({
            "id": q["id"],
            "lang": q["lang"],
            "category": q["category"],
            "query": q["query"],
            "top_score": res["top_score"],
            "top_5_doc_ids": retrieved,
            "relevant_doc_ids": q["relevant_doc_ids"],
            "p@1": round(p1, 4),
            "p@3": round(p3, 4),
            "p@5": round(p5, 4),
            "r@3": round(r3, 4),
            "r@5": round(r5, 4),
            "rr": round(rr, 4),
        })

    return {
        "configuration": label,
        "num_queries": len(queries),
        "precision_at_1": round(float(np.mean(p1_list)), 4),
        "precision_at_3": round(float(np.mean(p3_list)), 4),
        "precision_at_5": round(float(np.mean(p5_list)), 4),
        "recall_at_3": round(float(np.mean(r3_list)), 4),
        "recall_at_5": round(float(np.mean(r5_list)), 4),
        "mrr": round(float(np.mean(rr_list)), 4),
        "per_query": per_query,
    }


def _worked_example(index) -> dict[str, Any]:
    """Extract real TF-IDF vector weights & cosine calculation for 'معبد بران'."""
    query = "ما أهمية معبد برّان؟"
    proc = preprocess_arabic(query)
    q_vec = index.ar_word_vectorizer.transform([proc])
    feature_names = index.ar_word_vectorizer.get_feature_names_out()
    idf_vals = index.ar_word_vectorizer.idf_

    q_terms = []
    for col in q_vec.indices:
        idx_in_data = list(q_vec.indices).index(col)
        q_terms.append({
            "term": str(feature_names[col]),
            "idf": round(float(idf_vals[col]), 4),
            "query_tfidf_weight": round(float(q_vec.data[idx_in_data]), 4),
        })

    doc_scores = cosine_similarity(q_vec, index.ar_word_matrix).ravel()
    top3 = np.argsort(-doc_scores)[:3]
    top_docs = []
    for j in top3:
        d_vec = index.ar_word_matrix[j]
        overlap_terms = []
        prod = q_vec.multiply(d_vec).tocoo()
        for c, val in sorted(zip(prod.col, prod.data), key=lambda x: -x[1])[:5]:
            overlap_terms.append({
                "term": str(feature_names[c]),
                "dot_contribution": round(float(val), 4),
            })
        top_docs.append({
            "doc_id": index.df.iloc[j]["doc_id"],
            "title_ar": index.df.iloc[j]["title_ar"],
            "word_cosine": round(float(doc_scores[j]), 4),
            "shared_contributions": overlap_terms,
        })

    return {
        "raw_query": query,
        "preprocessed_query": proc,
        "query_terms": q_terms,
        "top_3_word_cosine": top_docs,
    }


def main() -> int:
    data_dir = ENGINE_ROOT / "data"
    bench = json.loads((ENGINE_ROOT / "tests" / "evaluation_dataset.json").read_text(encoding="utf-8"))
    queries = bench["retrieval_queries"]
    ood = bench["out_of_domain_queries"]
    rec_cases = bench["recommendation_cases"]

    # Build production index & ablation variants
    idx_full = build_tfidf_index(data_dir, remove_stopwords=True, apply_light_ar_norm=True, field_boost=True)
    idx_raw = build_tfidf_index(data_dir, remove_stopwords=False, apply_light_ar_norm=False, field_boost=False)

    eng_hybrid = SimilaritySearchEngine(idx_full, word_weight=0.65, char_weight=0.35, enforce_oov_guard=True, apply_title_prior=True)
    eng_hybrid_no_prior = SimilaritySearchEngine(idx_full, word_weight=0.65, char_weight=0.35, enforce_oov_guard=False, apply_title_prior=False)
    eng_word_only = SimilaritySearchEngine(idx_full, word_weight=1.0, char_weight=0.0, enforce_oov_guard=False, apply_title_prior=False)
    eng_char_only = SimilaritySearchEngine(idx_full, word_weight=0.0, char_weight=1.0, enforce_oov_guard=False, apply_title_prior=False)
    eng_raw = SimilaritySearchEngine(idx_raw, word_weight=0.65, char_weight=0.35, enforce_oov_guard=False, apply_title_prior=False)

    res_hybrid = _eval_retrieval(eng_hybrid, queries, "Hybrid + AR Norm + Field Boost + Title/Artifact Prior")
    res_hybrid_np = _eval_retrieval(eng_hybrid_np := eng_hybrid_no_prior, queries, "Hybrid Word(0.65)+Char(0.35) + AR Norm + Field Boost")
    res_word = _eval_retrieval(eng_word_only, queries, "Word TF-IDF Only + AR Norm + Field Boost")
    res_char = _eval_retrieval(eng_char_only, queries, "Char n-gram(3-5) TF-IDF Only + AR Norm + Field Boost")
    res_raw = _eval_retrieval(eng_raw, queries, "Raw Baseline (No Stopwords/No LightNorm/No Boost)")

    # Subset AR vs EN breakdown for production hybrid config
    ar_queries = [q for q in queries if q["lang"] == "ar"]
    en_queries = [q for q in queries if q["lang"] == "en"]
    res_ar = _eval_retrieval(eng_hybrid, ar_queries, "Hybrid — Arabic Only")
    res_en = _eval_retrieval(eng_hybrid, en_queries, "Hybrid — English Only")

    # Out-of-domain honesty threshold test (real threshold=0.14)
    ood_results = []
    rejected = 0
    for item in ood:
        out = eng_hybrid.search(item["query"], lang=item["lang"], top_k=3)
        ok = not out["has_sufficient_evidence"]
        if ok:
            rejected += 1
        ood_results.append({
            "id": item["id"],
            "query": item["query"],
            "lang": item["lang"],
            "top_score": out["top_score"],
            "threshold": out["threshold_used"],
            "rejected_honestly": ok,
            "leaked_top_doc": out["results"][0]["doc_id"] if out["results"] else None,
        })

    # Recommendation checks
    rec_engine = RecommendationEngine(idx_full)
    rec_eval = []
    for case in rec_cases:
        out = rec_engine.recommend(doc_id=case["doc_id"], lang=case["lang"], top_k=5)
        rec_ids = [r["doc_id"] for r in out["recommendations"]]
        hits = [r for r in case["expected_related_any"] if r in rec_ids]
        rec_eval.append({
            "id": case["id"],
            "doc_id": case["doc_id"],
            "lang": case["lang"],
            "top_5": rec_ids,
            "expected_hits_in_top_5": hits,
            "hit_ratio": round(len(hits) / len(case["expected_related_any"]), 4),
            "sample_reason": out["recommendations"][0]["reason_ar" if case["lang"] == "ar" else "reason_en"] if out["recommendations"] else "",
            "top_1_scores": {
                "combined": out["recommendations"][0]["combined_score"],
                "text_similarity": out["recommendations"][0]["text_similarity"],
                "graph_relation_score": out["recommendations"][0]["graph_relation_score"],
                "is_historically_linked": out["recommendations"][0]["is_historically_linked"],
            } if out["recommendations"] else None,
        })

    summary = {
        "production_hybrid": res_hybrid,
        "production_ar_only": {k: v for k, v in res_ar.items() if k != "per_query"},
        "production_en_only": {k: v for k, v in res_en.items() if k != "per_query"},
        "ablation": [
            {k: v for k, v in res_raw.items() if k != "per_query"},
            {k: v for k, v in res_word.items() if k != "per_query"},
            {k: v for k, v in res_char.items() if k != "per_query"},
            {k: v for k, v in res_hybrid_np.items() if k != "per_query"},
            {k: v for k, v in res_hybrid.items() if k != "per_query"},
        ],
        "out_of_domain": {
            "total": len(ood),
            "rejected_honestly": rejected,
            "rejection_rate": round(rejected / max(1, len(ood)), 4),
            "details": ood_results,
        },
        "recommendation_evaluation": rec_eval,
        "worked_example_tfidf": _worked_example(idx_full),
    }

    out_file = data_dir / "phase2_evaluation_results.json"
    out_file.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")

    print("=== ABLATION SUMMARY ===")
    for row in summary["ablation"]:
        print(f"{row['configuration']}: P@1={row['precision_at_1']:.3f} P@3={row['precision_at_3']:.3f} P@5={row['precision_at_5']:.3f} R@3={row['recall_at_3']:.3f} R@5={row['recall_at_5']:.3f} MRR={row['mrr']:.3f}")
    print(f"\nAR subset: P@1={res_ar['precision_at_1']:.3f} R@5={res_ar['recall_at_5']:.3f} MRR={res_ar['mrr']:.3f}")
    print(f"EN subset: P@1={res_en['precision_at_1']:.3f} R@5={res_en['recall_at_5']:.3f} MRR={res_en['mrr']:.3f}")
    print(f"OOD Rejection: {rejected}/{len(ood)} ({summary['out_of_domain']['rejection_rate']:.1%})")
    for o in ood_results:
        print(f"  {o['id']}: score={o['top_score']:.4f} rejected={o['rejected_honestly']} ({o['query']})")
    print(f"\nSaved full evaluation to {out_file}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
