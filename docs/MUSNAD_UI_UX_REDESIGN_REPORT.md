# تقرير إعادة التصميم الشامل لتطبيق MUSNAD (Mobile-Native UI/UX Redesign)

> **الهدف:** تحويل **MUSNAD** من واجهة تبدو كصفحة ويب مصغّرة إلى **تطبيق Mobile-Native متحفي وأكاديمي متكامل**، مبني وفق قواعد مهارة `.agents/skills/design-taste-frontend` (`SKILL.md`, `references/cards.md`, `references/icons.md`)، دون حذف أي ميزة أو بيانات ودون تعديل SQLite أو محرك Python أو مشروع Laravel. **لم تبدأ Phase 6 أو النشر.**

---

## 1. تطبيق مهارة `design-taste-frontend`

بعد قراءة `SKILL.md` وملفَي المرجع `cards.md` و`icons.md`، طُبّقت القواعد التالية فعلياً:
- **المحتوى مباشرةً على السطح (Open Repeats):** التخلص من تكديس `Card` داخل `Card` و`Border.all` المتكررة حول كل صف أو نتيجة بحث أو مصدر.
- **مستوى تجميع واحد فقط عند الحاجة:** لا توجد ثلاثة مستويات متداخلة من الصناديق أو الأنماط.
- **توحيد الأيقونات:** رسم أحادي اللون بسمك واحد (`1.75px` على شبكة `24×24`)، مع **صفر Emojis** و**صفر نجوم AI جاهزة** و**صفر روبوتات**.
- **الهدوء البصري والطباعة:** مساحات تنفس حقيقية، خطوط عربية وإنجليزية مدمجة مسبقاً (`IBMPlexSansArabic`, `Inter`, `Newsreader`, `NotoSansOldSouthArabian`)، وألوان العلامة الحقيقية دون تدرجات عشوائية أو ظلال ثقيلة أو نيون.
- **إعادة التركيب للهاتف:** نقل مرشحات الويب (`DropdownButtonFormField`) إلى **`ModalBottomSheet` أصلية** برأس وتذييل مثبتين ليبقى زر **«تطبيق»** دائماً في متناول الإبهام.

---

## 2. نظام التصميم الموحّد (Unified Mobile Design System)

- **الملفات الجديدة:**
  - `lib/core/theme/musnad_design.dart` — ثوابت `MusnadSpace` (`4..32`، هامش الشاشة `20dp`، حد أدنى للمس `48dp`)، `MusnadRadius` (`sm: 8`, `md: 12`, `lg: 16`, `xl: 22`, `pill: 999` + دالة `nested`)، و`MusnadMotion` (`Cubic(0.22, 1, 0.36, 1)`).
  - `lib/presentation/widgets/musnad_primitives.dart` — مكونات موبايل أصلية موحدة:
    - `MusnadSheetHandle`
    - `MusnadSpecRow` (صف مواصفات بأسلوب لوحات المتاحف بخط شعري رفيع)
    - `MusnadListRow` (صف قائمة مفتوح دون صندوق محيط)
    - `MusnadSearchField` (حقل بحث كبسولي أنيق للموبايل)
    - `MusnadFilterButton` (زر تصفية دائري بعدّاد المرشحات النشطة)
    - `MusnadInlineNotice` (تنبيه هادئ بشريط جانبي اتجاهي دون إطارات مزدوجة)
    - `showMusnadBottomSheet`
- **تحديث `lib/core/theme/musnad_theme.dart`:** تحديث `AppBarTheme` و`NavigationBarThemeData` (`height: 66` ومؤشر كبسولي خفيف)، `TabBarThemeData`، `ChipThemeData` (كبسولية)، و`BottomSheetThemeData` / `DialogThemeData` (`radius: 22`).
- **الألوان المعتمدة حرفياً:** `#8E3028` (الأحمر السبئي)، `#F3EBDD` (العاجي)، `#C5A46D` (الذهبي العتيق)، `#252923` (الفحمي)، `#68765A` (الزيتوني).

---

## 3. إلغاء القائمة الجانبية (`Drawer`) وتنظيم التنقل

- **تمت إزالة `Drawer` و`_MusnadDrawer` بالكامل** من `lib/features/shell/main_shell.dart`.
- **شريط التنقل السفلي (`NavigationBar`)** هو وسيلة التنقل الأساسية الوحيدة (5 وجهات دون تكرار): `الرئيسية` · `استكشف` · `المسند` · `المكتبة` · `المحفوظات`.
- **شاشة جديدة:** `lib/features/settings/settings_screen.dart` (**الإعدادات والأرشيف**)، يُفتح من أيقونة الترس في `المحفوظات` (أو رابط الخاتمة في `الرئيسية`)، ويضم:
  - ملخص أعداد الأرشيف الحقيقية من SQLite (`حضارات`، `مواقع`، `صور موثقة`، `نقوش`، `كتب`، `مقالات`).
  - مبدّل اللغة (`عر` / `EN`) الأصلي.
  - إعدادات اتصال خادم `MUSNAD AI` وحالته الحية.
  - جميع الصفحات التعريفية والمنهجية والسياسات الـ 6 التي كانت داخل القائمة الجانبية.
