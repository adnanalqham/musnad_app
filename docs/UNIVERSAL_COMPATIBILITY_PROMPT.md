# MUSNAD — Universal Compatibility Prompt (AR / EN)

استخدم أحد البرومتين أدناه (العربي أو الإنجليزي) بنسخه وإرساله إلى أي وكيل برمجة (مثل **Claude Code** أو **Codex** أو **Gemini** أو **Antigravity**) عند فتح مشروع **MUSNAD** على جهاز جديد أو بيئة تطوير مختلفة الإصدارات.

> **ملاحظة تقنية مهمة:** لا يوجد مشروع يضمن التوافق المطلق مع **كل** إصدارات SDK الممكنة دون قيود. النطاق الذي **تم التحقق منه فعلياً** لهذا المستودع موثّق في [DEVELOPMENT_ENVIRONMENT.md](DEVELOPMENT_ENVIRONMENT.md) (`Flutter 3.44.1`, `Dart 3.12.1`, `Java 21`, `Gradle 9.1.0`, `AGP 9.0.1`, `Kotlin 2.3.20`, `compileSdk 36`, `targetSdk 36`, `minSdk 24`). هدف البرومت أدناه هو توجيه الوكيل لتكييف المشروع **بأقل تغييرات آمنة ممكنة** مع البيئة المتاحة فعلياً عندما تسمح قيود الحزم.

---

## البرومت العربي (انسخ من هنا)

```text
أنت مهندس Flutter وAndroid خبير. مهمتك تهيئة مشروع MUSNAD وتشغيله بنجاح على بيئة التطوير الحالية بأقل تغييرات آمنة ممكنة، عند اختلاف إصدارات Flutter أو Dart أو Android SDK أو Java أو Gradle أو Kotlin ضمن نطاق تسمح به قيود الحزم الفعلية.

المعلومات المرجعية للمشروع (اقرأ الملفات الفعلية أولاً ولا تعتمد على الافتراض):
- راجع docs/DEVELOPMENT_ENVIRONMENT.md لمعرفة الإصدارات التي تم اختبار المشروع عليها فعلياً.
- التطبيق Offline-First ويعمل بدون خادم أو إذن INTERNET في نسخه Release.
- يستخدم SQLite محلية (assets/database/musnad.db) وذكاء اصطناعي محلياً داخل assets/ai/ (بما فيها نموذج mobilenetv2-12-embed.onnx FP32 بحجم ~13.32 MB عبر flutter_onnxruntime).
- مجلد musnad_ai_engine/ هو محرك Python مرجعي للاختبار فقط ولا يُحزم داخل APK.

قبل أي تعديل:
1. افحص البيئة الحالية والإصدارات المثبتة فعلياً:
   - flutter --version && dart --version
   - java -version (تحقق من JAVA_HOME أيضاً)
   - إصدارات Android SDK platforms وbuild-tools وNDK المتوفرة محلياً
2. اقرأ pubspec.yaml وpubspec.lock وanalysis_options.yaml.
3. اقرأ ملفات Android Gradle:
   - android/settings.gradle.kts
   - android/gradle/wrapper/gradle-wrapper.properties
   - android/gradle.properties
   - android/app/build.gradle.kts
   - android/app/src/main/AndroidManifest.xml
4. افحص توافق جميع الحزم والإضافات (خصوصاً flutter_onnxruntime وsqflite وimage_picker وimage وurl_launcher وprovider) مع إصدار Flutter/Dart/AGP/Kotlin الحالي، وتحقق من متطلبات `minSdk` و`compileSdk` وBuilt-in Kotlin لكل إضافة.
5. عند ظهور أي خطأ، اقرأ رسالة الخطأ كاملة وحدد السبب الحقيقي بدلاً من إجراء تغييرات عشوائية.

قواعد التعديل عند وجود تعارض:
- اختر أقل التعديلات الممكنة لتشغيل المشروع بنجاح.
- حدّث أو عدّل قيود الاعتماديات فقط عند وجود تعارض فعلي مثبت مع قيود البيئة الحالية.
- عدّل إعدادات Gradle وAGP وKotlin وJava وAndroid SDK عند الضرورة فقط وبما يتوافق مع مصفوفة التوافق الرسمية.
- إذا كانت البيئة الحالية أقدم من أن تدعم بعض الميزات أو الحزم (مثلاً Dart < 3.12 أو compileSdk أقل من المطلوب لإحدى الإضافات)، اذكر العائق بوضوح واقترح الترقية الدقيقة المطلوبة بدلاً من كسر المشروع أو التراجع العشوائي.
- لا تستخدم إصدارات عشوائية أو تجريبية غير متحقَّق منها.
- لا تحذف أي حزمة أو ميزة (بما فيها flutter_onnxruntime أو assets/ai أو assets/database) لمجرد تجاوز خطأ البناء.
- لا تضف أذونات INTERNET أو خوادم أو خدمات مدفوعة.
- لا تعِد كتابة المشروع أو تغيّر معمارية التطبيق أو واجهته أو بياناته أو هويته البصرية.
- لا تستبدل الكود الحالي بحلول مؤقتة أو بيانات وهمية.
- لا تحذف أو تعدّل musnad_ai_engine/.

بعد التهيئة والتحقق:
1. نفّذ `flutter pub get`.
2. نفّذ `flutter analyze` وتأكد من خلو الكود من الأخطاء.
3. نفّذ `flutter test` (وخصوصاً اختبارات قاعدة البيانات، الواجهة، والتكافؤ).
4. تحقق من نجاح بناء Android APK (مثلاً `flutter build apk --release` أو `--split-per-abi --target-platform android-arm64`).
5. احفظ التعديلات اللازمة في ملفات المشروع، وحدّث docs/DEVELOPMENT_ENVIRONMENT.md إذا تغيّرت متطلبات البيئة.
6. قدم ملخصاً صريحاً يذكر: الإصدارات النهائية الفعلية، كل تعديل قمت به وسببه، المشكلات التي عولجت، وأي قيود متبقية أو أجزاء لم تُختبر على جهاز فعلي.
```

