# تقرير المرحلة الرابعة (Phase 4): واجهة MUSNAD AI في Flutter

> **نطاق المرحلة الرابعة:** تنفيذ **واجهات MUSNAD AI المتحفية الاحترافية** داخل تطبيق Flutter وتجهيز **طبقة الاتصال المستقلة (Models + Service + Repository + Controller)** المطابقة لعقود FastAPI في Phase 2/3، مع الحفاظ التام على وضع **Offline-First** ودون تعديل مشروع Laravel أو محرك Python، ودون بدء الربط السحابي الكامل الخاص بـ **Phase 5**.

---

## 1. الملفات المنشأة

### أ) الإعدادات وطبقة النطاق والبيانات (`core/`, `domain/`, `data/`)
- `lib/core/config/musnad_ai_config.dart` — إعدادات API حسب بيئة التشغيل عبر `--dart-define=MUSNAD_AI_BASE_URL=...` أو من نافذة الإعدادات المحلية (`app_preferences`). **لا يوجد أي عنوان `localhost` ثابت في كود الإنتاج.**
- `lib/domain/entities/ai_models.dart` — كيانات immutable مطابقة لعقود FastAPI (`AiHealthStatus`, `AiCitation`, `AiScoreBreakdown`, `AiSearchHit`, `AiSearchResponse`, `AiRecommendationItem`, `AiRecommendationResponse`, `AiImageLinkedEntity`, `AiImageMatchItem`, `AiImageMatchResponse`, `AiChatMessage`).
- `lib/domain/repositories/musnad_ai_repository.dart` — العقد التجريدي المفصول عن واجهات العرض.
- `lib/data/datasources/musnad_ai_api_service.dart` — عميل REST عبر `http` مهيأ لنقاط `/health`, `/search`, `/recommend`, `/image-match` (`multipart/form-data`) مع استثناءات مصنفة (`AiNotConfiguredException`, `AiNetworkException`, `AiServerException`).
- `lib/data/repositories/musnad_ai_repository_impl.dart` — يربط الخدمة بقاعدة البيانات المحلية **SQLite** فقط عند غياب الخادم/الاتصال (`isOfflineFallback: true`) دون اختلاق أي درجات TF-IDF أو إجابات تاريخية وهمية.

### ب) طبقة العرض والشاشات (`lib/features/ai_assistant/`)
- `presentation/musnad_ai_controller.dart` — إدارة حالة الجلسة **في الذاكرة فقط** (لا يتم تخزين المحادثات أو الصور الحساسة في SQLite دون حاجة).
- `presentation/widgets/musnad_ai_icons.dart` — أيقونات متجهة متحفية مخصصة عبر `CustomPaint` (**صفر Emojis**).
- `presentation/widgets/ai_cards.dart` — مكونات قابلة لإعادة الاستخدام:
  - `AiScientificDisclaimerBanner`
  - `AiConnectionStatusPill`
  - `AiEntityResultCard` (يفتح الملف التفصيلي الحقيقي داخل التطبيق)
  - `AiCitationListCard` (يميز بين الاستشهاد المباشر والموروث)
  - `AiRecommendationCard` (يعرض وسم `علاقة موثقة` أو `تشابه نصي فقط` مع القيمتين منفصلتين)
  - `showAiConnectionSettingsSheet`
- `screens/musnad_ai_hub_screen.dart` — الصفحة الرئيسية التحريرية لـ MUSNAD AI مع حقل الأسئلة، الاقتراحات الجاهزة، مدخل البحث البصري، التوصيات، وحالة الاتصال، وآخر العناصر المحفوظة أو أبرز المواقع من SQLite.
- `screens/musnad_ai_chat_screen.dart` — واجهة المحادثة المتحفية (RTL/LTR) تعرض رسائل المستخدم، الردود المنظمة، بطاقات المواقع/الحضارات، المراجع، الأسئلة المقترحة، الصور المرفقة، وحالات التحميل والخطأ وعدم كفاية الأدلة.
- `screens/visual_search_screen.dart` — شاشة البحث البصري: اختيار من الكاميرا أو المعرض عبر `image_picker`، **معاينة كاملة دون قصّ قبل الإرسال**، اختيار طريقة الاستخراج (`mobilenetv2_crop` الافتراضية / `mobilenetv2_pad` / `classical`)، شريط التشابه، التحذير العلمي الدائم، وحالة `insufficient_evidence`.
- `screens/ai_recommendations_screen.dart` — تفصل الشاشة بصرياً وبوضوح بين قسمين:
  1. **علاقات تاريخية وأرشيفية موثقة** (`is_historically_linked == true`)
  2. **تشابه نصي (TF-IDF) فقط** (`is_historically_linked == false`)