- **تبسيط شريط `AppBar`:** على `الرئيسية` فقط يظهر شعار مُسند + أيقونة `MUSNAD AI` الجديدة + البحث + `EN`، بينما تظهر أيقونة البحث فقط في `استكشف`/`المسند`/`المكتبة` وأيقونة الإعدادات في `المحفوظات`.

---

## 4. الأيقونة المخصصة الجديدة لـ MUSNAD AI (SVG)

- **الملف القانوني:** `assets/images/brand/musnad_ai_mark.svg` (`viewBox="0 0 24 24"`, `stroke-width="1.75"`, `stroke="currentColor"`, `round` caps/joins).
- **التكوين الهندسي:** مستوحى مباشرةً من شعار مُسند الأصلي (`logo.png`) عبر 4 خطوط نظيفة فقط:
  1. قوس معبد دائري مفتوح يحيط بالشعار.
  2. قاعدة/مِدرج سبئي (`Plinth`).
  3. بوابة قدس متناظرة مستلهمة من حرف المسند `𐩨` (الباء).
  4. ختم معيّن منحوت أعلى البوابة يرمز للبصيرة والتوثيق دون أي نجوم AI أو وجوه روبوتات.
- **التمثيل في Flutter:** عُكست نفس الإحداثيات تماماً داخل `MusnadAiEmblemIcon` مع أيقونة مرافقة `VisualScanVectorIcon` بنفس السماكة والنسب (`lib/features/ai_assistant/presentation/widgets/musnad_ai_icons.dart`) دون إضافة اعتمادية `flutter_svg`.
- **المراجعة البصرية:** تم توليد ومراجعة 6 خيارات (`A`–`F`) بقياسات `20/24/36/72px` على خلفيتين (السبجي `#181B16` والعاجي `#F3EBDD`) واختيار `F` بعد التحقق من وضوحه التام عند `20–24px` وعدم تشابهه مع أسهم أو رموز بيانية.

---

## 5. ملخص إعادة تصميم جميع الشاشات

| الشاشة | أبرز التحسينات المنفّذة |
|---|---|
| `HomeScreen` | واجهة افتتاحية سبجية مريحة، مدخل هادئ واحد لـ `MUSNAD AI` بالختم الجديد، عرض الحضارات كبوسترات مفتوحة دون إطارات مزدوجة، شريط حروف مسند أفقي رحب، رف كتب مفتوح، وقائمة مقالات بخطوط شعرية |
| `ExploreHubScreen` | شريط تبويبات علوي مدمج بسلاسة مع خلفية `ivory`، وتمرير `TabController` بشكل سليم |
| `CivilizationsScreen` | بوسترات مفتوحة عالية التباين تفصل بينها خطوط شعرية و`24px` فراغ |
| `SitesScreen` | استبدال القائمتين المنسدلتين بزر تصفية دائري يفتح `ModalBottomSheet` برأس وتذييل مثبتين + تبديل سريع للخريطة |
| `ArtifactGalleryScreen` | شبكة لوحات مفتوحة دون إطارات بطاقات، مع ضبط `childAspectRatio: 0.56` لتجنب أي تجاوز على `360px` |
| `LibraryScreen` | استبدال 3 قوائم منسدلة بزر تصفية دائري يفتح `ModalBottomSheet` برأس وتذييل مثبتين لإبراز الأغلفة مباشرةً أعلى الشاشة |
| `JournalScreen` | مقال رئيسي مفتوح متبوع بقائمة مقالات `MusnadListRow` بخطوط شعرية |
| `MusnadScreen` | شريط معاينة تفاعلي مدمج داخل الرأس السبجي، لوحة حروف لمسية أنيقة، وقائمة نقوش ومدونات مفتوحة |
| `SearchScreen` | حقل بحث كبسولي + شرائح تصفية دائرية + نتائج `MusnadListRow` مفتوحة |
| `SavedScreen` | قوائم `المفضلة` و`العلامات` مفتوحة دون بطاقات متكررة + زر الإعدادات في `AppBar` |
| `SettingsScreen` (جديدة) | بديل القائمة الجانبية الكامل (أعداد SQLite + اللغة + إعدادات AI + الصفحات التعريفية) |
| شاشات التفاصيل الـ 5 (`Civilization`, `Site`, `Inscription`, `Book`, `Article`) | إزالة تكرار شريط المفضلة والعلامة (أصبح في `AppBar` فقط)، استبدال جداول البطاقات بـ `MusnadSpecRow`، واستبدال بطاقات الروابط بـ `MusnadListRow`، وتحديث `CitationBlock` إلى تخطيط مفتوح، وجعل `BookJacket` متجاوباً عبر `LayoutBuilder` |
| `StaticPageScreen` | عرض مفتوح لسجلات الصور الوثائقية والمراجع المعتمدة عبر `MusnadListRow` |
| `MusnadAiHubScreen` | رأس سبجي بشريط كتابة كبسولي يضم أيقونة البحث البصري بداخله + بطاقتا أدوات مدمجتان متجاورتان + قائمة روابط مفتوحة |
| `MusnadAiChatScreen` | شريط حالة مرن (`Flexible`) دون أي Overflow، شريط كتابة كبسولي مدمج، وفقاعات محادثة نظيفة |
| `VisualSearchScreen` | منصة معاينة كاملة دون قصّ، اختيار طريقة الاستخراج عبر `ModalBottomSheet`، وقائمة مرشحات مفتوحة مع مؤشر تشابه هادئ |
| `AiRecommendationsScreen` | استبدال `DropdownButtonFormField` بمختار سجل عبر `ModalBottomSheet`، وفصل بصري صريح ومفتوح بين **العلاقات الموثقة** و**التشابه النصي (TF-IDF)** |

