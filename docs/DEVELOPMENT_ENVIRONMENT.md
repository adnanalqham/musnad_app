# Development Environment & Verified Toolchain

هذا المستند يسجّل **الإصدارات التي تم اختبار وبناء المشروع عليها فعلياً فقط**، دون ادعاء توافق إصدارات لم تُختبر.

---

## 1. الإصدارات التي تم التحقق منها فعلياً (Verified Working Snapshot)

| المكوّن | الإصدار المختبر فعلياً | المصدر / ملاحظة |
|---|---|---|
| **نظام التشغيل (بيئة البناء)** | Windows (`windows_x64`) | PowerShell 5.1 |
| **Flutter SDK** | `3.44.1` (`channel stable`) | revision `924134a44c` (2026-05-29) |
| **Dart SDK** | `3.12.1` (`stable`) | قيد `pubspec.yaml`: `sdk: ^3.12.1` |
| **DevTools** | `2.57.0` | مدمج مع Flutter 3.44.1 |
| **Java / JDK (لـ Gradle)** | `OpenJDK 21.0.4` | `Android Studio\jbr` (مهم: تعيين `JAVA_HOME` إليه) |
| **Java Bytecode Target (`app`)** | `Java 17` | `compileOptions` و`jvmTarget = JVM_17` |
| **Gradle Wrapper** | `9.1.0` (`gradle-9.1.0-all.zip`) | `android/gradle/wrapper/gradle-wrapper.properties` |
| **Android Gradle Plugin (AGP)** | `9.0.1` | `android/settings.gradle.kts` |
| **Kotlin Gradle Plugin** | `2.3.20` | `android/settings.gradle.kts` |
| **Flutter `compileSdkVersion`** | `36` | من `FlutterExtension.kt` |
| **Flutter `targetSdkVersion`** | `36` | من `FlutterExtension.kt` |
| **Flutter `minSdkVersion`** | `24` (Android 7.0) | من `FlutterExtension.kt` |
| **Flutter `ndkVersion`** | `28.2.13676358` | مثبّت محلياً ضمن SDK |
| **Android SDK Platforms المثبتة** | `android-35`, `android-36` | |
| **Android Build-Tools المثبتة** | `33.0.1`, `35.0.0`, `35.0.1`, `36.0.0`, `37.0.0` | استُخدمت `37.0.0` لفحص `aapt2` / `apksigner` |
| **NDK المثبتة** | `27.1.12297006`, `28.0.12916984`, `28.2.13676358` | |
| **Python (المرجع فقط — اختياري)** | `3.12.10` | داخل `musnad_ai_engine/.venv` (غير مرفوعة لـ Git) |
| **Git / Git LFS** | `git 2.54.0.windows.1` · `git-lfs 3.7.1` | |

### الحزم المقفلة (`pubspec.lock`)
| الحزمة | الإصدار المقفَل | الدور |
|---|---|---|
| `flutter_onnxruntime` | `1.10.0` | تشغيل `mobilenetv2-12-embed.onnx` (`onnxruntime-android:1.28.0`) |
| `image` | `4.15.1` | فك وتجهيز الصور محلياً (`JPEG/PNG/WebP`) |
| `archive` | `4.8.3` | اعتمادية مرافقة |
| `sqflite` | `2.4.8` | قاعدة البيانات المحلية SQLite |
| `sqflite_common_ffi` | `2.4.8` | اختبارات SQLite على سطح المكتب |
| `provider` | `6.1.6` | إدارة الحالة |
| `image_picker` | `1.2.4` | التقاط أو اختيار صورة محلياً |
| `url_launcher` | `6.3.3` | فتح الروابط الخارجية عبر متصفح النظام |
| `path` | `1.9.1` | مسارات الملفات |
| `path_provider` | `2.1.6` | مجلدات النظام المحلية |
| `flutter_lints` | `6.0.0` | قواعد التحليل الساكن |
| `http` | `1.7.0` *(اعتمادية متعدية فقط)* | لا يوجد أي استيراد مباشر لها في `lib/` |

---

## 2. نطاق الإصدارات المتوافقة (الحدود المثبتة فقط)

> التزاماً بالدقة: **لم يتم اختبار المشروع فعلياً إلا على لقطة الإصدارات أعلاه.** لا ندرج نطاقات لم تُختبر كـ «مضمونة».

