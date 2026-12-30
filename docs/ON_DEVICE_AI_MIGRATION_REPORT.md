# MUSNAD AI — On-Device Migration Report

**تاريخ الإنجاز:** 2026-12-29  
**النطاق:** تحويل وحدة **MUSNAD AI** من معمارية الخادم (`FastAPI / Python`) إلى تشغيل **محلي بالكامل على الجهاز (100% On-Device / Zero-Server)** مع الإبقاء على محرك Python (`musnad_ai_engine/`) دون أي تعديل كمرجع لاختبارات التكافؤ، ودون تعديل مشروع Laravel الأصلي (`C:\xampp\htdocs\MUSNAD`) أو قاعدة MariaDB `musnad`.

> **إقرار علمي صريح:** لا يتضمن التطبيق أي نموذج لغوي توليدي (Generative LLM) محلياً، ولا يدّعي إجراء محادثة توليدية حقيقية. تعمل الوحدة على **استرجاع إحصائي مرتبط بالمصادر (`TF-IDF + Cosine Similarity`)**، و**توصيات تفصل بين العلاقات الموثقة في قاعدة البيانات والتشابه النصي**، و**مطابقة بصرية تجريبية (`MobileNetV2-12 FP32` عبر `ONNX Runtime Mobile` + موصّف كلاسيكي `HSV+Sobel`)** تُعرض كنتائج مرشحة غير مؤكدة أثرياً.

---

## 1. ملخص القرارات المعمارية المنفذة

1. **نموذج الرؤية:** `mobilenetv2-12-embed.onnx` **FP32** الأصلي (`13,964,444 B` / `13.32 MB`) عبر `flutter_onnxruntime: ^1.10.0` (`com.microsoft.onnxruntime:onnxruntime-android:1.28.0`) — **دون تكميم INT8**.
2. **حِزم التثبيت (APKs):**
   - **النسخة الأساسية الشاملة (Universal):** `build/app/outputs/flutter-apk/musnad-universal-release.apk` (`153.48 MB` — تشمل `arm64-v8a`, `armeabi-v7a`, `x86_64`).
   - **نسخة `arm64-v8a` الأخف للهواتف الحديثة:** `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` (`64.29 MB` — زيادة قدرها `+6.82 MB` فقط مقارنةً بنسخة ما قبل النقل `57.47 MB`).
3. **إزالة أذونات الشبكة:** تمت إزالة `android.permission.INTERNET` و`android.permission.ACCESS_NETWORK_STATE` و`android:networkSecurityConfig` من `android/app/src/main/AndroidManifest.xml` وحذف ملفَي `network_security_config.xml` بعد التحقق من أن `url_launcher` يفتح الروابط الخارجية عبر متصفح النظام ولا يحتاج إذن الشبكة.
4. **تخزين الأصول خارج SQLite:** بقيت قاعدة `assets/database/musnad.db` (`712,704 B`) دون أي تغيير أو إدخال أوزان/فهارس بداخلها. وُضعت ملفات الذكاء الاصطناعي في `assets/ai/`.
5. **تحميل لمرة واحدة وعزل المعالجة الثقيلة:** تُفكّ الملفات المضغوطة (`gzip`) وتُحلّل ملفات JSON ومصفوفة الصور وتُجهَّز الصور (`package:image`) داخل `Isolate.run` خارج خيط الواجهة، مع تخزين الفهرس وجلسة ONNX مؤقتاً وإعادة استخدامهما عبر جميع الطلبات.
6. **تحرير الموارد:** تُستدعى `dispose()` على كل من `OrtValue` المدخل والمخرج داخل `finally` بعد كل استدلال بصري.
7. **الإبقاء على المرجع:** لم يُعدَّل أي ملف داخل `musnad_ai_engine/` أو `C:\xampp\htdocs\MUSNAD`.

---

## 2. الأصول المصدرة إلى `assets/ai/`

تم التصدير قراءةً فقط عبر `tools/export_on_device_ai_assets.py` بإجمالي **`15,119,744 B` (`14.42 MB`)**:

