# release-registry — سجل التوقيع المركزي

ملف واحد بيقراه كل ريبو إصدار قبل أي رفع:

```
https://raw.githubusercontent.com/AbdoAlaa2025/release-registry/main/signing-fingerprints.json
```

## إيه اللي الحارس بيمنعه

`tools/signing_guard.py` بيقرا الـAPK نفسه (اسم الحزمة + شهادة التوقيع + debuggable/testOnly)
وبيقارنه بالسجل. البناء أو الرفع **يفشل** لو:

1. اسم الحزمة مش موجود في السجل.
2. الختم (SHA-256 للشهادة) مختلف عن المسجّل.
3. الشهادة شهادة debug (`Android Debug`).
4. `debuggable=true`.
5. `testOnly=true`.
6. مفيش توقيع مقروء في الملف.

مفيش أي مفتاح خاص ولا كلمة سر هنا — بصمات بس، عشان كده الريبو public.

## قاعدة ملزمة

**النشر من غير `tools/publish_apk.sh` ممنوع.** أي رفع APK لازم يعدّي من السكربت ده الأول؛
هو اللي بيشغّل الحارس قبل الرفع، ولو الحارس رفض مفيش رفع خالص. أي رفع بـAPI على طول
بيتفحص بعد كده، والإصدار بيرجع draft.

## فين بيشتغل

- **كل ريبو إصدار** فيه `.github/workflows/signing-guard.yml`:
  - `release: published` → يفحص كل أصول الإصدار، ولو فيه مخالفة الإصدار يرجع **draft** (يتشال من النشر).
  - `push` لملف `.apk` → يفحص الملفات الجديدة، والمرفوض بيتحجز في `_blocked/`.
  - تشغيل يدوي → يفحص لينك APK أو كل ملفات الـAPK في الريبو، من غير نشر.
- **`tools/publish_apk.sh`** في كل ريبو: الحارس الأول، والرفع بعده. لو الحارس رفض، مفيش رفع خالص.

## تسجيل تطبيق جديد

زوّد مدخل في `apps` بمفتاح = اسم الحزمة:

```json
"com.example.app": {
  "app": "اسم التطبيق",
  "repo": "repo-name",
  "visibility": "public",
  "sha256": "<بصمة الشهادة>",
  "key_state": "release",
  "notes": ""
}
```

البصمة بتتأكد من الـAPK نفسه:

```
keytool -printcert -jarfile app.apk | grep SHA256
```

وبعدين شغّل الـworkflow يدوي في الريبو (`signing-guard` → Run workflow) عشان تتأكد إنه بيعدّي.

## الحالة

- 17 تطبيق مسجّلين.
- **OMEGA (`com.omegaai.app`)** مسجّل على الختم `789892a1…` (اللي في vc25/vc28/vc29 المنشورين).
- **صيدليتي** ليها ريبو تاني `pharmacy-releases` (`extra_repos`) — آخر إصدار منشور عليه لسه بالختم القديم `397b4d4f`.
- **`com.godot.game` مرفوض**: نيو زي vc131→vc135 طلعوا بالاسم ده، والحارس بيمنعهم.
