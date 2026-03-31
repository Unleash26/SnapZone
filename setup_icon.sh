#!/usr/bin/env bash
# SnapZone アイコンセットアップスクリプト
set -e

SOURCE="${1:-}"
ICONSET_DIR="SnapZone/Resources/Assets.xcassets/AppIcon.appiconset"

if [[ -z "$SOURCE" || ! -f "$SOURCE" ]]; then
  echo "❌ 使用法: $0 <source_1024px.png>"
  exit 1
fi

echo "📦 SnapZone アイコンセットアップ"
echo "   ソース: $SOURCE"

mkdir -p "$ICONSET_DIR"

# サイズリスト: "filename size"
ICON_SIZES=(
  "icon_16x16.png 16"
  "icon_16x16@2x.png 32"
  "icon_32x32.png 32"
  "icon_32x32@2x.png 64"
  "icon_128x128.png 128"
  "icon_128x128@2x.png 256"
  "icon_256x256.png 256"
  "icon_256x256@2x.png 512"
  "icon_512x512.png 512"
  "icon_512x512@2x.png 1024"
)

for entry in "${ICON_SIZES[@]}"; do
  filename=$(echo "$entry" | awk '{print $1}')
  size=$(echo "$entry" | awk '{print $2}')
  echo "  → ${size}×${size} → $filename"
  sips -z "$size" "$size" "$SOURCE" --out "$ICONSET_DIR/$filename" > /dev/null 2>&1
done

# Contents.json を生成
cat > "$ICONSET_DIR/Contents.json" << 'EOF'
{
  "images": [
    { "idiom": "mac", "scale": "1x", "size": "16x16",   "filename": "icon_16x16.png" },
    { "idiom": "mac", "scale": "2x", "size": "16x16",   "filename": "icon_16x16@2x.png" },
    { "idiom": "mac", "scale": "1x", "size": "32x32",   "filename": "icon_32x32.png" },
    { "idiom": "mac", "scale": "2x", "size": "32x32",   "filename": "icon_32x32@2x.png" },
    { "idiom": "mac", "scale": "1x", "size": "128x128", "filename": "icon_128x128.png" },
    { "idiom": "mac", "scale": "2x", "size": "128x128", "filename": "icon_128x128@2x.png" },
    { "idiom": "mac", "scale": "1x", "size": "256x256", "filename": "icon_256x256.png" },
    { "idiom": "mac", "scale": "2x", "size": "256x256", "filename": "icon_256x256@2x.png" },
    { "idiom": "mac", "scale": "1x", "size": "512x512", "filename": "icon_512x512.png" },
    { "idiom": "mac", "scale": "2x", "size": "512x512", "filename": "icon_512x512@2x.png" }
  ],
  "info": { "author": "xcode", "version": 1 }
}
EOF

echo ""
echo "✅ アイコンセットアップ完了！"
echo "   → $ICONSET_DIR"
