# مُسند | MUSNAD

> **MUSNAD | مُسند** — An offline-first Flutter application exploring ancient Yemeni civilizations, archaeological sites, inscriptions, and artifacts, with on-device AI capabilities.
>
> تطبيق **Flutter** يعمل بالكامل دون اتصال بالإنترنت لاستكشاف الحضارات اليمنية القديمة، والمواقع الأثرية، والنقوش المسندية، والقطع الأثرية، مع قدرات ذكاء اصطناعي محلية تعمل مباشرةً على الجهاز دون خادم أو API خارجي.

---

## العربية

### نبذة عن المشروع وأهدافه
**مُسند** تطبيق ثقافي وتاريخي هادئ وبسيط مخصص للمستخدم العادي، يقدّم محتوى اليمن القديم (مملكة سبأ، حضرموت، حمير، معين، قتبان، وأوسان) بتجربة قراءة وتصفح يومية مريحة وخالية من تعقيد لوحات التحكم أو الأنظمة الإدارية. يعمل التطبيق **Offline-First** دون أي حاجة للإنترنت أو خادم بعيد أو WebView، ودون أي أذونات شبكة (`INTERNET`) في نسخة Release.

### أهم الخصائص
- **تنقل مبسّط من 5 تبويبات (بدون قائمة جانبية):**
  1. **الرئيسية:** صورة مميزة، الحضارات اليمنية، مختارات القراءة، وروابط سريعة للخط المسند والمكتبة وخريطة المواقع.
  2. **استكشف:** تصفح سلس للحضارات، المواقع الأثرية (مع خريطة محلية وتصفية)، ومعرض القطع الأثرية دون قصّ للصور.
  3. **المساعد:** واجهة محادثة مباشرة هادئة (شريط كتابة ثابت + إرفاق صورة من المعرض أو الكاميرا) مع إجابات مقروءة وزر مختصر للمصادر.
  4. **المحفوظات:** حفظ المفضلة والعلامات والملاحظات محلياً في `SQLite`.
  5. **حسابي:** تبديل اللغة (**العربية RTL / English LTR**)، وتبديل المظهر (**فاتح Ivory / داكن Obsidian**)، والصفحات التعريفية.
- **مكتبة والخط المسند:** لوحة حروف مسندية تفاعلية (`29` حرفاً + فاصل كلمات بخط `Noto Sans Old South Arabian`)، ونقوش موثقة، ومكتبة مراجع مختارة.
- **عرض تدريجي للمحتوى:** تُعرض التفاصيل الأساسية بسلاسة وتُطوى التفاصيل الثانوية والمراجع (`ExpansionTile`) لتُفتح عند الطلب فقط.
- **ذكاء اصطناعي محلي بالكامل (100% On-Device):**
  - استرجاع نصوص مرتبط بالمصادر (`TF-IDF + Cosine Similarity`) باللغتين العربية والإنجليزية.
  - توصيات تفصل بين العلاقات الموثقة في قاعدة البيانات والتشابه النصي.
  - مطابقة بصرية تجريبية عبر **`ONNX Runtime Mobile` (`MobileNetV2-12 FP32`)** وموصّف كلاسيكي (`HSV + Sobel`).
  - **ملاحظة علمية صريحة:** لا يتضمن التطبيق نموذجاً لغوياً توليدياً (LLM)، ولا يدّعي إجراء محادثة توليدية حرة؛ والمطابقة البصرية تُعرض كمرشحات للمراجعة فقط وليست تحديداً أثرياً مؤكداً.