| الملف | الحجم (Bytes) | الوظيفة |
|---|---:|---|
| `mobilenetv2-12-embed.onnx` | `13,964,444` | نموذج `MobileNetV2-12` FP32 (الطبقة `'472'` → متجه `1280-D`) |
| `tfidf_index.json.gz` | `733,092` | فهرس TF-IDF ثنائي اللغة (`ar_word 67×6366`, `ar_char_wb 67×14893`, `en_word 67×5086`, `en_char_wb 67×12954`) |
| `image_index.bin` | `306,176` | متجهات الأرشيف المسبقة `float32_le` (`mobilenetv2_crop 26×1280`, `mobilenetv2_pad 26×1280`, `classical 26×384`) |
| `corpus_documents.json.gz` | `49,041` | 67 مستنداً موثقاً باللغتين مع الاستشهادات والبيانات الوصفية |
| `image_catalog.json` | `46,078` | بيانات 26 لوحة موثقة وروابطها ومعلومات الترخيص والمصدر |
| `relationship_graph.json` | `18,805` | 208 علاقة موثقة بين 66 عقدة في قاعدة البيانات |
| `image_thresholds.json` | `2,108` | العتبات المعايرة من Phase 3 ومخطط الإزاحات والبيانات الوصفية |

---

## 3. الملفات الجديدة والمحدّثة

### محرك Dart المحلي (`lib/features/ai_assistant/engine/`)
- `text_preprocessing.dart` — معالجة النصوص العربية والإنجليزية وحماية رموز النقوش وأحرف المسند (`U+10A60–U+10A7F`).
- `tfidf_index.dart` — تمثيل المصفوفات المتناثرة `sublinear_tf` و`char_wb` وتطبيع `L2`.
- `source_retrieval.dart` — استخراج المقتطفات وحل الاستشهادات المباشرة والموروثة والبيانات الوصفية وبناء تفاصيل السجل محلياً.
- `similarity_search_engine.dart` — الاسترجاع الهجين (`0.65 word + 0.35 char_wb` + أولوية العنوان + تخفيف تحيز القطع الأثرية + حارس `OOV`).
- `recommendation_engine.dart` — فصل صريح بين العلاقات الموثقة والتشابه النصي `TF-IDF`.
- `image_preprocessor.dart` — التحقق من الصيغة (`JPEG/PNG/WebP`) والحجم (`≤10 MB`) وتصحيح اتجاه EXIF وتنفيذ `center_crop` و`aspect_pad` وتحويل `HWC→NCHW` (`[1,3,224,224]`).
- `classical_descriptor.dart` — موصّف كلاسيكي نقي بـ Dart (`HSV 16×4×4` + `4×4 Sobel 8-bin` = `384-D`).
- `on_device_image_matcher.dart` — إدارة جلسة `flutter_onnxruntime` ومقارنة Cosine مع مصفوفة `image_index.bin` وعتبات Phase 3 (`crop: 0.56/0.70`, `pad: 0.63/0.75`, `classical: 0.76/0.86`).
- `musnad_local_ai_engine.dart` — واجهة موحدة (Singleton) لتحميل الفهارس لمرة واحدة وتشغيل الاستعلامات.

### التكامل وتنظيف تجربة المستخدم
- أُضيف `lib/data/repositories/musnad_ai_on_device_repository.dart` ورُبط في `lib/app.dart`.
- أُزيلت: `lib/data/datasources/musnad_ai_api_service.dart`، `lib/data/repositories/musnad_ai_repository_impl.dart`، `test/musnad_ai_live_integration_test.dart`، وملفَا `network_security_config.xml`.
- أُزيلت الاعتمادية المباشرة `http` من `pubspec.yaml` (تحوّلت إلى اعتمادية متعدية ضمن شجرة الحزم فقط دون أي استيراد لها في `lib/`).
- حُذفت إعدادات الخادم وأيقونة `tune` وحقول `MUSNAD_AI_BASE_URL` ورسائل "يتطلب خادم FastAPI" من شاشات `MUSNAD AI` و`SettingsScreen`، واستُبدلت بمؤشر هادئ: **«يعمل محلياً على جهازك دون إنترنت»**.
- أُصلح تجاوز `3.0px` ظهر على شاشة `360×800` في ترويسة `AiCitationListCard` داخل `ai_cards.dart` بإضافة `Expanded`.

---

## 4. نتائج اختبارات التكافؤ (Dart مقابل Python)

