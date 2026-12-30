"""MUSNAD AI Engine — Phase 1: Data Loader & Corpus Builder."""

from __future__ import annotations

import hashlib
import json
import re
import sqlite3
from collections import Counter, defaultdict
from datetime import datetime, timezone
from html import unescape
from pathlib import Path
from typing import Any

_HTML_TAG_RE = re.compile(r"<[^>]+>")
_WS_RE = re.compile(r"\s+")

CITABLE_TYPE_TO_ENTITY = {
    r"App\Models\Civilization": "civilization",
    r"App\Models\HistoricalSite": "site",
    r"App\Models\Article": "article",
    r"App\Models\Book": "book",
    r"App\Models\Inscription": "inscription",
    r"App\Models\HistoricalFigure": "figure",
}


def strip_html(text: str | None) -> str:
    if not text:
        return ""
    cleaned = unescape(_HTML_TAG_RE.sub(" ", text))
    return _WS_RE.sub(" ", cleaned).strip()


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


class MusnadDataLoader:
    """Loads MUSNAD heritage records read-only from the verified SQLite database."""

    def __init__(self, app_root: Path | None = None) -> None:
        self.app_root = (app_root or Path(__file__).resolve().parents[2]).resolve()
        self.db_path = self.app_root / "assets" / "database" / "musnad.db"
        self.engine_root = Path(__file__).resolve().parents[1]
        self.data_dir = self.engine_root / "data"

    def _connect_readonly(self) -> sqlite3.Connection:
        if not self.db_path.exists():
            raise FileNotFoundError(f"SQLite database not found: {self.db_path}")
        uri = f"file:{self.db_path.as_posix()}?mode=ro"
        conn = sqlite3.connect(uri, uri=True)
        conn.row_factory = sqlite3.Row
        return conn

    def load_all(self) -> dict[str, Any]:
        conn = self._connect_readonly()
        try:
            tables = [
                "db_metadata",
                "authors_public",
                "media_assets",
                "categories",
                "tags",
                "sources",
                "source_citations",
                "civilizations",
                "civilization_translations",
                "historical_figures",
                "historical_sites",
                "site_translations",
                "civilization_site",
                "site_media",
                "inscriptions",
                "authors",
                "publishers",
                "books",
                "book_author",
                "book_links",
                "articles",
                "article_translations",
                "article_tag",
                "pages",
                "musnad_alphabet",
                "epigraphy_databases",
            ]
            raw = {
                t: [dict(r) for r in conn.execute(f"SELECT * FROM {t}").fetchall()]
                for t in tables
            }
        finally:
            conn.close()
        return raw

    def build_corpus(self) -> tuple[list[dict[str, Any]], dict[str, list[dict[str, str]]], list[dict[str, Any]], dict[str, Any]]:
        raw = self.load_all()

        media_by_id = {m["id"]: m for m in raw["media_assets"]}
        cat_by_id = {c["id"]: c for c in raw["categories"]}
        tag_by_id = {t["id"]: t for t in raw["tags"]}
        source_by_id = {s["id"]: s for s in raw["sources"]}
        author_by_id = {a["id"]: a for a in raw["authors"]}
        pub_by_id = {p["id"]: p for p in raw["publishers"]}
        public_author_by_id = {u["id"]: u for u in raw["authors_public"]}

        # Translations grouped by entity id and locale
        civ_tr: dict[int, dict[str, dict[str, Any]]] = defaultdict(dict)
        for tr in raw["civilization_translations"]:
            civ_tr[tr["civilization_id"]][tr["locale"]] = tr

        site_tr: dict[int, dict[str, dict[str, Any]]] = defaultdict(dict)
        for tr in raw["site_translations"]:
            site_tr[tr["historical_site_id"]][tr["locale"]] = tr

        art_tr: dict[int, dict[str, dict[str, Any]]] = defaultdict(dict)
        for tr in raw["article_translations"]:
            art_tr[tr["article_id"]][tr["locale"]] = tr

        # Citations grouped by "entity_type:entity_id"
        citations_map: dict[str, list[dict[str, Any]]] = defaultdict(list)
        for c in raw["source_citations"]:
            etype = CITABLE_TYPE_TO_ENTITY.get(c["citable_type"])
            if not etype:
                continue
            src = source_by_id.get(c["source_id"])
            if not src:
                continue
            citations_map[f"{etype}:{c['citable_id']}"].append({
                "source_id": src["id"],
                "title": src["title"],
                "author_or_institution": src["author_or_institution"],
                "year": src["year"],
                "source_type": src["source_type"],
                "url": src["url"],
                "locator": c["locator"],
                "note_ar": c["note_ar"],
                "note_en": c["note_en"],
            })

        # Pivots
        civ_to_sites: dict[int, list[int]] = defaultdict(list)
        site_to_civs: dict[int, list[int]] = defaultdict(list)
        for row in raw["civilization_site"]:
            civ_to_sites[row["civilization_id"]].append(row["historical_site_id"])
            site_to_civs[row["historical_site_id"]].append(row["civilization_id"])

        site_gallery: dict[int, list[int]] = defaultdict(list)
        for row in sorted(raw["site_media"], key=lambda x: x["sort_order"]):
            site_gallery[row["historical_site_id"]].append(row["media_asset_id"])

        book_authors: dict[int, list[dict[str, Any]]] = defaultdict(list)
        for row in raw["book_author"]:
            a = author_by_id.get(row["author_id"])
            if a:
                book_authors[row["book_id"]].append(a)

        book_links: dict[int, list[dict[str, Any]]] = defaultdict(list)
        for row in raw["book_links"]:
            if row["is_active"]:
                book_links[row["book_id"]].append(row)

        art_tags: dict[int, list[dict[str, Any]]] = defaultdict(list)
        for row in raw["article_tag"]:
            t = tag_by_id.get(row["tag_id"])
            if t:
                art_tags[row["article_id"]].append(t)

        # Undirected relationship graph ("type:id" -> list of edges)
        graph: dict[str, list[dict[str, str]]] = defaultdict(list)
        seen_edges: set[tuple[str, str, str]] = set()

        def link(src_key: str, dst_key: str, relation: str) -> None:
            if (src_key, dst_key, relation) not in seen_edges:
                seen_edges.add((src_key, dst_key, relation))
                graph[src_key].append({"target": dst_key, "relation": relation})

        media_reverse_links: dict[int, list[dict[str, Any]]] = defaultdict(list)

        def register_media(mid: int | None, etype: str, eid: int, label_ar: str, label_en: str, role: str) -> None:
            if not mid:
                return
            media_reverse_links[mid].append({
                "entity_type": etype,
                "entity_id": eid,
                "title_ar": label_ar,
                "title_en": label_en,
                "role": role,
            })
            link(f"{etype}:{eid}", f"artifact:{mid}", f"media:{role}")
            link(f"artifact:{mid}", f"{etype}:{eid}", f"depicts:{role}")

        def media_brief(mid: int | None) -> dict[str, Any] | None:
            if not mid or mid not in media_by_id:
                return None
            m = media_by_id[mid]
            return {
                "id": m["id"],
                "asset_path": m["asset_path"],
                "thumb_asset_path": m["thumb_asset_path"],
                "width": m["width"],
                "height": m["height"],
                "creator": m["creator"],
                "institution": m["source_institution"],
                "license": m["license_name"],
                "source_url": m["source_url"],
            }

        documents: list[dict[str, Any]] = []
        draft_exclusions: list[dict[str, Any]] = []

        # 1. Civilizations
        for c in raw["civilizations"]:
            cid = c["id"]
            ar = civ_tr[cid].get("ar", {})
            en = civ_tr[cid].get("en", {})
            key = f"civilization:{cid}"

            timeline_ar_txt = ""
            timeline_en_txt = ""
            timeline_ar = []
            timeline_en = []
            for loc_data, target_list in ((ar, timeline_ar), (en, timeline_en)):
                raw_tl = loc_data.get("timeline_json")
                if raw_tl:
                    try:
                        parsed = json.loads(raw_tl)
                        if isinstance(parsed, list):
                            target_list.extend(parsed)
                    except json.JSONDecodeError:
                        pass
            timeline_ar_txt = " ".join(f"{x.get('period','')} {x.get('event','')}" for x in timeline_ar)
            timeline_en_txt = " ".join(f"{x.get('period','')} {x.get('event','')}" for x in timeline_en)

            body_ar = " ".join(filter(None, [
                ar.get("tagline"), ar.get("summary"),
                strip_html(ar.get("overview_html")),
                strip_html(ar.get("geography_html")),
                strip_html(ar.get("language_script_html")),
                strip_html(ar.get("economy_architecture_html")),
                timeline_ar_txt,
                c.get("region_ar"), c.get("capital_ar"),
            ]))
            body_en = " ".join(filter(None, [
                en.get("tagline"), en.get("summary"),
                strip_html(en.get("overview_html")),
                strip_html(en.get("geography_html")),
                strip_html(en.get("language_script_html")),
                strip_html(en.get("economy_architecture_html")),
                timeline_en_txt,
                c.get("region_en"), c.get("capital_en"),
            ]))

            for sid in civ_to_sites.get(cid, []):
                link(key, f"site:{sid}", "has_site")
                link(f"site:{sid}", key, "belongs_to_civilization")

            register_media(c["hero_media_id"], "civilization", cid, ar.get("name", c["slug"]), en.get("name", c["slug"]), "hero")

            documents.append({
                "doc_id": key,
                "entity_type": "civilization",
                "entity_id": cid,
                "slug": c["slug"],
                "title_ar": ar.get("name", c["slug"]),
                "title_en": en.get("name", c["slug"]),
                "summary_ar": ar.get("summary") or "",
                "summary_en": en.get("summary") or "",
                "text_ar": body_ar,
                "text_en": body_en,
                "musnad_text": "",
                "tags": ["kingdom", "ancient_yemen", c["slug"]],
                "metadata": {
                    "period_start": c.get("period_start_label"),
                    "period_end": c.get("period_end_label"),
                    "period_is_approximate": bool(c.get("period_is_approximate")),
                    "region_ar": c.get("region_ar"),
                    "region_en": c.get("region_en"),
                    "capital_ar": c.get("capital_ar"),
                    "capital_en": c.get("capital_en"),
                    "accent_color": c.get("accent_color"),
                },
                "media": media_brief(c["hero_media_id"]),
                "citations": citations_map.get(key, []),
                "locale_published": {
                    "ar": ar.get("translation_status") == "published",
                    "en": en.get("translation_status") == "published",
                },
            })

        # 2. Historical Sites
        for s in raw["historical_sites"]:
            sid = s["id"]
            ar = site_tr[sid].get("ar", {})
            en = site_tr[sid].get("en", {})
            key = f"site:{sid}"

            body_ar = " ".join(filter(None, [
                ar.get("excerpt"),
                strip_html(ar.get("description_html")),
                strip_html(ar.get("significance_html")),
                strip_html(ar.get("features_html")),
                s.get("governorate_ar"), s.get("period_label_ar"), s.get("site_type"),
            ]))
            body_en = " ".join(filter(None, [
                en.get("excerpt"),
                strip_html(en.get("description_html")),
                strip_html(en.get("significance_html")),
                strip_html(en.get("features_html")),
                s.get("governorate_en"), s.get("period_label_en"), s.get("site_type"),
            ]))

            register_media(s["hero_media_id"], "site", sid, ar.get("name", s["slug"]), en.get("name", s["slug"]), "hero")
            for gmid in site_gallery.get(sid, []):
                register_media(gmid, "site", sid, ar.get("name", s["slug"]), en.get("name", s["slug"]), "gallery")

            documents.append({
                "doc_id": key,
                "entity_type": "site",
                "entity_id": sid,
                "slug": s["slug"],
                "title_ar": ar.get("name", s["slug"]),
                "title_en": en.get("name", s["slug"]),
                "summary_ar": ar.get("excerpt") or "",
                "summary_en": en.get("excerpt") or "",
                "text_ar": body_ar,
                "text_en": body_en,
                "musnad_text": "",
                "tags": [s["site_type"], s["slug"]],
                "metadata": {
                    "site_type": s["site_type"],
                    "governorate_ar": s["governorate_ar"],
                    "governorate_en": s["governorate_en"],
                    "latitude": s["latitude"],
                    "longitude": s["longitude"],
                    "coord_is_approximate": bool(s["coord_is_approximate"]),
                    "coord_source_note": s["coord_source_note"],
                    "period_label_ar": s["period_label_ar"],
                    "period_label_en": s["period_label_en"],
                    "civilization_ids": site_to_civs.get(sid, []),
                },
                "media": media_brief(s["hero_media_id"]),
                "citations": citations_map.get(key, []),
                "locale_published": {
                    "ar": ar.get("translation_status") == "published",
                    "en": en.get("translation_status") == "published",
                },
            })

        # 3. Historical Figures
        for f in raw["historical_figures"]:
            fid = f["id"]
            key = f"figure:{fid}"
            if f["civilization_id"]:
                link(key, f"civilization:{f['civilization_id']}", "ruled_in")
                link(f"civilization:{f['civilization_id']}", key, "has_figure")
            register_media(f["media_id"], "figure", fid, f["name_ar"], f["name_en"], "portrait_or_artifact")

            documents.append({
                "doc_id": key,
                "entity_type": "figure",
                "entity_id": fid,
                "slug": f["slug"],
                "title_ar": f["name_ar"],
                "title_en": f["name_en"],
                "summary_ar": f.get("epithet_ar") or f.get("bio_ar") or "",
                "summary_en": f.get("epithet_en") or f.get("bio_en") or "",
                "text_ar": " ".join(filter(None, [f.get("epithet_ar"), f.get("era_label_ar"), f.get("bio_ar")])),
                "text_en": " ".join(filter(None, [f.get("epithet_en"), f.get("era_label_en"), f.get("bio_en")])),
                "musnad_text": "",
                "tags": ["figure", f["slug"]],
                "metadata": {
                    "civilization_id": f["civilization_id"],
                    "epithet_ar": f["epithet_ar"],
                    "epithet_en": f["epithet_en"],
                    "era_label_ar": f["era_label_ar"],
                    "era_label_en": f["era_label_en"],
                    "is_date_disputed": bool(f["is_date_disputed"]),
                },
                "media": media_brief(f["media_id"]),
                "citations": citations_map.get(key, []),
                "locale_published": {"ar": True, "en": True},
            })

        # 4. Inscriptions
        for ins in raw["inscriptions"]:
            iid = ins["id"]
            key = f"inscription:{iid}"
            if ins["civilization_id"]:
                link(key, f"civilization:{ins['civilization_id']}", "belongs_to_civilization")
                link(f"civilization:{ins['civilization_id']}", key, "has_inscription")
            if ins["historical_site_id"]:
                link(key, f"site:{ins['historical_site_id']}", "found_or_linked_to_site")
                link(f"site:{ins['historical_site_id']}", key, "has_inscription")
            register_media(ins["media_id"], "inscription", iid, ins["title_ar"], ins["title_en"], "plate")

            documents.append({
                "doc_id": key,
                "entity_type": "inscription",
                "entity_id": iid,
                "slug": ins["code"],
                "title_ar": ins["title_ar"],
                "title_en": ins["title_en"],
                "summary_ar": ins.get("translation_ar") or "",
                "summary_en": ins.get("translation_en") or "",
                "text_ar": " ".join(filter(None, [
                    ins["code"], ins.get("material_ar"), ins.get("date_label_ar"),
                    ins.get("current_location_ar"), ins.get("transliteration"),
                    ins.get("translation_ar"), ins.get("scholarly_note_ar"),
                    ins.get("reading_limits_ar"),
                ])),
                "text_en": " ".join(filter(None, [
                    ins["code"], ins.get("material_en"), ins.get("date_label_en"),
                    ins.get("current_location_en"), ins.get("transliteration"),
                    ins.get("translation_en"), ins.get("scholarly_note_en"),
                    ins.get("reading_limits_en"),
                ])),
                "musnad_text": ins.get("musnad_text") or "",
                "tags": ["inscription", "musnad", ins["code"]],
                "metadata": {
                    "code": ins["code"],
                    "script_type": ins["script_type"],
                    "writing_direction": ins["writing_direction"],
                    "material_ar": ins["material_ar"],
                    "material_en": ins["material_en"],
                    "date_label_ar": ins["date_label_ar"],
                    "date_label_en": ins["date_label_en"],
                    "current_location_ar": ins["current_location_ar"],
                    "current_location_en": ins["current_location_en"],
                    "transliteration": ins["transliteration"],
                    "reading_limits_ar": ins["reading_limits_ar"],
                    "reading_limits_en": ins["reading_limits_en"],
                    "external_corpus_url": ins["external_corpus_url"],
                    "civilization_id": ins["civilization_id"],
                    "historical_site_id": ins["historical_site_id"],
                },
                "media": media_brief(ins["media_id"]),
                "citations": citations_map.get(key, []),
                "locale_published": {"ar": True, "en": True},
            })

        # 5. Books
        for b in raw["books"]:
            bid = b["id"]
            key = f"book:{bid}"
            cat = cat_by_id.get(b["category_id"], {})
            pub = pub_by_id.get(b["publisher_id"], {})
            auths = book_authors.get(bid, [])
            links = book_links.get(bid, [])

            if b["civilization_id"]:
                link(key, f"civilization:{b['civilization_id']}", "covers_civilization")
                link(f"civilization:{b['civilization_id']}", key, "has_book")
            register_media(b["cover_media_id"], "book", bid, b["title_ar"], b.get("original_title") or b["title_ar"], "cover_reference")

            auth_ar = "، ".join(a["name_ar"] for a in auths)
            auth_en = ", ".join(a["name_en"] for a in auths)
            documents.append({
                "doc_id": key,
                "entity_type": "book",
                "entity_id": bid,
                "slug": b["slug"],
                "title_ar": b["title_ar"],
                "title_en": b.get("original_title") or b["title_ar"],
                "summary_ar": b.get("summary_ar") or "",
                "summary_en": b.get("summary_en") or "",
                "text_ar": " ".join(filter(None, [
                    b.get("original_title"), auth_ar, pub.get("name_ar"),
                    cat.get("name_ar"), b.get("publication_year"),
                    b.get("summary_ar"), b.get("rights_note_ar"), b.get("isbn"),
                ])),
                "text_en": " ".join(filter(None, [
                    b.get("original_title"), auth_en, pub.get("name_en"),
                    cat.get("name_en"), b.get("publication_year"),
                    b.get("summary_en"), b.get("rights_note_en"), b.get("isbn"),
                ])),
                "musnad_text": "",
                "tags": ["book", b["language"], b["availability_type"]],
                "metadata": {
                    "original_title": b.get("original_title"),
                    "authors_ar": auth_ar,
                    "authors_en": auth_en,
                    "publisher_ar": pub.get("name_ar"),
                    "publisher_en": pub.get("name_en"),
                    "publication_year": b.get("publication_year"),
                    "language": b["language"],
                    "isbn": b.get("isbn"),
                    "pages": b.get("pages"),
                    "availability_type": b["availability_type"],
                    "civilization_id": b["civilization_id"],
                    "category_ar": cat.get("name_ar"),
                    "category_en": cat.get("name_en"),
                    "external_links": [
                        {
                            "entity": lk["entity_name"],
                            "label_ar": lk["label_ar"],
                            "label_en": lk["label_en"],
                            "url": lk["url"],
                            "needs_verification": bool(lk["needs_verification"]),
                        }
                        for lk in links
                    ],
                },
                "media": media_brief(b["cover_media_id"]),
                "citations": citations_map.get(key, []),
                "locale_published": {"ar": True, "en": True},
            })

        # 6. Articles (strictly respect published translation_status!)
        for a in raw["articles"]:
            aid = a["id"]
            key = f"article:{aid}"
            ar = art_tr[aid].get("ar", {})
            en = art_tr[aid].get("en", {})
            ar_pub = ar.get("translation_status") == "published"
            en_pub = en.get("translation_status") == "published"

            if not en_pub and en:
                draft_exclusions.append({
                    "doc_id": key,
                    "locale": "en",
                    "status": en.get("translation_status"),
                    "title": en.get("title"),
                    "reason": "Draft translation excluded from published English retrieval index.",
                })

            cat = cat_by_id.get(a["category_id"], {})
            auth = public_author_by_id.get(a["author_user_id"], {})
            tags = art_tags.get(aid, [])

            if a["civilization_id"]:
                link(key, f"civilization:{a['civilization_id']}", "discusses_civilization")
                link(f"civilization:{a['civilization_id']}", key, "has_article")
            if a["historical_site_id"]:
                link(key, f"site:{a['historical_site_id']}", "discusses_site")
                link(f"site:{a['historical_site_id']}", key, "has_article")
            register_media(
                a["hero_media_id"], "article", aid,
                ar.get("title", a["slug"]),
                en.get("title", a["slug"]) if en_pub else ar.get("title", a["slug"]),
                "hero",
            )

            documents.append({
                "doc_id": key,
                "entity_type": "article",
                "entity_id": aid,
                "slug": a["slug"],
                "title_ar": ar.get("title", a["slug"]) if ar_pub else a["slug"],
                "title_en": en.get("title", ar.get("title", a["slug"])) if en_pub else ar.get("title", a["slug"]),
                "summary_ar": ar.get("excerpt") or "" if ar_pub else "",
                "summary_en": en.get("excerpt") or "" if en_pub else "",
                "text_ar": " ".join(filter(None, [
                    ar.get("excerpt"), strip_html(ar.get("body_html")),
                    cat.get("name_ar"), " ".join(t["name_ar"] for t in tags),
                ])) if ar_pub else "",
                "text_en": " ".join(filter(None, [
                    en.get("excerpt"), strip_html(en.get("body_html")),
                    cat.get("name_en"), " ".join(t["name_en"] for t in tags),
                ])) if en_pub else "",
                "musnad_text": "",
                "tags": [t["slug"] for t in tags],
                "metadata": {
                    "category_ar": cat.get("name_ar"),
                    "category_en": cat.get("name_en"),
                    "author_ar": auth.get("display_name_ar"),
                    "author_en": auth.get("display_name_en"),
                    "reading_minutes": a["reading_minutes"],
                    "published_at": a["published_at"],
                    "civilization_id": a["civilization_id"],
                    "historical_site_id": a["historical_site_id"],
                    "tags_ar": [t["name_ar"] for t in tags],
                    "tags_en": [t["name_en"] for t in tags],
                },
                "media": media_brief(a["hero_media_id"]),
                "citations": citations_map.get(key, []),
                "locale_published": {"ar": ar_pub, "en": en_pub},
            })

        # 7. Documentary Artifacts (all 26 media_assets)
        image_catalog: list[dict[str, Any]] = []
        for m in raw["media_assets"]:
            if not m["is_documentary"] or m["is_ai_generated"]:
                continue
            mid = m["id"]
            key = f"artifact:{mid}"
            abs_img = self.app_root / m["asset_path"]
            exists = abs_img.exists()
            file_hash = sha256_file(abs_img) if exists else None
            file_bytes = abs_img.stat().st_size if exists else 0
            linked_entities = media_reverse_links.get(mid, [])

            documents.append({
                "doc_id": key,
                "entity_type": "artifact",
                "entity_id": mid,
                "slug": Path(m["asset_path"]).stem,
                "title_ar": m["title_ar"],
                "title_en": m["title_en"],
                "summary_ar": m.get("caption_ar") or "",
                "summary_en": m.get("caption_en") or "",
                "text_ar": " ".join(filter(None, [
                    m.get("caption_ar"), m.get("alt_ar"), m.get("location_note"),
                    m.get("creator"), m.get("source_institution"), m.get("license_name"),
                ])),
                "text_en": " ".join(filter(None, [
                    m.get("caption_en"), m.get("alt_en"), m.get("location_note"),
                    m.get("creator"), m.get("source_institution"), m.get("license_name"),
                ])),
                "musnad_text": "",
                "tags": ["artifact", "documentary", m.get("source_institution") or ""],
                "metadata": {
                    "uuid": m["uuid"],
                    "creator": m.get("creator"),
                    "source_institution": m.get("source_institution"),
                    "license_name": m.get("license_name"),
                    "license_url": m.get("license_url"),
                    "source_url": m.get("source_url"),
                    "accessed_at": m.get("accessed_at"),
                    "location_note": m.get("location_note"),
                    "width": m.get("width"),
                    "height": m.get("height"),
                    "is_directly_linked": bool(m.get("is_directly_linked")),
                    "linked_entities": linked_entities,
                },
                "media": media_brief(mid),
                "citations": [],
                "locale_published": {"ar": True, "en": True},
            })

            image_catalog.append({
                "media_id": mid,
                "doc_id": key,
                "filename": Path(m["asset_path"]).name,
                "asset_path": m["asset_path"],
                "thumb_asset_path": m["thumb_asset_path"],
                "exists": exists,
                "bytes": file_bytes,
                "sha256": file_hash,
                "width": m.get("width"),
                "height": m.get("height"),
                "title_ar": m["title_ar"],
                "title_en": m["title_en"],
                "caption_ar": m.get("caption_ar"),
                "caption_en": m.get("caption_en"),
                "creator": m.get("creator"),
                "source_institution": m.get("source_institution"),
                "license_name": m.get("license_name"),
                "source_url": m.get("source_url"),
                "location_note": m.get("location_note"),
                "is_directly_linked": bool(m.get("is_directly_linked")),
                "linked_entities": linked_entities,
            })

        # Compute exact corpus statistics for Phase 1 academic report
        by_type = Counter(d["entity_type"] for d in documents)
        ar_chars = sum(len(d["text_ar"]) for d in documents)
        en_chars = sum(len(d["text_en"]) for d in documents)
        ar_words = sum(len(d["text_ar"].split()) for d in documents)
        en_words = sum(len(d["text_en"].split()) for d in documents)
        with_citations = Counter(d["entity_type"] for d in documents if d["citations"])
        with_media = sum(1 for d in documents if d["media"] is not None)
        musnad_docs = [d["doc_id"] for d in documents if d["musnad_text"].strip()]
        missing_images = [img["asset_path"] for img in image_catalog if not img["exists"]]
        total_edges = sum(len(v) for v in graph.values())

        report = {
            "generated_at": datetime.now(timezone.utc).isoformat(),
            "source_sqlite": str(self.db_path.relative_to(self.app_root)).replace("\\", "/"),
            "laravel_source_modified": False,
            "total_documents": len(documents),
            "documents_by_type": dict(sorted(by_type.items())),
            "text_stats": {
                "ar_total_chars": ar_chars,
                "ar_total_words": ar_words,
                "en_total_chars": en_chars,
                "en_total_words": en_words,
            },
            "citations_coverage": {
                "total_source_records": len(raw["sources"]),
                "total_polymorphic_citations": len(raw["source_citations"]),
                "docs_with_direct_citations_by_type": dict(sorted(with_citations.items())),
                "note": "Books carry publisher/ISBN/external_links; Inscriptions carry external_corpus_url & linked civ/site citations; Media assets carry creator/institution/license provenance.",
            },
            "media_inventory": {
                "total_documentary_images": len(image_catalog),
                "ai_generated_images": 0,
                "missing_images": missing_images,
                "total_image_bytes": sum(i["bytes"] for i in image_catalog),
                "total_image_mb": round(sum(i["bytes"] for i in image_catalog) / (1024 * 1024), 3),
                "standalone_unlinked_plates": [
                    {"media_id": i["media_id"], "filename": i["filename"], "title_en": i["title_en"]}
                    for i in image_catalog if not i["is_directly_linked"]
                ],
                "institutions": dict(Counter(i["source_institution"] for i in image_catalog)),
            },
            "musnad_epigraphy": {
                "alphabet_letters": sum(1 for a in raw["musnad_alphabet"] if not a["is_word_divider"]),
                "word_dividers": sum(1 for a in raw["musnad_alphabet"] if a["is_word_divider"]),
                "docs_with_musnad_text": musnad_docs,
                "epigraphy_databases": len(raw["epigraphy_databases"]),
            },
            "relationship_graph": {
                "nodes_with_edges": len(graph),
                "directed_edges": total_edges,
            },
            "documents_with_media": with_media,
            "draft_exclusions": draft_exclusions,
            "informative_pages_available": [
                {"slug": p["slug"], "title_ar": p["title_ar"], "title_en": p["title_en"]}
                for p in raw["pages"]
            ],
        }

        return documents, dict(graph), image_catalog, report

    def export_phase1(self) -> dict[str, Any]:
        self.data_dir.mkdir(parents=True, exist_ok=True)
        documents, graph, image_catalog, report = self.build_corpus()

        (self.data_dir / "corpus_documents.json").write_text(
            json.dumps(documents, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        (self.data_dir / "relationship_graph.json").write_text(
            json.dumps(graph, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        (self.data_dir / "image_catalog.json").write_text(
            json.dumps(image_catalog, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        (self.data_dir / "phase1_corpus_report.json").write_text(
            json.dumps(report, ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        return report
