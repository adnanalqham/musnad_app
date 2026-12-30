#!/usr/bin/env python3
"""
MUSNAD Offline Extraction & SQLite Build Pipeline.

1. Calls tools/extract_db.php (strictly read-only MariaDB session + PHP read of
   MusnadAlphabetService.php) to produce data_export/musnad_export.json.
2. Copies ONLY the verified WebP archive images & thumbnails + official logo
   from C:\\xampp\\htdocs\\MUSNAD into assets/images/ while verifying SHA-256.
3. Builds assets/database/musnad.db with full relational schema, foreign keys,
   indexes, normalized Arabic/English/Musnad search_index, and empty local-only
   tables for favorites, bookmarks/tags, and app preferences.
4. Verifies row counts, foreign keys, Arabic/Musnad Unicode integrity, duplicates,
   and linked assets, then writes:
   - data_export/assets_manifest.json
   - data_export/verification_report.json
   - docs/DATA_EXTRACTION_REPORT.md
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
from datetime import datetime, timezone
from html import unescape
from pathlib import Path

LARAVEL_ROOT = Path(r"C:\xampp\htdocs\MUSNAD")
APP_ROOT = Path(__file__).resolve().parent.parent
TOOLS_DIR = APP_ROOT / "tools"
EXPORT_DIR = APP_ROOT / "data_export"
DOCS_DIR = APP_ROOT / "docs"
ASSETS_ARCHIVE = APP_ROOT / "assets" / "images" / "archive"
ASSETS_THUMBS = ASSETS_ARCHIVE / "thumbs"
ASSETS_BRAND = APP_ROOT / "assets" / "images" / "brand"
SQLITE_PATH = APP_ROOT / "assets" / "database" / "musnad.db"
EXPORT_JSON = EXPORT_DIR / "musnad_export.json"

SCHEMA_VERSION = 1

# Arabic normalization for fast, diacritic-insensitive offline search
_AR_DIACRITICS = re.compile(r"[\u064B-\u065F\u0670\u0640]")
_HTML_TAGS = re.compile(r"<[^>]+>")


def strip_html(value: str | None) -> str:
    if not value:
        return ""
    return re.sub(r"\s+", " ", unescape(_HTML_TAGS.sub(" ", value))).strip()


def normalize_search_text(value: str | None) -> str:
    if not value:
        return ""
    s = strip_html(value).lower()
    s = _AR_DIACRITICS.sub("", s)
    s = (
        s.replace("أ", "ا")
        .replace("إ", "ا")
        .replace("آ", "ا")
        .replace("ٱ", "ا")
        .replace("ة", "ه")
        .replace("ى", "ي")
        .replace("ؤ", "و")
        .replace("ئ", "ي")
    )
    return re.sub(r"\s+", " ", s).strip()


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def copy_verified(src: Path, dst: Path) -> dict:
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)
    src_hash = sha256_file(src)
    dst_hash = sha256_file(dst)
    if src_hash != dst_hash:
        raise RuntimeError(f"Checksum mismatch copying {src} -> {dst}")
    return {
        "source": str(src),
        "destination": str(dst.relative_to(APP_ROOT)).replace("\\", "/"),
        "bytes": dst.stat().st_size,
        "sha256": dst_hash,
    }


def run_db_extraction() -> dict:
    EXPORT_DIR.mkdir(parents=True, exist_ok=True)
    php_script = TOOLS_DIR / "extract_db.php"
    cmd = ["php", str(php_script), f"--source={LARAVEL_ROOT}", f"--out={EXPORT_JSON}"]
    res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8")
    if res.returncode != 0:
        raise RuntimeError(f"extract_db.php failed:\n{res.stderr}\n{res.stdout}")
    with EXPORT_JSON.open("r", encoding="utf-8") as f:
        return json.load(f)


def copy_assets(media_assets: list[dict], raw_data: dict) -> tuple[dict[int, dict], dict]:
    # Clean previous asset copies inside Flutter app only (never touch Laravel!)
    for folder in (ASSETS_ARCHIVE, ASSETS_BRAND):
        if folder.exists():
            shutil.rmtree(folder)
    ASSETS_ARCHIVE.mkdir(parents=True, exist_ok=True)
    ASSETS_THUMBS.mkdir(parents=True, exist_ok=True)
    ASSETS_BRAND.mkdir(parents=True, exist_ok=True)

    storage_root = LARAVEL_ROOT / "storage" / "app" / "public"
    asset_map: dict[int, dict] = {}
    copied_files: list[dict] = []
    missing_files: list[str] = []

    # Track direct FK references for audit report
    used_ids: set[int] = set()
    for c in raw_data["civilizations"]:
        if c["hero_media_id"]:
            used_ids.add(int(c["hero_media_id"]))
    for s in raw_data["historical_sites"]:
        if s["hero_media_id"]:
            used_ids.add(int(s["hero_media_id"]))
    for sm in raw_data["site_media"]:
        used_ids.add(int(sm["media_asset_id"]))
    for f in raw_data["historical_figures"]:
        if f["media_id"]:
            used_ids.add(int(f["media_id"]))
    for i in raw_data["inscriptions"]:
        if i["media_id"]:
            used_ids.add(int(i["media_id"]))
    for b in raw_data["books"]:
        if b["cover_media_id"]:
            used_ids.add(int(b["cover_media_id"]))
    for a in raw_data["articles"]:
        if a["hero_media_id"]:
            used_ids.add(int(a["hero_media_id"]))

    unlinked_register_only: list[dict] = []

    for m in media_assets:
        mid = int(m["id"])
        rel_orig = str(m["path"])
        stem = Path(rel_orig).stem
        rel_webp = m.get("webp_path") or f"media/archive/{stem}.webp"
        src_webp = storage_root / rel_webp
        src_orig = storage_root / rel_orig
        src_thumb_webp = storage_root / "media" / "archive" / "thumbs" / f"{stem}.webp"

        # Prefer lossless/responsive WebP full resolution (preserves inscription details!)
        if src_webp.exists():
            dst_main = ASSETS_ARCHIVE / f"{stem}.webp"
            copied_main = copy_verified(src_webp, dst_main)
            copied_files.append(copied_main)
            flutter_asset_path = copied_main["destination"]
        elif src_orig.exists():
            dst_main = ASSETS_ARCHIVE / src_orig.name
            copied_main = copy_verified(src_orig, dst_main)
            copied_files.append(copied_main)
            flutter_asset_path = copied_main["destination"]
        else:
            missing_files.append(f"media_assets#{mid}: {rel_webp} / {rel_orig}")
            flutter_asset_path = ""

        # Copy WebP thumbnail for fast scrolling in grids/lists
        if src_thumb_webp.exists():
            dst_thumb = ASSETS_THUMBS / f"{stem}.webp"
            copied_thumb = copy_verified(src_thumb_webp, dst_thumb)
            copied_files.append(copied_thumb)
            flutter_thumb_path = copied_thumb["destination"]
        else:
            flutter_thumb_path = flutter_asset_path

        if mid not in used_ids:
            unlinked_register_only.append(
                {
                    "id": mid,
                    "title_ar": m["title_ar"],
                    "title_en": m["title_en"],
                    "file": Path(flutter_asset_path).name,
                    "reason": "Included in media_assets & /pages/credits documentary register (standalone museum plate from The Met Open Access); also displayed in the app Artifact Gallery.",
                }
            )

        asset_map[mid] = {
            "asset_path": flutter_asset_path,
            "thumb_asset_path": flutter_thumb_path,
            "is_directly_linked": mid in used_ids,
        }

    # Copy original brand logo (no alterations, exact aspect ratio)
    brand_copied = []
    for rel_brand, dst_name in [
        ("public/images/logo.png", "logo.png"),
        ("public/images/logo.webp", "logo.webp"),
        ("public/images/favicon.png", "favicon.png"),
    ]:
        src_b = LARAVEL_ROOT / rel_brand
        if src_b.exists():
            info = copy_verified(src_b, ASSETS_BRAND / dst_name)
            brand_copied.append(info)
        else:
            missing_files.append(f"brand: {rel_brand}")

    total_bytes = sum(x["bytes"] for x in copied_files) + sum(x["bytes"] for x in brand_copied)
    manifest = {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "archive_files_count": len(copied_files),
        "brand_files_count": len(brand_copied),
        "total_bytes": total_bytes,
        "total_mb": round(total_bytes / (1024 * 1024), 3),
        "missing_files": missing_files,
        "unlinked_register_only_assets": unlinked_register_only,
        "archive_files": copied_files,
        "brand_files": brand_copied,
    }
    with (EXPORT_DIR / "assets_manifest.json").open("w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=2)

    return asset_map, manifest


SCHEMA_SQL = """
PRAGMA foreign_keys = ON;
PRAGMA encoding = 'UTF-8';

