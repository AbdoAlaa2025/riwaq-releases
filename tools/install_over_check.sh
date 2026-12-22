#!/usr/bin/env bash
# يثبت النسخة الجديدة فوق السابقة ويتأكد إنها تحديث فعلي.
#
# المتغيرات: PREV_APK · NEW_APK · EXPECTED_CODE · PKG
# كل شرط فاشل بيطبع ::error:: ويخرج بكود غير صفر — مفيش نجاح صامت.
set -euo pipefail

PKG="${PKG:-app.riwaq.media}"

echo "— تثبيت النسخة السابقة: $PREV_APK"
adb install -r "$PREV_APK"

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

COUNT=$(adb shell pm list packages "$PKG" | grep -c "^package:$PKG\$" || true)
echo "عدد الحزم على الجهاز: $COUNT"
if [ "$COUNT" != "1" ]; then
  echo "::error::متوقع حزمة واحدة $PKG على الجهاز، اتلقى $COUNT"
  exit 1
fi

echo "INSTALL-OVER OK: vc$EXPECTED_CODE على محاكي — مش جهاز المالك"
