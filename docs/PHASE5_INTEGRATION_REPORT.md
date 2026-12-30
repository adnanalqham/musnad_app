# تقرير المرحلة الخامسة (Phase 5): التكامل الفعلي بين Flutter ومحرك MUSNAD AI FastAPI

> **نطاق المرحلة الخامسة:** ربط واجهات تطبيق **MUSNAD** في Flutter مباشرةً بنقاط النهاية الحقيقية في محرك `musnad_ai_engine` (FastAPI `v0.3.0`)، وضبط إعدادات Android والشبكة الآمنة، ومعالجة حالات Timeout وانقطاع الإنترنت وأخطاء الخادم بشفافية كاملة دون اختلاق إجابات، مع الحفاظ على مبدأ **Offline-First** ودون تعديل مشروع Laravel أو إعادة بناء محرك Python. **لم تبدأ Phase 6 أو النشر.**

---

## 1. ملخص الربط مع واجهات API الفعلية

| الوظيفة داخل Flutter | الطريقة والمسار | الملف المسؤول | حالة التحقق الفعلي |
|---|---|---|---|
| فحص الجاهزية والقدرات | `GET /health` | `MusnadAiApiService.checkHealth` | تم التحقق حياً (`v0.3.0`, `IR/Rec/Vision=true`, `generative_llm=false`) |
| البحث والمحادثة الموثقة | `POST /search` | `MusnadAiApiService.search` | تم التحقق حياً (عربي، إنجليزي، رمز نقش، مسند Unicode، ورفض OOD) |
| التوصيات والفصل بين العلاقات والتشابه | **`GET /recommend`** | `MusnadAiApiService.recommend` | **تم التعديل من `POST` إلى `GET`** والتحقق حياً بـ `doc_id` و`topic` |
| تفاصيل العنصر والمصادر والبيانات الوصفية | **`GET /documents/{doc_id}`** | `MusnadAiApiService.getDocument` + `showAiDocumentDetailSheet` | **أُضيف حديثاً** وتم التحقق حياً (`documented_direct`, `documented_inherited`, `provenance`, وHTTP 404) |
| البحث البصري التجريبي | `POST /image-match` (`multipart/form-data`) | `MusnadAiApiService.matchImage` | تم التحقق حياً (صورة أرشيف، صورة خارج الأرشيف، وملف تالف HTTP 400) |

---

## 2. الملفات المنشأة والمعدّلة

### تعديلات Dart (`lib/`)
- `lib/core/config/musnad_ai_config.dart` — إضافة `MUSNAD_AI_ENV` (`--dart-define`) بجانب `MUSNAD_AI_BASE_URL`، وتشديد التحقق `isValidHttpUrl` (يرفض `query` و`fragment`)، وتحديث `uploadTimeout` إلى `35s`. **صفر عناوين `localhost` ثابتة.**
- `lib/domain/entities/ai_models.dart` — إضافة `provenance` داخل `AiSearchHit`، و`inheritedFromTitleAr/En` داخل `AiCitation`، وحقول `fallbackErrorKind` و`fallbackErrorMessage` و`fallbackNotice`، وكياني `AiDocumentRelation` و`AiDocumentDetail`.
- `lib/domain/repositories/musnad_ai_repository.dart` — إضافة `getDocument(docId, {allowOfflineFallback})`.
- `lib/data/datasources/musnad_ai_api_service.dart` —
  - تحويل `recommend()` إلى **`GET /recommend`** بمعلمات استعلام (`doc_id`, `topic`, `lang`, `top_k`, `target_type`, `include_artifacts`).
  - إضافة **`getDocument(baseUrl, docId)`** المرتبط بـ `GET /documents/{doc_id}` مع ترميز المعرف (`Uri.encodeComponent`).
  - إضافة `isTimeout` إلى `AiNetworkException` وتمرير المهل الزمنية عبر constructor لتسهيل الاختبار الفعلي للمهلة.
- `lib/data/repositories/musnad_ai_repository_impl.dart` — تصنيف سبب التراجع المحلي (`not_configured`, `network`, `timeout`, `server`) وإظهار رسالة عربية/إنجليزية واضحة عند أي فشل مع عرض سجلات SQLite الحقيقية فقط (دون اختلاق درجات TF-IDF أو إجابات)، وتنفيذ `getDocument()`.
- `lib/features/ai_assistant/presentation/musnad_ai_controller.dart` — تحديث `connectionState` حياً حسب نتيجة كل طلب فعلي، وتمرير `fallbackNotice` إلى رسائل المحادثة، وتفريق أخطاء `Visual Search` (`not_configured`, `timeout`, `network`, `HTTP status`)، وإضافة `fetchDocumentDetail`.
- `lib/features/ai_assistant/presentation/widgets/ai_cards.dart` —
  - إضافة نافذة **`showAiDocumentDetailSheet`** لعرض `evidence_level` والاستشهادات المباشرة/الموروثة والبيانات الوصفية (`provenance`) والعلاقات الموثقة من `GET /documents/{doc_id}` مع زر فتح الملف المحلي الكامل في SQLite.
  - إضافة رابط **التوثيق والمصادر (API)** داخل `AiEntityResultCard`، وإظهار `citations` ورابط المصادر داخل `AiRecommendationCard`.
  - إضافة التحقق الفوري من الرابط وعرض تفاصيل `AiHealthStatus` أو آخر خطأ اتصال داخل `showAiConnectionSettingsSheet`.
