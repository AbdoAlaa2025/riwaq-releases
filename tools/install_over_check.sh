#!/usr/bin/env bash
# يثبت النسخة الجديدة فوق السابقة ويتأكد إنها تحديث فعلي.
#
# المتغيرات: PREV_APK · NEW_APK · EXPECTED_CODE · PKG
# كل شرط فاشل بيطبع ::error:: ويخرج بكود غير صفر — مفيش نجاح صامت.
set -euo pipefail

PKG="${PKG:-app.riwaq.media}"
# رقم الكود من التاج نفسه (v0.1.93-vc94 -> 94)، مش ثابت في الملف.
EXPECTED_CODE="${EXPECTED_CODE:-$(printf '%s' "${REL_TAG:-}" | sed -nE 's/.*-vc([0-9]+)$/\1/p')}"
if [ -z "$EXPECTED_CODE" ]; then
  echo "::error::التاج ${REL_TAG:-<فاضي>} مفيهوش رقم build بصيغة -vc<code>"
  exit 1
fi

echo "— تثبيت النسخة السابقة: $PREV_APK"
adb install -r "$PREV_APK"

# وقت أول تثبيت على الجهاز: لو اتغيّر بعد الترقية يبقى ده تثبيت جديد، مش تحديث.
FIRST_INSTALL_BEFORE=$(adb shell dumpsys package "$PKG" | grep -m1 firstInstallTime | tr -d '\r')
echo "firstInstallTime قبل: $FIRST_INSTALL_BEFORE"

echo "— تثبيت النسخة الجديدة فوقها: $NEW_APK"
if ! adb install -r "$NEW_APK"; then
  echo "::error::install -r فشل: النسخة الجديدة مش بتتثبت فوق القديمة (توقيع مختلف أو كود أقل)"
  exit 1
fi

INSTALLED=$(adb shell dumpsys package "$PKG" | grep -m1 versionCode | tr -d '\r' | awk '{print $1}' | cut -d= -f2)
echo "versionCode على الجهاز: $INSTALLED — المتوقع: $EXPECTED_CODE"
if [ "$INSTALLED" != "$EXPECTED_CODE" ]; then
  echo "::error::versionCode على الجهاز $INSTALLED مش $EXPECTED_CODE"
  exit 1
fi

FIRST_INSTALL_AFTER=$(adb shell dumpsys package "$PKG" | grep -m1 firstInstallTime | tr -d '\r')
echo "firstInstallTime بعد: $FIRST_INSTALL_AFTER"
if [ -z "$FIRST_INSTALL_BEFORE" ] || [ "$FIRST_INSTALL_BEFORE" != "$FIRST_INSTALL_AFTER" ]; then
  echo "::error::firstInstallTime اتغير أو مش موجود: ده تثبيت جديد مش تحديث فوق نسخة موجودة"
  exit 1
fi

COUNT=$(adb shell pm list packages "$PKG" | grep -c "^package:$PKG\$" || true)
echo "عدد الحزم على الجهاز: $COUNT"
if [ "$COUNT" != "1" ]; then
  echo "::error::متوقع حزمة واحدة $PKG على الجهاز، اتلقى $COUNT"
  exit 1
fi

echo "INSTALL-OVER OK: vc$EXPECTED_CODE على محاكي — مش جهاز المالك"
