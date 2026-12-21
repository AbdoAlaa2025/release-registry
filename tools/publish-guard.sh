#!/usr/bin/env bash
# publish-guard.sh — حارس نشر مشترك لكل التطبيقات. بيمنع «الحزمة خاطئة».
#
# الاستخدام:
#   ./publish-guard.sh --apk app.apk --version-code 112 --version-name 1.0.109 \
#        --version-json ./version.json [--sha256 HEX] [--size BYTES] \
#        [--expect-cert SHA256] [--state FILE]
#
#   --version-json  مسار محلي أو لينك. الأفضل تحطه على النسخة الجديدة قبل النشر.
#   --expect-cert   بصمة SHA-256 للمفتاح. موصى بيها لكل تطبيق — بتمسك تغيير المفتاح
#                   حتى لو ملف الحالة (~/.local/state/publish-guard/state.json) ضاع.
#   --sha256/--size القيم المتوقعة من سجلك، لو عندك.
#
# أكواد الخروج:
#   0 = عدّى (GUARD OK) — البادئة للقراءة بس، القرار على كود الخروج
#   1 = رفض حقيقي (النسخة/البصمة/التوقيع/version.json مش مطابق)
#   2 = استخدام غلط (خيار ناقص أو غير معروف)
#   3 = مشكلة بيئة — أدوات أندرويد مش موجودة (مش رفض للنسخة)
#
# لو aapt/apksigner مش في مسار قياسي:
#   export ANDROID_BUILD_TOOLS_DIR=/path/to/android-sdk/build-tools/34.0.0
#   (أو حدد ANDROID_HOME / ANDROID_SDK_ROOT للـSDK نفسه)
# اعتمد على كود الخروج؛ البادئة (OK/FAIL/USAGE/ENV) للقراءة بالعين بس.
# البحث بيدور في: $ANDROID_BUILD_TOOLS_DIR · $ANDROID_HOME · $ANDROID_SDK_ROOT ·
#   $HOME/android-sdk · /downloads/*/android-sdk · /opt/android-sdk · /usr/local/android-sdk ·
#   /workspace/*/sdk · /downloads/*/sdk · $HOME/Android/Sdk · $HOME/sdk · ثم PATH.
set -uo pipefail

APK=""; VC=""; VN=""; VJSON=""; WANT_SHA=""; WANT_SIZE=""; EXPECT_CERT=""
STATE="${PUBLISH_GUARD_STATE:-${XDG_STATE_HOME:-$HOME/.local/state}/publish-guard/state.json}"

usage() { echo "GUARD USAGE — استخدام ناقص: publish-guard.sh --apk FILE --version-code N --version-name V [--version-json PATH|URL] [--sha256 HEX] [--size BYTES] [--expect-cert HEX] [--state FILE]"; exit 2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --apk) APK="${2:-}"; shift 2 ;;
    --version-code|--vc) VC="${2:-}"; shift 2 ;;
    --version-name|--vn) VN="${2:-}"; shift 2 ;;
    --version-json) VJSON="${2:-}"; shift 2 ;;
    --sha256) WANT_SHA="${2:-}"; shift 2 ;;
    --size) WANT_SIZE="${2:-}"; shift 2 ;;
    --expect-cert) EXPECT_CERT="${2:-}"; shift 2 ;;
    --state) STATE="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "GUARD USAGE — خيار غير معروف: $1"; exit 2 ;;
  esac
done

[ -n "$APK" ] && [ -n "$VC" ] && [ -n "$VN" ] || usage
[ -f "$APK" ] || { echo "GUARD USAGE — مفيش ملف بالمسار: $APK"; exit 2; }

find_tool() {
  local name="$1"
  if [ -n "${ANDROID_BUILD_TOOLS_DIR:-}" ] && [ -x "$ANDROID_BUILD_TOOLS_DIR/$name" ]; then echo "$ANDROID_BUILD_TOOLS_DIR/$name"; return; fi
  local roots=()
  [ -n "${ANDROID_HOME:-}" ] && roots+=("$ANDROID_HOME")
  [ -n "${ANDROID_SDK_ROOT:-}" ] && roots+=("$ANDROID_SDK_ROOT")
  roots+=("$HOME/android-sdk" /downloads/android-sdk /downloads/sdk /downloads/tools/android-sdk /downloads/tools/sdk /downloads/*/android-sdk /opt/android-sdk /usr/local/android-sdk)
  roots+=(/workspace/*/sdk /downloads/*/sdk "$HOME/Android/Sdk" "$HOME/sdk")
  local root hit
  for root in "${roots[@]}"; do
    [ -n "$root" ] || continue
    # الأدوات ممكن تكون مباشرة جوه الجذر أو جوه platform-tools
    for direct in "$root/$name" "$root/platform-tools/$name"; do
      [ -x "$direct" ] && { echo "$direct"; return; }
    done
    [ -d "$root/build-tools" ] || continue
    hit=$(ls -d "$root"/build-tools/*/"$name" 2>/dev/null | sort -V | tail -1)
    [ -n "$hit" ] && [ -x "$hit" ] && { echo "$hit"; return; }
  done
  command -v "$name" 2>/dev/null
}
AAPT=$(find_tool aapt); APKSIGNER=$(find_tool apksigner)
[ -n "$AAPT" ] || { echo "GUARD ENV — مش لاقي aapt. حدد ANDROID_BUILD_TOOLS_DIR=/path/to/android-sdk/build-tools/<ver> (ده مش رفض للنسخة)"; exit 3; }
[ -n "$APKSIGNER" ] || { echo "GUARD ENV — مش لاقي apksigner. حدد ANDROID_BUILD_TOOLS_DIR=/path/to/android-sdk/build-tools/<ver> (ده مش رفض للنسخة)"; exit 3; }

