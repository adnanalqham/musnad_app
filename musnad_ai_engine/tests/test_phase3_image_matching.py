"""Automated pytest suite for MUSNAD AI Phase 3 Image Matching."""

from __future__ import annotations

import sys
from io import BytesIO
from pathlib import Path

import numpy as np
import pytest
from fastapi.testclient import TestClient
from PIL import Image, ImageEnhance

ENGINE_ROOT = Path(__file__).resolve().parents[1]
APP_ROOT = ENGINE_ROOT.parent
sys.path.insert(0, str(ENGINE_ROOT))

from src.api import app  # noqa: E402
from src.image_matching import ImageMatchingEngine  # noqa: E402


@pytest.fixture(scope="module")
def matcher() -> ImageMatchingEngine:
    return ImageMatchingEngine(ENGINE_ROOT)


@pytest.fixture(scope="module")
def client() -> TestClient:
    with TestClient(app) as tc:
        yield tc


def _jpeg_bytes(img: Image.Image, quality: int = 45) -> bytes:
    bio = BytesIO()
    img.convert("RGB").save(bio, format="JPEG", quality=quality)
    return bio.getvalue()


def test_visual_index_shapes_and_normalization(matcher: ImageMatchingEngine) -> None:
    assert len(matcher.catalog) == 26
    assert matcher.embeddings["mobilenetv2_pad"].shape == (26, 1280)
    assert matcher.embeddings["mobilenetv2_crop"].shape == (26, 1280)
    assert matcher.embeddings["classical"].shape == (26, 384)
    for m in ("mobilenetv2_pad", "mobilenetv2_crop", "classical"):
        norms = np.linalg.norm(matcher.embeddings[m], axis=1)
        assert np.allclose(norms, 1.0, atol=1e-4)


def test_archive_match_returns_provenance_and_disclaimer(matcher: ImageMatchingEngine) -> None:
    src = APP_ROOT / "assets" / "images" / "archive" / "barran-temple-01.webp"
    img = Image.open(src).convert("RGB")
    bright = ImageEnhance.Brightness(img).enhance(1.25)
    res = matcher.match_image(_jpeg_bytes(bright), method="mobilenetv2_crop", top_k=5)

    assert res["has_sufficient_evidence"] is True
    assert res["is_confirmed_identification"] is False
    assert "مؤشر تقني" in res["disclaimer_ar"]
    assert res["matches"][0]["media_id"] == 1
    assert res["matches"][0]["is_confirmed_match"] is False
    assert any(e["doc_id"] == "site:1" for e in res["matches"][0]["linked_entities"])
    assert len(res["matches"][0]["citations"]) >= 1


def test_ood_synthetic_image_rejected_honestly(matcher: ImageMatchingEngine) -> None:
    noise = np.random.default_rng(7).integers(0, 255, (240, 240, 3), dtype=np.uint8)
    res = matcher.match_image(_jpeg_bytes(Image.fromarray(noise, "RGB"), quality=85))
    assert res["match_status"] == "insufficient_evidence"
    assert res["has_sufficient_evidence"] is False
    assert res["matches"] == []

    # Graphic vector logo depicting temple pillars must also stay below calibrated threshold (0.56)
    logo_path = APP_ROOT / "assets" / "images" / "brand" / "logo.png"
    res_logo = matcher.match_image(logo_path.read_bytes(), method="mobilenetv2_crop")
    assert res_logo["match_status"] == "insufficient_evidence"
    assert res_logo["has_sufficient_evidence"] is False


def test_corrupt_and_unsupported_payload_rejected(matcher: ImageMatchingEngine) -> None:
    with pytest.raises(Exception):
        matcher.match_image(b"not-an-image-at-all")
    with pytest.raises(ValueError):
        matcher.match_image(b"")


def test_fastapi_image_endpoints(client: TestClient) -> None:
    h = client.get("/health")
    assert h.status_code == 200
    assert h.json()["capabilities"]["image_matching"] is True

    cat = client.get("/image-catalog")
    assert cat.status_code == 200
    assert cat.json()["total_images"] == 26

    src = APP_ROOT / "assets" / "images" / "archive" / "shibam-panorama.webp"
    resp = client.post(
        "/image-match",
        files={"file": ("shibam-panorama.webp", src.read_bytes(), "image/webp")},
        data={"method": "mobilenetv2_crop", "top_k": "3", "lang": "ar"},
    )
    assert resp.status_code == 200
    data = resp.json()
    assert data["is_confirmed_identification"] is False
    assert data["matches"][0]["media_id"] == 4

    bad = client.post(
        "/image-match",
        files={"file": ("fake.txt", b"hello world", "text/plain")},
    )
    assert bad.status_code == 400