---

## English Prompt (Copy from here)

```text
You are an experienced Flutter and Android engineer. Your task is to configure and run the MUSNAD Flutter project on the current development environment with the smallest safe set of changes, adapting to differences in Flutter, Dart, Android SDK, Java, Gradle, or Kotlin wherever package and toolchain constraints permit.

Project context (verify directly from files, do not assume):
- Check docs/DEVELOPMENT_ENVIRONMENT.md for the exact toolchain versions verified for this repository.
- MUSNAD is an offline-first app with NO backend server and NO INTERNET permission in release builds.
- Local SQLite data lives in assets/database/musnad.db.
- On-device AI assets live in assets/ai/ (including FP32 mobilenetv2-12-embed.onnx ~13.32 MB executed via flutter_onnxruntime).
- musnad_ai_engine/ is a Python reference engine for parity testing only and is not bundled in the APK.

Before making any edit:
1. Inspect the current environment and installed versions:
   - flutter --version and dart --version
   - java -version (and JAVA_HOME)
   - Installed Android SDK platforms, build-tools, and NDK versions
2. Read pubspec.yaml, pubspec.lock, and analysis_options.yaml.
3. Read Android Gradle configuration files:
   - android/settings.gradle.kts
   - android/gradle/wrapper/gradle-wrapper.properties
   - android/gradle.properties
   - android/app/build.gradle.kts
   - android/app/src/main/AndroidManifest.xml
4. Check real compatibility constraints for every plugin and package (especially flutter_onnxruntime, sqflite, image_picker, image, url_launcher, and provider) against the installed Flutter, Dart, AGP, Gradle, and Kotlin versions, including minSdk, compileSdk, and Built-in Kotlin behavior.
5. Read full error outputs and diagnose the root cause before changing anything.

Rules for resolving conflicts:
- Make the smallest necessary changes to reach a working, clean build.
- Update or relax dependency constraints only to resolve verified incompatibilities.
- Adjust Gradle, AGP, Kotlin, Java, or Android SDK settings only when required and using officially compatible version pairings.
- If the available toolchain cannot satisfy a hard package constraint (do not assume every SDK version can work), report the exact blocker and recommend the minimal toolchain upgrade rather than applying destructive workarounds.
- Do not pick arbitrary or unverified package versions.
- Do not remove packages, features, assets, or on-device AI modules (e.g., flutter_onnxruntime, assets/ai/, assets/database/) just to silence build errors.
- Do not add INTERNET permission, external servers, or paid services.
- Do not rewrite the project, change its architecture, alter its visual identity, or replace real code/data with mocks or stubs.
- Do not modify or delete musnad_ai_engine/.

Verification and documentation after changes:
1. Run `flutter pub get`.
2. Run `flutter analyze` and confirm zero issues (or clearly document pre-existing warnings if caused by an external SDK bump).
3. Run `flutter test` (database, UI, redesign audit, text parity, and visual parity tests).
4. Verify an Android APK build (`flutter build apk --release` and optionally `--split-per-abi --target-platform android-arm64`).
5. Save necessary changes in the project files and update docs/DEVELOPMENT_ENVIRONMENT.md if the working toolchain requirements changed.
6. Provide a factual summary listing: exact final versions, every file changed and why, root causes resolved, verified commands run, and any remaining limitations or untested runtime items (e.g., if no physical Android device/emulator is attached).
```