- `lib/features/ai_assistant/screens/musnad_ai_chat_screen.dart` — عرض شريط تنبيه واضح عندما يكون الرد من وضع Offline أو نتيجة Timeout/انقطاع شبكة/خطأ خادم.
- `lib/features/ai_assistant/screens/musnad_ai_hub_screen.dart` — تحديث نص التنويه ليعكس وضع Phase 5 الفعلي (Offline-First + ربط FastAPI عند ضبط العنوان).
- `lib/features/ai_assistant/screens/visual_search_screen.dart` — إضافة زر **إعادة المحاولة** عند فشل الطلب، وربط رقائق العناصر المرتبطة بـ `showAiDocumentDetailSheet`.

### إعدادات Android والأمان
- `android/app/src/main/AndroidManifest.xml` — إضافة:
  - `<uses-permission android:name="android.permission.INTERNET"/>`
  - `<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>`
  - `android:networkSecurityConfig="@xml/network_security_config"`
- `android/app/src/main/res/xml/network_security_config.xml` — سياسة **Release/Production**: `cleartextTrafficPermitted="false"` (**HTTPS فقط**).
- `android/app/src/debug/res/xml/network_security_config.xml` — سياسة **Debug فقط**: `cleartextTrafficPermitted="true"` لتمكين اختبار HTTP مع خادم FastAPI المحلي على شبكة LAN أو المحاكي دون إضعاف نسخة الإنتاج.

### الاختبارات
- `test/musnad_ai_live_integration_test.dart` — حزمة تكامل حقيقية (**صفر HTTP Mocks**) تتصل بخادم `uvicorn` الحي عبر `MUSNAD_AI_BASE_URL` وتختبر أيضاً Timeout وانقطاع الشبكة الحقيقي عبر مقبس TCP حقيقي و`HttpServer` بطيء.
- `test/musnad_ai_ui_test.dart` — إضافة stub لدالة `getDocument` في `_FakeAiRepository`.

---

## 3. نتائج الاختبارات الفعلية (دون Mock)

- **`flutter analyze`:** `No issues found! (ran in 9.1s)` (`ANALYZE_EXIT=0`).
- **`flutter test -r expanded` مع خادم FastAPI حي (`uvicorn src.api:app`):** **`19 / 19` نجاح (`ALL_TESTS_EXIT=0`)**:

### أ) استجابات FastAPI الحية
- `GET /health` ← `v0.3.0`, `IR=true`, `Rec=true`, `Vision=true`, `generative_llm=false`.
- `POST /search` عربي (`ما أهمية معبد برّان؟`) ← `#1=site:1`, `score=0.3253`, `citations=2`, `isOfflineFallback=false`.
- `POST /search` إنجليزي (`What is the Kingdom of Saba?`) ← `#1=book:6`, `score=0.3347`, `isOfflineFallback=false`.
- `POST /search` رمز نقش (`FITZ-SAB-01`) ← `#1=inscription:4`, `score=0.98`.
- `POST /search` خط المسند (`𐩪𐩨𐩱`) ← `#1=inscription:5`, `score=0.98`.
- `POST /search` خارج النطاق (`ما هي عاصمة فرنسا؟`) ← `hasSufficientEvidence=false`, `oovRejected=true`, `results=[]`.
- `GET /recommend?doc_id=site:1&top_k=15` ← `total=12` (`linked=10`, `textOnly=2`), `isOfflineFallback=false`.
- `GET /recommend?topic=طريق اللبان&top_k=5` ← `total=5`, `top=article:3`.
- `GET /documents/site:1` ← `evidence_level=documented_direct`, `citations=2`, `relations=10`.
- `GET /documents/inscription:1` ← `evidence_level=documented_inherited`, `provenance=[type, code, current_location_ar, current_location_en, external_corpus_url, reading_limits_ar, reading_limits_en]`.
- `GET /documents/site:99999` ← **`HTTP 404` (`AiServerException`)**.
- `POST /image-match` (`barran-temple-01.webp`) ← `status=high_similarity_candidate`, `media_id=1`, `sim=1.0`, `linked=3`, `citations=3`, `isConfirmedIdentification=false`.
- `POST /image-match` (`logo.png`) ← `status=insufficient_evidence`, `topSim=0.5257 < 0.56`, `matches=[]`.
- `POST /image-match` (بايتات تالفة) ← **`HTTP 400` (`AiServerException`)**.