- **أدنى إصدار تم التحقق منه:** `Flutter 3.44.1` / `Dart 3.12.1` / `minSdk 24` (مطلوب فعلياً بحكم قيد `sdk: ^3.12.1` في `pubspec.yaml`؛ ومكوّن `flutter_onnxruntime 1.10.0` نفسه يدعم `minSdk 21` و`compileSdk 35` في `build.gradle` الخاص به).
- **أعلى إصدار تم التحقق منه:** `Flutter 3.44.1` / `Dart 3.12.1` / `compileSdk 36` / `targetSdk 36` / `AGP 9.0.1` / `Gradle 9.1.0` / `Kotlin 2.3.20`.
- عند استخدام إصدار أحدث أو أقدم من Flutter/Dart/AGP/Gradle، يُنصح باستخدام [UNIVERSAL_COMPATIBILITY_PROMPT.md](UNIVERSAL_COMPATIBILITY_PROMPT.md) لتكييف القيود بعد اختبار فعلي وتحديث هذا الملف.

### إعدادات Android Gradle الملحوظة (`android/gradle.properties`)
```properties
org.gradle.jvmargs=-Xmx8G -XX:MaxMetaspaceSize=4G -XX:ReservedCodeCacheSize=512m -XX:+HeapDumpOnOutOfMemoryError
android.useAndroidX=true
android.newDsl=false
android.builtInKotlin=false
```

---

## 3. أوامر التشغيل والبناء والتحقق

```bash
# 1. جلب الاعتماديات
flutter pub get

# 2. التحليل الساكن (آخر نتيجة محقّقة: No issues found!)
flutter analyze

# 3. جميع الاختبارات (آخر نتيجة محقّقة: 22/22 passed)
flutter test -r expanded

# 4. بناء نسخة Release شاملة (arm64-v8a + armeabi-v7a + x86_64)
flutter build apk --release

# 5. بناء نسخة arm64-v8a الأخف للهواتف الحديثة
flutter build apk --release --split-per-abi --target-platform android-arm64
```

*(اختياري — تشغيل التحقق من تكافؤ الصور مع Python المرجعي)*:
```bash
# من مجلد المشروع بعد إنشاء venv وتثبيت musnad_ai_engine/requirements.txt
python -m pytest musnad_ai_engine/tests
```

---

## 4. قيود وملاحظات التوافق المعروفة

1. **تحذير Kotlin Gradle Plugin (`flutter_onnxruntime 1.10.0`):** أثناء `assembleRelease` يصدر Flutter تحذيراً غير معطِّل بأن إضافة `flutter_onnxruntime` تطبق `kotlin-android` صراحةً (قد تحتاج ترقية مع إصدارات Flutter المستقبلية).
2. **`android.builtInKotlin=false` و`android.newDsl=false`:** مضافتان من قالب Flutter 3.44.1 لتفادي تعارض AGP 9.0.1 مع الإضافات التي لا تدعم Built-in Kotlin بعد.
3. **`JAVA_HOME`:** إذا كان `JAVA_HOME` العام في النظام يشير إلى Java 8، سيفشل Gradle المباشر ما لم يُضبط إلى `OpenJDK 21` (Android Studio JBR).
4. **أذونات الشبكة:** ملف `android/app/src/main/AndroidManifest.xml` لا يطلب `INTERNET` أو `ACCESS_NETWORK_STATE`؛ أما `debug/AndroidManifest.xml` و`profile/AndroidManifest.xml` فيحتفظان بـ `INTERNET` لأغراض Flutter Hot Reload فقط.
5. **غياب محاكي/هاتف في بيئة البناء الأصلية:** كانت خاصية المحاكاة العتادية معطّلة في جهاز البناء (`VirtualizationFirmwareEnabled = False`) ولم يتصل هاتف فعلي عبر `adb`. جرى التحقق من الواجهات والتكافؤ الرياضي والبصري وتوقيع الحزم وأذوناتها، بينما تبقى قياسات زمن الاستدلال الفعلي لـ `libonnxruntime.so` واستهلاك الذاكرة بحاجة للتحقق على جهاز Android حقيقي.
6. **توقيع Release الحالي:** يستخدم `android/app/build.gradle.kts` مفتاح `debug` مؤقتاً للبناء التجريبي (`signingConfigs.getByName("debug")`). قبل أي نشر عام على متجر التطبيقات يجب إعداد keystore خاص (خارج Git عبر `key.properties` المستبعد في `.gitignore`).
