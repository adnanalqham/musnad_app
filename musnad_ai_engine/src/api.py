"""FastAPI local service for MUSNAD AI Engine (Phase 2).

Serves the persisted TF-IDF + Cosine Similarity index cleanly without
rebuilding matrices on each request.
"""

from __future__ import annotations

from contextlib import asynccontextmanager
from pathlib import Path
from typing import Any

from fastapi import FastAPI, File, Form, HTTPException, Query, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from .image_matching import ImageMatchingEngine
from .recommendation_engine import RecommendationEngine
from .similarity_search import SimilaritySearchEngine
from .source_retrieval import retrieve_sources
from .tfidf_vectorizer import MusnadTfidfIndex

ENGINE_ROOT = Path(__file__).resolve().parents[1]
ARTIFACTS_DIR = ENGINE_ROOT / "artifacts"


class SearchRequest(BaseModel):
    query: str = Field(..., min_length=1, max_length=500, description="Question or keyword in AR, EN, or Musnad Unicode.")
    lang: str = Field("auto", description="auto | ar | en")
    top_k: int = Field(5, ge=1, le=25)
    entity_types: list[str] | None = Field(None, description="Optional filter e.g. ['site','civilization'].")
    min_score: float | None = Field(None, ge=0.0, le=1.0)


class RecommendRequest(BaseModel):
    doc_id: str | None = Field(None, description="Document ID e.g. 'site:1' or 'civilization:1'.")
    topic: str | None = Field(None, description="Free-text topic if doc_id is omitted.")
    lang: str = Field("ar", description="auto | ar | en")
    top_k: int = Field(6, ge=1, le=20)
    target_types: list[str] | None = None
    include_artifacts: bool = True


_state: dict[str, Any] = {}


def _load_index_into_state() -> None:
    index = MusnadTfidfIndex.load(ARTIFACTS_DIR)
    _state["index"] = index
    _state["search"] = SimilaritySearchEngine(index)
    _state["recommend"] = RecommendationEngine(index)
    if (ARTIFACTS_DIR / "image_index.npz").exists():
        _state["image_matcher"] = ImageMatchingEngine(ENGINE_ROOT)


@asynccontextmanager
async def lifespan(_app: FastAPI):
    _load_index_into_state()
    yield
    _state.clear()


app = FastAPI(
    title="MUSNAD AI Engine",
    version="0.3.0",
    description=(
        "Offline-first classical IR, Content-Based Recommendation, and Experimental "
        "Archaeological Image Matching API over the verified MUSNAD Ancient Yemen "
        "dataset (Phase 2 + Phase 3). Not a conversational LLM or confirmed authenticator."
    ),
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["GET", "POST"],
    allow_headers=["*"],
)


def _require_engine() -> tuple[MusnadTfidfIndex, SimilaritySearchEngine, RecommendationEngine]:
    if "index" not in _state:
        _load_index_into_state()
    return _state["index"], _state["search"], _state["recommend"]


def _require_image_matcher() -> ImageMatchingEngine:
    if "image_matcher" not in _state:
        _load_index_into_state()
    if "image_matcher" not in _state:
        raise HTTPException(
            status_code=503,
            detail="Image matching index is not built. Run scripts/build_image_index.py first.",
        )
    return _state["image_matcher"]


@app.get("/health")
def health() -> dict[str, Any]:
    index, _, _ = _require_engine()
    img_ready = "image_matcher" in _state
    return {
        "status": "ok",
        "service": "musnad-ai-engine",
        "version": "0.3.0",
        "index_loaded": True,
        "image_index_loaded": img_ready,
        "capabilities": {
            "information_retrieval": True,
            "content_recommendation": True,
            "image_matching": img_ready,
            "generative_llm": False,
        },
        "index_metadata": index.metadata,
        "image_index_metadata": _state["image_matcher"].meta if img_ready else None,
    }