### ب) اختبارات انقطاع الشبكة والمهلة والوضع المحلي (TCP وSQLite حقيقيان)
- **عنوان غير مضبوط (`''`):** يبقى 100% محلياً، `search` يعيد نتائج SQLite الحقيقية (`fallbackErrorKind='not_configured'`, `similarityScore=0`)، `recommend(doc_id='site:1')` يعيد العلاقات الموثقة فقط، `getDocument` يعيد `null`، و`matchImage` يرمي `AiNotConfiguredException`.
- **منفذ مغلق (Network Drop / Refused):** `search` يتراجع بشفافية إلى SQLite (`fallbackErrorKind='network'`, `messageAr` تتضمن `تعذّر الوصول`)، `recommend` يوضح `انقطع الاتصال`، و`matchImage` يرمي `AiNetworkException(isTimeout=false)`.
- **خادم `HttpServer` بطيء (`1200ms` مقابل مهلة `250ms`):** `search` يتراجع بشفافية (`fallbackErrorKind='timeout'`, `messageAr` تتضمن `مهلة`)، `recommend` يوضح المهلة، و`matchImage` يرمي `AiNetworkException(isTimeout=true)`.

### ج) التحقق من Android Manifest والموارد
- `:app:processReleaseMainManifest`, `:app:processReleaseResources`, `:app:processDebugMainManifest`, `:app:processDebugResources` (`--offline --no-daemon` عبر Android Studio JBR) ← **`BUILD SUCCESSFUL in 51s`** (`136 actionable tasks: 29 executed, 107 up-to-date`).
- التحقق من الـ Merged Release Manifest أثبت وجود `android.permission.INTERNET` و`android.permission.ACCESS_NETWORK_STATE` و`android:networkSecurityConfig="@xml/network_security_config"`.

### د) التدقيق الأمني والمعماري
- **صفر `localhost` أو `127.0.0.1` أو `10.0.2.2` أو `192.168.*`** داخل `lib/`.
- **صفر `POST /recommend`** في `lib/` (الربط حصراً على `GET /recommend`).
- **صفر `Emojis`** داخل `lib/features/ai_assistant/`.
- **عدم تعديل** مشروع Laravel (`C:\xampp\htdocs\MUSNAD`) ولا محرك Python (`musnad_ai_engine/`).

---

## 4. قيد التحقق على جهاز Android فعلي أو Emulator (البند 7)

عند الفحص الفعلي لبيئة الجهاز المضيفة تبيّن ما يلي:
- `adb devices` ← **لا يوجد جهاز Android فعلي متصل حالياً**.
- `flutter emulators` ← **لا توجد محاكيات AVD مُنشأة**.
- لا يوجد ملف `system.img` داخل `%LOCALAPPDATA%\Android\Sdk\system-images`.
- خاصية المحاكاة العتادية في المعالج **`VirtualizationFirmwareEnabled = False`** (`Intel(R) Core(TM) i9-9880H`).

لذلك لم أتمكّن آلياً من تشغيل تطبيق Android داخل Emulator أو هاتف فعلي في هذه الجلسة، وتمت تغطية التكامل الفعلي غير المعتمد على Mock عبر عميل Flutter/Dart الحقيقي (`MusnadAiApiService` + `MusnadAiRepositoryImpl` + SQLite) أمام خادم `uvicorn` الحي.

### خطوات الاختبار الفعلي على هاتفك Android (على نفس شبكة Wi-Fi)
1. شغّل محرك Python على عنوان شبكة الواي فاي المحلية للجهاز (`<YOUR_LAN_IP>` مثالياً):
   ```powershell
   $env:PYTHONPATH = "musnad_ai_engine"
   musnad_ai_engine\.venv\Scripts\python.exe -m uvicorn src.api:app --host 0.0.0.0 --port 8000
   ```
2. شغّل التطبيق في وضع **Debug** مع تمرير عنوان البيئة (يسمح `debug/res/xml/network_security_config.xml` بـ HTTP للتجربة المحلية):
   ```powershell
   flutter run --dart-define=MUSNAD_AI_ENV=dev --dart-define=MUSNAD_AI_BASE_URL=http://<YOUR_LAN_IP>:8000
   ```
   (أو أدخل العنوان من نافذة **إعدادات الاتصال** داخل شاشة `MUSNAD AI` بعد فتح التطبيق على الهاتف).

---

## 5. ملاحظة ختامية

توقف التنفيذ عند نهاية **Phase 5** وفق طلبك؛ ولم تبدأ **Phase 6** ولا أي إجراءات نشر.