### ج) نقاط الدخول غير المدمّرة (التعديلات المحدودة)
- `pubspec.yaml` — إضافة `http: ^1.6.0` و`image_picker: ^1.2.3` (الموجودَين مسبقاً في الكاش المحلي).
- `lib/app.dart` — حقن `MusnadAiRepository` و`MusnadAiController` داخل `MultiProvider` دون تغيير الشاشات السابقة.
- `lib/features/shell/main_shell.dart` — إضافة زر أيقونة **MUSNAD AI** في الشريط العلوي وعنصر داخل القائمة الجانبية `Drawer` مع الإبقاء على التبويبات الـ 5 الأصلية كاملةً.
- `lib/features/home/home_screen.dart` — إضافة بطاقة تعريفية أنيقة `_MusnadAiPromoBand` تفتح المساعد دون حذف أي قسم قائم.

---

## 2. الالتزام بالهوية البصرية والأمان

- الألوان المعتمدة حرفياً من `MusnadColors`: `#8E3028`، `#F3EBDD`، `#C5A46D`، `#252923`، `#68765A`.
- دعم العربية **RTL** والإنجليزية **LTR** في جميع الشاشات والأزرار والمحاذاة المنطقية (`EdgeInsetsDirectional`, `PositionedDirectional`).
- صفر `WebView`، صفر `Emojis`، صفر خدمات مدفوعة، صفر تضمين لملفات Python داخل Flutter.
- صور المحادثة والبحث البصري تبقى مؤقتة في الذاكرة (`Uint8List`) ولا تُخزن تلقائياً على القرص.
- عند عدم ضبط عنوان خادم AI أو غياب الاتصال، يظل التطبيق يعمل بالكامل في **الوضع المحلي (`Offline Local Mode`)** دون رسائل خطأ تعيق التصفح.

---

## 3. نتائج الاختبارات والتحقق الفعلي

- `flutter pub get` ← نجح دون أخطاء (`PUB_GET_EXIT=0`، إضافة `http: ^1.6.0` و`image_picker: ^1.2.3`).
- `flutter analyze` ← `No issues found!` (`ANALYZE_EXIT=0`).
- `flutter test -r expanded` ← **نجاح `11 / 11` اختبارات (`TEST_EXIT=0`)**:
  - **6 اختبارات قاعدة البيانات والتطبيق الأساسية** (`test/musnad_database_test.dart`): أعداد السجلات، وجود الصور الـ 52، البحث العربي/الإنجليزي/المسند، العلاقات، المفضلة والعلامات، والتبديل RTL/LTR.
  - **5 اختبارات واجهة وتنقل Phase 4** (`test/musnad_ai_ui_test.dart`):
    1. عرض `MusnadAiHubScreen` بالعربية RTL والإنجليزية LTR.
    2. عرض النتائج والمراجع وحالة عدم كفاية الأدلة وحالة الخطأ في `MusnadAiChatScreen`.
    3. معاينة الصورة المحددة قبل الإرسال + عرض التحذير العلمي + حالة الأدلة البصرية غير الكافية + عرض المرشحين ودرجة التشابه (`89.0%`) في `VisualSearchScreen`.
    4. الفصل البصري الصريح بين العلاقات التاريخية الموثقة والتشابه النصي فقط في `AiRecommendationsScreen`.
    5. التنقل الفعلي الكامل: `MainShell` ← `MusnadAiHubScreen` ← `VisualSearchScreen` ← رجوع ← `AiRecommendationsScreen` ← رجوع ← `MusnadAiChatScreen`.
- **التحقق من تجميع Android/Gradle (`--offline --no-daemon` عبر Android Studio JBR):**
  - `:image_picker_android:compileReleaseKotlin` و`compileReleaseJavaWithJavac` و`:app:mergeReleaseAssets` و`:app:compileReleaseKotlin` و`:app:compileReleaseJavaWithJavac` ← **`BUILD SUCCESSFUL in 2m 29s`** (`GRADLE_RELEASE_COMPILE_EXIT=0`، `73 actionable tasks: 25 executed, 48 up-to-date`) دون المساس بملف `app-release.apk` السابق.
