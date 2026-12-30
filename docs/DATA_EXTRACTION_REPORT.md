# تقرير استخراج البيانات والتحقق من الجودة — MUSNAD Mobile

- **المصدر الأصلي (قراءة فقط دون أي تعديل):** `C:\xampp\htdocs\MUSNAD`
- **محرك قاعدة البيانات المصدر:** `10.4.32-MariaDB` (`musnad`)
- **تاريخ التصدير والتحقق:** `2026-12-28T21:59:20.464875+00:00`
- **ملف JSON المهيكل:** `data_export/musnad_export.json`
- **قاعدة SQLite الناتجة:** `assets/database/musnad.db` (`696.0 KB`)
- **إجمالي حجم الصور والشعار المنقولة (WebP + العلامة التجارية):** `3.075 MB` (52 ملف أرشيف + 3 ملفات شعار)

## 1. مقارنة أعداد السجلات (المصدر vs JSON vs SQLite)

| جدول المصدر | جدول SQLite | المصدر | المستخرج (JSON) | SQLite | التطابق |
|---|---|---:|---:|---:|:---:|
| `users` | `authors_public` | 4 | 4 | 4 | ✅ |
| `media_assets` | `media_assets` | 26 | 26 | 26 | ✅ |
| `categories` | `categories` | 17 | 17 | 17 | ✅ |
| `tags` | `tags` | 8 | 8 | 8 | ✅ |
| `sources` | `sources` | 8 | 8 | 8 | ✅ |
| `source_citations` | `source_citations` | 43 | 43 | 43 | ✅ |
| `civilizations` | `civilizations` | 6 | 6 | 6 | ✅ |
| `civilization_translations` | `civilization_translations` | 12 | 12 | 12 | ✅ |
| `historical_figures` | `historical_figures` | 6 | 6 | 6 | ✅ |
| `historical_sites` | `historical_sites` | 10 | 10 | 10 | ✅ |
| `site_translations` | `site_translations` | 20 | 20 | 20 | ✅ |
| `civilization_site` | `civilization_site` | 15 | 15 | 15 | ✅ |
| `site_media` | `site_media` | 12 | 12 | 12 | ✅ |
| `inscriptions` | `inscriptions` | 5 | 5 | 5 | ✅ |
| `authors` | `authors` | 6 | 6 | 6 | ✅ |
| `publishers` | `publishers` | 6 | 6 | 6 | ✅ |
| `books` | `books` | 8 | 8 | 8 | ✅ |
| `book_author` | `book_author` | 8 | 8 | 8 | ✅ |
| `book_links` | `book_links` | 9 | 9 | 9 | ✅ |
| `articles` | `articles` | 6 | 6 | 6 | ✅ |
| `article_translations` | `article_translations` | 12 | 12 | 12 | ✅ |
| `article_tag` | `article_tag` | 12 | 12 | 12 | ✅ |
| `pages` | `pages` | 6 | 6 | 6 | ✅ |
| `menus` | `menus` | 6 | 6 | 6 | ✅ |
| `settings` | `settings` | 7 | 7 | 7 | ✅ |
| `MusnadAlphabetService::musnad_alphabet` | `musnad_alphabet` | 30 | 30 | 30 | ✅ |
| `MusnadAlphabetService::epigraphy_databases` | `epigraphy_databases` | 4 | 4 | 4 | ✅ |

- **تطابق جميع الجداول:** `نعم (100%)`
- **حجم فهرس البحث المحلي (`search_index`):** `67` عنصراً (`{"article": 6, "artifact": 26, "book": 8, "civilization": 6, "figure": 6, "inscription": 5, "site": 10}`)

## 2. فحوصات السلامة والجودة

| الفحص | النتيجة |
|---|---|
| مخالفات المفاتيح الأجنبية (`PRAGMA foreign_key_check`) | `0` |
| استشهادات متعددة الأشكال غير مرتبطة (`source_citations`) | `0` |
| السجلات المكررة (Slugs / Codes / UUIDs) | `0` |
| مشاكل الترميز العربي (UTF-8 / Mojave / `???`) | `0` |
| مشاكل ترميز حروف المسند (`U+10A60–U+10A7F`) | `0` |
| النقوش التي تحتوي نصاً مسندياً فعلياً | `5` |
| الصور الوثائقية المفقودة في `assets/` | `0` + `0` |
| عدد الصور الوثائقية (`is_documentary=1`) | `26` |
| عدد الصور المولدة بالذكاء الاصطناعي (`is_ai_generated=1`) | `0` |

## 3. ملاحظات مهمة حول البيانات المنقولة

### أ) أصول محفوظة في سجل الحقوق (`media_assets`) وغير مرتبطة بمفتاح أجنبي مباشر
- **Media #25** (`met-copper-bull-shell.webp`): تمثال ثور من سبيكة النحاس والصدف — متحف المتروبوليتان (328941) / Standing Bull in Copper Alloy & Shell — The Met (328941) — مضمّنة في جدول `media_assets` وسجل الحقوق `/pages/credits` ومعرض القطع الأثرية داخل التطبيق.

### ب) ترجمات بحالة مسودة (`draft`) لم تُحذف ولم تُعرض كمنشورة
- `article_translations` (#6, `en`): الحالة `draft` — محفوظة في SQLite كما هي دون عرضها كمقال إنجليزي منشور.

### ج) روابط كتب موسومة بـ `needs_verification = 1`
- رابط الكتاب #5 (`book_id=3` — WorldCat Library Catalog): محفوظ مع علامة `needs_verification=1`.

### د) الجداول والأعمدة المستثناة عمداً (أمن وخصوصية)
تم استثناء جداول الصلاحيات والجلسات والتدقيق والنماذج الخاصة بالإدارة فقط لأن التطبيق مستقل وقرائي دون اتصال:
- الجداول المستثناة: `roles, permissions, role_user, permission_role, audit_logs, contact_messages, newsletter_subscribers, sessions, cache, cache_locks, jobs, job_batches, failed_jobs, password_reset_tokens, migrations`
- الأعمدة المستثناة من `users`: `users.email, users.email_verified_at, users.password, users.remember_token, users.is_active, users.is_protected_super_admin, users.preferred_locale, users.last_login_at, users.name`
(تم الاحتفاظ فقط بالبيانات التحريرية العامة للكتّاب في `authors_public`: المعرّف والاسم والصفة والنبذة بالعربية والإنجليزية.)

### هـ) ما تعذّر نقله
- لا توجد أي سجلات محتوى تاريخي أو صور وثائقية تعذّر نقلها (0 مفقود، 0 تالف، 0 خطأ ترميز).