### التقنيات المستخدمة
- **تطبيق الموبايل:** `Flutter 3.44.1` · `Dart 3.12.1`
- **إدارة الحالة والتنقل:** `provider` + Flutter Material 3
- **قاعدة البيانات المحلية:** `sqflite` (`assets/database/musnad.db` — قراءة الأصول + حفظ المفضلة والعلامات والتفضيلات محلياً)
- **الذكاء الاصطناعي المحلي:** `flutter_onnxruntime 1.10.0` (`onnxruntime-android:1.28.0`) + `image 4.15.1` + محرك استرجاع وتوصية نقي بلغة `Dart`
- **الوسائط والروابط:** `image_picker` (اختيار/التقاط صورة للتحليل المحلي فقط) + `url_launcher` (لفتح الروابط المرجعية الخارجية عبر متصفح النظام)
- **المحرك المرجعي (للاختبار فقط):** `musnad_ai_engine/` (Python 3.12 — محفوظ كمرجع لاختبارات التكافؤ، ولا يحتاجه التطبيق أثناء التشغيل)

### هيكل المشروع
```text
musnad_app/
├── android/                     # إعدادات Android Gradle والمانيفست (بدون أذونات INTERNET في main)
├── assets/
│   ├── ai/                      # نموذج MobileNetV2-12 FP32 وفهارس TF-IDF ومتجهات الصور (14.42 MB)
│   ├── database/musnad.db       # قاعدة البيانات المحلية SQLite
│   ├── fonts/                   # الخطوط الرسمية (IBM Plex Sans Arabic, Inter, Newsreader, Old South Arabian)
│   └── images/                  # شعار مُسند + الأيقونة المخصصة + 52 صورة WebP (كاملة ومصغرة)
├── data_export/                 # ملفات JSON المستخرجة وتقارير التحقق
├── docs/                        # التوثيق والتقارير + برومت التوافق + بيئة التشغيل
├── lib/
│   ├── core/                    # الألوان، المظهر الفاتح/الداكن، الخطوط، الثوابت، الأدوات
│   ├── data/                    # مصادر SQLite والمستودع المحلي للذكاء الاصطناعي
│   ├── database/                # إدارة وفتح SQLite
│   ├── domain/                  # الكيانات وواجهات المستودعات
│   ├── features/                # الرئيسية، استكشف، الحضارات، المواقع، الآثار، المسند، المكتبة، المدونة، المحفوظات، حسابي، المساعد
│   ├── localization/            # العربية RTL والإنجليزية LTR ومتحكم المظهر
│   └── presentation/            # المكونات المشتركة والصفحات المساعدة
├── musnad_ai_engine/            # محرك Python المرجعي (اختبارات التكافؤ فقط — لا يُدرج في APK)
├── test/                        # اختبارات قاعدة البيانات، الواجهة، التكافؤ مع Python، والتقاط الشاشات
└── tools/                       # أدوات الاستخراج والتصدير
```

### متطلبات التشغيل
تم التحقق فعلياً من التشغيل والبناء بالبيئة التالية (راجع [docs/DEVELOPMENT_ENVIRONMENT.md](docs/DEVELOPMENT_ENVIRONMENT.md)):
- `Flutter 3.44.1` (stable) / `Dart 3.12.1` (قيد `sdk: ^3.12.1`)
- `Java 21` (`OpenJDK 21.0.4` — Android Studio JBR)
- `Android SDK` (`compileSdk 36`, `targetSdk 36`, `minSdk 24`, `build-tools 37.0.0`, `NDK 28.2.13676358`)
- `Gradle 9.1.0` · `AGP 9.0.1` · `Kotlin 2.3.20`
- *(اختياري لتشغيل اختبارات Python المرجعية فقط):* `Python 3.12.10`

### خطوات التشغيل
```bash
git clone https://github.com/adnanalqham/musnad_app.git
cd musnad_app
flutter pub get
flutter analyze
flutter test
flutter run
```
> ملاحظة: عند استخدام بيئة تطوير مختلفة الإصدارات، انسخ البرومت الموجود في [docs/UNIVERSAL_COMPATIBILITY_PROMPT.md](docs/UNIVERSAL_COMPATIBILITY_PROMPT.md) وأرسله إلى وكيل البرمجة لديك لتهيئة المشروع بأقل تغييرات آمنة.