### أ. استرجاع النصوص والتوصيات (`test/musnad_text_parity_test.dart` مقابل `phase2_evaluation_results.json`)

تم التشغيل على جميع الاستعلامات المرجعية في `musnad_ai_engine/tests/evaluation_dataset.json` (بـ `minScore: 0.01` لمطابقة `evaluate_phase2.py`):

| المقياس | Python (المرجع) | Dart (المحلي) | الفرق |
|---|---:|---:|---:|
| `Precision@1` (21 استعلاماً) | `0.9524` | `0.9524` | `0.0000` |
| `Precision@3` | `0.7143` | `0.7143` | `0.0000` |
| `Precision@5` | `0.5143` | `0.5143` | `0.0000` |
| `Recall@3` | `0.6913` | `0.6913` | `0.0000` |
| `Recall@5` | `0.7952` | `0.7952` | `0.0000` |
| `MRR` | `0.9762` | `0.9762` | `0.0000` |
| رفض خارج النطاق (`OOD`) | `8 / 8` | `8 / 8` | تطابق تام |
| تطابق `top-5` و`top_score` | 21/21 | 21/21 | فرق `0.0000` |
| تطابق التوصيات (`REC-01..04`) | 4/4 | 4/4 | فرق `< 0.002` |

### ب. تجهيز الصور والمتجهات البصرية (`test/musnad_visual_parity_test.dart` + `onnxruntime` CPU)

تُمرّر التنسورات الفعلية الناتجة من **Dart (`image_preprocessor.dart`)** مباشرةً إلى نموذج `mobilenetv2-12-embed.onnx` في Python لمقارنتها بتنسورات ومتجهات **Python/Pillow**:

| الصورة | `crop` متوسط فرق التنسور | `crop` تشابه المتجه (Dart↔Py) | `crop` أعلى نتيجة | `pad` تشابه المتجه (Dart↔Py) | `classical` تشابه (Dart↔Py) | `classical` أعلى نتيجة |
|---|---:|---:|---|---:|---:|---|
| `barran-temple-01.webp` | `0.00128` | `0.999946` | `barran-temple-01.webp` (`0.9999`) | `0.999937` | `0.999936` | `barran-temple-01.webp` (`0.9999`) |
| `barran-temple-03.webp` | `0.00171` | `0.999873` | `barran-temple-03.webp` (`0.9999`) | `0.999935` | `0.999896` | `barran-temple-03.webp` (`0.9999`) |
| `fitzwilliam-sabaean-stone.webp` | `0.00183` | `0.999924` | `fitzwilliam-sabaean-stone.webp` (`0.9999`) | `0.999927` | `0.999978` | `fitzwilliam-sabaean-stone.webp` (`1.0000`) |
| `met-bronze-bull-standing.webp` | `0.00107` | `0.999926` | `met-bronze-bull-standing.webp` (`0.9999`) | `0.999897` | `0.999296` | `met-bronze-bull-standing.webp` (`0.9993`) |
| `logo.png` (**خارج النطاق OOD**) | `0.00000` | `1.000000` | مرفوض (`0.5257 < 0.56`) | `0.999984` (مرفوض `0.5287 < 0.63`) | `0.999955` | مرفوض (`0.5578 < 0.76`) |

الفرق الطفيف (`~0.001` في WebP، و`0.00000` في PNG) ناتج فقط عن فروق تقريب فك ترميز WebP بـ 1-LSB بين مفكّك `package:image` ومفكّك `libwebp` في Pillow، مع تطابق تام في الترتيب واتخاذ قرار الرفض.

---

## 5. التحليل الساكن واختبارات Flutter

