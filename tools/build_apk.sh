#!/usr/bin/env bash
# 실기기 테스트용 APK 빌드 -> build/blockfall.apk (arm64, 테스트 키 서명)
# 없는 도구(Godot, Android 내보내기 템플릿, Android SDK, 서명 키)는 내려받거나 만든다.
# 테스트가 실패하면 빌드하지 않는다.
set -euo pipefail

GODOT_VERSION=4.8
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOLS="${TOOLS_DIR:-$HOME/.cache/blockfall-tools}"
GODOT="$TOOLS/Godot_v${GODOT_VERSION}-stable_linux.x86_64"
GODOT_DATA="$HOME/.local/share/godot"
SDK="$GODOT_DATA/android-sdk"   # Godot 편집기 설정의 기본 SDK 경로
TEMPLATES="$GODOT_DATA/export_templates/${GODOT_VERSION}.stable"
KEYSTORE="${BLOCKFALL_KEYSTORE:-$HOME/.android/blockfall-test.keystore}"
REL="https://github.com/godotengine/godot/releases/download/${GODOT_VERSION}-stable"

mkdir -p "$TOOLS" "$ROOT/build" "$(dirname "$KEYSTORE")"

if [ ! -x "$GODOT" ]; then
  echo "== Godot ${GODOT_VERSION} 내려받기"
  curl -fsSL -o "$TOOLS/godot.zip" "$REL/Godot_v${GODOT_VERSION}-stable_linux.x86_64.zip"
  unzip -qo "$TOOLS/godot.zip" -d "$TOOLS" && rm "$TOOLS/godot.zip"
fi

if [ ! -f "$TEMPLATES/android_release.apk" ]; then
  echo "== Android 내보내기 템플릿만 추출 (전체 1.3GB 중 일부)"
  python3 -I "$ROOT/tools/zip_range_extract.py" "$REL/Godot_v${GODOT_VERSION}-stable_export_templates.tpz" \
    "$TEMPLATES" android_debug.apk android_release.apk version.txt
fi

if [ ! -d "$SDK/build-tools" ] || [ ! -d "$SDK/platforms/android-36" ]; then
  echo "== Android SDK 설치"
  mkdir -p "$SDK/cmdline-tools"
  curl -fsSL -o "$TOOLS/clt.zip" https://dl.google.com/android/repository/commandlinetools-linux-9862592_latest.zip
  rm -rf "$SDK/cmdline-tools/latest" "$SDK/cmdline-tools/cmdline-tools"
  unzip -qo "$TOOLS/clt.zip" -d "$SDK/cmdline-tools" && mv "$SDK/cmdline-tools/cmdline-tools" "$SDK/cmdline-tools/latest"
  yes | "$SDK/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null || true
  "$SDK/cmdline-tools/latest/bin/sdkmanager" "platform-tools" "build-tools;36.1.0" "platforms;android-36" >/dev/null
fi

if [ ! -f "$KEYSTORE" ]; then
  # 키가 바뀌면 기기에서 기존 앱을 지워야 새 APK가 설치된다 (세이브도 지워짐)
  echo "== 테스트 서명 키 생성: $KEYSTORE"
  keytool -genkeypair -keystore "$KEYSTORE" -storepass blockfall -alias blockfall -keypass blockfall \
    -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Blockfall Test" >/dev/null 2>&1
fi

echo "== 리소스 가져오기 + 테스트"
"$GODOT" --headless --path "$ROOT" --import >/dev/null 2>&1 || true
log="$("$GODOT" --headless --path "$ROOT" --script res://tests/run_tests.gd 2>&1)" || { echo "$log" | grep -E "검사|실패|ERROR"; echo "테스트 실패: 빌드 중단"; exit 1; }
echo "$log" | grep "검사"
# 스크립트 오류로 멈춘 테스트는 남은 검사를 건너뛰고도 "실패 0"으로 끝난다. main.gd는 테스트가 열지 않으므로 잠깐 실행해 본다
log+="$("$GODOT" --headless --path "$ROOT" --quit-after 90 2>&1)"
if grep -A1 "SCRIPT ERROR" <<<"$log"; then echo "스크립트 오류: 빌드 중단"; exit 1; fi

echo "== APK 내보내기"
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=blockfall
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=blockfall
"$GODOT" --headless --path "$ROOT" --export-release "Android" "$ROOT/build/blockfall.apk" 2>&1 | grep -E "ERROR|Signed" || true
test -s "$ROOT/build/blockfall.apk" || { echo "APK 생성 실패"; exit 1; }
ls -lh "$ROOT/build/blockfall.apk"