@app.post("/search")
def search_post(req: SearchRequest) -> dict[str, Any]:
    _, search_engine, _ = _require_engine()
    return search_engine.search(
        req.query,
        lang=req.lang,
        top_k=req.top_k,
        entity_types=req.entity_types,
        min_score=req.min_score,
    )


@app.get("/search")
def search_get(
    q: str = Query(..., min_length=1, max_length=500),
    lang: str = Query("auto"),
    top_k: int = Query(5, ge=1, le=25),
    entity_type: str | None = Query(None),
) -> dict[str, Any]:
    _, search_engine, _ = _require_engine()
    return search_engine.search(
        q,
        lang=lang,
        top_k=top_k,
        entity_types=[entity_type] if entity_type else None,
    )


@app.post("/recommend")
def recommend_post(req: RecommendRequest) -> dict[str, Any]:
    _, _, rec_engine = _require_engine()
    if not req.doc_id and not (req.topic and req.topic.strip()):
        raise HTTPException(status_code=400, detail="Provide either doc_id or topic.")
    res = rec_engine.recommend(
        doc_id=req.doc_id,
        topic=req.topic,
        lang=req.lang,
        top_k=req.top_k,
        target_types=req.target_types,
        include_artifacts=req.include_artifacts,
    )
    if req.doc_id and not res["found"]:
        raise HTTPException(status_code=404, detail=res["message_en"])
    return res


@app.get("/recommend")
def recommend_get(
    doc_id: str | None = Query(None),
    topic: str | None = Query(None),
    lang: str = Query("ar"),
    top_k: int = Query(6, ge=1, le=20),
    target_type: str | None = Query(None),
    include_artifacts: bool = Query(True),
) -> dict[str, Any]:
    _, _, rec_engine = _require_engine()
    if not doc_id and not (topic and topic.strip()):
        raise HTTPException(status_code=400, detail="Provide either doc_id or topic.")
    res = rec_engine.recommend(
        doc_id=doc_id,
        topic=topic,
        lang=lang,
        top_k=top_k,
        target_types=[target_type] if target_type else None,
        include_artifacts=include_artifacts,
    )
    if doc_id and not res["found"]:
        raise HTTPException(status_code=404, detail=res["message_en"])
    return res


@app.get("/documents/{doc_id}")
def get_document(doc_id: str) -> dict[str, Any]:
    index, _, _ = _require_engine()
    doc = index.documents_by_id.get(doc_id)
    if doc is None:
        raise HTTPException(status_code=404, detail=f"Document '{doc_id}' not found.")
    src_info = retrieve_sources(doc, index.documents_by_id, index.graph)
    edges = index.graph.get(doc_id, [])
    return {
        "document": doc,
        "evidence_level": src_info["evidence_level"],
        "resolved_citations": src_info["citations"],
        "provenance": src_info["provenance"],
        "relations": [
            {
                "target": e["target"],
                "relation": e["relation"],
                "target_title_ar": index.documents_by_id.get(e["target"], {}).get("title_ar"),
                "target_title_en": index.documents_by_id.get(e["target"], {}).get("title_en"),
                "target_type": index.documents_by_id.get(e["target"], {}).get("entity_type"),
            }
            for e in edges
        ],
    }


@app.get("/image-catalog")
def get_image_catalog() -> dict[str, Any]:
    matcher = _require_image_matcher()
    return {
        "total_images": len(matcher.catalog),
        "models": matcher.meta.get("models", {}),
        "images": matcher.catalog,
    }


@app.post("/image-match")
async def image_match(
    file: UploadFile = File(...),
    method: str = Form("mobilenetv2_crop"),
    top_k: int = Form(5),
    lang: str = Form("ar"),
    min_score: float | None = Form(None),
) -> dict[str, Any]:
    matcher = _require_image_matcher()
    content = await file.read()
    try:
        return matcher.match_image(
            content,
            method=method,
            top_k=max(1, min(top_k, 10)),
            lang=lang,
            min_score=min_score,
        )
    except (ValueError, OSError) as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