### بناء نسخة Release APK
لا تُرفع ملفات APK داخل المستودع؛ لبنائها محلياً:
```bash
# النسخة الشاملة (arm64-v8a + armeabi-v7a + x86_64)
flutter build apk --release

# نسخة arm64-v8a الأخف للهواتف الحديثة
flutter build apk --release --split-per-abi --target-platform android-arm64
```
المخرجات:
- `build/app/outputs/flutter-apk/app-release.apk`
- `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`

### طريقة عمل الذكاء الاصطناعي المحلي دون خادم
عند فتح تبويب **المساعد** لأول مرة:
1. تُفكّ ملفات `assets/ai/tfidf_index.json.gz` و`corpus_documents.json.gz` و`relationship_graph.json` مرة واحدة في خلفية `Isolate.run` وتُخزن في الذاكرة.
2. الأسئلة النصية تمر بمحرك `Dart` المحلي (`lib/features/ai_assistant/engine/`) لاسترجاع أقرب السجلات الموثقة ومصادرها دون أي اتصال شبكي.
3. عند إرفاق صورة، تُجهّز الصورة محلياً عبر `image` داخل `Isolate.run` ثم تُمرر إلى جلسة `ONNX Runtime Mobile` (`assets/ai/mobilenetv2-12-embed.onnx` FP32) وتُقارن بمتجهات `assets/ai/image_index.bin`.
4. لا يلزم تشغيل Python أو FastAPI أو أي خادم خارجي.

### المشكلات الشائعة وحلولها
| المشكلة | الحل |
|---|---|
| `JAVA_HOME` يشير إلى Java 8 أو إصدار قديم | اضبط `JAVA_HOME` إلى Android Studio JBR (`Java 21`) قبل تشغيل Gradle. |
| تحذير `flutter_onnxruntime` حول `KGP` | تحذير غير معطِّل حالياً في الإصدار `1.10.0`؛ راجع تحديثات الحزمة لاحقاً. |
| `flutter build apk --debug` بطيء أو عالق بلا إنترنت | استخدم `--release` إذا لم تكن ملفات محرك Debug مخزنة محلياً، أو اسمح بتنزيلها عند توفر الاتصال. |
| تعارض إصدارات Flutter / Dart / Gradle | راجع [docs/DEVELOPMENT_ENVIRONMENT.md](docs/DEVELOPMENT_ENVIRONMENT.md) واستخدم [docs/UNIVERSAL_COMPATIBILITY_PROMPT.md](docs/UNIVERSAL_COMPATIBILITY_PROMPT.md). |
| خطأ `local.properties` بعد الاستنساخ | أنشئه عبر تشغيل `flutter pub get` أو أضف مسار `sdk.dir` و`flutter.sdk` لجهازك. |

---

## English