BADGING=$("$AAPT" dump badging "$APK" 2>/dev/null) || { echo "GUARD FAIL — الملف مش APK صالح (aapt فشل في قراءته)"; exit 1; }
PKG=$(printf '%s\n' "$BADGING" | sed -nE "s/^package: name='([^']+)'.*/\1/p" | head -1)
GOT_VC=$(printf '%s\n' "$BADGING" | sed -nE "s/.*versionCode='([0-9]+)'.*/\1/p" | head -1)
GOT_VN=$(printf '%s\n' "$BADGING" | sed -nE "s/.*versionName='([^']+)'.*/\1/p" | head -1)
[ -n "$PKG" ] && [ -n "$GOT_VC" ] && [ -n "$GOT_VN" ] || { echo "GUARD FAIL — مش قادر أقرا الحزمة/النسخة من المانيفست"; exit 1; }
[ "$GOT_VC" = "$VC" ] || { echo "GUARD FAIL — versionCode في الملف $GOT_VC مش المطلوب $VC"; exit 1; }
[ "$GOT_VN" = "$VN" ] || { echo "GUARD FAIL — versionName في الملف $GOT_VN مش المطلوب $VN"; exit 1; }

SHA=$(sha256sum "$APK" | awk '{print $1}')
SIZE=$(stat -c %s "$APK")
if [ -n "$WANT_SHA" ] && [ "$SHA" != "$WANT_SHA" ]; then echo "GUARD FAIL — sha256 للملف $SHA مش المطلوب $WANT_SHA"; exit 1; fi
if [ -n "$WANT_SIZE" ] && [ "$SIZE" != "$WANT_SIZE" ]; then echo "GUARD FAIL — حجم الملف $SIZE مش المطلوب $WANT_SIZE"; exit 1; fi

CERT=$("$APKSIGNER" verify --print-certs "$APK" 2>/dev/null | sed -nE 's/^Signer #1 certificate SHA-256 digest: *//p' | head -1 | tr 'A-F' 'a-f')
[ -n "$CERT" ] || { echo "GUARD FAIL — الـAPK مش موقّع (apksigner ملقاش شهادة)"; exit 1; }

mkdir -p "$(dirname "$STATE")" 2>/dev/null
PREV=$(python3 - "$STATE" "$PKG" <<'PY' 2>/dev/null
import json,sys
try: d=json.load(open(sys.argv[1]))
except Exception: d={}
print((d.get(sys.argv[2]) or {}).get('cert',''))
PY
)
if [ -n "$EXPECT_CERT" ] && [ "$CERT" != "$(echo "$EXPECT_CERT" | tr 'A-F' 'a-f')" ]; then
  echo "GUARD FAIL — الشهادة $CERT مش المتوقعة $EXPECT_CERT"; exit 1
fi
if [ -n "$PREV" ] && [ "$CERT" != "$PREV" ]; then
  echo "GUARD FAIL — الشهادة اتغيرت عن آخر نشر لنفس الحزمة ($PREV → $CERT). تغيير المفتاح بيكسر التحديث."; exit 1
fi

if [ -n "$VJSON" ]; then
  TMPJ=$(mktemp)
  case "$VJSON" in
    http://*|https://*) curl -fsSL "$VJSON" -o "$TMPJ" || { rm -f "$TMPJ"; echo "GUARD ENV — مش قادر أنزّل version.json: $VJSON"; exit 3; } ;;
    *) cp "$VJSON" "$TMPJ" || { rm -f "$TMPJ"; echo "GUARD USAGE — مفيش version.json بالمسار: $VJSON"; exit 2; } ;;
  esac
  python3 - "$TMPJ" "$VC" "$VN" "$SHA" "$SIZE" <<'PY'
import json,sys
p,vc,vn,sha,size=sys.argv[1:6]
try: d=json.load(open(p))
except Exception:
    print('GUARD FAIL — version.json مش JSON صالح'); sys.exit(1)
def g(*names):
    for n in names:
        if n in d and d[n] not in (None,''): return d[n]
    return None
jvc=g('versionCode','version_code','vc'); jvn=g('versionName','version_name','version')
jsha=(str(g('sha256','sha') or '')).lower(); jsize=g('sizeBytes','size')
if jvc is not None and str(jvc)!=vc: print('GUARD FAIL — version.json بيقول versionCode=%s والمطلوب %s'%(jvc,vc)); sys.exit(1)
if jvn is not None and str(jvn)!=vn: print('GUARD FAIL — version.json بيقول versionName=%s والمطلوب %s'%(jvn,vn)); sys.exit(1)
if jsha and jsha!=sha: print('GUARD FAIL — version.json بيقول sha256=%s والملف %s'%(jsha[:16],sha[:16])); sys.exit(1)
if jsize is not None and str(jsize)!=size: print('GUARD FAIL — version.json بيقول sizeBytes=%s والملف %s'%(jsize,size)); sys.exit(1)
PY
  RC=$?; rm -f "$TMPJ"; [ "$RC" -eq 0 ] || exit 1
fi

python3 - "$STATE" "$PKG" "$CERT" "$VN" "$VC" <<'PY' 2>/dev/null
import json,sys,os,datetime
state,pkg,cert,vn,vc=sys.argv[1:6]
try: d=json.load(open(state))
except Exception: d={}
d[pkg]={'cert':cert,'versionName':vn,'versionCode':vc,'at':datetime.datetime.now().isoformat(timespec='seconds')}
tmp=state+'.tmp'; json.dump(d,open(tmp,'w'),ensure_ascii=False,indent=1); os.replace(tmp,state)
PY

echo "GUARD OK — pkg=$PKG vc=$VC ver=$VN sha=${SHA:0:16} size=$SIZE cert=${CERT:0:16}"
