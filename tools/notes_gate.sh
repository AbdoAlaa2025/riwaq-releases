#!/usr/bin/env bash
# notes_gate.sh — يشغّل بوابة الوصف الموحّدة من release-registry، بكوميت مثبّت وبصمة متحققة.
#
#   tools/notes_gate.sh --file docs/CHANGELOG_PENDING_AR.md --tag v0.1.99-vc100
#   tools/notes_gate.sh --self-test
#
# الحارس مش نسخة عندنا: بننزّل الملف من كوميت معروف ونتأكد من sha256 قبل ما نشغّله.
# ملف اتغيّر أو اتلغبط في الطريق = رفض، مش تنفيذ.
set -euo pipefail
COMMIT="${NOTES_GATE_COMMIT:-6d3b3f5}"
SHA="${NOTES_GATE_SHA256:-618fc49810f7ada8fc80d17ea090f6844bd6c7acf2b6de9af3f415e6bd44b7de}"
URL="https://raw.githubusercontent.com/AbdoAlaa2025/release-registry/$COMMIT/tools/notes_gate.py"
TMP="$(mktemp)"; trap 'rm -f "$TMP"' EXIT
curl -fsSL --max-time 30 "$URL" -o "$TMP" || { echo "::error::مقدرتش أنزّل بوابة الوصف من $URL" >&2; exit 3; }
GOT="$(sha256sum "$TMP" | cut -d' ' -f1)"
if [ "$GOT" != "$SHA" ]; then
  echo "::error::بصمة بوابة الوصف مش مطابقة: $GOT != $SHA — الحارس مالوش نفس الشكل المتوقع، النشر اتوقف" >&2
  exit 3
fi
python3 "$TMP" "$@"