- **الإصلاحات المكتشفة والمُعالَجة أثناء التحقق:**
  1. تصحيح مسارات الاستيراد النسبية (`../../../` و`../../../../`) في `musnad_ai_controller.dart` و`musnad_ai_hub_screen.dart` و`ai_cards.dart` و`musnad_ai_icons.dart`، وإزالة استيراد `dart:typed_data` غير الضروري.
  2. إصلاح استثناء الرسم `BorderDirectional` مع `borderRadius` (`'borderRadius == null'`) في `AiScientificDisclaimerBanner` (`ai_cards.dart`) و`_MessageTile` (`musnad_ai_chat_screen.dart`) باستخدام `Border.all` + `Clip.antiAlias` + شريط جانبي اتجاهي داخل `IntrinsicHeight`.
  3. تخزين `Future` مؤقتاً داخل `State` في `musnad_ai_hub_screen.dart` و`ai_recommendations_screen.dart` لتجنب إعادة الاستعلام من SQLite عند كل `build` وإنهاء تحذيرات `Pending timers` في الاختبارات.
  4. إضافة التمرير التلقائي عند النقر على الأسئلة المقترحة أو أسئلة المتابعة داخل `musnad_ai_chat_screen.dart`.
- **التدقيق الأمني والمعماري:**
  - صفر عناوين `localhost` / `127.0.0.1` / `10.0.2.2` ثابتة في `lib/` (الذكر الوحيد في التعليقات التوثيقية ونص إرشادي داخل نافذة الإعدادات).
  - صفر `Emojis` في `lib/features/ai_assistant/`.
  - صفر `WebView` أو استعلامات SQL داخل `lib/features/` و`lib/presentation/`.
  - مشروع Laravel (`C:\xampp\htdocs\MUSNAD`) لم يُعدَّل (أحدث تعديل سابق بتاريخ `2026-12-29 00:25:21`).
  - محرك Python (`musnad_ai_engine/`) لم يُعدَّل خلال Phase 4 (أحدث تعديل بتاريخ `2026-12-29 10:35:34` من Phase 3).

---

## 4. القيود الحالية (قبل Phase 5)

1. **الربط الحي بالخادم (Phase 5):** طبقة `MusnadAiApiService` مكتملة ومهيأة للعقود الفعلية، لكن التطبيق يعمل افتراضياً دون عنوان خادم مُضبَط (`Offline Local Mode`)؛ وملف `android/app/src/main/AndroidManifest.xml` لا يزال **بدون إذن `INTERNET`** حفاظاً على طبيعة Offline-First. عند البدء بـ Phase 5 سيتم:
   - إضافة إذن `INTERNET` (وضبط `network_security_config` للبيئة التطويرية فقط إن لزم).
   - اختبار الربط الحي الفعلي بين Flutter و`uvicorn` عبر `--dart-define=MUSNAD_AI_BASE_URL=...` أو استضافة مناسبة.
   - تنفيذ اختبارات التكامل الكاملة End-to-End (AR/EN/Musnad/Image Upload/OOD/Offline Fallback).
2. **بناء `app-debug.apk` الكامل:** تعذّر إكماله محلياً لأن ملفات محرك Flutter بصيغة `debug` (`armeabi_v7a_debug`, `arm64_v8a_debug`, `x86_64_debug`) غير مخزّنة في كاش Gradle وتحتاج تنزيلاً بطيئاً، لذلك تم التحقق من خلو كود Android/Kotlin/Java والإضافات من الأخطاء عبر تجميع `release` بوضع `--offline` دون استبدال APK السابق.
3. **أذونات الكاميرا والمعرض الحقيقية على الجهاز:** الكود يلتقط أخطاء الأذونات أو المنصات غير المدعومة بلطف، لكن يجب التحقق الفعلي من فتح الكاميرا والمعرض على جهاز Android فعلي في Phase 5/6.
4. **الأيقونات المتجهة:** استُخدمت أيقونات `CustomPaint` متجهة (`musnad_ai_icons.dart`) بدلاً من إضافة حزمة `flutter_svg` لتفادي اعتماديات غير لازمة والحفاظ على خفة التطبيق.
