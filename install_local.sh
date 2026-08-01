#!/usr/bin/env bash
# PaneGrid ローカルインストールスクリプト
# 使い方: ./install_local.sh
# 
# このスクリプトは:
#   1. xcodegen でプロジェクトを再生成
#   2. Sandbox なしの LocalDev 設定でビルド
#   3. /Applications/PaneGrid.app にインストール
#   4. アクセシビリティ権限と保存済みレイアウトを維持したまま起動
#
# 一度インストールすれば、毎回ビルドしなくてもいつでも使えます。

set -euo pipefail

APP_NAME="PaneGrid"
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

BUILD_DIR="$PROJECT_DIR/build/LocalDev"
INSTALL_PATH="/Applications/PaneGrid.app"
LEGACY_INSTALL_PATH="/Applications/SnapZone.app"
SCHEME="PaneGrid"
CONFIG="LocalDev"

# Override with PANEGRID_SIGNING_IDENTITY when a specific identity is needed.
# An existing Apple-issued identity helps preserve Accessibility trust across
# local updates; contributors without one can build with an ad-hoc signature.
SIGNING_IDENTITY="${PANEGRID_SIGNING_IDENTITY:-}"
if [ -z "$SIGNING_IDENTITY" ]; then
  if security find-identity -v -p codesigning 2>/dev/null | grep -q '"Developer ID Application:'; then
    SIGNING_IDENTITY="Developer ID Application"
  elif security find-identity -v -p codesigning 2>/dev/null | grep -q '"Apple Distribution:'; then
    SIGNING_IDENTITY="Apple Distribution"
  else
    SIGNING_IDENTITY="-"
  fi
fi

echo ""
echo "🔨 PaneGrid ローカルインストール"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# 既存のアプリを終了（名称変更前の実行ファイル名も対象）
if pgrep -x "$APP_NAME" > /dev/null || pgrep -x "SnapZone" > /dev/null; then
  echo "→ 実行中の SnapZone / PaneGrid を終了..."
  pkill -x "$APP_NAME" 2>/dev/null || true
  pkill -x "SnapZone" 2>/dev/null || true
  sleep 1
fi

# Step 1: xcodegen
echo "→ [1/4] xcodegen でプロジェクトを生成..."
xcodegen generate --quiet

# Step 2: ビルド
echo "→ [2/4] ビルド中 (LocalDev / Sandbox なし)..."
echo "   署名: $SIGNING_IDENTITY"
rm -rf "$BUILD_DIR"

xcodebuild \
  -project "${APP_NAME}.xcodeproj" \
  -scheme "$SCHEME" \
  -configuration "$CONFIG" \
  -derivedDataPath "build/DerivedData" \
  SYMROOT="$BUILD_DIR" \
  ONLY_ACTIVE_ARCH=YES \
  CODE_SIGN_IDENTITY="$SIGNING_IDENTITY" \
  CODE_SIGN_STYLE=Manual \
  ENABLE_APP_SANDBOX=NO \
  build

if [ ! -d "$BUILD_DIR/Release/${APP_NAME}.app" ] && [ ! -d "$BUILD_DIR/${APP_NAME}.app" ]; then
  # ビルド出力を探す
  APP_PATH=$(find "$BUILD_DIR" -maxdepth 4 -name "${APP_NAME}.app" | head -1)
  if [ -z "$APP_PATH" ]; then
    echo "❌ ビルドに失敗しました。上記のエラーを確認してください。"
    exit 1
  fi
else
  APP_PATH=$(find "$BUILD_DIR" -maxdepth 4 -name "${APP_NAME}.app" | head -1)
fi

echo "   ビルド完了: $APP_PATH"

# Step 3: /Applications にインストール
echo "→ [3/4] /Applications にインストール..."
if [ -d "$LEGACY_INSTALL_PATH" ]; then
  BACKUP_PATH="$PROJECT_DIR/build/backups/SnapZone.app"
  if [ ! -d "$BACKUP_PATH" ]; then
    mkdir -p "$(dirname "$BACKUP_PATH")"
    ditto "$LEGACY_INSTALL_PATH" "$BACKUP_PATH"
    echo "   旧版バックアップ: $BACKUP_PATH"
  fi
  rm -rf "$LEGACY_INSTALL_PATH"
fi
if [ -d "$INSTALL_PATH" ]; then
  rm -rf "$INSTALL_PATH"
fi
ditto "$APP_PATH" "$INSTALL_PATH"
codesign --verify --deep --strict "$INSTALL_PATH"
echo "   インストール完了: $INSTALL_PATH"

# Step 4: 起動
echo "→ [4/4] PaneGrid を起動..."
open "$INSTALL_PATH"

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ インストール完了！"
echo ""
echo "PaneGridを起動しました。初回はアクセシビリティ権限を許可してください。"
echo "起動コマンド: open /Applications/PaneGrid.app"