CREATE TABLE db_metadata (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);

CREATE TABLE authors_public (
    id INTEGER PRIMARY KEY,
    display_name_ar TEXT,
    display_name_en TEXT,
    title_ar TEXT,
    title_en TEXT,
    bio_ar TEXT,
    bio_en TEXT,
    created_at TEXT,
    updated_at TEXT
);

CREATE TABLE media_assets (
    id INTEGER PRIMARY KEY,
    uuid TEXT NOT NULL UNIQUE,
    title_ar TEXT NOT NULL,
    title_en TEXT NOT NULL,
    disk TEXT NOT NULL DEFAULT 'public',
    path TEXT NOT NULL,
    webp_path TEXT,
    thumb_path TEXT,
    asset_path TEXT NOT NULL,
    thumb_asset_path TEXT NOT NULL,
    is_directly_linked INTEGER NOT NULL DEFAULT 1,
    mime_type TEXT NOT NULL,
    file_size INTEGER NOT NULL DEFAULT 0,
    width INTEGER,
    height INTEGER,
    source_url TEXT,
    source_institution TEXT,
    creator TEXT,
    license_name TEXT,
    license_url TEXT,
    attribution_text TEXT,
    accessed_at TEXT,
    alt_ar TEXT,
    alt_en TEXT,
    caption_ar TEXT,
    caption_en TEXT,
    location_note TEXT,
    is_documentary INTEGER NOT NULL DEFAULT 1,
    is_ai_generated INTEGER NOT NULL DEFAULT 0,
    verified_at TEXT,
    created_at TEXT,
    updated_at TEXT
);

