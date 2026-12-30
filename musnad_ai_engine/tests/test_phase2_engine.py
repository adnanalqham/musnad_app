"""Automated pytest suite for MUSNAD AI Engine (Phase 2)."""

from __future__ import annotations

import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

ENGINE_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ENGINE_ROOT))

from src.api import app  # noqa: E402
from src.recommendation_engine import RecommendationEngine  # noqa: E402
from src.similarity_search import SimilaritySearchEngine  # noqa: E402
from src.text_preprocessing import (  # noqa: E402
    detect_language,
    extract_codes,
    preprocess_arabic,
    preprocess_english,
)
from src.tfidf_vectorizer import MusnadTfidfIndex  # noqa: E402

ARTIFACTS_DIR = ENGINE_ROOT / "artifacts"


@pytest.fixture(scope="module")
def index() -> MusnadTfidfIndex:
    assert (ARTIFACTS_DIR / "tfidf_index.joblib").exists(), "Run scripts/build_index.py first"
    return MusnadTfidfIndex.load(ARTIFACTS_DIR)


@pytest.fixture(scope="module")
def search_engine(index: MusnadTfidfIndex) -> SimilaritySearchEngine:
    return SimilaritySearchEngine(index)


@pytest.fixture(scope="module")
def rec_engine(index: MusnadTfidfIndex) -> RecommendationEngine:
    return RecommendationEngine(index)


@pytest.fixture(scope="module")
def client() -> TestClient:
    with TestClient(app) as tc:
        yield tc


def test_arabic_preprocessing_preserves_names_and_handles_variants() -> None:
    assert "سبا" in preprocess_arabic("السبئيون في مملكة سبأ").split()
    assert "مارب" in preprocess_arabic("مأرب").split()
    assert "معبد" in preprocess_arabic("معابد").split()
    assert "نقش" in preprocess_arabic("النقوش").split()
    # Protected proper noun should NOT have 'ال' blindly stripped
    assert "اليمن" in preprocess_arabic("تاريخ اليمن القديم").split()
    assert "مسند" in preprocess_arabic("خط المسند").split()
    assert "بران" in preprocess_arabic("مَعبد بَرّان").split()


def test_english_and_musnad_detection() -> None:
    assert detect_language("ما هي مملكة سبأ؟") == "ar"
    assert detect_language("Tell me about Barran Temple") == "en"
    assert detect_language("\U00010A6A\U00010A68\U00010A71") == "musnad"
    assert "FITZ-SAB-01" in extract_codes("Search inscription fitz-sab-01 please")
    assert "saba" in preprocess_english("Sabaean inscriptions").split()


def test_persisted_index_integrity(index: MusnadTfidfIndex) -> None:
    assert len(index.df) == 67
    # Article #6 EN draft must be strictly excluded from published EN index
    art6_idx = index.doc_id_to_idx["article:6"]
    assert bool(index.ar_published_mask[art6_idx]) is True
    assert bool(index.en_published_mask[art6_idx]) is False
    assert index.df.iloc[art6_idx]["en_raw_len"] == 0


def test_retrieval_barran_saba_and_musnad(search_engine: SimilaritySearchEngine) -> None:
    barran = search_engine.search("حدثني عن معبد برّان", top_k=5)
    assert barran["has_sufficient_evidence"] is True
    assert barran["results"][0]["doc_id"] == "site:1"
    assert barran["results"][0]["media_id"] == 1
    assert len(barran["results"][0]["citations"]) >= 1

    saba = search_engine.search("ما هي مملكة سبأ؟", top_k=5)
    assert saba["has_sufficient_evidence"] is True
    assert any(r["doc_id"] == "civilization:1" for r in saba["results"][:3])

    code = search_engine.search("FITZ-SAB-01", top_k=3)
    assert code["has_sufficient_evidence"] is True
    assert code["results"][0]["doc_id"] == "inscription:4"

    musnad = search_engine.search("\U00010A6A\U00010A68\U00010A71", top_k=5)
    assert musnad["has_sufficient_evidence"] is True
    assert all(r["entity_type"] == "inscription" for r in musnad["results"])


def test_draft_article_excluded_from_english_search(search_engine: SimilaritySearchEngine) -> None:
    en_res = search_engine.search("Rasulid astrolabe ikat draft awaiting review", lang="en", top_k=10)
    assert all(r["doc_id"] != "article:6" for r in en_res["results"])

    ar_res = search_engine.search("أسطرلاب الرسوليين والإيكات اليماني", lang="ar", top_k=5)
    assert any(r["doc_id"] == "article:6" for r in ar_res["results"])


def test_out_of_domain_returns_insufficient_evidence(search_engine: SimilaritySearchEngine) -> None:
    for q in ("ما هي عاصمة فرنسا؟", "how to cook pasta carbonara"):
        res = search_engine.search(q, top_k=5)
        assert res["has_sufficient_evidence"] is False, f"Unexpected match on OOD query: {q} -> {res['results']}"
        assert res["results"] == []


def test_recommendations_separate_text_similarity_from_relations(rec_engine: RecommendationEngine) -> None:
    res = rec_engine.recommend(doc_id="site:1", lang="ar", top_k=6)
    assert res["found"] is True
    assert len(res["recommendations"]) == 6
    assert all(r["doc_id"] != "site:1" for r in res["recommendations"])
    for item in res["recommendations"]:
        assert "text_similarity" in item
        assert "graph_relation_score" in item
        assert "is_historically_linked" in item
        assert item["reason_ar"]
    assert any(r["is_historically_linked"] for r in res["recommendations"])


def test_fastapi_endpoints(client: TestClient) -> None:
    h = client.get("/health")
    assert h.status_code == 200
    assert h.json()["status"] == "ok"
    assert h.json()["index_loaded"] is True
    assert h.json()["capabilities"]["generative_llm"] is False

    s = client.post("/search", json={"query": "معبد بران", "top_k": 3})
    assert s.status_code == 200
    assert s.json()["results"][0]["doc_id"] == "site:1"

    sg = client.get("/search", params={"q": "Barran Temple", "lang": "en", "top_k": 3})
    assert sg.status_code == 200
    assert sg.json()["results"][0]["doc_id"] == "site:1"

    rec = client.post("/recommend", json={"doc_id": "civilization:1", "lang": "ar", "top_k": 4})
    assert rec.status_code == 200
    assert len(rec.json()["recommendations"]) == 4

    doc = client.get("/documents/site:1")
    assert doc.status_code == 200
    assert doc.json()["document"]["slug"] == "barran-temple-marib"
    assert len(doc.json()["relations"]) >= 1

    missing = client.get("/documents/site:999")
    assert missing.status_code == 404
