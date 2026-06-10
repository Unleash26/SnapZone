#!/usr/bin/env bash
# PaneGrid ローカルインストールスクリプト
# 使い方: ./install_local.sh
# 
# このスクリプトは:
#   1. xcodegen でプロジェクトを再生成
#   2. Sandbox なしの LocalDev 設定でビルド
#   3. /Applications/PaneGrid.app にインストール
#   4. アクセシビリティ権限を一度リセット（再付与が必要）
#
# 一度インストールすれば、毎回ビルドしなくてもいつでも使えます。

set -e

APP_NAME="PaneGrid"
BUNDLE_ID="com.unleash.panegrid"
BUILD_DIR="$(pwd)/build/LocalDev"
INSTALL_PATH="/Applications/${APP_NAME}.app"
SCHEME="PaneGrid"
CONFIG="LocalDev"

echo ""
echo "🔨 PaneGrid ローカルインストール"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# 既存のアプリを終了
if pgrep -x "$APP_NAME" > /dev/null; then
  echo "→ 実行中の PaneGrid を終了..."
  pkill -x "$APP_NAME" || true
  sleep 1
fi

# Step 1: xcodegen
echo "→ [1/4] xcodegen でプロジェクトを生成..."
xcodegen generate --quiet

# Step 2: ビルド
echo "→ [2/4] ビルド中 (LocalDev / Sandbox なし)..."
rm -rf "$BUILD_DIR"

xcodebuild \
  -project "${APP_NAME}.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration "$CONFIG" \
  -derivedDataPath "build/DerivedData" \
  SYMROOT="$BUILD_DIR" \
  ONLY_ACTIVE_ARCH=YES \
  CODE_SIGN_IDENTITY="-" \
  CODE_SIGN_STYLE=Manual \
  ENABLE_APP_SANDBOX=NO \
  build 2>&1 | grep -E "error:|warning:|Build succeeded|FAILED|→" | grep -v "warning: /usr"

if [ ! -d "$BUILD_DIR/Release/${APP_NAME}.app" ] && [ ! -d "$BUILD_DIR/${APP_NAME}.app" ]; then
  # ビルド出力を探す
  APP_PATH=$(find "$BUILD_DIR" -name "${APP_NAME}.app" -maxdepth 4 | head -1)
  if [ -z "$APP_PATH" ]; then
    echo "❌ ビルドに失敗しました。上記のエラーを確認してください。"
    exit 1
  fi
else
  APP_PATH=$(find "$BUILD_DIR" -name "${APP_NAME}.app" -maxdepth 4 | head -1)
fi

echo "   ビルド完了: $APP_PATH"

# Step 3: /Applications にインストール
echo "→ [3/4] /Applications にインストール..."
if [ -d "$INSTALL_PATH" ]; then
  rm -rf "$INSTALL_PATH"
fi
cp -R "$APP_PATH" "$INSTALL_PATH"
echo "   インストール完了: $INSTALL_PATH"

# Step 4: アクセシビリティ権限リセット
echo "→ [4/4] アクセシビリティ権限をリセット（再付与が必要です）..."
tccutil reset Accessibility "$BUNDLE_ID" 2>/dev/null || true

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ インストール完了！"
echo ""
echo "📋 次の手順:"
echo "   1. /Applications/PaneGrid を起動"
echo "   2. オンボーディングで「System Settings を開く」をクリック"
echo "   3. PaneGrid にアクセシビリティ権限を付与"
echo "   4. 以後は Xcode なしでいつでも使用可能！"
echo ""
echo "   起動コマンド: open /Applications/PaneGrid.app"
