# تجهيز الحارس في كل ريبو — خطوات الحرف

> **قاعدة ملزمة: النشر من غير `tools/publish_apk.sh` ممنوع.**
> أي رفع APK لأي إصدار لازم يعدّي من `tools/publish_apk.sh` الأول — هو اللي بيشغّل الحارس
> قبل الرفع، ولو الحارس رفض مفيش رفع خالص. أي رفع بـAPI على طول بيتفحص بعد كده وبيرجع draft.

## ١) السجل المركزي (مرة واحدة)
- ريبو **public** اسمه `release-registry` في حساب `AbdoAlaa2025`، فيه ملف واحد: `signing-fingerprints.json`.
- **الرابط المركزي:** `https://raw.githubusercontent.com/AbdoAlaa2025/release-registry/main/signing-fingerprints.json`
- ليه public: البصمات مش سر، والقراءة من الـCI من غير توكن أبسط وأوثق.
- تحديثه = تعديل ملف واحد → كل الريبوهات تتبع في البيلد الجاي.
- **انتباه:** الرابط الخام `raw.githubusercontent.com` بيقدم نسخة قديمة لحد **5 دقايق** بعد أي تعديل (`cache-control: max-age=300`). لو عدّلت السجل وشغّلت فحص فورًا، ممكن تقرا النسخة القديمة — استنى دقيقتين أو زوّد `?cb=<رقم>` مع `Cache-Control: no-cache`.

## ٢) في كل ريبو
1. `tools/signing_guard.py` في الريبو.
2. `tools/publish_apk.sh` في الريبو — **وده مسار النشر الوحيد المسموح**:
   ```
   tools/publish_apk.sh <ملف.apk> <tag> [owner/repo]
   ```
   بيجيب السجل، يشغّل الحارس، ولو عدّى بس بيعمل الإصدار ويرفع.
3. `.github/workflows/signing-guard.yml`:
   - `release: published` (وبيشتغل كمان لما يتضاف أصل) → يفحص كل أصول الإصدار، ولو فيه مخالفة الإصدار يرجع **draft**.
   - `push` لملف `.apk` → يفحص الملفات الجديدة، والمرفوض بيتحجز في `_blocked/`.
   - تشغيل يدوي → يفحص لينك APK أو كل ملفات الـAPK في الشجرة، من غير نشر.
4. لو الريبو بيبني بأكثر من flavor/ABI، الحارس يتشغّل على **كل** APK قبل أي رفع.

## ٣) قواعد الحارس (بيعملها فعلًا)
- اسم الحزمة مش في السجل → **فشل**.
- الختم مختلف → **فشل** والرسالة بتطبع الاتنين.
- الشهادة فيها `Android Debug` → **فشل**.
- `debuggable=true` أو `testOnly=true` → **فشل**.
- مفيش توقيع مقروء → **فشل**.

## ٤) اختبار الحارس
- `release-registry/.github/workflows/guard-selftest.yml` بيثبت الخمس حالات (صح · ختم غلط · حزمة مش مسجّلة · النشر بيتوقف قبل الرفع · النشر بيرجع شغال).
- في أي ريبو: شغّل `signing-guard` يدوي بلينك APK، أو اعمل إصدار تجريبي وشوفه بيترجّع draft ولا لأ.

## ٥) الريبوهات المغطاة (18)
**عامة (10):** wird-releases · riwaq-releases · farmworld-releases · arabyti-releases · saydalyaty-releases · aladdin-ads-releases · newzy-releases · daleel-releases · qahwa-releases · omega-releases
**خاصة (7):** expense-manager-android · ai-community-android · matgary-android · IDEORA · nexcall · taf3eel-android · aladdin-archive

**`pharmacy-releases`** فيه الحارس كمان، بس **مش قناة نشر**: خاص (404 من غير توكن) ومهجور. لينك صيدليتي للناس هو **`saydalyaty-releases`** (عام، 122 إصدار، آخرها v0.4.91).

**ملاحظة:** التطبيق الواحد ممكن يكون ليه أكتر من ريبو (`extra_repos` في السجل) — كلهم لازم يعدّوا من نفس الحارس.

## ٦) قواعد النشر
- **ملف التحديث (`version.json` / `update.json` / `manifest.json`) يتحدّث في نفس خطوة النشر**، وأي إصدار منشور والفيد لسه على نسخة قديمة = فشل. الفحص بقى في `signing-guard.yml`: `signer_sha256` إجباري ومطابق للسجل، واسم الحزمة لازم يكون مسجّل.
- **الفيد الحالي لمزرعتي مطابق** (vc42/0.9.7 = آخر إصدار) وقت كتابة السطر ده 2026-12-20.


## ٦.١) إثبات التستات — مربوط بـGitHub، مش مكتوب بالإيد
**الملف اللي بيرفعه اللي بيرفع مش دليل.** `test-proof.json` لازم يبقى فيه `run_id` · `commit_sha` · `repo` · `workflow_name`، والحارس (`signing_guard.py --require-proof`) بيسأل GitHub API بنفسه ويتأكد:
1. الـrun `conclusion = success`، و2. `head_sha` بتاعه = نفس `commit_sha`، و3. اسم الـworkflow مطابق، و4. فيه خطوة ناجحة اسمها فيها `test` — أو `build`/`smoke`/`emulator`/`محاكي`/`تثبيت` لو التطبيق مسجّل `has_tests: false` في السجل.
أي رفع من غير إثبات متحقق = **draft**. و`tools/publish_apk.sh` بيجيب الـ`run_id` من GitHub للكوميت الحالي، فمفيش حد بيكتبه.
`has_tests` مسجّل لكل تطبيق في السجل (٦ عندهم تستات فعلًا، ١١ لأ).

## ٧) بنود مفتوحة (مش بتاعت الحارس — ممنوع تتصلح من هنا)
- **Actions على الريبوهات الخاصة مش بيشتغل** (الجوب بيفشل في ثواني بـ0 خطوات = دقايق Actions خلصت). الحارس على الريبوهات دي مش بيشتغل لحد ما الدقايق ترجع؛ `publish_apk.sh` هو خط الدفاع الوحيد هناك.
- **الإعلانات:** 8 إصدارات (v0.1.0→v0.1.7) باسم حزمة قديم `com.aladdinadv.ads` وختم `ddad1108` — **مش هتاخد أي تحديث** (الاسم اتغير لـ`com.aladdinadv.wirdads` مع المفتاح عند v0.2.0). قرار 2026-12-20: **الاسم الجديد هو المعتمد ومش هنرجع للقديم**. مين عنده القديم يشيله ويثبّت الجديد.
- **الريبو الخاص مش هو لينك التنزيل.** قبل ما تعتبر أي ريبو قناة نشر، اتأكد إنه بيرد 200 من غير توكن ومنه فعلًا بينزل الناس. `pharmacy-releases` كان 404 (خاص) و`saydalyaty-releases` هو اللي شغال.

## ٨) ملاحظات تطبيقات (من وكيل صيدليتي)
- **صيدليتي:** ماكينة بناء شغالة (Gradle + JDK 17 في الساندبوكس) — **مش محتاجة Actions**.
- الـkeystore متكومّت في ريبو المصدر الخاص، والباسورد في الڤولت.
- `minSdk 23 · targetSdk 34`، وفيه `RECEIVE_BOOT_COMPLETED` و`POST_NOTIFICATIONS`.