- `flutter analyze`: **`No issues found!`** (بما في ذلك بعد إصلاح `ai_cards.dart`).
- التدقيق الساكن: صفر مطابقات لـ `package:http`، `showAiConnectionSettingsSheet`، `MusnadAiConnectionState`، `MUSNAD_AI_BASE_URL`، `localhost`، `127.0.0.1`، `Drawer(`.
- `android/app/src/main/AndroidManifest.xml`: صفر أذونات `INTERNET` / `ACCESS_NETWORK_STATE` / `networkSecurityConfig`.
- `flutter test -r expanded`:
  - `musnad_database_test.dart`: نجاح كامل.
  - `musnad_ai_ui_test.dart`: نجاح كامل (RTL/LTR، نتائج واستشهادات، عدم كفاية الأدلة، الخطأ، التنقل).
  - `musnad_text_parity_test.dart`: `5/5` ناجحة.
  - `musnad_visual_parity_test.dart`: `4/4` ناجحة (تخطيط الفهرس، رفض الملفات الفارغة/التالفة/الضخمة/SVG، المطابقة الكلاسيكية، رفض `logo.png`).
  - `musnad_redesign_audit_test.dart`: `3/3` ناجحة بعد إصلاح `AiCitationListCard` (دون `Drawer` ودون أي `Overflow` على شاشة `360×800` بالعربية RTL والإنجليزية LTR).

---

## 6. فحص ملفَي APK النهائيين

| البند | `musnad-universal-release.apk` | `app-arm64-v8a-release.apk` |
|---|---:|---:|
| الحجم بالبايت | `160,932,179` | `67,414,502` |
| الحجم بالميجابايت | `153.48 MB` | `64.29 MB` |
| SHA-256 | `14B23D86A7735EEE78717D8C10CC160095A0F3ABFB8BFE5D27E12D08FFB5D97C` | `DC69EEF6C7500963239B4E4A442C5234BEC8501E9B123D287BD16105B3B2524B` |
| عدد الملفات / التلف | `153` / `null` | `143` / `null` |
| المعماريات (`lib/`) | `arm64-v8a`, `armeabi-v7a`, `x86_64` | `arm64-v8a` |
| مكتبة `libonnxruntime.so` | موجودة في جميع الـ 3 ABIs | `28,637,280 B` (+ JNI `83,224 B`) |
| ملفات `assets/ai/` (7 ملفات) | مطابقة بالكامل (`15,119,744 B`) | مطابقة بالكامل (`15,119,744 B`) |
| `musnad.db` / صور WebP / خطوط TTF | `712,704 B` / `52` / `7` | `712,704 B` / `52` / `7` |
| `musnad_ai_mark.svg` | موجود | موجود |
| `network_security_config` | **غير موجود (`false`)** | **غير موجود (`false`)** |
| أذونات `aapt2 dump permissions` | `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` فقط (صفر `INTERNET`) | `DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION` فقط (صفر `INTERNET`) |
| `apksigner verify --min-sdk-version 24` | ناجح (`EXIT=0`) | ناجح (`EXIT=0`) |

---

## 7. القيود والملاحظات الصريحة

1. **التحقق على عتاد Android فعلي:** لا يوجد هاتف Android متصل أو محاكي AVD متاح في بيئة البناء الحالية (`VirtualizationFirmwareEnabled = False`). لذلك تم التحقق من تكافؤ الخوارزميات والتنسورات بـ `onnxruntime` على المعالج المركزي وتكامل `libonnxruntime.so` وتوقيع الحزم، بينما تبقى **قياسات زمن الاستدلال الفعلي واستهلاك الذاكرة على هاتف حقيقي** (خصوصاً عند أول تشغيل لجلسة MobileNetV2-12) مطلوبة بعد تثبيت APK.
2. **تحذير KGP المستقبلي:** أظهر بناء Gradle تحذيراً غير معطِّل بأن الحزمة `flutter_onnxruntime 1.10.0` لا تزال تطبّق `kotlin-android` صراحةً (قد تتطلب ترقية لاحقاً مع إصدارات Flutter الأحدث).
3. **الروابط المرجعية الخارجية:** زر فتح الرابط المرجعي الخارجي يرسل نية (`Intent`) إلى متصفح النظام فقط؛ التطبيق نفسه لا يُجري أي اتصال شبكي.
4. **غياب النموذج اللغوي التوليدي:** البحث والمحادثة يقومان باسترجاع موثّق مرتبط بالمصادر (`TF-IDF + Cosine`) وليس بتوليد نصوص حرة عبر LLM.

---

## 8. الخطوة التالية المتوقفة عند المراجعة

توقف التنفيذ عند اكتمال النقل والاختبارات وتجهيز ملفَي APK والتقرير بانتظار مراجعتك. **لم تبدأ Phase 6 أو أي عملية نشر.**
