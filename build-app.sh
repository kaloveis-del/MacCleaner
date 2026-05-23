#!/bin/bash
# Mac Cleaner - .app 번들 빌드 스크립트
# 사용법: ./build-app.sh

set -e

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="Mac Cleaner"
APP_BUNDLE="$PROJECT_DIR/$APP_NAME.app"
EXECUTABLE_NAME="MacCleaner"

echo "🔨 빌드 중..."
cd "$PROJECT_DIR"
swift build -c release

echo "📦 .app 번들 생성 중..."

# 기존 .app 번들 제거
rm -rf "$APP_BUNDLE"

# .app 번들 구조 생성
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# 실행 파일 복사
cp "$BUILD_DIR/release/$EXECUTABLE_NAME" "$APP_BUNDLE/Contents/MacOS/$EXECUTABLE_NAME"

# Info.plist 복사
cp "$PROJECT_DIR/MacCleaner/Info.plist" "$APP_BUNDLE/Contents/Info.plist"

# 리소스 복사 (Assets 등)
if [ -d "$BUILD_DIR/release/MacCleaner_MacCleaner.bundle" ]; then
    cp -R "$BUILD_DIR/release/MacCleaner_MacCleaner.bundle" "$APP_BUNDLE/Contents/Resources/"
fi

# PkgInfo 파일 생성
echo -n "APPL????" > "$APP_BUNDLE/Contents/PkgInfo"

echo "✅ 빌드 완료!"
echo ""
echo "📍 앱 위치: $APP_BUNDLE"
echo ""
echo "실행 방법:"
echo "  1. Finder에서 더블클릭: open \"$APP_BUNDLE\""
echo "  2. 터미널에서 실행: open \"$APP_BUNDLE\""
echo "  3. Applications 폴더로 복사: cp -R \"$APP_BUNDLE\" /Applications/"
echo ""

# 바로 실행할지 물어보기
read -p "지금 앱을 실행하시겠습니까? (y/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    open "$APP_BUNDLE"
fi