### Overview & Goals
**MUSNAD | مُسند** is a calm, consumer-friendly, offline-first Flutter application introducing ancient Yemeni civilizations (Saba, Hadramawt, Himyar, Ma'in, Qataban, and Awsan), archaeological sites, inscriptions, artifacts, and curated references. It runs completely offline with **no WebView, no remote backend, and no `INTERNET` permission** in release builds.

### Key Features
- **Simple 5-Tab Bottom Navigation (No Drawer):**
  1. **Home:** Featured spotlight photo, ancient kingdoms strip, selected reads, and calm links to Musnad Script, Library, and Sites Map.
  2. **Explore:** Simplified browsing across **Kingdoms**, **Sites** (with offline map toggle & filters), and uncropped **Artifacts**.
  3. **Assistant:** Direct ChatGPT/Gemini-style conversational interface with fixed bottom composer, inline photo attach (gallery/camera), readable answers, and tappable source sheets.
  4. **Saved:** Local SQLite favorites, tagged bookmarks, and notes.
  5. **Account:** Real **Arabic (RTL) / English (LTR)** switch, real **Light (Ivory) / Dark (Obsidian)** theme toggle persisted locally, and editorial policy pages.
- **Musnad Script & Library:** Interactive 29-letter (+ word divider) Old South Arabian keyboard (`Noto Sans Old South Arabian`), cataloged inscriptions, and reference books.
- **Progressive Disclosure:** Secondary details and citations are collapsed by default (`ExpansionTile`) so screens remain clean and readable.
- **100% On-Device AI:**
  - Dual-language statistical retrieval (`TF-IDF + Cosine Similarity`) and relationship-graph recommendations ported to pure Dart.
  - Experimental visual matching via **`ONNX Runtime Mobile` (`MobileNetV2-12 FP32`)** and a classical `HSV + Sobel` descriptor.
  - **Scientific honesty:** No generative LLM is bundled or claimed. Visual similarity results are technical candidates for review, never confirmed archaeological identifications.

### Tech Stack
- `Flutter 3.44.1` · `Dart 3.12.1`
- `provider` · Material 3 adaptive Light/Dark theme
- `sqflite` (offline `assets/database/musnad.db`)
- `flutter_onnxruntime 1.10.0` (`onnxruntime-android:1.28.0`) + `image 4.15.1`
- `image_picker` (local photo input) · `url_launcher` (opens external reference links in the system browser)
- `musnad_ai_engine/` (Python `3.12.10` reference oracle kept only for parity tests; not bundled in the app)

### Getting Started
```bash
git clone https://github.com/adnanalqham/musnad_app.git
cd musnad_app
flutter pub get
flutter analyze
flutter test
flutter run
```

### Building Release APKs
APKs are excluded from Git source control (publish them via GitHub Releases instead):
```bash
# Universal APK (arm64-v8a, armeabi-v7a, x86_64)
flutter build apk --release

# Lightweight arm64-v8a APK
flutter build apk --release --split-per-abi --target-platform android-arm64
```

### Adapting to Different Flutter / Dart / Android Toolchains
- Verified versions and constraints are recorded in [docs/DEVELOPMENT_ENVIRONMENT.md](docs/DEVELOPMENT_ENVIRONMENT.md).
- To adapt this project safely on another machine or newer/older SDKs, copy the bilingual prompt in [docs/UNIVERSAL_COMPATIBILITY_PROMPT.md](docs/UNIVERSAL_COMPATIBILITY_PROMPT.md) into your AI coding agent (Claude Code, Codex, Gemini, Antigravity, etc.).

### How On-Device AI Works (No API / No Server)
- All AI assets reside in `assets/ai/` (`14.42 MB` total, including `mobilenetv2-12-embed.onnx` FP32 `13.32 MB`).
- Text indexes load once in a background `Isolate.run` and are reused across queries.
- Attached images are validated (`JPEG/PNG/WebP`, `<=10 MB`), preprocessed inside `Isolate.run`, embedded via `ONNX Runtime Mobile`, and matched against `assets/ai/image_index.bin`.
- No Python server, FastAPI host, API key, or network call is required.

### Common Issues & Fixes
- **Old `JAVA_HOME` (e.g., Java 8):** Point `JAVA_HOME` to Android Studio's JBR (`Java 21`).
- **KGP warning from `flutter_onnxruntime 1.10.0`:** Non-fatal warning with AGP 9 / Flutter 3.44; monitor plugin updates before upgrading Flutter major versions.
- **Missing `local.properties` after clone:** Run `flutter pub get` or set `sdk.dir` and `flutter.sdk` for your machine.
- **No physical device/emulator attached:** Widget tests and local parity tests run without hardware (`flutter test`).

### Related Reports
- [docs/DEVELOPMENT_ENVIRONMENT.md](docs/DEVELOPMENT_ENVIRONMENT.md)
- [docs/UNIVERSAL_COMPATIBILITY_PROMPT.md](docs/UNIVERSAL_COMPATIBILITY_PROMPT.md)
- [docs/ON_DEVICE_AI_MIGRATION_REPORT.md](docs/ON_DEVICE_AI_MIGRATION_REPORT.md)
- [docs/MUSNAD_UI_UX_REDESIGN_REPORT.md](docs/MUSNAD_UI_UX_REDESIGN_REPORT.md)
- [docs/DATA_EXTRACTION_REPORT.md](docs/DATA_EXTRACTION_REPORT.md)