---

## 6. نتائج الاختبارات والتدقيق الفعلي

- **`flutter analyze`:** **`No issues found! (ran in 12.2s)`** (`ANALYZE_EXIT=0`).
- **`flutter test -r expanded` مع خادم FastAPI الحي (`uvicorn src.api:app`):** **`22 / 22` نجاح (`ALL_TESTS_EXIT=0`)**:
  - 6 اختبارات قاعدة البيانات والتطبيق الأساسية (`test/musnad_database_test.dart`).
  - 5 اختبارات واجهة وتنقل `MUSNAD AI` (`test/musnad_ai_ui_test.dart`).
  - 8 اختبارات تكامل حي ومقاومة أعطال دون Mock (`test/musnad_ai_live_integration_test.dart`).
  - **3 اختبارات تدقيق شاملة لإعادة التصميم (`test/musnad_redesign_audit_test.dart`)** بقياس هاتف ضيق **`360×800`**:
    1. التحقق من ملف SVG `musnad_ai_mark.svg` ومواصفاته (`viewBox="0 0 24 24"`, `stroke-width="1.75"`, `currentColor`).
    2. التحقق من **غياب `Drawer` تماماً** والتنقل عبر التبويبات الـ 5 والتبويبات الفرعية الـ 4 ونوافذ التصفية الـ Bottom Sheets و`SettingsScreen` دون أي Overflow.
    3. التحقق من **صفر `RenderFlex overflow` أو استثناء** في جميع الشاشات الـ 13 (التفاصيل، البحث، الصفحات الثابتة، الإعدادات، وMUSNAD AI) باللغتين **العربية RTL** و**الإنجليزية LTR** على عرض **`360px`**.

### مشاكل حقيقية اكتشفها اختبار `360px` وتم إصلاحها
1. `ExploreHubScreen`: إعادة تمرير `controller: _tabCtrl` المفقود في `TabBarView`.
2. `BookJacket`: تجاوز سفلي بمقدار `30px` على `BookDetail [ar]` → أُصلح بتحجيم متجاوب عبر `LayoutBuilder`.
3. `CivilizationsScreen`: تجاوز أفقي `68px` في صف الحقبة والعاصمة → أُصلح بدمجهما داخل `Expanded` مع `TextOverflow.ellipsis`.
4. `MusnadAiChatScreen`: تجاوز أفقي `114px` في شريط الحالة العلوي → أُصلح باستخدام `Flexible` و`ellipsis` في الشريط والوسم.
5. `SitesScreen` و`LibraryScreen`: خروج زر «تطبيق» خارج الشاشة داخل نوافذ التصفية → أُصلح بتثبيت الرأس والتذييل وجعل المحتوى الأوسط فقط قابلاً للتمرير.
6. `ArtifactGalleryScreen`: تجاوز سفلي `31px` في خلايا الشبكة → أُصلح برفع مساحة التسمية (`childAspectRatio: 0.56`).

### التدقيق المعماري والأمني
- صفر `Drawer(` في `lib/`.
- صفر `DropdownButtonFormField` مستخدم في `lib/`.
- صفر `Emojis` في `lib/`.
- صفر عناوين `localhost` / `127.0.0.1` / `10.0.2.2` / `192.168.*` ثابتة في `lib/`.
- صفر اعتماديات جديدة أُضيفت إلى `pubspec.yaml`.
- لم يُعدَّل `musnad_ai_engine/` ولا مشروع Laravel (`C:\xampp\htdocs\MUSNAD`) ولا مخطط قاعدة بيانات `assets/database/musnad.db`.

---

## 7. ملاحظة التحقق البصري على Android

لا يوجد حالياً جهاز Android متصل (`adb devices` فارغ) ولا محاكي AVD، كما أن `VirtualizationFirmwareEnabled = False` على الجهاز المضيف. لذلك تم التحقق البرمجي الكامل من التخطيط والاتجاه والغياب التام للتجاوزات على مقاس هاتف حقيقي (`360×800`, DPR 3.0) باللغتين العربية RTL والإنجليزية LTR، بالإضافة إلى المعاينة البصرية المباشرة للخيارات الـ 6 لأيقونة SVG الجديدة. عند توصيل هاتف Android فعلي يمكنك المعاينة فوراً عبر:

```powershell
flutter run
```

*(تم التوقف هنا دون بدء Phase 6 أو إعادة النشر بانتظار مراجعتك).*