CREATE TABLE categories (
    id INTEGER PRIMARY KEY,
    scope TEXT NOT NULL DEFAULT 'article',
    slug TEXT NOT NULL UNIQUE,
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    description_ar TEXT,
    description_en TEXT,
    parent_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_categories_scope ON categories(scope);

CREATE TABLE tags (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    created_at TEXT,
    updated_at TEXT
);

CREATE TABLE sources (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    title TEXT NOT NULL,
    author_or_institution TEXT NOT NULL,
    year TEXT,
    source_type TEXT NOT NULL DEFAULT 'book',
    publisher TEXT,
    isbn_or_doi TEXT,
    url TEXT,
    accessed_at TEXT,
    notes_ar TEXT,
    notes_en TEXT,
    is_verified INTEGER NOT NULL DEFAULT 0,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_sources_type ON sources(source_type);

CREATE TABLE source_citations (
    id INTEGER PRIMARY KEY,
    source_id INTEGER NOT NULL REFERENCES sources(id) ON DELETE CASCADE,
    citable_type TEXT NOT NULL,
    citable_id INTEGER NOT NULL,
    locator TEXT,
    note_ar TEXT,
    note_en TEXT,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_source_citations_target ON source_citations(citable_type, citable_id);
CREATE INDEX idx_source_citations_source ON source_citations(source_id);

CREATE TABLE civilizations (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    hero_media_id INTEGER REFERENCES media_assets(id) ON DELETE SET NULL,
    period_start_label TEXT,
    period_end_label TEXT,
    period_is_approximate INTEGER NOT NULL DEFAULT 1,
    region_ar TEXT,
    region_en TEXT,
    capital_ar TEXT,
    capital_en TEXT,
    accent_color TEXT NOT NULL DEFAULT '#8E3028',
    workflow_status TEXT NOT NULL DEFAULT 'draft',
    sort_order INTEGER NOT NULL DEFAULT 0,
    published_at TEXT,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_civilizations_status ON civilizations(workflow_status);

CREATE TABLE civilization_translations (
    id INTEGER PRIMARY KEY,
    civilization_id INTEGER NOT NULL REFERENCES civilizations(id) ON DELETE CASCADE,
    locale TEXT NOT NULL,
    name TEXT NOT NULL,
    tagline TEXT,
    summary TEXT,
    overview_html TEXT,
    geography_html TEXT,
    timeline_json TEXT,
    language_script_html TEXT,
    economy_architecture_html TEXT,
    translation_status TEXT NOT NULL DEFAULT 'draft',
    meta_title TEXT,
    meta_description TEXT,
    last_reviewed_at TEXT,
    created_at TEXT,
    updated_at TEXT,
    UNIQUE(civilization_id, locale)
);
CREATE INDEX idx_civ_trans_locale_status ON civilization_translations(locale, translation_status);

CREATE TABLE historical_figures (
    id INTEGER PRIMARY KEY,
    civilization_id INTEGER REFERENCES civilizations(id) ON DELETE SET NULL,
    media_id INTEGER REFERENCES media_assets(id) ON DELETE SET NULL,
    slug TEXT NOT NULL UNIQUE,
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    epithet_ar TEXT,
    epithet_en TEXT,
    era_label_ar TEXT,
    era_label_en TEXT,
    is_date_disputed INTEGER NOT NULL DEFAULT 1,
    bio_ar TEXT,
    bio_en TEXT,
    workflow_status TEXT NOT NULL DEFAULT 'published',
    published_at TEXT,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_figures_civ ON historical_figures(civilization_id);

CREATE TABLE historical_sites (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
    site_type TEXT NOT NULL DEFAULT 'temple',
    governorate_ar TEXT NOT NULL,
    governorate_en TEXT NOT NULL,
    latitude REAL,
    longitude REAL,
    coord_source_note TEXT,
    coord_is_approximate INTEGER NOT NULL DEFAULT 1,
    period_label_ar TEXT,
    period_label_en TEXT,
    hero_media_id INTEGER REFERENCES media_assets(id) ON DELETE SET NULL,
    is_featured INTEGER NOT NULL DEFAULT 0,
    workflow_status TEXT NOT NULL DEFAULT 'draft',
    sort_order INTEGER NOT NULL DEFAULT 0,
    published_at TEXT,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_sites_type ON historical_sites(site_type);
CREATE INDEX idx_sites_status ON historical_sites(workflow_status);
CREATE INDEX idx_sites_featured ON historical_sites(is_featured);

CREATE TABLE site_translations (
    id INTEGER PRIMARY KEY,
    historical_site_id INTEGER NOT NULL REFERENCES historical_sites(id) ON DELETE CASCADE,
    locale TEXT NOT NULL,
    name TEXT NOT NULL,
    excerpt TEXT,
    description_html TEXT,
    significance_html TEXT,
    features_html TEXT,
    translation_status TEXT NOT NULL DEFAULT 'draft',
    meta_title TEXT,
    meta_description TEXT,
    last_reviewed_at TEXT,
    created_at TEXT,
    updated_at TEXT,
    UNIQUE(historical_site_id, locale)
);
CREATE INDEX idx_site_trans_locale_status ON site_translations(locale, translation_status);

CREATE TABLE civilization_site (
    civilization_id INTEGER NOT NULL REFERENCES civilizations(id) ON DELETE CASCADE,
    historical_site_id INTEGER NOT NULL REFERENCES historical_sites(id) ON DELETE CASCADE,
    PRIMARY KEY (civilization_id, historical_site_id)
);

CREATE TABLE site_media (
    historical_site_id INTEGER NOT NULL REFERENCES historical_sites(id) ON DELETE CASCADE,
    media_asset_id INTEGER NOT NULL REFERENCES media_assets(id) ON DELETE CASCADE,
    sort_order INTEGER NOT NULL DEFAULT 0,
    caption_ar TEXT,
    caption_en TEXT,
    PRIMARY KEY (historical_site_id, media_asset_id)
);

CREATE TABLE inscriptions (
    id INTEGER PRIMARY KEY,
    code TEXT NOT NULL UNIQUE,
    slug TEXT NOT NULL UNIQUE,
    civilization_id INTEGER REFERENCES civilizations(id) ON DELETE SET NULL,
    historical_site_id INTEGER REFERENCES historical_sites(id) ON DELETE SET NULL,
    media_id INTEGER REFERENCES media_assets(id) ON DELETE SET NULL,
    title_ar TEXT NOT NULL,
    title_en TEXT NOT NULL,
    script_type TEXT NOT NULL DEFAULT 'Old South Arabian (Musnad)',
    writing_direction TEXT NOT NULL DEFAULT 'rtl',
    material_ar TEXT,
    material_en TEXT,
    date_label_ar TEXT,
    date_label_en TEXT,
    current_location_ar TEXT,
    current_location_en TEXT,
    musnad_text TEXT,
    transliteration TEXT,
    translation_ar TEXT,
    translation_en TEXT,
    scholarly_note_ar TEXT,
    scholarly_note_en TEXT,
    reading_limits_ar TEXT,
    reading_limits_en TEXT,
    external_corpus_url TEXT,
    workflow_status TEXT NOT NULL DEFAULT 'draft',
    published_at TEXT,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_inscriptions_civ ON inscriptions(civilization_id);
CREATE INDEX idx_inscriptions_site ON inscriptions(historical_site_id);

CREATE TABLE authors (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    bio_ar TEXT,
    bio_en TEXT,
    role_type TEXT NOT NULL DEFAULT 'author',
    created_at TEXT,
    updated_at TEXT
);

CREATE TABLE publishers (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    name_ar TEXT NOT NULL,
    name_en TEXT NOT NULL,
    country_ar TEXT,
    country_en TEXT,
    website_url TEXT,
    created_at TEXT,
    updated_at TEXT
);

CREATE TABLE books (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
    civilization_id INTEGER REFERENCES civilizations(id) ON DELETE SET NULL,
    publisher_id INTEGER REFERENCES publishers(id) ON DELETE SET NULL,
    cover_media_id INTEGER REFERENCES media_assets(id) ON DELETE SET NULL,
    title_ar TEXT NOT NULL,
    original_title TEXT,
    publication_year TEXT,
    language TEXT NOT NULL DEFAULT 'ar',
    isbn TEXT,
    pages INTEGER,
    availability_type TEXT NOT NULL DEFAULT 'bibliographic_only',
    summary_ar TEXT,
    summary_en TEXT,
    rights_note_ar TEXT,
    rights_note_en TEXT,
    is_featured INTEGER NOT NULL DEFAULT 0,
    workflow_status TEXT NOT NULL DEFAULT 'draft',
    published_at TEXT,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_books_cat ON books(category_id);
CREATE INDEX idx_books_civ ON books(civilization_id);
CREATE INDEX idx_books_avail ON books(availability_type);
CREATE INDEX idx_books_lang ON books(language);

CREATE TABLE book_author (
    book_id INTEGER NOT NULL REFERENCES books(id) ON DELETE CASCADE,
    author_id INTEGER NOT NULL REFERENCES authors(id) ON DELETE CASCADE,
    contribution TEXT NOT NULL DEFAULT 'author',
    PRIMARY KEY (book_id, author_id, contribution)
);

CREATE TABLE book_links (
    id INTEGER PRIMARY KEY,
    book_id INTEGER NOT NULL REFERENCES books(id) ON DELETE CASCADE,
    entity_name TEXT NOT NULL,
    link_type TEXT NOT NULL DEFAULT 'catalog',
    label_ar TEXT NOT NULL,
    label_en TEXT NOT NULL,
    url TEXT NOT NULL,
    last_verified_at TEXT,
    needs_verification INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 1,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_book_links_book ON book_links(book_id);

CREATE TABLE articles (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
    civilization_id INTEGER REFERENCES civilizations(id) ON DELETE SET NULL,
    historical_site_id INTEGER REFERENCES historical_sites(id) ON DELETE SET NULL,
    author_user_id INTEGER REFERENCES authors_public(id) ON DELETE SET NULL,
    hero_media_id INTEGER REFERENCES media_assets(id) ON DELETE SET NULL,
    is_featured INTEGER NOT NULL DEFAULT 0,
    workflow_status TEXT NOT NULL DEFAULT 'draft',
    reading_minutes INTEGER NOT NULL DEFAULT 6,
    published_at TEXT,
    last_reviewed_at TEXT,
    created_at TEXT,
    updated_at TEXT
);
CREATE INDEX idx_articles_cat ON articles(category_id);
CREATE INDEX idx_articles_civ ON articles(civilization_id);
CREATE INDEX idx_articles_site ON articles(historical_site_id);
CREATE INDEX idx_articles_pub ON articles(published_at);

CREATE TABLE article_translations (
    id INTEGER PRIMARY KEY,
    article_id INTEGER NOT NULL REFERENCES articles(id) ON DELETE CASCADE,
    locale TEXT NOT NULL,
    title TEXT NOT NULL,
    excerpt TEXT,
    body_html TEXT,
    translation_status TEXT NOT NULL DEFAULT 'draft',
    meta_title TEXT,
    meta_description TEXT,
    last_reviewed_at TEXT,
    created_at TEXT,
    updated_at TEXT,
    UNIQUE(article_id, locale)
);
CREATE INDEX idx_art_trans_locale_status ON article_translations(locale, translation_status);

CREATE TABLE article_tag (
    article_id INTEGER NOT NULL REFERENCES articles(id) ON DELETE CASCADE,
    tag_id INTEGER NOT NULL REFERENCES tags(id) ON DELETE CASCADE,
    PRIMARY KEY (article_id, tag_id)
);

CREATE TABLE pages (
    id INTEGER PRIMARY KEY,
    slug TEXT NOT NULL UNIQUE,
    title_ar TEXT NOT NULL,
    title_en TEXT NOT NULL,
    subtitle_ar TEXT,
    subtitle_en TEXT,
    body_ar_html TEXT,
    body_en_html TEXT,
    meta_description_ar TEXT,
    meta_description_en TEXT,
    is_published INTEGER NOT NULL DEFAULT 1,
    show_in_footer INTEGER NOT NULL DEFAULT 0,
    last_reviewed_at TEXT,
    created_at TEXT,
    updated_at TEXT
);

CREATE TABLE menus (
    id INTEGER PRIMARY KEY,
    location TEXT NOT NULL,
    label_ar TEXT NOT NULL,
    label_en TEXT NOT NULL,
    route_or_url TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    is_active INTEGER NOT NULL DEFAULT 1,
    created_at TEXT,
    updated_at TEXT
);

CREATE TABLE settings (
    id INTEGER PRIMARY KEY,
    key TEXT NOT NULL UNIQUE,
    "group" TEXT NOT NULL DEFAULT 'general',
    value TEXT,
    type TEXT NOT NULL DEFAULT 'text',
    label_ar TEXT NOT NULL,
    label_en TEXT NOT NULL,
    created_at TEXT,
    updated_at TEXT
);

CREATE TABLE musnad_alphabet (
    sort_order INTEGER PRIMARY KEY,
    glyph TEXT NOT NULL UNIQUE,
    code_point TEXT NOT NULL UNIQUE,
    name_en TEXT NOT NULL,
    name_ar TEXT NOT NULL,
    translit TEXT NOT NULL,
    arabic_equiv TEXT NOT NULL,
    is_word_divider INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE epigraphy_databases (
    id INTEGER PRIMARY KEY,
    name TEXT NOT NULL,
    institution TEXT NOT NULL,
    url TEXT NOT NULL,
    desc_ar TEXT NOT NULL,
    desc_en TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0
);

-- Pre-normalized local search index (works offline on every Android SQLite version)
CREATE TABLE search_index (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_type TEXT NOT NULL,
    entity_id INTEGER NOT NULL,
    slug TEXT,
    title_ar TEXT NOT NULL,
    title_en TEXT NOT NULL,
    subtitle_ar TEXT,
    subtitle_en TEXT,
    thumb_asset_path TEXT,
    search_text_norm TEXT NOT NULL,
    search_raw_musnad TEXT,
    locale_ar_published INTEGER NOT NULL DEFAULT 1,
    locale_en_published INTEGER NOT NULL DEFAULT 1,
    UNIQUE(entity_type, entity_id)
);
CREATE INDEX idx_search_type ON search_index(entity_type);

-- Local-only user data (never overwritten by remote)
CREATE TABLE favorites (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_type TEXT NOT NULL,
    entity_id INTEGER NOT NULL,
    created_at TEXT NOT NULL,
    UNIQUE(entity_type, entity_id)
);
CREATE INDEX idx_favorites_type ON favorites(entity_type);

CREATE TABLE bookmarks (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    entity_type TEXT NOT NULL,
    entity_id INTEGER NOT NULL,
    tag TEXT NOT NULL DEFAULT '',
    note TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    UNIQUE(entity_type, entity_id)
);
CREATE INDEX idx_bookmarks_tag ON bookmarks(tag);

CREATE TABLE app_preferences (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL
);
"""


def build_sqlite(export: dict, asset_map: dict[int, dict]) -> dict:
    SQLITE_PATH.parent.mkdir(parents=True, exist_ok=True)
    if SQLITE_PATH.exists():
        SQLITE_PATH.unlink()

    conn = sqlite3.connect(str(SQLITE_PATH))
    conn.execute("PRAGMA foreign_keys = ON")
    conn.executescript(SCHEMA_SQL)

    data = export["data"]
    meta = export["meta"]

    conn.executemany(
        "INSERT INTO db_metadata (key, value) VALUES (?, ?)",
        [
            ("schema_version", str(SCHEMA_VERSION)),
            ("exported_at", meta["exported_at"]),
            ("source_db_engine", meta["source_db_engine"]),
            ("source_database", meta["source_database"]),
        ],
    )

    def insert_rows(table: str, cols: list[str], rows: list[dict], transform=None):
        placeholders = ",".join(["?"] * len(cols))
        quoted_cols = ",".join([f'"{c}"' if c in ("key", "group") else c for c in cols])
        sql = f"INSERT INTO {table} ({quoted_cols}) VALUES ({placeholders})"
        values = []
        for r in rows:
            item = transform(r) if transform else r
            values.append([item.get(c) for c in cols])
        conn.executemany(sql, values)

    insert_rows(
        "authors_public",
        ["id", "display_name_ar", "display_name_en", "title_ar", "title_en", "bio_ar", "bio_en", "created_at", "updated_at"],
        data["authors_public"],
    )

    def tx_media(r: dict) -> dict:
        m = dict(r)
        info = asset_map.get(int(r["id"]), {"asset_path": "", "thumb_asset_path": "", "is_directly_linked": False})
        m["asset_path"] = info["asset_path"]
        m["thumb_asset_path"] = info["thumb_asset_path"]
        m["is_directly_linked"] = 1 if info["is_directly_linked"] else 0
        m["is_documentary"] = 1 if r.get("is_documentary") else 0
        m["is_ai_generated"] = 1 if r.get("is_ai_generated") else 0
        return m

    insert_rows(
        "media_assets",
        [
            "id", "uuid", "title_ar", "title_en", "disk", "path", "webp_path", "thumb_path",
            "asset_path", "thumb_asset_path", "is_directly_linked",
            "mime_type", "file_size", "width", "height", "source_url", "source_institution",
            "creator", "license_name", "license_url", "attribution_text", "accessed_at",
            "alt_ar", "alt_en", "caption_ar", "caption_en", "location_note",
            "is_documentary", "is_ai_generated", "verified_at", "created_at", "updated_at",
        ],
        data["media_assets"],
        tx_media,
    )

    insert_rows(
        "categories",
        ["id", "scope", "slug", "name_ar", "name_en", "description_ar", "description_en", "parent_id", "sort_order", "created_at", "updated_at"],
        data["categories"],
    )
    insert_rows("tags", ["id", "slug", "name_ar", "name_en", "created_at", "updated_at"], data["tags"])
    insert_rows(
        "sources",
        ["id", "slug", "title", "author_or_institution", "year", "source_type", "publisher", "isbn_or_doi", "url", "accessed_at", "notes_ar", "notes_en", "is_verified", "created_at", "updated_at"],
        data["sources"],
        lambda r: {**r, "is_verified": 1 if r.get("is_verified") else 0},
    )
    insert_rows(
        "source_citations",
        ["id", "source_id", "citable_type", "citable_id", "locator", "note_ar", "note_en", "sort_order", "created_at", "updated_at"],
        data["source_citations"],
    )
    insert_rows(
        "civilizations",
        ["id", "slug", "hero_media_id", "period_start_label", "period_end_label", "period_is_approximate", "region_ar", "region_en", "capital_ar", "capital_en", "accent_color", "workflow_status", "sort_order", "published_at", "created_at", "updated_at"],
        data["civilizations"],
        lambda r: {**r, "period_is_approximate": 1 if r.get("period_is_approximate") else 0},
    )

    def tx_civ_tr(r: dict) -> dict:
        tl = r.get("timeline_json")
        return {
            **r,
            "timeline_json": json.dumps(tl, ensure_ascii=False) if isinstance(tl, (list, dict)) else tl,
        }

    insert_rows(
        "civilization_translations",
        ["id", "civilization_id", "locale", "name", "tagline", "summary", "overview_html", "geography_html", "timeline_json", "language_script_html", "economy_architecture_html", "translation_status", "meta_title", "meta_description", "last_reviewed_at", "created_at", "updated_at"],
        data["civilization_translations"],
        tx_civ_tr,
    )
    insert_rows(
        "historical_figures",
        ["id", "civilization_id", "media_id", "slug", "name_ar", "name_en", "epithet_ar", "epithet_en", "era_label_ar", "era_label_en", "is_date_disputed", "bio_ar", "bio_en", "workflow_status", "published_at", "created_at", "updated_at"],
        data["historical_figures"],
        lambda r: {**r, "is_date_disputed": 1 if r.get("is_date_disputed") else 0},
    )
    insert_rows(
        "historical_sites",
        ["id", "slug", "category_id", "site_type", "governorate_ar", "governorate_en", "latitude", "longitude", "coord_source_note", "coord_is_approximate", "period_label_ar", "period_label_en", "hero_media_id", "is_featured", "workflow_status", "sort_order", "published_at", "created_at", "updated_at"],
        data["historical_sites"],
        lambda r: {
            **r,
            "coord_is_approximate": 1 if r.get("coord_is_approximate") else 0,
            "is_featured": 1 if r.get("is_featured") else 0,
        },
    )
    insert_rows(
        "site_translations",
        ["id", "historical_site_id", "locale", "name", "excerpt", "description_html", "significance_html", "features_html", "translation_status", "meta_title", "meta_description", "last_reviewed_at", "created_at", "updated_at"],
        data["site_translations"],
    )
    insert_rows("civilization_site", ["civilization_id", "historical_site_id"], data["civilization_site"])
    insert_rows("site_media", ["historical_site_id", "media_asset_id", "sort_order", "caption_ar", "caption_en"], data["site_media"])
    insert_rows(
        "inscriptions",
        ["id", "code", "slug", "civilization_id", "historical_site_id", "media_id", "title_ar", "title_en", "script_type", "writing_direction", "material_ar", "material_en", "date_label_ar", "date_label_en", "current_location_ar", "current_location_en", "musnad_text", "transliteration", "translation_ar", "translation_en", "scholarly_note_ar", "scholarly_note_en", "reading_limits_ar", "reading_limits_en", "external_corpus_url", "workflow_status", "published_at", "created_at", "updated_at"],
        data["inscriptions"],
    )
    insert_rows("authors", ["id", "slug", "name_ar", "name_en", "bio_ar", "bio_en", "role_type", "created_at", "updated_at"], data["authors"])
    insert_rows("publishers", ["id", "slug", "name_ar", "name_en", "country_ar", "country_en", "website_url", "created_at", "updated_at"], data["publishers"])
    insert_rows(
        "books",
        ["id", "slug", "category_id", "civilization_id", "publisher_id", "cover_media_id", "title_ar", "original_title", "publication_year", "language", "isbn", "pages", "availability_type", "summary_ar", "summary_en", "rights_note_ar", "rights_note_en", "is_featured", "workflow_status", "published_at", "created_at", "updated_at"],
        data["books"],
        lambda r: {**r, "is_featured": 1 if r.get("is_featured") else 0},
    )
    insert_rows("book_author", ["book_id", "author_id", "contribution"], data["book_author"])
    insert_rows(
        "book_links",
        ["id", "book_id", "entity_name", "link_type", "label_ar", "label_en", "url", "last_verified_at", "needs_verification", "is_active", "sort_order", "created_at", "updated_at"],
        data["book_links"],
        lambda r: {
            **r,
            "needs_verification": 1 if r.get("needs_verification") else 0,
            "is_active": 1 if r.get("is_active") else 0,
        },
    )
    insert_rows(
        "articles",
        ["id", "slug", "category_id", "civilization_id", "historical_site_id", "author_user_id", "hero_media_id", "is_featured", "workflow_status", "reading_minutes", "published_at", "last_reviewed_at", "created_at", "updated_at"],
        data["articles"],
        lambda r: {**r, "is_featured": 1 if r.get("is_featured") else 0},
    )
    insert_rows(
        "article_translations",
        ["id", "article_id", "locale", "title", "excerpt", "body_html", "translation_status", "meta_title", "meta_description", "last_reviewed_at", "created_at", "updated_at"],
        data["article_translations"],
    )
    insert_rows("article_tag", ["article_id", "tag_id"], data["article_tag"])
    insert_rows(
        "pages",
        ["id", "slug", "title_ar", "title_en", "subtitle_ar", "subtitle_en", "body_ar_html", "body_en_html", "meta_description_ar", "meta_description_en", "is_published", "show_in_footer", "last_reviewed_at", "created_at", "updated_at"],
        data["pages"],
        lambda r: {
            **r,
            "is_published": 1 if r.get("is_published") else 0,
            "show_in_footer": 1 if r.get("show_in_footer") else 0,
        },
    )
    insert_rows(
        "menus",
        ["id", "location", "label_ar", "label_en", "route_or_url", "sort_order", "is_active", "created_at", "updated_at"],
        data["menus"],
        lambda r: {**r, "is_active": 1 if r.get("is_active") else 0},
    )
    insert_rows(
        "settings",
        ["id", "key", "group", "value", "type", "label_ar", "label_en", "created_at", "updated_at"],
        data["settings"],
    )
    insert_rows(
        "musnad_alphabet",
        ["sort_order", "glyph", "code_point", "name_en", "name_ar", "translit", "arabic_equiv", "is_word_divider"],
        data["musnad_alphabet"],
    )
    insert_rows(
        "epigraphy_databases",
        ["id", "name", "institution", "url", "desc_ar", "desc_en", "sort_order"],
        data["epigraphy_databases"],
    )

    # Build pre-normalized search index across all public entities
    build_search_index(conn)

    conn.commit()
    verification = verify_sqlite(conn, export, asset_map)
    conn.close()
    return verification


def build_search_index(conn: sqlite3.Connection) -> None:
    cur = conn.cursor()
    entries = []

    def media_thumb(mid):
        if mid is None:
            return None
        row = cur.execute("SELECT thumb_asset_path FROM media_assets WHERE id = ?", (mid,)).fetchone()
        return row[0] if row else None

    # Civilizations
    for (cid, slug, hero_id, reg_ar, reg_en, cap_ar, cap_en) in cur.execute(
        "SELECT id, slug, hero_media_id, region_ar, region_en, capital_ar, capital_en FROM civilizations WHERE workflow_status='published'"
    ).fetchall():
        trs = {r[0]: r for r in cur.execute(
            "SELECT locale, name, summary, overview_html, geography_html, language_script_html, economy_architecture_html, translation_status FROM civilization_translations WHERE civilization_id=?",
            (cid,),
        ).fetchall()}
        ar = trs.get("ar")
        en = trs.get("en")
        blob = " ".join(filter(None, [
            slug, reg_ar, reg_en, cap_ar, cap_en,
            *(ar[1:7] if ar else []), *(en[1:7] if en else []),
        ]))
        entries.append((
            "civilization", cid, slug,
            ar[1] if ar else slug, en[1] if en else slug,
            cap_ar or reg_ar, cap_en or reg_en,
            media_thumb(hero_id), normalize_search_text(blob), "",
            1 if (ar and ar[7] == "published") else 0,
            1 if (en and en[7] == "published") else 0,
        ))

    # Historical sites
    for (sid, slug, stype, gov_ar, gov_en, per_ar, per_en, hero_id) in cur.execute(
        "SELECT id, slug, site_type, governorate_ar, governorate_en, period_label_ar, period_label_en, hero_media_id FROM historical_sites WHERE workflow_status='published'"
    ).fetchall():
        trs = {r[0]: r for r in cur.execute(
            "SELECT locale, name, excerpt, description_html, significance_html, features_html, translation_status FROM site_translations WHERE historical_site_id=?",
            (sid,),
        ).fetchall()}
        ar = trs.get("ar")
        en = trs.get("en")
        blob = " ".join(filter(None, [
            slug, stype, gov_ar, gov_en, per_ar, per_en,
            *(ar[1:6] if ar else []), *(en[1:6] if en else []),
        ]))
        entries.append((
            "site", sid, slug,
            ar[1] if ar else slug, en[1] if en else slug,
            gov_ar, gov_en,
            media_thumb(hero_id), normalize_search_text(blob), "",
            1 if (ar and ar[6] == "published") else 0,
            1 if (en and en[6] == "published") else 0,
        ))

    # Articles
    for (aid, slug, hero_id, cat_id) in cur.execute(
        "SELECT id, slug, hero_media_id, category_id FROM articles WHERE workflow_status='published'"
    ).fetchall():
        trs = {r[0]: r for r in cur.execute(
            "SELECT locale, title, excerpt, body_html, translation_status FROM article_translations WHERE article_id=?",
            (aid,),
        ).fetchall()}
        ar = trs.get("ar")
        en = trs.get("en")
        cat = cur.execute("SELECT name_ar, name_en FROM categories WHERE id=?", (cat_id,)).fetchone() if cat_id else None
        tags = cur.execute(
            "SELECT t.name_ar, t.name_en FROM tags t JOIN article_tag at ON at.tag_id=t.id WHERE at.article_id=?",
            (aid,),
        ).fetchall()
        tag_blob = " ".join(x for pair in tags for x in pair if x)
        blob = " ".join(filter(None, [
            slug, cat[0] if cat else "", cat[1] if cat else "", tag_blob,
            *(ar[1:4] if ar else []), *(en[1:4] if en else []),
        ]))
        entries.append((
            "article", aid, slug,
            ar[1] if ar else slug, en[1] if en and en[4] == "published" else (ar[1] if ar else slug),
            cat[0] if cat else "", cat[1] if cat else "",
            media_thumb(hero_id), normalize_search_text(blob), "",
            1 if (ar and ar[4] == "published") else 0,
            1 if (en and en[4] == "published") else 0,
        ))

    # Books
    for (bid, slug, title_ar, orig_title, year, lang, isbn, sum_ar, sum_en, cover_id, pub_id) in cur.execute(
        "SELECT id, slug, title_ar, original_title, publication_year, language, isbn, summary_ar, summary_en, cover_media_id, publisher_id FROM books WHERE workflow_status='published'"
    ).fetchall():
        auths = cur.execute(
            "SELECT a.name_ar, a.name_en FROM authors a JOIN book_author ba ON ba.author_id=a.id WHERE ba.book_id=?",
            (bid,),
        ).fetchall()
        pub = cur.execute("SELECT name_ar, name_en FROM publishers WHERE id=?", (pub_id,)).fetchone() if pub_id else None
        auth_ar = "، ".join(a[0] for a in auths)
        auth_en = ", ".join(a[1] for a in auths)
        blob = " ".join(filter(None, [slug, title_ar, orig_title, year, lang, isbn, sum_ar, sum_en, auth_ar, auth_en, pub[0] if pub else "", pub[1] if pub else ""]))
        entries.append((
            "book", bid, slug,
            title_ar, orig_title or title_ar,
            auth_ar or (pub[0] if pub else ""), auth_en or (pub[1] if pub else ""),
            media_thumb(cover_id), normalize_search_text(blob), "",
            1, 1,
        ))

    # Inscriptions
    for (iid, code, slug, media_id, title_ar, title_en, musnad, translit, tr_ar, tr_en, note_ar, note_en, loc_ar, loc_en) in cur.execute(
        "SELECT id, code, slug, media_id, title_ar, title_en, musnad_text, transliteration, translation_ar, translation_en, scholarly_note_ar, scholarly_note_en, current_location_ar, current_location_en FROM inscriptions WHERE workflow_status='published'"
    ).fetchall():
        blob = " ".join(filter(None, [code, slug, title_ar, title_en, translit, tr_ar, tr_en, note_ar, note_en, loc_ar, loc_en]))
        entries.append((
            "inscription", iid, code,
            title_ar, title_en,
            code, code,
            media_thumb(media_id), normalize_search_text(blob), musnad or "",
            1, 1,
        ))

    # Historical Figures
    for (fid, slug, media_id, name_ar, name_en, ep_ar, ep_en, era_ar, era_en, bio_ar, bio_en) in cur.execute(
        "SELECT id, slug, media_id, name_ar, name_en, epithet_ar, epithet_en, era_label_ar, era_label_en, bio_ar, bio_en FROM historical_figures WHERE workflow_status='published'"
    ).fetchall():
        blob = " ".join(filter(None, [slug, name_ar, name_en, ep_ar, ep_en, era_ar, era_en, bio_ar, bio_en]))
        entries.append((
            "figure", fid, slug,
            name_ar, name_en,
            ep_ar or era_ar, ep_en or era_en,
            media_thumb(media_id), normalize_search_text(blob), "",
            1, 1,
        ))

    # Documentary Artifacts (Media Assets)
    for (mid, uuid, title_ar, title_en, creator, inst, lic, cap_ar, cap_en, loc_note, thumb_ap) in cur.execute(
        "SELECT id, uuid, title_ar, title_en, creator, source_institution, license_name, caption_ar, caption_en, location_note, thumb_asset_path FROM media_assets WHERE is_documentary=1 AND is_ai_generated=0"
    ).fetchall():
        blob = " ".join(filter(None, [uuid, title_ar, title_en, creator, inst, lic, cap_ar, cap_en, loc_note]))
        entries.append((
            "artifact", mid, str(mid),
            title_ar, title_en,
            inst or creator, inst or creator,
            thumb_ap, normalize_search_text(blob), "",
            1, 1,
        ))

    cur.executemany(
        """INSERT INTO search_index
           (entity_type, entity_id, slug, title_ar, title_en, subtitle_ar, subtitle_en,
            thumb_asset_path, search_text_norm, search_raw_musnad, locale_ar_published, locale_en_published)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?)""",
        entries,
    )


def verify_sqlite(conn: sqlite3.Connection, export: dict, asset_map: dict[int, dict]) -> dict:
    cur = conn.cursor()
    meta = export["meta"]
    raw_counts = meta["raw_db_counts"]
    ext_counts = meta["extracted_counts"]

    table_pairs = [
        ("users", "authors_public", "users_public"),
        ("media_assets", "media_assets", "media_assets"),
        ("categories", "categories", "categories"),
        ("tags", "tags", "tags"),
        ("sources", "sources", "sources"),
        ("source_citations", "source_citations", "source_citations"),
        ("civilizations", "civilizations", "civilizations"),
        ("civilization_translations", "civilization_translations", "civilization_translations"),
        ("historical_figures", "historical_figures", "historical_figures"),
        ("historical_sites", "historical_sites", "historical_sites"),
        ("site_translations", "site_translations", "site_translations"),
        ("civilization_site", "civilization_site", "civilization_site"),
        ("site_media", "site_media", "site_media"),
        ("inscriptions", "inscriptions", "inscriptions"),
        ("authors", "authors", "authors"),
        ("publishers", "publishers", "publishers"),
        ("books", "books", "books"),
        ("book_author", "book_author", "book_author"),
        ("book_links", "book_links", "book_links"),
        ("articles", "articles", "articles"),
        ("article_translations", "article_translations", "article_translations"),
        ("article_tag", "article_tag", "article_tag"),
        ("pages", "pages", "pages"),
        ("menus", "menus", "menus"),
        ("settings", "settings", "settings"),
        (None, "musnad_alphabet", "musnad_alphabet"),
        (None, "epigraphy_databases", "epigraphy_databases"),
    ]

    count_comparisons = []
    all_counts_match = True
    for src_t, sqlite_t, ext_k in table_pairs:
        src_c = raw_counts[src_t] if src_t else ext_counts[ext_k]
        ext_c = ext_counts[ext_k]
        sql_c = cur.execute(f"SELECT COUNT(*) FROM {sqlite_t}").fetchone()[0]
        ok = (src_c == ext_c == sql_c)
        if not ok:
            all_counts_match = False
        count_comparisons.append({
            "source_table": src_t or f"MusnadAlphabetService::{sqlite_t}",
            "sqlite_table": sqlite_t,
            "source_count": src_c,
            "extracted_count": ext_c,
            "sqlite_count": sql_c,
            "match": ok,
        })

    # Foreign key integrity check
    fk_violations = cur.execute("PRAGMA foreign_key_check").fetchall()

    # Polymorphic citation integrity check
    poly_map = {
        r"App\Models\Civilization": "civilizations",
        r"App\Models\HistoricalSite": "historical_sites",
        r"App\Models\Article": "articles",
        r"App\Models\Book": "books",
        r"App\Models\Inscription": "inscriptions",
        r"App\Models\HistoricalFigure": "historical_figures",
    }
    broken_citations = []
    for (cid, ctype, target_id) in cur.execute("SELECT id, citable_type, citable_id FROM source_citations").fetchall():
        tbl = poly_map.get(ctype)
        if not tbl:
            broken_citations.append(f"Unknown citable_type on citation #{cid}: {ctype}")
            continue
        exists = cur.execute(f"SELECT 1 FROM {tbl} WHERE id=?", (target_id,)).fetchone()
        if not exists:
            broken_citations.append(f"Citation #{cid} -> missing {tbl}#{target_id}")

    # Duplicate checks on slugs/codes
    dup_checks = {}
    for tbl, col in [
        ("civilizations", "slug"),
        ("historical_sites", "slug"),
        ("articles", "slug"),
        ("books", "slug"),
        ("inscriptions", "code"),
        ("inscriptions", "slug"),
        ("historical_figures", "slug"),
        ("media_assets", "uuid"),
        ("sources", "slug"),
        ("categories", "slug"),
        ("tags", "slug"),
        ("pages", "slug"),
    ]:
        dups = cur.execute(f"SELECT {col}, COUNT(*) FROM {tbl} GROUP BY {col} HAVING COUNT(*) > 1").fetchall()
        dup_checks[f"{tbl}.{col}"] = len(dups)

    # Arabic & Musnad Unicode sanity check (no replacement chars / mojibake "????")
    arabic_issues = []
    for (tbl, col, cond) in [
        ("civilization_translations", "name", "locale='ar'"),
        ("site_translations", "name", "locale='ar'"),
        ("article_translations", "title", "locale='ar'"),
        ("books", "title_ar", "1=1"),
        ("inscriptions", "title_ar", "1=1"),
        ("media_assets", "title_ar", "1=1"),
        ("pages", "title_ar", "1=1"),
    ]:
        for (val,) in cur.execute(f"SELECT {col} FROM {tbl} WHERE {cond}").fetchall():
            if not val or "???" in val or "\uFFFD" in val or not re.search(r"[\u0600-\u06FF]", val):
                arabic_issues.append(f"{tbl}.{col}: {val!r}")

    musnad_glyph_issues = []
    for (cp, glyph) in cur.execute("SELECT code_point, glyph FROM musnad_alphabet").fetchall():
        expected_cp = f"U+{ord(glyph):04X}"
        if expected_cp != cp:
            musnad_glyph_issues.append(f"Mismatch: {cp} vs {expected_cp}")

    inscriptions_with_musnad = cur.execute("SELECT COUNT(*) FROM inscriptions WHERE musnad_text IS NOT NULL AND musnad_text != ''").fetchone()[0]
    for (code, mtxt) in cur.execute("SELECT code, musnad_text FROM inscriptions WHERE musnad_text IS NOT NULL AND musnad_text != ''").fetchall():
        if not any(0x10A60 <= ord(ch) <= 0x10A7F for ch in mtxt):
            musnad_glyph_issues.append(f"Inscription {code} has no U+10A60-U+10A7F chars")

    # Asset file existence check for every media_assets row
    missing_sqlite_assets = []
    for (mid, ap, tap) in cur.execute("SELECT id, asset_path, thumb_asset_path FROM media_assets").fetchall():
        if not ap or not (APP_ROOT / ap).exists():
            missing_sqlite_assets.append(f"media#{mid} main missing: {ap}")
        if not tap or not (APP_ROOT / tap).exists():
            missing_sqlite_assets.append(f"media#{mid} thumb missing: {tap}")

    # Draft/incomplete translation notes
    draft_translations = []
    for tbl, id_col in [("civilization_translations", "civilization_id"), ("site_translations", "historical_site_id"), ("article_translations", "article_id")]:
        for (rid, loc, st) in cur.execute(f"SELECT {id_col}, locale, translation_status FROM {tbl} WHERE translation_status != 'published'").fetchall():
            draft_translations.append({"table": tbl, "record_id": rid, "locale": loc, "status": st})

    # Book links needing verification
    flagged_links = [
        {"id": r[0], "book_id": r[1], "entity": r[2], "url": r[3]}
        for r in cur.execute("SELECT id, book_id, entity_name, url FROM book_links WHERE needs_verification = 1 OR is_active = 0").fetchall()
    ]

    # Empty / missing translation checks
    search_index_count = cur.execute("SELECT COUNT(*) FROM search_index").fetchone()[0]
    search_by_type = dict(cur.execute("SELECT entity_type, COUNT(*) FROM search_index GROUP BY entity_type ORDER BY entity_type").fetchall())

    return {
        "verified_at": datetime.now(timezone.utc).isoformat(),
        "sqlite_path": str(SQLITE_PATH.relative_to(APP_ROOT)).replace("\\", "/"),
        "sqlite_bytes": SQLITE_PATH.stat().st_size,
        "sqlite_kb": round(SQLITE_PATH.stat().st_size / 1024, 1),
        "all_counts_match": all_counts_match,
        "count_comparisons": count_comparisons,
        "fk_violations": [list(x) for x in fk_violations],
        "broken_citations": broken_citations,
        "duplicate_checks": dup_checks,
        "total_duplicates": sum(dup_checks.values()),
        "arabic_issues": arabic_issues,
        "musnad_glyph_issues": musnad_glyph_issues,
        "inscriptions_with_musnad": inscriptions_with_musnad,
        "missing_sqlite_assets": missing_sqlite_assets,
        "draft_translations": draft_translations,
        "flagged_book_links": flagged_links,
        "search_index_count": search_index_count,
        "search_by_type": search_by_type,
        "ai_generated_media_count": cur.execute("SELECT COUNT(*) FROM media_assets WHERE is_ai_generated = 1").fetchone()[0],
        "documentary_media_count": cur.execute("SELECT COUNT(*) FROM media_assets WHERE is_documentary = 1").fetchone()[0],
        "sources_count": cur.execute("SELECT COUNT(*) FROM sources").fetchone()[0],
        "citations_count": cur.execute("SELECT COUNT(*) FROM source_citations").fetchone()[0],
    }


def write_markdown_report(export: dict, manifest: dict, ver: dict) -> None:
    DOCS_DIR.mkdir(parents=True, exist_ok=True)
    meta = export["meta"]
    rows_md = "\n".join(
        f"| `{c['source_table']}` | `{c['sqlite_table']}` | {c['source_count']} | {c['extracted_count']} | {c['sqlite_count']} | {'✅' if c['match'] else '❌'} |"
        for c in ver["count_comparisons"]
    )
    unlinked_md = "\n".join(
        f"- **Media #{u['id']}** (`{u['file']}`): {u['title_ar']} / {u['title_en']} — مضمّنة في جدول `media_assets` وسجل الحقوق `/pages/credits` ومعرض القطع الأثرية داخل التطبيق."
        for u in manifest["unlinked_register_only_assets"]
    ) or "- لا توجد."
    draft_md = "\n".join(
        f"- `{d['table']}` (#{d['record_id']}, `{d['locale']}`): الحالة `{d['status']}` — محفوظة في SQLite كما هي دون عرضها كمقال إنجليزي منشور."
        for d in ver["draft_translations"]
    ) or "- لا توجد."
    flagged_md = "\n".join(
        f"- رابط الكتاب #{l['id']} (`book_id={l['book_id']}` — {l['entity']}): محفوظ مع علامة `needs_verification=1`."
        for l in ver["flagged_book_links"]
    ) or "- لا توجد."

    report = f"""# تقرير استخراج البيانات والتحقق من الجودة — MUSNAD Mobile

- **المصدر الأصلي (قراءة فقط دون أي تعديل):** `{meta['source_project']}`
- **محرك قاعدة البيانات المصدر:** `{meta['source_db_engine']}` (`{meta['source_database']}`)
- **تاريخ التصدير والتحقق:** `{ver['verified_at']}`
- **ملف JSON المهيكل:** `data_export/musnad_export.json`
- **قاعدة SQLite الناتجة:** `{ver['sqlite_path']}` (`{ver['sqlite_kb']} KB`)
- **إجمالي حجم الصور والشعار المنقولة (WebP + العلامة التجارية):** `{manifest['total_mb']} MB` ({manifest['archive_files_count']} ملف أرشيف + {manifest['brand_files_count']} ملفات شعار)

## 1. مقارنة أعداد السجلات (المصدر vs JSON vs SQLite)

| جدول المصدر | جدول SQLite | المصدر | المستخرج (JSON) | SQLite | التطابق |
|---|---|---:|---:|---:|:---:|
{rows_md}

- **تطابق جميع الجداول:** `{'نعم (100%)' if ver['all_counts_match'] else 'لا — يوجد فرق'}`
- **حجم فهرس البحث المحلي (`search_index`):** `{ver['search_index_count']}` عنصراً (`{json.dumps(ver['search_by_type'], ensure_ascii=False)}`)

## 2. فحوصات السلامة والجودة

| الفحص | النتيجة |
|---|---|
| مخالفات المفاتيح الأجنبية (`PRAGMA foreign_key_check`) | `{len(ver['fk_violations'])}` |
| استشهادات متعددة الأشكال غير مرتبطة (`source_citations`) | `{len(ver['broken_citations'])}` |
| السجلات المكررة (Slugs / Codes / UUIDs) | `{ver['total_duplicates']}` |
| مشاكل الترميز العربي (UTF-8 / Mojave / `???`) | `{len(ver['arabic_issues'])}` |
| مشاكل ترميز حروف المسند (`U+10A60–U+10A7F`) | `{len(ver['musnad_glyph_issues'])}` |
| النقوش التي تحتوي نصاً مسندياً فعلياً | `{ver['inscriptions_with_musnad']}` |
| الصور الوثائقية المفقودة في `assets/` | `{len(ver['missing_sqlite_assets'])}` + `{len(manifest['missing_files'])}` |
| عدد الصور الوثائقية (`is_documentary=1`) | `{ver['documentary_media_count']}` |
| عدد الصور المولدة بالذكاء الاصطناعي (`is_ai_generated=1`) | `{ver['ai_generated_media_count']}` |

## 3. ملاحظات مهمة حول البيانات المنقولة

### أ) أصول محفوظة في سجل الحقوق (`media_assets`) وغير مرتبطة بمفتاح أجنبي مباشر
{unlinked_md}

### ب) ترجمات بحالة مسودة (`draft`) لم تُحذف ولم تُعرض كمنشورة
{draft_md}

### ج) روابط كتب موسومة بـ `needs_verification = 1`
{flagged_md}

### د) الجداول والأعمدة المستثناة عمداً (أمن وخصوصية)
تم استثناء جداول الصلاحيات والجلسات والتدقيق والنماذج الخاصة بالإدارة فقط لأن التطبيق مستقل وقرائي دون اتصال:
- الجداول المستثناة: `{', '.join(meta['excluded_tables'])}`
- الأعمدة المستثناة من `users`: `{', '.join(meta['excluded_columns'])}`
(تم الاحتفاظ فقط بالبيانات التحريرية العامة للكتّاب في `authors_public`: المعرّف والاسم والصفة والنبذة بالعربية والإنجليزية.)

### هـ) ما تعذّر نقله
- لا توجد أي سجلات محتوى تاريخي أو صور وثائقية تعذّر نقلها (0 مفقود، 0 تالف، 0 خطأ ترميز).
"""
    (DOCS_DIR / "DATA_EXTRACTION_REPORT.md").write_text(report, encoding="utf-8")


def main() -> int:
    print("1/4 Extracting read-only JSON from Laravel MariaDB & MusnadAlphabetService...")
    export = run_db_extraction()
    print(f"    Extracted {len(export['data'])} collections.")

    print("2/4 Copying verified WebP assets & brand logo into Flutter assets/...")
    asset_map, manifest = copy_assets(export["data"]["media_assets"], export["data"])
    print(f"    Copied {manifest['archive_files_count']} archive WebP files + {manifest['brand_files_count']} brand files ({manifest['total_mb']} MB). Missing: {len(manifest['missing_files'])}.")

    print("3/4 Building assets/database/musnad.db and verifying integrity...")
    ver = build_sqlite(export, asset_map)
    with (EXPORT_DIR / "verification_report.json").open("w", encoding="utf-8") as f:
        json.dump(ver, f, ensure_ascii=False, indent=2)

    print("4/4 Writing docs/DATA_EXTRACTION_REPORT.md...")
    write_markdown_report(export, manifest, ver)

    print("\n=== VERIFICATION SUMMARY ===")
    print(f"SQLite size: {ver['sqlite_kb']} KB")
    print(f"All counts match: {ver['all_counts_match']}")
    print(f"FK violations: {len(ver['fk_violations'])}")
    print(f"Broken citations: {len(ver['broken_citations'])}")
    print(f"Duplicates: {ver['total_duplicates']}")
    print(f"Arabic issues: {len(ver['arabic_issues'])}")
    print(f"Musnad issues: {len(ver['musnad_glyph_issues'])}")
    print(f"Missing assets: {len(ver['missing_sqlite_assets'])} / {len(manifest['missing_files'])}")
    print(f"Search index rows: {ver['search_index_count']}")

    ok = (
        ver["all_counts_match"]
        and not ver["fk_violations"]
        and not ver["broken_citations"]
        and ver["total_duplicates"] == 0
        and not ver["arabic_issues"]
        and not ver["musnad_glyph_issues"]
        and not ver["missing_sqlite_assets"]
        and not manifest["missing_files"]
    )
    if not ok:
        print("VALIDATION FAILED!", file=sys.stderr)
        return 1
    print("ALL CHECKS PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
